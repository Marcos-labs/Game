extends Node3D
## El Centinela. The host runs the AI; everyone else just mirrors it.

const MODEL := preload("res://jake.tscn")
const SCALE := 1.35
const SPEED_PATROL := 1.7
const SPEED_INVESTIGATE := 2.5
const SPEED_CHASE := 3.5
const SPEED_CARRY := 1.9
const SIGHT := 13.0
const GRAB_DIST := 1.15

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
var net_pos := Vector3.ZERO
var last_pos := Vector3.ZERO
var step_timer := 0.0
var step_player: AudioStreamPlayer3D
var voice: AudioStreamPlayer3D

func _ready() -> void:
	model = MODEL.instantiate()
	model.scale = Vector3.ONE * SCALE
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
	model.position.y = 0.81 * SCALE
	skel = model.find_child("Skeleton3D", true, false)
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
	return position + Vector3(0, 2.05, 0)

func forward() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))

# --- AI (host only) ---------------------------------------------------------

func think(delta: float) -> void:
	resist = maxf(resist - delta, 0.0)
	sense -= delta
	repath -= delta
	match state:
		"dormant":
			timer -= delta
			if timer <= 0.0:
				_patrol()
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
	if sense <= 0.0:
		sense = 0.15
		_look_around()
	match state:
		"chase":
			_think_chase(delta)
		"investigate", "search", "patrol":
			var speed := SPEED_PATROL if state == "patrol" else SPEED_INVESTIGATE
			if _follow(delta, speed * rage):
				if state == "investigate":
					state = "search"
					timer = 4.0
					_go(_near(position, 3))
				else:
					if state == "search":
						timer -= 2.0
						if timer > 0.0:
							_go(_near(position, 3))
							return
					_patrol()

func can_see(pid: int) -> bool:
	var p: Dictionary = game.players[pid]
	var to: Vector3 = p.pos - position
	to.y = 0
	var d := to.length()
	var reach := SIGHT * (1.25 if p.light else 1.0)
	if d > reach:
		return false
	if d > 2.5 and forward().angle_to(to) > deg_to_rad(70):
		return false
	return level.line_of_sight(position, p.pos)

func _look_around() -> void:
	var best := 0
	var best_d := INF
	for pid in game.players:
		var p: Dictionary = game.players[pid]
		if p.st != "free" or p.hidden >= 0 or p.safe > 0.0:
			continue
		if can_see(pid):
			var d := position.distance_to(p.pos)
			if d < best_d:
				best = pid
				best_d = d
	if best != 0:
		if state != "chase":
			game.emit_event({"e": "spotted", "id": best})
		state = "chase"
		target = best
		lost = 0.0
		goal = game.players[best].pos

func _think_chase(delta: float) -> void:
	if not game.players.has(target) or game.players[target].st != "free":
		_patrol()
		return
	var p: Dictionary = game.players[target]
	if p.hidden >= 0:
		# it saw you get in: the locker is not safe
		if p.seen_hiding:
			goal = p.pos
		else:
			state = "search"
			timer = 6.0
			_go(goal)
			return
	elif can_see(target):
		lost = 0.0
		goal = p.pos
	else:
		lost += delta
		if lost < 1.2:
			goal = p.pos
	var d := Vector2(p.pos.x - position.x, p.pos.z - position.z).length()
	var reach := GRAB_DIST + (0.5 if p.hidden >= 0 else 0.0)
	if d < reach and p.safe <= 0.0:
		_grab(target)
		return
	if lost > 3.5:
		state = "search"
		timer = 8.0
		_go(goal)
		return
	if repath <= 0.0:
		repath = 0.25
		_go(goal)
	if _follow(delta, SPEED_CHASE * rage):
		_step_towards(goal, delta, SPEED_CHASE * rage)

func _grab(pid: int) -> void:
	state = "carry"
	target = pid
	cage = game.free_cage()
	game.grab(pid)
	_go(game.cage_front(cage))

func _think_carry(delta: float) -> void:
	if not game.players.has(target) or game.players[target].st != "grabbed":
		_patrol()
		return
	if repath <= 0.0:
		repath = 1.0
		_go(game.cage_front(cage))
	_follow(delta, SPEED_CARRY * rage)
	if position.distance_to(game.cage_front(cage)) < 0.8:
		game.cage_player(target, cage)
		target = 0
		state = "dance"
		timer = 3.0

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
	if state in ["dormant", "stunned", "slip", "carry", "chase", "dance"]:
		return
	if position.distance_to(pos) > radius:
		return
	state = "investigate"
	_go(pos)

