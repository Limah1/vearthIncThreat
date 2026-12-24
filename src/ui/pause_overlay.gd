# res://src/ui/pause_overlay.gd
extends Control
class_name PauseOverlay

const VearthTheme := preload("res://src/ui/terminal/vearth_theme.gd")
const WARNING := VearthTheme.AMBER

@onready var header: Label = %ReportHeader
@onready var badge: Control = %Badge
@onready var perfect: Label = %Perfect
@onready var balance: Label = %Balance
@onready var title_label: Label = $PanelContainer/MarginContainer/VBoxContainer/TitleLabel
@onready var stats_label: Label = $PanelContainer/MarginContainer/VBoxContainer/StatsLabel

@onready var skill_tree_button: Button = $PanelContainer/MarginContainer/VBoxContainer/ButtonContainer/SkillTreeButton

func _ready() -> void:
	VearthTheme.apply(self)
	VearthTheme.title_bar(header)
	badge.draw.connect(_draw_badge)
	GameManager.state_changed.connect(_on_state_changed)
	skill_tree_button.pressed.connect(GameManager.continue_from_result)
	_on_state_changed(GameManager.current_state)

func _on_state_changed(state: int) -> void:
	visible = state == GameManager.GameState.END_SESSION
	if not visible:
		return
	var won := GameManager.is_current_level_complete()
	var config := GameManager.get_selected_level_config()
	header.text = "VEARTH OS  /  COMBAT REPORT      MISSION %02d" % config.level_number
	badge.queue_redraw()
	title_label.add_theme_color_override("font_color", Color.WHITE if won else WARNING)
	if won and config.level_number == GameManager.FINAL_CAMPAIGN_LEVEL:
		title_label.text = "CAMPAIGN COMPLETE"
	else:
		title_label.text = "MISSION VICTORY" if won else "MISSION DEFEAT"
	perfect.visible = won and GameManager.current_level_perfect
	var credits := str(int(GameManager.run_credits))
	if config.wave_credit_budget > 0:
		credits += " / %d" % config.wave_credit_budget
	var lines := PackedStringArray([
		"Combat time".rpad(21) + GameManager.get_combat_time_text(),
		"Threats eliminated".rpad(21) + "%d / %d" % [GameManager.eliminated_threats, GameManager.get_current_level_total_enemies()],
		"Combat credits".rpad(21) + credits + " CR",
	])
	if won:
		lines.append("Mission bonus".rpad(21) + "%d CR" % GameManager.earned_victory_bonus)
	stats_label.text = "\n".join(lines)
	balance.text = "BANK BALANCE".rpad(21) + "%d CR" % int(GameManager.lifetime_credits)
	skill_tree_button.grab_focus()

func _draw_badge() -> void:
	var center := (badge.size * 0.5).round()
	var won := GameManager.is_current_level_complete()
	var ink := Color.WHITE if won else WARNING
	for i in range(-2, 3):
		var y := center.y + i * 5
		badge.draw_rect(Rect2(0, y, center.x - 42, 2), ink)
		badge.draw_rect(Rect2(center.x + 42, y, center.x - 42, 2), ink)
	badge.draw_set_transform(center)
	if won:
		badge.draw_circle(Vector2.ZERO, 23, ink)
		badge.draw_polyline(PackedVector2Array([Vector2(-12, 0), Vector2(-4, 8), Vector2(12, -9)]), Color.BLACK, 5)
	else:
		badge.draw_colored_polygon(PackedVector2Array([Vector2(0, -25), Vector2(27, 21), Vector2(-27, 21)]), ink)
		badge.draw_rect(Rect2(-2, -9, 5, 16), Color.BLACK)
		badge.draw_rect(Rect2(-2, 10, 5, 5), Color.BLACK)
