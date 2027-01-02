extends Node3D
## Nivel "Casa Abandonada": exploras de noche una casa de tres plantas y el monstruo te busca.

const Parts = preload("res://script/house_parts.gd")
const Objetivos = preload("res://script/objetivos.gd")
const Apariciones = preload("res://script/apariciones.gd")
const Voces = preload("res://script/voces.gd")
const Puertas = preload("res://script/puertas.gd")

const SPAWN := Vector3(-31.0, 1.0, -114.0)
const MONSTER_DELAY := 8.0  # segundos de calma tras usar la ouija
const PATROL_POINTS := 16
const LAMPS := 12
const LUZ_AMBIENTE := 0.45
const NIEBLA := 20.0  # más allá todo es negro y ni se dibuja
const NEGRO := Color(0.006, 0.007, 0.012)
const STEP_HEIGHT := 0.45

var enemy: CharacterBody3D
var patrol: Array[Node3D] = []
var player: CharacterBody3D
var flicker: Array[OmniLight3D] = []
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	var house: Node3D = load("res://assets/house/abandoned_house.glb").instantiate()
	add_child(house)
	Parts.add_collisions(house)
	_apagar_brillos(house)
	_add_night()
	_add_lamps(house)
	var puertas := Puertas.new()
	puertas.name = "puertas"
	puertas.nivel = self
	add_child(puertas)
	puertas.montar(house.get_node("Casa/Puerta"))
	Parts.merge(house)  # después de las colisiones y las lámparas, que usan las piezas sueltas
	_limit_resolution()
	_add_fence()
	_add_sound()
	var region := NavigationRegion3D.new()
	region.navigation_mesh = load("res://assets/house/navmesh.res")
	NavigationServer3D.map_set_cell_size(get_world_3d().navigation_map, 0.1)
	NavigationServer3D.map_set_cell_height(get_world_3d().navigation_map, 0.1)
	# La ruta se calcula a la altura del origen del monstruo (1 m sobre sus pies);
	# si no, en las escaleras oscila entre dos puntos.
	region.position.y = 1.0
	add_child(region)
	_add_player()
	_add_enemy(region.navigation_mesh)
	_add_objectives(region.navigation_mesh)
	var sustos := Apariciones.new()
	sustos.name = "apariciones"
	sustos.nivel = self
	add_child(sustos)
	var voces := Voces.new()
	voces.name = "voces"
	voces.nivel = self
	add_child(voces)


func _add_night() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = NEGRO
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.22, 0.27, 0.42)
	env.ambient_light_energy = LUZ_AMBIENTE  # sin linterna apenas se adivinan las formas
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = NEGRO
	env.fog_depth_begin = 3.0
	env.fog_depth_end = NIEBLA
	env.fog_depth_curve = 0.8
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


# Las pantallas de móvil muy densas pedirían dibujar el 3D a más de 1080 líneas.
func _limit_resolution() -> void:
	var view := get_viewport()
	var lines := mini(view.size.x, view.size.y)
	if view.scaling_3d_scale >= 1.0 and lines > 1080:
		view.scaling_3d_scale = 1080.0 / lines


# Sube peldaños bajos (entradas y escaleras): el jugador original no sabe hacerlo.
func _physics_process(delta: float) -> void:
	if not player or not player.is_on_floor():
		return
	var input := Input.get_vector("left", "right", "move_forward", "move_backward")
	if input == Vector2.ZERO:
		return
	var motion := player.transform.basis * Vector3(input.x, 0, input.y).normalized() * maxf(player.SPEED * delta, 0.15)
	if not player.test_move(player.global_transform, motion):
		return
	var raised := player.global_transform.translated(Vector3.UP * STEP_HEIGHT)
	if player.test_move(player.global_transform, Vector3.UP * STEP_HEIGHT) or player.test_move(raised, motion):
		return
	var landing := KinematicCollision3D.new()
	if player.test_move(raised.translated(motion), Vector3.DOWN * STEP_HEIGHT, landing):
		var height := STEP_HEIGHT + landing.get_travel().y
		if height > 0.02:
			player.global_position += Vector3.UP * height + motion * 0.5


