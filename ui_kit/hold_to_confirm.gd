extends Control

signal hold_started
signal hold_canceled
signal confirmed

const FILL := Color(0.04, 0.71, 0.88, 0.36)
const EDGE := Color("66edff")

var duration_seconds := 1.5
var button: Button
var started_at: int
var progress := 0.0
var using_mouse := false
var confirmed_for_hold := false

func _init(target_button: Button) -> void:
	button = target_button
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	set_process_input(false)
	button.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.button_down.connect(begin)
	button.button_up.connect(cancel)
	button.focus_exited.connect(cancel)
	button.visibility_changed.connect(cancel)
	button.mouse_exited.connect(_on_mouse_exited)

func begin() -> void:
	if is_processing() or button.disabled or not button.is_visible_in_tree():
		return
	using_mouse = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	progress = 0.0
	started_at = Time.get_ticks_msec()
	set_process(true)
	set_process_input(using_mouse)
	hold_started.emit()

func cancel() -> void:
	var was_pending := is_processing() and not confirmed_for_hold
	set_process(false)
	set_process_input(false)
	confirmed_for_hold = false
	progress = 0.0
	queue_redraw()
	if was_pending:
		hold_canceled.emit()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		cancel()
	elif event is InputEventMouseMotion:
		var local_motion := button.make_input_local(event) as InputEventMouseMotion
		if not Rect2(Vector2.ZERO, button.size).has_point(local_motion.position):
			cancel()

func _on_mouse_exited() -> void:
	if using_mouse:
		cancel()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel()

func _process(_delta: float) -> void:
	if button.disabled or not button.is_visible_in_tree():
		cancel()
		return
	if using_mouse and (not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or not Rect2(Vector2.ZERO, button.size).has_point(button.get_local_mouse_position())):
		cancel()
		return
	if confirmed_for_hold:
		return
	# Confirm on the frame after the indicator fills so cancellation still wins.
	if progress >= 1.0:
		confirmed_for_hold = true
		progress = 0.0
		queue_redraw()
		confirmed.emit()
		return
	var elapsed_seconds := float(Time.get_ticks_msec() - started_at) / 1000.0
	progress = clampf(elapsed_seconds / duration_seconds, 0.0, 1.0) if duration_seconds > 0.0 else 1.0
	queue_redraw()

func _draw() -> void:
	if progress <= 0.0:
		return
	var width := (size.x - 16.0) * progress
	if button.theme_type_variation in [&"VearthPrimary", &"VearthMission"]:
		var rail_y := size.y - 10.0
		draw_rect(Rect2(8, rail_y, size.x - 16, 6), Color.BLACK)
		draw_rect(Rect2(8, rail_y + 1, width, 4), Color.WHITE)
		return
	if button.theme_type_variation == &"VearthWarning":
		# Keep the two lines of the launch key readable throughout the hold.
		var rail := Rect2(8, size.y - 13, size.x - 16, 8)
		draw_rect(rail, Color.BLACK)
		for i in 16:
			var cell := rail.size.x / 16.0
			var fill := clampf(progress * 16.0 - i, 0.0, 1.0)
			draw_rect(Rect2(rail.position + Vector2(1 + i * cell, 1), Vector2((cell - 2) * fill, 6)), Color("#ffda39"))
		return
	draw_rect(Rect2(8, 5, width, size.y - 10), FILL)
	draw_line(Vector2(8 + width, 6), Vector2(8 + width, size.y - 6), EDGE, 2.0)
