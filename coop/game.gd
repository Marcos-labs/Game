extends Node3D
## "La última impresión": co-op match.
## The host owns the truth (monster, items, objectives, who is alive). Everybody
## owns their own movement and sends actions; the host answers with events and
## a world snapshot.

const Monster := preload("res://coop/monster.gd")
const LocalPlayer := preload("res://coop/player.gd")
const Hud := preload("res://coop/hud.gd")
const PRINTER := preload("res://models/bambu_lab_p1s_low_poly.glb")

const SEND_RATE := 1.0 / 15.0
const SNAP_RATE := 1.0 / 10.0
const WAKE_DELAY := 20.0
const CAGE_TIME := 55.0
const RESCUE_TIME := 3.0
const PRINTER_TIME := 24.0
const LEVER_WINDOW := 6.0
const STRUGGLE_NEEDED := 30.0

const SPAWNS := [Vector2i(15, 24), Vector2i(16, 24), Vector2i(17, 24), Vector2i(18, 24)]
const CAGES := [Vector2i(13, 2), Vector2i(20, 2), Vector2i(13, 5), Vector2i(20, 5)]
const LOCKERS := [
	Vector2i(11, 12), Vector2i(22, 18), Vector2i(1, 10), Vector2i(8, 20), Vector2i(25, 10),
	Vector2i(32, 20), Vector2i(12, 7), Vector2i(21, 7), Vector2i(26, 6), Vector2i(7, 1),
	Vector2i(1, 23), Vector2i(32, 23),
]
const FUSE_SPOTS := [Vector2i(2, 2), Vector2i(31, 2), Vector2i(2, 25), Vector2i(31, 25)]

var level: CoopLevel
var monster
var me
var hud

var my_id := 0
var is_host := false
var players: Dictionary = {}   # id -> state dictionary
var avatars: Dictionary = {}
var items: Array = []          # {t, pos, holder, n, gone}
var item_nodes: Array = []
var fuses: Array = []          # {pos, taken}
var fuse_nodes: Array = []

var phase := 0
var fuses_in := 0
var fuses_held := 0
var printed := 0.0
var levers := [0.0, 0.0]       # seconds left that each lever stays down
var lockdown := 0.0
var next_lockdown := 70.0
var over := false
var rescue: Dictionary = {}    # caged id -> seconds of help

var exit_pos: Vector3
var panel_pos: Vector3
var lever_pos: Array = []
var printer_pos: Vector3
var printer_label: Label3D
var panel_label: Label3D
var exit_light: OmniLight3D
var lever_handles: Array = []

var send_t := 0.0
var snap_t := 0.0
var sent: Dictionary = {}       # snapshot sections already sent
var snap_count := 0
var last_pos_msg := ""
var idle_t := 0.0
var noise_t := 0.0
var rng := RandomNumberGenerator.new()
var sfx: AudioStreamPlayer
var chase_music: AudioStreamPlayer
var clock := 0.0

func _ready() -> void:
	add_to_group("coop_game")
	my_id = Net.my_id
	is_host = Net.is_host()
	rng.seed = get_tree().get_meta("coop_seed", 1)
	_build_environment()
	level = CoopLevel.new()
	add_child(level)
	_place_objectives()
	_place_items()

	monster = Monster.new()
	monster.game = self
	monster.level = level
	monster.position = CoopLevel.cell_pos(Vector2i(17, 4))
	monster.timer = WAKE_DELAY
	add_child(monster)

	var index := 0
	var ids := Net.players.keys()
	ids.sort()
	for id in ids:
		var spawn := CoopLevel.cell_pos(SPAWNS[index % 4])
		players[id] = {
			"name": Net.players[id], "color": index, "st": "free", "pos": spawn, "yaw": 0.0,
			"pitch": 0.0, "light": false, "hidden": -1, "seen_hiding": false, "item": -1,
			"timer": 0.0, "struggle": 0.0, "safe": 0.0, "cage": -1, "battery": 100.0,
			"cool": 0.0, "beam": 0.0, "epoch": 0,
		}
		if id != my_id:
			var a := CoopProps.avatar(index, Net.players[id])
			a.position = spawn
			add_child(a)
			avatars[id] = a
		index += 1

	me = LocalPlayer.new()
	me.game = self
	me.position = players[my_id].pos
	add_child(me)
	hud = Hud.new()
	hud.game = self
	add_child(hud)

	sfx = AudioStreamPlayer.new()
	sfx.max_polyphony = 6
	add_child(sfx)
	_loop_music("res://audio/darkness/dk-theroom.wav", -12.0)
	chase_music = _loop_music("res://audio/universfield-rising-horror-tension-130803.mp3", -60.0)

	Net.message.connect(_on_message)
	Net.players_changed.connect(_on_left)
	Net.failed.connect(_on_net_failed)
	hud.say("Jake: «¿Me hacéis un último favor? Venid al almacén.»", 6.0)
	hud.say("Jake: «La impresora ya casi termina. Me está imprimiendo otra vez.»", 6.0)

