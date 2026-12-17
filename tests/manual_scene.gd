extends Node

@export var grid_level: LevelConfig


func _enter_tree() -> void:
	# Redirect writes before the child scene initializes, including later scene changes.
	GameManager.progress_save_path = "user://%s_progress.json" % name
	GridLayoutStore.storage_path = "user://%s_layouts.json" % name
	if grid_level == null:
		return

	var level := grid_level.duplicate() as LevelConfig
	level.use_player_inventory = false
	level.starting_ally_ships = 4
	level.starting_defense_blocks = 4
	GameManager.select_level(level)
	GameManager.selected_level_config_path = grid_level.resource_path
