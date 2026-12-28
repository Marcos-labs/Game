extends Node3D
## El Centinela. The host runs the AI; everyone else just mirrors it.

const MODEL := preload("res://jake.tscn")
const SCALE := 1.35
const SPEED_PATROL := 1.7
const SPEED_INVESTIGATE := 2.5
const SPEED_CHASE := 3.5
const SPEED_CARRY := 1.9
const SIGHT := 12.0
const GRAB_DIST := 1.15

var kind := "main"   # "main" is the Sentinel, "copy" its printed helpers
var pace := 1.0
var game
var level: CoopLevel
var state := "dormant"
var target := 0          # player hunted or carried
var yaw := 0.0
var timer := 0.0
var resist := 0.0        # short immunity after a stun so it can't be chain-locked
var lost := 0.0
var rage := 1.0
var goal := Vector3.ZERO
var waypoints := PackedVector3Array()
var repath := 0.0
var sense := 0.0
var cage := -1

var skel: Skeleton3D
var bones: Dictionary = {}
var model: Node3D
var walk_t := 0.0
var twitch_t := 0.0
var twitch := Vector3.ZERO
var net_pos := Vector3.ZERO
var last_pos := Vector3.ZERO
var step_timer := 0.0
var step_player: AudioStreamPlayer3D
var voice: AudioStreamPlayer3D

func size() -> float:
	return SCALE if kind == "main" else 1.0

func _ready() -> void:
	if kind == "copy":
		pace = 0.74
	model = MODEL.instantiate()
	model.scale = Vector3.ONE * size()
	# the model's own collider and animation belong to the story mode
	var body := model.get_node_or_null("StaticBody3D")
	if body:
		body.free()
	var light := model.get_node_or_null("OmniLight3D") as OmniLight3D
	if light:
		light.light_color = Color(1.0, 0.15, 0.1)
		light.light_energy = 0.5
		light.omni_range = 3.5
	add_child(model)
	model.position.y = 0.81 * size()
	skel = model.find_child("Skeleton3D", true, false)
	if kind == "copy":
		var skin := ShaderMaterial.new()
		skin.shader = load("res://coop/shaders/copy.gdshader")
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = skin
		if light:
			light.omni_range = 2.0
	for n in ["Head", "LeftArm", "RightArm", "LeftForeArm", "RightForeArm", "LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "Spine1"]:
		bones[n] = skel.find_bone("mixamorig_" + n)
	step_player = AudioStreamPlayer3D.new()
	step_player.stream = load("res://audio/steps/Linoleum_Mono_02.wav")
	step_player.unit_size = 7.0
	step_player.max_distance = 28.0
	step_player.volume_db = 6.0
	add_child(step_player)
	voice = AudioStreamPlayer3D.new()
	voice.unit_size = 10.0
	voice.position.y = 2.0
	add_child(voice)
	net_pos = position

func head_position() -> Vector3:
	return position + Vector3(0, 1.52 * size(), 0)

func forward() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))

# --- AI (host only) ---------------------------------------------------------
# It only knows what it has seen or heard: no tracking through walls, it spreads
# its attention between players, and ghosts can lure it away.

var attention: Dictionary = {}  # id -> how much it has been picking on them
var stuck_t := 0.0
var stuck_at := Vector3.ZERO
var carry_t := 0.0
var lure_wait := 0.0

var step_dist := 0.0
var breath_t := 2.0
var steps_fx: AudioStreamPlayer3D
var voice_fx: AudioStreamPlayer3D

