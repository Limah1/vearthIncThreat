extends TextureRect

# Render the same physical console within the existing upgrades page. The
# level retains its camera, mission-selection controls and game state.
const Terminal := preload("res://src/ui/terminal/menu.gd")
var viewport := SubViewport.new()
var terminal: Terminal

func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	viewport.own_world_3d = true
	viewport.handle_input_locally = true
	add_child(viewport)
	resized.connect(_resize)
	_resize()
	texture = viewport.get_texture()
	var scene := load("res://src/ui/terminal/menu_sala.tscn") as PackedScene
	terminal = scene.instantiate() as Terminal
	terminal.start_in_upgrades = true
	viewport.add_child(terminal)
	visibility_changed.connect(_sync_rendering)
	_sync_rendering()

func _resize() -> void:
	viewport.size = Vector2i(size).maxi(2)

func _sync_rendering() -> void:
	if not is_inside_tree() or not terminal.is_inside_tree():
		return
	var active := is_visible_in_tree()
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if active else SubViewport.UPDATE_DISABLED
	var raster := terminal.upgrades.get_viewport() as SubViewport
	raster.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if not active:
		terminal.upgrades.cancel_pointer()
		terminal.upgrades.search.release_focus()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		if event is InputEventMouseButton and event.pressed:
			grab_focus()
		# GUI events are already local to this rectangle.
		viewport.push_input(event, true)
		accept_event()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event is InputEventMouse:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_F and event.is_command_or_control_pressed():
		grab_focus()
	if not has_focus() and not terminal.upgrades.search.has_focus():
		return
	get_viewport().set_input_as_handled()
	viewport.push_input(event, true)
