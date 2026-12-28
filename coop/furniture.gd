class_name CoopFurniture
extends RefCounted
## Furniture and yard pieces: photo-scanned glTF models where a free one exists,
## otherwise solid shapes with real (ambientCG) textures. Sizes are in metres.

const GLB := {
	"couch": ["GlamVelvetSofa", 1.0], "chair_A": ["SheenChair", 1.15],
	"lamp_standing": ["ChairDamaskPurplegold", 1.15], "lantern_standing": ["GlassHurricaneCandleHolder", 2.2],
	"candle_triple": ["GlassHurricaneCandleHolder", 1.2], "streetlight": ["Lantern", 0.171],
}

static var _cache: Dictionary = {}

static func _mat(tex: String, tint: Color, tile := 1.2) -> Material:
	var key := tex + str(tint)
	if not _cache.has(key):
		_cache[key] = CoopLevel.textured(tex, tile, tint, 0.0, 0.8)
	return _cache[key]

static func build(kind: String) -> Node3D:
	if GLB.has(kind):
		var n: Node3D = load("res://assets/furniture/%s.glb" % GLB[kind][0]).instantiate()
		n.scale = Vector3.ONE * float(GLB[kind][1])
		if kind in ["lantern_standing", "candle_triple"]:
			var holder := Node3D.new()
			n.position.y = 0.35 if kind == "lantern_standing" else 0.2
			holder.add_child(n)
			return holder
		return n
	var root := Node3D.new()
	var wood := _mat("wood", Color(0.55, 0.42, 0.34))
	var dark := _mat("wood", Color(0.3, 0.22, 0.18))
	var rust := _mat("metal_rusty_paint", Color(0.6, 0.55, 0.5), 1.5)
	var stone := _mat("sidewalk_concrete", Color(0.55, 0.56, 0.54), 1.0)
	if kind.begins_with("tree"):
		_tree(root, _mat("wood", Color(0.2, 0.17, 0.15), 0.6), kind.hash())
	elif kind.begins_with("box") or kind.begins_with("crates") or kind == "keg_decorated":
		var side := 0.95
		_box(root, Vector3.ONE * side, Vector3(-0.25, side / 2, 0.1), wood, 0.2)
		_box(root, Vector3.ONE * side * 0.85, Vector3(0.55, side * 0.425, -0.35), dark, -0.35)
		_box(root, Vector3.ONE * side * 0.75, Vector3(-0.1, side * 1.37, 0.05), wood, 0.6)
	elif kind.begins_with("barrel"):
		for at in [Vector3(-0.35, 0, 0), Vector3(0.42, 0, 0.3), Vector3(0.2, 0, -0.45)]:
			_cyl(root, 0.34, 0.34, 1.05, at + Vector3(0, 0.52, 0), rust)
			for y in [0.25, 0.8]:
				_cyl(root, 0.36, 0.36, 0.06, at + Vector3(0, y, 0), dark)
	elif kind.begins_with("car") or kind == "dumpster":
		# a rusted shipping container
		_box(root, Vector3(2.3, 1.7, 1.5), Vector3(0, 0.95, 0), rust)
		for i in 8:
			_box(root, Vector3(0.08, 1.7, 1.56), Vector3(-1.05 + i * 0.3, 0.95, 0), rust)
		_box(root, Vector3(2.4, 0.1, 1.6), Vector3(0, 1.85, 0), dark)
	elif kind.begins_with("table"):
		_box(root, Vector3(1.8, 0.08, 0.9), Vector3(0, 0.76, 0), wood)
		for x in [-0.8, 0.8]:
			for z in [-0.35, 0.35]:
				_box(root, Vector3(0.09, 0.74, 0.09), Vector3(x, 0.37, z), dark)
	elif kind.begins_with("shelf") or kind.begins_with("cabinet"):
		var h := 2.2 if kind.begins_with("shelf") else 1.3
		for x in [-0.75, 0.75]:
			_box(root, Vector3(0.07, h, 0.45), Vector3(x, h / 2, 0), dark)
		_box(root, Vector3(1.5, h, 0.04), Vector3(0, h / 2, -0.22), dark)
		var rng := RandomNumberGenerator.new()
		rng.seed = kind.hash()
		for level_i in int(h / 0.45) + 1:
			var y := minf(level_i * 0.45 + 0.05, h)
			_box(root, Vector3(1.5, 0.05, 0.45), Vector3(0, y, 0), wood)
			var x := -0.65
			while x < 0.6 and y < h - 0.3:
				var w := rng.randf_range(0.04, 0.09)
				var tall := rng.randf_range(0.2, 0.34)
				_box(root, Vector3(w, tall, 0.28), Vector3(x, y + 0.025 + tall / 2, 0),
					CoopProps.mat(Color.from_hsv(rng.randf(), 0.45, 0.25)))
				x += w + rng.randf_range(0.01, 0.12)
	elif kind == "bed":
		_box(root, Vector3(1.5, 0.28, 2.2), Vector3(0, 0.3, 0), dark)
		_box(root, Vector3(1.4, 0.2, 2.1), Vector3(0, 0.54, 0), CoopProps.mat(Color(0.55, 0.52, 0.46)))
		_box(root, Vector3(1.46, 0.06, 1.3), Vector3(0, 0.67, 0.42), CoopProps.mat(Color(0.28, 0.06, 0.06)), 0.04)
		_box(root, Vector3(0.6, 0.14, 0.4), Vector3(-0.1, 0.7, -0.75), CoopProps.mat(Color(0.7, 0.68, 0.62)), 0.2)
		_box(root, Vector3(1.6, 1.2, 0.1), Vector3(0, 0.6, -1.12), wood)
	elif kind == "fridge":
		_box(root, Vector3(0.9, 2.0, 0.75), Vector3(0, 1.0, 0), _mat("metal_rusty_paint", Color(0.85, 0.87, 0.85), 2.0))
		_box(root, Vector3(0.04, 0.6, 0.05), Vector3(0.32, 1.35, 0.4), dark)
	elif kind == "rug":
		_box(root, Vector3(3.6, 0.015, 2.4), Vector3(0, 0.02, 0), CoopProps.mat(Color(0.2, 0.04, 0.05)))
		_box(root, Vector3(3.1, 0.018, 1.9), Vector3(0, 0.022, 0), CoopProps.mat(Color(0.13, 0.08, 0.07)))
	elif kind == "painting":
		var rng2 := RandomNumberGenerator.new()
		rng2.randomize()
		_box(root, Vector3(0.8, 0.62, 0.05), Vector3.ZERO, dark)
		_box(root, Vector3(0.68, 0.5, 0.06), Vector3.ZERO, CoopProps.mat(Color(0.16, 0.12, 0.09)))
		var head := MeshInstance3D.new()
		head.mesh = CoopProps._ball(0.09)
		head.material_override = CoopProps.mat(Color(0.5, 0.42, 0.36))
		head.scale = Vector3(1, 1.3, 0.2)
		head.position = Vector3(0, 0.05, 0.035)
		root.add_child(head)
		_box(root, Vector3(0.3, 0.14, 0.012), Vector3(0, -0.17, 0.032), CoopProps.mat(Color(0.05, 0.05, 0.07)))
	elif kind == "window":
		_box(root, Vector3(1.3, 1.3, 0.06), Vector3.ZERO, CoopProps.mat(Color(0.16, 0.26, 0.45), 0.9))
		for x in [-0.66, 0.0, 0.66]:
			_box(root, Vector3(0.07, 1.4, 0.1), Vector3(x, 0, 0), dark)
		for y in [-0.66, 0.0, 0.66]:
			_box(root, Vector3(1.4, 0.07, 0.1), Vector3(0, y, 0), dark)
	elif kind == "coffin":
		_box(root, Vector3(0.8, 0.45, 2.0), Vector3(0, 0.25, 0), dark)
		_box(root, Vector3(0.86, 0.08, 2.06), Vector3(0.12, 0.52, 0), wood, 0.08)
	elif kind == "gravestone":
		_box(root, Vector3(0.7, 0.8, 0.16), Vector3(0, 0.4, 0), stone)
		var cap := _cyl(root, 0.35, 0.35, 0.16, Vector3(0, 0.8, 0), stone)
		cap.rotation.x = PI / 2
		_box(root, Vector3(0.8, 0.1, 1.6), Vector3(0, 0.05, 0.9), stone)
	elif kind.begins_with("trash"):
		_cyl(root, 0.3, 0.24, 0.7, Vector3(0, 0.35, 0), rust)
	return root