## Heavy steps and wet breathing: you hear it before you see it.
func _noises(delta: float, moved: float) -> void:
	if not steps_fx:
		steps_fx = AudioStreamPlayer3D.new()
		steps_fx.stream = CoopSounds.get_sound("thud")
		steps_fx.unit_size = 5.0
		steps_fx.max_distance = 28.0
		add_child(steps_fx)
		voice_fx = AudioStreamPlayer3D.new()
		voice_fx.stream = CoopSounds.get_sound("growl")
		voice_fx.unit_size = 3.0
		voice_fx.max_distance = 22.0
		add_child(voice_fx)
	step_dist += moved * delta
	if step_dist > 0.9 and state != "dormant":
		step_dist = 0.0
		steps_fx.pitch_scale = randf_range(0.45, 0.6)
		steps_fx.play()
	breath_t -= delta
	if breath_t <= 0.0 and state != "dormant":
		breath_t = randf_range(1.6, 3.0) if state == "chase" else randf_range(5.0, 11.0)
		voice_fx.pitch_scale = randf_range(0.35, 0.55)
		voice_fx.play()

func think(delta: float) -> void:
	resist = maxf(resist - delta, 0.0)
	lure_wait = maxf(lure_wait - delta, 0.0)
	sense -= delta
	repath -= delta
	for k in attention:
		attention[k] = maxf(attention[k] - delta * 0.04, 0.0)
	match state:
		"dormant":
			timer -= delta
			if timer <= 0.0:
				_patrol()
				if kind == "main":
					game.emit_event({"e": "awake"})
			return
		"stunned", "slip":
			timer -= delta
			if timer <= 0.0:
				_patrol()
			return
		"dance":
			timer -= delta
			if timer <= 0.0:
				_leave_nest()
			return
		"carry":
			_think_carry(delta)
			return
		"lured":
			timer -= delta
			_follow(delta, SPEED_CHASE * 0.85 * rage * pace)
			if timer <= 0.0:
				state = "search"
				timer = 3.0
				_go(_near(position, 2))
			return
	if sense <= 0.0:
		sense = 0.15
		_look_around()
	match state:
		"chase":
			_think_chase(delta)
		"investigate", "search", "patrol":
			var speed := SPEED_PATROL if state == "patrol" else SPEED_INVESTIGATE
			var arrived := _follow(delta, speed * rage * pace)
			# never stand around pushing against something
			stuck_t += delta
			if stuck_t > 2.0:
				arrived = arrived or position.distance_to(stuck_at) < 0.6
				stuck_at = position
				stuck_t = 0.0
			if not arrived:
				return
			if state == "investigate":
				state = "search"
				timer = 6.0
				_go(_near(position, 3))
			elif state == "search" and timer > 0.0:
				timer -= 2.0
				_go(_near(position, 3))
			else:
				_patrol()

func can_see(pid: int) -> bool:
	var p: Dictionary = game.players[pid]
	var to: Vector3 = p.pos - position
	to.y = 0
	var d := to.length()
	var reach := SIGHT * (1.25 if p.light else 1.0)
	if p.get("crouch", false) and not p.light:
		reach *= 0.5
	if d > reach:
		return false
	if d > 2.0 and forward().angle_to(to) > deg_to_rad(65):
		return false
	# a corner of the body peeking out is not enough: two of three rays
	if d < 0.1:
		return true
	var side := Vector3(-to.z, 0, to.x) / d * 0.3
	var rays := 0
	for off in [Vector3.ZERO, side, -side]:
		if level.line_of_sight(position, p.pos + off):
			rays += 1
	return rays >= 2

func _interest(pid: int) -> float:
	var score: float = position.distance_to(game.players[pid].pos) + float(attention.get(pid, 0.0)) * 5.0
	for m in game.monsters:
		if m != self and m.state in ["chase", "carry"] and m.target == pid:
			score += 9.0
	return score

func _look_around() -> void:
	var best := 0
	var best_s := INF
	for pid in game.players:
		var p: Dictionary = game.players[pid]
		if p.st != "free" or p.hidden >= 0 or p.safe > 0.0 or not can_see(pid):
			continue
		var score := _interest(pid)
		if score < best_s:
			best = pid
			best_s = score
	if best == 0 or (best == target and state == "chase"):
		return
	# only drop the current prey for a clearly better one, or if it got away
	if state == "chase" and game.players.has(target) and lost < 0.5 and best_s > _interest(target) - 3.0:
		return
	game.emit_event({"e": "spotted", "id": best})
	state = "chase"
	target = best
	attention[best] = float(attention.get(best, 0.0)) + 1.0
	lost = 0.0
	goal = game.players[best].pos

