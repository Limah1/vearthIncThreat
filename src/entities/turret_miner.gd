extends DefenseBlaster
class_name TurretMiner

const DamageSystemScript = preload("res://src/core/damage_system.gd")

enum MineState { AVAILABLE, FLYING, ARMED }

const MINE_POOL_SIZE: int = 4
const CONTACT_RADIUS_FACTOR := 1.10
const MINE_MESH: Mesh = preload("res://src/assets/3d/orbita/OrbitalMine.obj")
const MINE_PAINT: ShaderMaterial = preload("res://src/assets/3d/orbita/orbital_mine.tres")
const GRENADE_TRAIL := preload("res://src/assets/3d/prefabs/turrets/grenade_trail.tres")
const BLINK_HZ := 1.5

static var _mesh_radius_xz: float = _get_mesh_radius_xz()

@export_range(1.0, 40.0, 0.5) var mine_visual_radius: float = 16.0

@export_range(0.1, 10.0, 0.1) var launch_duration: float = 0.45
@export_range(0.1, 10.0, 0.1) var arming_time: float = 3.0
@export_range(0.1, 30.0, 0.1) var armed_lifetime: float = 9.0
@export_range(0.1, 100.0, 0.5) var base_explosion_radius: float = 10.0
@export_range(0.0, 100.0, 0.5) var launch_arc_height: float = 10.0

var effective_explosion_radius: float = 10.0
var smoke_trails: Array[MeshInstance3D] = []
var mine_visuals: Array[MeshInstance3D] = []
var _launch_pose_time := 0.0
var mine_states: Array[int] = []
var mine_timers: Array[float] = []
var mine_start_positions: Array[Vector3] = []
var mine_end_positions: Array[Vector3] = []

static func _get_mesh_radius_xz() -> float:
	# Measure the shared model once, including its corners but ignoring height.
	var radius_squared := 0.0
	for vertex in MINE_MESH.get_faces():
		radius_squared = maxf(radius_squared, vertex.x * vertex.x + vertex.z * vertex.z)
	return sqrt(radius_squared)

func _ready() -> void:
	super._ready()
	_create_mine_pool()

func _refresh_upgrade_stats() -> void:
	if not turret_config:
		effective_damage = 5.0
		effective_fire_rate = 1.0 / 3.0
	else:
		effective_damage = turret_config.damage + UpgradeManager.get_total_bonus("MinerDamage")
		effective_fire_rate = turret_config.fire_rate
	effective_explosion_radius = base_explosion_radius + UpgradeManager.get_total_bonus("MinerRadius")

func set_deployment_active(value: bool) -> void:
	super.set_deployment_active(value)
	if not value:
		_recycle_all_mines()

func set_preview(value: bool) -> void:
	super.set_preview(value)
	if value:
		_recycle_all_mines()

func _process(delta: float) -> void:
	if not active or not is_instance_valid(barrier_ref) or not turret_config:
		return
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
	_update_mines(delta)

	sweep_phase = fmod(sweep_phase + delta * turret_config.sweep_speed * TAU, TAU)
	_launch_pose_time = maxf(0.0, _launch_pose_time - delta)
	if _launch_pose_time <= 0.0:
		var sweep := center_yaw + sin(sweep_phase) * deg_to_rad(get_cone_angle() * 0.5)
		current_aim_yaw = lerp_angle(current_aim_yaw, sweep, minf(1.0, delta * 9.0))
	_sync_aim_visual()

	cooldown -= delta
	if shot_feedback:
		shot_feedback.prepare_launch(cooldown)
	if cooldown <= 0.0:
		_launch_mine_at_random_cone_position()
		cooldown = 1.0 / maxf(effective_fire_rate, 0.05)

func _create_mine_pool() -> void:
	if not mine_visuals.is_empty():
		return
	for mine_index in range(MINE_POOL_SIZE):
		var visual := MeshInstance3D.new()
		visual.name = "Mine%d" % mine_index
		visual.mesh = MINE_MESH
		visual.material_override = MINE_PAINT
		visual.scale = Vector3.ONE * mine_visual_radius
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.visible = false
		add_child(visual)
		mine_visuals.append(visual)
		var trail := MeshInstance3D.new()
		trail.mesh = GRENADE_TRAIL
		trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		trail.visible = false
		add_child(trail)
		smoke_trails.append(trail)
		mine_states.append(MineState.AVAILABLE)
		mine_timers.append(0.0)
		mine_start_positions.append(Vector3.ZERO)
		mine_end_positions.append(Vector3.ZERO)

func _launch_mine_at_random_cone_position() -> void:
	var mine_index: int = mine_states.find(MineState.AVAILABLE)
	if mine_index < 0 or not turret_config:
		return
	var half_angle: float = deg_to_rad(get_cone_angle() * 0.5)
	var random_yaw: float = get_center_yaw() + randf_range(-half_angle, half_angle)
	var minimum_distance: float = minf(
		turret_config.attack_range,
		maxf(footprint_radius * 1.5, turret_config.attack_range * 0.2)
	)
	var minimum_ratio: float = minimum_distance / maxf(turret_config.attack_range, 0.001)
	var distance: float = sqrt(randf_range(minimum_ratio * minimum_ratio, 1.0)) * turret_config.attack_range
	var direction := Vector2(sin(random_yaw), cos(random_yaw))
	current_aim_yaw = random_yaw - _get_mount_yaw()
	_launch_pose_time = 0.22
	_sync_aim_visual()
	var start := get_shot_origin()
	var destination := Vector3(
		global_position.x + direction.x * distance,
		global_position.y + 0.5,
		global_position.z + direction.y * distance
	)
	destination = _clip_mine_path(start, destination)
	mine_states[mine_index] = MineState.FLYING
	mine_timers[mine_index] = 0.0
	mine_start_positions[mine_index] = start
	mine_end_positions[mine_index] = destination
	mine_visuals[mine_index].global_position = start
	mine_visuals[mine_index].visible = true
	if shot_feedback:
		shot_feedback.play_launch()

