extends Node

const ASTEROID_SCRIPT = preload("res://src/entities/instances/asteroid_instance.gd")
const FIRST_LEVEL_PATH := "res://src/resources/levels/FirstLevelConfig.tres"

# Preserve the real wave scheduler and point selection without building the 3D world.
class WaveCounter extends Spawner:
	var capacity := BaseMasterPool.new()

	func _get_actor_pool() -> BaseMasterPool:
		return capacity

	func _spawn_actor_at_point(_kind: String, _point: Node2D) -> bool:
		return true

var _failures: int = 0

func _ready() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	GameManager.progress_save_path = "user://level_progression_test.json"
	GameManager.completed_levels.clear()
	GameManager.highest_unlocked_level = 1
	GameManager.starting_barriers = 4
	GameManager.starting_blasters = 4
	UpgradeManager.purchased_levels.clear()
	_test_asteroid_health_range()
	_test_level_selector_discovery()
	_test_campaign_pulses()
	_test_sequential_level_unlock()
	_test_progress_save()
	if _failures == 0:
		print("Level progression tests passed.")
	else:
		push_error("Level progression tests failed: %d" % _failures)
	get_tree().quit(_failures)

func _test_asteroid_health_range() -> void:
	var asteroid: AsteroidInstance = ASTEROID_SCRIPT.new()
	for config in LevelConfig.get_campaign_levels():
		var seen := {}
		seed(33)
		for _sample in range(100):
			asteroid.set_asteroid_type("small", config.enemy_hp_range, config.swarm_variants)
			match asteroid.larva_variant:
				AsteroidInstance.Larva.LIGHT:
					_expect(asteroid.hp == config.enemy_hp_range.x and not asteroid._can_burst, "Light larvae use minimum HP.")
				AsteroidInstance.Larva.VOLATILE:
					_expect(asteroid.hp > config.enemy_hp_range.x and asteroid.hp < config.enemy_hp_range.y and asteroid._can_burst, "Amber larvae occupy the middle HP band.")
				AsteroidInstance.Larva.HEAVY:
					_expect(asteroid.hp == config.enemy_hp_range.y and not asteroid._can_burst, "Heavy larvae use maximum HP.")
			seen[int(asteroid.max_hp)] = true
			_expect(is_equal_approx(asteroid.hp, asteroid.max_hp), "Asteroid HP must reset on every spawn.")
		_expect(seen.size() == config.enemy_hp_range.y - config.enemy_hp_range.x + 1 and seen.has(config.enemy_hp_range.x) and seen.has(config.enemy_hp_range.y), "All configured enemy HP values must occur.")
	asteroid.set_asteroid_type("small", Vector2i(1, 1))
	_expect(asteroid.hp == 1.0 and asteroid.radius == 24.0 and not asteroid._can_burst, "Pooled actors must reset to their normal profile.")
	asteroid.free()

func _test_campaign_pulses() -> void:
	var counter := WaveCounter.new()
	add_child(counter)
	counter.spawn_points.clear()
	for index in 50:
		var point := Node2D.new()
		point.position = Vector2.from_angle(TAU * index / 50.0) * 1500.0
		counter.add_child(point)
		counter.spawn_points.append(point)
	for config in LevelConfig.get_campaign_levels():
		counter.set_level_config(config)
		counter.capacity.active_count = counter.capacity.pool_size
		counter._start_configured_level()
		_expect(counter.get_spawned_actor_count() == 0, "A saturated pool must delay the pulse.")
		counter.capacity.active_count = 0
		counter._process_wave()
		_expect(counter.get_spawned_actor_count() > 0, "The first pulse must retry when space is available.")
		var window := config.get_wave_spawn_duration()
		for tick in range(1, ceili(window * 10.0) + 2):
			if counter.is_level_spawn_complete():
				break
			counter._spawn_timer = tick / 10.0
			counter._process_wave()
			if counter._spawn_timer < window:
				_expect(not counter.is_level_spawn_complete(), "The final pulse must wait until the cleanup boundary.")
		_expect(counter.get_spawned_actor_count() == config.total_enemies, "Pulse count for level %d" % config.level_number)
	counter.capacity.free()
	counter.free()

