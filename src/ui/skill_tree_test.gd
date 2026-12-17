extends Control

const TEST_CREDITS := 2500.0

@onready var skill_tree: SkillTree = $SkillTree

func _ready() -> void:
	GameManager.progress_save_path = "user://skill_tree_test.json"
	GameManager.lifetime_credits = TEST_CREDITS
	var reset_button := Button.new()
	reset_button.text = "RESET UPGRADES"
	reset_button.tooltip_text = "Clear test upgrades and restore $2,500"
	reset_button.add_theme_font_size_override("font_size", 18)
	reset_button.pressed.connect(_reset_upgrades)
	skill_tree.tools_bar.add_child(reset_button)
	
	# Wait one frame to ensure SkillTree has connected to GameManager signals
	await get_tree().process_frame
	
	# Force the GameManager into the UPGRADE_SCREEN state to make the SkillTree visible
	GameManager.change_state(GameManager.GameState.UPGRADE_SCREEN)

func _reset_upgrades() -> void:
	skill_tree.hide_tooltip()
	skill_tree._new_path_highlights.clear()
	UpgradeManager.purchased_levels.clear()
	skill_tree._build_tree_from_config()
	GameManager.lifetime_credits = TEST_CREDITS
	GameManager.credits_changed.emit(GameManager.run_credits, TEST_CREDITS)
