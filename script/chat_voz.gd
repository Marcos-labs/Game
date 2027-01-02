extends CanvasLayer
## Chat de voz por proximidad. Cuanto más lejos está quien habla (o si hay una pared),
## más bajo se oye. El monstruo también escucha: cuanto más alto hablas, desde más lejos.
## Audio a 8 kHz en mu-law por el mismo relay que el resto de la partida.

const AJUSTES := "user://chat_voz.cfg"
const HZ := 8000
const TROZO := 800  # muestras por paquete (0,1 s)
const CERCA := 2.5  # hasta aquí se oye a volumen completo
const LEJOS := 18.0  # aquí ya no se oye

# En la web el micrófono y el sonido van por el navegador (con cancelación de eco).
const PUENTE := """
window.voz = window.voz || {
  ctx: null, trozos: [], salidas: {}, estado: 'off', stream: null, proc: null, src: null,
  contexto() {
    if (!this.ctx) this.ctx = new (window.AudioContext || window.webkitAudioContext)();
    if (this.ctx.state !== 'running') this.ctx.resume();
    return this.ctx;
  },
  abrir() {
    if (this.stream || this.estado === 'pidiendo') return;
    if (!navigator.mediaDevices) { this.estado = 'error'; return; }
    const c = this.contexto();
    this.estado = 'pidiendo';
    navigator.mediaDevices.getUserMedia({audio: {echoCancellation: true, noiseSuppression: true, autoGainControl: false}})
    .then(s => {
      if (this.estado !== 'pidiendo') { s.getTracks().forEach(t => t.stop()); return; }
      this.stream = s; this.estado = 'ok';
      this.src = c.createMediaStreamSource(s);
      this.proc = c.createScriptProcessor(2048, 1, 1);
      const paso = c.sampleRate / 8000;
      let resto = 0, suma = 0, n = 0;
      this.proc.onaudioprocess = e => {
        const d = e.inputBuffer.getChannelData(0);
        for (let i = 0; i < d.length; i++) {
          suma += d[i]; n++; resto++;
          if (resto >= paso) { resto -= paso; this.trozos.push(suma / n); suma = 0; n = 0; }
        }
        if (this.trozos.length > 16000) this.trozos.splice(0, this.trozos.length - 16000);
      };
      this.src.connect(this.proc);
      this.proc.connect(c.destination);
    }).catch(() => { this.estado = 'error'; });
  },
  cerrar() {
    this.estado = 'off';
    if (this.stream) this.stream.getTracks().forEach(t => t.stop());
    if (this.proc) this.proc.disconnect();
    if (this.src) this.src.disconnect();
    this.stream = this.proc = this.src = null; this.trozos = [];
  },
  leer() {
    if (!this.trozos.length) return '';
    const v = new Int16Array(this.trozos.length);
    for (let i = 0; i < v.length; i++) v[i] = Math.max(-1, Math.min(1, this.trozos[i])) * 32767;
    this.trozos = [];
    const b = new Uint8Array(v.buffer);
    let s = '';
    for (let i = 0; i < b.length; i++) s += String.fromCharCode(b[i]);
    return btoa(s);
  },
  salida(id) {
    const c = this.contexto();
    if (!this.salidas[id]) {
      const g = c.createGain(); g.connect(c.destination);
      this.salidas[id] = {g: g, t: 0};
    }
    return this.salidas[id];
  },
  tocar(id, texto) {
    const c = this.contexto(), o = this.salida(id), s = atob(texto);
    const buf = c.createBuffer(1, s.length / 2, 8000), d = buf.getChannelData(0);
    for (let i = 0; i < d.length; i++) {
      let v = s.charCodeAt(2 * i) | (s.charCodeAt(2 * i + 1) << 8);
      if (v > 32767) v -= 65536;
      d[i] = v / 32768;
    }
    if (o.t < c.currentTime + 0.02 || o.t > c.currentTime + 1.0) o.t = c.currentTime + 0.12;
    const f = c.createBufferSource(); f.buffer = buf; f.connect(o.g); f.start(o.t);
    o.t += buf.duration;
  },
  ganancia(id, g) { if (this.salidas[id]) this.salidas[id].g.gain.value = g; }
};
['pointerdown', 'touchend', 'keydown'].forEach(n => document.addEventListener(n, () => {
  if (window.voz.ctx && window.voz.ctx.state !== 'running') window.voz.ctx.resume();
}, true));
"""

