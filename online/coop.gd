extends Node
## Cooperativo online por WebSocket (relay: server/relay.py). Solo red y estado de la sala;
## las pantallas están en ui/lobby.gd. El anfitrión decide lo que pasa en la partida.

const CasaOnline = preload("res://online/casa_online.gd")
const Personaje = preload("res://script/personaje.gd")
const SERVER := "wss://pointy-earthen-museum.ngrok-free.dev/ws"
const PROTOCOLO := 2

signal cambiado

var ws: WebSocketPeer
var primero := {}
var me := 0
var host := 0
var codigo := ""
var jugadores := {}  # id -> {"name", "char", "ready"}
var estado_texto := ""
var conectando := 0.0
var en_partida := false
var casa: Node
var bailes := {}  # id -> está bailando en la sala


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS


func direccion() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--server="):
			return a.trim_prefix("--server=")
	if OS.has_feature("web"):  # la web se conecta al mismo sitio desde el que se cargó
		return str(JavaScriptBridge.eval("(location.protocol === 'https:' ? 'wss://' : 'ws://') + location.host + '/ws'", true))
	return SERVER


func crear(nombre: String, personaje: int) -> void:
	_abrir({"t": "create"}, nombre, personaje)


func unirse(sala: String, nombre: String, personaje: int) -> void:
	_abrir({"t": "join", "code": sala.to_upper().strip_edges()}, nombre, personaje)


func _abrir(msg: Dictionary, nombre: String, personaje: int) -> void:
	salir()
	msg.merge({"v": PROTOCOLO, "name": nombre.strip_edges(), "char": personaje})
	primero = msg
	ws = WebSocketPeer.new()
	if not OS.has_feature("web"):
		ws.handshake_headers = PackedStringArray(["ngrok-skip-browser-warning: 1"])
	conectando = 12.0
	estado_texto = "Conectando..."
	if ws.connect_to_url(direccion()) != OK:
		salir("No se puede conectar con el servidor")
	cambiado.emit()


func salir(motivo := "") -> void:
	if ws:
		ws.close()
	ws = null
	me = 0
	host = 0
	codigo = ""
	jugadores = {}
	bailes = {}
	primero = {}
	estado_texto = motivo
	if _cerrar_casa():
		_ir_a_la_sala()
	cambiado.emit()


func es_anfitrion() -> bool:
	return me != 0 and me == host


func personaje_de(id: int) -> int:
	return int(jugadores.get(id, {}).get("char", 0))


func nombre_de(id: int) -> String:
	return str(jugadores.get(id, {}).get("name", "jugador"))


func elegir(personaje: int) -> void:
	_raw({"t": "set", "char": personaje})


func listo(si: bool) -> void:
	_raw({"t": "set", "ready": si})


func bailar(si: bool) -> void:
	bailes[me] = si
	_send({"k": "baile", "on": si})
	cambiado.emit()


func todos_listos() -> bool:
	for id in jugadores:
		if id != host and not jugadores[id].ready:
			return false
	return true


func empezar() -> void:
	if es_anfitrion() and todos_listos():
		_raw({"t": "lock", "on": true})
		_send({"k": "start"})
		_jugar()


# Fin de la partida: se vuelve a la sala sin perder la conexión.
func terminar_partida() -> void:
	if not _cerrar_casa():
		return
	if es_anfitrion():
		_raw({"t": "lock", "on": false})
	_ir_a_la_sala()
	cambiado.emit()


func _jugar() -> void:
	en_partida = true
	get_tree().change_scene_to_file("res://scenes/cinematica.tscn")


func _cerrar_casa() -> bool:
	var habia := en_partida
	en_partida = false
	if is_instance_valid(casa):
		casa.terminado = true
		casa.queue_free()
	casa = null
	return habia


func _ir_a_la_sala() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().change_scene_to_file("res://ui/lobby.tscn")


func _raw(d: Dictionary) -> void:
	if ws and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify(d))


func _send(d: Dictionary, to := 0) -> void:
	_raw({"t": "msg", "to": to, "d": d})


func _process(delta: float) -> void:
	if not ws:
		return
	ws.poll()
	var abierto := ws.get_ready_state()
	if abierto == WebSocketPeer.STATE_OPEN and not primero.is_empty():
		_raw(primero)
		primero = {}
	# Se leen antes de mirar si se cerró: el último mensaje dice por qué.
	while ws and ws.get_available_packet_count() > 0:
		var d = JSON.parse_string(ws.get_packet().get_string_from_utf8())
		if d is Dictionary:
			_handle(d)
	if not ws:
		return
	if abierto == WebSocketPeer.STATE_CLOSED:
		var motivo := ws.get_close_reason()
		salir(motivo if motivo != "" else "Se perdió la conexión con el servidor")
		return
	if me == 0:
		conectando -= delta
		if conectando <= 0.0:
			salir("El servidor no responde")
			return
	if not en_partida:
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	if scene.name == "casa":
		get_tree().paused = false  # online no se puede pausar a los demás
		if not is_instance_valid(casa):
			casa = CasaOnline.new()
			add_child(casa)
			casa.iniciar(self, scene)
	elif is_instance_valid(casa) and scene.name == "main_menu":
		salir()  # "Menú principal" desde la pausa


func _pack(n: Node3D) -> Array:
	return [n.global_position.x, n.global_position.y, n.global_position.z, n.global_rotation.y]


func _handle(m: Dictionary) -> void:
	match m.get("t", ""):
		"joined":
			me = int(m.id)
			host = int(m.host)
			codigo = m.code
			estado_texto = ""
			_apuntar(m.players)
		"players":
			_apuntar(m.players)
			var fuera := int(m.get("left", 0))
			if fuera != 0 and is_instance_valid(casa):
				casa.fuera(fuera)
		"error":
			salir(str(m.get("reason", "Error")))
		"closed":
			salir(str(m.get("reason", "Sala cerrada")))
		"msg":
			var tipo: String = str(m.d.get("k", ""))
			var voz := get_tree().root.get_node_or_null("chat_voz")
			if tipo == "start" and int(m.from) == host:
				_jugar()
			elif tipo == "habla":
				if voz:
					voz.recibir(int(m.from), m.d)
			elif tipo == "saltar":
				var escena := get_tree().current_scene
				if escena and escena.has_method("voto_saltar"):
					escena.voto_saltar(int(m.from))
			elif tipo == "baile":
				bailes[int(m.from)] = bool(m.d.get("on", false))
				cambiado.emit()
			elif is_instance_valid(casa):
				casa.mensaje(int(m.from), m.d)


func _apuntar(lista: Array) -> void:
	var antes := jugadores.keys()
	jugadores = {}
	for j in lista:
		jugadores[int(j.id)] = {"name": str(j.name), "char": int(j.get("char", 0)), "ready": bool(j.get("ready", false))}
	# Quien acaba de entrar no sabe que estoy bailando: se lo repito.
	if bailes.get(me, false) and jugadores.keys().any(func(id): return not antes.has(id)):
		_send({"k": "baile", "on": true})
	cambiado.emit()
