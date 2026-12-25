@tool
extends Barrier

const ARMOR_MATERIAL := preload("res://src/prototypes/grid_combat/retro_hardware.tres")
const ENGINE_PLUME := preload("res://src/assets/3d/orbita/engine_plume.tres")


func _apply_preview_visual() -> void:
	if not is_instance_valid(visual_3d):
		return
	var stage := BarrierConfig.wear_stage(hp / max_hp)
	# Turrets and placement markers have their own materials and state.
	for node in visual_3d.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.mesh == ENGINE_PLUME:
			part.visible = not previewing and stage < 3
			continue
		part.material_override = ARMOR_MATERIAL
		part.transparency = 0.4 if previewing else 0.0
		part.set_instance_shader_parameter(&"armor_wear", float(stage))
