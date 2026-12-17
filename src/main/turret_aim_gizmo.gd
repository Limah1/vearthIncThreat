extends Node3D
class_name TurretAimGizmo

const AIM_RETICLE: Texture2D = preload("res://src/assets/UI/PreparationIcons/turret_reticle.svg")
const CONE_SEGMENTS: int = 48
const HANDLE_RADIUS: float = 24.0
const MIN_HANDLE_SCREEN_RADIUS: float = 14.0
const HEIGHT_OFFSET: float = 2.0

var selected_turret: DefenseBlaster = null
var cone_visual: MeshInstance3D = null
var line_visual: MeshInstance3D = null
var handle_visual: Sprite3D = null
var angle_label: Label3D = null
var cone_mesh: ImmediateMesh = null
var line_mesh: ImmediateMesh = null
var cone_material: StandardMaterial3D = null
var line_material: StandardMaterial3D = null
var _last_cone_angle: float = -1.0
var _last_range: float = -1.0
var _handle_dragging := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_create_visuals()
	visible = false

func _process(_delta: float) -> void:
	if not visible:
		return
	if not is_instance_valid(selected_turret):
		hide_gizmo()
		return
	_sync_from_turret()

func show_for_turret(turret: DefenseBlaster) -> void:
	selected_turret = turret
	_handle_dragging = false
	_last_cone_angle = -1.0
	_last_range = -1.0
	visible = is_instance_valid(selected_turret)
	_sync_from_turret()

func hide_gizmo() -> void:
	visible = false
	selected_turret = null
	_handle_dragging = false

func set_handle_dragging(value: bool) -> void:
	_handle_dragging = value
	if visible:
		_sync_from_turret()

func update_from_pointer(world_point: Vector2) -> void:
	if not is_instance_valid(selected_turret):
		return
	selected_turret.update_aim_from_handle(world_point)
	_sync_from_turret()

func is_handle_hit(world_point: Vector2, screen_point := Vector2.INF) -> bool:
	if not visible or not is_instance_valid(selected_turret):
		return false
	var pointer_position: Vector2 = screen_point
	if pointer_position == Vector2.INF:
		pointer_position = get_viewport().get_mouse_position()
	return (
		_is_handle_screen_hit(pointer_position)
		or get_handle_world_position().distance_squared_to(world_point) <= HANDLE_RADIUS * HANDLE_RADIUS
	)

func _is_handle_screen_hit(screen_point: Vector2) -> bool:
	var camera := get_viewport().get_camera_3d()
	if not is_instance_valid(camera) or camera.is_position_behind(handle_visual.global_position):
		return false
	var center := camera.unproject_position(handle_visual.global_position)
	var edge := camera.unproject_position(handle_visual.global_position + camera.global_basis.x * HANDLE_RADIUS)
	return center.distance_to(screen_point) <= maxf(MIN_HANDLE_SCREEN_RADIUS, center.distance_to(edge))

func get_handle_world_position() -> Vector2:
	if not is_instance_valid(selected_turret):
		return Vector2.ZERO
	var turret_position := Vector2(selected_turret.global_position.x, selected_turret.global_position.z)
	return turret_position + selected_turret.get_aim_forward_2d() * selected_turret.get_handle_distance()

func _sync_from_turret() -> void:
	if not is_instance_valid(selected_turret) or not selected_turret.turret_config:
		return
	global_position = selected_turret.global_position + Vector3(0.0, HEIGHT_OFFSET, 0.0)
	global_rotation = Vector3(0.0, selected_turret.get_center_yaw(), 0.0)
	var handle_distance := selected_turret.get_handle_distance()
	handle_visual.position = Vector3(0.0, 0.25, handle_distance)
	if _handle_dragging:
		handle_visual.modulate = Color(1.0, 0.82, 0.36)
	elif _is_handle_screen_hit(get_viewport().get_mouse_position()):
		handle_visual.modulate = Color(0.54, 1.0, 1.0)
	else:
		handle_visual.modulate = Color.WHITE

	var action_range: float = selected_turret.effective_attack_range
	var action_angle: float = selected_turret.get_cone_angle()
	var config := selected_turret.turret_config
	var minimum := minf(config.minimum_cone_angle, config.maximum_cone_angle)
	var maximum := maxf(config.minimum_cone_angle, config.maximum_cone_angle)
	var angle_text := ("%.1f" % action_angle).replace(".", ",") + "°"
	if is_equal_approx(action_angle, minimum):
		angle_text += " · Mín."
	elif is_equal_approx(action_angle, maximum):
		angle_text += " · Máx."
	if angle_label.text != angle_text:
		angle_label.text = angle_text
	angle_label.position = handle_visual.position
	if not is_equal_approx(_last_cone_angle, action_angle) or not is_equal_approx(_last_range, action_range):
		_last_cone_angle = action_angle
		_last_range = action_range
		_rebuild_geometry(action_range, action_angle)

