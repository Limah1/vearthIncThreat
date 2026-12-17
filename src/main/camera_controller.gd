# res://src/main/camera_controller.gd
extends Camera3D
class_name CameraController

@export var height_step: float = 15.0
@export var transition_duration: float = 2.5
@export var grid_pullback: float = 350.0
@export var base_height: float = 25.0

var target_height: float = 25.0

func _ready() -> void:
	target_height = base_height
	current = true
	
	# Connect to camera fly-to-zone animation event
	get_node("/root/GameManager").trigger_camera_animation.connect(_on_trigger_camera_animation)

func _on_trigger_camera_animation() -> void:
	_animate_pullback(height_step * 10.0)

func play_grid_expansion() -> void:
	_animate_pullback(grid_pullback)

func _animate_pullback(distance: float) -> void:
	GameManager.change_state(GameManager.GameState.TRANSITION)
	# The orthographic view changes with size, not altitude.
	var target_size := size + distance
	
	var tween = create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN_OUT)
	# Interpolate size instead of position.y
	tween.tween_property(self, "size", target_size, transition_duration)
	tween.finished.connect(_on_transition_finished)

func _on_transition_finished() -> void:
	if GameManager.current_state == GameManager.GameState.TRANSITION:
		GameManager.change_state(GameManager.get_initial_game_state())
