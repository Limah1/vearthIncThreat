extends DefenseBlaster
class_name LaserTurret

const DamageSystemScript = preload("res://src/core/damage_system.gd")

const DAMAGE_TICK_INTERVAL: float = 0.2

@export_range(0.1, 30.0, 0.1) var beam_duration: float = 5.0
@export_range(0.5, 60.0, 0.5) var base_beam_cooldown: float = 10.0
@export_range(0.5, 30.0, 0.5) var beam_half_width: float = 4.0

var effective_beam_cooldown: float = 10.0
var beam_remaining: float = 0.0
var beam_tick_timer: float = 0.0

@onready var beam_visual: MeshInstance3D = get_node_or_null("LaserBeam") as MeshInstance3D

func _ready() -> void:
	super._ready()
	if beam_visual:
		beam_visual.visible = false

func _refresh_upgrade_stats() -> void:
	if not turret_config:
		effective_damage = 10.0
		effective_beam_cooldown = base_beam_cooldown
		return
	effective_damage = turret_config.damage + UpgradeManager.get_total_bonus("LaserDamage")
	effective_beam_cooldown = maxf(
		0.5,
		base_beam_cooldown - UpgradeManager.get_total_bonus("LaserCooldownReduction")
	)

func set_deployment_active(value: bool) -> void:
	super.set_deployment_active(value)
	if not value:
		_stop_beam(false)

func set_preview(value: bool) -> void:
	super.set_preview(value)
	if value:
		_stop_beam(false)

func _process(delta: float) -> void:
	if not active or not is_instance_valid(barrier_ref) or not turret_config:
		return
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
	if beam_remaining > 0.0:
		_update_active_beam(delta)
		return
	if shot_feedback:
		shot_feedback.set_laser_light(-1.0, cooldown)
	if is_instance_valid(GameManager.mass_combat):
		_process_mass(delta)
		return

	if cooldown > 0.0:
		cooldown = maxf(cooldown - delta, 0.0)
	target_refresh_timer -= delta
	if not _is_valid_target(target):
		target = null
	if not is_instance_valid(target) and target_refresh_timer <= 0.0:
		target = _find_nearest_enemy()
		target_refresh_timer = turret_config.target_refresh_interval

	sweep_phase = fmod(sweep_phase + delta * turret_config.sweep_speed * TAU, TAU)
	var desired_yaw: float = center_yaw + sin(sweep_phase) * deg_to_rad(get_cone_angle() * 0.5)
	if is_instance_valid(target):
		var target_position: Vector3 = target.get("global_position")
		var target_offset := Vector2(
			target_position.x - global_position.x,
			target_position.z - global_position.z
		)
		if not target_offset.is_zero_approx():
			desired_yaw = atan2(target_offset.x, target_offset.y) - _get_mount_yaw()
	current_aim_yaw = lerp_angle(current_aim_yaw, desired_yaw, clampf(delta * 10.0, 0.0, 1.0))
	_sync_aim_visual()

	if cooldown <= 0.0 and is_instance_valid(target):
		_begin_beam(target)

func _begin_beam(first_target: Node) -> void:
	if not _is_valid_target(first_target):
		return
	var target_position: Vector3 = first_target.get("global_position")
	var origin := get_shot_origin()
	var beam_direction := Vector2(
		target_position.x - origin.x,
		target_position.z - origin.z
	)
	if beam_direction.is_zero_approx():
		return
	current_aim_yaw = atan2(beam_direction.x, beam_direction.y) - _get_mount_yaw()
	_sync_aim_visual()
	beam_remaining = beam_duration
	beam_tick_timer = DAMAGE_TICK_INTERVAL
	target = null
	_set_beam_visible(true)
	_damage_beam_tick()

func _update_active_beam(delta: float) -> void:
	beam_remaining -= delta
	if shot_feedback:
		shot_feedback.set_laser_light(beam_duration - beam_remaining, 0.0)
	beam_tick_timer -= delta
	while beam_tick_timer <= 0.0 and beam_remaining > 0.0:
		_damage_beam_tick()
		beam_tick_timer += DAMAGE_TICK_INTERVAL
	if beam_remaining <= 0.0:
		_stop_beam(true)

func _stop_beam(start_cooldown: bool) -> void:
	beam_remaining = 0.0
	beam_tick_timer = 0.0
	if beam_visual:
		beam_visual.visible = false
	if shot_feedback:
		shot_feedback.reset_motion()
	if start_cooldown:
		cooldown = effective_beam_cooldown

func _damage_beam_tick() -> void:
	if not turret_config:
		return
	var origin := get_shot_origin()
	var length := turret_config.attack_range
	var end := origin + _get_beam_world_direction() * length
	var tick_damage := effective_damage * DAMAGE_TICK_INTERVAL
	if is_instance_valid(GameManager.mass_combat):
		GameManager.mass_combat.damage_line(origin, end, beam_half_width, tick_damage, true)
		return
	var candidates := GameManager.get_nearby_entities(
		origin, length + GameManager.MAX_DAMAGEABLE_RADIUS + beam_half_width
	)
	var first_target: Node = null
	var first_fraction := INF
	for candidate: Node in candidates:
		if not _is_hostile_candidate(candidate) or not bool(candidate.get("active")):
			continue
		var radius := float(candidate.get("radius")) if "radius" in candidate else 0.0
		var fraction := EnemyCombat.segment_circle_fraction(
			origin, end, candidate.global_position, beam_half_width + radius
		)
		if fraction >= 0.0 and fraction < first_fraction:
			first_target = candidate
			first_fraction = fraction
	if is_instance_valid(first_target):
		_set_beam_length(maxf(0.01, length * first_fraction))
		DamageSystemScript.apply(first_target, tick_damage, DamageSystemScript.Team.ALLY)
	else:
		_set_beam_length(length)

func _set_beam_visible(value: bool) -> void:
	if not beam_visual or not turret_config:
		return
	beam_visual.visible = value
	if shot_feedback:
		shot_feedback.set_laser_light(0.0 if value else -1.0, 0.0)
	_set_beam_length(turret_config.attack_range)

func _set_beam_length(length: float) -> void:
	if not beam_visual:
		return
	beam_visual.global_rotation = Vector3(0, current_aim_yaw + _get_mount_yaw(), 0)
	beam_visual.global_position = get_shot_origin() + _get_beam_world_direction() * length * 0.5
	beam_visual.scale = Vector3(1.0, 1.0, length)

func _get_beam_world_direction() -> Vector3:
	var yaw := current_aim_yaw + _get_mount_yaw()
	return Vector3(sin(yaw), 0.0, cos(yaw))

func _sync_aim_visual() -> void:
	super._sync_aim_visual()
	if beam_remaining > 0.0 and beam_visual:
		_set_beam_length(beam_visual.scale.z)


func _fire_mass(target_position: Vector3) -> void:
	var offset := target_position - get_shot_origin()
	current_aim_yaw = atan2(offset.x, offset.z) - _get_mount_yaw()
	beam_remaining = beam_duration
	beam_tick_timer = DAMAGE_TICK_INTERVAL
	mass_target = -1
	_sync_aim_visual()
	_set_beam_visible(true)
	_damage_beam_tick()
