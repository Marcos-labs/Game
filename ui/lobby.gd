extends Control
## Multijugador: eliges personaje y nombre, creas o te unes a una sala y esperas a los demás.

const Personaje = preload("res://script/personaje.gd")
const Coop = preload("res://online/coop.gd")
const FUENTE = preload("res://assets/fonts/The Night Creatures.ttf")
const ROJO := Color(0.62, 0.1, 0.1)
const HUESO := Color(0.9, 0.84, 0.78)

var red: Node
var yo := 0
var mundo: SubViewport
var camara: Camera3D
var figuras: Array = []  # [{figura, clave}] por puesto
var entrada: Control
var sala: Control
var nombre := LineEdit.new()
var codigo := LineEdit.new()
var aviso := Label.new()
var titulo_codigo := Label.new()
var personaje := Label.new()
var boton_listo: Button
var boton_empezar: Button
var boton_copiar: Button
var boton_baile: Button
var bailando := false  # en la pantalla de entrada, solo tu personaje


func _ready() -> void:
	if not get_tree().root.has_node("chat_voz"):
		var voz: Node = load("res://script/chat_voz.gd").new()
		voz.name = "chat_voz"
		get_tree().root.add_child.call_deferred(voz)
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if get_tree().root.has_node("coop"):
		red = get_tree().root.get_node("coop")
	else:
		red = Coop.new()
		red.name = "coop"
		get_tree().root.add_child.call_deferred(red)
	var perfil := Personaje.perfil()
	yo = perfil.personaje
	set_anchors_preset(PRESET_FULL_RECT)
	theme = _tema()
	_escenario()
	_entrada(perfil.nombre)
	_sala()
	aviso.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	aviso.offset_top = -34
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso.add_theme_color_override("font_color", Color(1, 0.55, 0.45))
	add_child(aviso)
	red.cambiado.connect(_pintar)
	_pintar.call_deferred()


func _tema() -> Theme:
	var t := Theme.new()
	t.default_font_size = 22
	for estado in {"normal": 0.0, "hover": 0.25, "pressed": 0.5, "disabled": -0.5, "focus": 0.25}.keys():
		var caja := StyleBoxFlat.new()
		var v: float = {"normal": 0.0, "hover": 0.25, "pressed": 0.5, "disabled": -0.5, "focus": 0.25}[estado]
		caja.bg_color = Color(0.09, 0.05, 0.06, 0.92).lerp(ROJO, maxf(v, 0.0))
		caja.border_color = ROJO if v >= 0.0 else Color(0.3, 0.25, 0.25)
		caja.set_border_width_all(2)
		caja.set_corner_radius_all(6)
		caja.set_content_margin_all(10)
		t.set_stylebox(estado, "Button", caja)
		if estado in ["normal", "focus"]:
			t.set_stylebox(estado, "LineEdit", caja)
	for tipo in ["Button", "Label", "LineEdit"]:
		t.set_color("font_color", tipo, HUESO)
	return t


func _escenario() -> void:
	var cuadro := TextureRect.new()
	cuadro.texture = load("res://assets/textures/portada.jpg")
	cuadro.set_anchors_preset(PRESET_FULL_RECT)
	cuadro.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cuadro.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cuadro.modulate = Color(0.6, 0.55, 0.62)
	cuadro.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(cuadro)
	var fondo := SubViewportContainer.new()
	fondo.set_anchors_preset(PRESET_FULL_RECT)
	fondo.stretch = true
	fondo.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(fondo)
	mundo = SubViewport.new()
	mundo.own_world_3d = true
	mundo.transparent_bg = true
	mundo.msaa_3d = Viewport.MSAA_2X
	fondo.add_child(mundo)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.3, 0.3, 0.4)
	mundo.add_child(env)
	for luz in [[Vector3(-30, 35, 0), Color(1.0, 0.82, 0.65), 1.1], [Vector3(-15, -140, 0), Color(0.45, 0.55, 1.0), 0.7]]:
		var sol := DirectionalLight3D.new()
		sol.rotation_degrees = luz[0]
		sol.light_color = luz[1]
		sol.light_energy = luz[2]
		mundo.add_child(sol)
	camara = Camera3D.new()
	camara.fov = 40
	mundo.add_child(camara)


func _panel(padre: Control, ancla: int, medida: Vector2, margen: Vector2) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	padre.add_child(v)
	v.set_anchors_and_offsets_preset(ancla)
	v.custom_minimum_size = medida
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.position += margen
	return v


