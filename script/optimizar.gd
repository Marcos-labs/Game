## Agrupa las mallas fijas de la casa para reducir draw calls y crea oclusores.
## Las colisiones no cambian: los nodos originales se quedan, solo sueltan su malla.

const CELDA := Vector3(6.0, 3.5, 6.0)  # trozos pequeños para que siga habiendo culling
const LEJOS := 30.0  # los trozos pequeños dejan de dibujarse a esta distancia
const PARED := 2.5  # tamaño mínimo de una malla para tapar lo que hay detrás


static func casa(house: Node3D) -> void:
	var lotes := {}  # clave -> [SurfaceTool, material, sombra]
	var hechas: Array[MeshInstance3D] = []
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for m: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
		if not _agrupable(m):
			continue
		var xf := m.global_transform
		var caja := xf * m.get_aabb()
		var celda := (caja.get_center() / CELDA).floor()
		for s in m.mesh.get_surface_count():
			var material := m.get_active_material(s)
			var clave := [material, celda, m.cast_shadow, (m.mesh as ArrayMesh).surface_get_format(s)]
			if not lotes.has(clave):
				lotes[clave] = [SurfaceTool.new(), material, m.cast_shadow]
			(lotes[clave][0] as SurfaceTool).append_from(m.mesh, s, xf)
		if caja.get_longest_axis_size() > PARED:
			for v in m.mesh.get_faces():
				indices.append(vertices.size())
				vertices.append(xf * v)
		hechas.append(m)

	for lote in lotes.values():
		var mi := MeshInstance3D.new()
		mi.mesh = (lote[0] as SurfaceTool).commit()
		mi.material_override = lote[1]
		mi.cast_shadow = lote[2]
		if mi.mesh.get_aabb().get_longest_axis_size() < 1.5:
			mi.visibility_range_end = LEJOS
		house.add_child(mi)
		mi.global_transform = Transform3D.IDENTITY
	for m in hechas:
		m.mesh = null

	if not indices.is_empty():
		var forma := ArrayOccluder3D.new()
		forma.set_arrays(vertices, indices)
		var oclusor := OccluderInstance3D.new()
		oclusor.occluder = forma
		house.add_child(oclusor)
		oclusor.global_transform = Transform3D.IDENTITY


# Solo mallas opacas, visibles, sin huesos y sin escala en espejo.
static func _agrupable(m: MeshInstance3D) -> bool:
	if not m.mesh is ArrayMesh or not m.is_visible_in_tree() or m.transparency > 0.0:
		return false
	if m.skin != null or m.mesh.get_blend_shape_count() > 0 or m.global_transform.basis.determinant() < 0.0:
		return false
	for s in m.mesh.get_surface_count():
		var material := m.get_active_material(s) as BaseMaterial3D
		if material == null or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return false
		if (m.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return false
	return true
