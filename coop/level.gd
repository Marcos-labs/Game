class_name CoopLevel
extends Node3D
## The warehouse: built from room rectangles on a grid, so the same data drives
## walls, monster pathfinding and line of sight.

const CELL := 2.5
const W := 48
const H := 58
const ROOF_H := 28       # everything south of this row is open sky
const WALL_H := 3.2
const CHUNK := 5

# name: Rect2i(x, y, width, height) in cells
const ROOMS := {
	"entrada": Rect2i(14, 23, 6, 4),
	"hall": Rect2i(11, 12, 12, 7),
	"almacen": Rect2i(1, 10, 8, 11),
	"lab": Rect2i(25, 10, 8, 11),
	"nido": Rect2i(12, 1, 10, 7),
	"calderas": Rect2i(1, 1, 7, 6),
	"oficina": Rect2i(26, 1, 7, 6),
	"banos": Rect2i(1, 23, 6, 4),
	"taller": Rect2i(27, 23, 6, 4),
	"patio": Rect2i(1, 29, 32, 12),
	"dormitorio": Rect2i(36, 1, 9, 6),
	"cocina": Rect2i(36, 10, 10, 8),
	"ninos": Rect2i(37, 20, 8, 7),
	"bosque": Rect2i(1, 43, 46, 14),
}
const CORRIDORS := [
	Rect2i(16, 19, 2, 4), Rect2i(9, 15, 2, 2), Rect2i(23, 14, 2, 2), Rect2i(16, 8, 2, 4),
	Rect2i(3, 7, 2, 3), Rect2i(29, 7, 2, 3), Rect2i(8, 3, 4, 2), Rect2i(22, 3, 4, 2),
	Rect2i(3, 21, 2, 2), Rect2i(7, 24, 7, 2), Rect2i(29, 21, 2, 2), Rect2i(20, 24, 7, 2),
	Rect2i(16, 27, 2, 2), Rect2i(3, 27, 2, 2), Rect2i(29, 27, 2, 2),
	# ala este y salida al bosque
	Rect2i(33, 3, 3, 2), Rect2i(33, 14, 3, 2), Rect2i(40, 7, 2, 3), Rect2i(40, 18, 2, 2),
	Rect2i(33, 24, 4, 2), Rect2i(5, 41, 2, 2), Rect2i(22, 41, 2, 2), Rect2i(30, 41, 2, 2),
	# recovecos: la casa deja de ser una cuadrícula
	Rect2i(9, 11, 2, 3), Rect2i(23, 17, 2, 3), Rect2i(12, 19, 3, 2), Rect2i(9, 2, 2, 1),
	Rect2i(33, 11, 2, 2), Rect2i(45, 12, 2, 4), Rect2i(35, 21, 2, 2), Rect2i(45, 3, 2, 2),
	Rect2i(33, 30, 4, 6), Rect2i(37, 32, 6, 3),
]
# Tabiques y setos: [rect] de celdas macizas dentro de las estancias.
const WALLS := [
	Rect2i(20, 16, 3, 1), Rect2i(12, 16, 2, 1), Rect2i(38, 13, 1, 3), Rect2i(42, 10, 1, 3),
	Rect2i(39, 4, 1, 3), Rect2i(41, 23, 4, 1), Rect2i(24, 29, 1, 3), Rect2i(9, 34, 4, 1),
	# invernadero en ruinas
	Rect2i(34, 45, 9, 1), Rect2i(34, 46, 1, 6), Rect2i(42, 46, 1, 6), Rect2i(34, 52, 3, 1), Rect2i(39, 52, 4, 1),
	# laberinto de setos
	Rect2i(5, 46, 1, 7), Rect2i(6, 46, 5, 1), Rect2i(9, 49, 1, 6), Rect2i(10, 49, 4, 1), Rect2i(13, 45, 1, 3),
	Rect2i(22, 47, 6, 1), Rect2i(27, 48, 1, 5), Rect2i(20, 52, 4, 1),
]
# Shutters that close during a lockdown and split the group.
const GATES := [
	Rect2i(16, 19, 2, 1), Rect2i(10, 15, 1, 2), Rect2i(23, 14, 1, 2), Rect2i(16, 11, 2, 1),
]
const PILLARS := [
	# shelves and benches: break the line of sight inside big rooms
	Vector2i(3, 12), Vector2i(3, 13), Vector2i(3, 14), Vector2i(6, 12), Vector2i(6, 13), Vector2i(6, 14),
	Vector2i(3, 17), Vector2i(3, 18), Vector2i(6, 17), Vector2i(6, 18),
	Vector2i(27, 12), Vector2i(28, 12), Vector2i(30, 12), Vector2i(27, 15), Vector2i(28, 15),
	Vector2i(30, 15), Vector2i(27, 18), Vector2i(28, 18), Vector2i(30, 18),
	Vector2i(14, 14), Vector2i(19, 14), Vector2i(14, 16), Vector2i(19, 16),
]
# cover in the yard: [cell, model, scale, turn]
const YARD := [
	[Vector2i(7, 32), "car_sedan", 4.6, 0.3], [Vector2i(7, 33), "car_police", 4.6, 1.8],
	[Vector2i(12, 36), "tree_dead_large", 1.3, 0.0], [Vector2i(14, 31), "box_stacked", 0.6, 0.4],
	[Vector2i(22, 33), "car_stationwagon", 4.6, -0.9], [Vector2i(23, 33), "crates_stacked", 1.1, 0.0],
	[Vector2i(27, 37), "tree_pine_orange_large", 0.9, 1.0], [Vector2i(4, 37), "tree_dead_medium", 1.2, 2.0],
	[Vector2i(19, 37), "dumpster", 5.0, 0.2], [Vector2i(11, 31), "tree_dead_medium", 1.1, 4.0],
	[Vector2i(27, 31), "box_stacked", 0.6, 1.2], [Vector2i(9, 38), "dumpster", 5.0, 1.7],
	[Vector2i(29, 34), "tree_dead_large", 1.1, 3.0], [Vector2i(17, 33), "keg_decorated", 0.7, 0.0],
	# muebles
	[Vector2i(37, 2), "cabinet_medium_decorated", 1.0, 0.0], [Vector2i(43, 2), "couch", 0.8, 0.0],
	[Vector2i(40, 13), "table_medium_long", 0.9, 0.0], [Vector2i(41, 13), "chair_A", 1.0, -1.6],
	[Vector2i(44, 11), "shelf_B_large_decorated", 1.0, 0.0], [Vector2i(38, 22), "coffin", 0.7, 1.2],
	[Vector2i(43, 25), "lamp_standing", 1.0, 0.0], [Vector2i(17, 15), "table_long", 0.6, 1.57],
	# bosque y cementerio
	[Vector2i(3, 55), "tree_dead_large", 1.4, 0.0], [Vector2i(8, 44), "tree_dead_medium", 1.3, 1.0],
	[Vector2i(16, 46), "tree_pine_orange_large", 1.0, 2.0], [Vector2i(19, 49), "tree_dead_large", 1.2, 3.0],
	[Vector2i(31, 46), "tree_pine_orange_large", 0.9, 0.5], [Vector2i(32, 54), "tree_dead_medium", 1.2, 4.0],
	[Vector2i(45, 55), "tree_dead_large", 1.3, 5.0], [Vector2i(45, 46), "tree_pine_orange_large", 1.1, 1.0],
	[Vector2i(14, 54), "gravestone", 0.9, 0.2], [Vector2i(16, 54), "gravestone", 0.9, -0.3],
	[Vector2i(18, 53), "gravestone", 0.9, 0.5], [Vector2i(15, 51), "gravestone", 0.9, 0.1],
	[Vector2i(29, 55), "car_sedan", 4.6, 2.4], [Vector2i(38, 48), "crates_stacked", 1.1, 0.3],
]
const CRATES := ["crates_stacked", "box_stacked", "box_large", "barrel_large"]
# decoration against walls: [cell, model, scale, turn]
const DECOR := [
	[Vector2i(43, 5), "bed", 1.0, 0.0], [Vector2i(38, 2), "bed", 1.0, 0.0], [Vector2i(43, 21), "bed", 1.0, 0.0],
	[Vector2i(37, 10), "fridge", 1.0, 0.0], [Vector2i(39, 10), "table_long", 1.0, 0.0],
	[Vector2i(40, 3), "rug", 1.0, 0.0], [Vector2i(40, 23), "rug", 1.0, 0.3], [Vector2i(17, 14), "rug", 1.0, 0.0],
	[Vector2i(14, 13), "couch", 1.0, 0.0], [Vector2i(13, 14), "chair_A", 1.0, 1.4], [Vector2i(19, 17), "couch", 1.0, PI],
	[Vector2i(21, 17), "cabinet_medium_decorated", 1.0, PI], [Vector2i(36, 6), "shelf_A_big", 1.0, PI / 2],
	[Vector2i(44, 26), "shelf_A_big", 1.0, -PI / 2], [Vector2i(11, 12), "lamp_standing", 1.0, 0.8],
	[Vector2i(27, 1), "shelf_B_large_decorated", 1.0, 0.0], [Vector2i(29, 3), "table_medium_long", 0.9, 0.3],
	[Vector2i(29, 4), "chair_A", 1.0, 2.8], [Vector2i(32, 5), "cabinet_medium_decorated", 1.0, -PI / 2],
	[Vector2i(11, 18), "couch", 0.8, PI / 2], [Vector2i(22, 12), "lamp_standing", 1.0, 0.0],
	[Vector2i(1, 1), "barrel_large", 0.8, 0.0], [Vector2i(2, 1), "barrel_small_stack", 0.8, 0.3],
	[Vector2i(7, 6), "barrel_large", 0.8, 0.0], [Vector2i(31, 26), "table_long", 0.6, PI / 2],
	[Vector2i(1, 26), "trash_A", 5.0, 0.0], [Vector2i(21, 1), "coffin", 0.7, 0.4],
	[Vector2i(12, 7), "candle_triple", 1.2, 0.0], [Vector2i(14, 40), "lantern_standing", 1.4, 0.0],
	[Vector2i(20, 40), "lantern_standing", 1.4, 0.0], [Vector2i(2, 40), "gravestone", 0.9, 3.0],
]

