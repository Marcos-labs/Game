extends Node3D
## Cinemática de entrada del modo online: la rueda, la charla dentro del carro, el carro
## que se aleja, y el título. Todo se monta aquí; los diálogos están en guion_cinematica.gd.
## Voces: res://voces/es/<personaje>/cine_<id>.mp3 (ver AUDIOS en el guion).

const Personaje = preload("res://script/personaje.gd")
const Guion = preload("res://script/guion_cinematica.gd")
const Voces = preload("res://script/voces.gd")
const FUENTE = preload("res://assets/fonts/The Night Creatures.ttf")
const SIGUIENTE := "res://scenes/abandoned_house.tscn"
const VELOCIDAD := 12.0  # m/s a la que "pasa" la carretera
const T_RUEDA := 7.0
const T_ALEJA := 7.0
const T_TITULO := 7.5
const LARGO := 120.0  # tramo de paisaje que se repite
# Puestos: conductor, copiloto, atrás izquierda, atrás derecha (el frente del carro es +Z).
const ASIENTOS := [Vector3(0.44, 0.6, 0.06), Vector3(-0.44, 0.6, 0.06), Vector3(0.46, 0.6, -0.74), Vector3(-0.46, 0.6, -0.74)]
const ESCALA := 0.88

var red: Node
var jugadores: Array = []  # ids en orden de sala
var lineas: Array = []
var fase := "rueda"  # rueda, charla, aleja, titulo
var t := 0.0
var linea := -1
var fin_linea := 0.0
var coche: Node3D
var ruedas: Array[Node3D] = []
var ocupantes: Array = []  # por número de jugador: {nodo, huesos, base, asiento}
var decorado: Array[Node3D] = []
var camara := Camera3D.new()
var subtitulo := Label.new()
var negro := ColorRect.new()
var titulo := Label.new()
var capitulo := Label.new()
var boton := Button.new()
var motor := AudioStreamPlayer.new()
var voz := AudioStreamPlayer.new()
var votos := {}
var _recorrido := 0.0
var _carretera: StandardMaterial3D
var _luz_interior := OmniLight3D.new()


func _ready() -> void:
	name = "cinematica"
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if OS.has_feature("threads"):  # la casa se va leyendo mientras tanto
		ResourceLoader.load_threaded_request("res://assets/house/abandoned_house.glb")
	red = get_tree().root.get_node_or_null("coop")
	if red:
		jugadores = red.jugadores.keys()
		jugadores.sort()
	var cuantos := clampi(jugadores.size(), 1, 4)
	lineas = Guion.GUIONES[cuantos]
	_paisaje()
	_montar_coche()
	# Con dos o más, quien anima (2) conduce y el miedoso (1) va de copiloto.
	var puestos: Array = [0] if cuantos == 1 else [1, 0, 2, 3]
	for i in cuantos:
		_sentar(i, puestos[i])
	add_child(camara)
	camara.current = true
	camara.near = 0.04
	_pantalla()
	var sonido: AudioStreamMP3 = load("res://sounds/freesound_community-driving-65528 (1).mp3")
	sonido.loop = true
	motor.stream = sonido
	motor.bus = "sfx"
	motor.volume_db = -4.0
	add_child(motor)
	motor.play()
	voz.bus = "sfx"
	add_child(voz)


# ---------- escenario ----------