func _loop_music(path: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	p.volume_db = db
	add_child(p)
	p.finished.connect(p.play)
	p.play()
	return p

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.33, 0.35, 0.48)
	# the browser renderer comes out darker than the phone one
	env.ambient_light_energy = 1.4 if OS.has_feature("web") else 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.015, 0.01, 0.02)
	env.fog_density = 0.035
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

# --- world set up -----------------------------------------------------------

func _wall_side(cell: Vector2i) -> Vector3:
	## Direction from an open cell to a neighbouring wall.
	for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		if level.solid.get(cell + d, true):
			return Vector3(d.x, 0, d.y)
	return Vector3.FORWARD

func _sign(text: String, pos: Vector3, color := Color.WHITE, size_px := 56) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = load("res://assets/VT323-Regular.ttf")
	l.font_size = size_px
	l.pixel_size = 0.004
	l.modulate = color
	l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.position = pos
	add_child(l)
	return l

func _place_objectives() -> void:
	var metal := CoopLevel.noise_material(Color(0.3, 0.34, 0.4), 0.3, 1.0)
	var rust := CoopLevel.noise_material(Color(0.4, 0.2, 0.12), 0.6, 1.5)

	exit_pos = CoopLevel.cell_pos(Vector2i(17, 26)) + Vector3(-1.25, 0, 0.9)
	level.box(Vector3(3.0, 2.6, 0.2), exit_pos + Vector3(0, 1.3, 0.3), rust)
	_sign("SALIDA (sin corriente)", exit_pos + Vector3(0, 2.75, 0), Color(0.9, 0.3, 0.3)).name = "ExitSign"
	exit_light = OmniLight3D.new()
	exit_light.light_color = Color(0.9, 0.1, 0.1)
	exit_light.omni_range = 4.0
	exit_light.position = exit_pos + Vector3(0, 2.2, -0.6)
	add_child(exit_light)

	panel_pos = CoopLevel.cell_pos(Vector2i(14, 12)) + Vector3(0, 0, -1.1)
	level.box(Vector3(1.0, 1.2, 0.2), panel_pos + Vector3(0, 1.3, 0), metal, false)
	panel_label = _sign("FUSIBLES 0/3", panel_pos + Vector3(0, 2.2, 0.15), Color(0.4, 0.9, 1.0))

	for i in 2:
		var cell := Vector2i(1, 15) if i == 0 else Vector2i(32, 15)
		var pos := CoopLevel.cell_pos(cell) + _wall_side(cell) * 1.1
		lever_pos.append(pos)
		level.box(Vector3(0.3, 0.8, 0.8), pos + Vector3(0, 1.1, 0), metal, false)
		var handle := Node3D.new()
		handle.position = pos + Vector3(0.25 if i == 0 else -0.25, 1.2, 0)
		add_child(handle)
		CoopProps.part(handle, CoopProps._box(0.1, 0.6, 0.1), Color(0.9, 0.1, 0.1), Vector3(0, 0.25, 0), Vector3.ZERO, 0.6)
		handle.rotation.x = -0.7
		lever_handles.append(handle)
		_sign("PALANCA %s" % ("A" if i == 0 else "B"), pos + Vector3(0, 2.2, 0), Color(1.0, 0.8, 0.3))

	printer_pos = CoopLevel.cell_pos(Vector2i(17, 2)) + Vector3(-1.25, 0, 0)
	level.box(Vector3(2.6, 0.8, 1.6), printer_pos + Vector3(0, 0.4, 0), metal)
	var printer := PRINTER.instantiate()
	printer.scale = Vector3.ONE * 2.6
	printer.position = printer_pos + Vector3(0, 1.3, 0)
	add_child(printer)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.2, 0.1)
	glow.light_energy = 1.4
	glow.omni_range = 7.0
	glow.position = printer_pos + Vector3(0, 2.3, 1.2)
	add_child(glow)
	printer_label = _sign("IMPRIMIENDO: AMIGOS v2", printer_pos + Vector3(0, 2.65, 0.6), Color(1.0, 0.35, 0.3))

	for i in CAGES.size():
		var base := CoopLevel.cell_pos(CAGES[i])
		for k in 8:
			var a := TAU * k / 8.0
			level.box(Vector3(0.07, 2.4, 0.07), base + Vector3(cos(a) * 0.8, 1.2, sin(a) * 0.8), rust, false)
		level.box(Vector3(1.8, 0.1, 1.8), base + Vector3(0, 2.45, 0), rust, false)

	var locker_mat := CoopLevel.noise_material(Color(0.18, 0.32, 0.28), 0.35, 2.0)
	for c in LOCKERS:
		var side := _wall_side(c)
		var pos := CoopLevel.cell_pos(c) + side * 0.95
		var size := Vector3(0.9, 2.1, 0.5) if side.z != 0.0 else Vector3(0.5, 2.1, 0.9)
		level.box(size, pos + Vector3(0, 1.05, 0), locker_mat, false)

	var spots := FUSE_SPOTS.duplicate()
	var spare: Vector2i = spots.pop_at(rng.randi_range(0, 3))
	for c in spots:
		var cell: Vector2i = c + Vector2i(rng.randi_range(0, 1), rng.randi_range(0, 1))
		var pos := CoopLevel.cell_pos(cell, 0.9)
		fuses.append({"pos": pos, "taken": false})
		var n := CoopProps.item("fusible")
		n.position = pos
		n.scale = Vector3.ONE * 1.5
		var light := OmniLight3D.new()
		light.light_color = Color(0.3, 0.9, 1.0)
		light.omni_range = 2.5
		light.position.y = 0.3
		n.add_child(light)
		add_child(n)
		fuse_nodes.append(n)
	set_meta("spare_corner", spare)

