# res://src/ui/skill_tree.gd
extends Control
class_name SkillTree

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

const LEVEL_CONFIG_DIRECTORY: String = "res://src/resources/levels"

var active_line_animations: Array = []
var connection_progress: Dictionary = {}
var children_by_parent_id: Dictionary = {}

var is_dragging: bool = false
var drag_start_mouse_pos: Vector2 = Vector2.ZERO
var drag_start_scroll_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	visible = false
	if tooltip_popup:
		tooltip_popup.visible = false
	
	# Connect to GameManager state
	var game_mgr = get_node("/root/GameManager")
	game_mgr.state_changed.connect(_on_state_changed)
	
	# Redraw when upgrades are purchased (to update affordability of others)
	get_node("/root/UpgradeManager").upgrade_purchased.connect(_on_upgrade_purchased)
	
	# Level selection button
	next_zone_button.pressed.connect(_on_next_zone_pressed)
	level_cancel_button.pressed.connect(_on_level_selection_cancelled)
	
	# Connect options actions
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
		level_cancel_button.hide()
		_on_next_zone_pressed()
	elif state == game_mgr.GameState.UPGRADE_SCREEN:
		$MarginContainer.show()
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
	for button in level_list.get_children():
		if button is Button and not button.disabled:
			button.grab_focus()
			break

func _on_level_selection_cancelled() -> void:
	_hide_level_selection()

func _hide_level_selection() -> void:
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

func _populate_level_list() -> void:
	for child in level_list.get_children():
		level_list.remove_child(child)
		child.queue_free()

	var level_configs = _load_level_configs()
	if level_configs.is_empty():
		var empty_label := Label.new()
		empty_label.text = "NO LEVEL CONFIGS FOUND"
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		level_list.add_child(empty_label)
		return

	for config in level_configs:
		var game_mgr = get_node("/root/GameManager")
		var is_unlocked: bool = game_mgr.is_level_unlocked(config.level_number)
		var level_button := Button.new()
		level_button.custom_minimum_size = Vector2(0.0, 120.0)
		level_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		level_button.add_theme_font_size_override("font_size", 20)
		level_button.text = "LEVEL %d\n%s\n%s | %d TOTAL" % [
			config.level_number,
			config.level_name,
			config.get_actor_display_name(),
			config.get_total_configured_enemies()
		]
		if config.victory_bonus_rate >= 0.0:
			level_button.text += "\nVictory bonus   +%d%% of combat credits" % roundi(config.victory_bonus_rate * 100.0)
		else:
			level_button.text += "\nVictory bonus   $%d" % config.victory_bonus
		if not is_unlocked:
			level_button.text += "\nLOCKED — SURVIVE LEVEL %d" % maxi(
				config.level_number - 1,
				1
			)
			level_button.disabled = true
		if config.icon:
			level_button.icon = config.icon
		level_button.tooltip_text = config.description if is_unlocked else "Survive the wave in the previous level to unlock this level."
		level_button.pressed.connect(_on_level_selected.bind(config))
		level_list.add_child(level_button)

func _load_level_configs() -> Array[LevelConfig]:
	var configs: Array[LevelConfig] = []
	var directory := DirAccess.open(LEVEL_CONFIG_DIRECTORY)
	if not directory:
		return configs

	directory.list_dir_begin()
	var file_name := directory.get_next()
	while not file_name.is_empty():
		if not directory.current_is_dir():
			# Exported Godot resources are listed inside the PCK as
			# `.tres.remap`. Loading must still use their logical `.tres` path.
			var resource_file_name := file_name.trim_suffix(".remap") if file_name.ends_with(".remap") else file_name
			if not resource_file_name.ends_with(".tres") and not resource_file_name.ends_with(".res"):
				file_name = directory.get_next()
				continue
			var loaded_resource: Resource = load(LEVEL_CONFIG_DIRECTORY + "/" + resource_file_name)
			if loaded_resource is LevelConfig:
				var level_config := loaded_resource as LevelConfig
				if level_config.show_in_level_select and level_config.level_scene:
					configs.append(level_config)
		file_name = directory.get_next()
	directory.list_dir_end()
	configs.sort_custom(_sort_level_configs)
	return configs

