@tool
extends VBoxContainer

const CONFIG_PATH := "res://src/resources/skill_trees/MainSkillTreeConfig.tres"
const UPGRADE_DIRECTORY := "res://src/resources/upgrades"
const CANVAS_SCRIPT := preload("res://addons/skill_tree_designer/skill_tree_designer_canvas.gd")
const MIN_ZOOM := 0.5
const MAX_ZOOM := 2.0
const ZOOM_STEP := 0.1
const FRAME_MARGIN := 24.0
const RIGHT_DRAG_THRESHOLD := 6.0

enum InteractionMode {
	NORMAL,
	CONNECT,
	MOVE,
}

class NodeRemoval:
	var node: SkillTreeNodeData
	var index: int
	var child_link_indices: Dictionary[SkillTreeNodeData, int] = {}

var tree_config: SkillTreeConfig
var selected_node: SkillTreeNodeData
var pending_grid_position: Vector2i
var interaction_mode: InteractionMode = InteractionMode.NORMAL
var is_dirty: bool = false

var canvas: SkillTreeDesignerCanvas
var canvas_scroll: ScrollContainer
var canvas_content: Control
var tree_search: LineEdit
var search_count: Label
var zoom_reset: Button
var zoom := 1.0
var view_change_id := 0
var initial_view_positioned := false
var pan_button := MOUSE_BUTTON_NONE
var pan_start_mouse := Vector2.ZERO
var pan_start_scroll := Vector2.ZERO
var right_click_node: SkillTreeNodeData
var right_drag_started := false
var slot_menu: PopupMenu
var menu_node: SkillTreeNodeData
var removal_history: Array[NodeRemoval] = []
var status_label: Label
var selected_label: Label
var prerequisites_label: RichTextLabel
var columns_spin: SpinBox
var rows_spin: SpinBox
var requirement_option: OptionButton
var parent_option: OptionButton
var remove_parent_button: Button
var connect_button: Button
var move_button: Button
var remove_button: Button

var picker_popup: PopupPanel
var picker_search: LineEdit
var picker_category: OptionButton
var picker_only_unplaced: CheckBox
var picker_list: ItemList
var picker_place_button: Button
var picker_selected_upgrade: UpgradeData
var available_upgrades: Array[UpgradeData] = []
var validation_dialog: AcceptDialog
var creation_popup: PopupPanel
var creation_name: LineEdit
var creation_category: OptionButton

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_interface()
	visibility_changed.connect(_position_initial_view)
	call_deferred("_load_config")

