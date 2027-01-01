extends Node
## Objetivos de BLASFEMO: la ouija, los fragmentos de contexto y la pregunta final.

const Objetivo = preload("res://script/objetivo.gd")

# Las notas de la historia, en el orden en que las escribió el autor.
const FRAGMENTOS := [
	"Es curioso, puedo desaparecer durante días y nadie lo nota. A veces pienso que mi ausencia sería más fácil de recordar que mi presencia.",
	"He escrito tantos mensajes que nunca envié. Al final aprendí que es mejor callarse que descubrir, una vez más, que a nadie le importa escucharme.",
	"Os vi riendo el otro día. Me alegré por vosotros. Qué extraño, ¿verdad? Sentirse completamente ajeno a la felicidad de las personas que alguna vez fueron tu hogar.",
	"Siempre era mañana. Mañana hablamos, mañana nos vemos, mañana todo estará mejor. Parece que mi vida entera se quedó esperando ese maldito mañana.",
	"He decidido quitarme la vida. No quiero que mi muerte se convierta en una historia bonita ni en una lección para nadie. Solo quisiera que alguien hubiera notado cuánto estaba sufriendo antes de que dejara de estar aquí.",
]

var nivel: Node3D
var ui: Node
var ouija: StaticBody3D
var remoto: Node  # casa_online.gd cuando se juega en cooperativo
var encontrados := 0
var fase := 0  # 0: ouija, 1: explorar, 2: volver, 3: final
var panel := Label.new()
var aviso := 0


func iniciar(level: Node3D, player_ui: Node, suelo_ouija: Vector3, suelos: Array[Vector3]) -> void:
	nivel = level
	ui = player_ui
	var capa := CanvasLayer.new()
	add_child(capa)
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 90.0
	panel.offset_right = -90.0
	panel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_font_size_override("font_size", 30)
	panel.add_theme_color_override("font_outline_color", Color.BLACK)
	panel.add_theme_constant_override("outline_size", 10)
	capa.add_child(panel)

	ouija = _crear("ouija", suelo_ouija, Vector3(0.7, 0.05, 0.5), Color(0.55, 0.12, 0.08))
	_vestir_ouija()
	for i in mini(FRAGMENTOS.size(), suelos.size()):
		var r := _crear("recuerdo_%d" % i, suelos[i], Vector3(0.28, 0.36, 0.04), Color(0.85, 0.78, 0.55))
		r.set_meta("indice", i)
		r.visible = false
		r.collision_layer = 0
	ui.set_task("Busca el tablero de la ouija")


func _crear(nombre: String, suelo: Vector3, medida: Vector3, color: Color) -> StaticBody3D:
	var body: StaticBody3D = Objetivo.new()
	body.name = nombre
	body.add_to_group("objetivo")
	body.position = suelo + Vector3.UP * 0.9
	# Capa 2: la ve el rayo del jugador, pero no estorba ni tapa la vista al monstruo.
	body.collision_layer = 2
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.45
	shape.shape = sphere
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = medida
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.6
	box.material = mat
	mesh.mesh = box
	body.add_child(mesh)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 0.6
	light.omni_range = 2.5
	body.add_child(light)
	body.usado.connect(_usar)
	nivel.add_child(body)
	return body


