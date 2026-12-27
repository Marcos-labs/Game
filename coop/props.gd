class_name CoopProps
## Low-poly items and friends, built from primitives.

const COLORS := [Color(0.95, 0.75, 0.2), Color(0.25, 0.7, 0.95), Color(0.4, 0.85, 0.35), Color(0.9, 0.4, 0.8)]

static func mat(color: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m

static func part(parent: Node3D, mesh: Mesh, color: Color, pos := Vector3.ZERO, rot := Vector3.ZERO, glow := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color, glow)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func _box(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m

static func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = 8
	m.rings = 1
	return m

static func _ball(r: float, h := -1.0) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = h if h > 0.0 else r * 2.0
	m.radial_segments = 10
	m.rings = 5
	return m

## Items point towards -Z so they can be parented straight to a camera.
static func item(type: String) -> Node3D:
	var n := Node3D.new()
	match type:
		"linterna":
			part(n, _cyl(0.05, 0.05, 0.25), Color(0.15, 0.15, 0.18), Vector3.ZERO, Vector3(PI / 2, 0, 0))
			part(n, _cyl(0.075, 0.055, 0.08), Color(0.9, 0.85, 0.5), Vector3(0, 0, -0.15), Vector3(PI / 2, 0, 0), 1.0)
		"bate":
			part(n, _cyl(0.065, 0.025, 0.75), Color(0.65, 0.45, 0.25), Vector3(0, 0, -0.25), Vector3(-PI / 2, 0, 0))
			part(n, _cyl(0.04, 0.04, 0.04), Color(0.2, 0.1, 0.05), Vector3(0, 0, 0.14), Vector3(PI / 2, 0, 0))
		"clavadora":
			part(n, _box(0.09, 0.11, 0.3), Color(0.95, 0.6, 0.05))
			part(n, _box(0.07, 0.17, 0.08), Color(0.12, 0.12, 0.12), Vector3(0, -0.11, 0.08), Vector3(0.3, 0, 0))
			part(n, _cyl(0.025, 0.025, 0.09), Color(0.6, 0.6, 0.65), Vector3(0, 0.01, -0.19), Vector3(PI / 2, 0, 0))
		"pollo":
			part(n, _ball(0.1, 0.17), Color(1.0, 0.85, 0.1), Vector3.ZERO, Vector3.ZERO, 0.25)
			part(n, _ball(0.06), Color(1.0, 0.85, 0.1), Vector3(0, 0.11, -0.08), Vector3.ZERO, 0.25)
			part(n, _cyl(0.0, 0.025, 0.07), Color(1.0, 0.45, 0.0), Vector3(0, 0.1, -0.16), Vector3(-PI / 2, 0, 0))
			part(n, _box(0.02, 0.05, 0.06), Color(0.9, 0.05, 0.05), Vector3(0, 0.18, -0.08))
		"platano":
			for i in 3:
				part(n, _cyl(0.028, 0.028, 0.11), Color(1.0, 0.9, 0.15), Vector3((i - 1) * 0.09, -absf(i - 1) * -0.025, 0),
					Vector3(0, 0, PI / 2 + (i - 1) * 0.4), 0.35)
		"fusible":
			part(n, _cyl(0.06, 0.06, 0.22), Color(0.3, 0.9, 1.0), Vector3.ZERO, Vector3(0, 0, PI / 2), 1.6)
			for s in [-0.13, 0.13]:
				part(n, _cyl(0.075, 0.075, 0.05), Color(0.7, 0.55, 0.2), Vector3(s, 0, 0), Vector3(0, 0, PI / 2))
	return n

## A friend: capsule body, big head, very worried eyes.
static func avatar(index: int, player_name: String) -> Node3D:
	var color: Color = COLORS[index % COLORS.size()]
	var root := Node3D.new()
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var torso := CapsuleMesh.new()
	torso.radius = 0.24
	torso.height = 0.8
	torso.radial_segments = 10
	part(body, torso, color, Vector3(0, 0.85, 0))
	part(body, _ball(0.25), Color(0.93, 0.75, 0.62), Vector3(0, 1.45, 0))
	for s in [-1.0, 1.0]:
		part(body, _ball(0.085), Color.WHITE, Vector3(s * 0.1, 1.5, -0.2), Vector3.ZERO, 0.35)
		part(body, _ball(0.033), Color.BLACK, Vector3(s * 0.1, 1.5, -0.285))
		for limb in [["Arm", 0.33, 1.12, 0.55], ["Leg", 0.13, 0.55, 0.55]]:
			var joint := Node3D.new()
			joint.name = "%s%s" % [limb[0], "L" if s < 0 else "R"]
			joint.position = Vector3(s * limb[1], limb[2], 0)
			body.add_child(joint)
			part(joint, _cyl(0.07, 0.06, limb[3]), color.darkened(0.35), Vector3(0, -limb[3] * 0.5, 0))
	var hand := Node3D.new()
	hand.name = "Hand"
	hand.position = Vector3(0.3, 0.95, -0.35)
	body.add_child(hand)
	var tag := Label3D.new()
	tag.name = "Tag"
	tag.text = player_name
	tag.font = load("res://assets/VT323-Regular.ttf")
	tag.font_size = 64
	tag.pixel_size = 0.004
	tag.modulate = color
	tag.outline_size = 12
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 1.95
	root.add_child(tag)
	return root
