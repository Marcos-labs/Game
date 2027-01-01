extends CharacterBody3D

@onready var monster = $scissorman
@onready var footstep: Timer = $footstep
@export var patrol_destination : Array[Node3D]
@onready var player = get_tree().current_scene.get_node("player")
@onready var nav = $NavigationAgent3D
var speed = 5.0
@onready var rng = RandomNumberGenerator.new()
var destination
var chasing = false
var killed = false
var destination_value
var waiting = false

var last_position = Vector3.ZERO
var stuck_timer = 0.0
var STUCK_TIME = 2.5
var STUCK_THRESHOLD = 0.1
var chase_timer = 0.0  


func _ready() -> void:
	monster.play_idle()
	last_position = global_position
	nav.navigation_finished.connect(_on_destination_reached)
	footstep.wait_time = 1.16
	footstep.one_shot = false
	footstep.timeout.connect(_on_footstep)
	pick_destination()


func _on_footstep():
	if killed:
		footstep.stop()
		return
	if chasing:
		footstep.wait_time = 1.16 / 3.2
	else:
		footstep.wait_time = 1.16 / 1.6  
	$scissorman/walk.play()


func _on_destination_reached():
	# La señal puede repetirse cada fotograma: solo una espera a la vez.
	if waiting or chasing:
		return
	waiting = true
	monster.play_idle()
	footstep.stop()
	await get_tree().create_timer(3.0, false).timeout
	waiting = false
	pick_destination(destination_value)


func _process(delta: float) -> void:
	if !killed:
		speed = 5.8 if chasing else 4.0  # algo más que andar (5) al perseguir: hay que correr

		if chasing:
			if chase_timer < 15.0:  #  15 se badhakar 25 seconds
				chase_timer += 1 * delta
			else:
				chase_timer = 0.0
				if $killcast/killcast:
					$killcast/killcast.enabled = false
				chasing = false
				pick_destination()

		if destination != null:
			if velocity.length() > 0.1:
				var look_dir = lerp_angle(global_rotation.y, atan2(-velocity.x, -velocity.z), 0.1)
				global_rotation.y = look_dir


func chase_player(chasecast: RayCast3D):
	if chasecast.is_colliding():
		var hit = chasecast.get_collider()
		if hit.name == "player":
			if !chasing:
				monster.play_run()
				chasing = true
				destination = player
				footstep.wait_time = 1.16 / 3.2
				if footstep.is_stopped():
					footstep.start()


func kill_player():
	if !$killcast/killcast.enabled:
		$killcast/killcast.enabled = true
	$killcast.look_at(player.global_transform.origin)
	if $killcast/killcast.is_colliding():
		var hit = $killcast/killcast.get_collider()
		if hit.name == "player" and !killed:
			killed = true
			footstep.stop()
			monster.play_jumpscare()
			$jumpscare.play()
			$scissorman/jumpscarecam.current = true
			player.process_mode = Node.PROCESS_MODE_DISABLED
			await get_tree().create_timer(5.5, false).timeout  # cabe la voz de captura
			get_tree().change_scene_to_file("res://scenes/death.tscn")


func _physics_process(delta: float) -> void:
	if !killed:
		if chasing:
			kill_player()
		chase_player($chasecast)
		chase_player($chasecast2)
		chase_player($chasecast3)
		chase_player($chasecast4)
		chase_player($chasecast5)
		if destination != null:
			update_target_location()
			var current_location = global_transform.origin
			var next_location = nav.get_next_path_position()
			var new_velocity = (next_location - current_location).normalized() * speed
			velocity = velocity.move_toward(new_velocity, 0.25)
			move_and_slide()
			check_stuck(delta)


func check_stuck(delta):
	var moved = global_position.distance_to(last_position)
	if moved < STUCK_THRESHOLD:
		stuck_timer += delta
		if stuck_timer >= STUCK_TIME:
			monster.play_idle()
			footstep.stop()
			stuck_timer = 0.0
			last_position = global_position
			pick_destination(destination_value)
	else:
		stuck_timer = 0.0
		last_position = global_position


func pick_destination(dont_choose = null):
	if !chasing and !killed:
		monster.play_walk()
		footstep.wait_time = 1.16 / 1.6
		if footstep.is_stopped():
			footstep.start()
		var num = rng.randi_range(0, patrol_destination.size() - 1)
		destination_value = num
		destination = patrol_destination[num]
		if destination != null and dont_choose != null and destination == patrol_destination[dont_choose]:
			if dont_choose < 1:
				destination = patrol_destination[dont_choose + 1]
			elif dont_choose > 0 and dont_choose <= patrol_destination.size() - 1:
				destination = patrol_destination[dont_choose - 1]


func update_target_location():
	# Recalcular la ruta cuesta: solo cuando el objetivo se ha movido de verdad.
	var goal: Vector3 = destination.global_transform.origin
	if nav.target_position.distance_squared_to(goal) > 0.25:
		nav.target_position = goal
