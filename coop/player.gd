extends CharacterBody3D
## The player on this device: keyboard, mouse or touch.

const WALK := 2.7
const RUN := 4.4
const EYE := 1.55

var game
var yaw := 0.0
var pitch := 0.0
var light_on := false
var stamina := 1.0
var crouched := false
var breath: AudioStreamPlayer
var eye := EYE
var tired := false
var locker := -1
var locker_cell := Vector2i.ZERO
var bob := 0.0
var heart := 0.0
var noise := 0.0
var ping_index := 0
var swing_t := 0.0
var held := ""

var head: Node3D
var camera: Camera3D
var hand: Node3D
var flashlight: SpotLight3D
var phone: OmniLight3D
var step: AudioStreamPlayer
var steps: Array = []

func _ready() -> void:
	add_to_group("coop_local")
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	add_child(shape)
	head = Node3D.new()
	head.position.y = EYE
	add_child(head)
	camera = Camera3D.new()
	camera.fov = 78.0
	camera.near = 0.05
	head.add_child(camera)
	camera.current = true
	hand = Node3D.new()
	hand.position = Vector3(0.3, -0.27, -0.55)
	hand.scale = Vector3.ONE * 0.6
	camera.add_child(hand)
	flashlight = SpotLight3D.new()
	flashlight.spot_range = 14.0
	flashlight.spot_attenuation = 1.6
	flashlight.spot_angle_attenuation = 1.8
	flashlight.spot_angle = 27.0
	flashlight.light_energy = 1.0
	flashlight.light_color = Color(1.0, 0.95, 0.8)
	flashlight.visible = false
	camera.add_child(flashlight)
	phone = OmniLight3D.new()
	phone.omni_range = 5.0
	phone.light_energy = 0.3
	phone.light_color = Color(0.7, 0.8, 1.0)
	camera.add_child(phone)
	flashlight.shadow_enabled = not Quality.is_low()
	breath = AudioStreamPlayer.new()
	breath.stream = load("res://audio/freesound_community-breath-stinger1-96164.mp3")
	breath.volume_db = -10.0
	add_child(breath)
	step = AudioStreamPlayer.new()
	step.volume_db = -12.0
	add_child(step)
	for i in range(1, 4):
		steps.append(load("res://audio/lib/step-wood-%d.ogg" % i))
	if not Touch.active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func look(relative: Vector2) -> void:
	var s: float = 0.003 * Settings.mouse_sensitivity
	yaw -= relative.x * s
	pitch = clampf(pitch - relative.y * s, -1.35, 1.35)

func _unhandled_input(event: InputEvent) -> void:
	if Touch.active:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("escape"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func teleport(pos: Vector3) -> void:
	position = pos
	velocity = Vector3.ZERO
	locker = -1

func set_locker(i: int, cell: Vector2i) -> void:
	locker = i
	locker_cell = cell
	var side: Vector3 = game._wall_side(cell)
	position = CoopLevel.cell_pos(cell) + side * (0.65 if i >= 0 else 0.0)
	if i >= 0:
		yaw = atan2(side.x, side.z)
		pitch = 0.0

func swing() -> void:
	swing_t = 0.3

func vibrate(ms: int) -> void:
	if Touch.active:
		Input.vibrate_handheld(ms)

func my_state() -> Dictionary:
	return game.players.get(game.my_id, {})

func _physics_process(delta: float) -> void:
	var p := my_state()
	if p.is_empty():
		return
	var st: String = p.st
	if Input.is_action_just_pressed("c_light"):
		light_on = not light_on
		game.play("zap", -16.0)
	if Input.is_action_just_pressed("c_ping"):
		var n := ping_index
		if st == "grabbed" or st == "caged":
			n = 1
		game.act({"a": "ping", "n": n})
		ping_index = (ping_index + 1) % 4
	if Input.is_action_just_pressed("interact"):
		if st == "grabbed":
			game.act({"a": "struggle"})
		else:
			game.act({"a": "interact"})
	if Input.is_action_just_pressed("c_use"):
		if st == "grabbed":
			game.act({"a": "struggle"})
		else:
			game.act({"a": "use"})
	if Input.is_action_just_pressed("c_swap"):
		game.act({"a": "swap"})
	if Input.is_action_just_pressed("c_crouch"):
		crouched = not crouched
	if Input.is_action_just_pressed("c_drop"):
		game.act({"a": "drop"})
	if Input.is_action_pressed("interact") and st == "free" and game.interaction(game.my_id).get("hold", false):
		game.act({"a": "hold", "dt": delta})

	if st in ["free", "dead", "copy"] and not game.cinematic.active:
		_move(delta, st)
	else:
		velocity = Vector3.ZERO

func _move(delta: float, st: String) -> void:
	if locker >= 0:
		velocity = Vector3.ZERO
		return
	var input := Input.get_vector("left", "right", "forward", "back")
	var direction := Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y)
	var wants_run := Input.is_action_pressed("c_sprint") or (Touch.active and input.length() > 0.95)
	var running := wants_run and not tired and input.length() > 0.1
	if running:
		crouched = false
	if running and st == "free":
		stamina = maxf(stamina - delta / 22.0, 0.0)
		tired = stamina <= 0.0
	else:
		# standing still gets your breath back fastest
		var rest := 2.0 if input.length() < 0.1 else (2.5 if crouched else 3.5)
		stamina = minf(stamina + delta / rest, 1.0)
		if stamina > 0.15:
			tired = false
	var speed := RUN if running else WALK
	if st == "copy":
		speed = 3.7
	if crouched and st == "free":
		speed = 1.5
	if tired and not breath.playing:
		breath.play()
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	velocity.y = 0.0 if is_on_floor() else velocity.y - 9.8 * delta
	move_and_slide()
	position.y = maxf(position.y, 0.0)

	var moving := Vector2(velocity.x, velocity.z).length() > 0.5
	if moving:
		bob += delta * (12.0 if running else 8.0)
		if sin(bob) < -0.9 and not step.playing and st == "free" and not crouched:
			step.stream = steps.pick_random()
			step.pitch_scale = randf_range(0.9, 1.1)
			step.play()
	noise -= delta
	if running and moving and noise <= 0.0 and st == "free":
		noise = 0.6
		if game.is_host:
			game.hear_all(position, 10.0)