func _place_items() -> void:
	var spare: Vector2i = get_meta("spare_corner")
	var list := [
		["linterna", Vector2i(14, 23)], ["bate", Vector2i(19, 23)], ["pollo", Vector2i(12, 17)],
		["platano", Vector2i(21, 13)], ["clavadora", spare], ["linterna", Vector2i(27, 5)],
		["platano", Vector2i(8, 11)], ["bate", Vector2i(26, 19)], ["platano", Vector2i(5, 5)],
	]
	for e in list:
		var pos := CoopLevel.cell_pos(e[1], 0.35)
		items.append({"t": e[0], "pos": pos, "holder": 0, "n": 5 if e[0] == "clavadora" else 0, "gone": 0.0})
		var n := CoopProps.item(e[0])
		n.position = pos
		n.scale = Vector3.ONE * 1.4
		add_child(n)
		item_nodes.append(n)

# --- helpers ----------------------------------------------------------------

func ids_in_state(st: String) -> Array:
	return players.keys().filter(func(id): return players[id].st == st)

func active_count() -> int:
	return ids_in_state("free").size() + ids_in_state("grabbed").size()

func cage_front(i: int) -> Vector3:
	var c: Vector2i = CAGES[maxi(i, 0)]
	return CoopLevel.cell_pos(c + Vector2i(1 if c.x < 17 else -1, 0))

func free_cage() -> int:
	for i in CAGES.size():
		var used := false
		for id in players:
			if players[id].st == "caged" and players[id].cage == i:
				used = true
		if not used:
			return i
	return 0

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## What player `id` can do right now with the "interact" button. Used both for
## the on-screen prompt and by the host to validate requests.
func interaction(id: int) -> Dictionary:
	var p: Dictionary = players.get(id, {})
	if p.is_empty() or p.st != "free":
		return {}
	var pos: Vector3 = p.pos
	if p.hidden >= 0:
		return {"k": "locker", "i": p.hidden, "label": "Salir de la taquilla"}
	for other in players:
		var o: Dictionary = players[other]
		if o.st == "caged" and _flat(pos, o.pos) < 2.6:
			return {"k": "cage", "i": other, "label": "Mantén: liberar a %s" % o.name, "hold": true}
	for i in fuses.size():
		if not fuses[i].taken and _flat(pos, fuses[i].pos) < 1.8:
			return {"k": "fuse", "i": i, "label": "Coger fusible"}
	if phase == 0 and fuses_held > 0 and _flat(pos, panel_pos) < 2.2:
		return {"k": "panel", "label": "Poner fusible"}
	if phase == 1:
		for i in 2:
			if levers[i] <= 0.0 and _flat(pos, lever_pos[i]) < 2.0:
				return {"k": "lever", "i": i, "label": "Bajar palanca"}
	if phase == 2 and _flat(pos, printer_pos) < 3.0:
		return {"k": "printer", "label": "Mantén: apagar la Impresora Madre", "hold": true}
	if phase == 3 and _flat(pos, exit_pos) < 2.6:
		return {"k": "exit", "label": "¡HUIR!"}
	var best := -1
	var best_d := 1.8
	for i in items.size():
		if items[i].holder == 0 and items[i].gone <= 0.0 and _flat(pos, items[i].pos) < best_d:
			best = i
			best_d = _flat(pos, items[i].pos)
	if best >= 0:
		return {"k": "item", "i": best, "label": "Coger %s" % items[best].t}
	for i in LOCKERS.size():
		if _flat(pos, CoopLevel.cell_pos(LOCKERS[i])) < 1.4:
			return {"k": "locker", "i": i, "label": "Esconderse"}
	return {}

# --- actions ----------------------------------------------------------------

func act(data: Dictionary) -> void:
	data["k"] = "act"
	if is_host:
		_host_act(my_id, data)
	else:
		Net.send(data, Net.host_id)

