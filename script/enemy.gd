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
var _ruido := Marker3D.new()  # donde oyó la última voz


func _ready() -> void:
	_ruido.top_level = true
	add_child(_ruido)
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
	if destination != _ruido or nav.is_navigation_finished():  # si oyó algo, va allí primero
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
			var luz := OmniLight3D.new()
			luz.position = Vector3(0.15, -0.2, -0.5)
			luz.light_color = Color(0.85, 0.9, 1.0)
			luz.light_energy = 0.7
			$scissorman/jumpscarecam.add_child(luz)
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
		# A menudo ronda cerca de alguien: así los encuentros son suyos, no trucos.
		if rng.randf() < 0.45:
			num = _cercano_a_un_jugador(dont_choose)
		destination_value = num
		destination = patrol_destination[num]
		if destination != null and dont_choose != null and destination == patrol_destination[dont_choose]:
			if dont_choose < 1:
				destination = patrol_destination[dont_choose + 1]
			elif dont_choose > 0 and dont_choose <= patrol_destination.size() - 1:
				destination = patrol_destination[dont_choose - 1]


# El punto de patrulla más próximo a un jugador vivo.
func _cercano_a_un_jugador(evitar) -> int:
	var presas: Array = [player]
	var net := get_tree().root.get_node_or_null("coop")
	if net and net.en_partida and is_instance_valid(net.casa):
		presas = []
		for id in net.casa.estado:
			var n: Node3D = player if id == net.me else net.casa.avatares.get(id)
			if n and net.casa.estado[id] == "vivo":
				presas.append(n)
	if presas.is_empty():
		return rng.randi_range(0, patrol_destination.size() - 1)
	var presa: Node3D = presas.pick_random()
	var mejor := 0
	var distancia := INF
	for i in patrol_destination.size():
		var d := patrol_destination[i].global_position.distance_to(presa.global_position)
		if d < distancia and i != evitar:
			distancia = d
			mejor = i
	return mejor


# Oye una voz: si está a su alcance, va a ver. Devuelve si la ha oído.
func oir(donde: Vector3, alcance: float) -> bool:
	if chasing or killed or not visible or not can_process() or global_position.distance_to(donde) > alcance:
		return false
	_ruido.global_position = donde
	destination = _ruido
	stuck_timer = 0.0
	play_walk_pasos()
	return true


# Tras atrapar a alguien: camina hasta el punto más lejano.
func alejarse(de: Vector3) -> void:
	chasing = false
	chase_timer = 0.0
	var lejos := 0
	for i in patrol_destination.size():
		if patrol_destination[i].global_position.distance_to(de) > patrol_destination[lejos].global_position.distance_to(de):
			lejos = i
	destination_value = lejos
	destination = patrol_destination[lejos]
	play_walk_pasos()


func play_walk_pasos() -> void:
	monster.play_walk()
	footstep.wait_time = 1.16 / 1.6
	if footstep.is_stopped():
		footstep.start()


func update_target_location():
	# Recalcular la ruta cuesta: solo cuando el objetivo se ha movido de verdad.
	var goal: Vector3 = destination.global_transform.origin
	if nav.target_position.distance_squared_to(goal) > 0.25:
		nav.target_position = goal
