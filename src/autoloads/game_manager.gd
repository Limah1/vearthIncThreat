# res://src/autoloads/game_manager.gd
extends Node

const AvoidanceMathUtil = preload("res://src/core/avoidance_math.gd")
const DamageSystemScript = preload("res://src/core/damage_system.gd")

signal state_changed(new_state: GameState)
signal credits_changed(run_credits: float, lifetime_credits: float)
signal trigger_camera_animation()
signal level_completed(level_number: int, next_level_number: int)

enum GameState {PLAYING, PREPARATION, PAUSED, UPGRADE_SCREEN, END_SESSION, VICTORY, TRANSITION, MISSION_SELECT}

var current_state: GameState = GameState.PLAYING

var object_pooler: Node = null

var spatial_grid: Dictionary = {}
## Set by the active MassEnemyRuntime and cleared on scene exit.
var mass_combat: Node = null
var cell_size: float = 80.0
var _entity_cells: Dictionary = {}
const MAX_DAMAGEABLE_RADIUS: float = 70.0


var run_credits: float = 0.0
var combat_seconds := 0.0
var lifetime_credits: float = 0.0

const DEFAULT_LEVEL_CONFIG_PATH: String = "res://src/resources/levels/FirstLevelConfig.tres"
const FINAL_CAMPAIGN_LEVEL := 10
const LEGACY_UPGRADE_IDS := {
	"DA_DefenseBlasterDamage_T0": "DA_DefenseBlasterDamage",
	"DA_DefenseBlasterAttackSpeed_T0": "DA_DefenseBlasterAttackSpeed",
	"DA_LaserCooldownReduction_T0": "DA_LaserCooldownReduction",
	"DA_LaserDamage_T0": "DA_LaserDamage",
	"DA_MinerRadius_T0": "DA_MinerRadius",
	"DA_UnlockLaserTurret_T0": "DA_UnlockLaserTurret",
	"DA_UnlockTurretMiner_T0": "DA_UnlockTurretMiner",
}
var selected_level_config: LevelConfig = null
var selected_level_config_path: String = DEFAULT_LEVEL_CONFIG_PATH

var current_zone: int = 1

var earned_victory_bonus := 0

var eliminated_threats: int = 0
var highest_unlocked_level: int = 1
var completed_levels: Dictionary = {}
var current_level_completed: bool = false
var current_level_perfect: bool = false
var debris_chance: float = 0.0

# Camera transition trigger from purchases
var b_can_animate_camera: bool = false
var has_camera_animated_once: bool = false
var has_grid_expansion_camera_animated_once: bool = false

const SAVE_PATH = "user://save_game.json"
const SAVE_VERSION := 1
const DEFAULT_STARTING_BARRIERS := 4
const DEFAULT_STARTING_BLASTERS := 2
var progress_save_path := SAVE_PATH
var starting_barriers := DEFAULT_STARTING_BARRIERS
var starting_blasters := DEFAULT_STARTING_BLASTERS
var is_fully_loaded: bool = false

var combat_feedback: MassEnemyFeedback

# Array rastreado de entidades ativas dañables — evita get_nodes_in_group todo frame
var _active_damageable: Array[Node] = []
var _active_damageable_indices: Dictionary = {}

# Buffer reutilizável para get_nearby_entities — evita alocação por chamada
var _nearby_buffer: Array = []

# Central movement dispatcher. Active entities register once on activation;
# one manager physics callback updates them instead of one callback per entity.
var _movement_entities: Array[Node] = []
var _movement_indices: Dictionary = {}

# Collision sweeps run in a separate phase, after movement and grid updates.
var _collision_entities: Array[Node] = []
var _collision_indices: Dictionary = {}
const COLLISION_INTERVAL_FRAMES: int = 2

# Cached scene services. Lazy lookup survives scene reloads.
var _player_planet_ref: Node = null
var _barrier_ref: Node = null
var _barriers_cache: Array[Node] = []
var _barriers_cache_valid: bool = false
var _multimesh_renderer: Node = null

# Static/dynamic allied obstacles live in a separate spatial hash. Asteroids
# query only cells crossed by their look-ahead segment instead of scanning all
# AllyShips nodes every physics frame.
const AVOIDANCE_CELL_SIZE: float = 128.0
var _avoidance_grid: Dictionary = {}
var _avoidance_cells_by_obstacle: Dictionary = {}
var _avoidance_query_stamps: Dictionary = {}
var _avoidance_query_serial: int = 0

var shutdown_requested := false