func _host_act(id: int, d: Dictionary) -> void:
	if over or not players.has(id):
		return
	var p: Dictionary = players[id]
	match d.get("a", ""):
		"interact":
			_host_interact(id, p)
		"hold":
			_host_hold(id, p, clampf(float(d.get("dt", 0.0)), 0.0, 0.2))
		"use":
			_host_use(id, p)
		"drop":
			if p.st == "free":
				_drop(id)
		"struggle":
			if p.st == "grabbed":
				p.struggle += 1.0
				if p.struggle >= STRUGGLE_NEEDED:
					monster.stun(2.5)
					if p.st == "grabbed":
						release(id)
		"ping":
			if p.cool > 0.0:
				return
			p.cool = 2.0 if p.st != "dead" else 8.0
			emit_event({"e": "ping", "id": id, "n": int(d.get("n", 0)), "pos": _v(p.pos)})
			monster.hear(p.pos, 14.0)

func _host_interact(id: int, p: Dictionary) -> void:
	var it := interaction(id)
	if it.is_empty() or it.get("hold", false):
		return
	match it.k:
		"item":
			_drop(id)
			items[it.i].holder = id
			p.item = it.i
			emit_event({"e": "sound", "s": "bonk", "pos": _v(p.pos), "db": -14})
		"fuse":
			fuses[it.i].taken = true
			fuses_held += 1
			emit_event({"e": "msg", "t": "%s ha encontrado un fusible. Llevadlo al panel del HALL." % p.name})
		"panel":
			fuses_in += fuses_held
			fuses_held = 0
			emit_event({"e": "sound", "s": "zap", "pos": _v(panel_pos), "db": 0})
			monster.hear(panel_pos, 16.0)
			if fuses_in >= 3:
				_next_phase(1)
		"lever":
			levers[it.i] = LEVER_WINDOW
			emit_event({"e": "sound", "s": "bonk", "pos": _v(lever_pos[it.i]), "db": 6})
			emit_event({"e": "msg", "t": "%s ha bajado la palanca %s" % [p.name, "A" if it.i == 0 else "B"]})
			monster.hear(lever_pos[it.i], 18.0)
			if (levers[0] > 0.0 and levers[1] > 0.0) or active_count() < 2:
				_next_phase(2)
		"locker":
			if p.hidden >= 0:
				p.hidden = -1
			else:
				p.hidden = it.i
				p.seen_hiding = monster.state == "chase" and monster.target == id and monster.can_see(id) \
					and monster.position.distance_to(p.pos) < 7.0
			emit_event({"e": "locker", "id": id, "i": p.hidden, "exit": it.i})
		"exit":
			p.st = "out"
			_drop(id)
			emit_event({"e": "msg", "t": "¡%s ha escapado!" % p.name})

func _host_hold(id: int, p: Dictionary, dt: float) -> void:
	var it := interaction(id)
	if it.is_empty() or not it.get("hold", false):
		return
	if it.k == "cage":
		rescue[it.i] = rescue.get(it.i, 0.0) + dt
		if rescue[it.i] >= RESCUE_TIME:
			rescue.erase(it.i)
			release(it.i)
			emit_event({"e": "msg", "t": "%s ha sacado a %s de la jaula. ¡Corred!" % [p.name, players[it.i].name]})
	elif it.k == "printer":
		printed += dt
		if noise_t <= 0.0:
			noise_t = 2.0
			monster.hear(printer_pos, 22.0)
			emit_event({"e": "sound", "s": "alarm", "pos": _v(printer_pos), "db": -4})
		if printed >= PRINTER_TIME:
			_next_phase(3)

func _host_use(id: int, p: Dictionary) -> void:
	if p.st != "free" or p.item < 0 or p.hidden >= 0 or p.cool > 0.0:
		return
	var it: Dictionary = items[p.item]
	var fwd := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	var to: Vector3 = monster.position - p.pos
	to.y = 0
	var dist := to.length()
	var sees: bool = level.line_of_sight(p.pos, monster.position)
	match it.t:
		"bate":
			p.cool = 1.2
			var hit := dist < 2.7 and fwd.angle_to(to) < deg_to_rad(65) and sees
			emit_event({"e": "swing", "id": id})
			if hit and monster.stun(3.5):
				p.cool = 5.0
				emit_event({"e": "sound", "s": "bonk", "pos": _v(monster.position), "db": 10})
				emit_event({"e": "msg", "t": "%s le ha dado un batazo. ¡BONK!" % p.name})
		"clavadora":
			if it.n <= 0:
				emit_event({"e": "msg", "t": "La clavadora de %s está vacía." % p.name})
				p.cool = 1.0
				return
			it.n -= 1
			p.cool = 2.0
			emit_event({"e": "sound", "s": "zap", "pos": _v(p.pos), "db": 8})
			if dist < 16.0 and fwd.angle_to(to) < deg_to_rad(5.0 + 30.0 / maxf(dist, 1.0)) and sees:
				monster.stun(4.5)
				emit_event({"e": "msg", "t": "¡%s le ha clavado! (quedan %d clavos)" % [p.name, it.n]})
			else:
				monster.hear(p.pos, 30.0)
		"pollo":
			var land: Vector3 = p.pos
			for i in 18:
				var next: Vector3 = land + fwd * 0.5
				if not level.is_open(CoopLevel.pos_cell(next)):
					break
				land = next
			var index: int = p.item
			p.item = -1
			p.cool = 1.0
			it.holder = 0
			it.pos = Vector3(land.x, 0.35, land.z)
			emit_event({"e": "chicken", "i": index, "pos": _v(it.pos)})
			monster.hear(it.pos, 32.0)
		"platano":
			var index2: int = p.item
			p.item = -1
			p.cool = 0.5
			it.holder = 0
			it.pos = Vector3(p.pos.x, 0.12, p.pos.z)
			it["armed"] = 1.0
			emit_event({"e": "msg", "t": "%s ha dejado un plátano estratégico." % p.name})