var solid: Dictionary = {}
var astar := AStarGrid2D.new()
var gate_nodes: Array[Node3D] = []
var lamps: Array[OmniLight3D] = []
var gates_closed := false
var sky_light: OmniLight3D
var storm_t := 9.0

## Lightning over the yard: two quick flashes now and then.
func _process(delta: float) -> void:
	if not sky_light:
		return
	storm_t -= delta
	if storm_t <= 0.0:
		storm_t = randf_range(9.0, 26.0)
		var tw := create_tween()
		for e in [5.0, 0.7, 3.5, 0.7]:
			tw.tween_property(sky_light, "light_energy", e, 0.07)

func _ready() -> void:
	_carve()
	_setup_astar()
	_build_geometry()
	_build_gates()
	_build_lamps()
	_build_signs()
	CoopDressing.build(self)

func _carve() -> void:
	for x in W:
		for y in H:
			solid[Vector2i(x, y)] = true
	for r in ROOMS.values() + CORRIDORS:
		for x in range(r.position.x, r.end.x):
			for y in range(r.position.y, r.end.y):
				solid[Vector2i(x, y)] = false
	for r in WALLS:
		for x in range(r.position.x, r.end.x):
			for y in range(r.position.y, r.end.y):
				solid[Vector2i(x, y)] = true
	for p in PILLARS:
		solid[p] = true
	for e in YARD:
		solid[e[0]] = true

