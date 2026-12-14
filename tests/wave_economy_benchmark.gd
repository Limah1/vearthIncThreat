extends Node

# Fixed 60 FPS, starter equipment only. This measures a baseline per mission.
const RUNS_PER_GROUP := 50
const DEPLOYMENT := [Vector2i(3, 5), Vector2i(7, 5), Vector2i(5, 3), Vector2i(5, 7)]

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var groups: Array[Dictionary] = []
	var only_level := OS.get_environment("VEARTH_ECONOMY_LEVEL").to_int()
	var only_rate := OS.get_environment("VEARTH_ECONOMY_CLICK_RATE").to_int()
	var start := OS.get_environment("VEARTH_ECONOMY_START").to_int()
	var count := OS.get_environment("VEARTH_ECONOMY_COUNT").to_int()
	if count <= 0:
		count = RUNS_PER_GROUP
	GameManager.progress_save_path = "user://wave_economy_benchmark.json"
	GridLayoutStore.storage_path = "user://wave_economy_layouts.json"
	UpgradeManager.purchased_levels.clear()
	GameManager.starting_barriers = 4
	GameManager.starting_blasters = 4
	for config in LevelConfig.get_campaign_levels():
		if only_level != 0 and config.level_number != only_level:
			continue
		for clicks_per_second: int in [1, 3]:
			if only_rate != 0 and clicks_per_second != only_rate:
				continue
			var runs: Array[Dictionary] = []
			for attempt in range(start, start + count):
				var run_seed := config.level_number * 1000 + attempt
				var result := await _play(config, clicks_per_second, run_seed)
				if result.is_empty():
					get_tree().quit(1)
					return
				runs.append(result)
			var summary := _summarize(config.level_number, clicks_per_second, runs)
			print(JSON.stringify(summary))
			summary["runs"] = runs
			groups.append(summary)
	var output := OS.get_environment("VEARTH_ECONOMY_OUTPUT")
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		if file == null or not file.store_string(JSON.stringify(groups, "\t")):
			push_error("Could not save economy benchmark results.")
			get_tree().quit(1)
			return
	get_tree().quit()

func _play(config: LevelConfig, clicks_per_second: int, run_seed: int) -> Dictionary:
	seed(run_seed)
	GameManager.lifetime_credits = 0
	if GridLayoutStore.is_available():
		GridLayoutStore.clear_layout(config.resource_path)
	GameManager.completed_levels.clear()
	GameManager.select_level(config)
	var tree := get_tree()
	var level := config.level_scene.instantiate()
	tree.root.add_child(level)
	tree.current_scene = level
	await tree.process_frame
	await tree.process_frame
	var grid := level.find_child("GridCombatController", true, false)
	var cursor := level.find_child("PlayerCursor", true, false)
	if not is_instance_valid(grid) or not is_instance_valid(cursor):
		push_error("Benchmark could not locate the preparation controller or cursor.")
		return {}
	cursor.set_process(false)
	cursor.set_process_input(false)
	for index in DEPLOYMENT.size():
		var cell: Vector2i = DEPLOYMENT[index]
		var barrier: Barrier = grid._restore_actor_entry({
			"type": "defense_block", "anchor": {"x": cell.x, "y": cell.y},
			"orientation": 0 if index < 2 else 1,
		})
		if not is_instance_valid(barrier):
			push_error("Benchmark could not place a starting barrier.")
			return {}
		await tree.process_frame
		var direction := barrier.position.normalized()
		if not grid._restore_turret_entry(barrier, {
			"type": "defense_blaster", "mount_slot": 0,
			"center_yaw": atan2(direction.x, direction.y), "cone_angle": 110.0,
		}):
			push_error("Benchmark could not place a starting Defense Blaster.")
			return {}
	grid.start_wave()
	var frame_limit := ceili((config.wave_duration_seconds + 60.0) * 60.0)
	for frame in range(frame_limit):
		await tree.process_frame
		if GameManager.current_state == GameManager.GameState.END_SESSION:
			break
		if GameManager.current_state != GameManager.GameState.PLAYING:
			continue
		var manual := frame % (60 / clicks_per_second) == 0
		var automatic := frame % 90 == 89
		if manual or automatic:
			var nearest := _nearest_reachable_threat()
			if is_instance_valid(nearest):
				var center := Vector2(nearest.global_position.x, nearest.global_position.z)
				if automatic:
					cursor.sweep_at(center)
				if manual:
					cursor.sweep_at(center)
	if GameManager.current_state != GameManager.GameState.END_SESSION:
		push_error("Benchmark wave did not finish: level %d, %d clicks/s, seed %d, %d active." % [config.level_number, clicks_per_second, run_seed, GameManager.get_active_actors().size()])
		return {}
	var result := {
		"seed": run_seed,
		"combat": GameManager.run_credits,
		"bonus": GameManager.earned_victory_bonus,
		"banked": GameManager.lifetime_credits,
		"kills": GameManager.eliminated_threats,
		"duration_seconds": GameManager.combat_seconds,
		"won": GameManager.is_current_level_complete(),
	}
	tree.current_scene = self
	level.queue_free()
	await tree.process_frame
	await tree.process_frame
	return result

func _nearest_reachable_threat() -> Node3D:
	var nearest: Node3D = null
	var best_distance := INF
	for actor: Node in GameManager.get_active_actors():
		var asteroid := actor as AsteroidInstance
		if not is_instance_valid(asteroid) or not asteroid.active:
			continue
		var distance := asteroid.global_position.length_squared()
		if distance < best_distance:
			best_distance = distance
			nearest = asteroid
	return nearest

func _summarize(level: int, rate: int, runs: Array[Dictionary]) -> Dictionary:
	var summary := {
		"level": level, "manual_clicks_per_second": rate, "count": runs.size(),
		"wins": 0, "duration_mean": 0.0, "combat_mean": 0.0, "bonus_mean": 0.0, "banked_mean": 0.0,
		"banked_min": INF, "banked_max": 0.0,
	}
	for run in runs:
		summary["wins"] += int(run["won"])
		summary["duration_mean"] += float(run["duration_seconds"]) / runs.size()
		summary["combat_mean"] += run["combat"] / runs.size()
		summary["bonus_mean"] += float(run["bonus"]) / runs.size()
		summary["banked_mean"] += run["banked"] / runs.size()
		summary["banked_min"] = minf(summary["banked_min"], run["banked"])
		summary["banked_max"] = maxf(summary["banked_max"], run["banked"])
	return summary