# Las bombillas y ventanas del modelo brillan solas: a oscuras no debe verse nada.
func _apagar_brillos(house: Node3D) -> void:
	var hechos := {}
	for m in house.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var mat: Material = m.get_active_material(i)
			if mat is BaseMaterial3D and not hechos.has(mat):
				hechos[mat] = true
				mat.emission_enabled = false
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL


# Las lámparas están siempre apagadas; solo chisporrotean cuando el monstruo anda cerca.
func _add_lamps(house: Node3D) -> void:
	var spots: Array[Vector3] = []
	for group_name in ["Lamparas", "Focos"]:
		var group := house.get_node_or_null(group_name)
		if group:
			for m in group.find_children("*", "MeshInstance3D", true, false):
				spots.append(m.global_transform * m.get_aabb().get_center())
	for spot in _spread(spots, LAMPS):
		var light := OmniLight3D.new()
		light.position = spot + Vector3.DOWN * 0.35
		light.light_color = Color(1.0, 0.72, 0.42)
		light.omni_range = 6.5
		light.shadow_enabled = false
		light.visible = false
		add_child(light)
		flicker.append(light)


var _chispa := 0.0


func _process(delta: float) -> void:
	_chispa -= delta
	if _chispa > 0.0 or not enemy:
		return
	_chispa = 0.07
	var cerca: bool = enemy.visible and player.global_position.distance_to(enemy.global_position) < 16.0
	for light in flicker:
		light.visible = cerca and light.position.distance_to(enemy.global_position) < 9.0 and rng.randf() < 0.35
		if light.visible:
			light.light_energy = rng.randf_range(0.3, 1.4)


# Paredes invisibles alrededor del terreno para no caer fuera del mapa.
func _add_fence() -> void:
	var lo := Vector2(-62.0, -150.0)
	var hi := Vector2(-18.4, -105.5)
	var mid := (lo + hi) / 2.0
	var size := hi - lo
	for wall in [
		[Vector3(mid.x, 3, lo.y), Vector3(size.x, 10, 0.3)],
		[Vector3(mid.x, 3, hi.y), Vector3(size.x, 10, 0.3)],
		[Vector3(lo.x, 3, mid.y), Vector3(0.3, 10, size.y)],
		[Vector3(hi.x, 3, mid.y), Vector3(0.3, 10, size.y)],
	]:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = wall[1]
		shape.shape = box
		body.position = wall[0]
		body.add_child(shape)
		add_child(body)


func _add_sound() -> void:
	var music := AudioStreamPlayer.new()
	var stream: AudioStreamMP3 = load("res://sounds/universfield-dark-crime-atmosphere-04-30s-335783.mp3")
	stream.loop = true
	music.stream = stream
	music.volume_db = -8.0
	add_child(music)
	music.play()


func _add_player() -> void:
	player = load("res://scenes/player.tscn").instantiate()
	player.position = SPAWN
	# Más estrecho que en el nivel original: aquí las puertas miden 1,1 m.
	var shape: CollisionShape3D = player.get_node("CollisionShape3D")
	shape.shape = shape.shape.duplicate()
	shape.shape.radius = 0.3
	player.floor_snap_length = 0.4
	add_child(player)
	var propio := Node.new()
	propio.set_script(load("res://script/cuerpo_propio.gd"))
	player.add_child(propio)
	(player.get_node("fp_camera") as Camera3D).far = NIEBLA + 1.0
	# El rayo de interacción también mira la capa 2 (objetos de historia).
	var rayo := player.get_node("fp_camera/RayCast3D") as RayCast3D
	rayo.collision_mask |= 2
	# Nacía 43 cm por delante de los ojos: de cerca no detectaba ni puertas ni objetos.
	rayo.position = Vector3.ZERO
	rayo.add_exception(player)


