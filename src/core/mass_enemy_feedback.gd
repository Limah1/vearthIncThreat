extends MultiMeshInstance3D
class_name MassEnemyFeedback

## Cosmetic pool. Rings for mines and important state changes take precedence.
enum Effect { HIT, DEBRIS, RING }

const CAPACITY := 128
const HIT_LIMIT := 32
const DEBRIS_LIMIT := 96
const KIND_LIMITS := [HIT_LIMIT, DEBRIS_LIMIT, CAPACITY]
const SETTINGS_PATH := "user://combat_effects.cfg"
const EFFECT_MONITOR := &"Combat/Dropped effects"

var dropped_effects: int = 0
var reduce_flashes: bool = false
var _positions := PackedVector3Array()
var _ages := PackedFloat32Array()
var _colors := PackedColorArray()
var _radii := PackedFloat32Array()
var _durations := PackedFloat32Array()
var _kinds := PackedInt32Array()
var _angles := PackedFloat32Array()
var _batches: Array[MultiMesh] = []
var _buffers: Array[PackedFloat32Array] = []
var _count := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	top_level = true
	global_transform = Transform3D.IDENTITY
	var settings := ConfigFile.new()
	if settings.load(SETTINGS_PATH) == OK:
		reduce_flashes = bool(settings.get_value("accessibility", "reduce_flashes", false))

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ring := TorusMesh.new()
	ring.inner_radius = 0.8
	ring.outer_radius = 1.0
	ring.rings = 12
	ring.ring_segments = 4
	ring.material = material

	var flash := PlaneMesh.new()
	flash.size = Vector2.ONE
	flash.material = material
	_add_batch(flash, false)
	_add_batch(_make_debris_mesh(material), false)
	_add_batch(ring, true)

	_positions.resize(CAPACITY)
	_ages.resize(CAPACITY)
	_colors.resize(CAPACITY)
	_radii.resize(CAPACITY)
	_durations.resize(CAPACITY)
	_kinds.resize(CAPACITY)
	_angles.resize(CAPACITY)
	GameManager.state_changed.connect(_on_state_changed)
	Performance.add_custom_monitor(EFFECT_MONITOR, func() -> int: return dropped_effects)
	set_process(false)


func _exit_tree() -> void:
	if Performance.has_custom_monitor(EFFECT_MONITOR):
		Performance.remove_custom_monitor(EFFECT_MONITOR)


func set_reduced_flashes(value: bool) -> void:
	reduce_flashes = value
	var settings := ConfigFile.new()
	settings.set_value("accessibility", "reduce_flashes", value)
	settings.save(SETTINGS_PATH)


func _add_batch(mesh: Mesh, main_batch: bool) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	var capacity: int = KIND_LIMITS[_batches.size()]
	batch.instance_count = capacity
	batch.visible_instance_count = 0
	batch.custom_aabb = AABB(Vector3(-4096, -512, -4096), Vector3(8192, 1024, 8192))
	var renderer: MultiMeshInstance3D = self if main_batch else MultiMeshInstance3D.new()
	renderer.multimesh = batch
	renderer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not main_batch:
		add_child(renderer)
	_batches.append(batch)
	var buffer := PackedFloat32Array()
	buffer.resize(capacity * 16)
	_buffers.append(buffer)


func _make_debris_mesh(material: Material) -> ArrayMesh:
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	geometry.set_material(material)
	for index in 3:
		var direction := Vector2.from_angle(index * TAU / 3.0)
		var side := direction.orthogonal()
		var tip := direction * 1.0
		var root := direction * 0.54
		for point: Vector2 in [tip, root + side * 0.10, root - side * 0.08]:
			geometry.add_vertex(Vector3(point.x, 0.0, point.y))
	return geometry.commit()


func show_events(events: Array) -> void:
	for event: Dictionary in events:
		match event.kind:
			"hit":
				if event.hp > 0.0:
					enemy_hit(event.position, false)
			"death":
				enemy_hit(event.position, true)


func enemy_hit(at: Vector3, destroyed: bool) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
	if destroyed:
		_push(Effect.DEBRIS, at, Color("ff79ba"), 42.0, 0.34)
	else:
		_push(Effect.HIT, at, Color("ffe0ad"), 10.0, 0.085)


