extends CanvasLayer
## Controles táctiles. Prueba en PC con: -- --touch

var stick := -1
var look := -1
var origin := Vector2.ZERO

func _ready() -> void:
	layer = 90
	process_mode = PROCESS_MODE_ALWAYS
	if not (OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or "--touch" in OS.get_cmdline_user_args()):
		queue_free()
		return
	var names := {"interact": "USAR", "flashlight": "LUZ", "run": "CORRER", "crouch": "AGACHAR", "ui_accept": "SALTAR", "paused": "II"}
	var i := 0
	for action in names:
		var b := TouchScreenButton.new()
		var shape := CircleShape2D.new()
		shape.radius = 55
		b.shape = shape
		b.action = action
		var t := Label.new()
		t.text = names[action]
		t.position = Vector2(-35, -12)
		b.add_child(t)
		b.set_meta("slot", i)
		add_child(b)
		i += 1

func _process(_d: float) -> void:
	var scene := get_tree().current_scene
	var playing := scene != null and scene.name in ["world", "casa"] and not get_tree().paused
	Input.emulate_mouse_from_touch = not playing
	var s := get_viewport().get_visible_rect().size
	for b in get_children():
		var n: int = b.get_meta("slot")
		b.position = Vector2(s.x - 80 - (n % 2) * 130, s.y - 80 - (n / 2) * 130) if n < 5 else Vector2(s.x - 70, 70)
		b.visible = playing

func _input(e: InputEvent) -> void:
	var half := get_viewport().get_visible_rect().size.x * 0.4
	if e is InputEventScreenTouch:
		if e.pressed and e.position.x < half:
			stick = e.index
			origin = e.position
		elif e.pressed:
			look = e.index
		elif e.index == stick:
			stick = -1
			_move(Vector2.ZERO)
		elif e.index == look:
			look = -1
	elif e is InputEventScreenDrag:
		if e.index == stick:
			_move((e.position - origin).limit_length(90) / 90)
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