func _build_interface() -> void:
	var title := Label.new()
	title.text = "SKILL TREE DESIGNER — MANUAL GRID"
	title.add_theme_font_size_override("font_size", 22)
	add_child(title)

	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	add_child(toolbar)

	var config_label := Label.new()
	config_label.text = CONFIG_PATH
	config_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(config_label)

	toolbar.add_child(_make_label("Columns"))
	columns_spin = SpinBox.new()
	columns_spin.min_value = 1
	columns_spin.max_value = 64
	columns_spin.custom_minimum_size.x = 72.0
	toolbar.add_child(columns_spin)

	toolbar.add_child(_make_label("Rows"))
	rows_spin = SpinBox.new()
	rows_spin.min_value = 1
	rows_spin.max_value = 64
	rows_spin.custom_minimum_size.x = 72.0
	toolbar.add_child(rows_spin)

	var resize_button := _make_button("Apply Grid", _apply_grid_size)
	toolbar.add_child(resize_button)
	toolbar.add_child(_make_button("Reload", _load_config))
	toolbar.add_child(_make_button("New Upgrade", _open_creation_popup))
	toolbar.add_child(_make_button("Validate", _validate_config))
	toolbar.add_child(_make_button("Save", _save_config))

	status_label = Label.new()
	status_label.text = "Loading skill tree config..."
	status_label.add_theme_color_override("font_color", Color(0.65, 0.8, 1.0))
	add_child(status_label)

	_build_navigation_toolbar()
	var split := HSplitContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.split_offset = -310
	add_child(split)

	canvas_scroll = ScrollContainer.new()
	canvas_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(canvas_scroll)

	canvas_content = Control.new()
	canvas_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas_scroll.add_child(canvas_content)
	canvas_content.resized.connect(_center_canvas)

	canvas = CANVAS_SCRIPT.new() as SkillTreeDesignerCanvas
	canvas.focus_mode = Control.FOCUS_CLICK
	canvas.empty_cell_pressed.connect(_on_empty_cell_pressed)
	canvas.node_pressed.connect(_on_node_pressed)
	canvas.search_results_changed.connect(_show_search_count)
	canvas.minimum_size_changed.connect(_sync_canvas_size)
	canvas_content.add_child(canvas)
	tree_search.text_changed.connect(canvas.update_search)

	var side_panel := VBoxContainer.new()
	side_panel.custom_minimum_size.x = 300.0
	side_panel.add_theme_constant_override("separation", 10)
	split.add_child(side_panel)

	var instructions := Label.new()
	instructions.text = "Click an empty slot to place an upgrade. Right-click an upgrade for actions.\nScroll to zoom. Drag with the middle or right mouse button to pan."
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side_panel.add_child(instructions)

	selected_label = Label.new()
	selected_label.text = "No upgrade selected"
	selected_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	selected_label.add_theme_font_size_override("font_size", 18)
	side_panel.add_child(selected_label)

	prerequisites_label = RichTextLabel.new()
	prerequisites_label.bbcode_enabled = true
	prerequisites_label.fit_content = true
	prerequisites_label.custom_minimum_size.y = 110.0
	side_panel.add_child(prerequisites_label)

	var parent_row := HBoxContainer.new()
	parent_row.add_child(_make_label("Parent"))
	parent_option = OptionButton.new()
	parent_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent_option.tooltip_text = "Choose which prerequisite connection to remove."
	parent_row.add_child(parent_option)
	remove_parent_button = _make_button("Remove Parent", _remove_selected_parent)
	remove_parent_button.tooltip_text = "Remove the selected parent connection without deleting either upgrade."
	parent_row.add_child(remove_parent_button)
	side_panel.add_child(parent_row)

	var requirement_row := HBoxContainer.new()
	requirement_row.add_child(_make_label("Multiple parents"))
	requirement_option = OptionButton.new()
	requirement_option.add_item("ANY purchased", SkillTreeNodeData.RequirementMode.ANY)
	requirement_option.add_item("ALL purchased", SkillTreeNodeData.RequirementMode.ALL)
	requirement_option.item_selected.connect(_on_requirement_mode_selected)
	requirement_row.add_child(requirement_option)
	side_panel.add_child(requirement_row)

	connect_button = _make_button("Connect Parent → Child", _begin_connect_mode)
	move_button = _make_button("Move to Empty Slot", _begin_move_mode)
	remove_button = _make_button("Remove From Tree", _remove_selected_node)
	side_panel.add_child(connect_button)
	side_panel.add_child(move_button)
	side_panel.add_child(remove_button)
	side_panel.add_child(_make_button("Cancel Current Action", _cancel_interaction))

	var legend := Label.new()
	legend.text = "White connection: ALL prerequisites\nBlue connection: ANY prerequisite\nNo automatic positioning is performed."
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legend.modulate = Color(0.75, 0.8, 0.9)
	side_panel.add_child(legend)

	slot_menu = PopupMenu.new()
	slot_menu.add_item("Remove From Tree")
	slot_menu.id_pressed.connect(_on_slot_menu_item_pressed)
	add_child(slot_menu)
	_build_picker_popup()
	_build_creation_popup()
	validation_dialog = AcceptDialog.new()
	validation_dialog.title = "Skill Tree Validation"
	add_child(validation_dialog)
	_refresh_selected_panel()

func _build_navigation_toolbar() -> void:
	var toolbar := HBoxContainer.new()
	add_child(toolbar)
	tree_search = LineEdit.new()
	tree_search.placeholder_text = "Search placed upgrades"
	tree_search.clear_button_enabled = true
	tree_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(tree_search)
	search_count = Label.new()
	toolbar.add_child(search_count)
	var zoom_out := _make_button("−", func(): _zoom_at(zoom - ZOOM_STEP, canvas_scroll.size * 0.5))
	zoom_out.tooltip_text = "Zoom out"
	toolbar.add_child(zoom_out)
	zoom_reset = _make_button("100%", func(): _zoom_at(1.0, canvas_scroll.size * 0.5))
	zoom_reset.tooltip_text = "Reset zoom to 100%"
	toolbar.add_child(zoom_reset)
	var zoom_in := _make_button("+", func(): _zoom_at(zoom + ZOOM_STEP, canvas_scroll.size * 0.5))
	zoom_in.tooltip_text = "Zoom in"
	toolbar.add_child(zoom_in)
	var frame_tree := _make_button("Frame Tree", _frame_tree)
	frame_tree.tooltip_text = "Fit all placed upgrades in the view"
	toolbar.add_child(frame_tree)

func _show_search_count(count: int) -> void:
	search_count.text = str(count) if not tree_search.text.strip_edges().is_empty() else ""

func _sync_canvas_size() -> void:
	canvas.size = canvas.custom_minimum_size
	canvas_content.custom_minimum_size = canvas.size * zoom
	_center_canvas()

