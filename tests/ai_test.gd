extends Node
## Checks the monster's rules:  godot --headless res://tests/ai_test.tscn

var fails := 0

func _ready() -> void:
	if not has_meta("kept"):
		var keeper: Node = get_script().new()
		keeper.set_meta("kept", true)
		get_tree().root.add_child.call_deferred(keeper)
		return
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("OK    " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1

func _cell(x: int, y: int) -> Vector3:
	return CoopLevel.cell_pos(Vector2i(x, y))

func _step(m, seconds: float) -> void:
	for i in int(seconds * 30):
		m.think(1.0 / 30.0)

func _run() -> void:
	Net.my_id = 1
	Net.host_id = 1
	Net.players = {1: "A", 2: "B", 3: "C"}
	get_tree().change_scene_to_file("res://coop/game.tscn")
	await get_tree().create_timer(0.5).timeout
	var g = get_tree().get_first_node_in_group("coop_game")
	g.set_physics_process(false)
	var m = g.monster
	for id in g.players:
		g.players[id].pos = _cell(2, 2)
	m.position = _cell(13, 15)
	m.yaw = PI / 2
	m.state = "patrol"
	g.players[1].pos = _cell(16, 15)
	_step(m, 0.3)
	_check(m.state == "chase" and m.target == 1, "sees a player in front")
	g.players[1].pos = _cell(4, 17)     # behind the walls of the hall
	_step(m, 1.0)
	_check(CoopLevel.pos_cell(m.goal).x > 8, "does not follow a position it cannot see")
	_step(m, 6.0)
	_check(m.state != "chase", "gives up after losing sight (%s)" % m.state)
	m.position = _cell(13, 15)
	m.state = "chase"
	m.target = 1
	_check(m.lure(_cell(20, 13)) and m.state == "lured", "a ghost's buuu breaks a chase")
	m.state = "carry"
	_check(not m.lure(_cell(20, 13)), "but not while carrying")
	var cages := []
	for id in [1, 2, 3]:
		m.state = "patrol"
		var c: int = g.free_cage()
		cages.append(c)
		g.cage_player(id, c)
		g.release(id)
	_check(cages[0] != cages[1] and cages[1] != cages[2], "uses a different cage each time %s" % [cages])
	g.level.set_gates(true)
	m.position = _cell(17, 14)
	g.players[2].pos = m.position
	m._grab(2)
	_step(m, 20.0)
	_check(g.players[2].st == "caged", "takes a victim to the cage even in a lockdown")
	g.players[2].timer = 0.05
	g._host_step(0.1)
	g._host_step(13.0)
	_check(g.players[2].st == "copy" and g.monsters.size() == 2, "printed player returns as a copy, plus a bot")
	g.players[2].pos = g.players[3].pos
	g.players[3].safe = 0.0
	g.players[2].cool = 0.0
	g._host_use(2, g.players[2])
	_check(g.players[3].st == "caged", "a copy can deliver a friend")
	print("FAILS: %d" % fails)
	get_tree().quit(fails)