var activo := false  # micrófono encendido
var volumen := 1.0  # volumen de las voces de los demás, 0..2
var sensibilidad := 0.5  # cuánto hace falta hablar para que se envíe
var nivel_mic := 0.0  # 0..1, lo que marca la barra
var _web := OS.has_feature("web")
var _boton := Button.new()
var _barra := ProgressBar.new()
var _aviso := Label.new()
var _captura: AudioEffectCapture
var _micro: AudioStreamPlayer
var _pcm := PackedFloat32Array()  # a 8 kHz, sin enviar todavía
var _resto := 0.0
var _suma := 0.0
var _n := 0
var _cola := 0  # paquetes que aún se mandan tras callar, para no cortar palabras
var _oyentes := {}  # id -> {"player", "ultimo"}
var _oido_en := 0.0


func _ready() -> void:
	layer = 95
	process_mode = PROCESS_MODE_ALWAYS
	var f := ConfigFile.new()
	f.load(AJUSTES)
	volumen = float(f.get_value("voz", "volumen", 1.0))
	sensibilidad = float(f.get_value("voz", "sensibilidad", 0.5))
	if _web:
		JavaScriptBridge.eval(PUENTE, true)
	_boton.focus_mode = Control.FOCUS_NONE
	_boton.custom_minimum_size = Vector2(190, 52)
	_boton.size = _boton.custom_minimum_size
	_boton.add_theme_font_size_override("font_size", 20)
	_boton.pressed.connect(alternar)
	add_child(_boton)
	_barra.show_percentage = false
	_barra.max_value = 1.0
	_barra.size = Vector2(190, 10)
	_barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_barra)
	_aviso.add_theme_font_size_override("font_size", 16)
	_aviso.add_theme_constant_override("outline_size", 6)
	_aviso.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(_aviso)
	get_tree().on_request_permissions_result.connect(func(_p, dado):
		if dado and activo and not _web:
			_cerrar_micro()
			_abrir_micro())
	if bool(f.get_value("voz", "activo", false)):
		alternar()


func guardar() -> void:
	var f := ConfigFile.new()
	f.set_value("voz", "activo", activo)
	f.set_value("voz", "volumen", volumen)
	f.set_value("voz", "sensibilidad", sensibilidad)
	f.save(AJUSTES)


func alternar() -> void:
	activo = not activo
	if activo:
		if OS.has_feature("android"):
			OS.request_permission("RECORD_AUDIO")
		_abrir_micro()
	else:
		_cerrar_micro()
	guardar()


func _abrir_micro() -> void:
	if _web:
		JavaScriptBridge.eval("window.voz.abrir()", true)
		return
	var bus := AudioServer.get_bus_index("microfono")
	if bus == -1:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, "microfono")
		AudioServer.add_bus_effect(bus, AudioEffectCapture.new())
		AudioServer.set_bus_volume_db(bus, -80.0)  # se capta, pero uno no se oye a sí mismo
	_captura = AudioServer.get_bus_effect(bus, 0)
	_captura.clear_buffer()
	_micro = AudioStreamPlayer.new()
	_micro.stream = AudioStreamMicrophone.new()
	_micro.bus = "microfono"
	add_child(_micro)
	_micro.play()


func _cerrar_micro() -> void:
	nivel_mic = 0.0
	_pcm.clear()
	if _web:
		JavaScriptBridge.eval("window.voz.cerrar()", true)
	elif _micro:
		_micro.queue_free()
		_micro = null


# Deja en _pcm lo captado desde la última vez, ya a 8 kHz y en mono.
func _leer() -> void:
	if _web:
		var texto := str(JavaScriptBridge.eval("window.voz.leer()", true))
		if texto != "":
			var bytes := Marshalls.base64_to_raw(texto)
			for i in bytes.size() / 2:
				_pcm.append(bytes.decode_s16(i * 2) / 32768.0)
		return
	if _micro == null:
		return
	var hay := _captura.get_frames_available()
	if hay <= 0:
		return
	var paso := AudioServer.get_mix_rate() / HZ
	for v in _captura.get_buffer(hay):
		_suma += (v.x + v.y) * 0.5
		_n += 1
		_resto += 1.0
		if _resto >= paso:
			_resto -= paso
			_pcm.append(_suma / _n)
			_suma = 0.0
			_n = 0