func _process(delta: float) -> void:
	var p := my_state()
	if p.is_empty():
		return
	var st: String = p.st
	var monster = game.monster_of(p) if st == "grabbed" else game.nearest_monster(position)

	var want: String = game.items[p.item].t if p.item >= 0 else ""
	if want != held:
		held = want
		for c in hand.get_children():
			c.queue_free()
		if held != "":
			hand.add_child(CoopProps.item(held))
	swing_t = maxf(swing_t - delta, 0.0)
	hand.rotation = Vector3(-sin(swing_t / 0.3 * PI) * 1.3, sin(swing_t / 0.3 * PI) * 0.8, 0)
	hand.visible = st == "free" and locker < 0
	if st == "copy":
		hand.visible = false
	var has_light := held == "linterna" and float(p.battery) > 0.0
	flashlight.visible = light_on and has_light and st == "free" and locker < 0
	phone.visible = st != "out"
	phone.light_energy = 0.6 if light_on and not has_light else 0.2

	camera.top_level = false
	# fear: the view widens and trembles when it is close
	var fear := clampf(1.0 - position.distance_to(game.nearest_monster(position).position) / 9.0, 0.0, 1.0) if st in ["free", "grabbed"] else 0.0
	camera.fov = lerpf(camera.fov, 78.0 + fear * 9.0 + (5.0 if velocity.length() > 4.0 else 0.0), minf(delta * 5.0, 1.0))
	camera.position = Vector3(randf_range(-1, 1) * fear * 0.012, sin(bob) * 0.035 + randf_range(-1, 1) * fear * 0.012, 0)
	camera.rotation = Vector3.ZERO
	eye = lerpf(eye, EYE - 0.65 if crouched and st == "free" and locker < 0 else EYE, minf(delta * 10.0, 1.0))
	head.position = Vector3(0, eye, 0)
	head.rotation = Vector3(pitch, 0, 0)
	rotation.y = yaw

	if st == "grabbed":
		# face to face with it while it drags you away
		var jitter := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.05
		var eye: Vector3 = monster.position + monster.forward() * 0.95 + Vector3(0, 1.85, 0)
		camera.top_level = true
		camera.global_position = eye + jitter
		camera.look_at(monster.head_position() + Vector3(0, -0.1, 0) + jitter * 2.0)
		camera.rotate_object_local(Vector3.BACK, sin(game.clock * 6.0) * 0.25)
		position = monster.position
		phone.light_energy = 0.8
	elif st == "out":
		camera.top_level = true
		camera.global_position = game.exit_pos + Vector3(0, 2.6, -3.0)
		camera.look_at(game.exit_pos + Vector3(0, 1.0, 0))
	elif st == "dead":
		head.position.y = 2.3
	elif st == "copy":
		head.position.y = 1.75
		phone.light_color = Color(1.0, 0.2, 0.15)
		phone.light_energy = 1.3

	var d: float = position.distance_to(monster.position)
	heart -= delta
	if st == "free" and d < 12.0 and heart <= 0.0:
		heart = lerpf(0.35, 1.3, d / 12.0)
		game.play("heart", lerpf(2.0, -14.0, d / 12.0))
		if d < 5.0:
			vibrate(40)
