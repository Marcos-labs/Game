extends CanvasLayer
## On-screen controls for phones. Works for the story mode and the co-op mode by
## pressing the same input actions the keyboard does.
## Run the game on a PC with `-- --touch` to try them with the mouse.

const STICK_RADIUS := 90.0

var active := false
var pad: Control
var font: Font
var stick_finger := -1
var stick_origin := Vector2.ZERO
var stick := Vector2.ZERO
var look_finger := -1
var held: Dictionary = {}      # finger -> button id
var buttons: Array = []        # {id, label, action, pos, r, toggle}
var toggled: Dictionary = {}
var mode := "none"

func _enter_tree() -> void:
	_add_action("c_use", MOUSE_BUTTON_LEFT, KEY_NONE)
	_add_action("c_sprint", 0, KEY_SHIFT)
	_add_action("c_drop", 0, KEY_Q)
	_add_action("c_light", MOUSE_BUTTON_RIGHT, KEY_F)
	_add_action("c_ping", 0, KEY_G)
	_add_action("c_crouch", 0, KEY_C)
	_add_action("c_swap", 0, KEY_R)

func _add_action(action: String, mouse: int, key: int) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	if mouse:
		var m := InputEventMouseButton.new()
		m.button_index = mouse
		InputMap.action_add_event(action, m)
	if key:
		var k := InputEventKey.new()
		k.physical_keycode = key
		InputMap.action_add_event(action, k)

func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	active = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") \
		or "--touch" in OS.get_cmdline_user_args()
	set_process(active)
	set_process_input(active)
	if not active:
		return
	# A finger emulates the left mouse button, which would grab or use things
	# every time the screen is touched.
	for action in ["pick_up", "c_use", "c_light"]:
		for e in InputMap.action_get_events(action):
			if e is InputEventMouseButton:
				InputMap.action_erase_event(action, e)
	get_tree().quit_on_go_back = false
	font = load("res://assets/VT323-Regular.ttf")
	pad = Control.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.draw.connect(_draw_pad)
	add_child(pad)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and active:
		Input.action_press("escape")
		get_tree().create_timer(0.1).timeout.connect(Input.action_release.bind("escape"))

func _current_mode() -> String:
	var coop := get_tree().get_first_node_in_group("coop_local")
	if coop:
		var game = coop.game
		return "none" if game.over else "coop"
	var p := get_tree().get_first_node_in_group("player")
	if p and "is_sitting" in p:
		return "seated" if p.is_sitting or p.is_focused else "story"
	return "none"

func _layout() -> void:
	var s := pad.size
	var list: Array = []
	var add := func(id: String, label: String, action: String, x: float, y: float, r: float, toggle := false):
		list.append({"id": id, "label": label, "action": action, "pos": Vector2(x, y), "r": r, "toggle": toggle})
	match mode:
		"story":
			add.call("use", "E", "interact", s.x - 100, s.y - 110, 56.0)
			add.call("grab", "AGARRAR", "pick_up", s.x - 240, s.y - 80, 52.0)
			add.call("rotate", "GIRAR", "rotate", s.x - 100, s.y - 250, 44.0)
			add.call("photo", "FOTO", "photo", s.x - 230, s.y - 200, 44.0)
		"seated":
			add.call("back", "SALIR", "escape", s.x - 70, 60, 44.0)
		"coop":
			add.call("interact", "MANO", "interact", s.x - 100, s.y - 110, 62.0)
			add.call("use", "USAR", "c_use", s.x - 245, s.y - 85, 56.0)
			add.call("sprint", "CORRER", "c_sprint", s.x - 90, s.y - 260, 50.0, true)
			add.call("light", "LUZ", "c_light", s.x - 220, s.y - 215, 44.0)
			add.call("drop", "SOLTAR", "c_drop", s.x - 370, s.y - 60, 40.0)
			add.call("ping", "GRITAR", "c_ping", s.x - 70, 70, 46.0)
			add.call("crouch", "AGACHAR", "c_crouch", s.x - 90, s.y - 390, 40.0)
			add.call("swap", "CAMBIAR", "c_swap", s.x - 200, s.y - 330, 36.0)
	buttons = list

func _process(_delta: float) -> void:
	var now := _current_mode()
	if now != mode:
		_release_all()
		mode = now
	_layout()
	pad.visible = mode != "none"
	pad.queue_redraw()

func _release_all() -> void:
	for b in buttons:
		Input.action_release(b.action)
	held.clear()
	toggled.clear()
	stick_finger = -1
	look_finger = -1
	_set_stick(Vector2.ZERO)

func _walking() -> bool:
	return mode == "story" or mode == "coop"

func _input(event: InputEvent) -> void:
	if mode == "none":
		return
	if event is InputEventScreenTouch:
		var pos: Vector2 = event.position
		if event.pressed:
			for b in buttons:
				if pos.distance_to(b.pos) <= b.r * 1.15:
					held[event.index] = b
					_press(b)
					return
			if not _walking():
				return
			if pos.x < pad.size.x * 0.4 and stick_finger < 0:
				stick_finger = event.index
				stick_origin = pos
			elif look_finger < 0:
				look_finger = event.index
		else:
			if held.has(event.index):
				var b: Dictionary = held[event.index]
				held.erase(event.index)
				if not b.toggle:
					Input.action_release(b.action)
			if event.index == stick_finger:
				stick_finger = -1
				_set_stick(Vector2.ZERO)
			if event.index == look_finger:
				look_finger = -1
	elif event is InputEventScreenDrag:
		if event.index == stick_finger:
			_set_stick((event.position - stick_origin).limit_length(STICK_RADIUS) / STICK_RADIUS)
		elif event.index == look_finger:
			_look(event.relative)

func _press(b: Dictionary) -> void:
	if b.toggle:
		toggled[b.id] = not toggled.get(b.id, false)
		if toggled[b.id]:
			Input.action_press(b.action)
		else:
			Input.action_release(b.action)
	else:
		Input.action_press(b.action)

func _set_stick(v: Vector2) -> void:
	stick = v
	for pair in [["left", -v.x], ["right", v.x], ["forward", -v.y], ["back", v.y]]:
		if pair[1] > 0.12:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])

func _look(relative: Vector2) -> void:
	var coop := get_tree().get_first_node_in_group("coop_local")
	if coop:
		coop.look(relative * 1.6)
		return
	var motion := InputEventMouseMotion.new()
	motion.relative = relative * 1.6
	get_tree().call_group("player", "_handle_look_input", motion)

func _draw_pad() -> void:
	for b in buttons:
		var on: bool = toggled.get(b.id, false) or held.values().any(func(h): return h.id == b.id)
		pad.draw_circle(b.pos, b.r, Color(1, 1, 1, 0.3 if on else 0.12))
		pad.draw_arc(b.pos, b.r, 0, TAU, 40, Color(1, 1, 1, 0.55), 2.0)
		var size_px := 40 if str(b.label).length() < 3 else 24
		var width: float = font.get_string_size(b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		pad.draw_string(font, b.pos + Vector2(-width / 2.0, size_px * 0.32), b.label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(1, 1, 1, 0.9))
	if _walking():
		var centre := stick_origin if stick_finger >= 0 else Vector2(170, pad.size.y - 160)
		pad.draw_arc(centre, STICK_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.35), 3.0)
		pad.draw_circle(centre + stick * STICK_RADIUS, 36.0, Color(1, 1, 1, 0.3))
