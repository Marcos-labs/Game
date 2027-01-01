extends Node
## Voces de los personajes. Deja audios en res://voces/<es|en>/<personaje>/<evento>_<n>.ogg
## (o .mp3 / .wav) y suenan solos; sin audio, el evento queda mudo.
## En "hombre" y "mujer" van las voces que comparten los personajes de ese sexo.
## Cada equipo decide lo que dice SU personaje y avisa a los demás, que lo oyen en su idioma.

const Personaje = preload("res://script/personaje.gd")
const AJUSTES := "user://voces.cfg"
const MAXIMO := 20  # audios por evento

# Audios de David Martin con su nombre original (voces/es/hombre), según la guía del autor.
# Sin conectar porque el juego aún no tiene esa situación: 06, 17, 19, 23, 25 y 27.
const GUIA := {
	"ruido": ["08_ruido_golpe"],
	"ruido_repetido": ["12_ruido_repetido"],
	"pasos_cerca": ["09_pasos_cerca", "10_monstruo_caminando"],
	"escondido": ["11_escondido_silencio", "14_monstruo_respira_fuera", "15_monstruo_busca_escondite", "16_suplica_escondite"],
	"pasos_cesan": ["26_escondido_pasos_cesan"],
	"monstruo_visto_otra": ["13_monstruo_visto", "20_movimiento_antinatural"],
	"me_mira": ["18_monstruo_mira_fijamente"],
	"puerta_miedo": ["06_evitar_abrir_puerta"],
	"persecucion": ["24_grita_huyendo"],
	"escape": ["28_escapa_recupera_aliento", "31_escapa_pasillo"],
	"pedir_ayuda": ["29_pedir_ayuda"],
	"atrapado": ["30_atrapado", "32_atrapado_reaccion"],
}
# Los sustos son un grito al instante: salen de "grito" y nunca duran más que esto.
const SUSTOS := ["susto_cara", "susto_puerta", "sombra"]
const GRITO_MAXIMO := 3.0
# Silencio que se guarda después de hablar, según la prioridad de lo siguiente.
const RESPIRO := [25.0, 15.0, 5.0, 0.0]

# evento: [pausa mínima en segundos, probabilidad, prioridad]
const EVENTOS := {
	"inicio": [999.0, 1.0, 0], "ouija": [999.0, 1.0, 2], "monstruo_despierta": [999.0, 1.0, 3],
	"nota_1": [1.0, 1.0, 3], "nota_2": [1.0, 1.0, 3], "nota_3": [1.0, 1.0, 3],
	"nota_4": [1.0, 1.0, 3], "nota_5": [1.0, 1.0, 3], "nota_reaccion": [5.0, 1.0, 3],
	"nota_reaccion_1": [1.0, 1.0, 3], "nota_reaccion_2": [1.0, 1.0, 3], "nota_reaccion_3": [1.0, 1.0, 3],
	"nota_reaccion_4": [1.0, 1.0, 3], "nota_reaccion_5": [1.0, 1.0, 3],
	"todas_notas": [999.0, 1.0, 3], "final": [999.0, 1.0, 3],
	"susto_cara": [10.0, 1.0, 3], "susto_puerta": [10.0, 1.0, 3], "sombra": [30.0, 0.7, 1],
	"ruido": [35.0, 0.6, 0], "pasos_cerca": [40.0, 0.8, 1], "monstruo_visto": [30.0, 1.0, 2],
	"persecucion": [15.0, 1.0, 3], "escape": [20.0, 1.0, 2], "escondido": [40.0, 0.8, 1],
	"persiguen_amigo": [30.0, 1.0, 2], "disfraz_visto": [40.0, 1.0, 2],
	"atrapado": [5.0, 1.0, 3], "atrapan_amigo": [5.0, 1.0, 3], "pedir_ayuda": [25.0, 1.0, 1],
	"poco_tiempo": [999.0, 1.0, 3], "rescato": [5.0, 1.0, 3], "rescatado": [5.0, 1.0, 3],
	"doy_mi_vida": [5.0, 1.0, 3], "dieron_su_vida": [5.0, 1.0, 3], "amigo_muere": [5.0, 1.0, 3],
	"ultimo_vivo": [999.0, 1.0, 2],
	"me_dejaron_solo": [45.0, 1.0, 1], "falta_alguien": [60.0, 0.8, 1], "reencuentro": [60.0, 1.0, 1],
	"amigo_quieto": [60.0, 0.8, 0], "yo_quieto": [90.0, 0.8, 0], "a_oscuras": [90.0, 0.8, 0],
	"ruido_repetido": [45.0, 0.9, 0], "me_mira": [40.0, 1.0, 2], "monstruo_visto_otra": [45.0, 0.8, 2],
	"pasos_cesan": [60.0, 1.0, 1],
	"puerta_abrir": [90.0, 0.35, 0], "puerta_sola": [45.0, 0.9, 1], "puerta_miedo": [999.0, 1.0, 1],
	"linterna_on": [60.0, 0.3, 0], "linterna_off": [60.0, 0.4, 0], "subo_escaleras": [120.0, 0.8, 0],
}

