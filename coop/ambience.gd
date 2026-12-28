class_name CoopAmbience
extends Node
## Terror ambiental (solo local): viento, crujidos, puertas, voces a tu espalda y apagones.

const EVENTS := ["tree-creak.ogg", "door-open.ogg", "cave-drips.mp3", "voice-weird1.ogg", "critter-1.ogg", "critter-2.ogg"]

var game: Node
var wind: AudioStreamPlayer
var voice := AudioStreamPlayer3D.new()
var streams: Array = []
var next := 14.0
var clock := 0.0

func _ready() -> void:
	for f in EVENTS:
		streams.append(load("res://audio/lib/" + f))
	wind = AudioStreamPlayer.new()
	var w: AudioStreamOggVorbis = load("res://audio/lib/forest-wind.ogg")
	w.loop = true
	wind.stream = w
	wind.volume_db = -22.0
	add_child(wind)
	wind.play()
	voice.unit_size = 5.0
	add_child(voice)

func _process(delta: float) -> void:
	if not is_instance_valid(game.me):
		return
	clock += delta
	var here: Vector3 = game.me.position
	var outside := here.z > 28 * CoopLevel.CELL
	wind.volume_db = lerpf(wind.volume_db, -8.0 if outside else -24.0, delta)
	# las lámparas parpadean, cada una a su ritmo
	var lamps: Array = game.level.lamps
	for i in lamps.size():
		var bad := sin(clock * 1.7 + i * 2.3) > 0.93 and sin(clock * 31.0 + i) > 0.0
		lamps[i].visible = not bad
	next -= delta
	if next > 0.0:
		return
	next = randf_range(9.0, 24.0)
	var i := randi() % streams.size()
	var behind: Vector3 = game.me.global_transform.basis.z * randf_range(3.0, 8.0)
	voice.global_position = here + behind + Vector3(randf_range(-2, 2), 1.4, 0)
	voice.stream = streams[i]
	voice.pitch_scale = randf_range(0.6, 0.9)
	voice.play()
	if i >= 3 and lamps.size() > 0:
		# apagón cercano cuando algo susurra
		for l in lamps:
			if l.position.distance_to(here) < 14.0:
				var tw: Tween = l.create_tween()
				var e: float = l.light_energy
				tw.tween_property(l, "light_energy", 0.0, 0.05)
				tw.tween_interval(randf_range(0.8, 2.0))
				tw.tween_property(l, "light_energy", e, 0.4)
