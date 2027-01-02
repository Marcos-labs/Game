extends CanvasLayer
## Controles táctiles. Prueba en PC con: -- --touch

const NADIE := -9223372036854775807  # algunos navegadores numeran los dedos con cualquier entero
var stick := NADIE
var look := NADIE
var _ultimo := {}  # dedo -> última posición
var _aviso := Label.new()
var _corriendo := false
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
	_aviso.text = "Gira el teléfono: se juega en horizontal"
	_aviso.add_theme_font_size_override("font_size", 34)
	_aviso.add_theme_constant_override("outline_size", 10)
	_aviso.add_theme_color_override("font_outline_color", Color.BLACK)
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.visible = false
	add_child(_aviso)
	var i := 0
	for action in names:
		var b := TouchScreenButton.new()
		var shape := CircleShape2D.new()
		shape.radius = 55
		b.shape = shape
		if action == "run":
			b.pressed.connect(_alternar_correr)  # un toque: corre; otro: deja de correr
		else:
			b.action = action
		b.name = action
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
		t.position = Vector2(-55, -14)
		t.size = Vector2(110, 28)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(t)
		b.set_meta("slot", i)
		add_child(b)
		i += 1

func _process(_d: float) -> void:
	var scene := get_tree().current_scene
	var playing := scene != null and scene.name in ["world", "casa"] and not get_tree().paused and not _menu_abierto(scene)
	if not playing and (stick != NADIE or look != NADIE or _corriendo):  # que nada se quede pulsado detrás del menú
		stick = NADIE
		look = NADIE
		_ultimo.clear()
		_move(Vector2.ZERO)
		if _corriendo:
			_alternar_correr()
	Input.emulate_mouse_from_touch = not playing
	# Jugando, la imagen llena toda la pantalla del móvil, sin franjas negras.
	var aspecto := Window.CONTENT_SCALE_ASPECT_EXPAND if playing else Window.CONTENT_SCALE_ASPECT_KEEP
	if get_tree().root.content_scale_aspect != aspecto:
		get_tree().root.content_scale_aspect = aspecto
	var s := get_viewport().get_visible_rect().size
	var ventana := DisplayServer.window_get_size()
	_aviso.visible = playing and ventana.y > ventana.x
	_aviso.size.x = s.x
	_aviso.position = Vector2(0, s.y * 0.3)
	if stick == NADIE or not playing:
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
	var medida := get_viewport().get_visible_rect().size
	if e is InputEventScreenTouch:
		if e.pressed:
			_ultimo[e.index] = e.position
			if _sobre_boton(e.position):
				return  # pulsar un botón no mueve la cámara ni el joystick
			if stick == NADIE and e.position.x < medida.x * 0.4 and e.position.y > 120:
				stick = e.index
				origin = e.position
				knob.position = origin - knob.size / 2
			elif look == NADIE:
				look = e.index
		else:
			_ultimo.erase(e.index)
			if e.index == stick:
				stick = NADIE
				_move(Vector2.ZERO)
			elif e.index == look:
				look = NADIE
	elif e is InputEventScreenDrag:
		# El desplazamiento se calcula aquí: en la web, e.relative se mezcla entre dedos.
		var paso: Vector2 = e.position - _ultimo.get(e.index, e.position)
		_ultimo[e.index] = e.position
		if e.index == stick:
			var v: Vector2 = (e.position - origin).limit_length(RADIUS)
			knob.position = origin + v - knob.size / 2
			_move(v / RADIUS)
		elif e.index == look and not get_tree().paused:
			var cam := get_viewport().get_camera_3d()
			if cam and cam.name == "fp_camera":
				cam.get_parent().rotate_y(-paso.x * 0.005)
				cam.rotation.x = clamp(cam.rotation.x - paso.y * 0.005, -1.5, 1.5)

func _sobre_boton(punto: Vector2) -> bool:
	for b in get_children():
		if b is TouchScreenButton and b.visible and b.position.distance_to(punto) < 62.0:
			return true
	var voz := get_tree().root.get_node_or_null("chat_voz")
	return voz != null and voz._boton.visible and voz._boton.get_global_rect().has_point(punto)

func _alternar_correr() -> void:
	_corriendo = not _corriendo
	if _corriendo:
		Input.action_press("run")
	else:
		Input.action_release("run")
	get_node("run").modulate = Color(1, 0.55, 0.45) if _corriendo else Color.WHITE

func _move(v: Vector2) -> void:
	# Zona muerta corta; pasada esta, se anda a velocidad completa en esa dirección.
	var d := v.normalized() if v.length() > 0.18 else Vector2.ZERO
	for p in [["left", -d.x], ["right", d.x], ["move_forward", -d.y], ["move_backward", d.y]]:
		if p[1] > 0.0:
			Input.action_press(p[0], p[1])
		else:
			Input.action_release(p[0])
