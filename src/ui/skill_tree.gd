# res://src/ui/skill_tree.gd
extends Control
class_name SkillTree

const LOCK_ICON := preload("res://src/ui/orbital/lock.svg")
const CLEAR_ICON := preload("res://src/ui/orbital/clear.svg")
const NEXT_ICON := preload("res://src/ui/orbital/arrow.svg")
const UPGRADE_SLOT_SCENE := preload("res://src/ui/upgrade_slot_ui.tscn")

@export var start_in_mission_select := false
@export var skill_tree_config: SkillTreeConfig

@onready var balance_label: Label = $MarginContainer/VBoxContainer/Header/RightContainer/BalanceLabel
@onready var next_zone_button: Button = $MarginContainer/VBoxContainer/Header/RightContainer/NextZoneButton
@onready var grid_container: Control = $MarginContainer/VBoxContainer/ScrollContainer/Canvas/GridContainer
@onready var scroll_container: ScrollContainer = $MarginContainer/VBoxContainer/ScrollContainer
@onready var options_button: Button = $MarginContainer/VBoxContainer/Header/RightContainer/OptionsButton
@onready var options_panel: VBoxContainer = $MarginContainer/VBoxContainer/OptionsPanel
@onready var volume_slider: HSlider = $MarginContainer/VBoxContainer/OptionsPanel/VolumeSlider
@onready var fullscreen_checkbox: CheckBox = $MarginContainer/VBoxContainer/OptionsPanel/FullscreenCheckbox
@onready var reduced_flashes_checkbox: CheckBox = $MarginContainer/VBoxContainer/OptionsPanel/ReducedFlashesCheckbox
@onready var back_button: Button = $MarginContainer/VBoxContainer/OptionsPanel/BackButton

@onready var tooltip_popup: Control = $TooltipPopup
@onready var tooltip_title: Label = $TooltipPopup/Margin/VBox/TitleRow/TooltipTitle
@onready var tooltip_details: Label = $TooltipPopup/Margin/VBox/TitleRow/TooltipDetails
@onready var tooltip_desc: Label = $TooltipPopup/Margin/VBox/TooltipDesc
@onready var level_selection_overlay: ColorRect = $LevelSelectionOverlay
@onready var level_selection_panel: PanelContainer = $LevelSelectionPanel
@onready var level_list: VBoxContainer = $LevelSelectionPanel/Margin/VBox/LevelScroll/LevelList
@onready var level_cancel_button: Button = $LevelSelectionPanel/Margin/VBox/CancelButton

@onready var brief: Label = $LevelSelectionOverlay/Brief
@onready var progress_label: Label = $LevelSelectionPanel/Margin/VBox/Progress
@onready var campaign: ProgressBar = $LevelSelectionPanel/Margin/VBox/Campaign

const UNLOCK_PATH_HIGHLIGHT_SECONDS := 0.65
const DEFAULT_ZOOM := 2.0
const MIN_ZOOM := 0.5
const MAX_ZOOM := DEFAULT_ZOOM * 2.0
const ZOOM_STEP := 0.1

var _new_path_highlights: Dictionary[String, float] = {}
var children_by_parent_id: Dictionary = {}

