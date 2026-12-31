extends CanvasLayer
## Controles táctiles. Prueba en PC con: -- --touch

var stick := -1
var look := -1
var origin := Vector2.ZERO
var base := Panel.new()
var knob := Panel.new()
const RADIUS := 90.0

func _ready() -> void:
	layer = 90
	process_mode = PROCESS_MODE_ALWAYS
	if not (DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or "--touch" in OS.get_cmdline_user_args()):
		queue_free()
		return
	for c in [[base, RADIUS, 0.18], [knob, 42.0, 0.55]]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(1, 1, 1, c[2])
		style.set_corner_radius_all(int(c[1]))
		c[0].add_theme_stylebox_override("panel", style)
		c[0].size = Vector2.ONE * c[1] * 2
		c[0].mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c[0])
	var names := {"interact": "USAR", "flashlight": "LUZ", "run": "CORRER", "crouch": "AGACHAR", "ui_accept": "SALTAR", "paused": "II"}
	var i := 0
	for action in names:
		var b := TouchScreenButton.new()
		var shape := CircleShape2D.new()
		shape.radius = 55
		b.shape = shape
		b.action = action
		var face := Panel.new()
		var round_style := StyleBoxFlat.new()
		round_style.bg_color = Color(0, 0, 0, 0.4)
		round_style.border_color = Color(1, 1, 1, 0.45)
		round_style.set_border_width_all(3)
		round_style.set_corner_radius_all(55)
		face.add_theme_stylebox_override("panel", round_style)
		face.position = Vector2(-55, -55)
		face.size = Vector2(110, 110)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(face)
		var t := Label.new()
		t.text = names[action]
		t.position = Vector2(-35, -12)
		b.add_child(t)
		b.set_meta("slot", i)
		add_child(b)
		i += 1

func _process(_d: float) -> void:
	var scene := get_tree().current_scene
	var playing := scene != null and scene.name in ["world", "casa"] and not get_tree().paused and not _menu_abierto(scene)
	if not playing and (stick != -1 or look != -1):  # que nada se quede pulsado detrás del menú
		stick = -1
		look = -1
		_move(Vector2.ZERO)
	Input.emulate_mouse_from_touch = not playing
	var s := get_viewport().get_visible_rect().size
	if stick == -1 or not playing:
		origin = Vector2(150, s.y - 150)
		knob.position = origin - knob.size / 2
	base.position = origin - base.size / 2
	base.visible = playing
	knob.visible = playing
	for b in get_children():
		if not b is TouchScreenButton:
			continue
		var n: int = b.get_meta("slot")
		b.position = Vector2(s.x - 80 - (n % 2) * 130, s.y - 80 - (n / 2) * 130) if n < 5 else Vector2(70, 70)
		b.visible = playing

# Online el juego no se detiene al pausar: se mira si hay un menú en pantalla.
func _menu_abierto(scene: Node) -> bool:
	var ui := scene.get_node_or_null("player/player_ui")
	if ui == null:
		return false
	for menu in ["pause_menu", "settings", "controls", "safe_ui"]:
		if ui.get_node(menu).visible:
			return true
	return false

func _input(e: InputEvent) -> void:
	var half := get_viewport().get_visible_rect().size.x * 0.4
	if e is InputEventScreenTouch:
		if e.pressed and e.position.x < half and e.position.y > 120:
			stick = e.index
			origin = e.position
			knob.position = origin - knob.size / 2
		elif e.pressed:
			look = e.index
		elif e.index == stick:
			stick = -1
			_move(Vector2.ZERO)
		elif e.index == look:
			look = -1
	elif e is InputEventScreenDrag:
		if e.index == stick:
			var v: Vector2 = (e.position - origin).limit_length(RADIUS)
			knob.position = origin + v - knob.size / 2
			_move(v / RADIUS)
		elif e.index == look and not get_tree().paused:
			var cam := get_viewport().get_camera_3d()
			if cam and cam.name == "fp_camera":
				cam.get_parent().rotate_y(-e.relative.x * 0.005)
				cam.rotation.x = clamp(cam.rotation.x - e.relative.y * 0.005, -1.5, 1.5)

func _move(v: Vector2) -> void:
	for p in [["left", -v.x], ["right", v.x], ["move_forward", -v.y], ["move_backward", v.y]]:
		if p[1] > 0.0:
			Input.action_press(p[0], p[1])
		else:
			Input.action_release(p[0])
