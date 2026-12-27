extends Node
## Headless end-to-end player: godot --headless res://tests/coop_bot.tscn -- host|join SERVER CODEFILE PLAYERS
## Walks the real map with the real pathfinding and uses the real network.

var role := "host"
var codefile := ""
var wanted := 3
var started := false
var t := 0.0
var log_t := 0.0
var act_t := 0.0
var path := PackedVector3Array()
var repath := 0.0
var last_phase := -1
var seen: Dictionary = {}

func _ready() -> void:
	if get_tree().current_scene == self or get_parent() == get_tree().root and not has_meta("bot"):
		# the current scene gets freed on scene changes: live next to it instead
		var keeper: Node = get_script().new()
		keeper.set_meta("bot", true)
		get_tree().root.add_child.call_deferred(keeper)
		set_process(false)
		return
	var a := OS.get_cmdline_user_args()
	role = a[0]
	Net.server_url = a[1]
	codefile = a[2]
	wanted = int(a[3])
	Engine.time_scale = 3.0
	Engine.max_fps = 90
	Net.failed.connect(func(r): printerr("BOT FAIL ", r); get_tree().quit(1))
	Net.player_name = "bot-" + role + str(randi() % 100)
	if role == "host":
		Net.joined.connect(func():
			var f := FileAccess.open(codefile, FileAccess.WRITE)
			f.store_string(Net.code))
		Net.create_room.call_deferred()
	else:
		Net.message.connect(_on_lobby_message)
		while not FileAccess.file_exists(codefile) or FileAccess.get_file_as_string(codefile).length() < 4:
			await get_tree().create_timer(0.2, true, false, true).timeout
		Net.join_room(FileAccess.get_file_as_string(codefile))

func _on_lobby_message(_from: int, d: Dictionary) -> void:
	if d.get("k") == "start" and not started:
		started = true
		get_tree().set_meta("coop_seed", int(d.seed))
		get_tree().change_scene_to_file.call_deferred("res://coop/game.tscn")

func _process(delta: float) -> void:
	t += delta
	if int(t) % 30 == 0 and int(t - delta) % 30 != 0:
		printerr("alive t=%d role=%s players=%d started=%s code=%s scene=%s" % [t, role, Net.players.size(), started, Net.code, get_tree().current_scene.name if get_tree().current_scene else "-"])
	if role == "host" and not started and Net.players.size() >= wanted:
		started = true
		Net.lock_room(true)
		Net.send({"k": "start", "seed": 7})
		get_tree().set_meta("coop_seed", 7)
		get_tree().change_scene_to_file.call_deferred("res://coop/game.tscn")
	if t > 900.0:
		printerr("BOT TIMEOUT")
		get_tree().quit(2)
	var game = get_tree().get_first_node_in_group("coop_game")
	if not game or not game.me:
		return
	if game.over:
		var out: Array = game.ids_in_state("out")
		printerr("BOT END t=%d phase=%d escaped=%d/%d events=%s" % [t, game.phase, out.size(), game.players.size(), str(seen)])
		set_process(false)
		await get_tree().create_timer(2.0, true, false, true).timeout
		get_tree().quit()
		return
	_play(game, delta)

func _play(game, delta: float) -> void:
	var id: int = game.my_id
	var p: Dictionary = game.players[id]
	seen[p.st] = true
	log_t -= delta
	if log_t <= 0.0 and role == "host":
		log_t = 20.0
		var rows := []
		for k in game.players:
			rows.append("%d:%s@%s" % [k, game.players[k].st, CoopLevel.pos_cell(game.players[k].pos)])
		printerr("t=%d phase=%d fuses=%d/%d printed=%.1f monster=%s@%s %s" % [t, game.phase, game.fuses_in,
			game.fuses_held, game.printed, game.monster.state, CoopLevel.pos_cell(game.monster.position), " ".join(rows)])
	act_t -= delta
	if p.st == "grabbed":
		if act_t <= 0.0:
			act_t = 0.3
			game.act({"a": "struggle"})
		return
	if p.st != "free":
		return
	var rank: int = p.color
	var goal = null
	var want := ""
	for other in game.players:
		if game.players[other].st == "caged":
			goal = game.players[other].pos
			want = "cage"
	if goal == null:
		match game.phase:
			0:
				var left: Array = game.fuses.filter(func(f): return not f.taken)
				if not left.is_empty():
					goal = left[rank % left.size()].pos
					want = "fuse"
				if game.fuses_held > 0 and (left.is_empty() or rank == 0):
					goal = game.panel_pos
					want = "panel"
			1:
				goal = game.lever_pos[rank % 2]
				want = "lever"
			2:
				goal = game.printer_pos + Vector3(rank - 1, 0, 1.6)
				want = "printer"
			3:
				goal = game.exit_pos
				want = "exit"
	if goal == null:
		return
	var it: Dictionary = game.interaction(id)
	if it.get("k", "") == want:
		if it.get("hold", false):
			game.act({"a": "hold", "dt": delta})
		elif act_t <= 0.0:
			# levers must go down together: wait for the partner
			if want == "lever" and game.active_count() > 1:
				var other_pos: Vector3 = game.lever_pos[1 - rank % 2]
				var ready_: bool = game.players.keys().any(func(k): return k != id and game.players[k].pos.distance_to(other_pos) < 2.5)
				if not ready_ and game.levers[1 - rank % 2] <= 0.0:
					return
			act_t = 0.5
			game.act({"a": "interact"})
		return
	repath -= delta
	if repath <= 0.0 or path.is_empty():
		repath = 0.5
		path = game.level.path(game.me.position, goal)
		path.append(Vector3(goal.x, 0, goal.z))
	while not path.is_empty() and Vector2(path[0].x - game.me.position.x, path[0].z - game.me.position.z).length() < 0.25:
		path.remove_at(0)
	if not path.is_empty():
		var to: Vector3 = path[0] - game.me.position
		to.y = 0
		game.me.position += to.normalized() * minf(3.6 * delta, to.length())
		game.me.yaw = atan2(-to.x, -to.z)
