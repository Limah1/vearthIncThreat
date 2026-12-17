extends Control

const DURATION_MS := 1500
const FILL := Color(0.04, 0.71, 0.88, 0.36)
const EDGE := Color("66edff")

var button: Button
var confirmed: Callable
var started_at: int
var progress := 0.0
var using_mouse := false

func _init(target: Button, action: Callable) -> void:
	button = target
	confirmed = action
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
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

func cancel() -> void:
	set_process(false)
	progress = 0.0
	queue_redraw()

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
	if using_mouse and (not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or not button.get_global_rect().has_point(button.get_global_mouse_position())):
		cancel()
		return
	progress = minf(1.0, float(Time.get_ticks_msec() - started_at) / DURATION_MS)
	queue_redraw()
	if progress >= 1.0:
		set_process(false)
		await get_tree().process_frame
		if progress >= 1.0 and not button.disabled and button.is_visible_in_tree():
			cancel()
			confirmed.call()

func _draw() -> void:
	if progress <= 0.0:
		return
	var width := (size.x - 16.0) * progress
	draw_rect(Rect2(8, 5, width, size.y - 10), FILL)
	draw_line(Vector2(8 + width, 6), Vector2(8 + width, size.y - 6), EDGE, 2.0)
