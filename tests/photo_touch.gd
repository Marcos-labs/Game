extends Node
## Fresh install: take the photo of a printed model and attach it with single taps.
## godot res://tests/photo_touch.tscn -- --touch   (needs a display)

func _ready() -> void:
	if not has_meta("kept"):
		var keeper: Node = get_script().new()
		keeper.set_meta("kept", true)
		get_tree().root.add_child.call_deferred(keeper)
		return
	_run.call_deferred()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _tap(pos: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = get_viewport().get_screen_transform() * pos
		e.pressed = pressed
		Input.parse_input_event(e)
		await _wait(0.15)
	await _wait(0.6)

func _run() -> void:
	GameFiles.reset()
	get_tree().change_scene_to_file("res://post_process/pp_stack.tscn")
	await _wait(14.0)
	var p = get_tree().get_first_node_in_group("player")
	var cam: Camera3D = get_tree().get_first_node_in_group("object_holder")
	# stand a fake printed model right in front of the camera
	var model := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	model.add_child(shape)
	model.add_to_group("printed_model")
	cam.get_viewport().add_child(model)
	model.global_position = cam.global_position - cam.global_basis.z * 1.5
	for i in 5:
		await get_tree().physics_frame
	print("looking_at_model=", cam._is_lk_mdl())
	Input.action_press("photo")
	await _wait(0.3)
	Input.action_release("photo")
	await _wait(1.0)
	print("photo_saved=", FileAccess.file_exists(cam.PHO_PATH), " flag=", HorrorState.model_photographed)
	model.queue_free()
	var chair = get_tree().current_scene.find_children("*", "Area3D", true, false).filter(
		func(a): return a.get_script() and a.get_script().resource_path.ends_with("chair.gd"))[0]
	p.sit_down(chair.cam_tgt)
	chair.comp.power_on()
	await _wait(3.0)
	var desktop = get_tree().get_first_node_in_group("os_display")
	var requester := Node.new()
	requester.set_script(load("res://tests/attach_probe.gd"))
	add_child(requester)
	var icon = desktop.get_children().filter(func(c): return c is Button and c.get("icon_name") == "documents")
	await _tap(icon[0].get_global_rect().get_center())
	var win = desktop.get_children().filter(func(c): return c.get("file_list") != null)[0]
	win.enable_attach_mode(requester)
	await _wait(0.5)
	print("opened_in=", win.current_dir)
	var list: ItemList = win.file_list
	await _tap(list.get_global_transform() * list.get_item_rect(0).get_center())
	print("attached=", requester.got)
	var m: ShaderMaterial = get_tree().current_scene.find_child("BlurPostProcess", true, false).material
	print("low=", Quality.is_low(), " blur_samples=", m.get_shader_parameter("blur_samples"), " fps_cap=", Engine.max_fps)
	get_tree().quit()