var _tooltip_anchor := Vector2.ZERO
@onready var canvas: Control = grid_container.get_parent()
@onready var tools_bar: HBoxContainer = $MarginContainer/VBoxContainer/TreeTools
@onready var search: LineEdit = tools_bar.get_node("Search")
var drag_button := 0
var zoom := DEFAULT_ZOOM
var _initial_view_positioned := false
var matches: Array[UpgradeSlotUI] = []
var drag_start_mouse_pos: Vector2 = Vector2.ZERO
var drag_start_scroll_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	visible = false
	if tooltip_popup:
		tooltip_popup.visible = false
		tooltip_popup.resized.connect(_place_tooltip)
	
	# Connect to GameManager state
	var game_mgr = get_node("/root/GameManager")
	game_mgr.state_changed.connect(_on_state_changed)
	game_mgr.credits_changed.connect(_on_credits_changed)
	
	# Redraw when upgrades are purchased (to update affordability of others)
	get_node("/root/UpgradeManager").upgrade_purchased.connect(_on_upgrade_purchased)
	
	# Level selection button
	preload("res://src/ui/mission_hold.gd").new(next_zone_button, _on_next_zone_pressed)
	level_cancel_button.pressed.connect(_on_level_selection_cancelled)
	
	# Connect options actions
	options_panel.draw.connect(_draw_options_frame)
	options_button.pressed.connect(_on_options_pressed)
	back_button.pressed.connect(_on_options_back_pressed)
	volume_slider.value_changed.connect(_on_volume_changed)
	fullscreen_checkbox.toggled.connect(_on_fullscreen_toggled)
	reduced_flashes_checkbox.toggled.connect(GameManager.combat_feedback.set_reduced_flashes)
	_update_options_ui_states()
	
	# Connect to grid container draw for rendering connection lines
	grid_container.draw.connect(_on_grid_container_draw)

	if not is_instance_valid(skill_tree_config):
		skill_tree_config = game_mgr.get_node("/root/UpgradeManager").skill_tree_config
	_build_tree_from_config()
	
	grid_container.size = skill_tree_config.get_canvas_size() if skill_tree_config else Vector2.ZERO
	grid_container.scale = Vector2.ONE * zoom
	canvas.custom_minimum_size = grid_container.size * zoom
	canvas.resized.connect(_center_grid)
	canvas.gui_input.connect(_on_grid_container_gui_input)
	scroll_container.visibility_changed.connect(_sync_tools)
	search.text_changed.connect(_update_search)
	tools_bar.get_node("ZoomOut").pressed.connect(func(): _zoom_at(zoom - ZOOM_STEP, scroll_container.size / 2))
	tools_bar.get_node("ZoomIn").pressed.connect(func(): _zoom_at(zoom + ZOOM_STEP, scroll_container.size / 2))
	tools_bar.get_node("Reset").pressed.connect(func(): _zoom_at(DEFAULT_ZOOM, scroll_container.size / 2))

	if start_in_mission_select:
		game_mgr.change_state(game_mgr.GameState.MISSION_SELECT)
	else:
		_on_state_changed(game_mgr.current_state)

func _build_tree_from_config() -> void:
	# Remove legacy scene-authored slots. The data asset is now the only runtime
	# source for which upgrades exist and where they are positioned.
	for child in grid_container.get_children():
		if child is UpgradeSlotUI:
			grid_container.remove_child(child)
			child.queue_free()

	children_by_parent_id.clear()
	if not is_instance_valid(skill_tree_config):
		push_error("SkillTree has no SkillTreeConfig assigned.")
		return

	for node_data in skill_tree_config.nodes:
		if not is_instance_valid(node_data) or not is_instance_valid(node_data.upgrade):
			continue
		var slot := UPGRADE_SLOT_SCENE.instantiate() as UpgradeSlotUI
		if not slot:
			continue
		slot.name = "Upgrade_" + node_data.upgrade.upgrade_id
		slot.upgrade_data = node_data.upgrade
		grid_container.add_child(slot)
		slot.position = skill_tree_config.grid_to_canvas(node_data.grid_position)
		slot.setup(node_data.upgrade)

		for prerequisite in node_data.prerequisites:
			if not is_instance_valid(prerequisite):
				continue
			if not children_by_parent_id.has(prerequisite.upgrade_id):
				children_by_parent_id[prerequisite.upgrade_id] = []
			var children: Array = children_by_parent_id[prerequisite.upgrade_id]
			children.append(node_data.upgrade.upgrade_id)

func _get_child_ids(parent_id: String) -> Array:
	return children_by_parent_id.get(parent_id, [])

