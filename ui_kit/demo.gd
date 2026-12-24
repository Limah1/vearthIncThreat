extends Control

const HoldToConfirm := preload("res://ui_kit/hold_to_confirm.gd")

@onready var _pause_panel = %PausePanel
@onready var _pause_button: Button = %PauseButton
@onready var _hold_button: Button = %HoldButton
@onready var _volume_bar: ProgressBar = %Volume
@onready var _options_summary: Label = %OptionsSummary
@onready var _status: Label = %Status

var _volume := 0.8
var _fullscreen := false
var _reduced_flashes := false
var _confirmations := 0


func _ready() -> void:
	var hold := HoldToConfirm.new(_hold_button)
	hold.confirmed.connect(_on_hold_confirmed)
	_pause_button.pressed.connect(_open_pause)
	_pause_panel.resume_requested.connect(_close_pause.bind("Resumed"))
	_pause_panel.restart_requested.connect(_close_pause.bind("Restart requested"))
	_pause_panel.quit_requested.connect(_close_pause.bind("Quit requested"))

	var options = _pause_panel.options_panel
	options.show_reduced_flashes = true
	options.set_values(_volume, _fullscreen, _reduced_flashes)
	options.volume_changed.connect(_on_volume_changed)
	options.fullscreen_toggled.connect(_on_fullscreen_toggled)
	options.reduced_flashes_toggled.connect(_on_reduced_flashes_toggled)
	_update_option_samples()
	_pause_button.grab_focus()


func _open_pause() -> void:
	_pause_panel.show()
	_pause_panel.show_pause_menu()


func _close_pause(message: String) -> void:
	_pause_panel.hide()
	_pause_button.grab_focus()
	_status.text = message


func _on_hold_confirmed() -> void:
	_confirmations += 1
	_status.text = "Hold confirmations: %d" % _confirmations


func _on_volume_changed(value: float) -> void:
	_volume = value
	_update_option_samples()


func _on_fullscreen_toggled(enabled: bool) -> void:
	_fullscreen = enabled
	_update_option_samples()


func _on_reduced_flashes_toggled(enabled: bool) -> void:
	_reduced_flashes = enabled
	_update_option_samples()


func _update_option_samples() -> void:
	_volume_bar.value = _volume
	var fullscreen := "On" if _fullscreen else "Off"
	var reduced_flashes := "On" if _reduced_flashes else "Off"
	_options_summary.text = "Fullscreen %s · Reduced flashes %s" % [fullscreen, reduced_flashes]