func _think_chase(delta: float) -> void:
	if not game.players.has(target) or game.players[target].st != "free":
		_patrol()
		return
	var p: Dictionary = game.players[target]
	var visible_now := false
	if p.hidden >= 0:
		# it saw you get in: the locker is not safe
		if not p.seen_hiding:
			_search_at(goal)
			return
		goal = p.pos
	elif can_see(target):
		visible_now = true
		lost = 0.0
		goal = p.pos
		attention[target] = float(attention.get(target, 0.0)) + delta * 0.12
	else:
		lost += delta
	var d := Vector2(p.pos.x - position.x, p.pos.z - position.z).length()
	var reach := GRAB_DIST + (0.5 if p.hidden >= 0 else 0.0)
	if d < reach and p.safe <= 0.0 and (p.hidden >= 0 or level.line_of_sight(position, p.pos)):
		_grab(target)
		return
	var last_seen := Vector2(goal.x - position.x, goal.z - position.z).length()
	if lost > 3.0 or (lost > 0.3 and last_seen < 0.5):
		_search_at(goal)
		return
	var speed := SPEED_CHASE * rage * pace
	if visible_now and d < 5.0:
		_step_towards(goal, delta, speed)
		return
	if repath <= 0.0:
		repath = 0.4
		_go(goal)
	if _follow(delta, speed):
		_step_towards(goal, delta, speed)

func _search_at(where: Vector3) -> void:
	state = "search"
	target = 0
	timer = 8.0
	_go(where)

func _grab(pid: int) -> void:
	state = "carry"
	target = pid
	carry_t = 0.0
	attention[pid] = float(attention.get(pid, 0.0)) + 3.0
	cage = game.free_cage()
	game.grab(pid, game.monsters.find(self))
	_go_cage()

func _go_cage() -> void:
	# shutters don't stop it while it is carrying someone
	waypoints = level.path(position, game.cage_front(cage), true)

func _think_carry(delta: float) -> void:
	if not game.players.has(target) or game.players[target].st != "grabbed":
		_patrol()
		return
	carry_t += delta
	if repath <= 0.0:
		repath = 2.0
		_go_cage()
	_follow(delta, SPEED_CARRY * rage, true)
	if position.distance_to(game.cage_front(cage)) < 0.9 or carry_t > 25.0:
		game.cage_player(target, cage)
		target = 0
		state = "dance"
		timer = 2.5 if kind == "main" else 1.0

func stun(seconds: float, slip := false) -> bool:
	if state == "dormant" or state == "slip" or (resist > 0.0 and not slip):
		return false
	if state == "carry":
		game.release(target)
	state = "slip" if slip else "stunned"
	timer = seconds
	resist = seconds + 4.0
	target = 0
	waypoints = PackedVector3Array()
	return true

func hear(pos: Vector3, radius: float) -> void:
	if state in ["dormant", "stunned", "slip", "carry", "chase", "dance", "lured"]:
		return
	if position.distance_to(pos) > radius:
		return
	state = "investigate"
	_go(pos)

## A ghost's "buuu": it can't help itself, even in the middle of a chase.
func lure(pos: Vector3) -> bool:
	if state in ["dormant", "stunned", "slip", "carry", "dance"] or lure_wait > 0.0:
		return false
	if position.distance_to(pos) > 35.0:
		return false
	lure_wait = 12.0
	state = "lured"
	target = 0
	timer = 6.0
	_go(pos)
	return true

func _patrol() -> void:
	state = "patrol"
	target = 0
	# Drift towards whoever has been left alone the longest, now and then.
	var alive: Array = game.ids_in_state("free")
	var where: Vector3
	if not alive.is_empty() and randf() < 0.4:
		alive.sort_custom(func(a, b): return float(attention.get(a, 0.0)) < float(attention.get(b, 0.0)))
		where = _near(game.players[alive[0] if randf() < 0.7 else alive.pick_random()].pos, 5)
	else:
		var r: Rect2i = CoopLevel.ROOMS.values().pick_random()
		where = _near(CoopLevel.cell_pos(r.position + r.size / 2), 3)
	_go(where)

