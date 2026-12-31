extends SceneTree
## Crea assets/characters/anim_*.res desde la Universal Animation Library (CC0).
## godot --headless --path . -s tools/preparar_personajes.gd

const UAL := "res://assets/third_party/quaternius/animations/Universal Animation Library[Standard]/Unreal-Godot/UAL1_Standard.glb"
const USADAS := ["Idle", "Idle_Torch", "Idle_Talking", "Walk", "Jog_Fwd", "Sprint", "Crouch_Idle", "Crouch_Fwd", "Jump", "Interact", "Death01", "Dance"]


func _init() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(ProjectSettings.globalize_path(UAL), state)
	var source: Node = doc.generate_scene(state)
	var player: AnimationPlayer = source.find_children("*", "AnimationPlayer", true, false)[0]
	var base := _pelvis(source)
	for who in ["hombre", "mujer"]:
		var model: Node = load("res://assets/characters/%s.glb" % who).instantiate()
		var ratio := _pelvis(model) / base
		var library := AnimationLibrary.new()
		for original in player.get_animation_list():
			var name := str(original).trim_suffix("_Loop")
			if name not in USADAS:
				continue
			var anim: Animation = player.get_animation(original).duplicate(true)
			for i in range(anim.get_track_count() - 1, -1, -1):
				var pelvis := str(anim.track_get_path(i)).ends_with(":pelvis")
				if anim.track_get_type(i) == Animation.TYPE_POSITION_3D and pelvis:
					for k in anim.track_get_key_count(i):
						anim.track_set_key_value(i, k, anim.track_get_key_value(i, k) * ratio)
				elif anim.track_get_type(i) != Animation.TYPE_ROTATION_3D:
					anim.remove_track(i)
			anim.loop_mode = Animation.LOOP_NONE if name in ["Interact", "Death01"] else Animation.LOOP_LINEAR
			library.add_animation(name, anim)
		print(who, " ", library.get_animation_list())
		ResourceSaver.save(library, "res://assets/characters/anim_%s.res" % who, ResourceSaver.FLAG_COMPRESS)
		model.free()
	source.free()
	quit()


func _pelvis(scene: Node) -> float:
	var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	return skeleton.get_bone_global_rest(skeleton.find_bone("pelvis")).origin.y