func pulse(at: Vector3, color: Color, radius: float, duration: float) -> void:
	if GameManager.current_state == GameManager.GameState.PLAYING:
		_push(Effect.RING, at, color, radius, duration)


func mine_explosion(at: Vector3, radius: float) -> void:
	pulse(at, Color("ff7623"), radius, 0.32)
	if GameManager.current_state == GameManager.GameState.PLAYING and not reduce_flashes:
		_push(Effect.DEBRIS, at, Color("ffc346"), radius * 0.84, 0.38)
		_push(Effect.HIT, at, Color("fff3ae"), radius * 0.38, 0.14)


func confirm_mount(at: Vector3) -> void:
	if GameManager.current_state == GameManager.GameState.PREPARATION:
		_push(Effect.RING, at, Color("45fff2"), 34.0, 0.21)


func _push(kind: Effect, at: Vector3, color: Color, radius: float, duration: float) -> void:
	var limit: int = KIND_LIMITS[kind]
	var slot := _count
	if _count >= limit:
		dropped_effects += 1
		slot = _least_important_slot(kind)
		if slot < 0:
			return
	else:
		_count += 1
	_positions[slot] = at + Vector3(0, 12, 0)
	_colors[slot] = color
	_ages[slot] = 0.0
	_radii[slot] = radius
	_durations[slot] = duration
	_kinds[slot] = kind
	_angles[slot] = fposmod(at.x * 0.87 + at.z * 0.29, TAU)
	set_process(true)


func _least_important_slot(kind: Effect) -> int:
	var slot := -1
	for index in _count:
		if _kinds[index] >= kind:
			continue
		if slot < 0 or _kinds[index] < _kinds[slot] or (
			_kinds[index] == _kinds[slot] and _ages[index] > _ages[slot]
		):
			slot = index
	return slot


func _process(delta: float) -> void:
	if GameManager.current_state not in [GameManager.GameState.PLAYING, GameManager.GameState.PREPARATION]:
		return
	for index in range(_count - 1, -1, -1):
		_ages[index] += delta
		if _ages[index] >= _durations[index]:
			_remove_expired(index)

	for kind in _batches.size():
		var buffer := _buffers[kind]
		var visible_count := 0
		for index in _count:
			if _kinds[index] == kind:
				_write_effect(index, visible_count * 16, buffer)
				visible_count += 1
		_batches[kind].visible_instance_count = visible_count
		if visible_count > 0:
			_buffers[kind] = buffer
			_batches[kind].buffer = buffer
	if _count == 0:
		set_process(false)


func _remove_expired(index: int) -> void:
	_count -= 1
	_positions[index] = _positions[_count]
	_colors[index] = _colors[_count]
	_ages[index] = _ages[_count]
	_radii[index] = _radii[_count]
	_durations[index] = _durations[_count]
	_kinds[index] = _kinds[_count]
	_angles[index] = _angles[_count]


func _write_effect(index: int, offset: int, buffer: PackedFloat32Array) -> void:
	var kind := _kinds[index]
	var progress := _ages[index] / _durations[index]
	var expansion := 1.0 - (1.0 - progress) * (1.0 - progress)
	var radius := lerpf(3.0, _radii[index], expansion)
	var angle := _angles[index]
	var opacity := 1.0 - progress
	match kind:
		Effect.HIT:
			radius = _radii[index] * lerpf(1.0, 0.55, progress)
			if reduce_flashes:
				opacity *= 0.48
		Effect.DEBRIS:
			radius = lerpf(_radii[index] * 0.32, _radii[index], expansion)
			angle += progress * 0.45
			if reduce_flashes:
				opacity *= 0.72
		Effect.RING:
			angle = 0.0
			if reduce_flashes:
				opacity *= 0.78
	var basis := Basis(Vector3.UP, angle).scaled(Vector3.ONE * radius)
	EnemyMultiMeshRenderer.write_transform(buffer, offset, Transform3D(basis, _positions[index]))
	var color := _colors[index]
	buffer[offset + 12] = color.r
	buffer[offset + 13] = color.g
	buffer[offset + 14] = color.b
	buffer[offset + 15] = opacity


func _on_state_changed(state: GameManager.GameState) -> void:
	if state not in [GameManager.GameState.PLAYING, GameManager.GameState.PAUSED]:
		set_process(false)
		_count = 0
		for batch in _batches:
			batch.visible_instance_count = 0