func _test_sequential_level_unlock() -> void:
	var config := load(FIRST_LEVEL_PATH) as LevelConfig
	var planet := PlayerPlanet.new()
	planet.name = "PlayerPlanet"
	add_child(planet)
	GameManager.select_level(config)
	GameManager.change_state(GameManager.GameState.PLAYING, false)
	planet.hp -= 1.0
	GameManager.register_eliminated_threat()
	_expect(not GameManager.is_level_unlocked(2), "A kill before the end of the wave must not unlock Level 2.")
	GameManager.add_credits(5)
	GameManager.end_round(true)
	_expect(GameManager.is_current_level_complete(), "A living planet must win when the wave ends.")
	_expect(not GameManager.current_level_perfect, "Survival with damage cannot grant a perfect defense.")
	_expect(GameManager.is_level_unlocked(2), "Surviving Level 1 must unlock Level 2.")
	_expect(GameManager.earned_victory_bonus == 1, "A win must grant a 20% bonus on combat credits.")
	GameManager.select_level(config)
	GameManager.change_state(GameManager.GameState.PLAYING, false)
	var previous_bank := GameManager.lifetime_credits
	GameManager.add_credits(7)
	planet.hp = 0.0
	GameManager.end_round(true)
	_expect(not GameManager.is_current_level_complete(), "A destroyed planet cannot win.")
	_expect(GameManager.lifetime_credits == previous_bank + 7.0, "Defeat banks only combat credits.")
	planet.hp = planet.max_hp
	for level in LevelConfig.get_campaign_levels():
		_expect(GameManager.is_level_unlocked(level.level_number), "Each win unlocks the next mission.")
		GameManager.select_level(level)
		GameManager.change_state(GameManager.GameState.PLAYING, false)
		GameManager.register_eliminated_threat(level.total_enemies)
		GameManager.end_round(true)
		_expect(GameManager.current_level_perfect, "A full clear with no damage is perfect.")
	_expect(GameManager.is_level_completed(10) and not GameManager.is_level_unlocked(11), "Campaign ends at mission 10.")

func _test_progress_save() -> void:
	GameManager.lifetime_credits = 27.0
	UpgradeManager.purchased_levels["DA_ClickDamage_T0"] = 1
	GameManager.save_game()
	GameManager.lifetime_credits = 28.0
	GameManager.save_game()
	GameManager.lifetime_credits = 0.0
	GameManager.completed_levels.clear()
	GameManager.highest_unlocked_level = 1
	GameManager.starting_barriers = 0
	GameManager.starting_blasters = 0
	UpgradeManager.purchased_levels["DA_ClickDamage_T0"] = 0
	GameManager.load_game()
	_expect(GameManager.lifetime_credits == 28.0, "Latest bank balance must survive replacing the save.")
	_expect(GameManager.is_level_unlocked(2), "Completed missions must survive a reload.")
	_expect(GameManager.starting_barriers == 4 and GameManager.starting_blasters == 4, "The starting defenses must survive a reload.")
	_expect(UpgradeManager.get_upgrade_level("DA_ClickDamage_T0") == 1, "Purchased ranks must survive a reload.")

func _test_level_selector_discovery() -> void:
	var selector := SkillTree.new()
	var configs: Array[LevelConfig] = selector._load_level_configs()
	var visible_level_numbers: Array[int] = []
	var counts := [200, 500, 800, 1300, 1800, 2500, 3200, 4100, 5000, 6100]
	var rewards: Array[int] = [200, 300, 400, 500, 600, 750, 900, 1050, 1200, 1500]
	var durations := [60, 75, 90, 105, 120, 135, 150, 165, 180, 180]
	var budget := 0
	_expect(configs.size() == 10, "All ten missions must be visible.")
	for config in configs:
		var index := visible_level_numbers.size()
		visible_level_numbers.append(config.level_number)
		_expect(config.level_number == index + 1, "Missions must be in order.")
		if index >= counts.size():
			continue
		_expect(config.total_enemies == counts[index], "Enemy count for level %d" % config.level_number)
		_expect(config.wave_duration_seconds == durations[index], "Timed wave for level %d" % config.level_number)
		_expect(config.get_wave_spawn_duration() > 0.0 and config.wave_cleanup_seconds > 0, "Allow time to clear the last pulse.")
		_expect(config.use_player_inventory and config.grid_combat_enabled and not config.use_mass_enemies, "Use the campaign grid and scheduled spawner.")
		var expected_hp := Vector2i(1, 3) if index == 0 else Vector2i(index + 2, index + 5)
		_expect(config.swarm_variants and config.enemy_hp_range == expected_hp, "Larva HP bands for level %d" % config.level_number)
		var full_clear := config.get_wave_credits(config.total_enemies)
		_expect(full_clear == rewards[index], "Full credit budget for level %d" % config.level_number)
		_expect(config.get_wave_credits(0) == 0, "No credit before the first elimination.")
		_expect(config.get_wave_credits(config.total_enemies >> 1) * 2 == full_clear, "Half a wave must pay half the budget.")
		_expect(config.get_wave_credits(config.total_enemies + 1) == full_clear, "Combat credits cannot exceed the budget.")
		budget += full_clear + roundi(full_clear * config.victory_bonus_rate)
		if config.level_number == 9:
			_expect(budget == 7080, "Perfect runs provide 7080 credits before the finale.")
	_expect(budget == 8880, "Campaign first-clear maximum must be 8880.")
	_expect(visible_level_numbers.has(1), "The level selector must discover Level 1.")
	_expect(visible_level_numbers.has(2), "The level selector must discover Level 2.")
	_expect(not visible_level_numbers.has(0), "Hidden test levels must stay out of the selector.")
	selector.free()

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	push_error(message)
