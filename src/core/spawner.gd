# res://src/core/spawner.gd
extends Node
class_name Spawner

const DEFAULT_LEVEL_CONFIG_PATH: String = "res://src/resources/levels/FirstLevelConfig.tres"
const SPAWN_INTERVAL_SECONDS: float = 1.0
# Normalized time and cumulative share of the wave. The quiet section
# between 40% and 50% lets the player recover before the final surge.
const WAVE_CURVE := [
	Vector2(0.0, 0.0), Vector2(0.2, 0.12), Vector2(0.4, 0.37),
	Vector2(0.5, 0.41), Vector2(0.75, 0.66), Vector2(0.9, 0.90), Vector2(1.0, 1.0)
]

@export var level_config: LevelConfig
@export var start_blocked: bool = false

var _level_started: bool = false
var _level_spawned_count: int = 0
var _spawn_timer: float = 0.0
var _spawning_batches: bool = false
var _spawn_batch_size: int = 0
var _spawn_rounds_total: int = 0
var _spawn_rounds_completed: int = 0

# All scene-authored spawn positions share one pool. Actor type no longer
# restricts which point can be selected.
var spawn_points: Array[Node2D] = []

# Cached pooled actor masters.
var _garbage_master: SpaceGarbageMaster = null
var _enemy_master: Node = null
var _asteroid_master: Node = null
var mass_runtime: MassEnemyRuntime

func _ready() -> void:
	add_to_group("spawner")
	GameManager.state_changed.connect(_on_state_changed)
	if not level_config:
		var default_resource: Resource = load(DEFAULT_LEVEL_CONFIG_PATH)
		if default_resource is LevelConfig:
			level_config = default_resource as LevelConfig
	var selected_config = GameManager.get_selected_level_config()
	if selected_config:
		level_config = selected_config

	_gather_tagged_spawner_points()
	_ensure_fallback_spawners()
	_cache_masters()

func _process(delta: float) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
	if not _spawning_batches and _level_started and not level_config.use_mass_enemies:
		if is_level_spawn_complete() and not _has_active_threats():
			GameManager.end_round(true)
	if not _spawning_batches:
		return

	_spawn_timer += delta
	if level_config.wave_duration_seconds > 0.0:
		_process_wave()
		return
	if _spawn_timer < SPAWN_INTERVAL_SECONDS:
		return

	_spawn_timer = 0.0
	_spawn_batch()

func _get_actor_pool() -> BaseMasterPool:
	match level_config.actor_type:
		"enemy":
			return _enemy_master as BaseMasterPool
		"garbage":
			return _garbage_master
		_:
			return _asteroid_master as BaseMasterPool

func _has_active_threats() -> bool:
	var master := _get_actor_pool()
	return is_instance_valid(master) and master.active_count > 0

func _cache_masters() -> void:
	if not _garbage_master:
		_garbage_master = get_tree().get_first_node_in_group("garbage_master") as SpaceGarbageMaster
	if not _enemy_master:
		_enemy_master = get_tree().get_first_node_in_group("enemy_master")
	if not _asteroid_master:
		_asteroid_master = get_tree().get_first_node_in_group("asteroid_master")

func _gather_tagged_spawner_points() -> void:
	spawn_points.clear()
	var seen: Dictionary = {}
	for group_name in ["spawn_point", "asteroid_spawner", "enemy_spawner"]:
		for node in get_tree().get_nodes_in_group(group_name):
			if node is Node2D and not seen.has(node):
				seen[node] = true
				spawn_points.append(node)

## Keep safe fallback points for scenes without tagged points.
func _ensure_fallback_spawners() -> void:
	if not spawn_points.is_empty():
		return
	for child in get_children():
		if child is Node2D and child.name.begins_with("FallbackSpawnPoint_"):
			spawn_points.append(child)
	if not spawn_points.is_empty():
		return

	for i in range(4):
		var angle: float = i * (TAU / 4.0) + (PI / 4.0)
		var point: Node2D = Node2D.new()
		point.global_position = Vector2.from_angle(angle) * 500.0
		point.name = "FallbackSpawnPoint_" + str(i)
		add_child(point)
		spawn_points.append(point)

func start_spawning() -> void:
	if start_blocked:
		return
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
	if not level_config:
		push_warning("Spawner has no LevelConfig assigned; nothing will spawn.")
		return
	if _level_started:
		return

	# Re-scan after all PathFollow2D nodes have entered the tree. This keeps
	# scene-authored spawn points working even when their groups are added
	# from SpawnPath._ready().
	_gather_tagged_spawner_points()
	_ensure_fallback_spawners()
	_cache_masters()
	_start_configured_level()

