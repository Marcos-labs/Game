extends CanvasLayer
## Short letterboxed camera moves: the arrival, being printed again, the escape.
## Any tap or key skips. Only this device's view changes.

var active := false
var camera: Camera3D
var back: Camera3D
var caption: Label
var bars: Array = []
var tween: Tween
var after := Callable()

func _ready() -> void:
	layer = 6
	visible = false
	for i in 2:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if i == 0 else Control.PRESET_BOTTOM_WIDE)
		if i == 0:
			bar.offset_bottom = 90
		else:
			bar.offset_top = -110
		add_child(bar)
		bars.append(bar)
	caption = Label.new()
	caption.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_top = -95
	caption.offset_bottom = -15
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_theme_font_override("font", load("res://assets/VT323-Regular.ttf"))
	caption.add_theme_font_size_override("font_size", 32)
	add_child(caption)

## shots: [from, to, look_from, look_to, seconds, text]
func play(game, shots: Array, done := Callable()) -> void:
	if active:
		_end()
	active = true
	visible = true
	after = done
	camera = Camera3D.new()
	camera.fov = 65.0
	game.add_child(camera)
	back = get_viewport().get_camera_3d()
	camera.current = true
	game.hud.visible = false
	Touch.visible = false
	tween = create_tween()
	for s in shots:
		tween.tween_callback(func(): caption.text = s[5])
		tween.tween_method(_frame.bind(s), 0.0, 1.0, s[4])
	tween.tween_callback(_end)

func _frame(t: float, s: Array) -> void:
	var k := smoothstep(0.0, 1.0, t)
	camera.position = (s[0] as Vector3).lerp(s[1], k)
	camera.look_at((s[2] as Vector3).lerp(s[3], k))

func _end() -> void:
	if not active:
		return
	active = false
	visible = false
	if tween:
		tween.kill()
	get_tree().get_first_node_in_group("coop_game").hud.visible = true
	Touch.visible = true
	if is_instance_valid(back):
		back.current = true
	camera.queue_free()
	if after.is_valid():
		after.call()

func _input(event: InputEvent) -> void:
	if not active or tween.get_total_elapsed_time() < 1.0:
		return
	var press: bool = (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed()
	if press:
		_end()
		get_viewport().set_input_as_handled()

static func _at(x: float, y: float, h: float) -> Vector3:
	return Vector3(x * CoopLevel.CELL, h, y * CoopLevel.CELL)

func intro(game) -> void:
	play(game, [
		[_at(6, 40, 7.0), _at(14, 36, 3.0), _at(17, 30, 2.0), _at(17, 27, 1.5), 4.0,
			"La casa de los padres de Jake. Lleva un mes encerrado. Esta noche os ha escrito."],
		[_at(17, 18.6, 2.6), _at(17, 14, 2.0), _at(17, 12, 1.5), _at(17, 9, 1.5), 3.5,
			"Su madre dejó de llamar el día once. Las luces siguen encendiéndose solas."],
		[_at(20.5, 7, 2.8), _at(18, 4, 2.0), _at(17, 2, 1.0), _at(17, 2, 1.7), 4.0,
			"La Impresora Madre sigue caliente. Lo que imprime... camina."],
	])

func reborn(game) -> void:
	var p: Vector3 = _at(17.5, 6.5, 0.0)
	play(game, [
		[_at(16, 3, 2.6), _at(15.5, 6, 1.4), _at(17, 2, 1.4), p + Vector3(0, 1.3, 0), 3.5,
			"Capa 1... capa 2... Algo con tu cara abre los ojos."],
	])

func escape(game, done: Callable) -> void:
	var exit: Vector3 = game.exit_pos
	play(game, [
		[exit + Vector3(3, 1.4, -3), exit + Vector3(8, 6, -16), exit + Vector3(0, 1.2, 0), _at(17, 24, 2.0), 4.5,
			"Corréis sin mirar atrás. Dentro, la impresora vuelve a encenderse."],
	], done)