func _drop(id: int) -> void:
	var p: Dictionary = players[id]
	if p.item < 0:
		return
	var it: Dictionary = items[p.item]
	it.holder = 0
	it.pos = Vector3(p.pos.x, 0.35, p.pos.z)
	p.item = -1

func grab(id: int) -> void:
	var p: Dictionary = players[id]
	p.st = "grabbed"
	p.hidden = -1
	p.struggle = 0.0
	_drop(id)
	emit_event({"e": "grabbed", "id": id})

func release(id: int) -> void:
	if not players.has(id) or not players[id].st in ["grabbed", "caged"]:
		return
	var p: Dictionary = players[id]
	var spot: Vector3 = cage_front(p.cage) if p.st == "caged" else monster.position
	p.st = "free"
	p.safe = 3.5
	p.cage = -1
	p.pos = CoopLevel.cell_pos(level.nearest_open(CoopLevel.pos_cell(spot)))
	p.epoch += 1
	emit_event({"e": "released", "id": id, "pos": _v(p.pos), "epoch": p.epoch})

func cage_player(id: int, i: int) -> void:
	var p: Dictionary = players[id]
	p.st = "caged"
	p.cage = i
	p.timer = CAGE_TIME
	p.pos = CoopLevel.cell_pos(CAGES[i])
	p.epoch += 1
	emit_event({"e": "caged", "id": id, "pos": _v(p.pos), "epoch": p.epoch})

func _next_phase(n: int) -> void:
	if n <= phase:
		return
	phase = n
	monster.rage = [1.0, 1.06, 1.12, 1.2][n]
	emit_event({"e": "phase", "n": n})
	if n < 3:
		_start_lockdown()

func _start_lockdown() -> void:
	lockdown = 16.0
	next_lockdown = rng.randf_range(70.0, 100.0)
	emit_event({"e": "lockdown"})

# --- host simulation --------------------------------------------------------

func _host_step(delta: float) -> void:
	noise_t -= delta
	monster.think(delta)
	if phase >= 1 and phase < 3:
		next_lockdown -= delta
		if next_lockdown <= 0.0:
			_start_lockdown()
	lockdown = maxf(lockdown - delta, 0.0)
	for i in 2:
		levers[i] = maxf(levers[i] - delta, 0.0)

	for id in players:
		var p: Dictionary = players[id]
		p.cool = maxf(p.cool - delta, 0.0)
		p.safe = maxf(p.safe - delta, 0.0)
		if p.st == "grabbed":
			p.pos = monster.position + monster.forward() * 0.8
			p.struggle = maxf(p.struggle - delta * 1.5, 0.0)
		elif p.st == "caged":
			p.timer -= delta
			if p.timer <= 0.0:
				p.st = "dead"
				emit_event({"e": "died", "id": id})
		elif p.st == "free":
			_flashlight(id, p, delta)

	for i in items.size():
		var it: Dictionary = items[i]
		if it.gone > 0.0:
			it.gone -= delta
		elif it.t == "platano" and it.holder == 0 and it.get("armed", 0.0) > 0.0 and _flat(it.pos, monster.position) < 0.9:
			if monster.stun(4.5, true):
				it.erase("armed")
				it.gone = 45.0
				emit_event({"e": "sound", "s": "slip", "pos": _v(it.pos), "db": 10})
				emit_event({"e": "msg", "t": "¡EL CENTINELA HA PISADO EL PLÁTANO!"})

	for id in rescue.keys():
		rescue[id] = maxf(rescue[id] - delta * 0.4, 0.0)

	if active_count() == 0:
		_finish()

func _flashlight(id: int, p: Dictionary, delta: float) -> void:
	var has: bool = p.item >= 0 and items[p.item].t == "linterna"
	if not has:
		p.beam = 0.0
		return
	if not p.light:
		p.battery = minf(p.battery + delta * 4.0, 100.0)
		return
	p.battery = maxf(p.battery - delta * 1.2, 0.0)
	var to: Vector3 = monster.position - p.pos
	to.y = 0
	var fwd := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	var aimed := to.length() < 8.0 and fwd.angle_to(to) < deg_to_rad(16) \
		and level.line_of_sight(p.pos, monster.position)
	p.beam = p.beam + delta if aimed and p.battery >= 30.0 else maxf(p.beam - delta, 0.0)
	if p.beam > 1.1 and monster.stun(3.0):
		p.beam = 0.0
		p.battery -= 30.0
		emit_event({"e": "msg", "t": "%s lo ha cegado con la linterna." % p.name})

