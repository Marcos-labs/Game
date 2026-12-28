extends Node
## Renders a few views of the co-op mode to PNG:  godot res://tests/shots.tscn -- OUTDIR --touch

var out := ""
var n := 0

func _ready() -> void:
	if not has_meta("kept"):
		var keeper: Node = get_script().new()
		keeper.set_meta("kept", true)
		get_tree().root.add_child.call_deferred(keeper)
		return
	out = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _shot(label: String) -> void:
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [out, n, label])
	n += 1

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _run() -> void:
	get_tree().change_scene_to_file("res://scenes/menu_stack.tscn")
	await _wait(2.0)
	await _shot("menu")
	get_tree().change_scene_to_file("res://coop/lobby.tscn")
	await _wait(1.0)
	await _shot("lobby")
	Net.my_id = 1
	Net.host_id = 1
	Net.players = {1: "Marcos", 2: "Lucia", 3: "Dani"}
	get_tree().set_meta("coop_seed", 7)
	get_tree().change_scene_to_file("res://coop/game.tscn")
	await _wait(2.0)
	var g = get_tree().get_first_node_in_group("coop_game")
	await _shot("cine")
	g.cinematic._end()
	g.monster.timer = 10000.0
	g.players[2].pos = CoopLevel.cell_pos(Vector2i(16, 22))
	g.players[3].pos = CoopLevel.cell_pos(Vector2i(17, 21))
	g.players[2].yaw = PI
	g.players[3].yaw = PI
	g.me.position = CoopLevel.cell_pos(Vector2i(16, 25))
	g.me.yaw = 0.1
	await _wait(0.6)
	await _shot("entrada")
	g.me.position = CoopLevel.cell_pos(Vector2i(17, 18))
	g.me.yaw = 0.35
	await _wait(0.6)
	await _shot("hall")
	g.monster.position = CoopLevel.cell_pos(Vector2i(17, 14))
	g.monster.yaw = 0.0
	g.monster.state = "chase"
	g.me.position = CoopLevel.cell_pos(Vector2i(17, 16))
	g.me.yaw = 0.0
	g.me.light_on = true
	g.players[1].item = 0
	g.items[0].holder = 1
	await _wait(0.5)
	await _shot("monstruo")
	g.players[1].st = "grabbed"
	await _wait(0.4)
	await _shot("atrapado")
	g.players[1].st = "free"
	g.me.light_on = false
	g.monster.state = "dormant"
	g.monster.position = CoopLevel.cell_pos(Vector2i(17, 4))
	g.level.set_power(true)
	g.me.position = CoopLevel.cell_pos(Vector2i(17, 7))
	g.me.yaw = 0.1
	g.cage_player(2, 1)
	await _wait(0.6)
	await _shot("nido")
	g.players[2].st = "free"
	g.me.position = CoopLevel.cell_pos(Vector2i(14, 15))
	g.me.yaw = -PI / 2
	g.players[2].pos = CoopLevel.cell_pos(Vector2i(15, 15)) + Vector3(0, 0, 0.6)
	g.players[2].yaw = PI / 2
	g.players[3].st = "free"
	g.players[3].pos = CoopLevel.cell_pos(Vector2i(16, 15)) + Vector3(0, 0, -0.8)
	g.players[3].yaw = PI / 2
	g.monster.position = CoopLevel.cell_pos(Vector2i(20, 14))
	await _wait(1.2)
	await _shot("amigos")
	g.me.position = CoopLevel.cell_pos(Vector2i(38, 3))
	g.me.yaw = -PI * 0.75
	await _wait(0.8)
	await _shot("dormitorio")
	g.players[2].st = "free"
	g.me.position = CoopLevel.cell_pos(Vector2i(17, 29))
	g.me.yaw = PI - 0.25
	g.players[2].pos = CoopLevel.cell_pos(Vector2i(16, 33))
	g.players[3].st = "copy"
	g.players[3].pos = CoopLevel.cell_pos(Vector2i(19, 32))
	g.players[3].yaw = 0.0
	await _wait(1.0)
	await _shot("patio")
	g.me.position = CoopLevel.cell_pos(Vector2i(2, 15))
	g.me.yaw = -PI / 2
	await _wait(0.6)
	await _shot("almacen")
	g.players[1].st = "dead"
	g.hud.show_end(["Marcos", "Dani"], ["Lucia"])
	await _shot("final")
	get_tree().quit()
