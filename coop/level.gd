class_name CoopLevel
extends Node3D
## The warehouse: built from room rectangles on a grid, so the same data drives
## walls, monster pathfinding and line of sight.

const CELL := 2.5
const W := 34
const H := 28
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
}
const CORRIDORS := [
	Rect2i(16, 19, 2, 4), Rect2i(9, 15, 2, 2), Rect2i(23, 14, 2, 2), Rect2i(16, 8, 2, 4),
	Rect2i(3, 7, 2, 3), Rect2i(29, 7, 2, 3), Rect2i(8, 3, 4, 2), Rect2i(22, 3, 4, 2),
	Rect2i(3, 21, 2, 2), Rect2i(7, 24, 7, 2), Rect2i(29, 21, 2, 2), Rect2i(20, 24, 7, 2),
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

var solid: Dictionary = {}
var astar := AStarGrid2D.new()
var gate_nodes: Array[Node3D] = []
var lamps: Array[OmniLight3D] = []
var gates_closed := false

func _ready() -> void:
	_carve()
	_setup_astar()
	_build_geometry()
	_build_gates()
	_build_lamps()
	_build_signs()

func _carve() -> void:
	for x in W:
		for y in H:
			solid[Vector2i(x, y)] = true
	for r in ROOMS.values() + CORRIDORS:
		for x in range(r.position.x, r.end.x):
			for y in range(r.position.y, r.end.y):
				solid[Vector2i(x, y)] = false
	for p in PILLARS:
		solid[p] = true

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

func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var cells := astar.get_id_path(nearest_open(pos_cell(from)), nearest_open(pos_cell(to)), true)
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

func _build_geometry() -> void:
	var wall_mat := noise_material(Color(0.36, 0.33, 0.29), 0.45, 0.5)
	var shelf_mat := noise_material(Color(0.33, 0.22, 0.12), 0.5, 0.8)
	var floor_mat := noise_material(Color(0.20, 0.19, 0.18), 0.4, 0.4)
	var ceil_mat := noise_material(Color(0.11, 0.11, 0.12), 0.3, 0.4)
	var wall_mesh := BoxMesh.new()
	wall_mesh.size = Vector3(CELL, WALL_H, CELL)

	var body := StaticBody3D.new()
	add_child(body)
	var walls: Dictionary = {}
	for c in solid:
		if not solid[c] or not _touches_floor(c):
			continue
		var shelf: bool = c in PILLARS
		var key := [c.x / CHUNK, c.y / CHUNK, shelf]
		if not walls.has(key):
			walls[key] = []
		walls[key].append(cell_pos(c, WALL_H * 0.5))
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = wall_mesh.size
		cs.shape = sh
		cs.position = cell_pos(c, WALL_H * 0.5)
		body.add_child(cs)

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
		mmi.material_override = shelf_mat if key[2] else wall_mat
		add_child(mmi)

	for cx in range(0, W, CHUNK):
		for cy in range(0, H, CHUNK):
			var sx := mini(CHUNK, W - cx) * CELL
			var sz := mini(CHUNK, H - cy) * CELL
			var mid := Vector3(cx * CELL + sx * 0.5, 0, cy * CELL + sz * 0.5)
			box(Vector3(sx, 0.2, sz), mid + Vector3(0, -0.1, 0), floor_mat)
			box(Vector3(sx, 0.2, sz), mid + Vector3(0, WALL_H + 0.1, 0), ceil_mat, false)

func _touches_floor(c: Vector2i) -> bool:
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var n := c + Vector2i(dx, dy)
			if solid.has(n) and not solid[n]:
				return true
	return false

func _build_gates() -> void:
	var mat := noise_material(Color(0.45, 0.12, 0.08), 0.5, 1.2)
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
	for name_ in ROOMS:
		var r: Rect2i = ROOMS[name_]
		var spots := [Vector2(r.position) + Vector2(r.size) * 0.5]
		if r.size.x * r.size.y > 60:
			spots = [Vector2(r.position) + Vector2(r.size) * Vector2(0.5, 0.25), Vector2(r.position) + Vector2(r.size) * Vector2(0.5, 0.75)]
		for s in spots:
			var l := OmniLight3D.new()
			l.position = Vector3(s.x * CELL, WALL_H - 0.4, s.y * CELL)
			l.omni_range = 10.0
			l.light_energy = 1.1
			l.light_color = Color(1.0, 0.25, 0.2) if name_ == "nido" else Color(1.0, 0.72, 0.45)
			l.distance_fade_enabled = true
			l.distance_fade_begin = 28.0
			l.distance_fade_length = 6.0
			add_child(l)
			lamps.append(l)

func set_power(on: bool) -> void:
	for l in lamps:
		l.light_energy = 1.9 if on else 1.1

func _build_signs() -> void:
	var names := {
		"entrada": "SALIDA", "hall": "HALL", "almacen": "ALMACÉN", "lab": "LABORATORIO",
		"nido": "IMPRESORA MADRE", "calderas": "CALDERAS", "oficina": "OFICINA",
		"banos": "BAÑOS", "taller": "TALLER",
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