## Apply selected resource without spawning yet. Main uses this before camera transitions.
func set_level_config(config: LevelConfig) -> void:
	if not config:
		return
	level_config = config
	_level_started = false
	_level_spawned_count = 0
	_spawn_timer = 0.0
	_spawning_batches = false
	_spawn_batch_size = 0
	_spawn_rounds_total = 0
	_spawn_rounds_completed = 0
	if is_instance_valid(mass_runtime):
		if config.use_mass_enemies:
			mass_runtime.configure(config)
		else:
			mass_runtime.free()
			mass_runtime = null

## Select resource and start it.
func start_level(config: LevelConfig = null) -> void:
	if config:
		set_level_config(config)
	start_spawning()

func set_start_blocked(blocked: bool) -> void:
	start_blocked = blocked
	if blocked:
		_spawning_batches = false
		if is_instance_valid(mass_runtime):
			mass_runtime.spawner.stop_spawning()
	elif is_instance_valid(mass_runtime):
		mass_runtime.spawner.resume_spawning()

func _start_configured_level() -> void:
	if level_config != null and level_config.use_mass_enemies:
		if not is_instance_valid(mass_runtime):
			mass_runtime = MassEnemyRuntime.new()
			mass_runtime.name = "MassEnemyRuntime"
			mass_runtime.level_config = level_config
			add_child(mass_runtime)
		_level_started = mass_runtime.begin(spawn_points)
		_spawning_batches = false
		return
	_level_started = true
	_level_spawned_count = 0
	_spawn_timer = 0.0
	_spawning_batches = false
	_spawn_rounds_completed = 0
	if not level_config:
		return

	var total: int = level_config.get_total_configured_enemies()
	if total <= 0:
		return
	if spawn_points.is_empty():
		push_warning("Spawner has no spawn points.")
		return

	_cache_masters()
	if level_config.wave_duration_seconds > 0.0:
		# First pulse at t=0. The last is exactly at the cleanup boundary.
		var window := level_config.get_wave_spawn_duration()
		_spawn_rounds_total = 1 + ceili(window / maxf(level_config.spawn_interval_seconds, 0.01))
		_spawning_batches = true
		_process_wave()
		return
	_spawn_batch_size = spawn_points.size()
	# Example: 500 actors / 50 points = 10 planned rounds.
	_spawn_rounds_total = int(ceil(float(total) / float(_spawn_batch_size)))
	_spawn_batch()
	_spawning_batches = _level_spawned_count < total

func _process_wave() -> void:
	var due := level_config.get_wave_spawn_duration() * _spawn_rounds_completed / maxi(1, _spawn_rounds_total - 1)
	if _spawn_timer < due:
		return
	var total := level_config.get_total_configured_enemies()
	var progress := float(_spawn_rounds_completed + 1) / _spawn_rounds_total
	var target := roundi(total * _wave_share(progress))
	var pending := target - _level_spawned_count
	if pending > 0:
		# BaseMasterPool normally reclaims a live actor on overflow. Wait for
		# free slots and retry this same cumulative target on the next frame.
		var pool := _get_actor_pool()
		if not is_instance_valid(pool) or pool.active_count >= pool.pool_size:
			return
		var points := _wave_points(due, progress, pending)
		var count := mini(pending, mini(points.size(), pool.pool_size - pool.active_count))
		for i in range(count):
			if _spawn_actor_at_point(level_config.actor_type, points[i]):
				_level_spawned_count += 1
	if _level_spawned_count >= target:
		_spawn_rounds_completed += 1
	_spawning_batches = _level_spawned_count < total

func _wave_share(progress: float) -> float:
	for i in range(1, WAVE_CURVE.size()):
		var end_point: Vector2 = WAVE_CURVE[i]
		if progress <= end_point.x:
			var start_point: Vector2 = WAVE_CURVE[i - 1]
			return remap(progress, start_point.x, end_point.x, start_point.y, end_point.y)
	return 1.0

