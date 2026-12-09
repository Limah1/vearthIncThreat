extends Node

const ASTEROID_SCRIPT = preload("res://src/entities/instances/asteroid_instance.gd")
const FIRST_LEVEL_PATH := "res://src/resources/levels/FirstLevelConfig.tres"

var _failures: int = 0

func _ready() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	_test_asteroid_health_range()
	_test_level_selector_discovery()
	_test_sequential_level_unlock()
	_test_progress_save()
	if _failures == 0:
		print("Level progression tests passed.")
	else:
		push_error("Level progression tests failed: %d" % _failures)
	get_tree().quit(_failures)

func _test_asteroid_health_range() -> void:
	var asteroid: AsteroidInstance = ASTEROID_SCRIPT.new()
	for level_path: String in [FIRST_LEVEL_PATH, "res://src/resources/levels/SecondtLevelConfig.tres"]:
		var config := load(level_path) as LevelConfig
		var seen := {}
		seed(33)
		for _sample in range(100):
			asteroid.set_asteroid_type("small", config.enemy_hp_range)
			seen[int(asteroid.max_hp)] = true
			_expect(is_equal_approx(asteroid.hp, asteroid.max_hp), "Asteroid HP must reset on every spawn.")
		_expect(seen.size() == config.enemy_hp_range.y and seen.has(1) and seen.has(config.enemy_hp_range.y), "All configured enemy HP values must occur.")
	asteroid.free()

func _test_sequential_level_unlock() -> void:
	var config := load(FIRST_LEVEL_PATH) as LevelConfig
	var planet := PlayerPlanet.new()
	planet.name = "PlayerPlanet"
	add_child(planet)
	GameManager.select_level(config)
	GameManager.change_state(GameManager.GameState.PLAYING, false)
	GameManager.register_eliminated_threat()
	_expect(not GameManager.is_level_unlocked(2), "A kill before the end of the wave must not unlock Level 2.")
	GameManager.add_credits(5)
	GameManager.end_round(true)
	_expect(GameManager.is_current_level_complete(), "A living planet must win when the wave ends.")
	_expect(GameManager.is_level_unlocked(2), "Surviving Level 1 must unlock Level 2.")
	_expect(GameManager.earned_victory_bonus == 1, "A win must grant a 20% bonus on combat credits.")
	GameManager.select_level(config)
	GameManager.change_state(GameManager.GameState.PLAYING, false)
	planet.hp = 0.0
	GameManager.end_round(true)
	_expect(not GameManager.is_current_level_complete(), "A destroyed planet cannot win.")

func _test_progress_save() -> void:
	GameManager.progress_save_path = "user://level_progression_test.json"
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
	for config in configs:
		visible_level_numbers.append(config.level_number)
	_expect(visible_level_numbers.has(1), "The level selector must discover Level 1.")
	_expect(visible_level_numbers.has(2), "The level selector must discover Level 2.")
	_expect(not visible_level_numbers.has(0), "Hidden test levels must stay out of the selector.")
	selector.free()

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	push_error(message)
