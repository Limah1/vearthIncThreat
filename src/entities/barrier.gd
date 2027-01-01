@tool
extends Area2D
class_name Barrier

const DamageSystemScript = preload("res://src/core/damage_system.gd")

signal health_changed(current_hp: float, maximum_hp: float)
signal deployment_changed(world_position: Vector2)

const DEFAULT_CONFIG_PATH: String = "res://src/resources/barriers/BarrierConfig.tres"
const TURRET_GAP: float = 2.0
const MAX_TURRET_RADIUS: float = 7.0
const TURRET_SLOT_CLICK_RADIUS: float = 12.0
const PLAYFIELD_Y: float = 0.0
const HULL_PAINT := preload("res://src/assets/3d/orbita/orbital_paint.tres")
const WRECK_COLOR := Color(0.34, 0.34, 0.34)

@export var barrier_config: BarrierConfig
@export var visual_reference_size := Vector2(90, 190)
@export var hull_tint := Color.WHITE
@export var hull_paint: StandardMaterial3D = HULL_PAINT
@export var turret_visual_scale: float = 1.0
@export var visual_3d_scene: PackedScene
@export var turret_scene: PackedScene

var max_hp: float = 10.0
var hp: float = 10.0
var active: bool = false
var unlocked: bool = false
var placed: bool = true
var previewing: bool = false
## 3D height shared by planet, spawn actors, and barrier placement plane.
var world_plane_y: float = PLAYFIELD_Y
var world_yaw: float = 0.0
var visual_3d: Node3D = null
var _install_tween: Tween
var _install_model: Node3D
var _install_base_scale := Vector3.ONE
var turrets: Array[Node3D] = []
var mount_spot_visuals: Array[MeshInstance3D] = []
## Reference-space positions until the scaled visual takes over. Save files use these indices.
@export var mount_slot_offsets: Array[Vector2] = [
	Vector2(-28, -30), Vector2(28, 30), Vector2(28, -30), Vector2(-28, 30)
]
var mount_spots_visible: bool = false
var _preview_mount_slot: int = -1

@onready var collision_shape: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	if Engine.is_editor_hint():
		_load_default_config()
		_apply_config()
		queue_redraw()
		return
	add_to_group("barrier")
	add_to_group("ally_ship")
	GameManager.register_barrier(self)
	_load_default_config()

	_apply_config()
	# 2D authoring maps X/Y to 3D X/Z. Invert 2D rotation so the 3D yaw
	# matches the direction seen in the 2D editor.
	world_yaw = -global_rotation
	# Barriers are authored directly in each AllyShips level scene. Turret unlock
	# controls preparation mode; barrier visibility is no longer upgrade-gated.
	_set_unlocked(true)
	call_deferred("_add_visual_to_scene")

func _load_default_config() -> void:
	if barrier_config:
		return
	var default_resource: Resource = load(DEFAULT_CONFIG_PATH)
	if default_resource is BarrierConfig:
		barrier_config = default_resource as BarrierConfig

func _draw() -> void:
	if not Engine.is_editor_hint() or not barrier_config:
		return
	var half_size: Vector2 = barrier_config.size * 0.5
	var footprint := Rect2(-half_size, barrier_config.size)
	draw_rect(footprint, Color(0.12, 0.65, 0.95, 0.18), true)
	draw_rect(footprint, Color(0.12, 0.65, 0.95, 0.9), false, 2.0)
	for slot_index in mount_slot_offsets.size():
		draw_circle(get_mount_slot_offset(slot_index), 9.0, Color(0.38, 0.4, 0.44, 0.9))

func _exit_tree() -> void:
	if not Engine.is_editor_hint() and is_instance_valid(GameManager):
		GameManager.unregister_barrier(self)

func _apply_config() -> void:
	if not barrier_config:
		return

	max_hp = maxf(barrier_config.max_hp, 1.0)
	hp = max_hp

	if collision_shape:
		var rectangle := collision_shape.shape as RectangleShape2D
		if not rectangle:
			rectangle = RectangleShape2D.new()
			collision_shape.shape = rectangle
		rectangle.size = barrier_config.size

