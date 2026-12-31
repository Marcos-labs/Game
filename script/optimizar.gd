## Agrupa las mallas fijas de la casa para reducir draw calls y crea oclusores.
## Los nodos originales se quedan (solo sueltan su malla); las colisiones se juntan por trozos.

const CELDA := Vector3(6.0, 3.5, 6.0)  # trozos pequeños para que siga habiendo culling
const LEJOS := 30.0  # los trozos pequeños dejan de dibujarse a esta distancia
const PARED := 2.5  # tamaño mínimo de una malla para tapar lo que hay detrás


static func casa(house: Node3D) -> void:
	_equipo_modesto(house)
	_materiales(house)
	_animacion_y_audio(house.get_parent())
	_juntar_colisiones(house)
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

	# Cada lote se optimiza en un hilo aparte (en web, sin hilos, se hacen en fila).
	var listos := lotes.values()
	if not listos.is_empty():
		var tarea := WorkerThreadPool.add_group_task(func(i: int): listos[i].append(_optimizar_malla(listos[i][0])), listos.size())
		WorkerThreadPool.wait_for_group_task_completion(tarea)
	for lote in listos:
		var mi := MeshInstance3D.new()
		mi.mesh = lote[3]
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


# Une vértices repetidos, ordena los índices para la caché de la GPU y crea
# niveles de detalle (LOD) con menos triángulos para lo que se ve de lejos.
static func _optimizar_malla(st: SurfaceTool) -> ArrayMesh:
	st.index()
	st.optimize_indices_for_cache()
	var importador := ImporterMesh.new()
	importador.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	importador.generate_lods(25.0, 60.0, [])
	return importador.get_mesh()


# Los materiales idénticos pasan a ser uno solo, así se pueden agrupar más piezas.
# En equipos modestos se quitan además los brillos (sombreador más barato).
static func _materiales(house: Node3D) -> void:
	var unicos := {}
	var modesto := _es_modesto()
	for m: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s) as StandardMaterial3D
			if mat == null:
				continue
			var clave := []
			for p in mat.get_property_list():
				if p.usage & PROPERTY_USAGE_STORAGE and not str(p.name).begins_with("resource_"):
					clave.append(mat.get(p.name))
			if not unicos.has(clave):
				unicos[clave] = mat
				if modesto:
					mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			if m.material_override:
				m.material_override = unicos[clave]
			else:
				m.set_surface_override_material(s, unicos[clave])


# El monstruo solo se anima cuando está a la vista; sus pasos no se mezclan de lejos.
static func _animacion_y_audio(nivel: Node) -> void:
	var enemy := nivel.get_node_or_null("enemy")
	if enemy == null:
		return
	var vigia := VisibleOnScreenEnabler3D.new()
	vigia.aabb = AABB(Vector3(-1.5, -2.0, -1.5), Vector3(3.0, 4.0, 3.0))
	enemy.add_child(vigia)
	vigia.enable_node_path = vigia.get_path_to(enemy.monster.anim)
	for sonido: AudioStreamPlayer3D in enemy.find_children("walk", "AudioStreamPlayer3D", true, false):
		sonido.max_distance = 30.0


# Un cuerpo por trozo de casa en vez de uno por pieza: menos trabajo para la física.
static func _juntar_colisiones(house: Node3D) -> void:
	var trozos := {}  # celda -> caras
	for body: StaticBody3D in house.find_children("*", "StaticBody3D", true, false):
		if not body.is_in_group("house_nav"):
			continue
		var shape := body.get_child(0) as CollisionShape3D
		var caras := shape.global_transform * (shape.shape as ConcavePolygonShape3D).get_faces()
		if caras.is_empty():
			continue
		var celda := (caras[0] / CELDA).floor()
		var lista: PackedVector3Array = trozos.get(celda, PackedVector3Array())
		lista.append_array(caras)
		trozos[celda] = lista
		body.queue_free()
	for caras in trozos.values():
		var forma := ConcavePolygonShape3D.new()
		forma.backface_collision = true
		forma.set_faces(caras)
		var shape := CollisionShape3D.new()
		shape.shape = forma
		var body := StaticBody3D.new()
		body.add_to_group("house_nav")
		body.add_child(shape)
		house.add_child(body)
		body.global_transform = Transform3D.IDENTITY


# Menos de 6 GB de RAM. El navegador no informa la memoria: en web no cambia nada.
static func _es_modesto() -> bool:
	var ram: int = OS.get_memory_info().get("physical", -1)
	return ram > 0 and ram < 6 * 1024 * 1024 * 1024


# En equipos modestos el 3D se dibuja al 75 %; los textos siguen nítidos.
static func _equipo_modesto(house: Node3D) -> void:
	if _es_modesto():
		house.get_viewport().scaling_3d_scale = 0.75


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