func _material(textura: String, escala: Vector3, color := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(textura)
	m.albedo_color = color
	m.uv1_scale = escala
	return m


func _plano(medida: Vector2, donde: Vector3, material: Material) -> MeshInstance3D:
	var p := PlaneMesh.new()
	p.size = medida
	p.material = material
	var m := MeshInstance3D.new()
	m.mesh = p
	m.position = donde
	add_child(m)
	return m


func _paisaje() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.012, 0.016, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.36, 0.55)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = env.background_color
	env.fog_depth_begin = 10.0
	env.fog_depth_end = 55.0
	var mundo := WorldEnvironment.new()
	mundo.environment = env
	add_child(mundo)
	var luna := DirectionalLight3D.new()
	luna.rotation_degrees = Vector3(-38, 55, 0)
	luna.light_color = Color(0.55, 0.65, 1.0)
	luna.light_energy = 0.55
	add_child(luna)
	_carretera = _material("res://assets/textures/asphalt_02_diff_1k.jpg", Vector3(2, 60, 1), Color(0.6, 0.6, 0.65))
	_plano(Vector2(7, 240), Vector3(0, 0, 0), _carretera)
	var pasto := _material("res://assets/textures/Grass004_1K-JPG_Color.jpg", Vector3(30, 100, 1), Color(0.4, 0.42, 0.4))
	_plano(Vector2(60, 240), Vector3(0, -0.03, 0), pasto)
	var raya := BoxMesh.new()
	raya.size = Vector3(0.14, 0.01, 2.2)
	var pintura := StandardMaterial3D.new()
	pintura.albedo_color = Color(0.75, 0.68, 0.35)
	raya.material = pintura
	for i in 20:
		var m := MeshInstance3D.new()
		m.mesh = raya
		m.position = Vector3(0, 0.005, -LARGO / 2 + i * 6.0)
		add_child(m)
		decorado.append(m)
	var arbol: PackedScene = load("res://scenes/tree.tscn")
	var azar := RandomNumberGenerator.new()
	azar.seed = 7  # igual en todos los equipos
	for i in 34:
		var a: Node3D = arbol.instantiate()
		var lado := -1.0 if i % 2 == 0 else 1.0
		a.position = Vector3(lado * azar.randf_range(6.0, 13.0), 0, -LARGO / 2 + i * (LARGO / 34.0) + azar.randf_range(-1.5, 1.5))
		a.rotation.y = azar.randf() * TAU
		a.scale = Vector3.ONE * azar.randf_range(0.8, 1.3)
		for cuerpo in a.find_children("*", "StaticBody3D", true, false):
			cuerpo.free()  # solo se ven: sin colisiones que mover en cada fotograma
		add_child(a)
		decorado.append(a)


func _montar_coche() -> void:
	coche = Node3D.new()
	coche.name = "coche"
	add_child(coche)
	var modelo: Node3D = load("res://assets/vehiculo/coche.fbx").instantiate()
	coche.add_child(modelo)
	var pintura := _material("res://assets/vehiculo/color.png", Vector3.ONE)
	pintura.roughness = 0.55
	pintura.metallic = 0.25
	pintura.cull_mode = BaseMaterial3D.CULL_DISABLED
	var vidrio := StandardMaterial3D.new()
	vidrio.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vidrio.albedo_color = Color(0.25, 0.35, 0.5, 0.1)
	vidrio.roughness = 0.1
	var materiales := {"RCA1": pintura, "Glass": vidrio, "Headlights": _brillo(Color(1, 0.95, 0.8), 2.0),
		"BrakeLight": _brillo(Color(1, 0.05, 0.03), 2.5), "TurnSignalLeft": _brillo(Color(1, 0.5, 0.05), 0.4),
		"TurnSignalRight": _brillo(Color(1, 0.5, 0.05), 0.4), "ReverseLight": _brillo(Color(0.8, 0.8, 0.8), 0.2),
		"Mirror": _brillo(Color(0.1, 0.14, 0.2), 0.1)}
	for malla: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false):
		for i in malla.mesh.get_surface_count():
			var nombre := malla.mesh.surface_get_material(i).resource_name
			malla.set_surface_override_material(i, materiales.get(nombre, pintura))
		if str(malla.name).begins_with("Wheel"):
			ruedas.append(malla)
	for lado in [-0.7, 0.7]:
		var faro := SpotLight3D.new()
		faro.position = Vector3(lado, 0.75, 2.95)
		faro.rotation_degrees = Vector3(-6, 180, 0)
		faro.light_color = Color(1.0, 0.93, 0.78)
		faro.light_energy = 5.0
		faro.spot_range = 40.0
		faro.spot_angle = 28.0
		coche.add_child(faro)
		var piloto := OmniLight3D.new()
		piloto.position = Vector3(lado, 0.7, -3.25)
		piloto.light_color = Color(1, 0.1, 0.05)
		piloto.light_energy = 0.8
		piloto.omni_range = 3.0
		coche.add_child(piloto)
	_luz_interior.position = Vector3(0, 1.22, 0.4)
	_luz_interior.light_color = Color(1.0, 0.82, 0.6)
	_luz_interior.light_energy = 0.55
	_luz_interior.omni_range = 2.0
	coche.add_child(_luz_interior)