static func _box(to: Node3D, size: Vector3, at: Vector3, m: Material, turn := 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(to, mesh, at, m, turn)

static func _cyl(to: Node3D, top: float, bottom: float, h: float, at: Vector3, m: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = h
	mesh.radial_segments = 10
	mesh.rings = 1
	return _add(to, mesh, at, m, 0.0)

static func _add(to: Node3D, mesh: Mesh, at: Vector3, m: Material, turn: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	mi.rotation.y = turn
	mi.material_override = m
	to.add_child(mi)
	return mi

## A bare, crooked tree: every branch splits twice.
static func _tree(root: Node3D, bark: Material, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	_branch(root, bark, rng, Vector3.ZERO, Vector3.UP, 2.2, 0.26, 3)

static func _branch(to: Node3D, bark: Material, rng: RandomNumberGenerator, from: Vector3, dir: Vector3, length: float, radius: float, depth: int) -> void:
	var tip := from + dir * length
	var mi := _cyl(to, radius * 0.6, radius, length, (from + tip) * 0.5, bark)
	mi.quaternion = Quaternion(Vector3.UP, dir)
	if depth == 0:
		return
	for i in 3:
		var bent := (dir * 1.1 + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 0.7), rng.randf_range(-1, 1))).normalized()
		_branch(to, bark, rng, from.lerp(tip, 1.0 - i * 0.18), bent, length * 0.65, radius * 0.5, depth - 1)
