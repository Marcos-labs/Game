extends Node
## Story mode driven only with fake finger events: godot res://tests/story_touch.tscn -- OUTDIR --touch

var out := ""

func _ready() -> void:
	if not has_meta("kept"):
		var keeper: Node = get_script().new()
		keeper.set_meta("kept", true)
		get_tree().root.add_child.call_deferred(keeper)
		return
	out = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/story_%s.png" % [out, label])

func _touch(pos: Vector2, pressed: bool, index := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = get_viewport().get_screen_transform() * pos
	e.pressed = pressed
	Input.parse_input_event(e)

func _drag(pos: Vector2, rel: Vector2, index := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = get_viewport().get_screen_transform() * pos
	e.relative = rel
	Input.parse_input_event(e)

func _tap(pos: Vector2) -> void:
	_touch(pos, true)
	await _wait(0.15)
	_touch(pos, false)
	await _wait(0.4)

func _run() -> void:
	get_tree().change_scene_to_file("res://post_process/pp_stack.tscn")
	await _wait(14.0)
	var p = get_tree().get_first_node_in_group("player")
	print("mode=", Touch.mode, " focused=", p.is_focused)
	var start: Vector3 = p.global_position
	_touch(Vector2(170, 480), true, 1)
	_drag(Vector2(170, 400), Vector2(0, -80), 1)
	await _wait(1.0)
	_touch(Vector2(170, 400), false, 1)
	print("walked=", snappedf(start.distance_to(p.global_position), 0.01))
	var yaw: float = p.target_rotation_y
	_touch(Vector2(700, 300), true, 2)
	_drag(Vector2(800, 300), Vector2(100, 0), 2)
	await _wait(0.2)
	_touch(Vector2(800, 300), false, 2)
	print("turned=", snappedf(yaw - p.target_rotation_y, 0.01))
	await _shot("walk")
	var chair = get_tree().current_scene.find_children("*", "Area3D", true, false).filter(
		func(a): return a.get_script() and a.get_script().resource_path.ends_with("chair.gd"))[0]
	p.sit_down(chair.cam_tgt)
	chair.comp.power_on()
	await _wait(3.0)
	print("mode=", Touch.mode, " sitting=", p.is_sitting)
	var desktop = get_tree().get_first_node_in_group("os_display")
	var icon = desktop.get_children().filter(func(c): return c is Button and c.get("icon_name") == "chat")[0]
	await _tap(icon.get_global_rect().get_center())
	var wins: Array = desktop.get_children().filter(func(c): return c is AppWindow)
	print("chat_window_open=", wins.size() > 0)
	await _wait(3.0)
	await _shot("computer")
	await _tap(Vector2(get_viewport().get_visible_rect().size.x - 70, 60))
	await _wait(1.0)
	print("stood_up=", not p.is_sitting)
	get_tree().quit()