func _brillo(color: Color, fuerza: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = fuerza
	return m


# ---------- personajes sentados ----------

func _sentar(numero: int, puesto: int) -> void:
	var id: int = jugadores[numero] if numero < jugadores.size() else 0
	var p: Node3D = Personaje.crear(red.personaje_de(id) if red and id else 0)
	coche.add_child(p)
	p.rotation.y = PI  # mirando hacia delante
	p.scale = Vector3.ONE * ESCALA
	# Se parte de "Idle" y a partir de ahí se colocan los huesos a mano.
	p.anim.play("Idle")
	p.anim.seek(0.0, true)
	p.anim.stop(true)
	var e: Skeleton3D = p.esqueleto
	for lado in ["l", "r"]:
		var x := signf(_en_personaje(p, "thigh_" + lado).x)
		_apuntar(p, "thigh_" + lado, "calf_" + lado, Vector3(x * 0.08, 0.0, -1.0))
		_apuntar(p, "calf_" + lado, "foot_" + lado, Vector3(0, -0.85, -0.5))
		if puesto == 0:  # manos al volante
			_apuntar(p, "upperarm_" + lado, "lowerarm_" + lado, Vector3(x * 0.12, -0.72, -0.7))
			_apuntar(p, "lowerarm_" + lado, "hand_" + lado, Vector3(-x * 0.12, 0.28, -1.0))
		else:
			_apuntar(p, "upperarm_" + lado, "lowerarm_" + lado, Vector3(x * 0.12, -1.0, -0.22))
			_apuntar(p, "lowerarm_" + lado, "hand_" + lado, Vector3(-x * 0.22, -0.32, -1.0))
	var asiento: Vector3 = ASIENTOS[puesto]
	var pelvis := _en_personaje(p, "pelvis") * ESCALA
	p.position = asiento - Basis(Vector3.UP, PI) * pelvis
	var base := {}
	for hueso in ["spine_01", "spine_02", "neck_01", "Head", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r"]:
		var i := _hueso(e, hueso)
		if i >= 0:
			base[hueso] = [i, e.get_bone_pose_rotation(i)]
	ocupantes.append({"nodo": p, "base": base, "puesto": puesto, "id": id, "mira": 0.0})


func _hueso(e: Skeleton3D, nombre: String) -> int:
	var i := e.find_bone(nombre)
	return i if i >= 0 else e.find_bone(nombre.to_lower())


# Posición de un hueso medida en el espacio del personaje (sin escalar).
func _en_personaje(p: Node3D, hueso: String) -> Vector3:
	var e: Skeleton3D = p.esqueleto
	return p.global_transform.affine_inverse() * (e.global_transform * e.get_bone_global_pose(_hueso(e, hueso)).origin)


# Gira un hueso para que apunte hacia "direccion" (en el espacio del personaje).
func _apuntar(p: Node3D, hueso: String, hijo: String, direccion: Vector3) -> void:
	var e: Skeleton3D = p.esqueleto
	var i := _hueso(e, hueso)
	var j := _hueso(e, hijo)
	var a_esqueleto := (p.global_transform.affine_inverse() * e.global_transform).basis.orthonormalized().inverse()
	var actual := (e.get_bone_global_pose(j).origin - e.get_bone_global_pose(i).origin).normalized()
	var meta := (a_esqueleto * direccion).normalized()
	var global_nueva := Basis(Quaternion(actual, meta)) * e.get_bone_global_pose(i).basis.orthonormalized()
	var padre := e.get_bone_global_pose(e.get_bone_parent(i)).basis.orthonormalized()
	e.set_bone_pose_rotation(i, (padre.inverse() * global_nueva).get_rotation_quaternion())


# Giro en el espacio del esqueleto, aplicado sobre la postura base.
func _girar(o: Dictionary, hueso: String, eje: Vector3, angulo: float) -> void:
	if not o.base.has(hueso):
		return
	var e: Skeleton3D = o.nodo.esqueleto
	var i: int = o.base[hueso][0]
	var reposo: Quaternion = o.base[hueso][1]
	var padre := e.get_bone_global_pose(e.get_bone_parent(i)).basis.orthonormalized()
	var a_esqueleto: Basis = (o.nodo.global_transform.affine_inverse() * e.global_transform).basis.orthonormalized().inverse()
	var local: Vector3 = (padre.inverse() * (a_esqueleto * eje)).normalized()
	e.set_bone_pose_rotation(i, Quaternion(local, angulo) * reposo)


# Respirar, mirar a quien habla, mover la cabeza y las manos al hablar, reírse.
func _gestos(delta: float) -> void:
	var quien: int = lineas[linea][0] if fase == "charla" and linea >= 0 else -1
	var animo: String = lineas[linea][2] if fase == "charla" and linea >= 0 else ""
	for n in ocupantes.size():
		var o: Dictionary = ocupantes[n]
		var habla := quien == n + 1
		var ritmo := t * 9.0 + n * 1.7
		var risa := 1.0 if animo == "risa" else 0.0
		var miedo := 1.0 if habla and animo == "miedo" else 0.0
		# Hacia dónde mira: a quien habla; quien habla, al que tiene al lado o atrás.
		var meta := 0.0
		var otro: int = quien - 1 if quien > 0 and not habla else (1 if n == 0 else 0)
		if quien >= 0 and otro < ocupantes.size() and otro != n:
			var hacia: Vector3 = ocupantes[otro].nodo.position - o.nodo.position
			meta = clampf(atan2(hacia.x, maxf(hacia.z, 0.25)), -1.0, 1.0)
		if o.puesto == 0:
			meta *= 0.5  # el que conduce no quita mucho los ojos de la carretera
		o.mira = lerpf(o.mira, meta, 1.0 - exp(-5.0 * delta))
		_girar(o, "neck_01", Vector3.UP, o.mira * 0.4)
		var cabeceo := sin(ritmo) * (0.07 if habla else 0.0) - risa * (0.12 + sin(ritmo * 1.6) * 0.1)
		_girar(o, "spine_01", Vector3.RIGHT, sin(t * 1.6 + n) * 0.012 + risa * sin(ritmo * 1.6) * 0.05 - miedo * 0.05)
		if o.base.has("Head"):
			_girar(o, "Head", Vector3.UP, o.mira * 0.55 + miedo * sin(t * 3.0) * 0.2)
			var e: Skeleton3D = o.nodo.esqueleto
			var i: int = o.base["Head"][0]
			var lado: Vector3 = (e.get_bone_global_pose(e.get_bone_parent(i)).basis.orthonormalized().inverse()
				* ((o.nodo.global_transform.affine_inverse() * e.global_transform).basis.orthonormalized().inverse() * Vector3.RIGHT)).normalized()
			e.set_bone_pose_rotation(i, Quaternion(lado, cabeceo) * e.get_bone_pose_rotation(i))
		if o.puesto != 0:
			var mano := (0.35 + sin(ritmo * 0.55) * 0.25) if habla and miedo == 0.0 else 0.0
			_girar(o, "lowerarm_l" if n % 2 == 0 else "lowerarm_r", Vector3.RIGHT, mano)


# ---------- pantalla ----------

func _pantalla() -> void:
	var capa := CanvasLayer.new()
	add_child(capa)
	subtitulo.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	subtitulo.offset_left = 90
	subtitulo.offset_right = -90
	subtitulo.offset_top = -140
	subtitulo.offset_bottom = -30
	subtitulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitulo.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	subtitulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitulo.add_theme_font_size_override("font_size", 30)
	subtitulo.add_theme_constant_override("outline_size", 12)
	subtitulo.add_theme_color_override("font_outline_color", Color.BLACK)
	capa.add_child(subtitulo)
	negro.color = Color.BLACK
	negro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	negro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	negro.visible = false
	capa.add_child(negro)
	for c in [[titulo, "BLASFEMO", 150, Color(0.72, 0.04, 0.04), -120], [capitulo, "CAP I: La invocación", 56, Color(0.9, 0.86, 0.8), 70]]:
		var l: Label = c[0]
		l.text = c[1]
		l.add_theme_font_override("font", FUENTE)
		l.add_theme_font_size_override("font_size", c[2])
		l.add_theme_color_override("font_color", c[3])
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.offset_top = c[4]
		l.offset_bottom = c[4]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.visible = false
		negro.add_child(l)
	boton.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	boton.position = Vector2(24, 24)
	boton.custom_minimum_size = Vector2(190, 52)
	boton.focus_mode = Control.FOCUS_NONE
	boton.pressed.connect(_saltar)
	capa.add_child(boton)


func _saltar() -> void:
	if fase == "titulo":
		return
	if red and red.me != 0:
		if votos.has(red.me):
			return
		red._send({"k": "saltar"})
		voto_saltar(red.me)
	else:
		_titular()


# Se salta cuando todos lo piden.
func voto_saltar(id: int) -> void:
	votos[id] = true


func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and not e.echo and e.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
		_saltar()


# ---------- guion ----------

func _nombre(numero: int) -> String:
	if numero < jugadores.size() and red:
		return red.nombre_de(jugadores[numero])
	return "Mateo"


func _sexo(numero: int) -> String:
	var indice: int = red.personaje_de(jugadores[numero]) if red and numero < jugadores.size() else 0
	return str(Personaje.LISTA[posmod(indice, Personaje.LISTA.size())].cuerpo)


func _texto(texto: String) -> String:
	texto = texto.replace("{m}", "marica" if _sexo(0) == "mujer" else "maricón")
	for i in 4:
		texto = texto.replace("{%d}" % (i + 1), _nombre(i))
	return texto


func _decir(i: int) -> void:
	linea = i
	var l: Array = lineas[i]
	var quien: int = l[0]
	var texto := _texto(l[1])
	subtitulo.text = texto if quien == 0 else "%s: %s" % [_nombre(quien - 1), texto]
	var dura := clampf(1.3 + texto.length() * 0.055, 2.2, 5.5)
	voz.stop()
	# La duración sale del audio aunque se juegue en inglés, para que todos vayan a la par.
	var audio := _audio(l[1], quien)
	if audio:
		dura = audio.get_length() + 0.45
		if Voces.idioma() == "es":
			voz.stream = audio
			voz.play()
	fin_linea = t + dura
	_encuadrar()


# La frase dicha con la voz del personaje que la dice, si está grabada.
func _audio(plantilla: String, quien: int) -> AudioStream:
	if quien == 0 or not Guion.AUDIOS.has(plantilla):
		return null
	var id: int = jugadores[quien - 1] if quien - 1 < jugadores.size() else 0
	var indice: int = red.personaje_de(id) if red and id else 0
	var nombre: String = Personaje.LISTA[posmod(indice, Personaje.LISTA.size())].nombre
	var ruta := "res://voces/es/%s/cine_%s.mp3" % [nombre.to_lower().replace("í", "i"), Guion.AUDIOS[plantilla]]
	return load(ruta) if ResourceLoader.exists(ruta) else null


# Plano general desde el tablero, o primer plano de quien habla.
func _encuadrar() -> void:
	var quien: int = lineas[linea][0]
	if quien == 0 or linea % 3 == 0:
		camara.fov = 78
		var x := 0.16 if linea % 2 == 0 else -0.16
		_mirar(Vector3(x, 1.22, 0.82), Vector3(-x * 0.3, 1.02, -0.4))
		return
	var o: Dictionary = ocupantes[quien - 1]
	var cabeza: Vector3 = coche.global_transform.affine_inverse() * o.nodo.global_transform * _en_personaje(o.nodo, "Head")
	cabeza.y += 0.05
	camara.fov = 48
	var lado := signf(cabeza.x)
	var desde := Vector3(-lado * 0.08, cabeza.y + 0.04, cabeza.z + 0.7)
	if cabeza.z < -0.3:  # los de atrás: la cámara va entre los asientos delanteros
		desde = Vector3(-lado * 0.1, cabeza.y + 0.12, 0.22)
		camara.fov = 42
	_mirar(desde, cabeza + Vector3(0, -0.06, 0))


func _mirar(desde: Vector3, hacia: Vector3) -> void:
	camara.look_at_from_position(coche.to_global(desde), coche.to_global(hacia))


func _titular() -> void:
	fase = "titulo"
	t = 0.0
	subtitulo.text = ""
	boton.visible = false
	motor.stop()
	voz.stop()
	negro.visible = true
	var bus := AudioServer.get_bus_index("coro")
	if bus == -1:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, "coro")
		var eco := AudioEffectReverb.new()
		eco.room_size = 0.85
		eco.wet = 0.5
		eco.dry = 0.9
		AudioServer.add_bus_effect(bus, eco)
	var coro := AudioStreamPlayer.new()
	coro.stream = load("res://sounds/coro.wav")
	coro.bus = "coro"
	coro.volume_db = 2.0
	add_child(coro)
	coro.play()


func _process(delta: float) -> void:
	t += delta
	if fase != "titulo":
		var total: int = red.jugadores.size() if red and red.me != 0 else 1
		var pidieron := 0
		for id in votos:
			if red and red.jugadores.has(id):
				pidieron += 1
		boton.text = "Saltar" if total <= 1 else "Saltar (%d/%d)" % [pidieron, total]
		boton.disabled = red != null and votos.has(red.me)
		if red and red.me != 0 and pidieron >= total:
			_titular()
	# El paisaje corre hacia atrás mientras vamos dentro o al lado del carro.
	if fase in ["rueda", "charla"]:
		var paso := VELOCIDAD * delta
		_recorrido += paso
		_carretera.uv1_offset.y = fposmod(_recorrido * 60.0 / 240.0, 1.0)
		for n in decorado:
			n.position.z = wrapf(n.position.z - paso, -LARGO / 2, LARGO / 2)
		coche.position.y = sin(t * 11.0) * 0.004 + sin(t * 2.3) * 0.006
	if fase != "titulo":
		for r in ruedas:
			r.rotate_object_local(Vector3.RIGHT, VELOCIDAD / 0.36 * delta * 0.5)
		_gestos(delta)
	match fase:
		"rueda":
			camara.fov = 55
			var k := t / T_RUEDA
			_mirar(Vector3(2.2 - k * 0.3, 0.42 + k * 0.08, 2.7 - k * 0.6), Vector3(0.82, 0.38, 1.55))
			if t >= T_RUEDA:
				fase = "charla"
				t = 0.0
				fin_linea = 0.0
				motor.volume_db = -14.0  # dentro se oye más apagado
				_decir(0)
		"charla":
			if t >= fin_linea:
				if linea + 1 < lineas.size():
					_decir(linea + 1)
				else:
					fase = "aleja"
					t = 0.0
					subtitulo.text = ""
					motor.volume_db = -4.0
					_luz_interior.visible = false
					camara.fov = 60
					camara.look_at_from_position(Vector3(-1.0, 1.35, -6.8), Vector3(0, 0.8, 5.0))
		"aleja":
			coche.position.z += (2.0 + t * 1.7) * delta
			motor.volume_db = -4.0 - t * 3.0
			if t >= T_ALEJA:
				_titular()
		"titulo":
			titulo.visible = t > 0.9
			titulo.modulate.a = clampf((t - 0.9) / 0.6, 0.0, 1.0)
			capitulo.visible = t > 3.2
			capitulo.modulate.a = clampf((t - 3.2) / 1.0, 0.0, 1.0)
			if t >= T_TITULO:
				set_process(false)
				get_tree().change_scene_to_file(SIGUIENTE)