func _center_canvas() -> void:
	canvas.position = (canvas_content.size - canvas.size * zoom) * 0.5

func _position_initial_view() -> void:
	pan_button = MOUSE_BUTTON_NONE
	right_click_node = null
	if initial_view_positioned or not is_instance_valid(tree_config) or not is_visible_in_tree():
		return
	await get_tree().process_frame
	if initial_view_positioned:
		return
	_frame_tree()

func _frame_tree() -> void:
	if not is_visible_in_tree() or not is_instance_valid(tree_config):
		return
	var available := canvas_scroll.size - Vector2.ONE * FRAME_MARGIN * 2.0
	if available.x <= 0.0 or available.y <= 0.0:
		return
	var bounds := canvas.get_placed_bounds()
	var fit := minf(available.x / bounds.size.x, available.y / bounds.size.y)
	initial_view_positioned = true
	_set_view(minf(fit, MAX_ZOOM), bounds.get_center(), canvas_scroll.size * 0.5)

func _zoom_at(value: float, anchor: Vector2) -> void:
	var target := clampf(value, minf(MIN_ZOOM, zoom), MAX_ZOOM)
	if is_equal_approx(target, zoom):
		return
	var point := (anchor - canvas_content.position - canvas.position) / zoom
	_set_view(target, point, anchor)

func _set_view(target: float, point: Vector2, anchor: Vector2) -> void:
	view_change_id += 1
	var change_id := view_change_id
	zoom = target
	zoom_reset.text = "%d%%" % maxi(1, roundi(zoom * 100.0))
	canvas.scale = Vector2.ONE * zoom
	_sync_canvas_size()
	await get_tree().process_frame
	if change_id != view_change_id or not is_visible_in_tree():
		return
	_center_canvas()
	var offset := canvas.position + point * zoom - anchor
	canvas_scroll.scroll_horizontal = roundi(offset.x)
	canvas_scroll.scroll_vertical = roundi(offset.y)

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if not removal_history.is_empty() and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Z and event.ctrl_pressed and not event.shift_pressed and not event.alt_pressed:
			var focus := get_viewport().gui_get_focus_owner()
			if is_instance_valid(focus) and is_ancestor_of(focus) and not (focus is LineEdit or focus is TextEdit):
				get_viewport().set_input_as_handled()
				_undo_removal()
				return
	if event.is_action_pressed("ui_cancel") and tree_search.has_focus():
		tree_search.clear()
		canvas.update_search("")
		tree_search.release_focus()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and pan_button != MOUSE_BUTTON_NONE:
		if (event.button_mask & (1 << (pan_button - 1))) == 0:
			pan_button = MOUSE_BUTTON_NONE
			right_click_node = null
			return
		var movement: Vector2 = event.position - pan_start_mouse
		if pan_button == MOUSE_BUTTON_RIGHT and not right_drag_started:
			if movement.length() < RIGHT_DRAG_THRESHOLD:
				get_viewport().set_input_as_handled()
				return
			right_drag_started = true
		var offset: Vector2 = pan_start_scroll - movement
		canvas_scroll.scroll_horizontal = roundi(offset.x)
		canvas_scroll.scroll_vertical = roundi(offset.y)
		get_viewport().set_input_as_handled()
		return
	if event is not InputEventMouseButton:
		return
	if not event.pressed:
		if event.button_index == pan_button:
			pan_button = MOUSE_BUTTON_NONE
			get_viewport().set_input_as_handled()
			if event.button_index == MOUSE_BUTTON_RIGHT:
				if not right_drag_started and event.position.distance_to(pan_start_mouse) < RIGHT_DRAG_THRESHOLD:
					_open_slot_menu(right_click_node, event.position)
				right_click_node = null
		return
	var hovered := get_viewport().gui_get_hovered_control()
	if not is_instance_valid(hovered):
		return
	if hovered != canvas_content and not canvas_content.is_ancestor_of(hovered):
		return
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if pan_button == MOUSE_BUTTON_NONE:
				var anchor := canvas_scroll.make_input_local(event) as InputEventMouseButton
				var step := ZOOM_STEP if event.button_index == MOUSE_BUTTON_WHEEL_UP else -ZOOM_STEP
				_zoom_at(zoom + step, anchor.position)
		MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
			if event.button_index == MOUSE_BUTTON_LEFT and hovered is Button:
				return
			if pan_button == MOUSE_BUTTON_NONE:
				pan_button = event.button_index
				pan_start_mouse = event.position
				pan_start_scroll = Vector2(canvas_scroll.scroll_horizontal, canvas_scroll.scroll_vertical)
				if pan_button == MOUSE_BUTTON_RIGHT:
					right_drag_started = false
					if hovered.has_meta(&"grid_position") and is_instance_valid(tree_config):
						right_click_node = tree_config.find_node_at(hovered.get_meta(&"grid_position"))
		_:
			return
	get_viewport().set_input_as_handled()

