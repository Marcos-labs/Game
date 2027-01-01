extends Node
## Objetivos de BLASFEMO: la ouija, los fragmentos de contexto y la pregunta final.

const Objetivo = preload("res://script/objetivo.gd")

# Huecos para las notas. Los textos y el audio los entrega el autor.
const FRAGMENTOS := [
	"[Nota 1: texto pendiente]",
	"[Nota 2: texto pendiente]",
	"[Nota 3: texto pendiente]",
	"[Nota 4: texto pendiente]",
	"[Nota 5: texto pendiente]",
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
	panel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_font_size_override("font_size", 30)
	panel.add_theme_color_override("font_outline_color", Color.BLACK)
	panel.add_theme_constant_override("outline_size", 10)
	capa.add_child(panel)

	ouija = _crear("ouija", suelo_ouija, Vector3(0.7, 0.05, 0.5), Color(0.55, 0.12, 0.08))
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
		_mostrar(FRAGMENTOS[objeto.get_meta("indice")], 7.0)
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
