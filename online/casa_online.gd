extends Node
## Casa Abandonada en cooperativo. El anfitrión decide todo: objetivos, monstruo y capturas.

const Objetivo = preload("res://script/objetivo.gd")
const RESCATE := 120.0  # segundos para rescatar a un atrapado
const PROTEGIDO := 4.0  # calma para quien acaba de volver

var net: CanvasLayer  # coop.gd
var nivel: Node3D
var objetivos: Node
var player: CharacterBody3D
var enemy: CharacterBody3D
var estado := {}  # id -> "vivo", "atrapado" o "espectador"
var donde := {}  # id -> posición donde cayó
var plazo := {}  # id -> segundos que quedan (anfitrión)
var seguro := {}  # id -> segundos protegido (anfitrión)
var avatares := {}
var cuerpos := {}
var forma := ""  # nombre del jugador cuya forma tiene el monstruo
var disfraz: Node3D
var reloj := 0.0
var cuenta := 0.0  # lo que le queda a este jugador si está atrapado
var sacrificio := 0  # por quién está a punto de dar la vida
var sacrificio_hasta := 0
var terminado := false
var info := Label.new()


func iniciar(red: CanvasLayer, level: Node3D) -> void:
	net = red
	nivel = level
	objetivos = level.get_node("objetivos")
	objetivos.remoto = self
	player = level.get_node("player")
	enemy = level.get_node("enemy")
	(enemy.get_node("killcast/killcast") as RayCast3D).collision_mask = 0  # capturas solo aquí
	for id in net.nombres:
		estado[id] = "vivo"
	var capa := CanvasLayer.new()
	add_child(capa)
	info.set_anchors_preset(Control.PRESET_TOP_WIDE)
	info.offset_top = 70
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 26)
	info.add_theme_constant_override("outline_size", 8)
	info.add_theme_color_override("font_outline_color", Color.BLACK)
	capa.add_child(info)


func es_anfitrion() -> bool:
	return net.me == net.host


func nombre(id: int) -> String:
	return net.nombres.get(id, "jugador")


# Lo llama objetivos.gd cuando este jugador usa la ouija o una nota.
func usar(objeto: String) -> void:
	if es_anfitrion():
		_pedir_objeto(net.me, objeto)
	else:
		net._send({"k": "usar", "n": objeto}, net.host)


func _pedir_objeto(id: int, objeto: String) -> void:
	if estado.get(id) != "vivo":
		return
	var quien := nombre(id)
	net._send({"k": "obj", "n": objeto, "q": quien})
	objetivos.aplicar(objeto, quien)


func _process(delta: float) -> void:
	if terminado or net.me == 0:
		return
	var mio: String = estado.get(net.me, "vivo")
	if mio != "vivo":
		player.global_position = donde.get(net.me, player.global_position)
		if mio == "espectador":
			for id in avatares:
				if estado.get(id) == "vivo":
					player.global_position = avatares[id].global_position
					break
	if mio == "atrapado":
		cuenta = maxf(cuenta - delta, 0.0)
		info.text = "Atrapado. Quedan %d:%02d para que te rescaten" % [int(cuenta) / 60, int(cuenta) % 60]
	elif mio == "espectador":
		info.text = "Espectador. Alguien puede dar su vida por ti"
	elif sacrificio == 0 or Time.get_ticks_msec() > sacrificio_hasta:
		sacrificio = 0
		info.text = ""
	if es_anfitrion():
		_reglas(delta)
	reloj += delta
	if reloj < 0.07 or terminado:
		return
	reloj = 0.0
	if mio == "vivo":
		net._send({"k": "pos", "p": net._pack(player)})
	if es_anfitrion():
		net._send({"k": "enemy", "p": net._pack(enemy), "v": enemy.visible, "a": enemy.monster.anim.current_animation})


func _reglas(delta: float) -> void:
	for id in plazo.keys():
		plazo[id] -= delta
		if plazo[id] <= 0.0:
			plazo.erase(id)
			estado[id] = "espectador"
			_publicar()
	for id in seguro.keys():
		seguro[id] -= delta
		if seguro[id] <= 0.0:
			seguro.erase(id)
	if not enemy.visible:
		return
	for id in estado.keys():
		if estado[id] != "vivo" or seguro.has(id) or (id != net.me and not avatares.has(id)):
			continue
		var target: Node3D = player if id == net.me else avatares[id]
		var dist := enemy.global_position.distance_to(target.global_position)
		var q := PhysicsRayQueryParameters3D.create(enemy.global_position + Vector3.UP, target.global_position, 1, [enemy.get_rid()])
		var visto := enemy.get_world_3d().direct_space_state.intersect_ray(q)
		var libre: bool = visto.is_empty() or visto.collider == player
		if dist < 1.8 and libre:
			_atrapar(id, target.global_position)
			return
		elif id != net.me and dist < 10.0 and libre and not enemy.chasing:
			enemy.chasing = true
			enemy.destination = target
			enemy.monster.play_run()


func _calmar() -> void:
	enemy.chasing = false
	enemy.chase_timer = 0.0
	enemy.pick_destination()


func _atrapar(id: int, pos: Vector3) -> void:
	estado[id] = "atrapado"
	donde[id] = pos
	plazo[id] = RESCATE
	forma = nombre(id)
	_calmar()
	# Se aleja para que el rescate sea posible.
	enemy.global_position = nivel._farthest(nivel.patrol, pos)
	net._send({"k": "susto"})
	enemy.get_node("jumpscare").play()
	_publicar()