func request_shutdown() -> void:
	if shutdown_requested:
		return
	shutdown_requested = true
	var tree := get_tree()
	tree.paused = false
	Engine.time_scale = 1.0
	for terminal in tree.get_nodes_in_group("computer_terminals"):
		var viewport := terminal.get_viewport()
		if viewport is SubViewport and viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED:
			continue
		if terminal.is_visible_in_tree():
			terminal.play_shutdown()
			return
	tree.quit()

func _ready() -> void:
	get_tree().auto_accept_quit = false
	get_tree().root.close_requested.connect(request_shutdown)
	# Listen to upgrade purchases to trigger camera fly transitions
	UpgradeManager.upgrade_purchased.connect(_on_upgrade_purchased)
	load_game()
	reset_game()
	combat_feedback = MassEnemyFeedback.new()
	add_child(combat_feedback)
	is_fully_loaded = true

func _input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E:
			lifetime_credits += 9000.0
			credits_changed.emit(run_credits, lifetime_credits)
		elif event.keycode == KEY_O:
			if current_state == GameState.PLAYING:
				planet_destroyed()

func reset_game() -> void:
	earned_victory_bonus = 0
	combat_seconds = 0.0
	run_credits = 0.0
	var default_resource: Resource = load(DEFAULT_LEVEL_CONFIG_PATH)
	if default_resource is LevelConfig:
		selected_level_config = default_resource as LevelConfig
	else:
		push_error("Default level config is not a valid LevelConfig: " + DEFAULT_LEVEL_CONFIG_PATH)
	selected_level_config_path = DEFAULT_LEVEL_CONFIG_PATH
	current_zone = 1
	b_can_animate_camera = false
	has_camera_animated_once = false
	has_grid_expansion_camera_animated_once = false
	eliminated_threats = 0
	current_level_completed = false
	current_level_perfect = false
	if UpgradeManager.get_upgrade_level("DA_UnlockDebrie_T0") > 0:
		debris_chance = 0.2 + UpgradeManager.get_total_bonus("DebrisChance")
	else:
		debris_chance = 0.0
	change_state(get_initial_game_state(), false)

func requires_preparation() -> bool:
	var level_config := get_selected_level_config()
	if is_instance_valid(level_config) and level_config.requires_preparation():
		return true
	return (
		UpgradeManager.get_upgrade_level("DA_UnlockTurret") > 0
		or UpgradeManager.get_upgrade_level("DA_UnlockLaserTurret_T0") > 0
		or UpgradeManager.get_upgrade_level("DA_UnlockTurretMiner_T0") > 0
	)

func get_initial_game_state() -> GameState:
	return GameState.PREPARATION if requires_preparation() else GameState.PLAYING

func begin_gameplay() -> void:
	if current_state != GameState.PREPARATION:
		return
	get_tree().paused = false
	change_state(GameState.PLAYING)

func change_state(new_state: GameState, should_emit: bool = true) -> void:
	current_state = new_state
	if should_emit:
		state_changed.emit(new_state)
	
	if new_state == GameState.PREPARATION or new_state == GameState.END_SESSION:
		for grp in ["garbage_master", "debris_master", "asteroid_master", "enemy_master", "enemy_proj_master", "sat_proj_master", "satellite_master"]:
			var master_nodes = get_tree().get_nodes_in_group(grp)
			for master in master_nodes:
				if master.has_method("return_all_active_to_pool"):
					master.return_all_active_to_pool()


# Add credits directly; no resource payout multiplier.
func add_credits(amount: float) -> void:
	run_credits += amount
	credits_changed.emit(run_credits, lifetime_credits)

# Spends lifetime bank credits for purchases
func spend_lifetime_credits(amount: float) -> bool:
	if lifetime_credits >= amount:
		lifetime_credits -= amount
		credits_changed.emit(run_credits, lifetime_credits)
		return true
	return false

# Finish round, bank run credits into lifetime bank, open summary menu
func end_round(wave_finished: bool = false) -> void:
	if current_state != GameState.PLAYING and current_state != GameState.TRANSITION:
		return
	# The spawner calls this after the final batch and the last active threat.
	# Enemies that reached the planet are resolved but never count as kills.
	if wave_finished and current_state == GameState.PLAYING:
		var planet := get_player_planet() as PlayerPlanet
		if is_instance_valid(planet) and planet.hp > 0.0:
			var total := get_current_level_total_enemies()
			current_level_perfect = total > 0 and eliminated_threats == total and is_equal_approx(planet.hp, planet.max_hp)
			_complete_current_level()
	if current_level_completed:
		var config := get_selected_level_config()
		earned_victory_bonus = roundi(run_credits * config.victory_bonus_rate) if config.victory_bonus_rate >= 0.0 else config.victory_bonus
	lifetime_credits += run_credits + earned_victory_bonus
	get_tree().paused = false
	change_state(GameState.END_SESSION)
	credits_changed.emit(run_credits, lifetime_credits)
	save_game()

