class_name CoopDressing
extends RefCounted
## Everything that stops the house looking like a maze of boxes: skirting boards,
## beams, lamp fittings, stains, cobwebs, litter, grass and lightning. All of it
## batched per chunk, so it costs a handful of draw calls.

const CHUNK := 6

static func build(level: CoopLevel) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var batches: Dictionary = {}  # [material key, chunk] -> transforms
	var sides := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	var cell := CoopLevel.CELL
	# Cells blocked by furniture are solid too, but there is no wall there.
	var furniture: Array = CoopLevel.YARD.map(func(e): return e[0]) + CoopLevel.PILLARS
	for c in level.solid:
		if level.solid[c]:
			continue
		var indoor: bool = c.y < CoopLevel.ROOF_H
		var mid := CoopLevel.cell_pos(c)
		var chunk := Vector2i(c.x / CHUNK, c.y / CHUNK)
		if indoor:
			if c.y % 3 == 0:
				_add(batches, "beam", chunk, Transform3D(Basis(), mid + Vector3(0, 3.12, 0)))
			if rng.randf() < 0.3:
				var turn := Basis(Vector3.UP, rng.randf() * TAU)
				_add(batches, "paper", chunk, Transform3D(turn, mid + Vector3(rng.randf_range(-1, 1), 0.012, rng.randf_range(-1, 1))))
		else:
			for i in (8 if c.y >= 43 else 4):
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.4))
				_add(batches, "grass", chunk, Transform3D(b, mid + Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))))
		for d in sides:
			var n: Vector2i = c + d
			if not level.solid.get(n, true) or n in furniture or not indoor:
				continue
			# +Z of the basis points from the wall into the room
			var face := Basis(Vector3.UP, atan2(-d.x, -d.y))
			var wall := mid + Vector3(d.x, 0, d.y) * cell * 0.5
			var out := face.z
			_add(batches, "skirting", chunk, Transform3D(face, wall + out * 0.025 + Vector3(0, 0.08, 0)))
			_add(batches, "cornice", chunk, Transform3D(face, wall + out * 0.04 + Vector3(0, 3.13, 0)))
			_add(batches, "rail", chunk, Transform3D(face, wall + out * 0.02 + Vector3(0, 1.07, 0)))
			var roll := rng.randf()
			var at := wall + face.x * rng.randf_range(-0.7, 0.7)
			if roll < 0.09:
				var bloody: bool = c.y < 9 and c.x > 10 and c.x < 23
				var s := rng.randf_range(0.6, 1.4)
				_add(batches, "blood" if bloody or roll < 0.012 else "stain", chunk,
					Transform3D(face.scaled_local(Vector3(s, s, 1)), at + out * 0.006 + Vector3(0, rng.randf_range(0.7, 2.2), 0)))
			elif roll < 0.13:
				_add(batches, "web", chunk, Transform3D(face, wall - face.x * (cell * 0.5 - 0.45) + out * 0.02 + Vector3(0, 2.68, 0)))

	var dark := CoopLevel.textured("wood", 1.0, Color(0.2, 0.14, 0.11), 0.0, 0.7)
	var looks := {
		"beam": [_box(Vector3(cell, 0.16, 0.22)), dark, 45.0],
		"skirting": [_box(Vector3(cell, 0.16, 0.05)), dark, 30.0],
		"cornice": [_box(Vector3(cell, 0.13, 0.08)), dark, 40.0],
		"rail": [_box(Vector3(cell, 0.06, 0.04)), dark, 24.0],
		"paper": [_flat(Vector2(0.21, 0.3)), CoopProps.mat(Color(0.5, 0.47, 0.38)), 18.0],
		"stain": [_quad(Vector2(1.3, 1.3)), _decal(Color(0.07, 0.05, 0.02), 0.7), 28.0],
		"blood": [_quad(Vector2(1.2, 1.5)), _decal(Color(0.2, 0.005, 0.0), 0.95), 28.0],
		"web": [_quad(Vector2(0.9, 0.9)), _shader("web"), 20.0],
		"grass": [_tuft(), _shader("grass"), 24.0],
	}
	for key in batches:
		var look: Array = looks[key[0]]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = look[0]
		mm.instance_count = batches[key].size()
		for i in batches[key].size():
			mm.set_instance_transform(i, batches[key][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = look[1]
		mmi.visibility_range_end = look[2]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		level.add_child(mmi)

## A bare bulb on its cord.
static func fitting(level: Node3D, pos: Vector3, color: Color) -> void:
	var cord := MeshInstance3D.new()
	cord.mesh = _box(Vector3(0.015, 0.4, 0.015))
	cord.material_override = CoopProps.mat(Color(0.03, 0.03, 0.03))
	cord.position = pos + Vector3(0, 0.3, 0)
	cord.visibility_range_end = 30.0
	level.add_child(cord)
	var bulb := MeshInstance3D.new()
	bulb.mesh = CoopProps._ball(0.07)
	bulb.material_override = CoopProps.mat(color, 2.5)
	bulb.position = pos
	bulb.visibility_range_end = 45.0
	level.add_child(bulb)

static func _add(batches: Dictionary, name_: String, chunk: Vector2i, t: Transform3D) -> void:
	var key := [name_, chunk]
	if not batches.has(key):
		batches[key] = []
	batches[key].append(t)

static func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m

static func _quad(size: Vector2) -> QuadMesh:
	var m := QuadMesh.new()
	m.size = size
	return m

static func _flat(size: Vector2) -> PlaneMesh:
	var m := PlaneMesh.new()
	m.size = size
	return m

static func _shader(name_: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://coop/shaders/%s.gdshader" % name_)
	return m

static func _decal(color: Color, strength: float) -> ShaderMaterial:
	var m := _shader("decal")
	var fn := FastNoiseLite.new()
	fn.frequency = 0.045
	fn.fractal_octaves = 4
	m.set_shader_parameter("noise", ImageTexture.create_from_image(fn.get_seamless_image(128, 128)))
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("strength", strength)
	return m

## A clump of thin bent blades; UV.y is 0 at the tip.
static func _tuft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 9:
		var side := Vector3(0.018, 0, 0).rotated(Vector3.UP, rng.randf() * PI)
		var root := Vector3(rng.randf_range(-0.22, 0.22), 0, rng.randf_range(-0.22, 0.22))
		var high := rng.randf_range(0.12, 0.34)
		var tip := root + Vector3(rng.randf_range(-0.12, 0.12), high, rng.randf_range(-0.12, 0.12))
		st.set_normal(Vector3.UP)
		for v in [[root - side, Vector2(0, 1)], [tip, Vector2(0.5, 0)], [root + side, Vector2(1, 1)]]:
			st.set_uv(v[1])
			st.add_vertex(v[0])
	return st.commit()
