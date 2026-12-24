extends VBoxContainer

signal volume_changed(value: float)
signal fullscreen_toggled(enabled: bool)
signal reduced_flashes_toggled(enabled: bool)
signal back_requested

@export var show_reduced_flashes := false:
	set(enabled):
		show_reduced_flashes = enabled
		if is_node_ready():
			$ReducedFlashesCheckbox.visible = enabled

@export var reduced_flashes_text := "Reduce Flashes"
@export var volume_text := "Master volume":
	set(caption):
		volume_text = caption
		if is_node_ready():
			_update_volume_label()


func _ready() -> void:
	$ReducedFlashesCheckbox.visible = show_reduced_flashes
	$ReducedFlashesCheckbox.text = reduced_flashes_text
	_update_volume_label()
	$VolumeSlider.value_changed.connect(_on_volume_changed)
	$FullscreenCheckbox.toggled.connect(fullscreen_toggled.emit)
	$ReducedFlashesCheckbox.toggled.connect(reduced_flashes_toggled.emit)
	$BackButton.pressed.connect(back_requested.emit)


func set_values(volume: float, fullscreen: bool, reduced_flashes: bool = false) -> void:
	$VolumeSlider.set_value_no_signal(volume)
	$FullscreenCheckbox.set_pressed_no_signal(fullscreen)
	$ReducedFlashesCheckbox.set_pressed_no_signal(reduced_flashes)
	_update_volume_label()


func focus_default() -> void:
	$VolumeSlider.grab_focus()


func _on_volume_changed(value: float) -> void:
	_update_volume_label()
	volume_changed.emit(value)


func _update_volume_label() -> void:
	$VolumeLabel.text = "%s   %d%%" % [volume_text, roundi($VolumeSlider.value * 100.0)]
