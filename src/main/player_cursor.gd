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

var mouse_circle_visual: DamageReticle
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
	
	var overlay := CanvasLayer.new()
	overlay.layer = 100
	add_child(overlay)
	mouse_circle_visual = DamageReticle.new()
	overlay.add_child(mouse_circle_visual)

	# Connect dynamic stats calculations
	_recalculate_click_stats()
	get_node("/root/UpgradeManager").upgrade_purchased.connect(func(_id, _lvl): _recalculate_click_stats())
	_apply_cursor_state()

# Screen-space geometry stays crisp over bright ships and 3D effects.
class DamageReticle extends Node2D:
	const INK := Color("#020817")
	const CYAN := Color("#00f5ff")
	const PULSE_SECONDS := 0.12
	var _remaining := 0.0
	var _confirmed := false
	var _range_px := 0.0

	func pulse(confirmed: bool) -> void:
		_confirmed = confirmed
		_remaining = PULSE_SECONDS
		queue_redraw()

	func update_visual(delta: float, range_px: float) -> void:
		if _remaining > 0.0 or not is_equal_approx(_range_px, range_px):
			_remaining = maxf(0.0, _remaining - delta)
			_range_px = range_px
			queue_redraw()

	func _draw() -> void:
		var strength := _remaining / PULSE_SECONDS
		var radius := 20.0 - 3.0 * strength
		var accent := CYAN.lerp(Color.WHITE, strength if _confirmed else 0.0)
		# The range ring tracks upgrades independently of the animated sight.
		if _range_px > 28.0:
			draw_arc(Vector2.ZERO, _range_px, 0.0, TAU, 80, Color(INK, 0.7), 3.0, true)
			draw_arc(Vector2.ZERO, _range_px, 0.0, TAU, 80, Color(CYAN, 0.75), 1.5, true)
		for i in range(4):
			var angle := i * TAU / 4.0
			var axis := Vector2.from_angle(angle)
			var start := angle + 0.28
			var end := angle + PI / 2.0 - 0.28
			draw_arc(Vector2.ZERO, radius, start - 0.1, end + 0.1, 16, INK, 8.0, true)
			draw_arc(Vector2.ZERO, radius, start, end, 16, Color.WHITE, 3.0, true)
			draw_line(axis * (radius - 10.0), axis * (radius + 7.0), INK, 8.0, true)
			draw_line(axis * (radius - 8.0), axis * (radius + 5.0), accent, 4.0, true)
		draw_circle(Vector2.ZERO, 5.0, INK, true, -1.0, true)
		draw_circle(Vector2.ZERO, 2.5, Color.WHITE, true, -1.0, true)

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
		var mouse := get_viewport().get_mouse_position()
		mouse_circle_visual.position = mouse
		var center := project_mouse_to_plane()
		var edge := Vector3(center.x + final_click_radius, 0.0, center.y)
		mouse_circle_visual.update_visual(delta, mouse.distance_to(camera.unproject_position(edge)))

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
	var confirmed := false
	var queued := false
	if is_instance_valid(GameManager.mass_combat):
		var result: int = GameManager.mass_combat.damage_circle(Vector3(click_pos.x, 0, click_pos.y), final_click_radius, click_damage)
		if GameManager.mass_combat is EnemyGPUCombat:
			queued = result > 0
		else:
			confirmed = result > 0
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
			if DamageSystemScript.apply(target, click_damage, DamageSystemScript.Team.ALLY):
				confirmed = true

	if (confirmed or queued) and mouse_circle_visual:
		mouse_circle_visual.pulse(confirmed)