func _finish() -> void:
	over = true
	var out := ids_in_state("out").map(func(id): return players[id].name)
	var lost := players.keys().filter(func(id): return players[id].st != "out").map(func(id): return players[id].name)
	emit_event({"e": "end", "out": out, "lost": lost})

# --- networking -------------------------------------------------------------

static func _v(p: Vector3) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]

static func _to_v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func emit_event(d: Dictionary) -> void:
	d["k"] = "ev"
	Net.send(d)
	_on_event(d)

func _snapshot() -> Dictionary:
	var ps := {}
	for id in players:
		var p: Dictionary = players[id]
		ps[str(id)] = [p.st, p.item, p.hidden, snappedf(p.timer, 0.1), p.struggle, int(p.battery), p.cage]
	var its := []
	for it in items:
		its.append([it.holder, _v(it.pos), it.n, 1 if it.gone > 0.0 else 0])
	return {
		"k": "snap", "m": [_v(monster.position), snappedf(monster.yaw, 0.01), monster.state, monster.target],
		"p": ps, "i": its, "f": fuses.map(func(f): return 1 if f.taken else 0),
		"o": [phase, fuses_in, fuses_held, snappedf(printed, 0.1), levers[0], levers[1], lockdown],
		"r": rescue.keys().map(func(id): return [id, rescue[id]]),
	}

func _delta_snapshot() -> Dictionary:
	var full := _snapshot()
	snap_count += 1
	for key in ["p", "i", "f", "o", "r"]:
		var text := JSON.stringify(full[key])
		# everything is resent once a second in case a packet arrived too early
		if sent.get(key, "") == text and snap_count % 10 != 0:
			full.erase(key)
		else:
			sent[key] = text
	return full

func _apply_snapshot(s: Dictionary) -> void:
	monster.net_pos = _to_v(s.m[0])
	monster.yaw = s.m[1]
	monster.state = s.m[2]
	monster.target = int(s.m[3])
	for key in s.get("p", {}):
		var id := int(key)
		if not players.has(id):
			continue
		var a: Array = s.p[key]
		var p: Dictionary = players[id]
		p.st = a[0]
		p.item = int(a[1])
		p.hidden = int(a[2])
		p.timer = a[3]
		p.struggle = a[4]
		p.battery = a[5]
		p.cage = int(a[6])
	var its: Array = s.get("i", [])
	for i in mini(items.size(), its.size()):
		items[i].holder = int(its[i][0])
		items[i].pos = _to_v(its[i][1])
		items[i].n = int(its[i][2])
		items[i].gone = float(its[i][3])
	var taken: Array = s.get("f", [])
	for i in mini(fuses.size(), taken.size()):
		fuses[i].taken = int(taken[i]) == 1
	if s.has("r"):
		rescue = {}
		for r in s.r:
			rescue[int(r[0])] = r[1]
	if not s.has("o"):
		return
	phase = int(s.o[0])
	fuses_in = int(s.o[1])
	fuses_held = int(s.o[2])
	printed = s.o[3]
	levers = [s.o[4], s.o[5]]
	lockdown = s.o[6]

func _on_message(from: int, d: Dictionary) -> void:
	match d.get("k", ""):
		"pos":
			if players.has(from):
				var p: Dictionary = players[from]
				if p.st in ["free", "dead"]:
					var pos := _to_v(d.p)
					# ignore stale positions sent before a release or a cage
					if not is_host or int(d.get("e", 0)) == p.epoch:
						p.pos = pos
				p.yaw = d.y
				p.pitch = d.x
				p.light = d.l
		"act":
			if is_host:
				_host_act(from, d)
		"ev":
			if from == Net.host_id:
				_on_event(d)
		"snap":
			if from == Net.host_id:
				_apply_snapshot(d)

func _on_left(left_id: int) -> void:
	if not players.has(left_id):
		return
	hud.say("%s se ha desconectado." % players[left_id].name)
	if is_host:
		if monster.target == left_id:
			monster.target = 0
			monster.state = "patrol"
		_drop(left_id)
	players.erase(left_id)
	if avatars.has(left_id):
		avatars[left_id].queue_free()
		avatars.erase(left_id)

func _on_net_failed(reason: String) -> void:
	Net.last_error = reason
	leave_to_lobby()

func leave_to_lobby() -> void:
	Net.leave()
	get_tree().change_scene_to_file("res://coop/lobby.tscn")

# --- events (everyone) ------------------------------------------------------

func play(name: String, db := 0.0, pitch := 1.0) -> void:
	sfx.stream = CoopSounds.get_sound(name)
	sfx.volume_db = db
	sfx.pitch_scale = pitch
	sfx.play()