# Cambia el bloque de color por el tablero de madera, con su puntero, sobre una mesa.
func _vestir_ouija() -> void:
	for hijo in ouija.get_children():
		if hijo is MeshInstance3D:
			hijo.queue_free()
		elif hijo is OmniLight3D:
			hijo.light_color = Color(1.0, 0.7, 0.4)
			hijo.light_energy = 0.5
			hijo.position.y = 0.6
	var madera := Color(0.14, 0.08, 0.05)
	_pieza(Vector3(0.9, 0.04, 0.66), Vector3(0, -0.05, 0), madera)  # mesa
	for x in [-0.4, 0.4]:
		for z in [-0.28, 0.28]:
			_pieza(Vector3(0.06, 0.83, 0.06), Vector3(x, -0.485, z), madera)
	_pieza(Vector3(0.82, 0.03, 0.58), Vector3(0, -0.015, 0), madera)  # canto del tablero
	var cara := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(0.82, 0.58)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = preload("res://assets/textures/ouija.jpg")
	# un brillo tenue con el propio dibujo: se lee también a oscuras
	mat.emission_enabled = true
	mat.emission_texture = mat.albedo_texture
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission = Color.WHITE
	mat.emission_energy_multiplier = 0.35
	plano.material = mat
	cara.mesh = plano
	cara.position.y = 0.002
	ouija.add_child(cara)
	var puntero := _pieza(Vector3(0.27, 0.012, 0.17), Vector3(0.07, 0.014, 0.05), Color(0.75, 0.64, 0.45))
	var gota := CylinderMesh.new()
	gota.top_radius = 0.042
	gota.bottom_radius = 0.042
	gota.height = 0.016
	gota.radial_segments = 5
	gota.material = puntero.mesh.material
	puntero.mesh = gota
	puntero.rotation.y = PI


func _pieza(medida: Vector3, donde: Vector3, color: Color) -> MeshInstance3D:
	var malla := MeshInstance3D.new()
	var caja := BoxMesh.new()
	caja.size = medida
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	caja.material = mat
	malla.mesh = caja
	malla.position = donde
	ouija.add_child(malla)
	return malla


func _usar(objeto: StaticBody3D) -> void:
	if remoto:
		remoto.usar(str(objeto.name))
	else:
		aplicar(str(objeto.name))


# `quien` es el nombre del jugador en el modo online.
func aplicar(nombre: String, quien := "") -> void:
	var objeto: StaticBody3D = nivel.get_node_or_null(nombre)
	if objeto == null:
		return
	if objeto == ouija:
		if fase == 0:
			fase = 1
			_mostrar(("«¿POR QUÉ ME DEJARON?»\n\n%s" % quien).strip_edges(), 6.0)
			for i in FRAGMENTOS.size():
				var r: StaticBody3D = nivel.get_node_or_null("recuerdo_%d" % i)
				if r:
					r.visible = true
					r.collision_layer = 2
			ui.set_task("Descubre qué pasó en la casa")
			_comentar(nombre, quien)
			if remoto == null or remoto.es_anfitrion():
				nivel.despertar_monstruo()
		elif fase == 2:
			_final()
			_comentar(nombre, quien)
	elif fase == 1 and objeto.visible:
		var nota: String = FRAGMENTOS[objeto.get_meta("indice")]
		_mostrar(nota, maxf(8.0, nota.length() / 13.0))  # da tiempo a leerla entera
		objeto.visible = false
		objeto.collision_layer = 0
		encontrados += 1
		if encontrados == FRAGMENTOS.size():
			fase = 2
			ui.set_task("Vuelve a la ouija")
		_comentar(nombre, quien)


func _comentar(nombre: String, quien: String) -> void:
	var voces := nivel.get_node_or_null("voces")
	if voces:
		voces.objetivo(nombre, quien, fase)


func _mostrar(texto: String, segundos: float) -> void:
	aviso += 1
	var mio := aviso
	panel.text = texto
	await get_tree().create_timer(segundos, false).timeout
	if mio == aviso:
		panel.text = ""


func _final() -> void:
	fase = 3
	ui.set_task("")
	if remoto:
		remoto.terminado = true
	nivel.enemy.process_mode = Node.PROCESS_MODE_DISABLED
	nivel.enemy.visible = false
	aviso += 1
	panel.text = "«¿ALGUNO DE USTEDES ES INOCENTE?»"
	await get_tree().create_timer(9.0, false).timeout
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if remoto:
		remoto.net.terminar_partida()
	else:
		get_tree().change_scene_to_file("res://ui/main_menu.tscn")
