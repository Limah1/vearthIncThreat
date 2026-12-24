extends Node

const TEST_CREDITS := 2500.0
const Upgrades := preload("res://src/ui/terminal/upgrades.gd")

@onready var upgrades: Upgrades = $Terminal/Raster/Upgrades

func _enter_tree() -> void:
	# F6 can start either this scene or the manual wrapper.
	GameManager.progress_save_path = "user://skill_tree_test.json"
	GridLayoutStore.storage_path = "user://skill_tree_test_layouts.json"
	GameManager.lifetime_credits = TEST_CREDITS
	UpgradeManager.purchased_levels.clear()

func _ready() -> void:
	upgrades.tool_caption = "ZERAR MELHORIAS"
	upgrades.show_menu_tab = true
	upgrades.tool_pressed.connect(_reset_upgrades)
	upgrades.queue_redraw()

func _reset_upgrades() -> void:
	UpgradeManager.purchased_levels.clear()
	GameManager.lifetime_credits = TEST_CREDITS
	GameManager.credits_changed.emit(GameManager.run_credits, TEST_CREDITS)
	upgrades.reset_view()
	GameManager.save_game()
