# res://src/main/player_cursor.gd
extends Node3D
class_name PlayerCursor

const DamageSystemScript = preload("res://src/core/damage_system.gd")
const PreparationCursorTexture: Texture2D = preload("res://src/assets/UI/Cursors/preparation_cursor.svg")

@export var base_click_radius: float = 15.0
@export var base_click_damage: float = 1.0
@export var base_auto_click_interval: float = 1.5

var final_click_radius: float = 15.0
var click_damage: float = 1.0
var auto_click_timer: float = 0.0

var mouse_circle_visual: Node3D
var border_material_ref: StandardMaterial3D
var inner_material_ref: StandardMaterial3D
var camera: Camera3D
var _game_manager_ref: Node = null
var _upgrade_manager_ref: Node = null
var preparation_cursor_active: bool = false

func _ready() -> void:
	_game_manager_ref = get_node_or_null("/root/GameManager")
	_upgrade_manager_ref = get_node_or_null("/root/UpgradeManager")
	if _game_manager_ref:
		_game_manager_ref.state_changed.connect(_on_game_state_changed)
	# Find current camera
	camera = get_node_or_null("../CameraController")
	if not camera:
		camera = get_viewport().get_camera_3d()
	
	mouse_circle_visual = Node3D.new()
	add_child(mouse_circle_visual)
	border_material_ref = _add_cursor_layer(true)
	inner_material_ref = _add_cursor_layer(false)

	# Connect dynamic stats calculations
	_recalculate_click_stats()
	get_node("/root/UpgradeManager").upgrade_purchased.connect(func(_id, _lvl): _recalculate_click_stats())
	_apply_cursor_state()

# Unit XZ geometry is built once. The parent supplies the current click radius.
func _add_cursor_layer(outline: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = true
	material.render_priority = 99 if outline else 100
	material.albedo_color.a = 0.9

	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	var ink := Color("#06152e")
	mesh.surface_set_color(ink if outline else Color("79efff"))
	var base := 1.02 if outline else 0.95
	var half_width := 0.26 if outline else 0.16
	var tip := 0.45 if outline else 0.55
	const TRIANGLE_COUNT := 6
	const VISUAL_SCALE := 1.5
	for i in range(TRIANGLE_COUNT):
		var radial := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / TRIANGLE_COUNT) * VISUAL_SCALE
		var side := radial.cross(Vector3.UP) * half_width
		mesh.surface_add_vertex(radial * base - side)
		mesh.surface_add_vertex(radial * base + side)
		mesh.surface_add_vertex(radial * tip)

	mesh.surface_set_color(ink if outline else Color("ffda5a"))
	var radius := 0.19 if outline else 0.12
	for i in range(32):
		mesh.surface_add_vertex(Vector3.ZERO)
		mesh.surface_add_vertex(Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 32.0) * radius)
		mesh.surface_add_vertex(Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + 1) / 32.0) * radius)
	mesh.surface_end()
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mouse_circle_visual.add_child(visual)
	return material

func _on_game_state_changed(_new_state: int) -> void:
	_apply_cursor_state()

func refresh_state() -> void:
	## Public refresh hook for scenes that set GameManager state before signals connect.
	_apply_cursor_state()

func _apply_cursor_state() -> void:
	if not _game_manager_ref:
		return
	var current_state: int = _game_manager_ref.current_state
	var is_playing: bool = current_state == _game_manager_ref.GameState.PLAYING
	var is_preparing: bool = current_state == _game_manager_ref.GameState.PREPARATION
	if mouse_circle_visual:
		mouse_circle_visual.visible = is_playing
	if is_playing:
		_clear_preparation_cursor()
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	elif is_preparing:
		preparation_cursor_active = true
		Input.set_custom_mouse_cursor(
			PreparationCursorTexture,
			Input.CURSOR_ARROW,
			Vector2(3.0, 2.0)
		)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	else:
		_clear_preparation_cursor()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func _clear_preparation_cursor() -> void:
	if not preparation_cursor_active:
		return
	preparation_cursor_active = false
	Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)

func _recalculate_click_stats() -> void:
	var upgrade_mgr = _upgrade_manager_ref
	if not upgrade_mgr:
		return
	final_click_radius = base_click_radius + upgrade_mgr.get_total_bonus("ClickRadius")
	click_damage = base_click_damage * upgrade_mgr.get_compound_multiplier("ClickDamage")
	click_damage += upgrade_mgr.get_total_bonus("RingDamage")

