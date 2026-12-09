extends Node3D
class_name UnitHealthBar

@onready var fill: MeshInstance3D = $Fill
@onready var amount: Label3D = $Amount

func set_health(current: float, maximum: float) -> void:
	var fraction := clampf(current / maximum, 0.0, 1.0) if maximum > 0.0 else 0.0
	fill.visible = fraction > 0.0
	fill.scale.x = maxf(fraction, 0.001)
	fill.position.x = -10.0 - 22.0 * (1.0 - fraction)
	amount.text = str(ceili(current))

func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		global_basis = camera.global_basis.orthonormalized()
