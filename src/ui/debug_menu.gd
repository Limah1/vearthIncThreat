extends Control

const AREA_UPGRADE_ID := "DA_GridExpansion_T0"
const VearthTheme := preload("res://src/ui/terminal/vearth_theme.gd")

@onready var credits: SpinBox = %Credits
@onready var starting_barriers: SpinBox = %StartingBarriers
@onready var starting_blasters: SpinBox = %StartingBlasters
@onready var area_settings: HBoxContainer = %AreaSettings
@onready var area_percent: SpinBox = %AreaPercent
@onready var area_status: Label = %AreaStatus
@onready var upgrades_list: VBoxContainer = %UpgradesList
@onready var skill_tree_button: Button = %SkillTreeButton
@onready var restart_button: Button = %RestartButton
@onready var close_button: Button = %CloseButton
@onready var board: GridBoard = get_node_or_null("../../GridBoard") as GridBoard

var previous_pause_state := false
var upgrade_labels: Dictionary = {}


func _ready() -> void:
	hide()
	if not OS.is_debug_build():
		process_mode = Node.PROCESS_MODE_DISABLED
		return
	get_parent().move_child.call_deferred(self, -1)

	credits.value_changed.connect(_set_credits)
	starting_barriers.value_changed.connect(_set_starting_barriers)
	starting_blasters.value_changed.connect(_set_starting_blasters)
	area_percent.value_changed.connect(_set_area_percent)
	%Add1kButton.pressed.connect(func(): credits.value += 1000.0)
	%Add10kButton.pressed.connect(func(): credits.value += 10000.0)
	%Add100kButton.pressed.connect(func(): credits.value += 100000.0)
	%ResetCreditsButton.pressed.connect(func(): credits.value = 0.0)
	%MaxAllButton.pressed.connect(_set_all_upgrade_levels.bind(true))
	%ResetAllButton.pressed.connect(_set_all_upgrade_levels.bind(false))
	skill_tree_button.pressed.connect(_open_skill_tree)
	restart_button.pressed.connect(GameManager.restart_current_level.bind(true))
	close_button.pressed.connect(toggle_menu)
	for upgrade in UpgradeManager.upgrades_list:
		_add_upgrade_row(upgrade)
	VearthTheme.apply(self)
	VearthTheme.title_bar($Panel/Margin/Columns/Settings/Title)
	VearthTheme.title_bar($Panel/Margin/Columns/Upgrades/Title)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F12 or (visible and event.keycode == KEY_ESCAPE):
			get_viewport().set_input_as_handled()
			toggle_menu()


func toggle_menu() -> void:
	if visible:
		hide()
		get_tree().paused = previous_pause_state
		if GameManager.current_state == GameManager.GameState.PLAYING and not get_tree().paused:
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		return

	previous_pause_state = get_tree().paused
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()
	show()
	close_button.grab_focus()


func _refresh() -> void:
	var config := GameManager.get_selected_level_config()
	var area_upgrade := UpgradeManager.upgrades_by_id.get(AREA_UPGRADE_ID) as UpgradeData
	credits.set_value_no_signal(GameManager.lifetime_credits)
	starting_barriers.set_value_no_signal(GameManager.starting_barriers)
	starting_blasters.set_value_no_signal(GameManager.starting_blasters)
	area_settings.visible = config.is_playtest and is_instance_valid(area_upgrade)
	if area_settings.visible:
		area_percent.set_value_no_signal(area_upgrade.value_increment * 100.0)
	var tree := get_node_or_null("../SkillTree") as SkillTree
	var allow_tree := config.is_playtest or (tree != null and tree.use_playtest_terminal)
	skill_tree_button.visible = allow_tree and GameManager.current_state == GameManager.GameState.PREPARATION
	restart_button.disabled = GameManager.current_state == GameManager.GameState.TRANSITION
	_update_area_status()
	for upgrade in UpgradeManager.upgrades_list:
		_refresh_upgrade_row(upgrade)


func _update_area_status() -> void:
	var config := GameManager.get_selected_level_config()
	area_status.visible = is_instance_valid(board) and config.grid_combat_enabled
	if area_status.visible:
		area_status.text = "ÁREA ATUAL       +%.1f%%   /   Ø %.2f u\nAPÓS REINICIAR   +%.1f%%" % [
			board.placement_area_bonus * 100.0,
			2.0 * board.radius / board.config.cell_size,
			UpgradeManager.grid_expansion_for_level(config) * 100.0,
		]


func _add_upgrade_row(upgrade: UpgradeData) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	upgrades_list.add_child(row)

	var caption := Label.new()
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.text = upgrade.upgrade_name.to_upper()
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.tooltip_text = upgrade.upgrade_name
	caption.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(caption)

	var level := Label.new()
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	level.custom_minimum_size.x = 90
	row.add_child(level)
	upgrade_labels[upgrade.upgrade_id] = level

	var subtract := Button.new()
	subtract.text = "−"
	subtract.accessibility_name = "Diminuir " + upgrade.upgrade_name
	subtract.custom_minimum_size = Vector2(48, 34)
	subtract.pressed.connect(_change_upgrade_level.bind(upgrade, -1))
	row.add_child(subtract)

	var add := Button.new()
	add.text = "+"
	add.accessibility_name = "Aumentar " + upgrade.upgrade_name
	add.theme_type_variation = &"VearthPrimary"
	add.custom_minimum_size = Vector2(48, 34)
	add.pressed.connect(_change_upgrade_level.bind(upgrade, 1))
	row.add_child(add)


func _refresh_upgrade_row(upgrade: UpgradeData) -> void:
	var label: Label = upgrade_labels[upgrade.upgrade_id]
	label.text = "%02d/%02d" % [UpgradeManager.get_upgrade_level(upgrade.upgrade_id), upgrade.max_level]


func _change_upgrade_level(upgrade: UpgradeData, change: int) -> void:
	var current := UpgradeManager.get_upgrade_level(upgrade.upgrade_id)
	_set_upgrade_level(upgrade, clampi(current + change, 0, upgrade.max_level))
	_update_area_status()


func _set_all_upgrade_levels(maximum: bool) -> void:
	for upgrade in UpgradeManager.upgrades_list:
		_set_upgrade_level(upgrade, upgrade.max_level if maximum else 0)
	_update_area_status()


func _set_upgrade_level(upgrade: UpgradeData, level: int) -> void:
	if level == UpgradeManager.get_upgrade_level(upgrade.upgrade_id):
		return
	UpgradeManager.purchased_levels[upgrade.upgrade_id] = level
	UpgradeManager.upgrade_purchased.emit(upgrade.upgrade_id, level)
	_refresh_upgrade_row(upgrade)


func _set_credits(value: float) -> void:
	GameManager.lifetime_credits = value
	GameManager.credits_changed.emit(GameManager.run_credits, value)
	GameManager.save_game()


func _set_starting_barriers(value: float) -> void:
	GameManager.starting_barriers = int(value)
	GameManager.save_game()


func _set_starting_blasters(value: float) -> void:
	GameManager.starting_blasters = int(value)
	GameManager.save_game()


func _set_area_percent(value: float) -> void:
	var upgrade := UpgradeManager.upgrades_by_id.get(AREA_UPGRADE_ID) as UpgradeData
	if upgrade and GameManager.get_selected_level_config().is_playtest:
		upgrade.value_increment = value / 100.0
		_update_area_status()


func _open_skill_tree() -> void:
	toggle_menu()
	GameManager.change_state(GameManager.GameState.UPGRADE_SCREEN)
