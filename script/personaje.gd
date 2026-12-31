extends Node3D
## Personaje elegible: modelo, ropa, animaciones y nombre. El origen está en los pies.

const LISTA := [
	{"nombre": "Mateo", "cuerpo": "hombre", "camisa": Color("7a2323"), "pantalon": Color("1f2a3d"), "zapatos": Color("17130f")},
	{"nombre": "Lucía", "cuerpo": "mujer", "camisa": Color("2f5d50"), "pantalon": Color("23232a"), "zapatos": Color("3a2a1c")},
	{"nombre": "Bruno", "cuerpo": "hombre", "camisa": Color("b88a2e"), "pantalon": Color("34302a"), "zapatos": Color("101010")},
	{"nombre": "Alma", "cuerpo": "mujer", "camisa": Color("5b3a78"), "pantalon": Color("2a3a55"), "zapatos": Color("121212")},
	{"nombre": "Dante", "cuerpo": "hombre", "camisa": Color("2b2b2f"), "pantalon": Color("4a3b2a"), "zapatos": Color("0d0d0d")},
	{"nombre": "Nora", "cuerpo": "mujer", "camisa": Color("c8c2b4"), "pantalon": Color("5a2430"), "zapatos": Color("1c1c22")},
]
const PERFIL := "user://perfil.cfg"

static var _mallas := {}  # malla original -> malla con las zonas de ropa marcadas

var anim: AnimationPlayer
var esqueleto: Skeleton3D
var letrero: Label3D
var _actual := ""
var _gesto := 0.0
var _foco: BoneAttachment3D  # la linterna en la mano


static func crear(indice: int) -> Node3D:
	var p: Node3D = load("res://script/personaje.gd").new()
	p._montar(LISTA[posmod(indice, LISTA.size())])
	return p


static func perfil() -> Dictionary:
	var f := ConfigFile.new()
	f.load(PERFIL)
	return {"nombre": str(f.get_value("yo", "nombre", "")), "personaje": int(f.get_value("yo", "personaje", 0))}


static func guardar_perfil(nombre: String, personaje: int) -> void:
	var f := ConfigFile.new()
	f.set_value("yo", "nombre", nombre)
	f.set_value("yo", "personaje", personaje)
	f.save(PERFIL)


func _montar(datos: Dictionary) -> void:
	var modelo: Node3D = load("res://assets/characters/%s.glb" % datos.cuerpo).instantiate()
	modelo.rotation.y = PI  # el modelo mira a +Z y en el juego se avanza hacia -Z
	add_child(modelo)
	esqueleto = modelo.find_children("*", "Skeleton3D", true, false)[0]
	for malla: MeshInstance3D in esqueleto.find_children("*", "MeshInstance3D", true, false):
		if str(malla.name).ends_with("Human_Body"):
			_vestir(malla, datos)
	_foco = BoneAttachment3D.new()
	_foco.bone_name = "hand_l"
	esqueleto.add_child(_foco)
	var tubo := CylinderMesh.new()
	tubo.top_radius = 0.028
	tubo.bottom_radius = 0.02
	tubo.height = 0.19
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.08, 0.08, 0.09)
	metal.metallic = 0.7
	tubo.material = metal
	var foco := MeshInstance3D.new()
	foco.mesh = tubo
	foco.position = Vector3(0, 0.08, 0.03)
	foco.rotation.z = PI / 2
	_foco.add_child(foco)
	_foco.visible = false
	anim = AnimationPlayer.new()
	modelo.add_child(anim)  # las pistas apuntan a "Armature/Skeleton3D" desde aquí
	anim.add_animation_library("", load("res://assets/characters/anim_%s.res" % datos.cuerpo))
	anim.playback_default_blend_time = 0.2
	poner("Idle")


func _vestir(malla: MeshInstance3D, datos: Dictionary) -> void:
	var original := malla.mesh as ArrayMesh
	var mat := original.surface_get_material(0) as BaseMaterial3D
	if not _mallas.has(original):
		_mallas[original] = _marcar(original, malla.skin)
	malla.mesh = _mallas[original]
	var ropa := ShaderMaterial.new()
	ropa.shader = load("res://script/ropa.gdshader")
	ropa.set_shader_parameter("piel", mat.albedo_texture)
	ropa.set_shader_parameter("relieve", mat.normal_texture)
	ropa.set_shader_parameter("rugosidad", mat.roughness_texture)
	for prenda in ["camisa", "pantalon", "zapatos"]:
		ropa.set_shader_parameter(prenda, datos[prenda])
	malla.material_override = ropa


# Según el hueso que más pesa en cada vértice, lo cubre una prenda u otra.
func _marcar(original: ArrayMesh, skin: Skin) -> ArrayMesh:
	var salida := ArrayMesh.new()
	for s in original.get_surface_count():
		var a := original.surface_get_arrays(s)
		var huesos: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var pesos: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var total: int = a[Mesh.ARRAY_VERTEX].size()
		var por_vertice := huesos.size() / total
		var colores := PackedColorArray()
		colores.resize(total)
		for v in total:
			var mejor := v * por_vertice
			for i in range(mejor + 1, (v + 1) * por_vertice):
				if pesos[i] > pesos[mejor]:
					mejor = i
			var hueso := str(skin.get_bind_name(huesos[mejor]))
			if hueso == "":
				hueso = esqueleto.get_bone_name(skin.get_bind_bone(huesos[mejor]))
			var color := Color(0, 0, 0)
			for prefijo in ["spine", "clavicle", "upperarm", "lowerarm"]:
				if hueso.begins_with(prefijo):
					color.r = 1.0
			for prefijo in ["pelvis", "thigh", "calf"]:
				if hueso.begins_with(prefijo):
					color.g = 1.0
			if hueso.begins_with("foot") or hueso.begins_with("ball"):
				color.b = 1.0
			colores[v] = color
		a[Mesh.ARRAY_COLOR] = colores
		var ocho: int = original.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		salida.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, ocho)
		salida.surface_set_material(s, original.surface_get_material(s))
	return salida


func poner(nombre: String, velocidad := 1.0) -> void:
	anim.speed_scale = velocidad
	if nombre != _actual:
		_actual = nombre
		anim.play(nombre)


# Elige la animación según cómo se mueve.
func mover(rapidez: float, agachado: bool, en_aire: bool, linterna: bool, delta: float) -> void:
	_gesto -= delta
	_foco.visible = linterna
	if en_aire:
		poner("Jump")
	elif agachado:
		poner("Crouch_Fwd" if rapidez > 0.3 else "Crouch_Idle", maxf(rapidez / 2.0, 1.0))
	elif rapidez > 7.0:
		poner("Sprint", rapidez / 8.0)
	elif rapidez > 3.0:
		poner("Jog_Fwd", rapidez / 4.5)
	elif rapidez > 0.3:
		poner("Walk", rapidez / 1.6)
	elif _gesto <= 0.0:
		poner("Idle_Torch" if linterna else "Idle")


func gesto() -> void:
	_gesto = 0.8
	_actual = ""
	poner("Interact")


func nombrar(texto: String) -> void:
	if not letrero:
		letrero = Label3D.new()
		letrero.position.y = 2.1
		letrero.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		letrero.font_size = 48
		letrero.pixel_size = 0.0035
		letrero.outline_size = 14
		add_child(letrero)
	letrero.text = texto
