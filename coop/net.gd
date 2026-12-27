extends Node
## WebSocket client for the relay. Works the same on Android, PC and browser.

signal joined
signal players_changed(left_id: int)
signal message(from: int, data: Dictionary)
signal failed(reason: String)

const PROTO := 1
const DEFAULT_SERVER := "wss://pointy-earthen-museum.ngrok-free.dev/ws"
const CFG := "user://coop.cfg"

var ws: WebSocketPeer
var pending: Dictionary = {}
var my_id := 0
var host_id := 0
var code := ""
var players: Dictionary = {}
var player_name := ""
var server_url := DEFAULT_SERVER
var last_error := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg := ConfigFile.new()
	if cfg.load(CFG) == OK:
		player_name = cfg.get_value("coop", "name", "")
		server_url = cfg.get_value("coop", "server", DEFAULT_SERVER)
	elif OS.has_feature("web"):
		# The browser build is served by the relay itself: reuse its address.
		var origin = JavaScriptBridge.eval("(location.protocol=='https:'?'wss://':'ws://')+location.host+'/ws'", true)
		if origin is String and not origin.contains("itch"):
			server_url = origin

func save_prefs() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("coop", "name", player_name)
	cfg.set_value("coop", "server", server_url)
	cfg.save(CFG)

func is_host() -> bool:
	return my_id != 0 and my_id == host_id

func create_room() -> void:
	_open({"t": "create", "v": PROTO, "name": player_name})

func join_room(room_code: String) -> void:
	_open({"t": "join", "v": PROTO, "name": player_name, "code": room_code.to_upper().strip_edges()})

func _open(first: Dictionary) -> void:
	leave()
	ws = WebSocketPeer.new()
	if not OS.has_feature("web"):
		ws.handshake_headers = PackedStringArray(["ngrok-skip-browser-warning: 1"])
	ws.inbound_buffer_size = 1 << 18
	ws.outbound_buffer_size = 1 << 18
	pending = first
	if ws.connect_to_url(server_url) != OK:
		_fail("Dirección del servidor no válida")

func leave() -> void:
	if ws:
		ws.close()
	ws = null
	pending = {}
	my_id = 0
	host_id = 0
	code = ""
	players = {}

func send(data: Dictionary, to: int = 0) -> void:
	_raw({"t": "msg", "to": to, "d": data})

func lock_room(on: bool) -> void:
	_raw({"t": "lock", "on": on})

func _raw(data: Dictionary) -> void:
	if ws and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify(data))

func _fail(reason: String) -> void:
	last_error = reason
	leave()
	failed.emit(reason)

func _process(_delta: float) -> void:
	if not ws:
		return
	ws.poll()
	var state := ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		if not pending.is_empty():
			_raw(pending)
			pending = {}
		while ws and ws.get_available_packet_count() > 0:
			_handle(ws.get_packet().get_string_from_utf8())
	elif state == WebSocketPeer.STATE_CLOSED:
		_fail("No se pudo conectar con el servidor" if my_id == 0 else "Conexión perdida")

func _handle(text: String) -> void:
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		return
	match data.get("t", ""):
		"joined":
			my_id = int(data.id)
			host_id = int(data.host)
			code = data.code
			_set_players(data.players)
			joined.emit()
		"players":
			_set_players(data.players)
			players_changed.emit(int(data.get("left", 0)))
		"msg":
			if typeof(data.get("d")) == TYPE_DICTIONARY:
				message.emit(int(data.from), data.d)
		"error", "closed":
			_fail(str(data.get("reason", "Error")))

func _set_players(list: Array) -> void:
	players = {}
	for p in list:
		players[int(p.id)] = str(p.name)
