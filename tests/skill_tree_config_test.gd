extends Node

const CONFIG_PATH := "res://src/resources/skill_trees/MainSkillTreeConfig.tres"
const SKILL_TREE_SCENE := preload("res://src/ui/skill_tree.tscn")
const DEFENSE_BLASTER_SCENE := preload("res://src/entities/defense_blaster.tscn")

var _failures: int = 0

func _ready() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	GameManager.progress_save_path = "user://skill_tree_config_test.json"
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
	_expect(config.nodes.size() == 19, "The campaign tree must contain nineteen upgrades.")
	GameManager.completed_levels.clear()
	UpgradeManager.purchased_levels.clear()
	UpgradeManager.load_all_upgrades()
	var root_id := "DA_ClickDamage_T0"
	var total_cost := 0.0
	var ranks := 0
	for node: SkillTreeNodeData in config.nodes:
		var upgrade := node.upgrade
		var starts_visible := upgrade.upgrade_id == root_id
		_expect(node.prerequisites.is_empty() == starts_visible, "%s root status" % upgrade.upgrade_id)
		_expect(UpgradeManager.is_upgrade_visible(upgrade) == starts_visible, "%s initial visibility" % upgrade.upgrade_id)
		_expect(UpgradeManager.can_unlock_upgrade(upgrade) == starts_visible, "%s initial availability" % upgrade.upgrade_id)
		ranks += upgrade.max_level
		for rank in upgrade.max_level:
			total_cost += upgrade.get_cost(rank)
	_expect(ranks == 37 and is_equal_approx(total_cost, 14149.0), "The 37 campaign ranks must cost 14149 credits.")

	_test_upgrade(config, "DA_DefenseBlasterDamage_T0", [80, 380, 1100])
	_test_upgrade(config, "DA_TurrentRange_T0", [120, 380])
	_test_upgrade(config, "DA_DefenseBlasterAttackSpeed_T0", [120, 300, 650])
	_test_upgrade(config, "DA_PlanetHP_T0", [70, 180, 400])
	_test_upgrade(config, "DA_BarrierQTD_T0", [100, 220, 420])
	_test_upgrade(config, "DA_TurretAmmount_T0", [150, 350, 750])
	_test_upgrade(config, "DA_RotBarrier_T0", [850])
	_test_upgrade(config, "DA_AllyShipsQtd_T0", [1200])
	_test_upgrade(config, "DA_ClickDamage_T0", [90, 280, 650])
	_test_upgrade(config, "DA_ClickRadius_T0", [90, 200, 400])
	_test_upgrade(config, "DA_ClickSpeed_T0", [100, 250])
	_test_upgrade(config, "DA_UnlockLaserTurret_T0", [650])
	_test_upgrade(config, "DA_LaserCooldownReduction_T0", [400, 800])
	_test_upgrade(config, "DA_UnlockTurretMiner_T0", [600])
	_test_upgrade(config, "DA_MinerRadius_T0", [300, 650])
	UpgradeManager.purchased_levels.clear()
	GameManager.completed_levels.clear()

func _test_upgrade(config: SkillTreeConfig, id: String, prices: Array[int]) -> void:
	var node := config.find_node_by_id(id)
	_expect(is_instance_valid(node), "%s must exist in the tree." % id)
	if not is_instance_valid(node):
		return
	var upgrade := node.upgrade
	_expect(upgrade.max_level == prices.size(), "%s rank count" % id)
	GameManager.completed_levels.clear()
	UpgradeManager.purchased_levels.clear()
	if not upgrade.default_unlocked:
		_expect(not UpgradeManager.can_unlock_upgrade(upgrade), "%s requires its parent." % id)
	for parent in node.prerequisites:
		UpgradeManager.purchased_levels[parent.upgrade_id] = 1
	for index in prices.size():
		_expect(is_equal_approx(upgrade.get_cost(index), float(prices[index])), "%s price %d" % [id, index])
		_expect(UpgradeManager.can_unlock_upgrade(upgrade), "%s rank %d must unlock without completing a mission." % [id, index + 1])
		UpgradeManager.purchased_levels[id] = index + 1
	_expect(not UpgradeManager.can_unlock_upgrade(upgrade), "%s must stop at max rank." % id)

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
	var attack_speed := "DA_DefenseBlasterAttackSpeed_T0"
	var turret_range := config.find_node_by_id("DA_TurrentRange_T0")
	var blaster_damage := config.find_node_by_id("DA_DefenseBlasterDamage_T0")
	_expect(config.find_node_by_id(attack_speed) != null, "Attack Speed must be available in the campaign tree.")
	_expect(UpgradeManager.upgrades_by_id.has(attack_speed), "Attack Speed must remain readable from existing saves.")
	if not is_instance_valid(turret_range) or not is_instance_valid(blaster_damage):
		return
	UpgradeManager.purchased_levels[attack_speed] = 3
	UpgradeManager.purchased_levels[blaster_damage.upgrade.upgrade_id] = 3
	UpgradeManager.purchased_levels[turret_range.upgrade.upgrade_id] = 2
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
	_expect(
		is_equal_approx(blaster.effective_attack_range, blaster.turret_config.attack_range * 1.30),
		"Two Turret Range ranks must add 30% of the base range."
	)
	var upgraded_target := blaster.global_position + Vector3(0.0, 0.0, blaster.turret_config.attack_range * 1.25)
	_expect(blaster.is_world_position_in_action_cone(upgraded_target), "The action cone must include the extra range.")
	blaster.queue_free()

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	push_error(message)