var nivel: Node3D
var _yo: AudioStreamPlayer
var _prioridad := 0
var _ultima := {}  # evento -> segundo en que sonó
var _dichas := {}  # ruta -> ya sonó en esta partida
var _ultima_ruta := ""
var _callado := 60.0  # segundos que hace que nadie habla
var _susto_en_puerta := false
var _otro_hablando := 0.0  # segundos
var _t := 0.0
var _tic := 0.0
var _antes := {}  # estado anterior de la partida
var _quieto := {}  # id -> [posición, segundos]
var _oscuro := 0.0
var _linterna := false
var _solo := 0.0
var _estaba_solo := false
var _perseguido := false
var _suelo_inicial := INF
var _rescate_mio := 0  # id al que acabo de rescatar
var _ruidos := 0  # ruidos que ha oído este jugador


static func idioma() -> String:
	var f := ConfigFile.new()
	f.load(AJUSTES)
	var defecto := "es" if OS.get_locale_language() == "es" else "en"
	return str(f.get_value("voces", "idioma", defecto))


static func guardar_idioma(valor: String) -> void:
	var f := ConfigFile.new()
	f.set_value("voces", "idioma", valor)
	f.save(AJUSTES)


func _ready() -> void:
	_yo = AudioStreamPlayer.new()
	_yo.bus = &"sfx"
	add_child(_yo)
	_mas_tarde(3.0, "inicio")


func _casa() -> Node:
	var net := get_tree().root.get_node_or_null("coop")
	return net.casa if net and net.en_partida and is_instance_valid(net.casa) else null


func _mi_personaje() -> int:
	var casa := _casa()
	return casa.net.personaje_de(casa.net.me) if casa else int(Personaje.perfil().personaje)


func _carpeta(personaje: int) -> String:
	var n: String = Personaje.LISTA[posmod(personaje, Personaje.LISTA.size())].nombre
	return n.to_lower().replace("í", "i")


# Los audios que hay de un evento: los del personaje, los de su sexo o los de "comun".
func _audios(personaje: int, evento: String) -> Array:
	var sexo: String = Personaje.LISTA[posmod(personaje, Personaje.LISTA.size())].cuerpo
	for quien in [_carpeta(personaje), sexo, "comun"]:
		var hay := []
		for n in range(1, MAXIMO + 1):
			for ext in ["ogg", "mp3", "wav"]:
				var ruta := "res://voces/%s/%s/%s_%d.%s" % [idioma(), quien, evento, n, ext]
				if ResourceLoader.exists(ruta):
					hay.append(ruta)
					break
		if quien == "hombre" and idioma() == "es":
			for nombre in GUIA.get(evento, []):
				var ruta := "res://voces/es/hombre/%s.mp3" % nombre
				if ResourceLoader.exists(ruta):
					hay.append(ruta)
		if not hay.is_empty():
			return hay
	return []


# Lo que puede sonar para un evento.
func _repertorio(personaje: int, evento: String) -> Array:
	if evento not in SUSTOS:
		return _audios(personaje, evento)
	var gritos := _audios(personaje, "grito") + _audios(personaje, evento)
	return gritos.filter(func(r): return load(r).get_length() <= GRITO_MAXIMO)