func continue_from_result() -> void:
	if current_state != GameState.END_SESSION:
		return
	change_state(GameState.UPGRADE_SCREEN)

# Select the level resource and let the bootstrap instantiate its scene.
func start_level(config: LevelConfig) -> void:
	if not is_instance_valid(config) or not config.level_scene:
		return
	if not is_level_unlocked(config.level_number):
		push_warning("Level %d is locked. Clear level %d first." % [
			config.level_number,
			maxi(config.level_number - 1, 1)
		])
		return

	select_level(config)
	get_tree().change_scene_to_file("res://src/main/bootstrap.tscn")

func select_level(config: LevelConfig) -> void:
	if config.is_playtest and selected_level_config != config:
		lifetime_credits = 10000.0
		starting_barriers = config.starting_defense_blocks
		starting_blasters = config.starting_defense_blasters
		UpgradeManager.purchased_levels.clear()
		b_can_animate_camera = false
		has_grid_expansion_camera_animated_once = false
		debris_chance = 0.0
	selected_level_config = config
	if not config.resource_path.is_empty():
		selected_level_config_path = config.resource_path
	current_zone = maxi(config.level_number, 1)
	_reset_run_stats()
	change_state(get_initial_game_state(), false)

func restart_current_level(replay_area_animation: bool = false) -> void:
	if current_state != GameState.PLAYING and not replay_area_animation:
		return
	if current_state == GameState.TRANSITION:
		return
	# End combat without banking this attempt. The grid restores its pre-wave layout on load.
	if replay_area_animation:
		has_grid_expansion_camera_animated_once = false
	_reset_run_stats()
	change_state(GameState.PREPARATION)
	if replay_area_animation:
		change_state(get_initial_game_state(), false)
	get_tree().paused = false
	get_tree().reload_current_scene()

func _reset_run_stats() -> void:
	earned_victory_bonus = 0
	combat_seconds = 0.0
	run_credits = 0.0
	eliminated_threats = 0
	current_level_completed = false
	current_level_perfect = false
	credits_changed.emit(run_credits, lifetime_credits)

func get_selected_level_config() -> LevelConfig:
	if is_instance_valid(selected_level_config):
		return selected_level_config

	var loaded_resource: Resource = load(selected_level_config_path)
	if loaded_resource is LevelConfig:
		selected_level_config = loaded_resource as LevelConfig
	return selected_level_config

func planet_destroyed() -> void:
	if current_state != GameState.PLAYING:
		return
	# Change state to TRANSITION to stop spawning and cursor sweep immediately
	change_state(GameState.TRANSITION, false)
	
	# Stop all active actors
	var actors = get_active_actors()
	for actor in actors:
		if actor.has_method("stop_movement"):
			actor.stop_movement()
			
	# Animate scale down planet and its dependents (satellites)
	var anim_duration = 0.5
	var planet = get_player_planet()
	if planet and planet.has_method("animate_scale_down"):
		planet.animate_scale_down(anim_duration)
		
	var satellites = get_tree().get_nodes_in_group("satellites")
	for sat in satellites:
		if sat.has_method("animate_scale_down"):
			sat.animate_scale_down(anim_duration)
			
	# Wait for animation to finish (0.5 seconds)
	await get_tree().create_timer(anim_duration).timeout
	
	# Return all active actors to pool
	for grp in ["garbage_master", "debris_master", "asteroid_master", "enemy_master", "enemy_proj_master", "sat_proj_master", "satellite_master"]:
		var master_nodes = get_tree().get_nodes_in_group(grp)
		for master in master_nodes:
			if master.has_method("return_all_active_to_pool"):
				master.return_all_active_to_pool()
		
	if planet and "satellites" in planet:
		planet.satellites.clear()
		
	# Wait 0.5 seconds after cleaning up before showing UI
	await get_tree().create_timer(0.5).timeout
	
	end_round()

