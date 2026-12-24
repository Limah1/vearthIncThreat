@tool
extends Barrier
class_name GridDefenseBlock

const ARMOR := preload("res://src/assets/3d/orbita/flight_armor.tres")

# The generic hull repaint would also replace the transparent field material.
func _apply_preview_visual() -> void:
	if not is_instance_valid(visual_3d):
		return
	var hull := visual_3d.get_node("Model/Hull") as MeshInstance3D
	var field := visual_3d.get_node("Model/Field") as MeshInstance3D
	var wrecked := hp <= 0.0 and not previewing
	hull.transparency = 0.35 if previewing else 0.0
	if wrecked:
		var wreck := StandardMaterial3D.new()
		wreck.albedo_color = WRECK_COLOR
		hull.material_override = wreck
	else:
		hull.material_override = ARMOR
	field.visible = not wrecked
	var charge := 0.55 if hp <= max_hp * 0.5 else 1.0
	field.set_instance_shader_parameter("charge", 0.42 if previewing else charge)
