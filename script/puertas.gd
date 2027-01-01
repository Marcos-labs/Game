extends Node3D
## Pone puertas en los huecos de la casa y las mantiene iguales en todos los equipos.

const Puerta = preload("res://script/puerta.gd")

# [centro del hueco a ras de suelo, el ancho va en el eje X]. Medidos sobre la casa.
const HUECOS := [
	[Vector3(-48.15, -0.19, -123.74), false], [Vector3(-46.45, -0.19, -125.6), true],
	[Vector3(-43.43, -0.19, -125.6), true], [Vector3(-35.2, -0.19, -124.42), false],
	[Vector3(-29.3, -0.19, -132.13), false], [Vector3(-37.25, 3.38, -126.52), false],
	[Vector3(-35.0, 3.38, -136.64), false], [Vector3(-35.0, 3.38, -134.02), false],
	[Vector3(-27.94, 3.38, -127.5), true],
]
const ANCHO := 0.93
const ALTO := 2.11

var nivel: Node3D
var lista: Array[AnimatableBody3D] = []


# `modelo` es la puerta que ya trae la casa (hay que pasarla antes de fundir las mallas).
func montar(modelo: MeshInstance3D) -> void:
	var caja := modelo.global_transform * modelo.get_aabb()
	var malla := Transform3D(modelo.global_basis, modelo.global_position - caja.get_center())
	for i in HUECOS.size():
		var hueco: Vector3 = HUECOS[i][0]
		var en_x: bool = HUECOS[i][1]
		var bisagra := Node3D.new()
		bisagra.rotation.y = 0.0 if en_x else -PI / 2.0
		var eje := Basis(Vector3.UP, bisagra.rotation.y) * Vector3.RIGHT
		bisagra.position = hueco - eje * ANCHO * 0.5
		add_child(bisagra)
		var hoja: AnimatableBody3D = Puerta.new()
		hoja.name = "puerta_%d" % i
		hoja.add_to_group("objetivo")
		hoja.indice = i
		hoja.centro = hueco
		hoja.collision_layer = 3  # estorba (1) y la ve el rayo de USAR (2)
		hoja.collision_mask = 0
		hoja.sync_to_physics = false
		hoja.position = Vector3(ANCHO * 0.5, ALTO * 0.5, 0)
		bisagra.add_child(hoja)
		var forma := CollisionShape3D.new()
		var cubo := BoxShape3D.new()
		cubo.size = Vector3(ANCHO, ALTO, 0.08)
		forma.shape = cubo
		hoja.add_child(forma)
		var visto := MeshInstance3D.new()
		visto.mesh = modelo.mesh
		visto.transform = Transform3D(Basis().scaled(Vector3(ANCHO / caja.size.x, ALTO / caja.size.y, 1.0))) * malla
		for s in modelo.mesh.get_surface_count():
			visto.set_surface_override_material(s, modelo.get_active_material(s))
		hoja.add_child(visto)
		hoja.montar(bisagra)
		hoja.usada.connect(_usar)
		lista.append(hoja)


func _casa() -> Node:
	var net := get_tree().root.get_node_or_null("coop")
	return net.casa if net and net.en_partida and is_instance_valid(net.casa) else null


# Hacia dónde gira para alejarse de quien la abre.
func _signo(puerta: AnimatableBody3D, desde: Vector3) -> float:
	var normal := Basis(Vector3.UP, puerta.base) * Vector3.BACK
	return 1.0 if normal.dot(desde - puerta.centro) > 0.0 else -1.0


func _ocupada(puerta: AnimatableBody3D) -> bool:
	var cuerpos: Array = [nivel.player, nivel.enemy]
	var casa := _casa()
	if casa:
		cuerpos.append_array(casa.avatares.values())
	return cuerpos.any(func(c): return c.visible and c.global_position.distance_to(puerta.centro + Vector3.UP) < 0.75)


func _usar(puerta: AnimatableBody3D) -> void:
	if puerta.abierta and _ocupada(puerta):
		return
	var abrir: bool = not puerta.abierta
	var signo := _signo(puerta, nivel.player.global_position)
	var casa := _casa()
	if casa:
		casa.net._send({"k": "puerta", "i": puerta.indice, "a": abrir, "s": signo})
	aplicar(puerta.indice, abrir, signo, casa.net.me if casa else 0)


# `quien` es el jugador que la mueve; -1 si es el monstruo.
func aplicar(i: int, abrir: bool, signo: float, quien: int) -> void:
	if i < 0 or i >= lista.size() or lista[i].abierta == abrir:
		return
	var puerta := lista[i]
	var golpe := quien < 0
	puerta.poner(abrir, signo, golpe)
	var sonido := AudioStreamPlayer3D.new()
	sonido.stream = load("res://sounds/%s.mp3" % ("dragon-studio-door-closed-382707" if golpe or not abrir
		else "dragon-studio-opening-door-sfx-454240"))
	sonido.bus = &"sfx"
	sonido.unit_size = 6.0
	sonido.max_distance = 30.0
	sonido.position = puerta.centro + Vector3.UP
	add_child(sonido)
	sonido.finished.connect(sonido.queue_free)
	sonido.play()
	var casa := _casa()
	var yo: int = casa.net.me if casa else 0
	var voces := nivel.get_node_or_null("voces")
	if voces:
		voces.puerta(puerta.centro, quien == yo, golpe, abrir)
	var sustos := nivel.get_node_or_null("apariciones")
	if sustos and abrir and quien >= 0:
		sustos.al_abrir(puerta.centro, quien)


# El monstruo las abre al llegar. Decide quien lo simula (anfitrión o un jugador).
func _physics_process(_delta: float) -> void:
	var casa := _casa()
	if casa and not casa.es_anfitrion():
		return
	var enemy: CharacterBody3D = nivel.enemy
	if not enemy or not enemy.visible or enemy.killed:
		return
	for puerta in lista:
		if not puerta.abierta and enemy.global_position.distance_to(puerta.centro + Vector3.UP) < 1.5:
			var signo := _signo(puerta, enemy.global_position)
			if casa:
				casa.net._send({"k": "puerta", "i": puerta.indice, "a": true, "s": signo, "m": true})
			aplicar(puerta.indice, true, signo, -1)