func _setup_astar() -> void:
	astar.region = Rect2i(0, 0, W, H)
	astar.cell_size = Vector2.ONE
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for c in solid:
		astar.set_point_solid(c, solid[c])

static func cell_pos(c: Vector2i, y := 0.0) -> Vector3:
	return Vector3((c.x + 0.5) * CELL, y, (c.y + 0.5) * CELL)

static func pos_cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int(floor(p.x / CELL)), 0, W - 1), clampi(int(floor(p.z / CELL)), 0, H - 1))

func is_open(c: Vector2i) -> bool:
	return solid.has(c) and not solid[c] and not astar.is_point_solid(c)

func nearest_open(c: Vector2i) -> Vector2i:
	if is_open(c):
		return c
	for r in range(1, 6):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if is_open(c + Vector2i(dx, dy)):
					return c + Vector2i(dx, dy)
	return c

func path(from: Vector3, to: Vector3, ignore_gates := false) -> PackedVector3Array:
	var out := PackedVector3Array()
	var reopen: Array[Vector2i] = []
	if ignore_gates and gates_closed:
		for r in GATES:
			for x in range(r.position.x, r.end.x):
				for y in range(r.position.y, r.end.y):
					reopen.append(Vector2i(x, y))
		for c in reopen:
			astar.set_point_solid(c, false)
	var cells := astar.get_id_path(nearest_open(pos_cell(from)), nearest_open(pos_cell(to)), true)
	for c in reopen:
		astar.set_point_solid(c, true)
	for i in range(1, cells.size()):
		out.append(cell_pos(cells[i]))
	return out