# Nada se repite en la partida hasta haber usado todas las variantes; luego vuelta a empezar.
func _elegir(hay: Array) -> int:
	var libres := hay.filter(func(r): return not _dichas.has(r))
	if libres.is_empty():
		for r in hay:
			_dichas.erase(r)
		libres = hay.filter(func(r): return r != _ultima_ruta) if hay.size() > 1 else hay.duplicate()
	var ruta: String = libres.pick_random()
	_dichas[ruta] = true
	_ultima_ruta = ruta
	return hay.find(ruta)


func decir(evento: String) -> bool:
	var datos: Array = EVENTOS[evento]
	var casa := _casa()
	if casa and casa.estado.get(casa.net.me, "vivo") == "espectador" and evento not in ["atrapado", "doy_mi_vida"]:
		return false
	if _t - _ultima.get(evento, -1000.0) < datos[0]:
		return false
	# No se pisa a nadie salvo por algo más importante, y no se habla sin parar.
	if (_yo.playing and datos[2] <= _prioridad) or (_otro_hablando > 0.0 and datos[2] < 2):
		return false
	if not _yo.playing and _callado < RESPIRO[datos[2]]:
		return false
	_ultima[evento] = _t
	if randf() > datos[1]:
		return false
	var hay := _repertorio(_mi_personaje(), evento)
	var n := _elegir(hay) if not hay.is_empty() else 0
	if casa:  # se avisa aunque yo no tenga audio: otro idioma puede tenerlo
		casa.net._send({"k": "voz", "e": evento, "n": n})
	if hay.is_empty():
		return false
	_prioridad = datos[2]
	_callado = 0.0
	_yo.stream = load(hay[n])
	_yo.play()
	return true


# La voz de otro jugador, desde donde está.
func oir(id: int, evento: String, n: int) -> void:
	var casa := _casa()
	if not casa or not EVENTOS.has(evento):
		return
	var hay := _repertorio(casa.net.personaje_de(id), evento)
	if hay.is_empty():
		return
	var voz := AudioStreamPlayer3D.new()
	voz.stream = load(hay[posmod(n, hay.size())])
	voz.bus = &"sfx"
	voz.unit_size = 8.0
	voz.max_distance = 60.0
	add_child(voz)
	if casa.estado.get(id, "vivo") != "vivo":
		voz.global_position = casa.donde.get(id, Vector3.ZERO)
	elif casa.avatares.has(id):
		voz.global_position = casa.avatares[id].global_position + Vector3.UP * 0.5
	voz.finished.connect(voz.queue_free)
	voz.play()
	_otro_hablando = voz.stream.get_length()


func _mas_tarde(segundos: float, evento: String) -> void:
	get_tree().create_timer(segundos, false).timeout.connect(decir.bind(evento))


# ---- Avisos del juego ----

func susto(d: Dictionary) -> void:
	var casa := _casa()
	var yo: int = casa.net.me if casa else 0
	match d.t:
		"cara", "puerta":
			if int(d.id) == yo:
				_susto_en_puerta = _susto_en_puerta or d.t == "puerta"
				_mas_tarde(0.1, "susto_cara" if d.t == "cara" else "susto_puerta")
		_:  # lo comenta quien esté más cerca
			if _soy_el_mas_cercano(Vector3(d.de[0], d.de[1], d.de[2])):
				var evento := "sombra"
				if d.t == "ruido":
					_ruidos += 1
					evento = _o_si_no("ruido_repetido" if _ruidos > 1 and randf() < 0.5 else "ruido", "ruido")
				elif d.t == "mirada":
					evento = _o_si_no("me_mira", "sombra")
				_mas_tarde(0.2 if evento == "sombra" else 1.2, evento)


func puerta(hueco: Vector3, mia: bool, golpe: bool, abrir: bool) -> void:
	if golpe:
		if nivel.player.global_position.distance_to(hueco) < 12.0:
			decir("puerta_sola")
	elif mia and abrir:
		decir("puerta_abrir")


# El evento pedido si este personaje tiene audio para él; si no, el genérico.
func _o_si_no(evento: String, generico: String) -> String:
	return generico if _audios(_mi_personaje(), evento).is_empty() else evento


