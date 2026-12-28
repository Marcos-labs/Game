class_name CoopSounds
## Recorded effects from free libraries (see audio/lib/CREDITOS.md); the few
## without a recording are synthesised.

const RATE := 22050
static var cache: Dictionary = {}

const FILES := {
	"scream": "res://audio/lib/critter-1.ogg",
	"boo": "res://audio/lib/voice-burble1.ogg",
	"sting": "res://audio/freesound_community-breath-stinger1-96164.mp3",
	"growl": "res://audio/lib/voice-weird1.ogg",
	"thud": "res://audio/lib/step-stone-1.ogg",
}

static func get_sound(name: String) -> AudioStream:
	if not cache.has(name):
		cache[name] = load(FILES[name]) if FILES.has(name) else _make(name)
	return cache[name]

static func _make(name: String) -> AudioStreamWAV:
	var length: float = {"scream": 1.3, "squeak": 0.45, "bonk": 0.25, "slip": 0.9, "heart": 0.35,
		"zap": 0.2, "boo": 1.1, "alarm": 1.2, "sting": 1.0}.get(name, 0.3)
	var n := int(length * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := t / length
		var v := 0.0
		match name:
			"scream":
				phase += (900.0 - 450.0 * k + sin(t * 75.0) * 140.0) / RATE
				v = (fmod(phase, 1.0) * 2.0 - 1.0) * 0.55 + rng.randf_range(-0.45, 0.45)
				v *= minf(t * 30.0, 1.0) * (1.0 - k * k)
			"squeak":
				phase += (500.0 + 1100.0 * sin(k * PI)) / RATE
				v = signf(sin(phase * TAU)) * 0.35 * sin(k * PI)
			"bonk":
				phase += (220.0 - 150.0 * k) / RATE
				v = sin(phase * TAU) * (1.0 - k) + rng.randf_range(-0.6, 0.6) * maxf(0.0, 1.0 - k * 8.0)
			"slip":
				phase += (1400.0 - 1200.0 * k) / RATE
				v = sin(phase * TAU) * 0.4 * (1.0 - k)
			"heart":
				phase += 55.0 / RATE
				v = sin(phase * TAU) * exp(-t * 14.0) + sin(phase * TAU) * exp(-absf(t - 0.18) * 30.0) * 0.6
			"zap":
				v = rng.randf_range(-1.0, 1.0) * exp(-t * 28.0)
			"boo":
				phase += (260.0 + sin(t * 30.0) * 60.0) / RATE
				v = sin(phase * TAU) * 0.6 * sin(k * PI)
			"alarm":
				phase += (660.0 if fmod(t, 0.4) < 0.2 else 440.0) / RATE
				v = signf(sin(phase * TAU)) * 0.25 * (1.0 - k)
			"sting":
				phase += 72.0 / RATE
				v = (fmod(phase, 1.0) - 0.5 + fmod(phase * 1.06, 1.0) - 0.5) * 0.8 * (1.0 - k)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w
