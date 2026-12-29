extends CanvasLayer
## Autoload "TouchControls": on-screen stick, look area and buttons for phones.
## Added by the unofficial mobile port (Marcos-labs, December 2026). GPL-3.0.

const STICK_R := 110.0
const LOOK_GAIN := 1.5
const MOVES := ["move_left", "move_right", "move_forward", "move_back"]

var active := false
var aim_held := false

var _pad: Control
var _stick_id := -1
var _stick_at := Vector2.ZERO
var _stick_vec := Vector2.ZERO
var _look_id := -1
var _held := {}          # finger -> button id
var _sprint := false
var _drawer := false
var _buttons: Array = []


func _ready() -> void:
	active = MobileProfile.active()
	if not active:
		set_process(false)
		set_process_input(false)
		return
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.content_scale_factor = 1.15
	get_tree().root.mesh_lod_threshold = 4.0
	_pad = Control.new()
	_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.draw.connect(_draw_pad)
	add_child(_pad)


func _node(group: String) -> Node:
	return get_tree().get_first_node_in_group(group)


## "play", "sheet" (a diegetic overlay is open), "locked" (cutscene) or "" (menus).
func _mode() -> String:
	var player := _node("dr_player")
	if player == null:
		return ""
	var pause := _node("dr_pause")
	if get_tree().paused or (pause != null and pause.get("is_open") == true):
		return ""
	var ui := _node("dr_ui")
	if ui != null and int(ui.get("active_sheet")) != 0:
		return "sheet"
	return "locked" if player.get("controls_locked") == true else "play"


func _layout(mode: String) -> Array:
	var s := _pad.size
	var out: Array = []
	var add := func(id: String, label: String, pos: Vector2, r := 48.0): out.append([id, label, pos, r])
	if mode == "locked":
		add.call("skip", "SALTAR ▶", Vector2(s.x - 110, s.y - 90), 66.0)
		add.call("pause", "II", Vector2(s.x - 60, 56), 34.0)
		return out
	if mode == "sheet":
		add.call("close", "CERRAR", Vector2(s.x - 70, 62), 52.0)
		return out
	add.call("primary", "ATACAR", Vector2(s.x - 122, s.y - 150), 70.0)
	add.call("interact", "USAR", Vector2(s.x - 262, s.y - 96), 58.0)
	add.call("jump", "SALTAR", Vector2(s.x - 68, s.y - 296))
	add.call("aim", "APUNTAR", Vector2(s.x - 190, s.y - 278))
	add.call("crouch", "AGACHAR", Vector2(s.x - 300, s.y - 214))
	add.call("sprint", "CORRER", Vector2(s.x - 394, s.y - 90))
	add.call("light", "LUZ", Vector2(s.x - 68, s.y - 400), 40.0)
	add.call("pause", "II", Vector2(s.x - 52, 50), 32.0)
	add.call("bag", "MOCHILA", Vector2(s.x - 140, 52), 40.0)
	add.call("map", "MAPA", Vector2(s.x - 232, 52), 40.0)
	add.call("more", "MÁS", Vector2(s.x - 324, 52), 40.0)
	if _drawer:
		var extra := [["logbook", "DIARIO"], ["radio", "RADIO"], ["compass", "BRÚJULA"], ["reload", "RECARGAR"],
			["flare", "BENGALA"], ["throw", "LANZAR"], ["place", "COLOCAR"], ["blaze", "MARCAR"],
			["duffel", "PETATE"], ["ruck", "MORRAL"], ["view", "VISTA"],
			["q1", "1"], ["q2", "2"], ["q3", "3"], ["q4", "4"]]
		for i in extra.size():
			add.call(extra[i][0], extra[i][1], Vector2(s.x - 170 - (i % 5) * 96, 148 + (i / 5) * 96), 40.0)
	return out


const ACTIONS := {
	"interact": "interact", "jump": "jump", "crouch": "crouch_toggle", "light": "toggle_flashlight",
	"bag": "toggle_inventory", "map": "toggle_map", "close": "ui_sheet_close",
	"logbook": "toggle_logbook", "radio": "toggle_radio", "compass": "toggle_compass",
	"flare": "throw_flare", "throw": "throw_item", "place": "place_item", "blaze": "carve_blaze",
	"duffel": "toggle_duffel", "ruck": "toggle_rucksack", "view": "toggle_first_person",
	"q1": "quick_slot_1", "q2": "quick_slot_2", "q3": "quick_slot_3", "q4": "quick_slot_4",
}


