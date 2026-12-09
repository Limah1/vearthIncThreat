extends Node

const CONFIG_PATH := "res://src/resources/skill_trees/MainSkillTreeConfig.tres"
const SKILL_TREE_SCENE := preload("res://src/ui/skill_tree.tscn")
const DEFENSE_BLASTER_SCENE := preload("res://src/entities/defense_blaster.tscn")

var _failures: int = 0

func _ready() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var config := load(CONFIG_PATH) as SkillTreeConfig
	_expect(is_instance_valid(config), "Main SkillTreeConfig must load.")
	if is_instance_valid(config):
		_test_config(config)
		await _test_runtime_generation(config)
		await _test_defense_blaster_upgrades(config)
	if _failures == 0:
		print("Skill tree config tests passed.")
	else:
		push_error("Skill tree config tests failed: %d" % _failures)
	get_tree().quit(_failures)

func _test_config(config: SkillTreeConfig) -> void:
	var validation_errors := config.validate_tree()
	_expect(validation_errors.is_empty(), "The campaign skill tree must validate: %s" % validation_errors)
	_expect(config.nodes.size() == 15, "The campaign tree must contain fifteen upgrades.")
	UpgradeManager.purchased_levels.clear()
	UpgradeManager.load_all_upgrades()
	var total_cost := 0.0
	var ranks := 0
	for node: SkillTreeNodeData in config.nodes:
		var upgrade := node.upgrade
		var starts_visible := upgrade.upgrade_id == "DA_DefenseBlasterDamage"
		_expect(UpgradeManager.is_upgrade_visible(upgrade) == starts_visible, "%s has unexpected initial visibility." % upgrade.upgrade_id)
		_expect(node.prerequisites.is_empty(), "%s must have no prerequisite in the current layout." % upgrade.upgrade_id)
		ranks += upgrade.max_level
		for rank in upgrade.max_level:
			total_cost += upgrade.get_cost(rank)
	_expect(ranks == 33 and is_equal_approx(total_cost, 6300.0), "The campaign budget must cover 33 ranks at 6300 credits.")

	_test_upgrade(config, "DA_ClickSpeed_T0", [90.0, 150.0, 220.0])
	_test_upgrade(config, "DA_ClickRadius_T0", [90.0, 140.0, 190.0])
	_test_upgrade(config, "DA_DefenseBlasterDamage", [130.0, 320.0, 550.0])
	_test_upgrade(config, "DA_LaserCooldownReduction", [85.0, 135.0, 190.0])
	_test_upgrade(config, "DA_LaserDamage", [150.0])
	_test_upgrade(config, "DA_MinerRadius", [120.0, 150.0])
	_test_upgrade(config, "DA_PlanetHP_T1", [180.0, 270.0])
	_test_upgrade(config, "DA_UnlockDebrie_T0", [210.0])
	_test_upgrade(config, "DebrisAmount", [120.0, 180.0])
	_test_upgrade(config, "DebrisPiercing", [130.0, 220.0])

func _test_upgrade(config: SkillTreeConfig, id: String, prices: Array[float]) -> void:
	var node := config.find_node_by_id(id)
	_expect(is_instance_valid(node), "%s must exist in the tree." % id)
	if not is_instance_valid(node):
		return
	_expect_rank_costs(node.upgrade, prices)

func _expect_rank_costs(upgrade: UpgradeData, prices: Array[float]) -> void:
	_expect(upgrade.max_level == prices.size(), "%s must have %d ranks." % [upgrade.upgrade_name, prices.size()])
	for index in range(prices.size()):
		_expect(is_equal_approx(upgrade.get_cost(index), prices[index]), "%s rank %d must cost $%d." % [upgrade.upgrade_name, index + 1, prices[index]])

func _test_runtime_generation(config: SkillTreeConfig) -> void:
	var tree := SKILL_TREE_SCENE.instantiate() as SkillTree
	add_child(tree)
	await get_tree().process_frame
	var generated_slots: Array[UpgradeSlotUI] = []
	for slot in tree._find_slots_recursive(tree.grid_container):
		generated_slots.append(slot)
	_expect(
		generated_slots.size() == config.nodes.size(),
		"Runtime SkillTree must generate exactly one slot per config node."
	)
	tree.queue_free()

func _test_defense_blaster_upgrades(config: SkillTreeConfig) -> void:
	var attack_speed := config.find_node_by_id("DA_DefenseBlasterAttackSpeed")
	var blaster_damage := config.find_node_by_id("DA_DefenseBlasterDamage")
	if not is_instance_valid(attack_speed) or not is_instance_valid(blaster_damage):
		return
	UpgradeManager.purchased_levels[attack_speed.upgrade.upgrade_id] = 3
	UpgradeManager.purchased_levels[blaster_damage.upgrade.upgrade_id] = 3
	var blaster := DEFENSE_BLASTER_SCENE.instantiate() as DefenseBlaster
	add_child(blaster)
	await get_tree().process_frame
	_expect(
		is_equal_approx(blaster.effective_damage, blaster.turret_config.damage + 3.0),
		"Three Turret Damage ranks must add 3 to base blaster damage."
	)
	_expect(
		is_equal_approx(blaster.effective_fire_rate, blaster.turret_config.fire_rate * pow(1.1, 3)),
		"Three Attack Speed ranks must multiply fire rate by 1.1 three times."
	)
	blaster.queue_free()

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	push_error(message)
