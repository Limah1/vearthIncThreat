@tool
class_name SkillTreeDesignerCanvas
extends Control

signal empty_cell_pressed(grid_position: Vector2i)
signal node_pressed(node_data: SkillTreeNodeData)
signal search_results_changed(count: int)

const SLOT_SIZE := Vector2(92.0, 92.0)

var tree_config: SkillTreeConfig
var selected_node: SkillTreeNodeData
var search_query := ""
var search_matches: Array[SkillTreeNodeData] = []

func set_tree_config(new_config: SkillTreeConfig) -> void:
	tree_config = new_config
	selected_node = null
	refresh()

func set_selected_node(node_data: SkillTreeNodeData) -> void:
	selected_node = node_data
	refresh()

func refresh() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if not is_instance_valid(tree_config):
		custom_minimum_size = Vector2(800.0, 600.0)
		update_search(search_query)
		return

	custom_minimum_size = tree_config.get_canvas_size(SLOT_SIZE)
	for y in range(tree_config.rows):
		for x in range(tree_config.columns):
			var grid_position := Vector2i(x, y)
			var node_data := tree_config.find_node_at(grid_position)
			var slot_button := Button.new()
			slot_button.set_meta(&"grid_position", grid_position)
			slot_button.position = tree_config.grid_to_canvas(grid_position)
			slot_button.size = SLOT_SIZE
			slot_button.clip_text = true
			slot_button.add_theme_font_size_override("font_size", 12)
			if is_instance_valid(node_data) and is_instance_valid(node_data.upgrade):
				slot_button.text = node_data.upgrade.upgrade_name
				slot_button.icon = node_data.upgrade.icon
				slot_button.expand_icon = true
				slot_button.tooltip_text = "%s\n%s\nCell: %s\nRight-click for actions" % [
					node_data.upgrade.upgrade_name,
					node_data.upgrade.upgrade_id,
					grid_position
				]
				if node_data == selected_node:
					slot_button.modulate = Color(0.45, 0.9, 1.0)
				slot_button.pressed.connect(_on_node_button_pressed.bind(node_data))
			else:
				slot_button.text = "+\n%d, %d" % [x, y]
				slot_button.modulate = Color(0.55, 0.55, 0.6, 0.75)
				slot_button.tooltip_text = "Place an upgrade at cell (%d, %d)" % [x, y]
				slot_button.pressed.connect(_on_empty_button_pressed.bind(grid_position))
			add_child(slot_button)
	update_search(search_query)

func get_placed_bounds() -> Rect2:
	var bounds := Rect2()
	for node_data in tree_config.nodes:
		if not is_instance_valid(node_data) or not is_instance_valid(node_data.upgrade):
			continue
		var slot := Rect2(tree_config.grid_to_canvas(node_data.grid_position), SLOT_SIZE)
		bounds = bounds.merge(slot) if bounds.has_area() else slot
	return bounds if bounds.has_area() else Rect2(Vector2.ZERO, custom_minimum_size)

func update_search(text: String) -> void:
	search_query = text.strip_edges()
	search_matches.clear()
	if is_instance_valid(tree_config) and not search_query.is_empty():
		for node_data in tree_config.nodes:
			if is_instance_valid(node_data) and is_instance_valid(node_data.upgrade):
				if node_data.upgrade.upgrade_name.findn(search_query) >= 0:
					search_matches.append(node_data)
	search_results_changed.emit(search_matches.size())
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.055, 0.065, 0.09), true)
	if not is_instance_valid(tree_config):
		return

	for child_node in tree_config.nodes:
		if not is_instance_valid(child_node) or not is_instance_valid(child_node.upgrade):
			continue
		var child_center: Vector2 = tree_config.grid_to_canvas(child_node.grid_position) + SLOT_SIZE * 0.5
		for prerequisite in child_node.prerequisites:
			var parent_node := tree_config.find_node_by_upgrade(prerequisite)
			if not is_instance_valid(parent_node):
				continue
			var parent_center: Vector2 = tree_config.grid_to_canvas(parent_node.grid_position) + SLOT_SIZE * 0.5
			var line_color := Color(0.3, 0.85, 1.0, 0.9)
			if child_node.requirement_mode == SkillTreeNodeData.RequirementMode.ALL:
				line_color = Color(0.95, 0.95, 1.0, 0.9)
			draw_line(parent_center, child_center, Color(0.0, 0.0, 0.0, 0.8), 7.0, true)
			draw_line(parent_center, child_center, line_color, 3.0, true)

	for node_data in search_matches:
		var slot_rect := Rect2(tree_config.grid_to_canvas(node_data.grid_position), SLOT_SIZE)
		draw_rect(slot_rect.grow(5.0), Color("ffdb52"), false, 3.0)

func _on_empty_button_pressed(grid_position: Vector2i) -> void:
	empty_cell_pressed.emit(grid_position)

func _on_node_button_pressed(node_data: SkillTreeNodeData) -> void:
	node_pressed.emit(node_data)
