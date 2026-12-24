class_name ArsenalDrawer
extends PanelContainer

const MODEL := preload("res://GavetaArsenal.tscn")
const OPEN_BOTTOM := -22.0
const LIP := 12.0
const HANDLE_HEIGHT := 54.0

var surface := SubViewport.new()
var grip := Control.new()
var handle: Node3D
var travel := 0.0
var target := 0.0
var origin := 0.0
var press_y := 0.0
var speed := 0.0
var dragging := false
var moved := false
var closed := false
var slide: Tween


func _ready() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	surface.own_world_3d = true
	surface.transparent_bg = true
	surface.msaa_3d = Viewport.MSAA_4X
	surface.size = Vector2i(1440, 270)
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(surface)
	var model := MODEL.instantiate() as Node3D
	surface.add_child(model)
	handle = model.get_node("Puxador")
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.25
	camera.position = Vector3(0, 0.35, 5)
	surface.add_child(camera)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-32, -24, 0)
	key.light_energy = 2.2
	surface.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(18, 48, 0)
	fill.light_energy = 0.85
	surface.add_child(fill)

	# Keep the hit region out of the PanelContainer's layout.
	var mount := Node2D.new()
	add_child(mount)
	mount.add_child(grip)
	grip.add_to_group("placement_panels")
	grip.mouse_default_cursor_shape = Control.CURSOR_VSIZE
	grip.tooltip_text = "Arraste para cima ou para baixo. Clique para alternar."
	grip.gui_input.connect(_on_grip_input)
	resized.connect(_layout_grip)
	visibility_changed.connect(_visibility_changed)
	get_window().focus_exited.connect(_cancel_drag)
	_layout_grip()
	set_process(false)


func _draw() -> void:
	draw_texture_rect(surface.get_texture(), Rect2(0, -HANDLE_HEIGHT, size.x, size.y + HANDLE_HEIGHT), false)


func _layout_grip() -> void:
	grip.position = Vector2(size.x * 0.375, -HANDLE_HEIGHT)
	grip.size = Vector2(size.x * 0.25, HANDLE_HEIGHT + 6.0)
	if closed and not dragging and (not slide or not slide.is_running()):
		_move(_limit())
	queue_redraw()


func covers_handle(point: Vector2) -> bool:
	return grip.is_visible_in_tree() and (dragging or grip.get_global_rect().has_point(point))


func _limit() -> float:
	return size.y - OPEN_BOTTOM - LIP


func _move(distance: float) -> void:
	travel = distance
	position.y = get_parent_control().size.y + OPEN_BOTTOM - size.y + roundf(distance)


func _on_grip_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if slide:
				slide.kill()
			dragging = true
			moved = false
			press_y = get_global_mouse_position().y
			origin = travel
			target = travel
			speed = 0.0
			set_process(true)
		elif dragging:
			_track_pointer()
			_release()
		grip.accept_event()
	elif dragging and event is InputEventMouseMotion:
		_track_pointer()
		grip.accept_event()


func _track_pointer() -> void:
	var dy := get_global_mouse_position().y - press_y
	moved = moved or absf(dy) > 4.0
	target = clampf(origin + dy, 0.0, _limit())


func _process(delta: float) -> void:
	var previous := travel
	_move(lerpf(travel, target, 1.0 - exp(-20.0 * delta)))
	speed = (travel - previous) / maxf(delta, 0.001)
	# A little play in the red bar before the steel body catches up.
	handle.position.y = 0.8 - clampf((target - travel) * 0.002, -0.035, 0.035)
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_release()


func _release() -> void:
	var projected := target + clampf(speed * 0.055, -28.0, 28.0)
	_settle(projected >= _limit() * 0.5 if moved else not closed)


func _cancel_drag() -> void:
	if dragging:
		_settle(travel >= _limit() * 0.5)


func _visibility_changed() -> void:
	if not is_visible_in_tree():
		_cancel_drag()
	else:
		surface.render_target_update_mode = SubViewport.UPDATE_ONCE


func _settle(to_bottom: bool) -> void:
	dragging = false
	set_process(false)
	handle.position.y = 0.8
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	closed = to_bottom
	var stop := _limit() if closed else 0.0
	var fraction := absf(stop - travel) / _limit()
	var duration := (0.22 if closed else 0.29) * sqrt(fraction)
	var recoil := (3.0 if closed else -2.0) * sqrt(fraction)
	slide = create_tween()
	slide.tween_method(_move, travel, stop, maxf(duration, 0.04)).set_trans(
		Tween.TRANS_QUAD if closed else Tween.TRANS_SINE
	).set_ease(Tween.EASE_IN if closed else Tween.EASE_IN_OUT)
	slide.tween_method(_move, stop, stop - recoil, 0.045).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	slide.tween_method(_move, stop - recoil, stop, 0.065).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