func line_of_sight(a: Vector3, b: Vector3) -> bool:
	var dist := Vector2(b.x - a.x, b.z - a.z).length()
	var steps := int(dist / 0.4) + 1
	for i in range(1, steps):
		if not is_open(pos_cell(a.lerp(b, float(i) / steps))):
			return false
	return true

func set_gates(closed: bool) -> void:
	if closed == gates_closed:
		return
	gates_closed = closed
	for r in GATES:
		for x in range(r.position.x, r.end.x):
			for y in range(r.position.y, r.end.y):
				astar.set_point_solid(Vector2i(x, y), closed)
	for g in gate_nodes:
		var tw := create_tween()
		tw.tween_property(g, "position:y", WALL_H * 0.5 if closed else WALL_H * 1.6, 0.35 if closed else 1.2)
		var shape := g.get_child(1) as CollisionShape3D
		shape.set_deferred("disabled", not closed)

static func noise_material(base: Color, grain: float, scale: float) -> StandardMaterial3D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(base.to_rgba32())
	for x in 32:
		for y in 32:
			var k := 1.0 - rng.randf() * grain
			if x % 16 == 0 or y % 16 == 0:
				k *= 0.6
			img.set_pixel(x, y, Color(base.r * k, base.g * k, base.b * k))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = 1.0
	return m

func box(size: Vector3, pos: Vector3, mat: Material, collide := true, parent: Node = null) -> Node3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	var holder: Node3D
	if collide:
		holder = StaticBody3D.new()
		holder.add_child(mi)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		holder.add_child(cs)
	else:
		holder = mi
	holder.position = pos
	(parent if parent else self).add_child(holder)
	return holder

static func surface(base: Color, tile: float, wet := 0.0, grime := 0.5) -> ShaderMaterial:
	if not _noise:
		var fn := FastNoiseLite.new()
		fn.frequency = 0.02
		fn.fractal_octaves = 4
		_noise = ImageTexture.create_from_image(fn.get_seamless_image(128, 128))
	var m := ShaderMaterial.new()
	m.shader = load("res://coop/shaders/surface.gdshader")
	m.set_shader_parameter("base", base)
	m.set_shader_parameter("tile", tile)
	m.set_shader_parameter("wet", wet)
	m.set_shader_parameter("grime", grime)
	m.set_shader_parameter("noise", _noise)
	return m

static var _noise: ImageTexture

static func textured(name_: String, tile: float, tint: Color, wet := 0.0, rough := 0.85) -> ShaderMaterial:
	surface(tint, tile) # crea la textura de ruido compartida
	var m := ShaderMaterial.new()
	m.shader = load("res://coop/shaders/surface_tex.gdshader")
	m.set_shader_parameter("albedo", load("res://assets/tex/%s_Color.jpg" % name_))
	m.set_shader_parameter("normal_tex", load("res://assets/tex/%s_NormalGL.jpg" % name_))
	m.set_shader_parameter("noise", _noise)
	for p in [["tile", tile], ["tint", tint], ["wet", wet], ["rough", rough]]:
		m.set_shader_parameter(p[0], p[1])
	return m

