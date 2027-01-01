extends Node
## Miedo con el monstruo de verdad: nada aparece de la nada. Se le oye respirar y hacer ruido
## desde donde está (apagado si hay paredes), y si te lo encuentras de golpe, suena el susto.
## Cada equipo lo calcula con su monstruo; online el anfitrión reparte los ruidos.

const RUIDOS := [
	"dragon-studio-door-creaking-335491", "drawer", "freesound_community-refrigerator-door-open-88685",
	"dragon-studio-close-door-382723", "key", "stab_tTbqesl",
]
const ECOS := ["susto_eco_1", "susto_eco_2", "susto_eco_3"]
const DE_CERCA := 3.5  # a esta distancia, verlo de golpe es un susto
const SIN_VERLO := 10.0  # segundos sin verlo para que vuelva a contar como encuentro
const PAUSA := 40.0  # entre dos golpes de sonido

var nivel: Node3D
var espera := 12.0  # hasta el próximo ruido
var sustos := 0  # encuentros de este jugador
var rng := RandomNumberGenerator.new()
var respiracion: AudioStreamPlayer3D
var _sin_verlo := 60.0
var _desde_susto := 60.0
var _puerta := Vector3.INF  # la última que he abierto
var _desde_puerta := 60.0
var _tic := 0.0
var _bolsas := {}  # nombre -> lo que falta por salir
var _ultimo := {}


func _ready() -> void:
	rng.randomize()
	var stream: AudioStreamMP3 = load("res://sounds/respiracion_monstruo.mp3")
	stream.loop = true
	respiracion = AudioStreamPlayer3D.new()
	respiracion.stream = stream
	respiracion.bus = &"sfx"
	respiracion.unit_size = 4.0
	respiracion.max_distance = 18.0
	add_child(respiracion)


# Nada se repite hasta que ha salido todo lo demás.
func sacar(bolsa: String, opciones: Array):
	var quedan: Array = _bolsas.get(bolsa, [])
	if quedan.is_empty():
		quedan = opciones.duplicate()
		quedan.shuffle()
		if quedan.size() > 1 and quedan.back() == _ultimo.get(bolsa):
			quedan.push_front(quedan.pop_back())
	var elegido = quedan.pop_back()
	_bolsas[bolsa] = quedan
	_ultimo[bolsa] = elegido
	return elegido


func _red() -> Node:
	var net := get_tree().root.get_node_or_null("coop")
	return net.casa if net and net.en_partida and is_instance_valid(net.casa) else null


func al_abrir(hueco: Vector3, id: int) -> void:
	var casa := _red()
	if not casa or id < 0 or id == casa.net.me:
		_puerta = hueco
		_desde_puerta = 0.0


# ¿Hay pared o puerta cerrada entre el jugador y el monstruo?
func _tapado() -> bool:
	var camara: Camera3D = nivel.player.get_node("fp_camera")
	var q := PhysicsRayQueryParameters3D.create(camara.global_position, nivel.enemy.global_position, 1,
		[nivel.player.get_rid(), nivel.enemy.get_rid()])
	return not camara.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _process(delta: float) -> void:
	_desde_susto += delta
	_desde_puerta += delta
	var enemy: CharacterBody3D = nivel.enemy
	if not enemy.visible or enemy.killed:
		respiracion.stop()
		return
	respiracion.global_position = enemy.global_position + Vector3.UP * 0.5
	if not respiracion.playing:
		respiracion.play()
	_tic += delta
	if _tic < 0.1:
		return
	var paso := _tic
	_tic = 0.0
	var tapado := _tapado()
	# Detrás de una pared suena lejano y sordo: así se sabe si está en tu habitación.
	for voz in [respiracion, enemy.get_node("scissorman/walk")]:
		voz.volume_db = -9.0 if tapado else 2.0
		voz.attenuation_filter_cutoff_hz = 900.0 if tapado else 20500.0
		voz.attenuation_filter_db = -30.0 if tapado else -12.0
	_encuentro(enemy, tapado, paso)
	_ruidos(enemy, paso)


func _encuentro(enemy: CharacterBody3D, tapado: bool, paso: float) -> void:
	var camara: Camera3D = nivel.player.get_node("fp_camera")
	var hacia := enemy.global_position - camara.global_position
	var lo_veo := not tapado and hacia.length() < 14.0 and (-camara.global_basis.z).dot(hacia.normalized()) > 0.55
	if not lo_veo:
		_sin_verlo += paso
		return
	var de_golpe := _sin_verlo >= SIN_VERLO and hacia.length() < DE_CERCA and _desde_susto >= PAUSA
	_sin_verlo = 0.0
	if not de_golpe or nivel.player.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	_desde_susto = 0.0
	sustos += 1
	var en_puerta := _desde_puerta < 2.5 and enemy.global_position.distance_to(_puerta + Vector3.UP) < 3.0
	var golpe := AudioStreamPlayer.new()
	golpe.stream = load("res://sounds/%s.mp3" % sacar("eco", ECOS))
	golpe.bus = &"sfx"
	add_child(golpe)
	golpe.finished.connect(golpe.queue_free)
	golpe.play()
	var voces := nivel.get_node_or_null("voces")
	if voces:
		voces.encuentro(en_puerta)


# De vez en cuando toca algo de la casa, siempre desde donde está.
func _ruidos(enemy: CharacterBody3D, paso: float) -> void:
	var casa := _red()
	if casa and not casa.es_anfitrion():
		return
	espera -= paso
	if espera > 0.0:
		return
	espera = rng.randf_range(14.0, 28.0)
	if enemy.chasing:
		return
	var d := {"t": "ruido", "s": sacar("ruido", RUIDOS), "p": rng.randf_range(0.8, 1.05)}
	jugar(d)
	if casa:
		casa.net._send({"k": "aparicion", "d": d})


func jugar(d: Dictionary) -> void:
	if d.get("t") != "ruido" or not nivel.enemy.visible:
		return
	var voz := AudioStreamPlayer3D.new()
	voz.stream = load("res://sounds/%s.mp3" % d.s)
	voz.pitch_scale = d.p
	voz.bus = &"sfx"
	voz.unit_size = 7.0
	voz.max_distance = 35.0
	if _tapado():
		voz.volume_db = -8.0
		voz.attenuation_filter_cutoff_hz = 1200.0
		voz.attenuation_filter_db = -24.0
	add_child(voz)
	voz.global_position = nivel.enemy.global_position
	voz.finished.connect(voz.queue_free)
	voz.play()
	var voces := nivel.get_node_or_null("voces")
	if voces:
		voces.ruido(nivel.enemy.global_position)
