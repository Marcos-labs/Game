extends CanvasLayer
const CasaOnline = preload("res://online/casa_online.gd")
## Cooperativo online por WebSocket (relay: server/relay.py de la rama movil-multijugador).
## El anfitrión mueve al monstruo; los demás reciben su posición.

const SERVER := "wss://pointy-earthen-museum.ngrok-free.dev/ws"
var ws: WebSocketPeer
var first := {}
var me := 0
var host := 0
var mates := {}
var nombres := {}  # id -> nombre del jugador
var casa: Node
var apodo := LineEdit.new()
var world: Node
var tick := 0.0
var panel := VBoxContainer.new()
var url := LineEdit.new()
var code := LineEdit.new()
var info := Label.new()
var toggle := Button.new()

func _ready() -> void:
	layer = 80
	process_mode = PROCESS_MODE_ALWAYS
	toggle.text = "ONLINE"
	toggle.position = Vector2(20, 20)
	toggle.pressed.connect(func(): panel.visible = not panel.visible)
	add_child(toggle)
	panel.position = Vector2(20, 70)
	panel.custom_minimum_size.x = 420
	panel.visible = false
	add_child(panel)
	url.text = SERVER
	code.placeholder_text = "Código de sala"
	apodo.placeholder_text = "Tu nombre"
	apodo.max_length = 14
	for c in [url, apodo, code, info]:
		panel.add_child(c)
	_button("Crear sala", func(): _open({"t": "create"}))
	_button("Unirse", func(): _open({"t": "join", "code": code.text.to_upper().strip_edges()}))
	_button("Empezar: casa abandonada (anfitrión)", _start.bind("casa"))
	_button("Empezar: nivel original (anfitrión)", _start.bind("world"))

func _button(text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	panel.add_child(b)

func _open(msg: Dictionary) -> void:
	_leave("Conectando...")
	var mio := apodo.text.strip_edges()
	msg.merge({"v": 1, "name": mio if mio != "" else "jugador"})
	first = msg
	ws = WebSocketPeer.new()
	if not OS.has_feature("web"):
		ws.handshake_headers = PackedStringArray(["ngrok-skip-browser-warning: 1"])
	if ws.connect_to_url(url.text) != OK:
		_leave("Dirección no válida")

func _leave(why: String) -> void:
	if ws:
		ws.close()
	ws = null
	me = 0
	info.text = why
	if is_instance_valid(casa):
		var cortada: bool = not casa.terminado
		casa.queue_free()
		casa = null
		if cortada:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			get_tree().change_scene_to_file("res://ui/main_menu.tscn")

func _raw(d: Dictionary) -> void:
	if ws and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify(d))

func _send(d: Dictionary, to := 0) -> void:
	_raw({"t": "msg", "to": to, "d": d})

func _start(nivel: String) -> void:
	if me != 0 and me == host:
		_raw({"t": "lock", "on": true})
		_send({"k": "start", "l": nivel})
		_play(nivel)

func _play(nivel: String) -> void:
	panel.visible = false
	var escena := "abandoned_house" if nivel == "casa" else "world"
	get_tree().change_scene_to_file("res://scenes/%s.tscn" % escena)

func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	toggle.visible = scene != null and scene.name == "main_menu"
	if not toggle.visible:
		panel.visible = false
	if not ws:
		return
	ws.poll()
	if ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		_leave("Sin conexión")
		return
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	if not first.is_empty():
		_raw(first)
		first = {}
	while ws and ws.get_available_packet_count() > 0:
		var d = JSON.parse_string(ws.get_packet().get_string_from_utf8())
		if d is Dictionary:
			_handle(d)
	if me == 0 or scene == null:
		return
	if scene.name == "casa":
		get_tree().paused = false  # online no se puede pausar a los demás
		if not is_instance_valid(casa):
			casa = CasaOnline.new()
			add_child(casa)
			casa.iniciar(self, scene)
		return
	if is_instance_valid(casa):  # la partida en la casa ha terminado
		casa.terminado = true
		_leave("Partida terminada")
		return
	if scene.name != "world":
		if world and scene.name == "ending":
			_send({"k": "end"})
		if scene.name != "":
			world = null
			mates = {}
		return
	get_tree().paused = false  # online no se puede pausar a los demás
	if world != scene:
		world = scene
		mates = {}
		var p: Node3D = world.get_node("player")
		p.set_meta("spawn", p.global_position)
		var cast := world.get_node("enemy").get_node("killcast/killcast") as RayCast3D
		cast.collision_mask = 0  # las capturas las decide este script
		if me != host:
			world.get_node("enemy").set_physics_process(false)
			world.get_node("enemy").set_process(false)
			_send({"k": "hello"}, host)
	var player: Node3D = world.get_node("player")
	if Input.is_action_just_pressed("interact"):
		var ray := player.find_children("*", "RayCast3D", true, false)[0] as RayCast3D
		var hit := ray.get_collider() as Node
		if hit:
			_send({"k": "use", "p": str(world.get_path_to(hit))})
	tick += delta
	if tick < 0.07:
		return
	tick = 0.0
	var enemy: Node3D = world.get_node("enemy")
	_send({"k": "pos", "p": _pack(player)})
	if me == host:
		_send({"k": "enemy", "p": _pack(enemy), "v": enemy.visible, "a": enemy.monster.anim.current_animation})
		_hunt(enemy, player)
	elif enemy.visible:
		_send({"k": "wake"}, host)