func _add_visual_to_scene() -> void:
	if visual_3d or not visual_3d_scene:
		return
	var current_scene = get_tree().current_scene
	if not current_scene:
		return

	visual_3d = visual_3d_scene.instantiate() as Node3D
	if not visual_3d:
		return
	current_scene.add_child(visual_3d)
	visual_3d.name = "BarrierVisual"
	mount_spot_visuals.clear()
	for slot_index in range(mount_slot_offsets.size()):
		var mount_spot := visual_3d.find_child("MountSpot%d" % slot_index, true, false) as MeshInstance3D
		if mount_spot:
			mount_spot_visuals.append(mount_spot)
	_apply_visual_config()
	_capture_mount_slot_offsets()
	_sync_mount_spot_visuals()
	_sync_visual_transform()
	visual_3d.visible = unlocked and (placed or previewing)
	_apply_preview_visual()

func _apply_visual_config() -> void:
	if not visual_3d or not barrier_config:
		return
	var mount_height := barrier_config.depth * 0.5
	var model := visual_3d.get_node_or_null("Model") as Node3D
	var mounts := visual_3d.get_node_or_null("MountSpots") as Node3D
	if model and mounts:
		var size := barrier_config.size
		model.scale = Vector3(size.x / visual_reference_size.x, barrier_config.depth / 8.0, size.y / visual_reference_size.y)
		mounts.scale = Vector3(model.scale.x, 1.0, model.scale.z)
	if model:
		for part in model.find_children("*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for slot_index in range(mount_spot_visuals.size()):
		var mount_position := mount_spot_visuals[slot_index].position
		mount_position.y = mount_height + 0.5
		mount_spot_visuals[slot_index].position = mount_position

func _sync_visual_transform() -> void:
	if visual_3d:
		# Gameplay uses XZ plane: 2D X/Y maps to 3D X/Z.
		visual_3d.global_position = Vector3(global_position.x, world_plane_y, global_position.y)
		visual_3d.global_rotation = Vector3(0.0, world_yaw, 0.0)
	_sync_turret_transforms()

func set_deployment_position(world_position: Vector2) -> void:
	set_deployment_world_position(Vector3(world_position.x, world_plane_y, world_position.y))

func set_deployment_world_position(world_position: Vector3) -> void:
	set_deployment_world_transform(world_position, world_yaw)

func set_deployment_world_transform(world_position: Vector3, yaw: float) -> void:
	if not unlocked:
		return
	world_plane_y = world_position.y
	world_yaw = wrapf(yaw, -PI, PI)
	global_position = Vector2(world_position.x, world_position.z)
	global_rotation = -world_yaw
	_sync_visual_transform()
	GameManager.update_avoidance_obstacle(self)
	deployment_changed.emit(global_position)

func set_placed(value: bool) -> void:
	if value and not placed:
		hp = max_hp
	placed = value
	if placed:
		previewing = false
	_sync_placement_state()

func set_preview(value: bool) -> void:
	if value:
		_stop_install_feedback()
	previewing = value
	_sync_placement_state()
	_apply_preview_visual()

func play_install_feedback() -> void:
	_stop_install_feedback()
	if not is_instance_valid(visual_3d):
		return
	_install_model = visual_3d.get_node_or_null("Model") as Node3D
	if not is_instance_valid(_install_model):
		return
	_install_base_scale = _install_model.scale
	_install_model.scale = _install_base_scale * 0.94
	_install_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_install_tween.tween_property(_install_model, "scale", _install_base_scale * 1.05, 0.07)
	_install_tween.tween_property(_install_model, "scale", _install_base_scale, 0.11)
	_install_tween.finished.connect(func() -> void: _install_model = null)


func _stop_install_feedback() -> void:
	if _install_tween and _install_tween.is_running():
		_install_tween.kill()
	if is_instance_valid(_install_model):
		_install_model.scale = _install_base_scale
	_install_model = null


func _sync_placement_state() -> void:
	active = unlocked and placed and not previewing and hp > 0.0
	if collision_shape:
		collision_shape.disabled = not active
	if visual_3d:
		visual_3d.visible = unlocked and (placed or previewing)
	for turret in turrets:
		if is_instance_valid(turret) and turret.has_method("set_deployment_active"):
			turret.set_deployment_active(active)
			if turret is DefenseBlaster:
				turret.set_wrecked(placed and hp <= 0.0 and not previewing)
	if is_inside_tree():
		GameManager.update_avoidance_obstacle(self)
	_sync_mount_spot_visuals()

func _apply_preview_visual() -> void:
	if not visual_3d:
		return
	var model := visual_3d.get_node_or_null("Model")
	if not model:
		return
	var overlay: StandardMaterial3D = hull_paint
	if previewing:
		overlay = hull_paint.duplicate() as StandardMaterial3D
		overlay.albedo_color = Color(0.65, 0.9, 1.0, 0.65)
		overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	elif hp <= 0.0:
		overlay = StandardMaterial3D.new()
		overlay.albedo_color = WRECK_COLOR
	elif hp <= max_hp * 0.5:
		overlay = hull_paint.duplicate() as StandardMaterial3D
		overlay.albedo_color = Color(0.76, 0.55, 0.47)
	elif hull_tint != Color.WHITE:
		overlay = hull_paint.duplicate() as StandardMaterial3D
		overlay.albedo_color = hull_tint
	for part in model.find_children("*", "MeshInstance3D", true, false):
		var surface := part as MeshInstance3D
		if surface.mesh == preload("res://src/assets/3d/orbita/engine_plume.tres"):
			surface.visible = not previewing and hp > 0.0
		elif surface.get_script() == preload("res://src/prototypes/grid_combat/ship_hull.gd") and overlay == hull_paint:
			surface.material_override = preload("res://src/assets/3d/orbita/flight_armor.tres")
		else:
			surface.material_override = preload("res://src/assets/3d/orbita/turret_armor.tres") if overlay == HULL_PAINT else overlay

func contains_world_point(world_point: Vector2, padding: float = 0.0) -> bool:
	if not barrier_config:
		return false
	var local_point: Vector2 = (world_point - global_position).rotated(world_yaw)
	var half_size := barrier_config.size * 0.5
	return absf(local_point.x) <= half_size.x + padding and absf(local_point.y) <= half_size.y + padding

## All fixed mount spots use the same footprint size.
func get_turret_radius() -> float:
	return MAX_TURRET_RADIUS

func get_turret_height() -> float:
	if not barrier_config:
		return world_plane_y + 4.5
	# Barrier mesh is centered on Y; place the 3-unit turret prism flush on its top face.
	return world_plane_y + barrier_config.depth * 0.5 + 1.5

func add_turret_at(world_position: Vector2) -> Node3D:
	if not active or not turret_scene or turrets.size() >= mount_slot_offsets.size():
		return null
	var turret := turret_scene.instantiate() as Node3D
	if not turret:
		return null
	var current_scene := get_tree().current_scene
	if not current_scene:
		turret.queue_free()
		return null
	current_scene.add_child(turret)
	if not attach_turret(turret, world_position):
		turret.queue_free()
		return null
	return turret

func attach_turret(turret: Node3D, world_position: Vector2) -> bool:
	if not active or not is_instance_valid(turret) or turrets.size() >= mount_slot_offsets.size():
		return false
	var slot_index: int = _find_mount_slot_index(world_position)
	if slot_index < 0:
		return false
	var local_point := get_mount_slot_offset(slot_index)
	var radius := get_turret_radius()

	if not turret.get_parent():
		var current_scene := get_tree().current_scene
		if not current_scene:
			return false
		current_scene.add_child(turret)
	turrets.append(turret)
	if turret.has_method("assign_to_barrier"):
		turret.assign_to_barrier(self, local_point, radius)
	if turret.has_method("set_preview"):
		turret.set_preview(false)
	_sync_turret_transforms()
	_sync_mount_spot_visuals()
	return true

func move_turret_to(turret: Node3D, world_position: Vector2) -> bool:
	if not turrets.has(turret):
		return false
	var slot_index: int = _find_mount_slot_index(world_position, turret)
	if slot_index < 0:
		return false
	var local_point := get_mount_slot_offset(slot_index)
	if turret.has_method("set_barrier_offset"):
		turret.set_barrier_offset(local_point)
	else:
		var placement: Vector2 = get_world_position_for_local_offset(local_point)
		turret.global_position = Vector3(placement.x, get_turret_height(), placement.y)
	_sync_mount_spot_visuals()
	return true

func remove_turret(turret: Node3D) -> void:
	if not turrets.has(turret):
		return
	turrets.erase(turret)
	if is_instance_valid(turret):
		turret.queue_free()
	_sync_mount_spot_visuals()

func clear_turrets() -> void:
	for turret in turrets:
		if is_instance_valid(turret):
			turret.queue_free()
	turrets.clear()
	_sync_mount_spot_visuals()

func get_world_position_for_local_offset(local_offset: Vector2) -> Vector2:
	return global_position + local_offset.rotated(-world_yaw)

func get_turret_aim_yaw() -> float:
	return 0.0

func get_mount_slot_offset(slot_index: int) -> Vector2:
	if slot_index < 0 or slot_index >= mount_slot_offsets.size():
		return Vector2.ZERO
	# The editor and same-frame layout restores run before the deferred 3D scene exists.
	if not is_instance_valid(visual_3d) and barrier_config:
		return mount_slot_offsets[slot_index] * (barrier_config.size / visual_reference_size)
	return mount_slot_offsets[slot_index]

func has_available_mount() -> bool:
	return active and turrets.size() < mount_slot_offsets.size()

func get_available_mount_world_position_near(world_position: Vector2) -> Variant:
	if not has_available_mount():
		return null
	var slot_index: int = _find_mount_slot_index(world_position)
	if slot_index < 0:
		return null
	return get_world_position_for_local_offset(get_mount_slot_offset(slot_index))

func set_mount_spots_visible(value: bool) -> void:
	mount_spots_visible = value
	_sync_mount_spot_visuals()

func set_preview_mount_slot(slot_index: int) -> void:
	if _preview_mount_slot == slot_index:
		return
	_preview_mount_slot = slot_index
	_sync_mount_spot_visuals()

## Called only after the pointer has hit this ship's footprint.
func get_hover_mount_slot(world_position: Vector2) -> int:
	return _find_mount_slot_index(world_position, null, true)

func _find_mount_slot_index(world_position: Vector2, ignored_turret: Node3D = null, snap_to_nearest := false) -> int:
	var nearest_index: int = -1
	var nearest_distance_squared: float = INF
	for slot_index in range(mount_slot_offsets.size()):
		if _is_mount_slot_occupied(slot_index, ignored_turret):
			continue
		var slot_position: Vector2 = get_world_position_for_local_offset(get_mount_slot_offset(slot_index))
		var distance_squared: float = world_position.distance_squared_to(slot_position)
		if distance_squared > nearest_distance_squared:
			continue
		if not snap_to_nearest:
			var click_radius := TURRET_SLOT_CLICK_RADIUS
			if slot_index < mount_spot_visuals.size():
				var spot := mount_spot_visuals[slot_index]
				var bounds := spot.get_aabb().size * spot.global_transform.basis.get_scale().abs()
				click_radius = maxf(click_radius, maxf(bounds.x, bounds.z) * 0.5)
			if distance_squared > click_radius * click_radius:
				continue
		nearest_distance_squared = distance_squared
		nearest_index = slot_index
	return nearest_index

func _is_mount_slot_occupied(slot_index: int, ignored_turret: Node3D = null) -> bool:
	if slot_index < 0 or slot_index >= mount_slot_offsets.size():
		return true
	var slot_offset := get_mount_slot_offset(slot_index)
	for turret in turrets:
		if turret == ignored_turret or not is_instance_valid(turret):
			continue
		var turret_offset: Variant = turret.get("local_offset")
		if turret_offset is Vector2 and (turret_offset as Vector2).is_equal_approx(slot_offset):
			return true
	return false

func _capture_mount_slot_offsets() -> void:
	if not is_instance_valid(visual_3d) or mount_spot_visuals.is_empty():
		return
	mount_slot_offsets.clear()
	for spot in mount_spot_visuals:
		if is_instance_valid(spot):
			var local_position := visual_3d.to_local(spot.global_position)
			mount_slot_offsets.append(Vector2(local_position.x, local_position.z))

func _sync_mount_spot_visuals() -> void:
	for slot_index in range(mount_spot_visuals.size()):
		var spot := mount_spot_visuals[slot_index]
		if is_instance_valid(spot):
			spot.visible = mount_spots_visible and active and slot_index != _preview_mount_slot and not _is_mount_slot_occupied(slot_index)

func _sync_turret_transforms() -> void:
	for turret in turrets:
		if is_instance_valid(turret) and turret.has_method("sync_from_barrier"):
			turret.sync_from_barrier()

func _set_unlocked(value: bool) -> void:
	unlocked = value
	if unlocked:
		hp = max_hp
	_sync_placement_state()
	health_changed.emit(hp, max_hp)

func receive_damage(amount: float, source_team: int, local_hits: PackedVector2Array = PackedVector2Array()) -> bool:
	if source_team != DamageSystemScript.Team.ENEMY:
		return false
	_apply_damage(amount, local_hits)
	return true

func receive_hit_at(amount: float, source_team: int, point: Vector3) -> bool:
	var local_hit := (Vector2(point.x, point.z) - global_position).rotated(world_yaw)
	return receive_damage(amount, source_team, PackedVector2Array([local_hit]))

func _hull_contact(point: Vector2) -> Vector2:
	var half_size := barrier_config.size * 0.5
	var closest := point.clamp(-half_size, half_size)
	# A moving hull can already overlap the attacker at the start of the step.
	if closest == point:
		var gap := half_size - point.abs()
		var axis := 0 if gap.x < gap.y else 1
		closest[axis] = half_size[axis] if point[axis] >= 0.0 else -half_size[axis]
	return closest

func take_damage(amount: float) -> void:
	# Compatibility for older enemy sources.
	receive_damage(amount, DamageSystemScript.Team.ENEMY)

func _apply_damage(amount: float, local_hits: PackedVector2Array) -> void:
	if not active or amount <= 0.0:
		return

	var previous_hp := hp
	# Swarms apply fractions of damage every frame. Never round per contact.
	if barrier_config:
		amount *= barrier_config.damage_factor()
	hp = maxf(hp - amount, 0.0)
	if hp <= 0.0:
		_sync_placement_state()
	if BarrierConfig.wear_stage(previous_hp / max_hp) != BarrierConfig.wear_stage(hp / max_hp):
		_apply_preview_visual()
	health_changed.emit(hp, max_hp)
	if local_hits.is_empty() or not barrier_config:
		GameManager.combat_feedback.pulse(get_world_position(), Color("ff7355"), 28.0, 0.22)
		return
	for point in local_hits:
		var contact := global_position + _hull_contact(point).rotated(-world_yaw)
		GameManager.combat_feedback.pulse(Vector3(contact.x, world_plane_y, contact.y), Color("ff7355"), 28.0, 0.22)

func restore_defense() -> void:
	if not unlocked or not placed:
		return
	hp = max_hp
	_sync_placement_state()
	_apply_preview_visual()
	health_changed.emit(hp, max_hp)

func contains_collision(hit_position: Vector3, impact_radius: float = 0.0) -> bool:
	if not active or not barrier_config:
		return false

	var point: Vector2 = (Vector2(hit_position.x, hit_position.z) - global_position).rotated(world_yaw)
	var half_size := barrier_config.size * 0.5
	var closest := Vector2(
		clampf(point.x, -half_size.x, half_size.x),
		clampf(point.y, -half_size.y, half_size.y)
	)
	if point.distance_squared_to(closest) > impact_radius * impact_radius:
		return false
	return true

## First contact of a moving disc with the hull. 1.0 leaves the path unchanged.
func sweep_circle_fraction(start: Vector2, end: Vector2, radius: float) -> float:
	if not active or not barrier_config:
		return 1.0
	var origin := (start - global_position).rotated(world_yaw)
	var motion := (end - start).rotated(world_yaw)
	var half_size := barrier_config.size * 0.5
	if origin.distance_squared_to(origin.clamp(-half_size, half_size)) <= radius * radius:
		return 0.0
	var first := 1.0
	# Each face is offset by the disc radius. Quarter circles join the faces.
	for axis in range(2):
		if is_zero_approx(motion[axis]):
			continue
		var plane: float = -signf(motion[axis]) * (half_size[axis] + radius)
		var t: float = (plane - origin[axis]) / motion[axis]
		if t >= 0.0 and t < first and absf(origin[1 - axis] + t * motion[1 - axis]) <= half_size[1 - axis]:
			first = t
	for corner: Vector2 in [half_size, -half_size, Vector2(half_size.x, -half_size.y), Vector2(-half_size.x, half_size.y)]:
		var hit := Geometry2D.segment_intersects_circle(origin, origin + motion, corner, radius)
		if hit >= 0.0:
			first = minf(first, hit)
	return first

func try_handle_collision(
	hit_position: Vector3,
	damage: float,
	impact_radius: float = 0.0,
	damage_team: int = DamageSystemScript.Team.ENEMY
) -> bool:
	if not contains_collision(hit_position, impact_radius):
		return false
	receive_hit_at(damage, damage_team, hit_position)
	return true

func get_world_position() -> Vector3:
	return Vector3(global_position.x, world_plane_y, global_position.y)

func is_avoidance_active() -> bool:
	return active

func get_avoidance_center() -> Vector2:
	return global_position

func get_avoidance_radius() -> float:
	if not barrier_config:
		return 0.0
	# Circular broadphase volume encloses the full 50x80 rectangle. Asteroids
	# therefore avoid its corners as well as its center.
	return barrier_config.size.length() * 0.5