## A piece of furniture or yard clutter that stops being drawn when far away.
func prop(name_: String, pos: Vector3, _scale: float, turn: float) -> Node3D:
	var n := CoopFurniture.build(name_)
	n.position = pos
	n.rotation.y = turn
	add_child(n)
	var meshes := n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		meshes.append(n)
	for mi in meshes:
		mi.visibility_range_end = 40.0
	return n

func _build_geometry() -> void:
	var wall_mat := textured("wall_plaster_dirty", 3.2, Color(0.52, 0.49, 0.43))
	wall_mat.set_shader_parameter("wain", load("res://assets/tex/wood_Color.jpg"))
	wall_mat.set_shader_parameter("wain_height", 1.05)
	var yard_wall := textured("wall_brick", 2.5, Color(0.42, 0.36, 0.34))
	var floor_mat := textured("wood", 2.5, Color(0.48, 0.43, 0.39), 0.0, 0.8)
	var yard_mat := textured("street_asphalt_wet", 3.0, Color(0.42, 0.46, 0.38), 0.35)
	var ceil_mat := textured("sidewalk_concrete", 4.0, Color(0.3, 0.28, 0.26))
	# suelos propios por estancia
	var tiles := textured("hospital_small_tiles", 1.6, Color(0.62, 0.66, 0.6), 0.25, 0.3)
	var concrete := textured("sidewalk_concrete", 3.0, Color(0.55, 0.53, 0.5), 0.3)
	var own := {"banos": tiles, "cocina": tiles, "lab": tiles, "calderas": concrete, "taller": concrete, "nido": concrete}
	for k in own:
		var r: Rect2i = ROOMS[k]
		box(Vector3(r.size.x * CELL, 0.02, r.size.y * CELL), Vector3((r.position.x + r.size.x * 0.5) * CELL, 0.005, (r.position.y + r.size.y * 0.5) * CELL), own[k], false)
	var wall_mesh := BoxMesh.new()
	wall_mesh.size = Vector3(CELL, WALL_H, CELL)

	var body := StaticBody3D.new()
	add_child(body)
	var walls: Dictionary = {}
	var yard_cells := YARD.map(func(e): return e[0])
	for c in solid:
		if not solid[c] or not _touches_floor(c):
			continue
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = wall_mesh.size
		cs.shape = sh
		cs.position = cell_pos(c, WALL_H * 0.5)
		body.add_child(cs)
		if c in PILLARS:
			var k: int = absi(c.x * 7 + c.y * 3) % CRATES.size()
			prop(CRATES[k], cell_pos(c), 1.0, (c.x + c.y) % 4 * PI / 2)
			continue
		if c in yard_cells:
			continue
		var key := [c.x / CHUNK, c.y / CHUNK, c.y >= ROOF_H - 1]
		if not walls.has(key):
			walls[key] = []
		walls[key].append(cell_pos(c, WALL_H * 0.5))

	# One MultiMesh per chunk keeps draw calls low on phones without running
	# into the per-object light limit.
	for key in walls:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = wall_mesh
		mm.instance_count = walls[key].size()
		for i in walls[key].size():
			mm.set_instance_transform(i, Transform3D(Basis(), walls[key][i]))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = yard_wall if key[2] else wall_mat
		add_child(mmi)

	for cx in range(0, W, CHUNK):
		for cy in range(0, H, CHUNK):
			var sx := mini(CHUNK, W - cx) * CELL
			var sz := mini(CHUNK, H - cy) * CELL
			var mid := Vector3(cx * CELL + sx * 0.5, 0, cy * CELL + sz * 0.5)
			box(Vector3(sx, 0.2, sz), mid + Vector3(0, -0.1, 0), yard_mat if cy >= ROOF_H - 3 else floor_mat)
			if cy < ROOF_H:
				var roof := mini(CHUNK, ROOF_H - cy) * CELL
				box(Vector3(sx, 0.2, roof), Vector3(mid.x, WALL_H + 0.1, cy * CELL + roof * 0.5), ceil_mat, false)

	for e in YARD:
		prop(e[1], cell_pos(e[0]), e[2], e[3])
	for e in DECOR:
		prop(e[1], cell_pos(e[0]), e[2], e[3])
	_hang_walls()
	# dark houses beyond the trees, a few windows still lit
	var brick := textured("wall_brick", 3.0, Color(0.25, 0.2, 0.2))
	for i in 9:
		var tall := 7.0 + (i * 5) % 6
		var at := Vector3(i * 14.0 - 2.0, tall * 0.5, H * CELL + 9.0)
		box(Vector3(10.0, tall, 6.0), at, brick, false)
		if i % 2 == 0:
			box(Vector3(0.9, 1.3, 0.1), at + Vector3(1.5 - i % 3, 0.5, -3.05), CoopProps.mat(Color(1.0, 0.7, 0.3), 1.4), false)