func _open_slot_menu(node_data: SkillTreeNodeData, mouse_position: Vector2) -> void:
	if not is_instance_valid(node_data) or not is_instance_valid(node_data.upgrade):
		return
	menu_node = node_data
	slot_menu.reset_size()
	slot_menu.popup_on_parent(Rect2i(Vector2i(mouse_position), slot_menu.size))

func _on_slot_menu_item_pressed(_id: int) -> void:
	_remove_node(menu_node)
	menu_node = null

func _build_picker_popup() -> void:
	picker_popup = PopupPanel.new()
	picker_popup.size = Vector2i(620, 560)
	add_child(picker_popup)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	picker_popup.add_child(margin)

	var picker_vbox := VBoxContainer.new()
	picker_vbox.add_theme_constant_override("separation", 8)
	margin.add_child(picker_vbox)

	var picker_title := Label.new()
	picker_title.text = "PLACE UPGRADE"
	picker_title.add_theme_font_size_override("font_size", 20)
	picker_vbox.add_child(picker_title)

	picker_search = LineEdit.new()
	picker_search.placeholder_text = "Search by name, ID, or category..."
	picker_search.text_changed.connect(_on_picker_filter_changed)
	picker_vbox.add_child(picker_search)

	var filter_row := HBoxContainer.new()
	picker_category = OptionButton.new()
	picker_category.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker_category.item_selected.connect(_on_picker_category_changed)
	filter_row.add_child(picker_category)
	picker_only_unplaced = CheckBox.new()
	picker_only_unplaced.text = "Only unplaced"
	picker_only_unplaced.button_pressed = true
	picker_only_unplaced.toggled.connect(_on_picker_only_unplaced_toggled)
	filter_row.add_child(picker_only_unplaced)
	picker_vbox.add_child(filter_row)

	picker_list = ItemList.new()
	picker_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picker_list.select_mode = ItemList.SELECT_SINGLE
	picker_list.item_selected.connect(_on_picker_item_selected)
	picker_list.item_activated.connect(_on_picker_item_activated)
	picker_vbox.add_child(picker_list)

	var button_row := HBoxContainer.new()
	button_row.alignment = BoxContainer.ALIGNMENT_END
	button_row.add_child(_make_button("Cancel", _close_picker))
	picker_place_button = _make_button("Place", _place_selected_upgrade)
	picker_place_button.disabled = true
	button_row.add_child(picker_place_button)
	picker_vbox.add_child(button_row)