static func comprimir(muestras: PackedFloat32Array) -> PackedByteArray:
	var salida := PackedByteArray()
	salida.resize(muestras.size())
	for i in muestras.size():
		var x := clampf(muestras[i], -1.0, 1.0)
		var y := signf(x) * log(1.0 + 255.0 * absf(x)) / log(256.0)
		salida[i] = int(roundf((y + 1.0) * 127.5))
	return salida


static func descomprimir(bytes: PackedByteArray) -> PackedFloat32Array:
	var salida := PackedFloat32Array()
	salida.resize(bytes.size())
	for i in bytes.size():
		var y := bytes[i] / 127.5 - 1.0
		salida[i] = signf(y) * (pow(256.0, absf(y)) - 1.0) / 255.0
	return salida


# 0 = susurro o nada, 1 = grito.
static func fuerza(rms: float) -> float:
	return clampf((linear_to_db(maxf(rms, 0.00001)) + 40.0) / 30.0, 0.0, 1.0)


func _red() -> Node:
	return get_tree().root.get_node_or_null("coop")


func _en_juego() -> bool:
	var s := get_tree().current_scene
	return s != null and s.name in ["world", "casa"]


func _process(delta: float) -> void:
	var red := _red()
	var sala: bool = red != null and red.me != 0
	_oido_en -= delta
	if activo:
		_leer()
		while _pcm.size() >= TROZO:
			_enviar(_pcm.slice(0, TROZO), red if sala else null)
			_pcm = _pcm.slice(TROZO)
	for id in _oyentes.keys():
		if not sala or not red.jugadores.has(id):
			if _oyentes[id].player:
				_oyentes[id].player.queue_free()
			_oyentes.erase(id)
			continue
		_ajustar(id, ganancia(id))
	_pintar(sala)


func _enviar(trozo: PackedFloat32Array, red: Node) -> void:
	var suma := 0.0
	for x in trozo:
		suma += x * x
	var rms := sqrt(suma / trozo.size())
	nivel_mic = fuerza(rms)
	if rms > lerpf(0.05, 0.006, sensibilidad):
		_cola = 4
		_escucha_monstruo(red, red.me if red else 0, nivel_mic)
	if _cola <= 0:
		return
	_cola -= 1
	if red:
		red._send({"k": "habla", "a": Marshalls.raw_to_base64(comprimir(trozo)), "l": snappedf(nivel_mic, 0.01)})


# Llega la voz de otro jugador.
func recibir(id: int, d: Dictionary) -> void:
	var red := _red()
	if red == null or not red.jugadores.has(id) or typeof(d.get("a")) != TYPE_STRING or d.a.length() > 4000:
		return
	var muestras := descomprimir(Marshalls.base64_to_raw(d.a))
	if muestras.is_empty():
		return
	if float(d.get("l", 0.0)) > 0.0:
		_escucha_monstruo(red, id, clampf(float(d.l), 0.0, 1.0))
	if not _oyentes.has(id):
		_oyentes[id] = {"player": null, "ultimo": 0}
	var o: Dictionary = _oyentes[id]
	o.ultimo = Time.get_ticks_msec()
	var g := ganancia(id)
	if _web:
		var bytes := PackedByteArray()
		bytes.resize(muestras.size() * 2)
		for i in muestras.size():
			bytes.encode_s16(i * 2, int(muestras[i] * 32767.0))
		JavaScriptBridge.eval("window.voz.tocar(%d,'%s')" % [id, Marshalls.raw_to_base64(bytes)], true)
		_ajustar(id, g)
		return
	if o.player == null:
		var p := AudioStreamPlayer.new()
		var gen := AudioStreamGenerator.new()
		gen.mix_rate = HZ
		gen.buffer_length = 1.0
		p.stream = gen
		add_child(p)
		p.play()
		o.player = p
	_ajustar(id, g)
	var salida: AudioStreamGeneratorPlayback = o.player.get_stream_playback()
	# Si se había callado, un pequeño colchón para que no salga a trompicones.
	if salida.get_frames_available() > HZ * 0.9:
		for i in HZ / 10:
			salida.push_frame(Vector2.ZERO)
	for x in muestras:
		if salida.can_push_buffer(1):
			salida.push_frame(Vector2(x, x))


