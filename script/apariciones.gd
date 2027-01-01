extends Node3D
## Sustos: un doble del monstruo se asoma, cruza corriendo o te mira, y se oyen ruidos.
## Además, de vez en cuando, un susto en la cara: de golpe o al ir a cruzar un hueco.
## No hace daño; el monstruo de verdad sigue a lo suyo. Online decide el anfitrión.

const DOBLE := preload("res://scenes/scissorman.tscn")
const VER := 20.0  # más allá lo tapa la niebla
const TIPOS := ["asomo", "carrera", "mirada", "ruido"]
const ANIMACIONES := ["ReactPlayer", "ChargeAttack", "SimplesAttack2", "Idle", "Defense", "SimplesAttack"]
const RUIDOS := [
	"dragon-studio-door-creaking-335491", "dragon-studio-opening-door-sfx-454240", "drawer",
	"freesound_community-refrigerator-door-open-88685", "dragon-studio-doorbell-ding-dong-482879",
	"dragon-studio-close-door-382723", "dragon-studio-door-closed-382707", "key", "stab_tTbqesl",
]

const ECOS := ["susto_eco_1", "susto_eco_2", "susto_eco_3"]
const POSES := ["ReactPlayer", "SimplesAttack", "ChargeAttack", "SimplesAttack2"]
# Pocos a propósito: si salen seguidos dejan de asustar.
const CARA_PRIMERO := Vector2(150.0, 240.0)  # hasta el primero
const CARA_PAUSA := Vector2(240.0, 360.0)  # entre uno y otro
const CARA_PUERTA := 90.0  # margen en el que se espera a un hueco antes de salir de golpe

var nivel: Node3D
var espera := 45.0
var espera_cara := 0.0
var _paso := 0.0
var _huecos: Array[Vector3] = []  # puertas donde ya salió
var rng := RandomNumberGenerator.new()
var _bolsas := {}  # nombre -> lo que falta por salir
var _ultimo := {}


func _ready() -> void:
	rng.randomize()
	espera_cara = rng.randf_range(CARA_PRIMERO.x, CARA_PRIMERO.y)


# Nada se repite hasta que ha salido todo lo demás.
func sacar(bolsa: String, opciones: Array):
	var quedan: Array = _bolsas.get(bolsa, [])
	if quedan.is_empty():
		quedan = opciones.duplicate()
		quedan.shuffle()
		if quedan.size() > 1 and quedan.back() == _ultimo.get(bolsa):
			quedan.push_front(quedan.pop_back())
	var elegido = quedan.pop_back()
	_bolsas[bolsa] = quedan
	_ultimo[bolsa] = elegido
	return elegido


func _process(delta: float) -> void:
	var casa := _red()
	if casa and not casa.es_anfitrion():
		return
	espera_cara -= delta
	_paso -= delta
	if espera_cara <= 0.0 and _paso <= 0.0:
		_paso = 0.15
		_probar_cara(casa)
	espera -= delta
	if espera > 0.0:
		return
	var enemy: CharacterBody3D = nivel.enemy
	if enemy.chasing or enemy.killed:
		espera = 5.0
		return
	var ojos := _ojos(casa)
	if ojos.is_empty():
		espera = 3.0
		return
	var tipo: String = sacar("tipo", TIPOS)
	var d := preparar(tipo, ojos[0], ojos[1])
	if d.is_empty():
		d = preparar("ruido", ojos[0], ojos[1])
	espera = rng.randf_range(50.0, 90.0)
	if d.is_empty():
		return
	jugar(d)
	if casa:
		casa.net._send({"k": "aparicion", "d": d})


func _red() -> Node:
	var net := get_tree().root.get_node_or_null("coop")
	return net.casa if net and net.en_partida and is_instance_valid(net.casa) else null


# Desde dónde mira alguien que siga vivo: [posición de los ojos, hacia delante]
func _ojos(casa: Node) -> Array:
	var vivos: Array[Node3D] = [nivel.player]
	if casa:
		vivos.clear()
		for id in casa.estado:
			if casa.estado[id] == "vivo":
				var n: Node3D = nivel.player if id == casa.net.me else casa.avatares.get(id)
				if n:
					vivos.append(n)
	if vivos.is_empty():
		return []
	var quien := vivos[rng.randi() % vivos.size()]
	return [quien.global_position + Vector3.UP * 0.6, -quien.global_basis.z]