func _input(event: InputEvent) -> void:
	var game_mgr = _game_manager_ref
	if not game_mgr:
		return
	if game_mgr.current_state != game_mgr.GameState.PLAYING:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_perform_click_sweep()

func _exit_tree() -> void:
	_clear_preparation_cursor()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(delta: float) -> void:
	var game_mgr = _game_manager_ref
	if not game_mgr:
		return
	if game_mgr.current_state != game_mgr.GameState.PLAYING:
		_apply_cursor_state()
		return
		
	# Hide Windows mouse cursor during active gameplay
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		
	if not camera:
		camera = get_node_or_null("../CameraController")
		if not camera:
			camera = get_viewport().get_camera_3d()
		
	if camera and mouse_circle_visual:
		mouse_circle_visual.visible = true
		var plane_pos = project_mouse_to_plane()
		mouse_circle_visual.global_position = Vector3(plane_pos.x, 0.1, plane_pos.y)
		
		mouse_circle_visual.rotate_y(-TAU * delta / 4.0)
		# Pulsing animation: sharp, rapid contraction of 25% repeating every 1.2 seconds
		var loop_time = 1.2
		var t = wrapf(Time.get_ticks_msec() * 0.001, 0.0, loop_time)
		var pulse = 1.0
		var dip_duration = 0.3 # 0.3 seconds to complete the quick pulse contraction
		if t < dip_duration:
			var nt = t / dip_duration
			var dip_amount = 0.25 * sin(nt * PI)
			pulse = 1.0 - dip_amount
			
		mouse_circle_visual.scale = Vector3(final_click_radius * pulse, 1.0, final_click_radius * pulse)
		
		if border_material_ref and inner_material_ref:
			# Fade out slightly as it contracts
			var alpha_factor = lerp(0.5, 1.0, (pulse - 0.75) / 0.25)
			border_material_ref.albedo_color.a = 0.9 * alpha_factor
			inner_material_ref.albedo_color.a = 0.9 * alpha_factor
			
	# Automatic hover damage sweep tick loop (always active)
	var upgrade_mgr = _upgrade_manager_ref
	if not upgrade_mgr:
		return
	var rate_mult = upgrade_mgr.get_multiplier("AutoClickRate")
	var auto_click_interval = base_auto_click_interval / rate_mult
	auto_click_interval = max(0.05, auto_click_interval)
	
	auto_click_timer += delta
	if auto_click_timer >= auto_click_interval:
		auto_click_timer = 0.0
		_perform_click_sweep()

# Raycast projection from camera onto Y=0 plane
func project_mouse_to_plane() -> Vector2:
	if not camera:
		return Vector2.ZERO
	var mouse_pos = get_viewport().get_mouse_position()
	var from = camera.project_ray_origin(mouse_pos)
	var to = camera.project_ray_normal(mouse_pos)
	
	if abs(to.y) < 0.0001:
		return Vector2.ZERO
		
	var t = - from.y / to.y
	var intersection_3d = from + to * t
	return Vector2(intersection_3d.x, intersection_3d.z)

# Apply damage sweep in a circle
func _perform_click_sweep() -> void:
	sweep_at(project_mouse_to_plane())

func sweep_at(click_pos: Vector2) -> void:
	if is_instance_valid(GameManager.mass_combat):
		GameManager.mass_combat.damage_circle(Vector3(click_pos.x, 0, click_pos.y), final_click_radius, click_damage)
	# Query nearby grid cells instead of scanning every active target.
	var targets = GameManager.get_nearby_entities(
		Vector3(click_pos.x, 0.0, click_pos.y),
		final_click_radius + GameManager.MAX_DAMAGEABLE_RADIUS
	)
	
	for target in targets:
		if not target.active:
			continue
			
		# Query entity's circle collision shape radius to calculate exact bounding overlaps
		var target_radius = 0.0
		if "radius" in target:
			target_radius = target.radius * target.scale.x
		else:
			var col_shape = target.get_node_or_null("CollisionShape2D")
			if col_shape and col_shape.shape is CircleShape2D:
				target_radius = col_shape.shape.radius * target.scale.x
			
		var target_pos_2d = target.global_position
		if target is Node3D:
			target_pos_2d = Vector2(target.global_position.x, target.global_position.z)
		var dist = target_pos_2d.distance_to(click_pos)
		
		# Hit if the hover circle overlaps anywhere with the target's physical shape bounds
		if dist <= (final_click_radius + target_radius):
			DamageSystemScript.apply(target, click_damage, DamageSystemScript.Team.ALLY)