func _ajustar(id: int, g: float) -> void:
	if _web:
		JavaScriptBridge.eval("window.voz.ganancia(%d,%f)" % [id, g], true)
	elif _oyentes[id].player:
		_oyentes[id].player.volume_db = linear_to_db(maxf(g, 0.0001))


# A qué volumen oigo a ese jugador.
func ganancia(id: int) -> float:
	var red := _red()
	if red == null:
		return 0.0
	if not _en_juego() or not is_instance_valid(red.casa):
		return volumen
	var casa: Node = red.casa
	# Los muertos no hablan con los vivos.
	if casa.estado.get(id) == "espectador" and casa.estado.get(red.me) != "espectador":
		return 0.0
	var quien: Node3D = casa.avatares.get(id)
	if casa.estado.get(id) == "atrapado" and casa.donde.has(id):
		quien = casa.cuerpos.get(id, quien)
	var camara := get_viewport().get_camera_3d()
	if quien == null or camara == null:
		return 0.0
	var d := camara.global_position.distance_to(quien.global_position)
	var g := pow(clampf((LEJOS - d) / (LEJOS - CERCA), 0.0, 1.0), 1.5)
	if g > 0.0:
		var rayo := PhysicsRayQueryParameters3D.create(camara.global_position, quien.global_position + Vector3.UP * 0.5, 1,
			[casa.player.get_rid(), casa.enemy.get_rid()])
		var choque := camara.get_world_3d().direct_space_state.intersect_ray(rayo)
		if not choque.is_empty() and choque.collider != quien:
			g *= 0.4  # apagada por la pared
	return g * volumen


# Solo decide quien manda en la partida: el anfitrión, o el propio juego sin conexión.
func _escucha_monstruo(red: Node, id: int, alto: float) -> void:
	if alto < 0.1 or _oido_en > 0.0 or not _en_juego() or get_tree().paused:
		return
	var escena := get_tree().current_scene
	var enemigo := escena.get_node_or_null("enemy")
	if enemigo == null:
		return
	var quien: Node3D = escena.get_node_or_null("player")
	if red and red.en_partida:
		if not is_instance_valid(red.casa) or not red.casa.es_anfitrion() or red.casa.estado.get(id) != "vivo":
			return
		if id != red.me:
			quien = red.casa.avatares.get(id)
	if quien and enemigo.oir(quien.global_position, 4.0 + alto * 16.0):
		_oido_en = 1.0


func _pintar(sala: bool) -> void:
	var escena := get_tree().current_scene
	var juego := _en_juego()
	var ver: bool = juego or (sala and escena != null and escena.name in ["lobby", "cinematica"])
	_boton.visible = ver
	_barra.visible = ver and activo
	_aviso.visible = ver and activo
	if not ver:
		return
	var s := get_viewport().get_visible_rect().size
	_boton.position = Vector2(s.x - 220, 24 if juego else 96)
	_barra.position = _boton.position + Vector2(0, 56)
	_aviso.position = _boton.position + Vector2(0, 68)
	var tecla := "" if get_tree().root.has_node("touch") else " (V)"
	_boton.text = ("MIC ENCENDIDO" if activo else "MIC APAGADO") + tecla
	_boton.modulate = Color(1, 1, 1) if activo else Color(1, 1, 1, 0.65)
	_barra.value = move_toward(_barra.value, nivel_mic, 0.08)
	_barra.modulate = Color(1, 0.3, 0.25) if juego and nivel_mic > 0.5 else Color(0.5, 1, 0.6)
	var error := _web and activo and str(JavaScriptBridge.eval("window.voz.estado", true)) == "error"
	_aviso.text = "Sin permiso de micrófono" if error else ("El monstruo oye" if juego and nivel_mic > 0.1 else "")


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_V and _boton.visible \
			and not get_viewport().gui_get_focus_owner() is LineEdit:
		alternar()
	# Jugando con el dedo no hay ratón emulado: el botón se atiende aquí.
	elif e is InputEventScreenTouch and e.pressed and _boton.visible and not Input.emulate_mouse_from_touch \
			and _boton.get_global_rect().has_point(e.position):
		alternar()