func objetivo(nombre: String, quien: String, fase: int) -> void:
	var casa := _casa()
	var mio: bool = casa == null or quien == casa.nombre(casa.net.me)
	if nombre == "ouija":
		if fase == 1 and mio:
			decir("ouija")
		elif fase == 3 and mio:
			_mas_tarde(4.0, "final")
	elif mio:
		var n := int(nombre.get_slice("_", 1)) + 1
		var espera := _duracion() + 0.5 if decir("nota_%d" % n) else 1.5
		# Reacción a esa nota en concreto o, si no hay, una genérica.
		var reaccion := "nota_reaccion_%d" % n
		if _audios(_mi_personaje(), reaccion).is_empty():
			reaccion = "nota_reaccion"
		_mas_tarde(espera, reaccion)
		if fase == 2:
			var previas := _audios(_mi_personaje(), reaccion)
			var larga := 0.0
			for ruta in previas:
				larga = maxf(larga, load(ruta).get_length())
			_mas_tarde(espera + larga + 0.5, "todas_notas")


func _duracion() -> float:
	return _yo.stream.get_length()


# ---- Lo que se observa solo ----

func _soy_el_mas_cercano(punto: Vector3) -> bool:
	var casa := _casa()
	if not casa:
		return true
	var mia: float = nivel.player.global_position.distance_to(punto)
	for id in casa.avatares:
		if casa.estado.get(id) == "vivo" and casa.avatares[id].global_position.distance_to(punto) < mia:
			return false
	return true


func _veo(punto: Vector3) -> bool:
	var camara: Camera3D = nivel.player.get_node("fp_camera")
	var q := PhysicsRayQueryParameters3D.create(camara.global_position, punto, 1,
		[nivel.player.get_rid(), nivel.enemy.get_rid()])
	return camara.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _process(delta: float) -> void:
	_t += delta
	_otro_hablando -= delta
	_callado = 0.0 if _yo.playing or _otro_hablando > 0.0 else _callado + delta
	_tic += delta
	if _tic < 0.25:
		return
	var paso := _tic
	_tic = 0.0
	var casa := _casa()
	if casa:
		_cambios_de_estado(casa)
		var mio: String = casa.estado.get(casa.net.me, "vivo")
		if mio == "atrapado":
			if casa.cuenta < 30.0:
				decir("poco_tiempo")
			elif casa.cuenta < 110.0:
				decir("pedir_ayuda")
		if mio != "vivo":
			return
	var player: CharacterBody3D = nivel.player
	if _susto_en_puerta and nivel.get_node("puertas").lista.any(func(p): return not p.abierta \
			and p.centro.distance_to(player.global_position) < 2.0):
		decir("puerta_miedo")
	if nivel.enemy.killed:  # modo de un jugador
		decir("atrapado")
		return
	_yo_mismo(player, paso)
	_monstruo(casa, player)
	if casa:
		_companeros(casa, player, paso)


func _yo_mismo(player: CharacterBody3D, paso: float) -> void:
	if _suelo_inicial == INF and player.is_on_floor():
		_suelo_inicial = player.global_position.y
	elif player.is_on_floor() and player.global_position.y > _suelo_inicial + 2.3:
		decir("subo_escaleras")
	var luz: bool = player.get_node("fp_camera/flashlight").visible
	if luz != _linterna:
		_linterna = luz
		decir("linterna_on" if luz else "linterna_off")
	_oscuro = 0.0 if luz else _oscuro + paso
	if _oscuro > 45.0:
		decir("a_oscuras")
	var mirada: Vector3 = -(player.get_node("fp_camera") as Camera3D).global_basis.z
	var q: Array = _quieto.get(0, [player.global_position, 0.0, mirada])
	if player.global_position.distance_to(q[0]) > 0.5 or mirada.dot(q[2]) < 0.98:
		_quieto[0] = [player.global_position, 0.0, mirada]
	else:
		_quieto[0] = [q[0], q[1] + paso, q[2]]
		if q[1] > 40.0:
			decir("yo_quieto")