func _process(_delta: float) -> void:
	# a phone has no pointer to capture
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var mode := _mode()
	if mode != "play":
		_release_stick()
		aim_held = false
	_buttons = _layout(mode) if mode != "" else []
	_pad.queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var at: Vector2 = event.position
		if not event.pressed:
			_lift(event.index)
			return
		for b in _buttons:
			if at.distance_to(b[2]) <= b[3] + 8.0:
				_held[event.index] = b[0]
				_press(b[0])
				return
		if _mode() != "play":
			return
		if at.x < _pad.size.x * 0.42 and at.y > _pad.size.y * 0.28 and _stick_id < 0:
			_stick_id = event.index
			_stick_at = at
			_stick_vec = Vector2.ZERO
		elif _look_id < 0:
			_look_id = event.index
	elif event is InputEventScreenDrag:
		if event.index == _stick_id:
			_stick_vec = ((event.position - _stick_at) / STICK_R).limit_length(1.0)
			_apply_stick()
		elif event.index == _look_id or _held.get(event.index, "") in ["primary", "aim"]:
			var player := _node("dr_player")
			if player != null:
				player.apply_touch_look(event.relative * LOOK_GAIN)


func _lift(finger: int) -> void:
	if finger == _stick_id:
		_release_stick()
	if finger == _look_id:
		_look_id = -1
	var id: String = _held.get(finger, "")
	_held.erase(finger)
	if ACTIONS.has(id):
		_send(ACTIONS[id], false)
	elif id == "aim":
		aim_held = false


func _press(id: String) -> void:
	if ACTIONS.has(id):
		_send(ACTIONS[id], true)
		if _drawer and id not in ["q1", "q2", "q3", "q4"]:
			_drawer = false
		return
	var weapon := _node("dr_weapon")
	var interaction := _node("dr_interaction")
	match id:
		"primary":
			if weapon != null and weapon._equipped_weapon() != "":
				weapon.try_fire()
			elif interaction != null:
				interaction.use_equipped_item()
		"aim":
			aim_held = true
		"reload":
			_drawer = false
			if weapon != null:
				weapon.start_reload()
		"sprint":
			_sprint = not _sprint
			_apply_stick()
		"more":
			_drawer = not _drawer
		"pause":
			_key(KEY_ESCAPE)
		"skip":
			_key(KEY_SPACE)


func _send(action: String, pressed: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = pressed
	e.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(e)


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)


func _apply_stick() -> void:
	var v := _stick_vec
	var strengths := [-v.x, v.x, -v.y, v.y]
	for i in 4:
		if strengths[i] > 0.18:
			Input.action_press(MOVES[i], minf(strengths[i], 1.0))
		else:
			Input.action_release(MOVES[i])
	if _sprint and v.length() > 0.5:
		Input.action_press("sprint")
	else:
		Input.action_release("sprint")


func _release_stick() -> void:
	if _stick_id < 0:
		return
	_stick_id = -1
	_stick_vec = Vector2.ZERO
	_apply_stick()


func _draw_pad() -> void:
	var font := ThemeDB.fallback_font
	for b in _buttons:
		var on: bool = b[0] in _held.values() or (b[0] == "sprint" and _sprint) or (b[0] == "more" and _drawer)
		_pad.draw_circle(b[2], b[3], Color(0.95, 0.7, 0.25, 0.45) if on else Color(0.03, 0.04, 0.05, 0.42))
		_pad.draw_arc(b[2], b[3], 0.0, TAU, 40, Color(0.85, 0.88, 0.9, 0.5), 2.0, true)
		var size := 17 if b[1].length() > 2 else 24
		_pad.draw_string(font, b[2] + Vector2(-b[3], size * 0.36), b[1], HORIZONTAL_ALIGNMENT_CENTER, b[3] * 2.0, size, Color(0.93, 0.93, 0.9, 0.9))
	if _mode() == "play":
		var base := _stick_at if _stick_id >= 0 else Vector2(190, _pad.size.y - 180)
		_pad.draw_arc(base, STICK_R, 0.0, TAU, 48, Color(0.85, 0.88, 0.9, 0.35), 3.0, true)
		_pad.draw_circle(base + _stick_vec * STICK_R, 46.0, Color(0.85, 0.88, 0.9, 0.35))