func play_at(stream: AudioStream, pos: Vector3, db := 0.0, pitch := 1.0) -> void:
	var s := AudioStreamPlayer3D.new()
	s.stream = stream
	s.unit_size = 8.0
	s.volume_db = db
	s.pitch_scale = pitch
	s.position = pos + Vector3(0, 1, 0)
	add_child(s)
	s.finished.connect(s.queue_free)
	s.play()

func _on_event(d: Dictionary) -> void:
	var id := int(d.get("id", 0))
	var who: String = players[id].name if players.has(id) else "?"
	var mine := id == my_id
	match d.e:
		"msg":
			hud.say(d.t)
		"sound":
			play_at(CoopSounds.get_sound(d.s), _to_v(d.pos), d.db)
		"awake":
			play("sting", 4.0)
			hud.say("Algo se ha despertado en la IMPRESORA MADRE.", 5.0)
		"spotted":
			if mine:
				play("sting", 2.0, 1.4)
				hud.say("TE HA VISTO. ¡CORRE!", 2.5)
		"grabbed":
			play_at(CoopSounds.get_sound("scream"), players[id].pos, 8.0, 1.0 + 0.12 * players[id].color)
			players[id].st = "grabbed"
			if mine:
				play("scream", 2.0)
				hud.flash(Color(0.7, 0, 0))
				me.vibrate(500)
			else:
				hud.say("¡SE LLEVA A %s! ¡Haced algo!" % who.to_upper())
		"released":
			players[id].st = "free"
			players[id].pos = _to_v(d.pos)
			players[id].epoch = int(d.epoch)
			if mine:
				me.teleport(_to_v(d.pos))
				hud.say("¡Libre! Corre antes de que se enfade.")
		"caged":
			players[id].st = "caged"
			players[id].pos = _to_v(d.pos)
			players[id].epoch = int(d.epoch)
			if mine:
				me.teleport(_to_v(d.pos))
				hud.say("Estás en la cola de impresión. Grita para que vengan.", 6.0)
			else:
				hud.say("%s está enjaulado en la IMPRESORA MADRE." % who, 5.0)
		"died":
			players[id].st = "dead"
			play("sting", 6.0, 0.7)
			if mine:
				hud.jumpscare()
				play("scream", 6.0, 0.6)
				me.vibrate(900)
			hud.say("Jake: «Ya he impreso a %s. El nuevo es más educado.»" % who, 6.0)
		"locker":
			var cell: Vector2i = LOCKERS[int(d.exit)]
			play_at(CoopSounds.get_sound("bonk"), CoopLevel.cell_pos(cell), -10.0, 0.6)
			players[id].hidden = int(d.i)
			if mine:
				me.set_locker(int(d.i), cell)
		"ping":
			var texts := ["«¡CORRED!»", "«¡AYUDA, POR FAVOR!»", "«Aquí estoy»", "«Era él o yo»"]
			var n: int = clampi(int(d.n), 0, 3)
			if players[id].st == "dead":
				play_at(CoopSounds.get_sound("boo"), _to_v(d.pos), 6.0)
				hud.say("El fantasma de %s dice: «buuu»" % who)
			else:
				play_at(CoopSounds.get_sound("squeak"), _to_v(d.pos), -8.0, 0.7 + n * 0.15)
				hud.say("%s: %s" % [who, texts[n]])
		"swing":
			if mine:
				me.swing()
		"chicken":
			for i in 3:
				get_tree().create_timer(i * 0.6).timeout.connect(
					play_at.bind(CoopSounds.get_sound("squeak"), _to_v(d.pos), 8.0, randf_range(0.8, 1.2)))
		"lockdown":
			play("alarm", -4.0)
			hud.say("¡CIERRE DE SEGURIDAD! Las persianas os separan.", 5.0)
		"phase":
			phase = int(d.n)
			play("sting", 4.0)
			match phase:
				1:
					level.set_power(true)
					hud.say("Vuelve la luz... y él también la ve.", 4.0)
					hud.say("Jake: «Las palancas. A la vez. Separaos, confiad en mí.»", 6.0)
				2:
					hud.say("Las compuertas del nido se han desbloqueado.", 4.0)
					hud.say("Jake: «¿Apagarme? Qué feo. Con lo que os quiero.»", 6.0)
				3:
					hud.say("¡LA SALIDA ESTÁ ABIERTA! Volved a la entrada.", 6.0)
					hud.say("Podéis iros ya... o volver a por los enjaulados.", 6.0)
		"end":
			over = true
			hud.show_end(d.out, d.lost)

