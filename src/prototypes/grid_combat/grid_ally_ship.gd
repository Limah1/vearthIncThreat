@tool
extends "res://src/prototypes/grid_combat/grid_armored.gd"

const CorvetteHull := preload("res://src/prototypes/grid_combat/retro_hull.gd")
const CorvetteVisual := preload("res://src/entities/visuals/barrier_3d.tscn")
const FighterVisual := preload("res://src/prototypes/grid_combat/ship_visual.tscn")
const Shapes := preload("res://src/prototypes/grid_combat/retro_silhouettes.gd")
static var _corvette_mesh: ArrayMesh
static var _fighter_mesh: ArrayMesh


func _ready() -> void:
	if visual_3d_scene == CorvetteVisual:
		visual_reference_size = CorvetteHull.REFERENCE_SIZE
	super._ready()


func _apply_visual_config() -> void:
	super._apply_visual_config()
	if not visual_3d:
		return
	if visual_3d_scene == FighterVisual:
		_fit_fighter()
		return
	if visual_3d_scene != CorvetteVisual:
		return
	if not _corvette_mesh:
		_corvette_mesh = CorvetteHull.new().corvette()
	var hull := visual_3d.get_node("Model/Nave") as MeshInstance3D
	hull.mesh = _corvette_mesh
	for nozzle in hull.get_children():
		if nozzle is MeshInstance3D and nozzle.mesh == ENGINE_PLUME:
			nozzle.position = Vector3(signf(nozzle.position.x) * CorvetteHull.ENGINE_X, 4.0, CorvetteHull.EXHAUST_Z)


func _fit_fighter() -> void:
	if not _fighter_mesh:
		_fighter_mesh = Shapes.new().fighter()
	var hull := visual_3d.get_node("Model/Hull") as MeshInstance3D
	hull.mesh = _fighter_mesh
	var box := _fighter_mesh.get_aabb()
	var unit := visual_reference_size.x / box.size.x
	hull.scale = Vector3(unit, 5.0, unit)
	hull.position.z = -box.get_center().z * unit
	# The delta has one central exhaust instead of two wing engines.
	for jet in hull.get_children():
		if jet is MeshInstance3D and jet.mesh == ENGINE_PLUME:
			if jet.name == &"EngineStarboard":
				jet.free()
				continue
			jet.scale = hull.scale.inverse()
			jet.position = Vector3(0, 0, box.end.z + 13.0 / unit)


func get_turret_aim_yaw() -> float:
	return world_yaw