## Family portraits and moonlit windows along the walls of every room.
func _hang_walls() -> void:
	for k in ROOMS:
		if k in ["patio", "bosque", "nido", "calderas"]:
			continue
		var r: Rect2i = ROOMS[k]
		for i in range(1, r.size.x, 2):
			var c := Vector2i(r.position.x + i, r.position.y)
			if solid.get(c + Vector2i.UP, true) and not solid.get(c, false):
				var what := "window" if i % 4 == 1 else "painting"
				prop(what, cell_pos(c, 1.7) - Vector3(0, 0, CELL * 0.5 - 0.04), 1.0, 0.0)
		for i in range(1, r.size.y, 3):
			var c := Vector2i(r.position.x, r.position.y + i)
			if solid.get(c + Vector2i.LEFT, true) and not solid.get(c, false):
				prop("painting", cell_pos(c, 1.7) - Vector3(CELL * 0.5 - 0.04, 0, 0), 1.0, PI / 2)

func _touches_floor(c: Vector2i) -> bool:
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var n := c + Vector2i(dx, dy)
			if solid.has(n) and not solid[n]:
				return true
	return false

func _build_gates() -> void:
	var mat := textured("metal_rusty_paint", 2.0, Color(0.9, 0.55, 0.45), 0.0, 0.5)
	for r in GATES:
		var size := Vector3(r.size.x * CELL, WALL_H, r.size.y * CELL)
		# thin shutter, oriented across the corridor
		if r.size.x > r.size.y:
			size.z = 0.3
		else:
			size.x = 0.3
		var mid := Vector3((r.position.x + r.size.x * 0.5) * CELL, WALL_H * 1.6, (r.position.y + r.size.y * 0.5) * CELL)
		var g := box(size, mid, mat)
		(g.get_child(1) as CollisionShape3D).disabled = true
		gate_nodes.append(g)

