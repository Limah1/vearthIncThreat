# res://src/ui/hud.gd
extends Control
class_name HUD

@onready var hp_bar: Control = $HealthBar
var _readout := ""
var _critical := false
var _pulse := 0.0
var _fraction := 1.0
var _housing: ViewportTexture
@onready var fps_label: Label = $FPSLabel

var planet: PlayerPlanet
var _refresh_in := 0.0
var _loss_tween: Tween


func _ready() -> void:
	preload("res://src/ui/terminal/vearth_theme.gd").apply(self)
	_housing = preload("res://src/ui/terminal/health_housing.gd").build(hp_bar)
	hp_bar.draw.connect(_draw_display)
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
	var current := "%d/%d" % [ceili(planet.hp), int(planet.max_hp)]
	var critical := planet.is_health_critical()
	var pulse := 0.0
	if critical and not (is_instance_valid(GameManager.combat_feedback) and GameManager.combat_feedback.reduce_flashes):
		pulse = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
	var fraction := clampf(float(planet.hp) / maxf(1.0, planet.max_hp), 0.0, 1.0)
	if fraction != _fraction or current != _readout or critical != _critical or pulse != _pulse:
		_fraction = fraction
		_readout = current
		_critical = critical
		_pulse = pulse
		hp_bar.queue_redraw()


func _on_planet_hp_lost(_previous_hp: float, _current_hp: float) -> void:
	if not visible:
		return
	_refresh_health()
	if _loss_tween and _loss_tween.is_running():
		return
	var tint := Color("cccccc")
	if is_instance_valid(GameManager.combat_feedback) and GameManager.combat_feedback.reduce_flashes:
		tint = Color.WHITE.lerp(tint, 0.4)
	hp_bar.modulate = tint
	_loss_tween = create_tween()
	_loss_tween.tween_property(hp_bar, "modulate", Color.WHITE, 0.28)


# Seven-segment masks, clockwise from the top with the middle segment last.
const DIGITS := [0x3f, 0x06, 0x5b, 0x4f, 0x66, 0x6d, 0x7d, 0x07, 0x7f, 0x6f]
const SEGMENTS := [
	[Vector2(1, 0), Vector2.RIGHT], [Vector2(4, 1), Vector2.DOWN],
	[Vector2(4, 5), Vector2.DOWN], [Vector2(1, 8), Vector2.RIGHT],
	[Vector2(0, 5), Vector2.DOWN], [Vector2(0, 1), Vector2.DOWN],
	[Vector2(1, 4), Vector2.RIGHT],
]


func _draw_display() -> void:
	hp_bar.draw_texture_rect(_housing, Rect2(Vector2.ZERO, hp_bar.size), false)
	var glass := Rect2(41, 17, 358, 64)
	hp_bar.draw_rect(glass, Color("090909").lerp(Color("333333"), _pulse))
	if _critical:
		hp_bar.draw_rect(glass, Color.WHITE, false, 2)
	for y in range(19, 80, 3):
		hp_bar.draw_line(Vector2(43, y), Vector2(397, y), Color(0, 0, 0, 0.16))
	var font := hp_bar.get_theme_default_font()
	hp_bar.draw_string(font, Vector2(53, 50), "HP", HORIZONTAL_ALIGNMENT_CENTER, 96, 25, Color.WHITE)
	hp_bar.draw_rect(Rect2(150, 24, 2, 35), Color("999999"))
	for i in range(24):
		var cell := Rect2(53 + i * 14, 65, 12, 8)
		hp_bar.draw_rect(cell, Color("373737"))
		var fill := clampf(_fraction * 24.0 - i, 0.0, 1.0)
		if fill > 0.0:
			cell.size.x *= fill
			hp_bar.draw_rect(cell, Color.WHITE)
	var pitch := minf(4.0, 190.0 / maxf(1.0, _readout.length() * 6.0))
	var origin := Vector2(roundf(275 - (_readout.length() * 3 - 1) * pitch), 41 - 4 * pitch)
	for character in _readout:
		if character == "/":
			for row in range(9):
				_led(origin + Vector2(4 - row * 0.5, row) * pitch, true)
		else:
			var mask: int = DIGITS[int(character)]
			for i in range(7):
				var start: Vector2 = SEGMENTS[i][0]
				var step: Vector2 = SEGMENTS[i][1]
				for dot in range(3):
					_led(origin + (start + step * dot) * pitch, (mask & (1 << i)) != 0)
		origin.x += pitch * 6


func _led(point: Vector2, lit: bool) -> void:
	var center := point.round()
	if lit:
		hp_bar.draw_circle(center, 7, Color(1, 1, 1, 0.10 + _pulse * 0.08))
		hp_bar.draw_circle(center, 3, Color(1, 1, 1, 0.32))
	hp_bar.draw_rect(Rect2(center - Vector2.ONE * 1.5, Vector2(3, 3)),
			Color.WHITE if lit else Color("303030"))