func _on_state_changed(state: int) -> void:
	var game_mgr = get_node("/root/GameManager")
	if state == game_mgr.GameState.MISSION_SELECT:
		visible = true
		$MarginContainer.hide()
		level_cancel_button.text = "UPGRADE CENTER"
		level_cancel_button.show()
		_on_next_zone_pressed()
	elif state == game_mgr.GameState.UPGRADE_SCREEN:
		$MarginContainer.show()
		level_cancel_button.text = "BACK TO UPGRADES"
		level_cancel_button.show()
		visible = true
		_hide_level_selection()
		if options_panel:
			options_panel.visible = false
		if scroll_container:
			scroll_container.visible = true
		if options_button:
			options_button.disabled = false
		if next_zone_button:
			next_zone_button.disabled = false
			var is_playtest := GameManager.get_selected_level_config().is_playtest
			next_zone_button.text = "REINICIAR NÍVEL" if is_playtest else "SELECT MISSION"
			next_zone_button.tooltip_text = "Segure por 1,5 s para reiniciar com os upgrades." if is_playtest else "Hold for 1.5 s to select a mission."
		_update_options_ui_states()
		_new_path_highlights.clear()
		_update_balance()
		_populate_slots()
		if not _initial_view_positioned:
			_position_initial_view()
	else:
		visible = false
		_hide_level_selection()
		hide_tooltip()
		_new_path_highlights.clear()
		drag_button = 0

func _on_credits_changed(_run: float, _bank: float) -> void:
	if GameManager.current_state == GameManager.GameState.UPGRADE_SCREEN:
		_update_balance()
		_populate_slots()

func _update_balance() -> void:
	balance_label.text = "CREDITS: $" + str(int(get_node("/root/GameManager").lifetime_credits))

func _populate_slots() -> void:
	var upgrade_mgr = get_node("/root/UpgradeManager")
	var slots = _find_slots_recursive(self)
	for slot in slots:
		if slot.upgrade_data:
			# Show only if unlocked/visible
			if upgrade_mgr.is_upgrade_visible(slot.upgrade_data):
				slot.visible = not _new_path_highlights.has(slot.upgrade_data.upgrade_id)
				slot._refresh_ui()
			else:
				slot.visible = false
		else:
			# Hide if no upgrade resource is assigned in the inspector
			slot.visible = false
			
	_update_search(search.text)

func _find_slots_recursive(node: Node) -> Array[UpgradeSlotUI]:
	var result: Array[UpgradeSlotUI] = []
	if node is UpgradeSlotUI:
		result.append(node)
	for child in node.get_children():
		result.append_array(_find_slots_recursive(child))
	return result

func _on_upgrade_purchased(_id: String, _level: int) -> void:
	if GameManager.current_state != GameManager.GameState.UPGRADE_SCREEN:
		return
	var upgrade_mgr := get_node("/root/UpgradeManager")
	var slots := _find_slots_recursive(grid_container)
	for slot in slots:
		if slot.upgrade_data and not slot.visible and not _new_path_highlights.has(slot.upgrade_data.upgrade_id) and upgrade_mgr.is_upgrade_visible(slot.upgrade_data):
			_new_path_highlights[slot.upgrade_data.upgrade_id] = UNLOCK_PATH_HIGHLIGHT_SECONDS
	_update_balance()
	_populate_slots()

func _on_next_zone_pressed() -> void:
	if GameManager.get_selected_level_config().is_playtest:
		GameManager.restart_current_level(true)
		return
	hide_tooltip()
	$MarginContainer.hide()
	_populate_level_list()
	if scroll_container:
		scroll_container.visible = false
	if options_panel:
		options_panel.visible = false
	if options_button:
		options_button.disabled = true
	if next_zone_button:
		next_zone_button.disabled = true
	if level_selection_overlay:
		level_selection_overlay.visible = true
	if level_selection_panel:
		level_selection_panel.visible = true
	# Keep the next playable mission in view even when it is below the fold.
	var target: Button
	for button in level_list.get_children():
		if button is Button and not button.disabled:
			target = button
	if target:
		target.grab_focus()
		var scroll := level_list.get_parent() as ScrollContainer
		scroll.ensure_control_visible.call_deferred(target)