func _contact_radius() -> float:
	return _mesh_radius_xz * mine_visual_radius * CONTACT_RADIUS_FACTOR

func _clip_mine_path(start: Vector3, destination: Vector3) -> Vector3:
	var origin := Vector2(start.x, start.z)
	var target := Vector2(destination.x, destination.z)
	var radius := _contact_radius()
	var first := 1.0
	for node in GameManager.get_barriers():
		var barrier := node as Barrier
		# The launch point can be inside the supporting hull.
		if not is_instance_valid(barrier) or barrier == barrier_ref or not barrier.active:
			continue
		first = minf(first, barrier.sweep_circle_fraction(origin, target, radius))
	var landing := origin.lerp(target, first)
	return Vector3(landing.x, destination.y, landing.y)

func _update_mines(delta: float) -> void:
	for mine_index in range(mine_states.size()):
		if mine_states[mine_index] == MineState.AVAILABLE:
			continue
		mine_timers[mine_index] += delta
		var age := mine_timers[mine_index]
		var destination := mine_end_positions[mine_index]
		var progress := clampf(age / launch_duration, 0.0, 1.0)
		var position := mine_start_positions[mine_index].lerp(destination, progress)
		position.y += sin(progress * PI) * launch_arc_height
		var visual := mine_visuals[mine_index]
		visual.global_position = position
		var trail := smoke_trails[mine_index]
		trail.visible = progress < 1.0
		if trail.visible:
			var path := destination - mine_start_positions[mine_index]
			path.y = 0.0
			var length := minf(path.length() * progress, 65.0)
			trail.global_rotation = Vector3(0, atan2(path.x, path.z), 0)
			trail.global_position = position - path.normalized() * length * 0.5
			trail.scale = Vector3(19.0, 1.0, maxf(0.01, length))
		# Orthographic projection hides altitude. Apparent size carries the arc.
		if age < arming_time:
			visual.scale = Vector3.ONE * mine_visual_radius * (1.0 + 0.25 * sin(progress * PI))
			continue
		if mine_states[mine_index] != MineState.ARMED:
			mine_states[mine_index] = MineState.ARMED
			visual.scale = Vector3.ONE * mine_visual_radius
		var pulse := cos((age - arming_time) * TAU * BLINK_HZ)
		visual.set_instance_shader_parameter(&"blink", smoothstep(-0.25, 0.65, pulse))
		if _is_touching_enemy(position, visual.get_instance_id()):
			_explode_mine(mine_index)
		elif age >= arming_time + armed_lifetime:
			_recycle_mine(mine_index)

func _is_touching_enemy(position: Vector3, query_id: int) -> bool:
	var combat := GameManager.mass_combat as EnemyCombat
	var contact_radius := _contact_radius()
	var extent := contact_radius + GameManager.MAX_DAMAGEABLE_RADIUS
	if is_instance_valid(combat):
		var handle := combat.find_target(position, extent, Vector2.RIGHT, 360.0, query_id)
		if handle < 0:
			return false
		var slot := handle & EnemyWorld.SLOT_MASK
		var radius := combat.enemy_world.get_archetype(combat.enemy_world.archetype_indices[slot]).radius
		var offset := combat.enemy_world.positions[slot] - position
		return Vector2(offset.x, offset.z).length() <= radius + contact_radius
	for candidate: Node in GameManager.get_nearby_entities(position, extent):
		if not _is_hostile_candidate(candidate) or not bool(candidate.get("active")):
			continue
		var radius := float(candidate.get("radius")) if "radius" in candidate else 0.0
		var offset: Vector3 = candidate.global_position - position
		if Vector2(offset.x, offset.z).length() <= radius + contact_radius:
			return true
	return false

func _explode_mine(mine_index: int) -> void:
	if mine_index < 0 or mine_index >= mine_visuals.size():
		return
	var explosion_position: Vector3 = mine_visuals[mine_index].global_position
	GameManager.combat_feedback.mine_explosion(explosion_position, effective_explosion_radius)
	if is_instance_valid(GameManager.mass_combat):
		GameManager.mass_combat.damage_circle(explosion_position, effective_explosion_radius, effective_damage)
		_recycle_mine(mine_index)
		return
	var candidates: Array = GameManager.get_nearby_entities(explosion_position, effective_explosion_radius + GameManager.MAX_DAMAGEABLE_RADIUS)
	for candidate in candidates:
		if not _is_hostile_candidate(candidate) or not bool(candidate.get("active")):
			continue
		var candidate_position: Vector3 = candidate.get("global_position")
		var planar_offset := Vector2(
			candidate_position.x - explosion_position.x,
			candidate_position.z - explosion_position.z
		)
		var radius := float(candidate.get("radius")) if "radius" in candidate else 0.0
		if planar_offset.length() <= effective_explosion_radius + radius:
			DamageSystemScript.apply(candidate, effective_damage, DamageSystemScript.Team.ALLY)
	_recycle_mine(mine_index)

func _recycle_mine(mine_index: int) -> void:
	mine_states[mine_index] = MineState.AVAILABLE
	mine_timers[mine_index] = 0.0
	smoke_trails[mine_index].visible = false
	mine_visuals[mine_index].visible = false
	mine_visuals[mine_index].set_instance_shader_parameter(&"blink", 0.0)
	mine_visuals[mine_index].scale = Vector3.ONE * mine_visual_radius

func _recycle_all_mines() -> void:
	_launch_pose_time = 0.0
	for mine_index in range(mine_states.size()):
		_recycle_mine(mine_index)
