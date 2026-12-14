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
@onready var grid_container: Control = $MarginContainer/VBoxContainer/ScrollContainer/GridContainer
@onready var scroll_container: ScrollContainer = $MarginContainer/VBoxContainer/ScrollContainer
@onready var options_button: Button = $MarginContainer/VBoxContainer/Header/RightContainer/OptionsButton
@onready var options_panel: VBoxContainer = $MarginContainer/VBoxContainer/OptionsPanel
@onready var volume_slider: HSlider = $MarginContainer/VBoxContainer/OptionsPanel/VolumeSlider
@onready var fullscreen_checkbox: CheckBox = $MarginContainer/VBoxContainer/OptionsPanel/FullscreenCheckbox
@onready var back_button: Button = $MarginContainer/VBoxContainer/OptionsPanel/BackButton

@onready var tooltip_popup: Control = $TooltipPopup
@onready var tooltip_title: Label = $TooltipPopup/Margin/VBox/TooltipTitle
@onready var tooltip_details: Label = $TooltipPopup/Margin/VBox/TooltipDetails
@onready var tooltip_desc: Label = $TooltipPopup/Margin/VBox/TooltipDesc
@onready var level_selection_overlay: ColorRect = $LevelSelectionOverlay
@onready var level_selection_panel: PanelContainer = $LevelSelectionPanel
@onready var level_list: VBoxContainer = $LevelSelectionPanel/Margin/VBox/LevelScroll/LevelList
@onready var level_cancel_button: Button = $LevelSelectionPanel/Margin/VBox/CancelButton

@onready var brief: Label = $LevelSelectionOverlay/Brief
@onready var progress_label: Label = $LevelSelectionPanel/Margin/VBox/Progress
@onready var campaign: ProgressBar = $LevelSelectionPanel/Margin/VBox/Campaign

var active_line_animations: Array = []
var connection_progress: Dictionary = {}
var children_by_parent_id: Dictionary = {}

var _tooltip_anchor := Vector2.ZERO
var is_dragging: bool = false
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
	next_zone_button.pressed.connect(_on_next_zone_pressed)
	level_cancel_button.pressed.connect(_on_level_selection_cancelled)
	
	# Connect options actions
	options_panel.draw.connect(_draw_options_frame)
	options_button.pressed.connect(_on_options_pressed)
	back_button.pressed.connect(_on_options_back_pressed)
	volume_slider.value_changed.connect(_on_volume_changed)
	fullscreen_checkbox.toggled.connect(_on_fullscreen_toggled)
	_update_options_ui_states()
	
	# Connect to grid container draw for rendering connection lines
	grid_container.draw.connect(_on_grid_container_draw)

	if not is_instance_valid(skill_tree_config):
		skill_tree_config = game_mgr.get_node("/root/UpgradeManager").skill_tree_config
	_build_tree_from_config()
	
	# Set scrollable canvas size based on slot positions dynamically
	_update_canvas_size()
	
	# Connect drag panning inputs
	grid_container.gui_input.connect(_on_grid_container_gui_input)
	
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
		_update_options_ui_states()
		_initialize_connection_progress()
		_update_balance()
		_populate_slots()
	else:
		visible = false
		_hide_level_selection()
		hide_tooltip()
		active_line_animations.clear()
		is_dragging = false
		if scroll_container:
			scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
			scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO

func _on_credits_changed(_run: float, _bank: float) -> void:
	if GameManager.current_state == GameManager.GameState.UPGRADE_SCREEN:
		_update_balance()
		_populate_slots()

func _update_balance() -> void:
	balance_label.text = "BANK CREDITS: $" + str(int(get_node("/root/GameManager").lifetime_credits))

func _populate_slots() -> void:
	var upgrade_mgr = get_node("/root/UpgradeManager")
	var slots = _find_slots_recursive(self)
	for slot in slots:
		if slot.upgrade_data:
			# Show only if unlocked/visible
			if upgrade_mgr.is_upgrade_visible(slot.upgrade_data):
				slot.visible = true
				slot._refresh_ui()
			else:
				slot.visible = false
		else:
			# Hide if no upgrade resource is assigned in the inspector
			slot.visible = false
			
	grid_container.queue_redraw()

func _find_slots_recursive(node: Node) -> Array[UpgradeSlotUI]:
	var result: Array[UpgradeSlotUI] = []
	if node is UpgradeSlotUI:
		result.append(node)
	for child in node.get_children():
		result.append_array(_find_slots_recursive(child))
	return result