func _texto(padre: Node, texto: String, medida := 22) -> Label:
	var l := Label.new()
	l.text = texto
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", medida)
	if medida >= 36:
		l.add_theme_font_override("font", FUENTE)
	padre.add_child(l)
	return l


func _boton(padre: Node, texto: String, accion: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(150, 52)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.pressed.connect(accion)
	padre.add_child(b)
	return b


func _fila(padre: Node) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	padre.add_child(h)
	return h


# ◀ Nombre del personaje ▶
func _selector(padre: Node) -> void:
	var fila := _fila(padre)
	_boton(fila, "<", func(): _cambiar(-1)).size_flags_horizontal = SIZE_FILL
	var l := Label.new()
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FUENTE)
	l.add_theme_font_size_override("font_size", 34)
	l.add_to_group("nombre_personaje")
	fila.add_child(l)
	_boton(fila, ">", func(): _cambiar(1)).size_flags_horizontal = SIZE_FILL


func _entrada(guardado: String) -> void:
	entrada = Control.new()
	add_child(entrada)
	entrada.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	entrada.mouse_filter = MOUSE_FILTER_IGNORE
	var izq := _panel(entrada, PRESET_BOTTOM_LEFT, Vector2(360, 0), Vector2.ZERO)
	izq.grow_horizontal = Control.GROW_DIRECTION_END
	izq.grow_vertical = Control.GROW_DIRECTION_BEGIN
	izq.position = Vector2(60, size.y - 40 - 122)
	_selector(izq)
	_boton(izq, "Bailar", func(): bailando = not bailando; _animar())
	var der := _panel(entrada, PRESET_CENTER_RIGHT, Vector2(420, 0), Vector2.ZERO)
	der.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	der.offset_left = -460
	der.offset_right = -40
	_texto(der, "Multijugador", 60)
	_texto(der, "Hasta 4 jugadores", 18)
	nombre.placeholder_text = "Tu nombre"
	nombre.max_length = 14
	nombre.text = guardado
	nombre.custom_minimum_size.y = 52
	der.add_child(nombre)
	_boton(der, "Crear sala", func(): _guardar(); red.crear(_mi_nombre(), yo))
	var fila := _fila(der)
	codigo.placeholder_text = "Código"
	codigo.max_length = 4
	codigo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	codigo.size_flags_horizontal = SIZE_EXPAND_FILL
	codigo.text_submitted.connect(func(_t): _unirse())
	fila.add_child(codigo)
	_boton(fila, "Unirse", _unirse)
	var abajo := _fila(der)
	_boton(abajo, "Jugar solo", func(): _guardar(); get_tree().change_scene_to_file("res://scenes/abandoned_house.tscn"))
	_boton(abajo, "Volver", func(): _guardar(); red.salir(); get_tree().change_scene_to_file("res://ui/main_menu.tscn"))


func _sala() -> void:
	sala = Control.new()
	add_child(sala)
	sala.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	sala.mouse_filter = MOUSE_FILTER_IGNORE
	var arriba := VBoxContainer.new()
	sala.add_child(arriba)
	arriba.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	arriba.offset_top = 10
	_texto(arriba, "Código de la sala", 18)
	titulo_codigo = _texto(arriba, "", 72)
	boton_copiar = _boton(sala, "Copiar código", func():
		DisplayServer.clipboard_set(red.codigo)
		boton_copiar.text = "Copiado")
	boton_copiar.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	boton_copiar.offset_left = -230
	boton_copiar.offset_right = -40
	boton_copiar.offset_top = 30
	boton_copiar.offset_bottom = 82
	var abajo := VBoxContainer.new()
	abajo.add_theme_constant_override("separation", 8)
	sala.add_child(abajo)
	abajo.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	abajo.offset_left = 240
	abajo.offset_right = -240
	abajo.offset_top = -160
	abajo.offset_bottom = -40
	_selector(abajo)
	var fila := _fila(abajo)
	_boton(fila, "Salir de la sala", func(): red.salir())
	boton_baile = _boton(fila, "Bailar", func(): red.bailar(not red.bailes.get(red.me, false)))
	boton_listo = _boton(fila, "Estoy listo", func(): red.listo(not red.jugadores[red.me].ready))
	boton_empezar = _boton(fila, "Empezar partida", func(): red.empezar())


func _mi_nombre() -> String:
	var n := nombre.text.strip_edges()
	return n if n != "" else str(Personaje.LISTA[yo].nombre)


func _unirse() -> void:
	if codigo.text.strip_edges().length() != 4:
		aviso.text = "El código tiene 4 letras"
		return
	_guardar()
	red.unirse(codigo.text, _mi_nombre(), yo)


func _guardar() -> void:
	Personaje.guardar_perfil(nombre.text.strip_edges(), yo)