func _on_level_selection_cancelled() -> void:
	if GameManager.current_state == GameManager.GameState.MISSION_SELECT:
		GameManager.change_state(GameManager.GameState.UPGRADE_SCREEN)
	else:
		_hide_level_selection()

func _hide_level_selection() -> void:
	if visible:
		$MarginContainer.show()
	if level_selection_overlay:
		level_selection_overlay.visible = false
	if level_selection_panel:
		level_selection_panel.visible = false
	if scroll_container and visible:
		scroll_container.visible = true
	if options_button and visible:
		options_button.disabled = false
	if next_zone_button and visible:
		next_zone_button.disabled = false
		next_zone_button.grab_focus()

func _populate_level_list() -> void:
	for child in level_list.get_children():
		level_list.remove_child(child)
		child.queue_free()

	var level_configs := _load_level_configs()
	if level_configs.is_empty():
		var empty_label := Label.new()
		empty_label.text = "NO LEVEL CONFIGS FOUND"
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		level_list.add_child(empty_label)
		return

	var completed := 0
	for config: LevelConfig in level_configs:
		var unlocked := GameManager.is_level_unlocked(config.level_number)
		var cleared := GameManager.is_level_completed(config.level_number)
		if cleared:
			completed += 1
		var button := Button.new()
		button.name = "Mission%02d" % config.level_number
		button.accessibility_name = "%02d · %s" % [config.level_number, config.level_name]
		button.custom_minimum_size = Vector2(0, 126)
		button.disabled = not unlocked
		button.theme_type_variation = &"Complete" if cleared else (&"Selected" if unlocked else &"Mission")
		button.tooltip_text = config.description + "\nHold for 1.5 s to deploy." if unlocked else "Clear the previous mission to unlock."
		var row := HBoxContainer.new()
		button.add_child(row)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 18
		row.offset_right = -18
		row.add_theme_constant_override("separation", 18)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var badge := _mission_text("%02d" % config.level_number, 31, Color("70ecff") if unlocked else Color("8399b9"))
		badge.custom_minimum_size.x = 54
		row.add_child(badge)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(info)
		var title := _mission_text(config.level_name, 25, Color("f1fcff") if unlocked else Color("b6c9e0"))
		title.theme_type_variation = &"Heading"
		info.add_child(title)
		var stats := PackedStringArray(["%d %s" % [config.get_total_configured_enemies(), config.get_actor_display_name()]])
		if config.enemy_hp_range != Vector2i.ZERO:
			stats.append("%d–%d HP" % [config.enemy_hp_range.x, config.enemy_hp_range.y])
		var duration := roundi(config.wave_duration_seconds)
		if duration > 0:
			stats.append("~%d:%02d" % [floori(duration / 60.0), duration % 60])
		stats.append("Bonus +%d%%" % roundi(config.victory_bonus_rate * 100.0) if config.victory_bonus_rate >= 0 else "Bonus +$%d" % config.victory_bonus)
		if config.wave_credit_budget > 0:
			stats.append("$%d base" % config.wave_credit_budget)
		info.add_child(_mission_text("   ·   ".join(stats), 18, Color("c0d5eb")))
		var band := config.enemy_hp_range
		if config.swarm_variants and band.y - band.x >= 2:
			var amber := str(band.x + 1) if band.y - band.x == 2 else "%d–%d" % [band.x + 1, band.y - 1]
			var variants := HBoxContainer.new()
			variants.mouse_filter = Control.MOUSE_FILTER_IGNORE
			variants.add_theme_constant_override("separation", 18)
			variants.add_child(_mission_text("Green %d HP" % band.x, 17, Color("99e698")))
			variants.add_child(_mission_text("Amber %s HP" % amber, 17, Color("ffd38a")))
			variants.add_child(_mission_text("Violet %d HP" % band.y, 17, Color("d6aaff")))
			info.add_child(variants)
		var state := "COMPLETE" if cleared else ("DEPLOY" if unlocked else "CLEAR %02d" % (config.level_number - 1))
		var accent := Color("61efbc") if cleared else (Color("ffdb60") if unlocked else Color("a1b4ce"))
		row.add_child(_mission_text(state, 18, accent))
		var symbol := TextureRect.new()
		symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
		symbol.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		symbol.texture = CLEAR_ICON if cleared else (NEXT_ICON if unlocked else LOCK_ICON)
		row.add_child(symbol)
		button.focus_entered.connect(_show_brief.bind(config))
		button.mouse_entered.connect(_show_brief.bind(config))
		if unlocked:
			preload("res://src/ui/mission_hold.gd").new(button, _on_level_selected.bind(config))
		level_list.add_child(button)
		if unlocked:
			_show_brief(config)
	campaign.max_value = level_configs.size()
	campaign.value = completed
	progress_label.text = "%02d / %02d COMPLETE      ·      BANK  $%d" % [completed, level_configs.size(), int(GameManager.lifetime_credits)]