func _build_lamps() -> void:
	for cell in [Vector2i(6, 35), Vector2i(17, 35), Vector2i(28, 35), Vector2i(17, 46), Vector2i(29, 50), Vector2i(4, 50)]:
		var street := prop("streetlight", cell_pos(cell), 4.5, 0.0)
		var sl := OmniLight3D.new()
		sl.position = street.position + Vector3(0, 4.4, 0)
		sl.omni_range = 16.0
		sl.light_specular = 0.15
		sl.light_energy = 1.3
		sl.light_color = Color(0.55, 0.68, 1.0)
		sl.distance_fade_enabled = true
		sl.distance_fade_begin = 32.0
		add_child(sl)
		lamps.append(sl)
		_shaft(sl.position, 4.4, sl.light_color)
	# moonlight over the whole yard
	var moonlight := OmniLight3D.new()
	moonlight.position = Vector3(W * CELL * 0.5, 14.0, 44.0 * CELL)
	moonlight.omni_range = 42.0
	moonlight.light_specular = 0.05
	moonlight.omni_attenuation = 0.5
	moonlight.light_energy = 0.7
	moonlight.light_color = Color(0.45, 0.55, 0.9)
	sky_light = moonlight
	moonlight.distance_fade_enabled = true
	moonlight.distance_fade_begin = 55.0
	add_child(moonlight)
	_build_rain()
	for name_ in ROOMS:
		if name_ in ["patio", "bosque"]:
			continue
		var r: Rect2i = ROOMS[name_]
		var spots := [Vector2(r.position) + Vector2(r.size) * 0.5]
		if r.size.x * r.size.y > 60:
			spots = [Vector2(r.position) + Vector2(r.size) * Vector2(0.5, 0.25), Vector2(r.position) + Vector2(r.size) * Vector2(0.5, 0.75)]
		for s in spots:
			var l := OmniLight3D.new()
			l.position = Vector3(s.x * CELL, WALL_H - 0.4, s.y * CELL)
			l.omni_range = 10.0
			l.light_energy = 0.75
			l.light_specular = 0.15
			l.light_color = Color(1.0, 0.25, 0.2) if name_ == "nido" else Color(1.0, 0.72, 0.45)
			l.distance_fade_enabled = true
			l.distance_fade_begin = 28.0
			l.distance_fade_length = 6.0
			add_child(l)
			lamps.append(l)
			_shaft(l.position, WALL_H - 0.4, l.light_color)
			CoopDressing.fitting(self, l.position, l.light_color)

func _build_rain() -> void:
	var drop := QuadMesh.new()
	drop.size = Vector2(0.012, 0.35)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.6, 0.7, 1.0, 0.28)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	drop.material = m
	var rain := CPUParticles3D.new()
	rain.mesh = drop
	rain.amount = 250 if Quality.is_low() else 800
	rain.lifetime = 0.8
	rain.preprocess = 0.8
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(W * CELL * 0.5, 0.1, 14.0 * CELL)
	rain.direction = Vector3.DOWN
	rain.spread = 2.0
	rain.gravity = Vector3.ZERO
	rain.initial_velocity_min = 9.0
	rain.initial_velocity_max = 11.0
	rain.position = Vector3(W * CELL * 0.5, 8.0, 43.0 * CELL)
	add_child(rain)

## Fake volumetric light: an additive cone under each lamp.
func _shaft(top: Vector3, height: float, color: Color) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.15
	cone.bottom_radius = height * 0.42
	cone.height = height
	cone.radial_segments = 16
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var m := ShaderMaterial.new()
	m.shader = load("res://coop/shaders/shaft.gdshader")
	m.set_shader_parameter("color", color)
	var mi := MeshInstance3D.new()
	mi.mesh = cone
	mi.material_override = m
	mi.position = top - Vector3(0, height * 0.5, 0)
	mi.visibility_range_end = 30.0
	add_child(mi)

func set_power(on: bool) -> void:
	for l in lamps:
		l.light_energy = 1.35 if on else 0.75

func _build_signs() -> void:
	var names := {
		"entrada": "SALIDA", "hall": "SALÓN", "almacen": "BIBLIOTECA", "lab": "COMEDOR",
		"nido": "SÓTANO DE LA MADRE", "calderas": "LAVADERO", "oficina": "DESPACHO DE JAKE",
		"banos": "BAÑOS", "taller": "GARAJE", "patio": "JARDÍN",
		"dormitorio": "DORMITORIO", "cocina": "COCINA", "ninos": "CUARTO DE NIÑOS", "bosque": "EL BOSQUE",
	}
	var font := load("res://assets/VT323-Regular.ttf")
	for k in names:
		var r: Rect2i = ROOMS[k]
		var l := Label3D.new()
		l.text = names[k]
		l.font = font
		l.font_size = 96
		l.pixel_size = 0.005
		l.modulate = Color(0.8, 0.75, 0.6)
		l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		l.position = Vector3((r.position.x + r.size.x * 0.5) * CELL, WALL_H - 0.35, (r.position.y + r.size.y * 0.5) * CELL)
		add_child(l)
