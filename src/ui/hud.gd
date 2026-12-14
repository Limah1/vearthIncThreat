# res://src/ui/hud.gd
extends Control
class_name HUD

@onready var hp_bar: ProgressBar = $HealthBar
@onready var hp_label: Label = $HealthBar/Label
@onready var fps_label: Label = $FPSLabel

var planet: PlayerPlanet
var _refresh_in := 0.0


func _ready() -> void:
	GameManager.state_changed.connect(_on_state_changed)
	_on_state_changed(GameManager.current_state)


func _on_state_changed(state: int) -> void:
	visible = state == GameManager.GameState.PLAYING
	set_process(visible)
	set_process_unhandled_key_input(visible)
	_refresh_in = 0.0


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F:
		fps_label.visible = not fps_label.visible
		_refresh_in = 0.0
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_refresh_in -= delta
	if _refresh_in > 0.0:
		return
	_refresh_in = 0.1
	if fps_label.visible:
		fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	if not is_instance_valid(planet):
		planet = GameManager.get_player_planet() as PlayerPlanet
	if is_instance_valid(planet):
		hp_bar.max_value = planet.max_hp
		hp_bar.value = planet.hp
		hp_bar.theme_type_variation = &"Critical" if hp_bar.ratio <= 0.25 else &""
		hp_label.text = "HP    %d / %d" % [ceili(planet.hp), int(planet.max_hp)]