func _on_upgrade_purchased(id: String, _lvl: int) -> void:
	# Refresh balance text immediately
	_update_balance()
	
	# Delay populating slots and starting line animations until the 0.5s slot purchase animation finishes
	var timer = get_tree().create_timer(0.5)
	timer.timeout.connect(func():
		_populate_slots()
		_start_line_animation_from(id)
	)

func _on_next_zone_pressed() -> void:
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
		button.tooltip_text = config.description if unlocked else "Clear the previous mission to unlock."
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
		button.pressed.connect(_on_level_selected.bind(config))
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
func show_tooltip(upgrade: UpgradeData, slot_global_pos: Vector2) -> void:
	if not tooltip_popup:
		return
		
	tooltip_title.text = upgrade.upgrade_name
	tooltip_desc.text = upgrade.description
	
	var current_lvl: int = get_node("/root/UpgradeManager").get_upgrade_level(upgrade.upgrade_id)
	
	var details := PackedStringArray()
	for index in upgrade.max_level:
		var status := "Available"
		if index < current_lvl:
			status = "Purchased"
		elif index > current_lvl:
			status = "Requires rank %d" % index
		elif GameManager.lifetime_credits < upgrade.get_cost(index):
			status = "Need $%d more" % ceili(upgrade.get_cost(index) - GameManager.lifetime_credits)
		details.append("Rank %d    •    $%d    •    %s" % [index + 1, int(upgrade.get_cost(index)), status])
	tooltip_details.text = "\n".join(details)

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
		_tooltip_anchor.x + 40.0 - popup_size.x / 2.0,
		_tooltip_anchor.y - popup_size.y - 10.0
	)
	target_pos.x = clampf(target_pos.x, 10.0, maxf(10.0, screen_size.x - popup_size.x - 10.0))
	if target_pos.y < 10.0:
		target_pos.y = _tooltip_anchor.y + 152.0
	
	target_pos.y = clampf(target_pos.y, 10.0, maxf(10.0, screen_size.y - popup_size.y - 10.0))
	tooltip_popup.global_position = target_pos

# Called by child slots when mouse exits
func hide_tooltip() -> void:
	if tooltip_popup:
		tooltip_popup.visible = false

# Draw connections between prerequisite upgrades and their unlocks
func _get_furthest_children_by_direction(parent_slot: UpgradeSlotUI, slot_map: Dictionary) -> Dictionary:
	var result = {} # cluster_index (String) -> child_id (String)
	var parent_center = parent_slot.position + parent_slot.size / 2.0
	var clusters: Array = [] # Array of Dictionary: { "angle": float, "child_ids": Array }
	
	for child_id in _get_child_ids(parent_slot.upgrade_data.upgrade_id):
		if slot_map.has(child_id):
			var child_slot = slot_map[child_id]
			var child_center = child_slot.position + child_slot.size / 2.0
			var diff = child_center - parent_center
			var angle = diff.angle()
			
			# Find if there is an existing cluster within 20 degrees
			var found_cluster = false
			for cluster in clusters:
				var diff_angle = abs(angle_difference(cluster.angle, angle))
				if diff_angle <= deg_to_rad(20.0):
					cluster.child_ids.append(child_id)
					found_cluster = true
					break
			
			if not found_cluster:
				clusters.append({
					"angle": angle,
					"child_ids": [child_id]
				})
				
	# Find furthest child in each cluster
	var cluster_idx = 0
	for cluster in clusters:
		var furthest_child_id = ""
		var max_dist = -1.0
		for child_id in cluster.child_ids:
			var child_slot = slot_map[child_id]
			var child_center = child_slot.position + child_slot.size / 2.0
			var dist = parent_center.distance_to(child_center)
			if dist > max_dist:
				max_dist = dist
				furthest_child_id = child_id
		if not furthest_child_id.is_empty():
			result[str(cluster_idx)] = furthest_child_id
			cluster_idx += 1
				
	return result


func _draw_campaign_root(slots: Array[UpgradeSlotUI]) -> void:
	if not skill_tree_config or skill_tree_config.canvas_padding < 140.0:
		return
	var centers: Array[Vector2] = []
	for slot in slots:
		if slot.visible and slot.upgrade_data and slot.upgrade_data.default_unlocked:
			centers.append(slot.position + slot.size * 0.5)
	if centers.is_empty():
		return
	var origin := Vector2(grid_container.size.x * 0.5, 66.0)
	var blue := Color("#65d9fa")
	for center in centers:
		var bend := Vector2(center.x, origin.y + 57.0)
		grid_container.draw_polyline(PackedVector2Array([origin, Vector2(origin.x, bend.y), bend, center]), blue, 2.0, true)
	grid_container.draw_circle(origin, 40.0, Color("#112844"))
	grid_container.draw_arc(origin, 40.0, 0.0, TAU, 64, blue, 2.0, true)
	grid_container.draw_string(get_theme_default_font(), origin + Vector2(-40, 6), "EARTH", HORIZONTAL_ALIGNMENT_CENTER, 80, 16, blue)