func _on_upgrade_purchased(upgrade_id: String, _new_level: int) -> void:
	var upgrade := UpgradeManager.upgrades_by_id.get(upgrade_id) as UpgradeData
	if upgrade and upgrade.category == "GridExpansion":
		has_grid_expansion_camera_animated_once = false
	if upgrade_id == "DA_UnlockAsteroids" and not has_camera_animated_once:
		b_can_animate_camera = true
		has_camera_animated_once = true
	if upgrade_id == "DA_UnlockDebrie_T0":
		debris_chance = 0.8 + UpgradeManager.get_total_bonus("DebrisChance")
	elif upgrade_id == "DebrisChance":
		if UpgradeManager.get_upgrade_level("DA_UnlockDebrie_T0") > 0:
			debris_chance = 0.2 + UpgradeManager.get_total_bonus("DebrisChance")
	save_game()

func save_game() -> void:
	var level_config := get_selected_level_config()
	if level_config and level_config.is_playtest:
		return
	if DisplayServer.get_name() == "headless" and progress_save_path == SAVE_PATH:
		return
	var file := FileAccess.open(progress_save_path + ".tmp", FileAccess.WRITE)
	if file == null:
		push_warning("Could not write player progress.")
		return
	var stored := file.store_string(JSON.stringify({
		"version": SAVE_VERSION,
		"credits": lifetime_credits,
		"completed_levels": completed_levels.keys(),
		"upgrades": UpgradeManager.purchased_levels,
		"starting_barriers": starting_barriers,
		"starting_blasters": starting_blasters,
	}))
	file.close()
	if not stored or DirAccess.rename_absolute(progress_save_path + ".tmp", progress_save_path) != OK:
		push_warning("Could not commit player progress.")

