extends MultiMeshInstance3D
class_name MassEnemyFeedback

## Cosmetic-only bounded pool. Saturation never discards damage or rewards.
const CAPACITY := 128
const HIT_LIMIT := 32
var dropped_effects: int = 0
var _positions := PackedVector3Array()
var _ages := PackedFloat32Array()
var _colors := PackedColorArray()
var _buffer := PackedFloat32Array()
var _count: int = 0
var _radii := PackedFloat32Array()
var _durations := PackedFloat32Array()


func _ready() -> void:
	# Preparation can pause the tree. The state guards below still freeze combat on pause.
	process_mode = Node.PROCESS_MODE_ALWAYS
	top_level = true
	global_transform = Transform3D.IDENTITY
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	var ring := TorusMesh.new()
	ring.inner_radius = 0.8
	ring.outer_radius = 1.0
	ring.rings = 12
	ring.ring_segments = 4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = true
	ring.material = material
	multimesh.mesh = ring
	multimesh.instance_count = CAPACITY
	multimesh.visible_instance_count = 0
	multimesh.custom_aabb = AABB(Vector3(-4096, -512, -4096), Vector3(8192, 1024, 8192))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_positions.resize(CAPACITY)
	_ages.resize(CAPACITY)
	_colors.resize(CAPACITY)
	_radii.resize(CAPACITY)
	_durations.resize(CAPACITY)
	_buffer.resize(CAPACITY * 16)
	GameManager.state_changed.connect(_on_state_changed)
	set_process(false)


func show_events(events: Array) -> void:
	for event: Dictionary in events:
		match event.kind:
			"hit":
				# A lethal hit already has a separate death event.
				if event.hp > 0.0:
					enemy_hit(event.position, false)
			"death":
				enemy_hit(event.position, true)
			"impact":
				pulse(event.position, Color("ff6245"), 32.0, 0.25)


func enemy_hit(at: Vector3, destroyed: bool) -> void:
	if destroyed:
		pulse(at, Color("ff3832"), 40.0, 0.5)
	elif _count < HIT_LIMIT:
		# Reserve most of the pool for kills, defenses and mine detonations.
		pulse(at, Color("ff5f52"), 13.0, 0.115)


func pulse(at: Vector3, color: Color, radius: float, duration: float) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
	_push_ring(at, color, radius, duration)


func confirm_mount(at: Vector3) -> void:
	if GameManager.current_state == GameManager.GameState.PREPARATION:
		_push_ring(at, Color("45fff2"), 34.0, 0.21)


func _push_ring(at: Vector3, color: Color, radius: float, duration: float) -> void:
	if _count >= CAPACITY:
		dropped_effects += 1
		return
	_positions[_count] = at + Vector3(0, 12, 0)
	_colors[_count] = color
	_ages[_count] = 0
	_radii[_count] = radius
	_durations[_count] = duration
	set_process(true)
	_count += 1


func _process(delta: float) -> void:
	if GameManager.current_state not in [GameManager.GameState.PLAYING, GameManager.GameState.PREPARATION]:
		return
	for i in range(_count - 1, -1, -1):
		_ages[i] += delta
		if _ages[i] >= _durations[i]:
			_count -= 1
			_positions[i] = _positions[_count]
			_colors[i] = _colors[_count]
			_ages[i] = _ages[_count]
			_radii[i] = _radii[_count]
			_durations[i] = _durations[_count]
	for i in range(_count):
		var progress := _ages[i] / _durations[i]
		var expansion := 1.0 - (1.0 - progress) * (1.0 - progress)
		EnemyMultiMeshRenderer.write_transform(_buffer, i * 16, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * lerpf(3.0, _radii[i], expansion)), _positions[i]))
		var color := _colors[i]
		_buffer[i * 16 + 12] = color.r
		_buffer[i * 16 + 13] = color.g
		_buffer[i * 16 + 14] = color.b
		_buffer[i * 16 + 15] = 1.0 - progress
	multimesh.visible_instance_count = _count
	if _count > 0:
		multimesh.buffer = _buffer
	else:
		set_process(false)


func _on_state_changed(state: GameManager.GameState) -> void:
	if state not in [GameManager.GameState.PLAYING, GameManager.GameState.PAUSED]:
		set_process(false)
		_count = 0
		multimesh.visible_instance_count = 0