func _monstruo(casa: Node, player: CharacterBody3D) -> void:
	var enemy: CharacterBody3D = nivel.enemy
	if not enemy.visible:
		return
	if not _antes.has("despierto") and not _yo.playing:
		_antes["despierto"] = true
		decir("monstruo_despierta")
	var hacia := enemy.global_position - player.global_position
	var lejos := hacia.length()
	var corre: bool = str(enemy.monster.anim.current_animation).ends_with("Run")
	var visto := lejos < 18.0 and _veo(enemy.global_position)
	var delante: bool = visto and (-(player.get_node("fp_camera") as Camera3D).global_basis.z).dot(hacia.normalized()) > 0.65
	var a_mi := corre and lejos < 14.0 and _soy_el_mas_cercano(enemy.global_position)
	if a_mi:
		_perseguido = true
		decir("persecucion")
	elif _perseguido and not corre:
		_perseguido = false
		decir("escape")
	elif corre and lejos < 20.0:
		decir("persiguen_amigo")
	elif delante:
		var quieto: bool = str(enemy.monster.anim.current_animation).ends_with("Idle")
		if casa and casa.forma != "":
			decir("disfraz_visto")
		elif quieto and (-enemy.global_basis.z).dot(-hacia.normalized()) > 0.6:
			decir(_o_si_no("me_mira", "monstruo_visto"))
		elif not _ultima.has("monstruo_visto"):
			decir("monstruo_visto")
		elif _t - _ultima["monstruo_visto"] > 30.0:
			decir(_o_si_no("monstruo_visto_otra", "monstruo_visto"))
	elif player.crouching and lejos > 14.0 and _t - _ultima.get("escondido", -1000.0) < 60.0:
		decir("pasos_cesan")
	elif lejos < 11.0 and not visto:
		decir("escondido" if player.crouching else "pasos_cerca")


func _companeros(casa: Node, player: CharacterBody3D, paso: float) -> void:
	var cerca := []
	var lejos := []
	var vivos := 0
	for id in casa.avatares:
		if casa.estado.get(id) != "vivo":
			continue
		vivos += 1
		var pos: Vector3 = casa.avatares[id].global_position
		var d := player.global_position.distance_to(pos)
		(cerca if d < 8.0 else lejos).append(id)
		var q: Array = _quieto.get(id, [pos, 0.0])
		_quieto[id] = [pos, 0.0] if pos.distance_to(q[0]) > 0.5 else [q[0], q[1] + paso]
		if q[1] > 30.0 and d < 6.0:
			decir("amigo_quieto")
	if vivos == 0:
		if casa.estado.size() > 1:
			decir("ultimo_vivo")
		return
	if cerca.is_empty() and lejos.all(func(id): return player.global_position.distance_to(casa.avatares[id].global_position) > 16.0):
		_solo += paso
	else:
		_solo = 0.0
	if _solo > 12.0:
		_estaba_solo = true
		decir("me_dejaron_solo")
	if _estaba_solo and not cerca.is_empty():
		_estaba_solo = false
		decir("reencuentro")
	# Voy en grupo y alguien se quedó atrás: lo nota uno solo del grupo.
	if not cerca.is_empty() and cerca.all(func(id): return casa.net.me < id):
		for id in lejos:
			if player.global_position.distance_to(casa.avatares[id].global_position) > 18.0:
				decir("falta_alguien")
				break


func _cambios_de_estado(casa: Node) -> void:
	var yo: int = casa.net.me
	var antes: Dictionary = _antes.get("estado", {})
	_antes["estado"] = casa.estado.duplicate()
	for id in casa.estado:
		var nuevo: String = casa.estado[id]
		var viejo: String = antes.get(id, "vivo")
		if nuevo == viejo:
			continue
		if id == yo:
			if nuevo == "atrapado":
				decir("atrapado")
			elif nuevo == "espectador" and viejo == "vivo":
				decir("doy_mi_vida")
			elif nuevo == "vivo":
				decir("dieron_su_vida" if viejo == "espectador" else "rescatado")
		elif nuevo == "atrapado":
			if _soy_el_mas_cercano(casa.donde.get(id, Vector3.ZERO)):
				_mas_tarde(1.0, "atrapan_amigo")
		elif nuevo == "espectador" and viejo == "atrapado":
			if _soy_el_mas_cercano(casa.donde.get(id, Vector3.ZERO)):
				decir("amigo_muere")
		elif nuevo == "vivo" and id == _rescate_mio:
			_rescate_mio = 0
			decir("rescato")


func intento_rescate(id: int) -> void:
	_rescate_mio = id