func load_game() -> void:
	if DisplayServer.get_name() == "headless" and progress_save_path == SAVE_PATH:
		return
	var file := FileAccess.open(progress_save_path, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or parsed.get("version") != SAVE_VERSION:
		push_warning("Could not read player progress.")
		return
	var credits: Variant = parsed.get("credits", 0)
	if (credits is float or credits is int) and is_finite(float(credits)):
		lifetime_credits = maxf(0.0, float(credits))
	completed_levels.clear()
	highest_unlocked_level = 1
	var levels: Variant = parsed.get("completed_levels", [])
	if levels is Array:
		for level: Variant in levels:
			if (level is float or level is int) and level >= 1:
				completed_levels[int(level)] = true
				highest_unlocked_level = maxi(highest_unlocked_level, mini(int(level) + 1, FINAL_CAMPAIGN_LEVEL))
	var upgrades: Variant = parsed.get("upgrades", {})
	if upgrades is Dictionary:
		for id: String in UpgradeManager.upgrades_by_id:
			var legacy_id: String = LEGACY_UPGRADE_IDS.get(id, id)
			var rank: Variant = upgrades.get(id, upgrades.get(legacy_id, 0))
			if rank is int or rank is float:
				UpgradeManager.purchased_levels[id] = clampi(int(rank), 0, UpgradeManager.upgrades_by_id[id].max_level)
	var barriers: Variant = parsed.get("starting_barriers", DEFAULT_STARTING_BARRIERS)
	if barriers is int or barriers is float:
		starting_barriers = clampi(int(barriers), 0, 64)
	var blasters: Variant = parsed.get("starting_blasters", DEFAULT_STARTING_BLASTERS)
	if blasters is int or blasters is float:
		starting_blasters = clampi(int(blasters), 0, 64)
	credits_changed.emit(run_credits, lifetime_credits)

func register_eliminated_threat(count: int = 1) -> void:
	if count > 0 and current_state == GameState.PLAYING:
		eliminated_threats += count

func _complete_current_level() -> void:
	var config := get_selected_level_config()
	if not is_instance_valid(config) or current_level_completed:
		return
	current_level_completed = true
	if config.is_playtest:
		return
	completed_levels[config.level_number] = true
	var next_level_number := mini(config.level_number + 1, FINAL_CAMPAIGN_LEVEL)
	highest_unlocked_level = maxi(highest_unlocked_level, next_level_number)
	level_completed.emit(config.level_number, next_level_number)

func is_level_unlocked(level_number: int) -> bool:
	return level_number <= highest_unlocked_level

func is_level_completed(level_number: int) -> bool:
	return bool(completed_levels.get(level_number, false))

func is_current_level_complete() -> bool:
	return current_level_completed

func get_current_level_total_enemies() -> int:
	var config: LevelConfig = get_selected_level_config()
	return config.get_total_configured_enemies() if is_instance_valid(config) else 0

func get_active_actors() -> Array:
	return _active_damageable

func get_player_planet() -> Node:
	if is_instance_valid(_player_planet_ref):
		return _player_planet_ref

	var current_scene = get_tree().current_scene
	if current_scene:
		_player_planet_ref = current_scene.find_child("PlayerPlanet", true, false)
	return _player_planet_ref

func get_barrier() -> Node:
	if is_instance_valid(_barrier_ref):
		return _barrier_ref

	var current_scene = get_tree().current_scene
	if current_scene:
		_barrier_ref = current_scene.find_child("Barrier", true, false)
	return _barrier_ref

func get_barriers() -> Array[Node]:
	if _barriers_cache_valid:
		return _barriers_cache
	_barriers_cache.clear()
	for node in get_tree().get_nodes_in_group("barrier"):
		if is_instance_valid(node):
			_barriers_cache.append(node)
	_barriers_cache_valid = true
	return _barriers_cache

func register_barrier(barrier: Node) -> void:
	if not is_instance_valid(barrier):
		return
	if not _barriers_cache.has(barrier):
		_barriers_cache.append(barrier)
	_barriers_cache_valid = true

func unregister_barrier(barrier: Node) -> void:
	_barriers_cache.erase(barrier)
	unregister_avoidance_obstacle(barrier)

func register_avoidance_obstacle(obstacle: Node) -> void:
	if not is_instance_valid(obstacle):
		return
	update_avoidance_obstacle(obstacle)

func update_avoidance_obstacle(obstacle: Node) -> void:
	if not is_instance_valid(obstacle):
		return
	_remove_avoidance_obstacle_from_grid(obstacle)
	if not _is_avoidance_obstacle_active(obstacle):
		return

	var center: Vector2 = get_avoidance_obstacle_center(obstacle)
	var obstacle_radius: float = get_avoidance_obstacle_radius(obstacle)
	if obstacle_radius <= 0.0:
		return

	var minimum_cell := Vector2i(
		floori((center.x - obstacle_radius) / AVOIDANCE_CELL_SIZE),
		floori((center.y - obstacle_radius) / AVOIDANCE_CELL_SIZE)
	)
	var maximum_cell := Vector2i(
		floori((center.x + obstacle_radius) / AVOIDANCE_CELL_SIZE),
		floori((center.y + obstacle_radius) / AVOIDANCE_CELL_SIZE)
	)
	var occupied_cells: Array[Vector2i] = []
	for cell_x in range(minimum_cell.x, maximum_cell.x + 1):
		for cell_y in range(minimum_cell.y, maximum_cell.y + 1):
			var cell := Vector2i(cell_x, cell_y)
			if not _avoidance_grid.has(cell):
				_avoidance_grid[cell] = []
			var members: Array = _avoidance_grid[cell]
			members.append(obstacle)
			occupied_cells.append(cell)
	_avoidance_cells_by_obstacle[obstacle] = occupied_cells

func unregister_avoidance_obstacle(obstacle: Node) -> void:
	_remove_avoidance_obstacle_from_grid(obstacle)
	_avoidance_query_stamps.erase(obstacle)

func _remove_avoidance_obstacle_from_grid(obstacle: Node) -> void:
	if not _avoidance_cells_by_obstacle.has(obstacle):
		return
	var occupied_cells: Array = _avoidance_cells_by_obstacle[obstacle]
	for cell_variant in occupied_cells:
		var cell: Vector2i = cell_variant
		if not _avoidance_grid.has(cell):
			continue
		var members: Array = _avoidance_grid[cell]
		members.erase(obstacle)
		if members.is_empty():
			_avoidance_grid.erase(cell)
	_avoidance_cells_by_obstacle.erase(obstacle)

func _is_avoidance_obstacle_active(obstacle: Node) -> bool:
	if not is_instance_valid(obstacle):
		return false
	if obstacle.has_method("is_avoidance_active"):
		return bool(obstacle.call("is_avoidance_active"))
	return true

func is_avoidance_obstacle_active(obstacle: Node) -> bool:
	return _is_avoidance_obstacle_active(obstacle)

func get_avoidance_obstacle_center(obstacle: Node) -> Vector2:
	if is_instance_valid(obstacle) and obstacle.has_method("get_avoidance_center"):
		var custom_center: Vector2 = obstacle.call("get_avoidance_center")
		return custom_center
	if obstacle is Node2D:
		return (obstacle as Node2D).global_position
	if obstacle is Node3D:
		var position_3d: Vector3 = (obstacle as Node3D).global_position
		return Vector2(position_3d.x, position_3d.z)
	return Vector2.ZERO

func get_avoidance_obstacle_radius(obstacle: Node) -> float:
	if is_instance_valid(obstacle) and obstacle.has_method("get_avoidance_radius"):
		return maxf(float(obstacle.call("get_avoidance_radius")), 0.0)
	return 0.0

func get_avoidance_safe_radius(obstacle: Node, actor_radius: float, clearance: float) -> float:
	return get_avoidance_obstacle_radius(obstacle) + maxf(actor_radius, 0.0) + maxf(clearance, 0.0)

func is_avoidance_path_clear(
	segment_start: Vector3,
	segment_end: Vector3,
	obstacle: Node,
	actor_radius: float,
	clearance: float
) -> bool:
	if not _is_avoidance_obstacle_active(obstacle):
		return true
	var start_2d := Vector2(segment_start.x, segment_start.z)
	var end_2d := Vector2(segment_end.x, segment_end.z)
	var safe_radius: float = get_avoidance_safe_radius(obstacle, actor_radius, clearance)
	return AvoidanceMathUtil.segment_circle_hit_fraction(
		start_2d,
		end_2d,
		get_avoidance_obstacle_center(obstacle),
		safe_radius
	) < 0.0

func find_avoidance_obstacle(
	origin: Vector3,
	direction: Vector3,
	actor_radius: float,
	lookahead: float,
	clearance: float
) -> Node:
	var direction_2d := Vector2(direction.x, direction.z).normalized()
	if direction_2d.is_zero_approx() or lookahead <= 0.0:
		return null

	var segment_start := Vector2(origin.x, origin.z)
	var segment_end: Vector2 = segment_start + direction_2d * lookahead
	var query_expansion: float = maxf(actor_radius + clearance, 0.0)
	var minimum := Vector2(
		minf(segment_start.x, segment_end.x) - query_expansion,
		minf(segment_start.y, segment_end.y) - query_expansion
	)
	var maximum := Vector2(
		maxf(segment_start.x, segment_end.x) + query_expansion,
		maxf(segment_start.y, segment_end.y) + query_expansion
	)
	var minimum_cell := Vector2i(
		floori(minimum.x / AVOIDANCE_CELL_SIZE),
		floori(minimum.y / AVOIDANCE_CELL_SIZE)
	)
	var maximum_cell := Vector2i(
		floori(maximum.x / AVOIDANCE_CELL_SIZE),
		floori(maximum.y / AVOIDANCE_CELL_SIZE)
	)

	var query_stamp: int = _begin_avoidance_query()
	var nearest_obstacle: Node = null
	var nearest_fraction: float = INF

	for cell_x in range(minimum_cell.x, maximum_cell.x + 1):
		for cell_y in range(minimum_cell.y, maximum_cell.y + 1):
			var cell := Vector2i(cell_x, cell_y)
			if not _avoidance_grid.has(cell):
				continue
			var members: Array = _avoidance_grid[cell]
			for obstacle_variant in members:
				var obstacle := obstacle_variant as Node
				if not is_instance_valid(obstacle):
					continue
				if _avoidance_query_stamps.get(obstacle, 0) == query_stamp:
					continue
				_avoidance_query_stamps[obstacle] = query_stamp
				if not _is_avoidance_obstacle_active(obstacle):
					continue
				var safe_radius: float = get_avoidance_safe_radius(obstacle, actor_radius, clearance)
				var hit_fraction: float = AvoidanceMathUtil.segment_circle_hit_fraction(
					segment_start,
					segment_end,
					get_avoidance_obstacle_center(obstacle),
					safe_radius
				)
				if hit_fraction >= 0.0 and hit_fraction < nearest_fraction:
					nearest_fraction = hit_fraction
					nearest_obstacle = obstacle
	return nearest_obstacle

func get_barrier_collision(hit_position: Vector3, impact_radius: float = 0.0) -> Node:
	var point := Vector2(hit_position.x, hit_position.z)
	var query_radius: float = maxf(impact_radius, 0.0)
	var minimum_cell := Vector2i(
		floori((point.x - query_radius) / AVOIDANCE_CELL_SIZE),
		floori((point.y - query_radius) / AVOIDANCE_CELL_SIZE)
	)
	var maximum_cell := Vector2i(
		floori((point.x + query_radius) / AVOIDANCE_CELL_SIZE),
		floori((point.y + query_radius) / AVOIDANCE_CELL_SIZE)
	)
	var query_stamp: int = _begin_avoidance_query()
	for cell_x in range(minimum_cell.x, maximum_cell.x + 1):
		for cell_y in range(minimum_cell.y, maximum_cell.y + 1):
			var cell := Vector2i(cell_x, cell_y)
			if not _avoidance_grid.has(cell):
				continue
			var members: Array = _avoidance_grid[cell]
			for obstacle_variant in members:
				var barrier := obstacle_variant as Node
				if not is_instance_valid(barrier):
					continue
				if _avoidance_query_stamps.get(barrier, 0) == query_stamp:
					continue
				_avoidance_query_stamps[barrier] = query_stamp
				if barrier.has_method("contains_collision") and barrier.contains_collision(
					hit_position,
					impact_radius
				):
					return barrier
	return null

func try_damage_barrier(
	hit_position: Vector3,
	damage: float,
	impact_radius: float = 0.0,
	damage_team: int = DamageSystemScript.Team.ENEMY
) -> bool:
	var barrier: Node = get_barrier_collision(hit_position, impact_radius)
	if not is_instance_valid(barrier):
		return false
	DamageSystemScript.apply(barrier, damage, damage_team)
	return true

func _begin_avoidance_query() -> int:
	_avoidance_query_serial += 1
	if _avoidance_query_serial >= 2147483647:
		_avoidance_query_serial = 1
		_avoidance_query_stamps.clear()
	return _avoidance_query_serial

func set_multimesh_renderer(renderer: Node) -> void:
	_multimesh_renderer = renderer

func register_multimesh_visual(entity: Node3D, visual_type: String) -> void:
	if not is_instance_valid(entity):
		return
	if not is_instance_valid(_multimesh_renderer):
		var current_scene = get_tree().current_scene
		if current_scene:
			_multimesh_renderer = current_scene.find_child("MultiMeshRenderer", true, false)
	if is_instance_valid(_multimesh_renderer) and _multimesh_renderer.has_method("register_entity"):
		_multimesh_renderer.register_entity(entity, visual_type)

func unregister_multimesh_visual(entity: Node3D, visual_type: String) -> void:
	if is_instance_valid(_multimesh_renderer) and _multimesh_renderer.has_method("unregister_entity"):
		_multimesh_renderer.unregister_entity(entity, visual_type)

func register_movement(entity: Node) -> void:
	if not is_instance_valid(entity) or _movement_indices.has(entity):
		return
	_movement_indices[entity] = _movement_entities.size()
	_movement_entities.append(entity)

func unregister_movement(entity: Node) -> void:
	if not _movement_indices.has(entity):
		return
	_remove_movement_at(int(_movement_indices[entity]))

func _remove_movement_at(index: int) -> void:
	if index < 0 or index >= _movement_entities.size():
		return

	var last_index = _movement_entities.size() - 1
	var removed = _movement_entities[index]
	if index != last_index:
		var replacement = _movement_entities[last_index]
		_movement_entities[index] = replacement
		_movement_indices[replacement] = index
	_movement_entities.pop_back()
	_movement_indices.erase(removed)

func register_collision(entity: Node) -> void:
	if not is_instance_valid(entity) or _collision_indices.has(entity):
		return
	_collision_indices[entity] = _collision_entities.size()
	_collision_entities.append(entity)

func unregister_collision(entity: Node) -> void:
	if not _collision_indices.has(entity):
		return
	_remove_collision_at(int(_collision_indices[entity]))

func _remove_collision_at(index: int) -> void:
	if index < 0 or index >= _collision_entities.size():
		return

	var last_index = _collision_entities.size() - 1
	var removed = _collision_entities[index]
	if index != last_index:
		var replacement = _collision_entities[last_index]
		_collision_entities[index] = replacement
		_collision_indices[replacement] = index
	_collision_entities.pop_back()
	_collision_indices.erase(removed)

func _remove_active_damageable(entity: Node) -> void:
	if not _active_damageable_indices.has(entity):
		return
	_remove_active_damageable_at(int(_active_damageable_indices[entity]))

func _remove_active_damageable_at(index: int) -> void:
	if index < 0 or index >= _active_damageable.size():
		return

	var last_index = _active_damageable.size() - 1
	var removed = _active_damageable[index]
	if index != last_index:
		var replacement = _active_damageable[last_index]
		_active_damageable[index] = replacement
		_active_damageable_indices[replacement] = index
	_active_damageable.pop_back()
	_active_damageable_indices.erase(removed)

func _is_entity_active(entity: Node) -> bool:
	if not is_instance_valid(entity):
		return false
	return bool(entity.get("active"))

func _update_movement(delta: float) -> void:
	# Iterate backwards so entities can unregister themselves during die/recycle.
	for i in range(_movement_entities.size() - 1, -1, -1):
		var entity = _movement_entities[i]
		if not _is_entity_active(entity):
			_remove_movement_at(i)
			_remove_active_damageable(entity)
			_remove_entity_from_grid(entity)
			unregister_collision(entity)
			continue
		if entity.has_method("_manager_move"):
			entity._manager_move(delta)
			# Movement and broadphase stay in the same phase. This removes the
			# second full active-target scan from _physics_process().
			if _is_entity_active(entity) and _entity_cells.has(entity):
				_update_entity_grid_cell(entity)
		else:
			_remove_movement_at(i)
			_remove_active_damageable(entity)
			_remove_entity_from_grid(entity)
			unregister_collision(entity)

func _update_collisions() -> void:
	# Half-rate sweeps cut broadphase queries while keeping movement at full rate.
	if Engine.get_physics_frames() % COLLISION_INTERVAL_FRAMES != 0:
		return

	for i in range(_collision_entities.size() - 1, -1, -1):
		var entity = _collision_entities[i]
		if not _is_entity_active(entity):
			_remove_collision_at(i)
			continue
		if entity.has_method("_manager_collision"):
			entity._manager_collision()
		else:
			_remove_collision_at(i)

## Registra entidade ativa no array rastreado (chamado no on_pool_activate / activate_at)
func register_active_damageable(entity: Node) -> void:
	if not is_instance_valid(entity):
		return
	if not _active_damageable_indices.has(entity):
		_active_damageable_indices[entity] = _active_damageable.size()
		_active_damageable.append(entity)
	_update_entity_grid_cell(entity)

## Remove entidade do array rastreado (chamado no on_pool_deactivate / _recycle)
func unregister_active_damageable(entity: Node) -> void:
	_remove_entity_from_grid(entity)
	_remove_active_damageable(entity)

func get_combat_time_text() -> String:
	var seconds := floori(combat_seconds)
	return "%d:%02d" % [floori(seconds / 60.0), seconds % 60]

func _process(delta: float) -> void:
	if current_state == GameState.PLAYING:
		combat_seconds += delta

func _get_entity_cell(entity: Node) -> Vector2i:
	var pos = entity.global_position
	var px = pos.x
	var pz = pos.y if entity is Node2D else pos.z
	return Vector2i(floor(px / cell_size), floor(pz / cell_size))

func _update_entity_grid_cell(entity: Node) -> void:
	if not is_instance_valid(entity):
		return

	var new_cell = _get_entity_cell(entity)
	if _entity_cells.has(entity):
		var old_cell: Vector2i = _entity_cells[entity]
		if old_cell == new_cell:
			return

		if spatial_grid.has(old_cell):
			var old_members: Array = spatial_grid[old_cell]
			old_members.erase(entity)
			if old_members.is_empty():
				spatial_grid.erase(old_cell)

	if not spatial_grid.has(new_cell):
		spatial_grid[new_cell] = []
	spatial_grid[new_cell].append(entity)
	_entity_cells[entity] = new_cell

func _remove_entity_from_grid(entity: Node) -> void:
	if not _entity_cells.has(entity):
		return

	var cell: Vector2i = _entity_cells[entity]
	if spatial_grid.has(cell):
		var members: Array = spatial_grid[cell]
		members.erase(entity)
		if members.is_empty():
			spatial_grid.erase(cell)
	_entity_cells.erase(entity)

func get_nearby_entities(pos_3d: Vector3, query_radius: float = -1.0) -> Array:
	var center_cell = Vector2i(floor(pos_3d.x / cell_size), floor(pos_3d.z / cell_size))
	var effective_radius = cell_size if query_radius < 0.0 else maxf(query_radius, 0.0)
	var cell_radius = max(1, int(ceil(effective_radius / cell_size)))
	# Reutiliza buffer pré-alocado — zero alocação por chamada
	_nearby_buffer.clear()
	for dx in range(-cell_radius, cell_radius + 1):
		for dz in range(-cell_radius, cell_radius + 1):
			var cell = center_cell + Vector2i(dx, dz)
			if spatial_grid.has(cell):
				_nearby_buffer.append_array(spatial_grid[cell])
	return _nearby_buffer

func _physics_process(_delta: float) -> void:
	# Preparation, pause, and end-session states hold all pooled movement.
	# Upgrade/transition states may still have active pooled entities.
	if current_state == GameState.PAUSED or current_state == GameState.PREPARATION or current_state == GameState.END_SESSION:
		return
	_update_movement(_delta)
	_update_collisions()
