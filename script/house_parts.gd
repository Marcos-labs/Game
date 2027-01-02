## Colisiones de la casa abandonada (lo usan el nivel y el horneado de navegación).

const Optimizar = preload("res://script/optimizar.gd")
const Graficos = preload("res://script/graficos.gd")
const SKIP := ["Telarañas", "grass", "Vecindario", "Trash", "Alfombras", "Cylinder", "Cylinder_001", "Radio_001", "Ban", "Reseptor_Señal"]


static func add_collisions(house: Node3D) -> void:
	# Se agrupa después de que el nivel haya leído las mallas (lámparas).
	Optimizar.casa.call_deferred(house)
	Graficos.aplicar.call_deferred(house)
	for group in house.get_children():
		if str(group.name) in SKIP:
			continue
		var meshes := group.find_children("*", "MeshInstance3D", true, false)
		if group is MeshInstance3D:
			meshes.append(group)
		for m in meshes:
			if str(m.name).begins_with("Cortina") or str(m.name).begins_with("Cable"):
				continue
			m.create_trimesh_collision()
			for body in m.get_children():
				if body is StaticBody3D:
					body.add_to_group("house_nav", true)
					body.get_child(0).shape.backface_collision = true
		# "Colision" es el suelo invisible de la planta baja que trae el modelo.
		if str(group.name) == "Colision":
			for m in meshes:
				m.transparency = 1.0
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# Une las piezas fijas que comparten material, por habitaciones de CELL metros.
# Mismas mallas y texturas, muchas menos órdenes de dibujo. Las colisiones no se tocan.
const CELL := Vector3(7.0, 3.5, 7.0)


static func merge(house: Node3D) -> void:
	var batches := {}
	var merged: Array[MeshInstance3D] = []
	var to_house := house.global_transform.affine_inverse()
	for m: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
		if m.transparency >= 1.0 or not m.is_visible_in_tree() or m.mesh == null or m.skeleton != NodePath("") and m.get_node_or_null(m.skeleton) is Skeleton3D:
			continue
		var t := to_house * m.global_transform
		var cell := Vector3i((t * m.get_aabb().get_center() / CELL).floor())
		for s in m.mesh.get_surface_count():
			var arrays := m.mesh.surface_get_arrays(s)
			var format := 0
			for i in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
				if arrays[i] != null:
					format |= 1 << i
			var key := [m.get_active_material(s), cell, m.cast_shadow, format]
			if not batches.has(key):
				batches[key] = []
			batches[key].append([arrays, t])
		merged.append(m)
	for key in batches:
		var out := MeshInstance3D.new()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _join(batches[key]))
		mesh.surface_set_material(0, key[0])
		out.mesh = mesh
		out.cast_shadow = key[2]
		house.add_child(out)
	for m in merged:
		m.mesh = null


static func _join(parts: Array) -> Array:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var indices := PackedInt32Array()
	for part in parts:
		var a: Array = part[0]
		var t: Transform3D = part[1]
		var normal_basis := t.basis.inverse().transposed()
		var mirrored := t.basis.determinant() < 0.0
		var first := vertices.size()
		var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		vertices.append_array(t * points)
		if a[Mesh.ARRAY_NORMAL] != null:
			for n: Vector3 in a[Mesh.ARRAY_NORMAL]:
				normals.append((normal_basis * n).normalized())
		if a[Mesh.ARRAY_TANGENT] != null:
			var tg: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
			for i in range(0, tg.size(), 4):
				var v := (t.basis * Vector3(tg[i], tg[i + 1], tg[i + 2])).normalized()
				tangents.append_array([v.x, v.y, v.z, -tg[i + 3] if mirrored else tg[i + 3]])
		if a[Mesh.ARRAY_COLOR] != null:
			colors.append_array(a[Mesh.ARRAY_COLOR])
		if a[Mesh.ARRAY_TEX_UV] != null:
			uv.append_array(a[Mesh.ARRAY_TEX_UV])
		if a[Mesh.ARRAY_TEX_UV2] != null:
			uv2.append_array(a[Mesh.ARRAY_TEX_UV2])
		var index = a[Mesh.ARRAY_INDEX]
		if index == null:
			index = range(points.size())
		for i in range(0, index.size(), 3):
			indices.append(first + index[i])
			indices.append(first + index[i + (2 if mirrored else 1)])
			indices.append(first + index[i + (1 if mirrored else 2)])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = vertices
	out[Mesh.ARRAY_INDEX] = indices
	for pair in [[Mesh.ARRAY_NORMAL, normals], [Mesh.ARRAY_TANGENT, tangents], [Mesh.ARRAY_COLOR, colors], [Mesh.ARRAY_TEX_UV, uv], [Mesh.ARRAY_TEX_UV2, uv2]]:
		if not pair[1].is_empty():
			out[pair[0]] = pair[1]
	return out
