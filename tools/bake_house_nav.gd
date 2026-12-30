extends SceneTree
## Regenera assets/house/navmesh.res:  godot --headless -s tools/bake_house_nav.gd

const Parts = preload("res://script/house_parts.gd")


func _initialize() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var house: Node3D = load("res://assets/house/abandoned_house.glb").instantiate()
	world.add_child(house)
	await process_frame
	Parts.add_collisions(house)

	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nm.geometry_source_group_name = "house_nav"
	nm.cell_size = 0.1
	nm.cell_height = 0.1
	nm.agent_radius = 0.3
	nm.agent_height = 1.8
	nm.agent_max_climb = 0.4
	nm.agent_max_slope = 50
	nm.filter_baking_aabb = AABB(Vector3(-63, -5, -151), Vector3(46, 14, 46))
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, source, world)
	NavigationServer3D.bake_from_source_geometry_data(nm, source)
	_keep_largest_area(nm)
	ResourceSaver.save(nm, "res://assets/house/navmesh.res")
	print("navmesh: ", nm.get_polygon_count(), " polígonos")
	quit()


# Quita islas sueltas (encima de muebles, tejado...).
func _keep_largest_area(nm: NavigationMesh) -> void:
	var verts := nm.get_vertices()
	var first := {}
	var parent: Array[int] = []
	var id: Array[int] = []
	for i in verts.size():
		var k := verts[i].snapped(Vector3.ONE * 0.05)
		if not first.has(k):
			first[k] = i
		id.append(first[k])
		parent.append(i)
	var find := func(x: int) -> int:
		while parent[x] != x:
			x = parent[x]
		return x
	var polys := []
	for p in nm.get_polygon_count():
		var poly := nm.get_polygon(p)
		polys.append(poly)
		for i in poly:
			var a: int = find.call(id[poly[0]])
			var b: int = find.call(id[i])
			if a != b:
				parent[b] = a
	var area := {}
	for poly in polys:
		var r: int = find.call(id[poly[0]])
		for i in range(1, poly.size() - 1):
			area[r] = area.get(r, 0.0) + (verts[poly[i]] - verts[poly[0]]).cross(verts[poly[i + 1]] - verts[poly[0]]).length() / 2.0
	var best: int = area.keys()[0]
	for r in area:
		if area[r] > area[best]:
			best = r
	nm.clear_polygons()
	for poly in polys:
		if find.call(id[poly[0]]) == best:
			nm.add_polygon(poly)
