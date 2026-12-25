extends Node3D

## All offsets live on visual parts. AimPivot and the shot markers stay stable.
const PAINT := preload("res://src/assets/3d/orbita/turret_armor.tres")
const FLASH := preload("res://src/assets/3d/prefabs/turrets/orbital_flash.tres")
const PULSE_TIME := 0.16
const LAUNCH_TIME := 0.40

@onready var _mouth: Node3D = $AimPivot/Muzzle
@onready var _socket: Node3D = $Socket
@onready var _body: Node3D = $AimPivot/Body
@onready var _drum := get_node_or_null("AimPivot/Drum") as Node3D
@onready var _left := get_node_or_null("AimPivot/Left") as Node3D
@onready var _right := get_node_or_null("AimPivot/Right") as Node3D
@onready var _pod_offset: float = _right.position.x if _right else 0.0

var _next_left := true
var _left_age := PULSE_TIME
var _right_age := PULSE_TIME
var _launch_age := LAUNCH_TIME
var _glow: MeshInstance3D
var _armor: Array[MeshInstance3D] = []
var _armor_requirements: Array[int] = []
var _mount_scale := 1.0
var grid_visual := false


var _laser_sounding := false
var _miner_preparing := false


func _ready() -> void:
	# Apply the shared atlas before the placement ghost captures the materials.
	if not grid_visual:
		for part in find_children("*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).material_override = PAINT
	_build_fittings()
	_glow = MeshInstance3D.new()
	_glow.name = "ShotGlow"
	_glow.mesh = FLASH
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.visible = false
	_mouth.add_child(_glow)
	var color := Color("ff7224") if _left else (Color("ff9d23") if _drum else Color("28eeff"))
	_glow.set_instance_shader_parameter(&"tint", color)
	set_process(false)


func _plate(parent: Node3D, at: Vector3, dimensions: Vector3, tint: Color) -> MeshInstance3D:
	var plate := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = dimensions
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = tint
	plate.mesh = shape
	plate.material_override = paint
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plate.position = at
	parent.add_child(plate)
	return plate


func _module(rank: int, at: Vector3, size: Vector3, color: Color) -> void:
	_armor.append(_plate(_body, at, size, color))
	_armor_requirements.append(rank)


func _build_fittings() -> void:
	var accent := Color("ff7725") if _left else (Color("ffb532") if _drum else Color("36f6ff"))
	for side in [-1.0, 1.0]:
		var x := float(side)
		_module(1, Vector3(18*x,26,-5), Vector3(7,13,21), Color("d6c8b4"))
		_module(2, Vector3(18*x,33,-10), Vector3(7,3,9), Color("b92e25"))
		_module(2 if _drum else 3, Vector3(18*x,33,-1), Vector3(5,3,6), accent)
		if _left:
			# Each additional rank assembles the extended cooling jacket.
			_module(4, Vector3(18*x,26,11), Vector3(6,8,11), Color("33313d"))
			_module(5, Vector3(18*x,31,11), Vector3(4,3,8), accent)
			_module(6, Vector3(18*x,26,18), Vector3(7,9,5), Color("cf3329"))
			_module(7, Vector3(12*x,28,23), Vector3(4,5,10), Color("e2d6c5"))
			_module(8, Vector3(12*x,31,25), Vector3(3,2,5), accent)
	refresh_armor()


func refresh_armor() -> void:
	var ranks := 0
	if _left:
		ranks = UpgradeManager.get_upgrade_level("DA_DefenseBlasterDamage_T0") + UpgradeManager.get_upgrade_level("DA_DefenseBlasterAttackSpeed_T0") + UpgradeManager.get_upgrade_level("DA_TurrentRange_T0")
	elif _drum:
		ranks = UpgradeManager.get_upgrade_level("DA_MinerRadius_T0")
	else:
		ranks = UpgradeManager.get_upgrade_level("DA_LaserDamage_T0") + UpgradeManager.get_upgrade_level("DA_LaserCooldownReduction_T0")
	for i in _armor.size():
		_armor[i].visible = ranks >= _armor_requirements[i]


func set_mount_scale(factor: float) -> void:
	if is_equal_approx(factor, _mount_scale):
		return
	_mount_scale = factor
	# Grow the silhouette in XZ only. Keep AimPivot, muzzle height and shot origins fixed.
	_socket.scale = Vector3(factor, 1.0, factor)
	_body.scale = Vector3(factor, 1.0, factor)
	if _left:
		_left.scale.x = factor
		_right.scale.x = factor
		# The new barrels recoil on the same axes used by next_origin().
		var spacing := _pod_offset if grid_visual else _pod_offset * factor
		_left.position.x = -spacing
		_right.position.x = spacing
	elif _drum:
		_drum.scale.x = factor
	else:
		# The laser emitter is one piece. Grow it backwards from its tip.
		_body.scale.z = lerpf(1.0, factor, 0.35)
		_body.position.z = _mouth.position.z * (1.0 - _body.scale.z)


func next_origin() -> Vector3:
	if _left:
		return _mouth.to_global(Vector3(-_pod_offset if _next_left else _pod_offset, 0.0, 0.0))
	return _mouth.global_position


func play_pulse() -> void:
	if not _left:
		return
	CombatAudio.play_event(CombatAudio.Event.BLASTER)
	var pod := _left if _next_left else _right
	_glow.position.x = pod.position.x
	if _next_left:
		_left_age = 0.0
	else:
		_right_age = 0.0
	_next_left = not _next_left
	pod.position.z = -5.5
	_set_glow(32.0)
	set_process(true)


func set_laser_light(elapsed: float, cooldown: float) -> void:
	if elapsed >= 0.0 and not _laser_sounding:
		CombatAudio.play_event(CombatAudio.Event.LASER)
	_laser_sounding = elapsed >= 0.0
	if elapsed >= 0.0:
		# Strong onset, then a small sustained pulse synchronized with damage ticks.
		_set_glow(21.0 + 20.0 * exp(-elapsed * 18.0) + 2.0 * cos(elapsed * TAU * 5.0))
	elif cooldown > 0.0 and cooldown < 0.45:
		_set_glow(17.0 * (1.0 - cooldown / 0.45))
	else:
		_set_glow(0.0)


func prepare_launch(cooldown: float) -> void:
	var preparing := is_instance_valid(_drum) and _launch_age >= LAUNCH_TIME and cooldown > 0.0 and cooldown <= 0.3
	if preparing and not _miner_preparing:
		CombatAudio.play_event(CombatAudio.Event.MINER_PREPARE)
	_miner_preparing = preparing
	if _drum and _launch_age >= LAUNCH_TIME:
		var lift := smoothstep(0.0, 0.30, 0.30 - cooldown)
		_drum.rotation.x = -0.22 - 0.32 * lift


func play_launch() -> void:
	if not _drum:
		return
	_miner_preparing = false
	CombatAudio.play_event(CombatAudio.Event.MINER_LAUNCH)
	_launch_age = 0.0
	_drum.rotation.x = -0.62
	_drum.position.z = -6.0
	_set_glow(46.0)
	set_process(true)


func _process(delta: float) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
	if _left:
		_left_age = minf(_left_age + delta, PULSE_TIME)
		_right_age = minf(_right_age + delta, PULSE_TIME)
		_left.position.z = -5.5 * pow(1.0 - _left_age / PULSE_TIME, 2.0)
		_right.position.z = -5.5 * pow(1.0 - _right_age / PULSE_TIME, 2.0)
		var age := minf(_left_age, _right_age)
		_set_glow(32.0 * maxf(0.0, 1.0 - age / 0.085))
		set_process(age < PULSE_TIME)
	elif _drum:
		_launch_age = minf(_launch_age + delta, LAUNCH_TIME)
		var t := _launch_age / LAUNCH_TIME
		_drum.position.z = -6.0 * (1.0 - t) * (1.0 - t)
		_drum.rotation.x = lerpf(-0.62, -0.22, smoothstep(0.0, 1.0, t))
		_set_glow(46.0 * maxf(0.0, 1.0 - _launch_age / 0.17))
		set_process(t < 1.0)


func _set_glow(diameter: float) -> void:
	if is_instance_valid(GameManager.combat_feedback) and GameManager.combat_feedback.reduce_flashes:
		diameter *= 0.55
	_glow.visible = diameter > 0.5
	if _glow.visible:
		_glow.scale = Vector3(diameter, 1.0, diameter)


func reset_motion() -> void:
	_laser_sounding = false
	_miner_preparing = false
	_set_glow(0.0)
	set_process(false)
	if _left:
		_left.position.z = 0.0
		_right.position.z = 0.0
		_left_age = PULSE_TIME
		_right_age = PULSE_TIME
		_next_left = true
	if _drum:
		_launch_age = LAUNCH_TIME
		_drum.position.z = 0.0
		_drum.rotation.x = -0.22
