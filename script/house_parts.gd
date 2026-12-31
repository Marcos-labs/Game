## Colisiones de la casa abandonada (lo usan el nivel y el horneado de navegación).

const Optimizar = preload("res://script/optimizar.gd")
const SKIP := ["Telarañas", "grass", "Vecindario", "Trash", "Alfombras", "Cylinder", "Cylinder_001", "Radio_001", "Ban", "Reseptor_Señal"]


static func add_collisions(house: Node3D) -> void:
	# Se agrupa después de que el nivel haya leído las mallas (lámparas).
	Optimizar.casa.call_deferred(house)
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