func _rescatar(salvador: int, id: int) -> void:
	if estado.get(salvador) != "vivo" or not donde.has(id):
		return
	var cerca: Node3D = player if salvador == net.me else avatares.get(salvador)
	if cerca == null or cerca.global_position.distance_to(donde[id]) > 4.0:
		return
	if estado.get(id) == "espectador":  # dar la vida: se cambian los papeles
		estado[salvador] = "espectador"
		donde[salvador] = cerca.global_position
	elif estado.get(id) != "atrapado":
		return
	estado[id] = "vivo"
	seguro[id] = PROTEGIDO
	plazo.erase(id)
	if forma == nombre(id):
		forma = ""
	if enemy.destination == player and estado.get(net.me) != "vivo":
		_calmar()
	_publicar()


# El anfitrión envía el estado completo cada vez que cambia.
func _publicar() -> void:
	var c := {}
	for id in estado:
		var p: Vector3 = donde.get(id, Vector3.ZERO)
		c[str(id)] = [estado[id], p.x, p.y, p.z]
	net._send({"k": "estado", "c": c, "f": forma})
	_aplicar_estado()
	if not estado.values().has("vivo"):
		net._send({"k": "muertos"})
		_muertos()


func _aplicar_estado() -> void:
	var mio: String = estado.get(net.me, "vivo")
	var libre := mio == "vivo"
	if libre != player.is_physics_processing():
		player.set_physics_process(libre)
		player.set_process(libre)
		player.collision_layer = 1 if libre else 0
		player.velocity = Vector3.ZERO
		if libre:
			player.global_position = donde.get(net.me, player.global_position)
		else:
			cuenta = RESCATE
	for id in estado:
		if avatares.has(id):
			avatares[id].visible = estado[id] == "vivo"
		if cuerpos.has(id) and estado[id] == "vivo":
			cuerpos[id].queue_free()
			cuerpos.erase(id)
		elif estado[id] != "vivo" and id != net.me and not cuerpos.has(id):
			cuerpos[id] = _cuerpo(id)
	if es_anfitrion() and mio != "vivo" and enemy.destination == player:
		_calmar()
	_disfrazar()


# Con la forma de un jugador, el monstruo se ve igual que él, nombre incluido.
func _disfrazar() -> void:
	if disfraz:
		disfraz.queue_free()
		disfraz = null
	enemy.monster.get_node("model").visible = forma == ""
	if forma != "":
		disfraz = _figura(forma, Color.WHITE)
		enemy.add_child(disfraz)


func _figura(texto: String, color: Color) -> Node3D:
	var figura := MeshInstance3D.new()
	var capsula := CapsuleMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	capsula.material = mat
	figura.mesh = capsula
	var letrero := Label3D.new()
	letrero.text = texto
	letrero.position.y = 1.3
	letrero.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	figura.add_child(letrero)
	return figura


func _cuerpo(id: int) -> StaticBody3D:
	var body: StaticBody3D = Objetivo.new()
	body.add_to_group("objetivo")
	body.collision_layer = 2
	body.collision_mask = 0
	body.position = donde[id]
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	body.add_child(shape)
	body.add_child(_figura(nombre(id), Color(0.5, 0.05, 0.05)))
	body.usado.connect(func(_o): _tocar_cuerpo(id))
	nivel.add_child(body)
	return body


func _tocar_cuerpo(id: int) -> void:
	if estado.get(net.me) != "vivo":
		return
	if estado.get(id) == "espectador" and (sacrificio != id or Time.get_ticks_msec() > sacrificio_hasta):
		sacrificio = id
		sacrificio_hasta = Time.get_ticks_msec() + 4000
		info.text = "Pulsa USAR otra vez para dar tu vida por %s" % nombre(id)
		return
	sacrificio = 0
	if es_anfitrion():
		_rescatar(net.me, id)
	else:
		net._send({"k": "rescatar", "id": id}, net.host)


func fuera(id: int) -> void:
	estado.erase(id)
	donde.erase(id)
	plazo.erase(id)
	for grupo in [avatares, cuerpos]:
		if grupo.has(id):
			if es_anfitrion() and enemy.destination == grupo[id]:
				_calmar()
			grupo[id].queue_free()
			grupo.erase(id)
	if es_anfitrion():
		_publicar()


func _muertos() -> void:
	terminado = true
	get_tree().change_scene_to_file("res://scenes/death.tscn")


func mensaje(from: int, d: Dictionary) -> void:
	var del_anfitrion: bool = from == net.host
	match d.k:
		"pos":
			if not avatares.has(from):
				avatares[from] = _figura(nombre(from), Color.WHITE)
				nivel.add_child(avatares[from])
				avatares[from].visible = estado.get(from, "vivo") == "vivo"
			net._place(avatares[from], d.p)
		"usar":
			if es_anfitrion():
				_pedir_objeto(from, d.n)
		"rescatar":
			if es_anfitrion():
				_rescatar(from, int(d.id))
		"obj":
			if del_anfitrion:
				objetivos.aplicar(d.n, d.q)
		"enemy":
			if del_anfitrion:
				if d.v and not enemy.visible:
					enemy.process_mode = Node.PROCESS_MODE_INHERIT
					enemy.set_physics_process(false)
					enemy.set_process(false)
				enemy.visible = d.v
				net._place(enemy, d.p)
				if d.a != "" and enemy.monster.anim.current_animation != d.a:
					enemy.monster.anim.play(d.a, 0.2)
		"estado":
			if del_anfitrion:
				for k in d.c:
					var v: Array = d.c[k]
					estado[int(k)] = v[0]
					donde[int(k)] = Vector3(v[1], v[2], v[3])
				forma = d.f
				_aplicar_estado()
		"susto":
			if del_anfitrion:
				enemy.get_node("jumpscare").play()
		"muertos":
			if del_anfitrion:
				_muertos()