func _wave_points(seconds: float, progress: float, pending: int) -> Array[Node2D]:
	# One or more equally spaced sectors around the planet. Advance their
	# heading over time without relying on the scene's child ordering.
	var heading := floorf(seconds / 6.0) * PI / 2.0
	var fronts := 1
	var coverage := 1.0
	match level_config.wave_pattern:
		LevelConfig.WavePattern.DIRECTIONAL:
			coverage = 0.35
		LevelConfig.WavePattern.SWARM:
			coverage = 0.14
			heading = floorf(seconds / 4.0) * TAU / 5.0
		LevelConfig.WavePattern.ALTERNATING:
			coverage = 0.25
			heading += PI * (_spawn_rounds_completed % 2)
		LevelConfig.WavePattern.CROSS_FIRE:
			fronts = 2
			coverage = 0.4
		LevelConfig.WavePattern.SIEGE:
			fronts = 3
			coverage = 0.5 if progress < 0.9 else 1.0
			heading = seconds * 0.08

	var points: Array[Node2D] = []
	# Widen crowded sectors instead of stacking enemies on one position.
	coverage = maxf(coverage, float(pending + fronts) / spawn_points.size())
	var sector := TAU / fronts
	for point in spawn_points:
		var angle := wrapf(point.global_position.angle() - heading, -sector * 0.5, sector * 0.5)
		if absf(angle) <= sector * coverage * 0.5:
			points.append(point)
	if points.is_empty():
		points.assign(spawn_points)
	points.shuffle()
	return points

func is_level_spawn_complete() -> bool:
	if is_instance_valid(mass_runtime) and level_config.use_mass_enemies:
		return mass_runtime.spawner.is_spawn_complete()
	return level_config != null and _level_started and _level_spawned_count >= level_config.get_total_configured_enemies()

func get_spawned_actor_count() -> int:
	if is_instance_valid(mass_runtime) and level_config.use_mass_enemies:
		return mass_runtime.spawner.spawned_enemy_count
	return _level_spawned_count

func get_spawn_total() -> int:
	return level_config.get_total_configured_enemies() if level_config else 0

func _spawn_batch() -> void:
	if not level_config or spawn_points.is_empty():
		_spawning_batches = false
		return

	var total: int = level_config.get_total_configured_enemies()
	var remaining: int = total - _level_spawned_count
	if remaining <= 0:
		_spawning_batches = false
		return

	# One round visits each point once, in a new random order. The final round
	# only uses the number of points still needed.
	var round_points: Array = spawn_points.duplicate()
	round_points.shuffle()
	var batch_size: int = mini(round_points.size(), remaining)
	for i in range(batch_size):
		var spawn_point: Node2D = round_points[i] as Node2D
		if _spawn_actor_at_point(level_config.actor_type, spawn_point):
			_level_spawned_count += 1

	_spawn_rounds_completed += 1
	if _level_spawned_count >= total:
		_spawning_batches = false

func _spawn_actor(actor_type: String) -> bool:
	if spawn_points.is_empty():
		return false
	return _spawn_actor_at_point(actor_type, spawn_points.pick_random() as Node2D)

func _spawn_actor_at_point(actor_type: String, spawn_point: Node2D) -> bool:
	if not is_instance_valid(spawn_point):
		return false

	_cache_masters()
	match actor_type:
		"small_asteroid":
			return _spawn_asteroid(spawn_point, "small")
		"medium_asteroid":
			return _spawn_asteroid(spawn_point, "medium")
		"large_asteroid":
			return _spawn_asteroid(spawn_point, "large")
		"enemy":
			if not _enemy_master:
				return false
			var spawn_pos_3d: Vector3 = Vector3(spawn_point.global_position.x, 0.0, spawn_point.global_position.y)
			return is_instance_valid(_enemy_master.spawn_enemy(spawn_pos_3d))
		"garbage":
			if not _garbage_master:
				return false
			return is_instance_valid(_garbage_master.spawn_garbage(spawn_point.global_position))
	return false

func _get_spawn_points(_actor_type: String) -> Array:
	return spawn_points

func _spawn_asteroid(spawn_point: Node2D, asteroid_type: String) -> bool:
	if not _asteroid_master:
		return false

	var dir_2d: Vector2 = (Vector2.ZERO - spawn_point.global_position).normalized()
	var dir_3d: Vector3 = Vector3(dir_2d.x, 0.0, dir_2d.y)
	var spawn_pos_3d: Vector3 = Vector3(spawn_point.global_position.x, 0.0, spawn_point.global_position.y)
	return is_instance_valid(_asteroid_master.spawn_asteroid(
		spawn_pos_3d, dir_3d, asteroid_type, level_config.enemy_hp_range, level_config.swarm_variants
	))

func _on_state_changed(new_state: GameManager.GameState) -> void:
	if not start_blocked and new_state == GameManager.GameState.PLAYING and not _level_started:
		start_level(level_config)
