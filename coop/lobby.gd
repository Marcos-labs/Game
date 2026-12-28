extends Control
## Co-op lobby: name, server, create / join a room.

const GAME := "res://coop/game.tscn"
const MENU := "res://scenes/menu_stack.tscn"

var name_edit: LineEdit
var server_edit: LineEdit
var code_edit: LineEdit
var status: Label
var roster: Label
var code_label: Label
var form: Control
var room: Control
var start_btn: Button

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_preset(PRESET_FULL_RECT)
	theme = _make_theme()
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.03)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(620, 0)
	col.add_theme_constant_override("separation", 10)
	center.add_child(col)

	_label(col, "LA ÚLTIMA IMPRESIÓN", 58, Color(0.9, 0.2, 0.2))
	_label(col, "Cooperativo de terror · 2 a 4 jugadores", 26, Color(0.7, 0.7, 0.7))

	form = VBoxContainer.new()
	col.add_child(form)
	name_edit = _edit(form, "Tu nombre", Net.player_name)
	name_edit.max_length = 14
	server_edit = _edit(form, "Servidor", Net.server_url)
	_button(form, "Crear sala", _on_create)
	var row := HBoxContainer.new()
	form.add_child(row)
	code_edit = _edit(row, "CÓDIGO", "")
	code_edit.max_length = 4
	code_edit.size_flags_horizontal = SIZE_EXPAND_FILL
	_button(row, "Unirse", _on_join)

	room = VBoxContainer.new()
	room.visible = false
	col.add_child(room)
	code_label = _label(room, "", 64, Color.WHITE)
	_label(room, "Comparte este código con tus amigos", 24, Color(0.6, 0.6, 0.6))
	roster = _label(room, "", 32, Color(0.85, 0.85, 0.6))
	start_btn = _button(room, "Empezar", _on_start)

	status = _label(col, Net.last_error, 24, Color(1, 0.5, 0.4))
	_button(col, "Volver", _on_back)
	Net.last_error = ""

	Net.joined.connect(_refresh)
	Net.players_changed.connect(func(_l): _refresh())
	Net.failed.connect(_on_failed)
	Net.message.connect(_on_message)
	if Net.my_id != 0:
		_refresh()

func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = load("res://assets/VT323-Regular.ttf")
	t.default_font_size = 30
	return t

func _label(parent: Node, text: String, size_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _edit(parent: Node, hint: String, value: String) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = hint
	e.text = value
	e.custom_minimum_size = Vector2(0, 52)
	parent.add_child(e)
	return e

func _button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(200, 56)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _store() -> void:
	Net.player_name = name_edit.text.strip_edges()
	Net.server_url = server_edit.text.strip_edges()
	if Net.server_url.is_empty():
		Net.server_url = Net.DEFAULT_SERVER
	Net.save_prefs()

func _on_create() -> void:
	_store()
	status.text = "Conectando..."
	Net.create_room()

func _on_join() -> void:
	_store()
	if code_edit.text.length() != 4:
		status.text = "El código tiene 4 caracteres"
		return
	status.text = "Conectando..."
	Net.join_room(code_edit.text)

func _refresh() -> void:
	form.visible = false
	room.visible = true
	status.text = ""
	code_label.text = Net.code
	var lines := PackedStringArray()
	for id in Net.players:
		var tag := " (anfitrión)" if id == Net.host_id else ""
		var me := " (tú)" if id == Net.my_id else ""
		lines.append("%s%s%s" % [Net.players[id], tag, me])
	roster.text = "\n".join(lines)
	start_btn.visible = Net.is_host()
	start_btn.disabled = Net.players.size() < 2
	start_btn.text = "Empezar" if Net.players.size() >= 2 else "Esperando a 1 más..."

func _on_failed(reason: String) -> void:
	Net.last_error = ""
	status.text = reason
	form.visible = true
	room.visible = false

func _on_start() -> void:
	if not Net.is_host() or Net.players.size() < 2:
		return
	Net.lock_room(true)
	var start := {"k": "start", "seed": randi()}
	Net.send(start)
	_launch(start.seed)

func _on_message(from: int, data: Dictionary) -> void:
	if from == Net.host_id and data.get("k") == "start":
		_launch(int(data.seed))

func _launch(map_seed: int) -> void:
	get_tree().set_meta("coop_seed", map_seed)
	get_tree().change_scene_to_file(GAME)

func _on_back() -> void:
	Net.leave()
	get_tree().change_scene_to_file(MENU)