func _build_creation_popup() -> void:
	creation_popup = PopupPanel.new()
	creation_popup.size = Vector2i(520, 260)
	add_child(creation_popup)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	creation_popup.add_child(margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	margin.add_child(content)

	var title := Label.new()
	title.text = "CREATE UPGRADE"
	title.add_theme_font_size_override("font_size", 20)
	content.add_child(title)

	creation_name = LineEdit.new()
	creation_name.placeholder_text = "Upgrade name"
	content.add_child(creation_name)

	var category_row := HBoxContainer.new()
	category_row.add_child(_make_label("Type"))
	creation_category = OptionButton.new()
	creation_category.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for category in UpgradeData.get_categories():
		creation_category.add_item(category)
	category_row.add_child(creation_category)
	content.add_child(category_row)

	var help := Label.new()
	help.text = "The ID is generated automatically and will remain stable."
	help.modulate = Color(0.75, 0.8, 0.9)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(help)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_child(_make_button("Cancel", _close_creation_popup))
	buttons.add_child(_make_button("Create", _create_upgrade))
	content.add_child(buttons)

func _open_creation_popup() -> void:
	if not is_instance_valid(creation_popup):
		return
	creation_name.clear()
	if creation_category.item_count > 0:
		creation_category.select(0)
	creation_popup.popup_centered(Vector2i(520, 260))
	creation_name.grab_focus.call_deferred()

func _close_creation_popup() -> void:
	if is_instance_valid(creation_popup):
		creation_popup.hide()

func _create_upgrade() -> void:
	var display_name := creation_name.text.strip_edges()
	if display_name.is_empty():
		_set_status("Enter a name for the new upgrade.", true)
		return
	if creation_category.selected < 0:
		_set_status("Choose an upgrade type.", true)
		return

	var category := creation_category.get_item_text(creation_category.selected)
	var generated_id := UpgradeData.generate_unique_id(category)
	var resource_path := UPGRADE_DIRECTORY.path_join(generated_id + ".tres")
	var upgrade := UpgradeData.new()
	upgrade.upgrade_id = generated_id
	upgrade.upgrade_name = display_name
	upgrade.category = category
	upgrade.base_cost = 100.0
	upgrade.max_level = 1
	upgrade.value_increment = 0.1
	var save_error := ResourceSaver.save(upgrade, resource_path)
	if save_error != OK:
		_set_status("Could not create upgrade. Error code: %d" % save_error, true)
		return

	_close_creation_popup()
	EditorInterface.get_resource_filesystem().scan()
	available_upgrades = _scan_all_upgrades()
	_set_status("Created '%s' with ID %s. Choose an empty cell to place it." % [display_name, generated_id])

func _load_config() -> void:
	var loaded_resource := ResourceLoader.load(
		CONFIG_PATH,
		"",
		ResourceLoader.CACHE_MODE_REPLACE
	)
	if not loaded_resource is SkillTreeConfig:
		_set_status("Could not load SkillTreeConfig at " + CONFIG_PATH, true)
		return
	tree_config = loaded_resource as SkillTreeConfig
	removal_history.clear()
	selected_node = null
	interaction_mode = InteractionMode.NORMAL
	is_dirty = false
	columns_spin.value = tree_config.columns
	rows_spin.value = tree_config.rows
	canvas.set_tree_config(tree_config)
	_sync_canvas_size()
	_position_initial_view()
	_refresh_selected_panel()
	_set_status("Loaded %d placed upgrades. Click an empty slot to add another." % tree_config.nodes.size())

func _save_config() -> void:
	if not is_instance_valid(tree_config):
		return
	var validation_errors := tree_config.validate_tree()
	if not validation_errors.is_empty():
		_show_validation_result(validation_errors)
		_set_status("Fix validation errors before saving.", true)
		return
	tree_config.emit_changed()
	var save_error := ResourceSaver.save(tree_config, CONFIG_PATH)
	if save_error != OK:
		_set_status("Could not save config. Error code: %d" % save_error, true)
		return
	is_dirty = false
	EditorInterface.get_resource_filesystem().scan()
	_set_status("Saved SkillTreeConfig.tres successfully.")

func _validate_config() -> void:
	if not is_instance_valid(tree_config):
		return
	var validation_errors := tree_config.validate_tree()
	var ids: Dictionary = {}
	for upgrade in _scan_all_upgrades():
		if ids.has(upgrade.upgrade_id):
			validation_errors.append("Duplicate upgrade ID found on disk: '%s'." % upgrade.upgrade_id)
		else:
			ids[upgrade.upgrade_id] = upgrade.resource_path
	_show_validation_result(validation_errors)
	if validation_errors.is_empty():
		_set_status("Validation passed: %d placed upgrades." % tree_config.nodes.size())
	else:
		_set_status("Validation found %d problem(s)." % validation_errors.size(), true)

func _show_validation_result(errors: PackedStringArray) -> void:
	validation_dialog.dialog_text = (
		"Skill tree is valid."
		if errors.is_empty()
		else "Problems found:\n\n• " + "\n• ".join(errors)
	)
	validation_dialog.popup_centered(Vector2i(700, 480))

func _apply_grid_size() -> void:
	if not is_instance_valid(tree_config):
		return
	var requested_columns := int(columns_spin.value)
	var requested_rows := int(rows_spin.value)
	for node_data in tree_config.nodes:
		if (
			is_instance_valid(node_data)
			and (
				node_data.grid_position.x >= requested_columns
				or node_data.grid_position.y >= requested_rows
			)
		):
			columns_spin.value = tree_config.columns
			rows_spin.value = tree_config.rows
			_set_status("Grid cannot shrink past placed upgrade '%s'." % node_data.upgrade.upgrade_name, true)
			return
	tree_config.columns = requested_columns
	tree_config.rows = requested_rows
	_mark_dirty("Grid resized to %d × %d." % [requested_columns, requested_rows])
	canvas.refresh()

func _on_empty_cell_pressed(grid_position: Vector2i) -> void:
	if not is_instance_valid(tree_config):
		return
	if interaction_mode == InteractionMode.MOVE:
		if not is_instance_valid(selected_node):
			_cancel_interaction()
			return
		selected_node.grid_position = grid_position
		interaction_mode = InteractionMode.NORMAL
		_mark_dirty("Moved '%s' to cell %s." % [selected_node.upgrade.upgrade_name, grid_position])
		canvas.refresh()
		_refresh_selected_panel()
		return
	if interaction_mode == InteractionMode.CONNECT:
		_set_status("Connections require an occupied child slot. Click an upgrade node.", true)
		return
	pending_grid_position = grid_position
	_open_picker()

func _on_node_pressed(node_data: SkillTreeNodeData) -> void:
	if interaction_mode == InteractionMode.CONNECT:
		_toggle_connection(selected_node, node_data)
		return
	if interaction_mode == InteractionMode.MOVE:
		_set_status("That slot is occupied. Choose an empty slot or cancel.", true)
		return
	_select_node(node_data)

func _select_node(node_data: SkillTreeNodeData) -> void:
	selected_node = node_data
	interaction_mode = InteractionMode.NORMAL
	canvas.set_selected_node(node_data)
	_refresh_selected_panel()
	if is_instance_valid(node_data) and is_instance_valid(node_data.upgrade):
		_set_status("Selected '%s'." % node_data.upgrade.upgrade_name)

func _begin_connect_mode() -> void:
	if not is_instance_valid(selected_node):
		return
	interaction_mode = InteractionMode.CONNECT
	_set_status("Connection mode: click a child node. Existing connections are removed when clicked again.")
	_refresh_selected_panel()

func _toggle_connection(parent_node: SkillTreeNodeData, child_node: SkillTreeNodeData) -> void:
	if not is_instance_valid(parent_node) or not is_instance_valid(child_node):
		_cancel_interaction()
		return
	if parent_node == child_node:
		_set_status("An upgrade cannot require itself.", true)
		return
	var was_connected := child_node.prerequisites.has(parent_node.upgrade)
	if was_connected:
		child_node.prerequisites.erase(parent_node.upgrade)
	else:
		child_node.prerequisites.append(parent_node.upgrade)
		var errors := tree_config.validate_tree()
		if errors.has("The skill tree contains a prerequisite cycle."):
			child_node.prerequisites.erase(parent_node.upgrade)
			_set_status("Connection rejected because it creates a cycle.", true)
			interaction_mode = InteractionMode.NORMAL
			canvas.refresh()
			return
	interaction_mode = InteractionMode.NORMAL
	var action := "Removed" if was_connected else "Connected"
	_mark_dirty("%s %s → %s." % [action, parent_node.upgrade.upgrade_name, child_node.upgrade.upgrade_name])
	_select_node(child_node)

func _begin_move_mode() -> void:
	if not is_instance_valid(selected_node):
		return
	interaction_mode = InteractionMode.MOVE
	_set_status("Move mode: click an empty grid slot.")
	_refresh_selected_panel()

func _remove_selected_node() -> void:
	_remove_node(selected_node)

func _remove_node(node_data: SkillTreeNodeData) -> void:
	if not is_instance_valid(tree_config) or not is_instance_valid(node_data):
		return
	var node_index := tree_config.nodes.find(node_data)
	if node_index < 0 or not is_instance_valid(node_data.upgrade):
		return
	var removal := NodeRemoval.new()
	removal.node = node_data
	removal.index = node_index
	tree_config.nodes.remove_at(node_index)
	for child_node in tree_config.get_children_of(node_data.upgrade):
		var link_index := child_node.prerequisites.find(node_data.upgrade)
		removal.child_link_indices[child_node] = link_index
		child_node.prerequisites.remove_at(link_index)
	removal_history.append(removal)
	if selected_node == node_data:
		selected_node = null
	interaction_mode = InteractionMode.NORMAL
	_mark_dirty("Removed '%s' from the tree. Press Ctrl+Z to restore it." % node_data.upgrade.upgrade_name)
	canvas.set_selected_node(selected_node)
	_refresh_selected_panel()
	canvas.grab_focus.call_deferred()

func _undo_removal() -> void:
	if removal_history.is_empty():
		return
	var removal: NodeRemoval = removal_history.back()
	var node_data := removal.node
	if is_instance_valid(tree_config.find_node_at(node_data.grid_position)):
		_set_status("Move the upgrade in cell %s before restoring '%s'." % [
			node_data.grid_position, node_data.upgrade.upgrade_name
		], true)
		return
	if is_instance_valid(tree_config.find_node_by_upgrade(node_data.upgrade)):
		_set_status("'%s' is already placed in the tree." % node_data.upgrade.upgrade_name, true)
		return
	if node_data.grid_position.x >= tree_config.columns or node_data.grid_position.y >= tree_config.rows:
		_set_status("Expand the grid to include cell %s before restoring '%s'." % [
			node_data.grid_position, node_data.upgrade.upgrade_name
		], true)
		return
	var restore_index := mini(removal.index, tree_config.nodes.size())
	tree_config.nodes.insert(restore_index, node_data)
	var restored_children: Array[SkillTreeNodeData] = []
	for child_node in removal.child_link_indices:
		if tree_config.nodes.has(child_node) and not child_node.prerequisites.has(node_data.upgrade):
			var link_index := mini(removal.child_link_indices[child_node], child_node.prerequisites.size())
			child_node.prerequisites.insert(link_index, node_data.upgrade)
			restored_children.append(child_node)
	if tree_config.validate_tree().has("The skill tree contains a prerequisite cycle."):
		for child_node in restored_children:
			child_node.prerequisites.erase(node_data.upgrade)
		tree_config.nodes.remove_at(restore_index)
		_set_status("Restoring '%s' would create a prerequisite cycle." % node_data.upgrade.upgrade_name, true)
		return
	removal_history.pop_back()
	_select_node(node_data)
	_mark_dirty("Restored '%s' and its connections." % node_data.upgrade.upgrade_name)

func _remove_selected_parent() -> void:
	if not is_instance_valid(selected_node) or parent_option.selected < 0:
		return
	var parent_upgrade := parent_option.get_item_metadata(parent_option.selected) as UpgradeData
	if not is_instance_valid(parent_upgrade):
		return
	if not selected_node.prerequisites.has(parent_upgrade):
		_set_status("That parent connection no longer exists. Refresh the selection.", true)
		_refresh_selected_panel()
		return
	selected_node.prerequisites.erase(parent_upgrade)
	interaction_mode = InteractionMode.NORMAL
	_mark_dirty("Removed parent '%s' from '%s'." % [
		parent_upgrade.upgrade_name,
		selected_node.upgrade.upgrade_name
	])
	canvas.refresh()
	_refresh_selected_panel()

func _cancel_interaction() -> void:
	interaction_mode = InteractionMode.NORMAL
	_set_status("Current action cancelled.")
	_refresh_selected_panel()

func _on_requirement_mode_selected(index: int) -> void:
	if not is_instance_valid(selected_node):
		return
	selected_node.requirement_mode = requirement_option.get_item_id(index) as SkillTreeNodeData.RequirementMode
	_mark_dirty("Updated prerequisite mode for '%s'." % selected_node.upgrade.upgrade_name)
	canvas.refresh()
	_refresh_selected_panel()

func _refresh_selected_panel() -> void:
	var has_selection := is_instance_valid(selected_node) and is_instance_valid(selected_node.upgrade)
	connect_button.disabled = not has_selection
	move_button.disabled = not has_selection
	remove_button.disabled = not has_selection
	requirement_option.disabled = not has_selection
	parent_option.clear()
	if not has_selection:
		parent_option.disabled = true
		remove_parent_button.disabled = true
		selected_label.text = "No upgrade selected"
		prerequisites_label.text = "[color=gray]Click an occupied slot to select it.[/color]"
		return

	selected_label.text = "%s\n%s\nCell: %s" % [
		selected_node.upgrade.upgrade_name,
		selected_node.upgrade.upgrade_id,
		selected_node.grid_position
	]
	var prerequisite_names := PackedStringArray()
	for prerequisite in selected_node.prerequisites:
		if is_instance_valid(prerequisite):
			prerequisite_names.append(prerequisite.upgrade_name)
			parent_option.add_item(prerequisite.upgrade_name)
			var parent_index: int = parent_option.item_count - 1
			parent_option.set_item_metadata(parent_index, prerequisite)
	var has_parents := parent_option.item_count > 0
	parent_option.disabled = not has_parents
	remove_parent_button.disabled = not has_parents
	prerequisites_label.text = (
		"[b]Prerequisites[/b]\n[color=gray]None — root node[/color]"
		if prerequisite_names.is_empty()
		else "[b]Prerequisites[/b]\n• " + "\n• ".join(prerequisite_names)
	)
	requirement_option.select(int(selected_node.requirement_mode))
	connect_button.text = (
		"Click Child to Connect"
		if interaction_mode == InteractionMode.CONNECT
		else "Connect Parent → Child"
	)
	move_button.text = (
		"Click Empty Slot"
		if interaction_mode == InteractionMode.MOVE
		else "Move to Empty Slot"
	)

func _open_picker() -> void:
	available_upgrades = _scan_all_upgrades()
	_rebuild_picker_categories()
	picker_search.clear()
	picker_selected_upgrade = null
	picker_place_button.disabled = true
	_refresh_picker_results()
	picker_popup.popup_centered(Vector2i(620, 560))
	picker_search.grab_focus.call_deferred()

func _close_picker() -> void:
	picker_popup.hide()

func _rebuild_picker_categories() -> void:
	var previous_category := picker_category.get_item_text(picker_category.selected) if picker_category.item_count > 0 else "All categories"
	var categories := PackedStringArray()
	for upgrade in available_upgrades:
		if not upgrade.category.is_empty() and not categories.has(upgrade.category):
			categories.append(upgrade.category)
	categories.sort()
	picker_category.clear()
	picker_category.add_item("All categories")
	for category in categories:
		picker_category.add_item(category)
	for index in range(picker_category.item_count):
		if picker_category.get_item_text(index) == previous_category:
			picker_category.select(index)
			break

func _refresh_picker_results() -> void:
	picker_list.clear()
	picker_selected_upgrade = null
	picker_place_button.disabled = true
	var query := picker_search.text.strip_edges().to_lower()
	var category := picker_category.get_item_text(picker_category.selected) if picker_category.item_count > 0 else "All categories"
	for upgrade in available_upgrades:
		var is_placed := is_instance_valid(tree_config.find_node_by_upgrade(upgrade))
		if picker_only_unplaced.button_pressed and is_placed:
			continue
		if category != "All categories" and upgrade.category != category:
			continue
		var searchable := "%s %s %s" % [upgrade.upgrade_name, upgrade.upgrade_id, upgrade.category]
		if not query.is_empty() and not searchable.to_lower().contains(query):
			continue
		var label := "[%s] %s  —  %s" % [upgrade.category, upgrade.upgrade_name, upgrade.upgrade_id]
		if is_placed:
			label += "  (already placed)"
		var item_index := picker_list.add_item(label, upgrade.icon)
		picker_list.set_item_metadata(item_index, upgrade.resource_path)

func _on_picker_item_selected(index: int) -> void:
	var resource_path: String = picker_list.get_item_metadata(index)
	picker_selected_upgrade = load(resource_path) as UpgradeData
	picker_place_button.disabled = (
		not is_instance_valid(picker_selected_upgrade)
		or is_instance_valid(tree_config.find_node_by_upgrade(picker_selected_upgrade))
	)

func _on_picker_item_activated(index: int) -> void:
	_on_picker_item_selected(index)
	if not picker_place_button.disabled:
		_place_selected_upgrade()

func _place_selected_upgrade() -> void:
	if not is_instance_valid(tree_config) or not is_instance_valid(picker_selected_upgrade):
		return
	if is_instance_valid(tree_config.find_node_by_upgrade(picker_selected_upgrade)):
		_set_status("That upgrade is already placed.", true)
		return
	var node_data := SkillTreeNodeData.new()
	node_data.upgrade = picker_selected_upgrade
	node_data.grid_position = pending_grid_position
	tree_config.nodes.append(node_data)
	picker_popup.hide()
	_mark_dirty("Placed '%s' at cell %s." % [picker_selected_upgrade.upgrade_name, pending_grid_position])
	canvas.refresh()
	_select_node(node_data)

func _on_picker_filter_changed(_new_text: String) -> void:
	_refresh_picker_results()

func _on_picker_category_changed(_index: int) -> void:
	_refresh_picker_results()

func _on_picker_only_unplaced_toggled(_enabled: bool) -> void:
	_refresh_picker_results()

func _scan_all_upgrades() -> Array[UpgradeData]:
	var results: Array[UpgradeData] = []
	_scan_upgrade_directory(UPGRADE_DIRECTORY, results)
	results.sort_custom(func(first: UpgradeData, second: UpgradeData) -> bool:
		return first.upgrade_name.naturalnocasecmp_to(second.upgrade_name) < 0
	)
	return results

func _scan_upgrade_directory(directory_path: String, output: Array[UpgradeData]) -> void:
	var directory := DirAccess.open(directory_path)
	if not directory:
		return
	directory.list_dir_begin()
	var file_name := directory.get_next()
	while not file_name.is_empty():
		var resource_path := directory_path.path_join(file_name)
		if directory.current_is_dir():
			_scan_upgrade_directory(resource_path, output)
		elif file_name.ends_with(".tres") or file_name.ends_with(".res"):
			var upgrade := load(resource_path) as UpgradeData
			if is_instance_valid(upgrade):
				output.append(upgrade)
		file_name = directory.get_next()
	directory.list_dir_end()

func _mark_dirty(message: String) -> void:
	is_dirty = true
	if is_instance_valid(tree_config):
		tree_config.emit_changed()
	_set_status(message + " Unsaved changes.")

func _set_status(message: String, is_error: bool = false) -> void:
	status_label.text = message
	status_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.45, 0.45) if is_error else Color(0.65, 0.85, 1.0)
	)

func _make_label(text_value: String) -> Label:
	var label := Label.new()
	label.text = text_value
	return label

func _make_button(text_value: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text_value
	button.pressed.connect(callback)
	return button
