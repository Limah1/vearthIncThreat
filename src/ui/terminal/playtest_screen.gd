extends "res://src/ui/terminal/terminal_screen.gd"

var restarting := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 50
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	super()
	terminal.exit_upgrades.connect(_restart)
	terminal.upgrades.tool_caption = "REINICIAR TESTE"
	terminal.upgrades.show_menu_tab = false
	terminal.upgrades.tool_pressed.connect(_restart)
	terminal.upgrades.queue_redraw()
	GameManager.state_changed.connect(_state_changed)

func _input(event: InputEvent) -> void:
	if restarting or get_tree().paused:
		return
	# The viewport matches the full canvas. Forward once, even for releases
	# outside the CRT or while typing in its nested search box.
	get_viewport().set_input_as_handled()
	viewport.push_input(event, true)

func _restart() -> void:
	if restarting:
		return
	restarting = true
	GameManager.restart_current_level.call_deferred(true)

func _state_changed(state: int) -> void:
	if state != GameManager.GameState.UPGRADE_SCREEN:
		queue_free()