func _hunt(enemy: Node3D, player: Node3D) -> void:
	if not enemy.visible:
		return
	for id in [me] + mates.keys():
		var target: Node3D = player if id == me else mates[id]
		var dist := enemy.global_position.distance_to(target.global_position)
		var q := PhysicsRayQueryParameters3D.create(enemy.global_position + Vector3.UP, target.global_position, 0xFFFFFFFF, [enemy.get_rid()])
		var seen := enemy.get_world_3d().direct_space_state.intersect_ray(q)
		var clear: bool = seen.is_empty() or seen.collider == player
		if dist < 1.8 and clear:
			enemy.chasing = false
			enemy.pick_destination()
			if id == me:
				_caught()
			else:
				_send({"k": "caught"}, id)
		elif id != me and dist < 10.0 and clear and not enemy.chasing:
			enemy.chasing = true
			enemy.destination = target
			enemy.monster.play_run()

func _caught() -> void:
	var player: Node3D = world.get_node("player")
	world.get_node("enemy/jumpscare").play()
	player.global_position = player.get_meta("spawn", player.global_position)

func _pack(n: Node3D) -> Array:
	return [n.global_position.x, n.global_position.y, n.global_position.z, n.global_rotation.y]

func _place(n: Node3D, a: Array) -> void:
	n.global_position = Vector3(a[0], a[1], a[2])
	n.global_rotation.y = a[3]

func _handle(m: Dictionary) -> void:
	match m.get("t", ""):
		"joined":
			me = int(m.id)
			host = int(m.host)
			_apuntar(m.players)
			info.text = "Sala %s · %d jugador(es)" % [m.code, m.players.size()]
		"players":
			_apuntar(m.players)
			info.text = info.text.get_slice(" · ", 0) + " · %d jugador(es)" % m.players.size()
			var left := int(m.get("left", 0))
			if is_instance_valid(casa) and left != 0:
				casa.fuera(left)
			if mates.has(left):
				mates[left].queue_free()
				mates.erase(left)
		"error", "closed":
			_leave(str(m.get("reason", "Error")))
		"msg":
			_message(int(m.from), m.d)

func _message(from: int, d: Dictionary) -> void:
	if d.k == "start":
		_play(d.get("l", "world"))
		return
	if is_instance_valid(casa):
		casa.mensaje(from, d)
		return
	if not is_instance_valid(world):
		return
	match d.k:
		"pos":
			if not mates.has(from):
				var mate := MeshInstance3D.new()
				mate.mesh = CapsuleMesh.new()
				world.add_child(mate)
				mates[from] = mate
			_place(mates[from], d.p)
		"enemy":
			var enemy: Node3D = world.get_node("enemy")
			_place(enemy, d.p)
			enemy.visible = d.v
			if d.a != "" and enemy.monster.anim.current_animation != d.a:
				enemy.monster.anim.play(d.a, 0.2)
		"wake":
			var enemy: Node3D = world.get_node("enemy")
			enemy.visible = true
			enemy.process_mode = PROCESS_MODE_INHERIT
		"caught":
			_caught()
		"hello":
			var key: Node3D = world.get_node("code_paper")
			_send({"k": "setup", "code": world.get_node("player/player_ui").safe_password, "p": _pack(key)}, from)
		"setup":
			world.get_node("player/player_ui").safe_password = d.code
			var paper: Node3D = world.get_node("code_paper")
			paper.get_node("code_text").mesh.text = d.code
			_place(paper, d.p)
		"use":
			_use(world.get_node_or_null(d.p))
		"end":
			get_tree().change_scene_to_file("res://scenes/ending.tscn")

func _use(hit: Node) -> void:
	if hit == null:
		return
	match str(hit.name):
		"door", "drawer":
			var n := hit.get_parent().get_parent()
			if hit.name == "door":
				n = n.get_parent()
			n.toggle_door()
		"light_switch":
			hit.get_parent().toggle_light()
		"door_bell":
			hit.get_parent().ring_bell()
		"money":
			hit.get_parent().interact()
		"key":
			hit.pickup_key()

func _apuntar(lista: Array) -> void:
	nombres = {}
	for j in lista:
		nombres[int(j.id)] = str(j.name)
