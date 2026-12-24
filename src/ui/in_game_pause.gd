extends Control
class_name InGamePause

const PausePanel = preload("res://ui_kit/pause_panel.gd")
const VearthTheme := preload("res://src/ui/terminal/vearth_theme.gd")

@onready var pause_panel: PausePanel = $PausePanel


func _ready() -> void:
	_configure_terminal()
	pause_panel.resume_requested.connect(_resume_game)
	pause_panel.restart_requested.connect(GameManager.restart_current_level)
	pause_panel.quit_requested.connect(_quit_game)
	pause_panel.options_opened.connect(_refresh_options)
	pause_panel.options_panel.volume_changed.connect(_on_volume_changed)
	pause_panel.options_panel.fullscreen_toggled.connect(_on_fullscreen_toggled)


func _configure_terminal() -> void:
	# Keep the standalone kit and its demo independent from the game theme.
	VearthTheme.apply(pause_panel)
	$PausePanel/Background.color = Color(0, 0, 0, 0.76)
	var menu := pause_panel.menu
	menu.get_node("Badge").hide()
	menu.get_node("Spacer").hide()
	menu.get_node("TitleLabel").hide()

	for button in [pause_panel.resume_button, pause_panel.restart_button, pause_panel.options_button]:
		button.icon = null
		button.size_flags_horizontal = Control.SIZE_FILL
	pause_panel.resume_button.text = "RETOMAR   [ESC]"
	pause_panel.resume_button.theme_type_variation = &"VearthPrimary"
	pause_panel.options_button.text = "OPÇÕES"
	pause_panel.quit_button.text = "SAIR DO JOGO"
	pause_panel.quit_button.size_flags_horizontal = Control.SIZE_FILL
	pause_panel.quit_button.theme_type_variation = &"VearthWarning"

	var options := pause_panel.options_panel
	var options_title := options.get_node("OptionsTitle") as Label
	options_title.text = "VEARTH OS  /  OPÇÕES"
	VearthTheme.title_bar(options_title)
	options.volume_text = "VOLUME GERAL"
	options.get_node("VolumeSlider").accessibility_name = "Volume geral"
	options.get_node("FullscreenCheckbox").text = "TELA CHEIA"
	options.show_reduced_flashes = false
	var back := options.get_node("BackButton") as Button
	back.text = "VOLTAR   [ESC]"
	back.theme_type_variation = &"VearthPrimary"
	back.size_flags_horizontal = Control.SIZE_FILL


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and not event.echo:
		if GameManager.current_state == GameManager.GameState.PLAYING:
			get_viewport().set_input_as_handled()
			if visible and pause_panel.is_showing_options():
				pause_panel.show_pause_menu()
			elif visible:
				_resume_game()
			else:
				_pause_game()


func _pause_game() -> void:
	show()
	pause_panel.show_pause_menu()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _resume_game() -> void:
	hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _refresh_options() -> void:
	var master_bus := AudioServer.get_bus_index("Master")
	var volume := db_to_linear(AudioServer.get_bus_volume_db(master_bus)) if master_bus != -1 else 0.8
	var mode := DisplayServer.window_get_mode()
	var fullscreen := mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_FULLSCREEN
	pause_panel.options_panel.set_values(volume, fullscreen)


func _on_volume_changed(value: float) -> void:
	var master_bus := AudioServer.get_bus_index("Master")
	if master_bus != -1:
		AudioServer.set_bus_volume_db(master_bus, -80.0 if value <= 0.0001 else linear_to_db(value))


func _on_fullscreen_toggled(fullscreen: bool) -> void:
	var mode := DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(mode)


func _quit_game() -> void:
	GameManager.save_game()
	GameManager.request_shutdown()
