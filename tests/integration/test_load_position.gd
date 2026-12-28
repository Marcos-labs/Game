extends SceneTree
# Loading a save must put the player where they saved and keep terrain under them.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene: PackedScene = load("res://scenes/CascadeWorld.tscn")
	var path := SaveSlotManager.get_slot_path("test_load_position")
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var failures := 0

	var world: CascadeWorldBuilder = scene.instantiate()
	world.enable_cold_open = false
	root.add_child(world)
	world.teleport_player_to_world(Vector2(3000.0, -2500.0))
	world.save_world_snapshot(path)
	world.free()

	SaveSlotManager.pending_launch = {"mode": "load", "slot_id": "test_load_position", "seed": 4041994, "skip_cold_open": true}
	var loaded: CascadeWorldBuilder = scene.instantiate()
	root.add_child(loaded)
	var pos := loaded.get_player_world_position()
	if Vector2(pos.x, pos.z).distance_to(Vector2(3000.0, -2500.0)) > 1.0:
		failures += 1
		print("[FAIL] player loaded at ", pos)
	if absf(loaded.player.global_position.x) > 256.0 or absf(loaded.player.global_position.z) > 256.0:
		failures += 1
		print("[FAIL] player far from floating origin: ", loaded.player.global_position)
	var kept: Array = loaded.delta_store.player_state.get("world_pos", [0.0, 0.0, 0.0])
	if Vector2(float(kept[0]), float(kept[2])).distance_to(Vector2(3000.0, -2500.0)) > 1.0:
		failures += 1
		print("[FAIL] loading autosaved a half-loaded state: ", kept)
	loaded.free()
	DirAccess.remove_absolute(path)

	if failures == 0:
		print("[PASS] test_load_position (3 assertions)")
	quit(failures)
