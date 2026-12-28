class_name CoopHumans
extends RefCounted
## Realistic people from Microsoft Rocketbox (MIT), with their motion-capture clips.

const WHO := ["male_adult_01", "female_adult_01", "male_adult_08", "female_adult_07"]
const CLIPS := {"idle": "idle_nervous_01", "walk": "walk_neutral", "run": "run_neutral",
	"sit": "sit_chair_breathe_01", "crouch": "crouch_idle"}

static var _libs: Dictionary = {}
static var _mats: Dictionary = {}

static func build(index: int) -> Node3D:
	var who: String = WHO[index % WHO.size()]
	var body: Node3D = load("res://assets/humans/%s/%s.fbx" % [who, who]).instantiate()
	var skel := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(i)
			mi.set_surface_override_material(i, _material(who, src.resource_name if src else "body"))
	var old := body.find_child("AnimationPlayer", true, false)
	if old:
		old.free()
	var anim := AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	body.add_child(anim)
	anim.add_animation_library("", _library("f" if who.begins_with("f") else "m", skel))
	anim.play("idle")
	return body

static func _material(who: String, surface: String) -> StandardMaterial3D:
	var part := "head" if surface.ends_with("head") else ("opacity" if surface.ends_with("opacity") else "body")
	var key := who + part
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		var dir := "res://assets/humans/%s/" % who
		if part == "opacity":
			m.albedo_texture = load(dir + "opacity_color.png")
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		else:
			m.albedo_texture = load(dir + part + "_color.jpg")
			m.normal_enabled = true
			m.normal_texture = load(dir + part + "_normal.jpg")
		m.roughness = 0.75
		_mats[key] = m
	return _mats[key]

## Retargets the shared clips to this skeleton and keeps them walking in place.
static func _library(sex: String, skel: Skeleton3D) -> AnimationLibrary:
	if _libs.has(sex):
		return _libs[sex]
	var lib := AnimationLibrary.new()
	for key in CLIPS:
		var scene: Node = load("res://assets/humans/anim/%s_%s.fbx" % [sex, CLIPS[key]]).instantiate()
		var player := scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var clip: Animation = player.get_animation(player.get_animation_list()[0]).duplicate(true)
		scene.free()
		for t in range(clip.get_track_count() - 1, -1, -1):
			var bone := String(clip.track_get_path(t).get_concatenated_subnames())
			if skel.find_bone(bone) < 0:
				clip.remove_track(t)
			elif clip.track_get_type(t) == Animation.TYPE_POSITION_3D:
				if bone != "Bip01":
					clip.remove_track(t)
					continue
				var first: Vector3 = clip.track_get_key_value(t, 0)
				for k in clip.track_get_key_count(t):
					var v: Vector3 = clip.track_get_key_value(t, k)
					# stay over the origin; the game moves the body
					clip.track_set_key_value(t, k, Vector3(first.x, v.y, first.z))
		clip.loop_mode = Animation.LOOP_LINEAR
		lib.add_animation(key, clip)
	_libs[sex] = lib
	return lib
