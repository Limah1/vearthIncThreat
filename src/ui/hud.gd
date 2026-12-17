# res://src/ui/hud.gd
extends Control
class_name HUD

@onready var hp_bar: ProgressBar = $HealthBar
@onready var hp_label: Label = $HealthBar/Label
@onready var fps_label: Label = $FPSLabel

var planet: PlayerPlanet
var _refresh_in := 0.0
var _loss_tween: Tween


func _ready() -> void:
	GameManager.state_changed.connect(_on_state_changed)
	_on_state_changed(GameManager.current_state)


func _on_state_changed(state: int) -> void:
	visible = state == GameManager.GameState.PLAYING
	set_process(visible)
	set_process_unhandled_key_input(visible)
	_refresh_in = 0.0
	if visible:
		_bind_planet()
		_refresh_health()
	elif _loss_tween and _loss_tween.is_valid():
		_loss_tween.kill()
		hp_bar.modulate = Color.WHITE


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
	_bind_planet()
	_refresh_health()


func _bind_planet() -> void:
	var current_planet := GameManager.get_player_planet() as PlayerPlanet
	if planet == current_planet:
		return
	if is_instance_valid(planet) and planet.hp_lost.is_connected(_on_planet_hp_lost):
		planet.hp_lost.disconnect(_on_planet_hp_lost)
	planet = current_planet
	if is_instance_valid(planet):
		planet.hp_lost.connect(_on_planet_hp_lost)


func _refresh_health() -> void:
	if not is_instance_valid(planet):
		return
	hp_bar.max_value = planet.max_hp
	hp_bar.value = planet.hp
	hp_bar.theme_type_variation = &"Critical" if planet.is_health_critical() else &""
	hp_label.text = "HP    %d / %d" % [ceili(planet.hp), int(planet.max_hp)]


func _on_planet_hp_lost(_previous_hp: float, _current_hp: float) -> void:
	if not visible:
		return
	_refresh_health()
	if _loss_tween and _loss_tween.is_running():
		return
	var tint := Color("ff8b75") if planet.is_health_critical() else Color("ffc890")
	if is_instance_valid(GameManager.combat_feedback) and GameManager.combat_feedback.reduce_flashes:
		tint = Color.WHITE.lerp(tint, 0.4)
	hp_bar.modulate = tint
	_loss_tween = create_tween()
	_loss_tween.tween_property(hp_bar, "modulate", Color.WHITE, 0.28)