# --- frame ------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if over:
		return
	clock += delta
	if is_host:
		var mine: Dictionary = players[my_id]
		if mine.st in ["free", "dead"]:
			mine.pos = me.position
		mine.yaw = me.yaw
		mine.pitch = me.pitch
		mine.light = me.light_on
		_host_step(delta)
		snap_t -= delta
		if snap_t <= 0.0:
			snap_t = SNAP_RATE
			Net.send(_delta_snapshot())
	elif players.has(my_id) and players[my_id].st in ["free", "dead"]:
		players[my_id].pos = me.position
		players[my_id].yaw = me.yaw
	send_t -= delta
	if send_t <= 0.0:
		send_t = SEND_RATE
		var msg := {"k": "pos", "p": _v(me.position), "y": snappedf(me.yaw, 0.01),
			"x": snappedf(me.pitch, 0.01), "l": me.light_on, "e": players[my_id].epoch if players.has(my_id) else 0}
		var text := JSON.stringify(msg)
		idle_t -= SEND_RATE
		if text != last_pos_msg or idle_t <= 0.0:
			last_pos_msg = text
			idle_t = 1.0
			Net.send(msg)

func _process(delta: float) -> void:
	if not is_host:
		monster.mirror(delta)
	monster.animate(delta)
	level.set_gates(lockdown > 0.0)
	_update_world(delta)
	_update_avatars(delta)
	var near := clampf(1.0 - me.position.distance_to(monster.position) / 14.0, 0.0, 1.0)
	var hunted: bool = monster.state in ["chase", "carry"] and monster.target == my_id
	chase_music.volume_db = lerpf(chase_music.volume_db, -4.0 if hunted else (-40.0 + near * 26.0), delta * 2.0)

func _update_world(delta: float) -> void:
	for i in items.size():
		var it: Dictionary = items[i]
		var n: Node3D = item_nodes[i]
		n.visible = it.holder == 0 and it.gone <= 0.0
		n.position = it.pos
		if it.t != "platano":
			n.rotation.y += delta
	for i in fuses.size():
		fuse_nodes[i].visible = not fuses[i].taken
		fuse_nodes[i].rotation.y += delta * 2.0
	panel_label.text = "FUSIBLES %d/3" % fuses_in
	if fuses_held > 0 and phase == 0:
		panel_label.text += "\n(lleváis %d)" % fuses_held
	for i in 2:
		var down: bool = levers[i] > 0.0 or phase >= 2
		lever_handles[i].rotation.x = lerpf(lever_handles[i].rotation.x, 0.9 if down else -0.7, delta * 10.0)
	if phase == 2:
		printer_label.text = "APAGANDO %d%%" % int(printed / PRINTER_TIME * 100.0)
	elif phase == 3:
		printer_label.text = "ERROR: SIN AMIGOS"
	if phase == 3:
		var sign_ := get_node_or_null("ExitSign") as Label3D
		if sign_:
			sign_.text = "SALIDA"
			sign_.modulate = Color(0.3, 1.0, 0.4)
		exit_light.light_color = Color(0.2, 1.0, 0.3)

func _update_avatars(delta: float) -> void:
	for id in avatars:
		var a: Node3D = avatars[id]
		var p: Dictionary = players[id]
		var body: Node3D = a.get_node("Body")
		a.visible = p.st != "out" and p.st != "dead" and p.hidden < 0
		var target: Vector3 = p.pos
		var tilt := 0.0
		if p.st == "grabbed":
			target = monster.position + monster.forward() * 0.75 + Vector3(0, 0.9, 0)
			tilt = sin(clock * 14.0) * 0.6 + 0.9
		var moved: float = _flat(a.position, target)
		a.position = a.position.lerp(target, minf(delta * 12.0, 1.0)) if moved < 5.0 else target
		a.rotation.y = lerp_angle(a.rotation.y, p.yaw, minf(delta * 12.0, 1.0))
		body.rotation.z = tilt
		var swing := 0.0
		if p.st == "grabbed":
			swing = sin(clock * 22.0) * 1.6
		elif moved > 0.03:
			swing = sin(clock * (14.0 if moved > 0.25 else 9.0)) * 0.8
		body.get_node("LegL").rotation.x = swing
		body.get_node("LegR").rotation.x = -swing
		body.get_node("ArmL").rotation.x = -swing
		body.get_node("ArmR").rotation.x = swing if p.item < 0 else 1.2
		var hand: Node3D = body.get_node("Hand")
		var want: String = items[p.item].t if p.item >= 0 else ""
		if hand.get_meta("held", "") != want:
			hand.set_meta("held", want)
			for c in hand.get_children():
				c.queue_free()
			if want != "":
				hand.add_child(CoopProps.item(want))
				if want == "linterna":
					hand.add_child(_beam(7.0, 2.0))
		var beam := hand.get_node_or_null("Beam") as SpotLight3D
		if beam:
			beam.visible = p.light
			beam.rotation.x = p.pitch

func _beam(length: float, energy: float) -> SpotLight3D:
	var s := SpotLight3D.new()
	s.name = "Beam"
	s.spot_range = length
	s.spot_angle = 24.0
	s.light_energy = energy
	s.light_color = Color(1.0, 0.95, 0.8)
	s.position.z = -0.2
	return s