func _add_enemy(nm: NavigationMesh) -> void:
	# Puntos de patrulla dentro de la casa, repartidos por las tres plantas.
	var verts := nm.get_vertices()
	var inside: Array[Vector3] = []
	for p in nm.get_polygon_count():
		var poly := nm.get_polygon(p)
		var c := Vector3.ZERO
		for i in poly:
			c += verts[i]
		c /= poly.size()
		if c.x > -56.5 and c.x < -23.0 and c.z > -137.5 and c.z < -120.0 and c.y < 5.0:
			inside.append(c)
	var points: Array[Node3D] = []
	for pos in _spread(inside, PATROL_POINTS):
		var marker := Marker3D.new()
		marker.position = pos + Vector3.UP
		add_child(marker)
		points.append(marker)

	enemy = load("res://scenes/enemy.tscn").instantiate()
	enemy.name = "enemy"
	enemy.patrol_destination = points
	enemy.position = _farthest(points, SPAWN)
	var agent: NavigationAgent3D = enemy.get_node("NavigationAgent3D")
	agent.path_desired_distance = 0.6
	agent.avoidance_enabled = false
	var body: CollisionShape3D = enemy.get_node("CollisionShape3D")
	body.shape = body.shape.duplicate()
	body.shape.radius = 0.3
	# Los rayos de visión estaban pensados para el monstruo a escala 2.
	for ray in ["chasecast", "chasecast2", "chasecast3", "chasecast4", "chasecast5"]:
		var cast: RayCast3D = enemy.get_node(ray)
		cast.target_position *= 3.0
	enemy.visible = false
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(enemy)
	patrol = points


# Lo llama la ouija: el monstruo aparece lejos de quien la usó.
func despertar_monstruo() -> void:
	await get_tree().create_timer(MONSTER_DELAY, false).timeout
	enemy.position = _farthest(patrol, player.position)
	enemy.visible = true
	enemy.process_mode = Node.PROCESS_MODE_INHERIT


# La ouija va en la planta baja, cerca del centro; los recuerdos, repartidos por las tres.
func _add_objectives(nm: NavigationMesh) -> void:
	var verts := nm.get_vertices()
	var spots: Array[Vector3] = []
	var center := Vector3(-40.0, 0.0, -129.0)
	var ouija := Vector3.INF
	for p in nm.get_polygon_count():
		var poly := nm.get_polygon(p)
		var c := Vector3.ZERO
		for i in poly:
			c += verts[i]
		c /= poly.size()
		if c.x > -56.5 and c.x < -23.0 and c.z > -137.5 and c.z < -120.0 and c.y < 5.0:
			spots.append(c)
			if absf(c.y) < 0.3 and c.distance_to(center) < ouija.distance_to(center):
				ouija = c
	spots.push_front(ouija)
	var chosen := _spread(spots, 6)
	chosen.pop_front()
	var goals := Objetivos.new()
	goals.name = "objetivos"
	add_child(goals)
	goals.iniciar(self, player.get_node("player_ui"), ouija, chosen)


func _farthest(points: Array[Node3D], from: Vector3) -> Vector3:
	var best := points[0].position
	for p in points:
		if p.position.distance_to(from) > best.distance_to(from):
			best = p.position
	return best


# Elige `count` puntos lo más separados posible entre sí.
func _spread(points: Array[Vector3], count: int) -> Array[Vector3]:
	var chosen: Array[Vector3] = []
	if points.is_empty():
		return chosen
	chosen.append(points[0])
	while chosen.size() < mini(count, points.size()):
		var best := points[0]
		var best_dist := -1.0
		for p in points:
			var d := INF
			for c in chosen:
				d = minf(d, p.distance_squared_to(c))
			if d > best_dist:
				best = p
				best_dist = d
		chosen.append(best)
	return chosen