func preparar(tipo: String, ojo: Vector3, frente: Vector3) -> Dictionary:
	var d := {"t": tipo, "s": sacar("ruido", RUIDOS), "a": sacar("animacion", ANIMACIONES),
		"p": rng.randf_range(0.7, 1.05)}
	var plano := Vector3(frente.x, 0, frente.z).normalized()
	for intento in 60:
		var giro := plano.rotated(Vector3.UP, rng.randf_range(-0.7, 0.7) if tipo != "ruido" else rng.randf_range(-PI, PI))
		var punto := _suelo(ojo + giro * rng.randf_range(5.0, 14.0) + Vector3.DOWN * 0.6)
		if punto == Vector3.INF or punto.distance_to(ojo) < 4.0 or punto.distance_to(ojo) > VER - 4.0:
			continue
		var lado := giro.cross(Vector3.UP)
		if tipo == "ruido":
			d.merge({"de": _lista(punto)})
			return d
		if tipo == "mirada" and _se_ve(ojo, punto):
			d.merge({"de": _lista(punto), "hasta": _lista(punto), "ojo": _lista(ojo)})
			return d
		for signo in [1.0, -1.0]:
			if tipo == "asomo":  # escondido tras un marco o una esquina, visible un paso al lado
				var fuera := _suelo(punto + lado * signo * 0.9)
				if fuera != Vector3.INF and not _se_ve(ojo, punto) and _se_ve(ojo, fuera):
					d.merge({"de": _lista(punto), "hasta": _lista(fuera), "ojo": _lista(ojo)})
					return d
			if tipo == "carrera":
				var a := _suelo(punto - lado * signo * 2.5)
				var b := _suelo(punto + lado * signo * 2.5)
				if a != Vector3.INF and b != Vector3.INF and _se_ve(ojo, punto) and a.distance_to(b) > 3.5 and _libre(a, b):
					d.merge({"de": _lista(a), "hasta": _lista(b), "ojo": _lista(ojo)})
					return d
	return {}


# El punto transitable más cercano, o INF si queda lejos de lo pedido.
func _suelo(p: Vector3) -> Vector3:
	var q := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, p)
	return q if Vector2(q.x - p.x, q.z - p.z).length() < 0.4 and absf(q.y - p.y) < 0.8 else Vector3.INF