## After locking someone up it walks far away, so the others get a chance to rescue.
func _leave_nest() -> void:
	state = "patrol"
	target = 0
	var far: Array = ["almacen", "lab", "entrada", "banos", "taller", "patio", "cocina", "dormitorio", "ninos", "bosque"]
	_go(_near(CoopLevel.cell_pos(CoopLevel.ROOMS[far.pick_random()].get_center()), 2))

func _near(pos: Vector3, cells: int) -> Vector3:
	var c := CoopLevel.pos_cell(pos) + Vector2i(randi_range(-cells, cells), randi_range(-cells, cells))
	c.x = clampi(c.x, 1, CoopLevel.W - 2)
	c.y = clampi(c.y, 1, CoopLevel.H - 2)
	return CoopLevel.cell_pos(level.nearest_open(c))

func _go(where: Vector3) -> void:
	waypoints = level.path(position, where)

func _follow(delta: float, speed: float, ignore_gates := false) -> bool:
	if waypoints.is_empty():
		return true
	if _step_towards(waypoints[0], delta, speed, ignore_gates) and not waypoints.is_empty():
		waypoints.remove_at(0)
	return waypoints.is_empty()

func _open(p: Vector3, ignore_gates: bool) -> bool:
	var c := CoopLevel.pos_cell(p)
	return not level.solid.get(c, true) if ignore_gates else level.is_open(c)

func _step_towards(point: Vector3, delta: float, speed: float, ignore_gates := false) -> bool:
	var to := Vector3(point.x - position.x, 0, point.z - position.z)
	var d := to.length()
	if d < 0.15:
		return true
	var next := position + to / d * minf(speed * delta, d)
	if not _open(next, ignore_gates):
		# slide along the wall instead of giving up
		var slide_x := Vector3(next.x, 0, position.z)
		var slide_z := Vector3(position.x, 0, next.z)
		if absf(to.x) > 0.1 and _open(slide_x, ignore_gates):
			next = slide_x
		elif absf(to.z) > 0.1 and _open(slide_z, ignore_gates):
			next = slide_z
		else:
			waypoints = PackedVector3Array()
			repath = 0.0
			return true
	position = next
	yaw = lerp_angle(yaw, atan2(to.x, to.z), minf(delta * 10.0, 1.0))
	return false

# --- visuals (everyone) -----------------------------------------------------

func mirror(delta: float) -> void:
	position = position.lerp(net_pos, minf(delta * 12.0, 1.0)) if position.distance_to(net_pos) < 4.0 else net_pos