func _cambiar(paso: int) -> void:
	yo = posmod(yo + paso, Personaje.LISTA.size())
	_guardar()
	if red.me != 0:
		red.elegir(yo)
	_pintar()


func _pintar() -> void:
	if not is_inside_tree():
		return
	var dentro: bool = red.me != 0
	entrada.visible = not dentro
	sala.visible = dentro
	aviso.text = red.estado_texto
	for l: Label in get_tree().get_nodes_in_group("nombre_personaje"):
		l.text = Personaje.LISTA[yo].nombre
	var puestos := []
	if dentro:
		titulo_codigo.text = red.codigo
		var mio: Dictionary = red.jugadores.get(red.me, {})
		boton_listo.visible = not red.es_anfitrion()
		boton_listo.text = "Ya no estoy listo" if mio.get("ready", false) else "Estoy listo"
		boton_empezar.visible = red.es_anfitrion()
		boton_empezar.disabled = not red.todos_listos()
		boton_empezar.text = "Empezar partida" if red.todos_listos() else "Esperando a que estén listos"
		boton_baile.text = "Dejar de bailar" if red.bailes.get(red.me, false) else "Bailar"
		for id in red.jugadores:
			var j: Dictionary = red.jugadores[id]
			var rol := "Anfitrión" if id == red.host else ("Listo" if j.ready else "Eligiendo...")
			var color := Color(1, 0.8, 0.35) if id == red.host else (Color(0.5, 0.95, 0.55) if j.ready else HUESO)
			puestos.append({"id": id, "char": j.char, "texto": "%s%s\n%s" % [j.name, " (tú)" if id == red.me else "", rol], "color": color})
		while puestos.size() < 4:
			puestos.append({"char": -1, "texto": "Libre", "color": Color(0.45, 0.4, 0.4)})
		camara.position = Vector3(0, 1.35, 6.2)
		camara.rotation_degrees = Vector3(-3, 0, 0)
	else:
		puestos.append({"char": yo, "texto": "", "color": HUESO})
		camara.position = Vector3(0.75, 0.92, 3.9)
		camara.rotation_degrees = Vector3(-4, 0, 0)
	_colocar(puestos)


func _colocar(puestos: Array) -> void:
	while figuras.size() < 4:
		figuras.append({"nodo": null, "clave": null})
	for i in 4:
		var f: Dictionary = figuras[i]
		var p: Dictionary = puestos[i] if i < puestos.size() else {}
		var clave = [p.char, puestos.size()] if not p.is_empty() else null
		if f.clave != clave:
			if f.nodo:
				f.nodo.queue_free()
			f.nodo = null
			f.clave = clave
			if clave != null:
				f.nodo = Personaje.crear(p.char) if p.char >= 0 else Node3D.new()
				f.nodo.position = Vector3((i - 1.5) * 1.15 if puestos.size() > 1 else 0.0, 0, 0)
				f.nodo.rotation.y = PI  # de cara a la cámara
				mundo.add_child(f.nodo)
				if p.char >= 0:
					f.nodo.add_child(_sombra())
		f.id = p.get("id", 0)
		if f.nodo:
			var letrero: Label3D = f.nodo.get_node_or_null("letrero")
			if not letrero:
				letrero = Label3D.new()
				letrero.name = "letrero"
				letrero.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				letrero.font_size = 44
				letrero.pixel_size = 0.0032
				letrero.outline_size = 12
				letrero.position.y = 2.1
				f.nodo.add_child(letrero)
			letrero.text = p.texto
			letrero.modulate = p.color
	_animar()


# Mancha oscura bajo los pies para que no parezca que flotan.
func _sombra() -> MeshInstance3D:
	var degradado := Gradient.new()
	degradado.set_color(0, Color(0, 0, 0, 0.75))
	degradado.set_color(1, Color(0, 0, 0, 0))
	var textura := GradientTexture2D.new()
	textura.gradient = degradado
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(0.5, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = textura
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var disco := PlaneMesh.new()
	disco.size = Vector2(1.0, 0.7)
	disco.material = mat
	var sombra := MeshInstance3D.new()
	sombra.mesh = disco
	return sombra


func _animar() -> void:
	var dentro: bool = red.me != 0
	for f in figuras:
		if f.nodo and f.nodo.has_method("poner"):
			var baila: bool = red.bailes.get(f.get("id", 0), false) if dentro else bailando
			if baila:
				f.nodo.anim.get_animation("Dance").loop_mode = Animation.LOOP_LINEAR
			f.nodo.poner("Dance" if baila else "Idle")