func _create_visuals() -> void:
	cone_material = StandardMaterial3D.new()
	cone_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cone_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cone_material.albedo_color = Color(0.04, 0.89, 1.0, 0.18)
	cone_material.no_depth_test = true
	cone_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	cone_material.emission_enabled = false
	cone_material.render_priority = 80

	line_material = StandardMaterial3D.new()
	line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line_material.albedo_color = Color(0.25, 0.97, 1.0, 0.96)
	line_material.no_depth_test = true
	line_material.emission_enabled = false
	line_material.render_priority = 81

	cone_mesh = ImmediateMesh.new()
	cone_visual = MeshInstance3D.new()
	cone_visual.name = "ActionCone"
	cone_visual.mesh = cone_mesh
	cone_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cone_visual)

	line_mesh = ImmediateMesh.new()
	line_visual = MeshInstance3D.new()
	line_visual.name = "ActionConeLines"
	line_visual.mesh = line_mesh
	line_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line_visual)

	handle_visual = Sprite3D.new()
	handle_visual.name = "AimHandle"
	handle_visual.texture = AIM_RETICLE
	handle_visual.pixel_size = 0.8
	handle_visual.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	handle_visual.no_depth_test = true
	handle_visual.render_priority = 83
	add_child(handle_visual)

	angle_label = Label3D.new()
	angle_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	angle_label.no_depth_test = true
	angle_label.render_priority = 84
	angle_label.font_size = 24
	angle_label.outline_size = 8
	angle_label.outline_render_priority = 83
	angle_label.pixel_size = 0.8
	angle_label.offset = Vector2(0.0, -29.0)
	add_child(angle_label)

func _rebuild_geometry(action_range: float, action_angle: float) -> void:
	if not cone_mesh or not line_mesh:
		return
	cone_mesh.clear_surfaces()
	line_mesh.clear_surfaces()
	var half_angle: float = deg_to_rad(action_angle * 0.5)

	cone_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, cone_material)
	for segment_index in range(CONE_SEGMENTS):
		var first_ratio: float = float(segment_index) / float(CONE_SEGMENTS)
		var second_ratio: float = float(segment_index + 1) / float(CONE_SEGMENTS)
		var first_angle: float = lerpf(-half_angle, half_angle, first_ratio)
		var second_angle: float = lerpf(-half_angle, half_angle, second_ratio)
		cone_mesh.surface_add_vertex(Vector3.ZERO)
		cone_mesh.surface_add_vertex(_point_on_arc(first_angle, action_range))
		cone_mesh.surface_add_vertex(_point_on_arc(second_angle, action_range))
	cone_mesh.surface_end()

	line_mesh.surface_begin(Mesh.PRIMITIVE_LINES, line_material)
	line_mesh.surface_add_vertex(Vector3.ZERO)
	line_mesh.surface_add_vertex(_point_on_arc(-half_angle, action_range))
	line_mesh.surface_add_vertex(Vector3.ZERO)
	line_mesh.surface_add_vertex(_point_on_arc(half_angle, action_range))
	line_mesh.surface_add_vertex(Vector3.ZERO)
	line_mesh.surface_add_vertex(Vector3(0.0, 0.0, action_range))
	for segment_index in range(CONE_SEGMENTS):
		var first_ratio: float = float(segment_index) / float(CONE_SEGMENTS)
		var second_ratio: float = float(segment_index + 1) / float(CONE_SEGMENTS)
		line_mesh.surface_add_vertex(_point_on_arc(lerpf(-half_angle, half_angle, first_ratio), action_range))
		line_mesh.surface_add_vertex(_point_on_arc(lerpf(-half_angle, half_angle, second_ratio), action_range))
	line_mesh.surface_end()

func _point_on_arc(angle: float, radius: float) -> Vector3:
	return Vector3(sin(angle) * radius, 0.0, cos(angle) * radius)