func animate(delta: float) -> void:
	var moved := position.distance_to(last_pos) / maxf(delta, 0.001)
	last_pos = position
	moved = minf(moved, 5.0)
	walk_t += delta * (2.0 + moved * 2.4)
	_noises(delta, moved)
	rotation.y = yaw
	twitch_t -= delta
	if twitch_t <= 0.0:
		twitch_t = randf_range(0.3, 2.6 if state != "chase" else 0.7)
		twitch = Vector3(randf_range(-0.5, 0.5), randf_range(-0.7, 0.7), randf_range(-0.9, 0.9))
	twitch = twitch.lerp(Vector3.ZERO, minf(delta * 5.0, 1.0))

	var swing := sin(walk_t) * clampf(moved / 3.0, 0.0, 1.0)
	var reach := 0.12     # arms: 0 hanging, PI/2 straight ahead
	var spread := 0.12    # arms: 0 hanging, 1.45 out to the sides
	var head_tilt := sin(walk_t * 0.23) * 0.45
	var lean := 0.14
	var drop := 0.0
	var roll := 0.0
	var spin := 0.0
	match state:
		"chase":
			reach = 1.3 + sin(walk_t * 2.0) * 0.3
			spread = 0.3
			lean = 0.55
			head_tilt = sin(walk_t * 3.0) * 0.35
			swing *= 1.5
		"lured":
			reach = 0.6
			spread = 0.9
			lean = -0.1
			head_tilt = sin(walk_t * 2.0) * 0.8
		"carry":
			reach = 1.45
			spread = 0.2
		"dance":
			reach = 0.0
			spread = 2.1 + sin(walk_t * 6.0) * 0.6
			swing = sin(walk_t * 6.0)
			head_tilt = sin(walk_t * 6.0) * 0.5
			spin = fmod(walk_t * 2.5, TAU)
		"stunned":
			reach = 0.3
			spread = 0.6
			head_tilt = sin(walk_t * 9.0) * 0.6
			lean = -0.2
		"slip":
			drop = -1.2
			roll = -PI * 0.47
			swing = sin(walk_t * 10.0)
			reach = 1.2
			spread = 1.0
		"dormant":
			reach = 0.0
			spread = 0.05
			lean = 0.35
			head_tilt = 0.5

	model.position.y = lerpf(model.position.y, 0.81 * size() + drop + absf(swing) * 0.05, minf(delta * 10.0, 1.0))
	model.rotation.x = lerp_angle(model.rotation.x, roll, minf(delta * 9.0, 1.0))
	model.rotation.y = PI + spin  # the model faces -Z

	_pose("Spine1", Basis(Vector3.RIGHT, lean + twitch.x * 0.2) * Basis(Vector3.UP, sin(walk_t) * 0.15 * absf(swing)))
	_pose("Head", Basis(Vector3.RIGHT, -lean * 0.8 + twitch.x * 0.3) * Basis(Vector3.UP, twitch.y) * Basis(Vector3.BACK, head_tilt + twitch.z))
	var drag := swing * 0.45 if reach < 0.5 else 0.0
	_pose("LeftArm", Basis(Vector3.RIGHT, reach - drag + twitch.x * 0.3) * Basis(Vector3.BACK, -1.45 + spread))
	_pose("RightArm", Basis(Vector3.RIGHT, reach + drag) * Basis(Vector3.BACK, 1.45 - spread))
	_pose("LeftForeArm", Basis(Vector3.RIGHT, 0.25 + sin(walk_t * 1.7) * 0.2))
	_pose("RightForeArm", Basis(Vector3.RIGHT, 0.25 + cos(walk_t * 1.3) * 0.2 + twitch.z * 0.3))
	_pose("LeftUpLeg", Basis(Vector3.RIGHT, swing * 0.6))
	_pose("RightUpLeg", Basis(Vector3.RIGHT, -swing * 0.6))
	_pose("LeftLeg", Basis(Vector3.RIGHT, maxf(-swing, 0.0) * 0.8))
	_pose("RightLeg", Basis(Vector3.RIGHT, maxf(swing, 0.0) * 0.8))

	step_timer -= delta
	if moved > 0.5 and step_timer <= 0.0:
		step_timer = 1.1 / (1.0 + moved * 0.45)
		step_player.pitch_scale = randf_range(0.45, 0.55)
		step_player.play()

## Rotate a bone in model space on top of its rest (T) pose.
func _pose(bone_name: String, turn: Basis) -> void:
	var i: int = bones.get(bone_name, -1)
	if i < 0:
		return
	var parent := skel.get_bone_parent(i)
	var parent_rest := skel.get_bone_global_rest(parent).basis.orthonormalized()
	var rest := skel.get_bone_global_rest(i).basis.orthonormalized()
	var local := parent_rest.inverse() * turn.orthonormalized() * rest
	if bone_name.ends_with("ForeArm"):
		local = parent_rest.inverse() * rest
	if bone_name.ends_with("ForeArm"):
		local = local * (rest.inverse() * turn.orthonormalized() * rest)
	skel.set_bone_pose_rotation(i, local.get_rotation_quaternion())
