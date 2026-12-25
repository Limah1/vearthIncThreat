extends RefCounted

const Shapes := preload("res://src/prototypes/grid_combat/retro_silhouettes.gd")
const Part := Shapes.Part
const MATERIAL := Shapes.MATERIAL
static var _meshes: Dictionary[String, ArrayMesh] = {}


# Run before the feedback script binds its moving parts and before hover/preview
# meshes are collected. Keep the prefab's aim pivot, muzzle and animation anchors.
static func install(visual: Node3D, kind: String) -> bool:
	var pivot := visual.get_node("AimPivot") as Node3D
	var muzzle := pivot.get_node("Muzzle") as Node3D
	var units: Vector3
	match kind:
		"defense_blaster":
			var pod := pivot.get_node("Right") as Node3D
			units = Vector3(pod.position.x / 1.69, pod.position.y / 3.11, muzzle.position.z / 5.93)
			_replace(pivot, "Left", kind, Part.BARREL, units)
			_replace(pivot, "Right", kind, Part.BARREL, units)
		"laser_turret":
			var scale_xz := muzzle.position.z / 6.45
			units = Vector3(scale_xz, muzzle.position.y / 3.42, scale_xz)
		"turret_miner":
			units = Vector3(6.0, muzzle.position.y / 4.75, 6.0)
			_replace(pivot, "Drum", kind, Part.DRUM, units)
		_:
			return false
	_replace(visual, "Socket", kind, Part.SOCKET, units)
	_replace(pivot, "Body", kind, Part.BODY, units)
	return true


static func _replace(parent: Node3D, label: String, kind: String, part: Shapes.Part, units: Vector3) -> void:
	var original := parent.get_node(NodePath(label)) as Node3D
	var anchor := Node3D.new()
	anchor.transform = original.transform
	original.free()
	anchor.name = label
	parent.add_child(anchor)
	var key := "%s/%d" % [kind, part]
	if not _meshes.has(key):
		var generator := Shapes.new()
		match kind:
			"defense_blaster": _meshes[key] = generator.double_blaster(part)
			"laser_turret": _meshes[key] = generator.laser_tower(part)
			"turret_miner": _meshes[key] = generator.mine_launcher(part)
	var piece := MeshInstance3D.new()
	piece.mesh = _meshes[key]
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.material_override = MATERIAL
	piece.scale = units
	if part == Part.DRUM:
		# The lab mesh already includes its resting tilt. Animate around the
		# original hinge without applying the prefab's rest transform twice.
		piece.transform = anchor.transform.affine_inverse() * piece.transform
	anchor.add_child(piece)