func _on_grid_container_draw() -> void:
	var slots := _find_slots_recursive(grid_container)
	_draw_campaign_root(slots)
	var slot_map = {}
	for slot in slots:
		if slot.visible and slot.upgrade_data:
			slot_map[slot.upgrade_data.upgrade_id] = slot
			
	for slot in slots:
		if not slot.visible or not slot.upgrade_data:
			continue
			
		var parent_id = slot.upgrade_data.upgrade_id
		var parent_center = slot.position + slot.size / 2.0
		
		# Draw line to the furthest child in each direction
		var furthest_children = _get_furthest_children_by_direction(slot, slot_map)
		for dir in furthest_children:
			var child_id = furthest_children[dir]
			var key = parent_id + "->" + child_id
			if not connection_progress.has(key):
				continue
				
			var progress = connection_progress[key]
			if progress <= 0.0:
				continue
				
			var child_slot = slot_map[child_id]
			var child_center = child_slot.position + child_slot.size / 2.0
			
			var line_start = parent_center
			var line_end = line_start.lerp(child_center, progress)
			
			var line_color := Color("42deec")
			var line_width := 3.0
			
			# Draw black outline/shadow first for high contrast contrast
			grid_container.draw_line(line_start, line_end, Color(0.0, 0.0, 0.0, 0.8), line_width + 2.0, true)
			# Draw foreground colored line
			grid_container.draw_line(line_start, line_end, line_color, line_width, true)

func _add_active_animation(anim: Dictionary) -> void:
	var exists = false
	for a in active_line_animations:
		if a.key == anim.key:
			exists = true
			break
	if not exists:
		active_line_animations.append(anim)

func _initialize_connection_progress() -> void:
	connection_progress.clear()
	var upgrade_mgr = get_node("/root/UpgradeManager")
	var slots = _find_slots_recursive(self)
	var slot_map = {}
	for slot in slots:
		if slot.upgrade_data:
			slot_map[slot.upgrade_data.upgrade_id] = slot
			
	for slot in slots:
		if not slot.upgrade_data:
			continue
		var parent_id = slot.upgrade_data.upgrade_id
		var parent_lvl = upgrade_mgr.get_upgrade_level(parent_id)
		
		# If parent is already purchased on entry, its outgoing lines are fully drawn
		if parent_lvl > 0:
			var furthest_children = _get_furthest_children_by_direction(slot, slot_map)
			for dir in furthest_children:
				var child_id = furthest_children[dir]
				var key = parent_id + "->" + child_id
				connection_progress[key] = 1.0

func _start_line_animation_from(parent_id: String) -> void:
	var upgrade_mgr = get_node("/root/UpgradeManager")
	var slots = _find_slots_recursive(self)
	var slot_map = {}
	for slot in slots:
		if slot.upgrade_data:
			slot_map[slot.upgrade_data.upgrade_id] = slot
			
	if not slot_map.has(parent_id):
		return
		
	var parent_slot = slot_map[parent_id]
	var furthest_children = _get_furthest_children_by_direction(parent_slot, slot_map)
	for dir in furthest_children:
		var child_id = furthest_children[dir]
		var key = parent_id + "->" + child_id
		connection_progress[key] = 0.0
		
		var child_lvl = upgrade_mgr.get_upgrade_level(child_id)
		var trigger_next = child_lvl > 0
		
		var anim = {
			"parent_id": parent_id,
			"child_id": child_id,
			"key": key,
			"progress": 0.0,
			"duration": 0.4,
			"trigger_next_on_finish": trigger_next
		}
		_add_active_animation(anim)

func _process(delta: float) -> void:
	if not visible:
		return
		
	var needs_redraw = false
	var finished_anims = []
	
	for anim in active_line_animations:
		anim.progress = min(anim.progress + delta / anim.duration, 1.0)
		connection_progress[anim.key] = anim.progress
		needs_redraw = true
		if anim.progress >= 1.0:
			finished_anims.append(anim)
			
	for anim in finished_anims:
		active_line_animations.erase(anim)
		_on_line_animation_finished(anim)
		
	if needs_redraw:
		grid_container.queue_redraw()