func _patrol() -> void:
	state = "patrol"
	target = 0
	# Drift towards the group more often than not, so nobody gets bored.
	var alive: Array = game.ids_in_state("free")
	var where: Vector3
	var caged_someone: bool = not game.ids_in_state("caged").is_empty()
	if not alive.is_empty() and randf() < (0.3 if caged_someone else 0.55):
		where = _near(game.players[alive.pick_random()].pos, 5)
	else:
		var r: Rect2i = CoopLevel.ROOMS.values().pick_random()
		if caged_someone and r == CoopLevel.ROOMS.nido:
			r = CoopLevel.ROOMS.hall
		where = _near(CoopLevel.cell_pos(r.position + r.size / 2), 2)
	_go(where)

## After locking someone up it walks away, so the others get a chance to rescue.
func _leave_nest() -> void:
	state = "patrol"
	target = 0
	var far: Array = ["almacen", "lab", "entrada", "banos", "taller"]
	_go(_near(CoopLevel.cell_pos(CoopLevel.ROOMS[far.pick_random()].get_center()), 2))

func _near(pos: Vector3, cells: int) -> Vector3:
	var c := CoopLevel.pos_cell(pos) + Vector2i(randi_range(-cells, cells), randi_range(-cells, cells))
	c.x = clampi(c.x, 1, CoopLevel.W - 2)
	c.y = clampi(c.y, 1, CoopLevel.H - 2)
	return CoopLevel.cell_pos(level.nearest_open(c))

func _go(where: Vector3) -> void:
	waypoints = level.path(position, where)

func _follow(delta: float, speed: float) -> bool:
	if waypoints.is_empty():
		return true
	if _step_towards(waypoints[0], delta, speed):
		waypoints.remove_at(0)
	return waypoints.is_empty()

func _step_towards(point: Vector3, delta: float, speed: float) -> bool:
	var to := Vector3(point.x - position.x, 0, point.z - position.z)
	var d := to.length()
	if d < 0.15:
		return true
	var next := position + to / d * minf(speed * delta, d)
	if not level.is_open(CoopLevel.pos_cell(next)):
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
	rotation.y = yaw

	var swing := sin(walk_t) * clampf(moved / 3.0, 0.0, 1.0)
	var arm_up := 0.25
	var arm_fwd := 0.3
	var head_tilt := sin(walk_t * 0.23) * 0.45
	var lean := 0.12
	var drop := 0.0
	var roll := 0.0
	var spin := 0.0
	match state:
		"chase":
			arm_fwd = 1.4
			arm_up = 0.1 + sin(walk_t * 2.0) * 0.2
			lean = 0.3
			head_tilt = sin(walk_t * 3.0) * 0.25
		"carry":
			arm_fwd = 1.5
			arm_up = 0.35
		"dance":
			arm_fwd = 0.0
			arm_up = 1.1 + sin(walk_t * 6.0) * 0.6
			swing = sin(walk_t * 6.0)
			head_tilt = sin(walk_t * 6.0) * 0.5
			spin = fmod(walk_t * 2.5, TAU)
		"stunned":
			arm_fwd = 0.2
			arm_up = -0.9
			head_tilt = sin(walk_t * 9.0) * 0.6
			lean = -0.2
		"slip":
			drop = -1.2
			roll = -PI * 0.47
			swing = sin(walk_t * 10.0)
			arm_fwd = 1.2
		"dormant":
			arm_fwd = 0.0
			arm_up = -1.2
			lean = 0.35
			head_tilt = 0.5

	model.position.y = lerpf(model.position.y, 0.81 * SCALE + drop + absf(swing) * 0.05, minf(delta * 10.0, 1.0))
	model.rotation.x = lerp_angle(model.rotation.x, roll, minf(delta * 9.0, 1.0))
	model.rotation.y = PI + spin  # the model faces -Z

	_pose("Spine1", Basis(Vector3.RIGHT, lean))
	_pose("Head", Basis(Vector3.BACK, head_tilt))
	_pose("LeftArm", Basis(Vector3.UP, -arm_fwd) * Basis(Vector3.BACK, arm_up - 0.4 * (1.0 - minf(arm_fwd, 1.0))))
	_pose("RightArm", Basis(Vector3.UP, arm_fwd) * Basis(Vector3.BACK, -arm_up + 0.4 * (1.0 - minf(arm_fwd, 1.0))))
	_pose("LeftForeArm", Basis(Vector3.RIGHT, sin(walk_t * 1.7) * 0.15))
	_pose("RightForeArm", Basis(Vector3.RIGHT, cos(walk_t * 1.3) * 0.15))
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
	skel.set_bone_pose_rotation(i, local.get_rotation_quaternion())