func _libre(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1, [nivel.player.get_rid(), nivel.enemy.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _se_ve(ojo: Vector3, punto: Vector3) -> bool:
	return _libre(ojo, punto + Vector3.UP * 0.5)


func _lista(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


func _vector(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


# ---- Sustos en la cara ----

# Alguien abre una puerta: si ya toca un susto, está al otro lado.
func al_abrir(hueco: Vector3, id: int) -> void:
	var casa := _red()
	if (casa and not casa.es_anfitrion()) or espera_cara > 0.0 or nivel.enemy.chasing:
		return
	var d := {"t": "puerta", "id": id, "de": _lista(hueco + Vector3.UP * 1.55),
		"s": sacar("eco", ECOS), "a": sacar("pose", POSES)}
	espera_cara = rng.randf_range(CARA_PAUSA.x, CARA_PAUSA.y)
	espera = maxf(espera, 20.0)
	await get_tree().create_timer(0.45, false).timeout
	jugar(d)
	if casa:
		casa.net._send({"k": "aparicion", "d": d})


# [id, cámara o figura] de cada jugador vivo; offline el id es 0.
func _vivos(casa: Node) -> Array:
	if not casa:
		return [[0, nivel.player]]
	var lista := []
	for id in casa.estado:
		var n: Node3D = nivel.player if id == casa.net.me else casa.avatares.get(id)
		if casa.estado[id] == "vivo" and n:
			lista.append([id, n])
	return lista


func _probar_cara(casa: Node) -> void:
	var enemy: CharacterBody3D = nivel.enemy
	if enemy.chasing or enemy.killed:
		espera_cara = 8.0
		return
	var vivos := _vivos(casa)
	vivos.shuffle()
	for v in vivos:
		var jugador: Node3D = v[1]
		var ojo := jugador.global_position + Vector3.UP * 0.6
		var frente := -Vector3(jugador.global_basis.z.x, 0, jugador.global_basis.z.z).normalized()
		var d := {"t": "cara", "id": v[0]}
		var puerta := _hueco(ojo, frente)
		if puerta != Vector3.INF:
			d.merge({"t": "puerta", "de": _lista(puerta)})
		elif espera_cara > -CARA_PUERTA or not _libre(ojo, ojo + frente * 1.0):
			continue
		d.merge({"s": sacar("eco", ECOS), "a": sacar("pose", POSES)})
		espera_cara = rng.randf_range(CARA_PAUSA.x, CARA_PAUSA.y)
		espera = maxf(espera, 12.0)
		jugar(d)
		if casa:
			casa.net._send({"k": "aparicion", "d": d})
		return


# Un hueco estrecho justo delante (marco de puerta), con sitio al otro lado.
func _hueco(ojo: Vector3, frente: Vector3) -> Vector3:
	var lado := frente.cross(Vector3.UP)
	for dist in [1.3, 1.6, 1.9, 2.2]:
		var p: Vector3 = ojo + frente * dist
		if not _libre(ojo, p + frente * 0.7):
			continue
		var anchos := []
		for signo in [1.0, -1.0]:
			var q := PhysicsRayQueryParameters3D.create(p, p + lado * signo * 1.1, 1, [nivel.player.get_rid(), nivel.enemy.get_rid()])
			var choque := get_world_3d().direct_space_state.intersect_ray(q)
			if choque:
				anchos.append(p.distance_to(choque.position))
		if anchos.size() == 2 and anchos[0] + anchos[1] > 0.7 and anchos[0] + anchos[1] < 1.6:
			var centro: Vector3 = p + lado * (anchos[0] - anchos[1]) * 0.5
			if _huecos.any(func(h): return h.distance_to(centro) < 2.5):
				continue
			_huecos.append(centro)
			return centro
	return Vector3.INF


func _cara(d: Dictionary) -> void:
	var casa := _red()
	var jugador: Node3D = nivel.player
	if casa and int(d.id) != casa.net.me:
		jugador = casa.avatares.get(int(d.id))
	if jugador == null:
		return
	# Cada equipo lo coloca según donde mira el asustado en ese instante.
	var ojo := jugador.global_position + Vector3.UP * 0.6
	if jugador == nivel.player:
		ojo = (jugador.get_node("fp_camera") as Camera3D).global_position
	var frente := -Vector3(jugador.global_basis.z.x, 0, jugador.global_basis.z.z).normalized()
	var lado := frente.cross(Vector3.UP)
	var destino := ojo + frente * 0.6
	var origen := destino
	if d.t == "puerta":
		destino = _vector(d.de)
		origen = destino + lado * (0.9 if rng.randf() < 0.5 else -0.9) + frente * 0.25
	var doble: Node3D = DOBLE.instantiate()
	add_child(doble)
	doble.rotation.y = atan2(frente.x, frente.z)  # mirando al jugador
	# La cabeza a la altura de los ojos.
	var huesos: Skeleton3D = doble.find_children("*", "Skeleton3D", true, false)[0]
	var cabeza := -1
	for i in huesos.get_bone_count():
		if "head" in huesos.get_bone_name(i).to_lower():
			cabeza = i
			break
	doble.anim.play("Scissorman_" + d.a, 0.0, 1.4)
	doble.anim.seek(0.25, true)
	var desvio := Vector3(0, 1.4, 0)
	if cabeza >= 0:
		desvio = huesos.global_transform * huesos.get_bone_global_pose(cabeza).origin - doble.global_position
	desvio += Vector3.UP * 0.08
	doble.global_position = origen - desvio
	var luz := OmniLight3D.new()
	luz.light_color = Color(0.85, 0.9, 1.0)
	luz.light_energy = 0.4
	luz.omni_range = 2.2
	add_child(luz)
	luz.global_position = destino - frente * 0.35 + Vector3.DOWN * 0.25
	_sonar(d.s, destino, 1.0)
	var t := doble.create_tween()
	if d.t == "puerta":
		t.tween_property(doble, "global_position", destino - desvio, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_interval(0.75)
		t.tween_property(doble, "global_position", origen - desvio, 0.1)
	else:
		t.tween_property(doble, "global_position", destino - frente * 0.15 - desvio, 0.9)
	t.tween_callback(doble.queue_free)
	t.tween_callback(luz.queue_free)


func jugar(d: Dictionary) -> void:
	var voces := nivel.get_node_or_null("voces")
	if voces:
		voces.susto(d)
	if d.t == "cara" or d.t == "puerta":
		_cara(d)
		return
	var de := _vector(d.de)
	_sonar(d.s, de, d.p)
	if d.t == "ruido":
		return
	var hasta := _vector(d.hasta)
	var doble: Node3D = DOBLE.instantiate()
	add_child(doble)
	doble.global_position = de
	var mira: Vector3 = hasta - de if d.t == "carrera" else _vector(d.ojo) - hasta
	doble.rotation.y = atan2(-mira.x, -mira.z)
	var t := doble.create_tween()
	match d.t:
		"carrera":
			doble.anim.play("Scissorman_Run", 0.0, 2.2)
			_sonar("walk", de, 1.5, doble)
			t.tween_property(doble, "global_position", hasta, de.distance_to(hasta) / 10.0)
		"asomo":
			doble.anim.play("Scissorman_" + d.a, 0.0, 0.8)
			var ladeo := 0.3 if (hasta - de).dot(doble.global_basis.x) < 0.0 else -0.3
			t.tween_property(doble, "global_position", hasta, 0.7).set_trans(Tween.TRANS_SINE)
			t.parallel().tween_property(doble, "rotation:z", ladeo, 0.7)
			t.tween_interval(1.1)
			t.tween_property(doble, "global_position", de, 0.18)
		"mirada":
			doble.anim.play("Scissorman_" + d.a)
			t.tween_interval(1.6)
	t.tween_callback(doble.queue_free)


func _sonar(nombre: String, donde: Vector3, tono: float, padre: Node3D = null) -> void:
	var s := AudioStreamPlayer3D.new()
	s.stream = load("res://sounds/%s.mp3" % nombre)
	s.pitch_scale = tono
	s.unit_size = 6.0
	s.max_distance = 30.0
	s.bus = &"sfx"
	add_child(s)
	s.global_position = donde
	s.play()
	get_tree().create_timer(5.0, false).timeout.connect(s.queue_free)