func _on_line_animation_finished(anim: Dictionary) -> void:
	var slots = _find_slots_recursive(self)
	var slot_map = {}
	for slot in slots:
		if slot.upgrade_data:
			slot_map[slot.upgrade_data.upgrade_id] = slot
			
	var parent_id = anim.parent_id
	if slot_map.has(parent_id):
		var parent_slot = slot_map[parent_id]
		var parent_center = parent_slot.position + parent_slot.size / 2.0
		
		# Find the direction of the animation's target child
		var child_id = anim.child_id
		if slot_map.has(child_id):
			var child_slot = slot_map[child_id]
			var child_center = child_slot.position + child_slot.size / 2.0
			var diff = child_center - parent_center
			var target_angle = diff.angle()
				
			# Bounce all children that are in the same direction (within 20 degrees)!
			for other_id in _get_child_ids(parent_id):
				if slot_map.has(other_id):
					var other_slot = slot_map[other_id]
					var other_center = other_slot.position + other_slot.size / 2.0
					var other_diff = other_center - parent_center
					var other_angle = other_diff.angle()
					
					if abs(angle_difference(target_angle, other_angle)) <= deg_to_rad(20.0):
						other_slot.play_bounce_animation()
					
	# If trigger_next is true, start next connection in chain
	if anim.trigger_next_on_finish:
		_start_line_animation_from(anim.child_id)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		if options_panel.visible:
			_on_options_back_pressed()
		elif level_selection_panel.visible and GameManager.current_state == GameManager.GameState.UPGRADE_SCREEN:
			_on_level_selection_cancelled()
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			if is_dragging:
				is_dragging = false
				scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
				scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO

func _on_grid_container_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				is_dragging = true
				scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
				scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
				drag_start_mouse_pos = event.global_position
				drag_start_scroll_pos = Vector2(scroll_container.scroll_horizontal, scroll_container.scroll_vertical)
			else:
				if is_dragging:
					is_dragging = false
					scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
					scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
				
	elif event is InputEventMouseMotion:
		if is_dragging:
			var diff = event.global_position - drag_start_mouse_pos
			scroll_container.scroll_horizontal = int(drag_start_scroll_pos.x - diff.x)
			scroll_container.scroll_vertical = int(drag_start_scroll_pos.y - diff.y)

func _update_canvas_size() -> void:
	if is_instance_valid(skill_tree_config):
		var canvas := skill_tree_config.get_canvas_size(Vector2(80.0, 80.0))
		# The price tag is drawn below the square button.
		for child in grid_container.get_children():
			if child is UpgradeSlotUI:
				canvas.y = maxf(canvas.y, child.position.y + 164.0)
		grid_container.custom_minimum_size = canvas
		return
	var slots = _find_slots_recursive(grid_container)
	if slots.is_empty():
		grid_container.custom_minimum_size = Vector2(1920.0, 1080.0)
		return
		
	var min_x = INF
	var min_y = INF
	var max_x = -INF
	var max_y = -INF
	
	for slot in slots:
		if slot.position.x < min_x:
			min_x = slot.position.x
		if slot.position.y < min_y:
			min_y = slot.position.y
		var slot_end_x = slot.position.x + slot.size.x
		var slot_end_y = slot.position.y + slot.size.y
		if slot_end_x > max_x:
			max_x = slot_end_x
		if slot_end_y > max_y:
			max_y = slot_end_y
			
	# Shift slots so the leftmost and topmost slots sit exactly at the padding margin (200px)
	var target_min_x = 200.0
	var target_min_y = 200.0
	var shift_x = target_min_x - min_x
	var shift_y = target_min_y - min_y
	
	for slot in slots:
		slot.position.x += shift_x
		slot.position.y += shift_y
		
	# Recalculate max coordinates after shift
	var new_max_x = max_x + shift_x
	var new_max_y = max_y + shift_y
	
	# Add padding margin so items don't sit right at the right/bottom edge
	var padding = 200.0
	grid_container.custom_minimum_size = Vector2(new_max_x + padding, new_max_y + padding)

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
	var master_bus_idx = AudioServer.get_bus_index("Master")
	if master_bus_idx != -1:
		var current_vol_db = AudioServer.get_bus_volume_db(master_bus_idx)
		volume_slider.set_value_no_signal(db_to_linear(current_vol_db))
		$MarginContainer/VBoxContainer/OptionsPanel/VolumeLabel.text = "Master volume   %d%%" % roundi(volume_slider.value * 100.0)
		
	var current_mode = DisplayServer.window_get_mode()
	fullscreen_checkbox.set_pressed_no_signal(current_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN or current_mode == DisplayServer.WINDOW_MODE_FULLSCREEN)
