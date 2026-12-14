extends Node3D
class_name UnitHealthBar

@onready var fill: MeshInstance3D = $Fill
@onready var amount: Label3D = $Amount

static var _critical: StandardMaterial3D

func set_health(current: float, maximum: float) -> void:
	var fraction := clampf(current / maximum, 0.0, 1.0) if maximum > 0.0 else 0.0
	if not _critical:
		_critical = fill.get_active_material(0).duplicate() as StandardMaterial3D
		_critical.albedo_color = Color("ff5e61")
	fill.material_override = _critical if fraction <= 0.25 else null
	amount.modulate = Color("ff9d8e") if fraction <= 0.25 else Color.WHITE
	fill.visible = fraction > 0.0
	fill.scale.x = maxf(fraction, 0.001)
	fill.position.x = -10.0 - 22.0 * (1.0 - fraction)
	amount.text = str(ceili(current))

func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		global_basis = camera.global_basis.orthonormalized()
