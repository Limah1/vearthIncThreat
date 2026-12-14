# res://src/ui/pause_overlay.gd
extends Control
class_name PauseOverlay

@onready var title_label: Label = $PanelContainer/MarginContainer/VBoxContainer/TitleLabel
@onready var stats_label: Label = $PanelContainer/MarginContainer/VBoxContainer/StatsLabel

@onready var skill_tree_button: Button = $PanelContainer/MarginContainer/VBoxContainer/ButtonContainer/SkillTreeButton

func _ready() -> void:
	# Hide by default
	visible = false
	
	# Connect to GameManager state changes
	var game_mgr = get_node("/root/GameManager")
	game_mgr.state_changed.connect(_on_state_changed)
	
	# Button signals
	skill_tree_button.pressed.connect(GameManager.continue_from_result)
	
	_on_state_changed(game_mgr.current_state)

func _on_state_changed(state: int) -> void:
	var game_mgr = get_node("/root/GameManager")
	if state == game_mgr.GameState.END_SESSION:
		visible = true
		var won := GameManager.is_current_level_complete()
		var badge := $PanelContainer/MarginContainer/VBoxContainer/Badge as TextureRect
		badge.texture = preload("res://src/ui/orbital/clear.svg") if won else preload("res://src/ui/orbital/danger.svg")
		title_label.add_theme_color_override("font_color", Color("67f9cd") if won else Color("ff8078"))
		var level := GameManager.get_selected_level_config().level_number
		if won and level == GameManager.FINAL_CAMPAIGN_LEVEL:
			title_label.text = "CAMPAIGN COMPLETE"
		else:
			title_label.text = "MISSION VICTORY" if won else "MISSION DEFEAT"
		var lines := PackedStringArray([
			"Level %02d    •    Combat time %s" % [level, GameManager.get_combat_time_text()],
			"Threats eliminated   %d / %d" % [GameManager.eliminated_threats, GameManager.get_current_level_total_enemies()],
			"Combat credits   $%d" % int(GameManager.run_credits)
		])
		var budget := GameManager.get_selected_level_config().wave_credit_budget
		if budget > 0:
			lines[2] += " / $%d" % budget
		if won:
			if GameManager.current_level_perfect:
				lines.insert(0, "Perfect defense · Planet unharmed")
			lines.append("Mission bonus   $%d" % GameManager.earned_victory_bonus)
		lines.append("Bank balance   $%d" % int(GameManager.lifetime_credits))
		stats_label.text = "\n".join(lines)
		skill_tree_button.grab_focus()
	else:
		visible = false