func _mission_text(value: String, pixels: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", tint)
	return label


func _show_brief(config: LevelConfig) -> void:
	brief.text = "%02d   /   %s\n%s" % [config.level_number, config.level_name.to_upper(), config.description]


func _load_level_configs() -> Array[LevelConfig]:
	return LevelConfig.get_campaign_levels()

func _on_level_selected(config: LevelConfig) -> void:
	var game_mgr = get_node("/root/GameManager")
	if game_mgr.is_level_unlocked(config.level_number):
		game_mgr.start_level(config)

# Called by child slots when mouse enters
func show_tooltip(upgrade: UpgradeData, slot_global_pos: Vector2, _value_change: String = "") -> void:
	if not tooltip_popup:
		return
		
	tooltip_title.text = upgrade.upgrade_name
	tooltip_desc.text = upgrade.description
	if upgrade.category == "GridExpansion" and GameManager.get_selected_level_config().is_playtest:
		tooltip_desc.text = "Aumenta a área de posicionamento em %.1f%% por nível após reiniciar." % (upgrade.value_increment * 100.0)
	
	var current_lvl: int = get_node("/root/UpgradeManager").get_upgrade_level(upgrade.upgrade_id)
	
	tooltip_details.text = "%d/%d" % [current_lvl, upgrade.max_level]

	_tooltip_anchor = slot_global_pos
	tooltip_popup.reset_size()
	tooltip_popup.show()
	_place_tooltip()

func _place_tooltip() -> void:
	if not tooltip_popup.visible:
		return
	var screen_size := get_viewport_rect().size
	var popup_size := tooltip_popup.size
	var target_pos := Vector2(
		_tooltip_anchor.x + 40.0 * zoom - popup_size.x / 2.0,
		_tooltip_anchor.y - popup_size.y - 10.0
	)
	target_pos.x = clampf(target_pos.x, 10.0, maxf(10.0, screen_size.x - popup_size.x - 10.0))
	if target_pos.y < scroll_container.global_position.y:
		target_pos.y = _tooltip_anchor.y + 80.0 * zoom + 20.0
	
	target_pos.y = clampf(target_pos.y, 10.0, maxf(10.0, screen_size.y - popup_size.y - 10.0))
	tooltip_popup.global_position = target_pos

# Called by child slots when mouse exits
func hide_tooltip() -> void:
	if tooltip_popup:
		tooltip_popup.visible = false

func _on_grid_container_draw() -> void:
	var slots := _find_slots_recursive(grid_container)
	var visible_slots: Dictionary[String, UpgradeSlotUI] = {}
	for slot in slots:
		if slot.upgrade_data and (slot.visible or _new_path_highlights.has(slot.upgrade_data.upgrade_id)):
			visible_slots[slot.upgrade_data.upgrade_id] = slot

	var upgrade_mgr := get_node("/root/UpgradeManager")
	for parent_id in visible_slots:
		if upgrade_mgr.get_upgrade_level(parent_id) <= 0:
			continue
		var parent_slot := visible_slots[parent_id]
		var parent_center := parent_slot.position + parent_slot.size * 0.5
		for child_id: String in _get_child_ids(parent_id):
			if not visible_slots.has(child_id):
				continue
			var child_slot := visible_slots[child_id]
			var child_center := child_slot.position + child_slot.size * 0.5
			var end := child_center
			var unlocking := _new_path_highlights.has(child_id)
			if unlocking:
				var progress := 1.0 - _new_path_highlights[child_id] / UNLOCK_PATH_HIGHLIGHT_SECONDS
				end = parent_center.lerp(child_center, progress)
			grid_container.draw_line(parent_center, end, Color.BLACK, 5.0, true)
			grid_container.draw_line(parent_center, end, Color("ffd54a") if unlocking else Color("42deec"), 3.0, true)
			if unlocking:
				grid_container.draw_circle(end, 5.0, Color("fff2ab"))

	for slot in matches:
		if slot.visible:
			var rect := slot.get_rect().grow(9.0)
			grid_container.draw_rect(rect.grow(4), Color("ffce3255"), false, 8.0)
			grid_container.draw_rect(rect, Color("ffdb52"), false, 4.0)

func _process(delta: float) -> void:
	if not visible or _new_path_highlights.is_empty():
		return
	for slot in _find_slots_recursive(grid_container):
		var id := slot.upgrade_data.upgrade_id
		if not _new_path_highlights.has(id):
			continue
		_new_path_highlights[id] -= delta
		if _new_path_highlights[id] <= 0.0:
			_new_path_highlights.erase(id)
			slot.show()
			slot.scale = Vector2.ONE * 0.45
			slot.play_bounce_animation()
			_update_search(search.text)
	grid_container.queue_redraw()

func _update_search(text: String) -> void:
	var query := text.strip_edges()
	matches.clear()
	if not query.is_empty():
		for slot in _find_slots_recursive(grid_container):
			if slot.visible and slot.upgrade_data.upgrade_name.findn(query) >= 0:
				matches.append(slot)
	tools_bar.get_node("Count").text = str(matches.size()) if not query.is_empty() else ""
	grid_container.queue_redraw()

func _sync_tools() -> void:
	tools_bar.visible = scroll_container.visible
	drag_button = 0

func _center_grid() -> void:
	grid_container.position = (canvas.size - grid_container.size * zoom) * 0.5

func _position_initial_view() -> void:
	await get_tree().process_frame
	if _initial_view_positioned or not scroll_container.is_visible_in_tree():
		return
	_initial_view_positioned = true
	_center_grid()
	scroll_container.scroll_horizontal = roundi((canvas.size.x - scroll_container.size.x) * 0.5)

func _zoom_at(value: float, anchor: Vector2) -> void:
	var target := clampf(value, MIN_ZOOM, MAX_ZOOM)
	if is_equal_approx(target, zoom):
		return
	hide_tooltip()
	var point := (anchor - canvas.position - grid_container.position) / zoom
	zoom = target
	grid_container.scale = Vector2.ONE * zoom
	canvas.custom_minimum_size = grid_container.size * zoom
	tools_bar.get_node("Reset").text = "%d%%" % roundi(100.0 * zoom / DEFAULT_ZOOM)
	await get_tree().process_frame
	_center_grid()
	var offset := grid_container.position + point * zoom - anchor
	scroll_container.scroll_horizontal = roundi(offset.x)
	scroll_container.scroll_vertical = roundi(offset.y)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		if search.has_focus():
			search.clear()
			_update_search("")
			options_button.grab_focus()
		elif options_panel.visible:
			_on_options_back_pressed()
		elif level_selection_panel.visible and GameManager.current_state == GameManager.GameState.UPGRADE_SCREEN:
			_on_level_selection_cancelled()
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if not scroll_container.is_visible_in_tree():
		return
	if event is InputEventMouseButton:
		if not event.pressed and event.button_index == drag_button:
			drag_button = 0
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var anchor: Vector2 = scroll_container.get_global_transform_with_canvas().affine_inverse() * event.position
			if drag_button == 0 and Rect2(Vector2.ZERO, scroll_container.size).has_point(anchor):
				_zoom_at(zoom + (ZOOM_STEP if event.button_index == MOUSE_BUTTON_WHEEL_UP else -ZOOM_STEP), anchor)
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and drag_button != 0:
		if (event.button_mask & (1 << (drag_button - 1))) == 0:
			drag_button = 0
			return
		var offset: Vector2 = drag_start_scroll_pos - (event.position - drag_start_mouse_pos)
		scroll_container.scroll_horizontal = roundi(offset.x)
		scroll_container.scroll_vertical = roundi(offset.y)
		get_viewport().set_input_as_handled()

func _on_grid_container_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and drag_button == 0:
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			hide_tooltip()
			drag_button = event.button_index
			drag_start_mouse_pos = event.global_position
			drag_start_scroll_pos = Vector2(scroll_container.scroll_horizontal, scroll_container.scroll_vertical)
			canvas.accept_event()

func _draw_options_frame() -> void:
	var frame := Rect2(Vector2.ZERO, options_panel.size).grow_individual(54, 36, 54, 36)
	options_panel.draw_style_box(get_theme_stylebox("panel", "PanelContainer"), frame)

func _on_options_pressed() -> void:
	hide_tooltip()
	scroll_container.visible = false
	options_panel.visible = true
	volume_slider.grab_focus()
	options_button.disabled = true
	next_zone_button.disabled = true
	_update_options_ui_states()

func _on_options_back_pressed() -> void:
	scroll_container.visible = true
	options_panel.visible = false
	options_button.disabled = false
	next_zone_button.disabled = false
	options_button.grab_focus()

func _on_volume_changed(val: float) -> void:
	$MarginContainer/VBoxContainer/OptionsPanel/VolumeLabel.text = "Master volume   %d%%" % roundi(val * 100.0)
	var master_bus_idx = AudioServer.get_bus_index("Master")
	if master_bus_idx != -1:
		if val <= 0.0001:
			AudioServer.set_bus_volume_db(master_bus_idx, -80.0)
		else:
			AudioServer.set_bus_volume_db(master_bus_idx, linear_to_db(val))
	get_node("/root/GameManager").save_game()

func _on_fullscreen_toggled(is_fullscreen: bool) -> void:
	if is_fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	get_node("/root/GameManager").save_game()

func _update_options_ui_states() -> void:
	reduced_flashes_checkbox.set_pressed_no_signal(GameManager.combat_feedback.reduce_flashes)
	var master_bus_idx = AudioServer.get_bus_index("Master")
	if master_bus_idx != -1:
		var current_vol_db = AudioServer.get_bus_volume_db(master_bus_idx)
		volume_slider.set_value_no_signal(db_to_linear(current_vol_db))
		$MarginContainer/VBoxContainer/OptionsPanel/VolumeLabel.text = "Master volume   %d%%" % roundi(volume_slider.value * 100.0)
		
	var current_mode = DisplayServer.window_get_mode()
	fullscreen_checkbox.set_pressed_no_signal(current_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN or current_mode == DisplayServer.WINDOW_MODE_FULLSCREEN)