func _sort_level_configs(first: LevelConfig, second: LevelConfig) -> bool:
	return first.level_number < second.level_number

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
	
	# Cost string
	var cost_text = ""
	if current_lvl >= upgrade.max_level:
		cost_text = "MAXED"
	else:
		cost_text = "$%d" % int(upgrade.get_cost(current_lvl))
		
	# Bonus string
	var val = upgrade.value_increment
	var bonus_text = ""
	if upgrade.category == "ClickDamage":
		bonus_text = "x%d" % int(upgrade.calculate_multiplier(1))
	elif upgrade.is_percentage:
		bonus_text = "+%d%%" % int(val * 100.0)
	else:
		bonus_text = "+%d" % int(val)
		
	tooltip_details.text = "COST: %s" % cost_text
	if not is_zero_approx(upgrade.value_increment):
		tooltip_details.text += " | BONUS: " + bonus_text
	if upgrade.max_level > 1 and upgrade.max_level <= 4:
		var costs := PackedStringArray()
		var bonuses := PackedStringArray()
		for rank in range(1, upgrade.max_level + 1):
			costs.append("$%d" % int(upgrade.get_cost(rank - 1)))
			if upgrade.is_percentage:
				var bonus_percent := (upgrade.calculate_multiplier(rank) - 1.0) * 100.0
				bonuses.append("+%s%%" % String.num(bonus_percent, 1))
			else:
				bonuses.append("+%s" % String.num(upgrade.value_increment * rank))
		var next_rank: String = "MAXED" if current_lvl >= upgrade.max_level else "NEXT: " + cost_text
		tooltip_details.text = "RANK: %d/%d | %s\nCOST: %s\nBONUS: %s" % [
			current_lvl, upgrade.max_level, next_rank, " / ".join(costs), " / ".join(bonuses)
		]
	
	# Centered positioning above the slot with edge-of-screen boundary clamps
	var screen_size = get_viewport_rect().size
	var popup_size := tooltip_popup.size
	var target_pos := Vector2(
		slot_global_pos.x + 40.0 - popup_size.x / 2.0,
		slot_global_pos.y - popup_size.y - 10.0
	)
	target_pos.x = clampf(target_pos.x, 10.0, maxf(10.0, screen_size.x - popup_size.x - 10.0))
	target_pos.y = max(target_pos.y, 10.0)
	
	tooltip_popup.global_position = target_pos
	tooltip_popup.visible = true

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


func _on_grid_container_draw() -> void:
	var upgrade_mgr = get_node("/root/UpgradeManager")
	var game_mgr = get_node("/root/GameManager")
	
	var slots = _find_slots_recursive(grid_container)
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
			
			var line_color = Color(1.0, 1.0, 1.0, 0.9)
			var line_width = 3.5
			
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
		grid_container.custom_minimum_size = skill_tree_config.get_canvas_size(Vector2(80.0, 80.0))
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

func _on_options_pressed() -> void:
	scroll_container.visible = false
	options_panel.visible = true
	options_button.disabled = true
	next_zone_button.disabled = true
	_update_options_ui_states()

func _on_options_back_pressed() -> void:
	scroll_container.visible = true
	options_panel.visible = false
	options_button.disabled = false
	next_zone_button.disabled = false

func _on_volume_changed(val: float) -> void:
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
		volume_slider.value = db_to_linear(current_vol_db)
		
	var current_mode = DisplayServer.window_get_mode()
	fullscreen_checkbox.button_pressed = (current_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN or current_mode == DisplayServer.WINDOW_MODE_FULLSCREEN)
