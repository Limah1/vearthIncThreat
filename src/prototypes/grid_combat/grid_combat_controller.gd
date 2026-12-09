extends Node3D
class_name GridCombatController

const GridAllyShipScene: PackedScene = preload("res://src/prototypes/grid_combat/grid_ally_ship.tscn")
const GridDefenseBlockScene: PackedScene = preload("res://src/prototypes/grid_combat/grid_defense_block.tscn")
const SHIP_ACTION_CYAN := Color("#36e8ee")
const SHIP_ROUTE_BLOCKED := Color("#ff4967")
const SHIP_ACTION_INK := Color("#101926")

const ShipRoute = preload("res://src/prototypes/grid_combat/grid_ship_route.gd")
const GridLayoutStoreScript = preload("res://src/core/grid_layout_store.gd")
const FIRST_LEVEL_CONFIG_PATH: String = "res://src/resources/levels/FirstLevelConfig.tres"
const DEFAULT_STARTING_ALLY_SHIPS: int = 4
const DEFAULT_STARTING_DEFENSE_BLOCKS: int = 4

enum ShipMovement { STATIONARY, CLOCKWISE, COUNTERCLOCKWISE }
enum PlacementMode { IDLE, PLACING }
enum PlaceableType { ALLY_SHIP, DEFENSE_BLOCK }

signal layout_restored(restored_actor_count: int, restored_turret_count: int)

@onready var board: GridBoard = $"../GridBoard"
@onready var ally_ships_root: Node2D = $"../AllyShips"
@onready var camera: Camera3D = $"../CameraController"
@onready var spawner: Spawner = $"../Spawner"
@onready var player_cursor: PlayerCursor = $"../PlayerCursor"
@onready var standard_preparation_controller: PreparationController = $"../PreparationController"
@onready var standard_preparation_footer: Control = $"../CanvasLayer/PreparationFooter"
@onready var grid_ui: Control = $"../CanvasLayer/GridPrototypeUI"
@onready var status_label: Label = $"../CanvasLayer/GridPrototypeUI/TopPanel/Margin/VBox/StatusLabel"
@onready var inventory_label: Label = $"../CanvasLayer/GridPrototypeUI/TopPanel/Margin/VBox/InventoryLabel"
@onready var ally_ship_button: Button = $"../CanvasLayer/GridPrototypeUI/Footer/Margin/Buttons/AllyShipButton"
@onready var defense_block_button: Button = $"../CanvasLayer/GridPrototypeUI/Footer/Margin/Buttons/DefenseBlockButton"
@onready var reset_button: Button = $"../CanvasLayer/GridPrototypeUI/Commands/ResetButton"
@onready var start_button: Button = $"../CanvasLayer/GridPrototypeUI/Commands/StartButton"
@onready var return_button: Button = $"../CanvasLayer/GridPrototypeUI/Commands/ReturnButton"
@onready var defense_turret_button: Button = $"../CanvasLayer/GridPrototypeUI/Footer/Margin/Buttons/DefenseTurretButton"
@onready var laser_turret_button: Button = $"../CanvasLayer/GridPrototypeUI/Footer/Margin/Buttons/LaserTurretButton"
@onready var turret_miner_button: Button = $"../CanvasLayer/GridPrototypeUI/Footer/Margin/Buttons/TurretMinerButton"
@onready var rotation_hints: Control = $"../CanvasLayer/GridPrototypeUI/RotationHints"
@onready var arrows: Control = $"../CanvasLayer/GridPrototypeUI/RotationHints/Arrows"

var active: bool = false
var placement_mode: PlacementMode = PlacementMode.IDLE
var selected_placeable_type: PlaceableType = PlaceableType.ALLY_SHIP
var starting_ally_ships: int = DEFAULT_STARTING_ALLY_SHIPS
var starting_defense_blocks: int = DEFAULT_STARTING_DEFENSE_BLOCKS
var minimum_ally_ships_to_start: int = 1
var ally_ships_remaining: int = DEFAULT_STARTING_ALLY_SHIPS
var defense_blocks_remaining: int = DEFAULT_STARTING_DEFENSE_BLOCKS
var preview_actor: Node = null
var preview_anchor_cell: Vector2i = Vector2i(-1, -1)
var preview_orientation: int = 0
var moving_actor: Node = null
var wave_started: bool = false

var placed_actors: Array[Node] = []
var placed_ally_ships: Array[Barrier] = []
var anchor_by_actor: Dictionary = {}
var orientation_by_actor: Dictionary = {}
var type_by_actor: Dictionary = {}
var _layout_io_suspended: bool = false
var ship_movement: Dictionary = {}
var active_ship_routes: Dictionary = {}
var selected_ship: Barrier
var pending_movement: ShipMovement = ShipMovement.STATIONARY
var ship_actions: HBoxContainer
var move_button: Button
var patrol_button: Button
var preview_track: MeshInstance3D
var moving_route_mode: int = ShipMovement.STATIONARY
var last_route_preview_pose := Vector3i(-1, -1, -1)
var patrol_modes: HBoxContainer
var move_options: ButtonGroup
var movement_buttons: Array[Button] = []
var route_preview: ShipRoute


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	if is_instance_valid(GameManager):
		var level_config := GameManager.get_selected_level_config()
		active = is_instance_valid(level_config) and level_config.grid_combat_enabled
		if active:
			if is_instance_valid(level_config.grid_board_config):
				var grid_board := $"../GridBoard" as GridBoard
				grid_board.config = level_config.grid_board_config
			starting_ally_ships = maxi(level_config.starting_ally_ships, 0)
			starting_defense_blocks = GameManager.starting_barriers if level_config.use_player_inventory else level_config.starting_defense_blocks
			minimum_ally_ships_to_start = clampi(
				level_config.minimum_ally_ships_to_start,
				0,
				starting_ally_ships
			)
			ally_ships_remaining = starting_ally_ships
			defense_blocks_remaining = starting_defense_blocks
			GameManager.change_state(GameManager.GameState.PREPARATION, false)

func _ready() -> void:
	if not active:
		visible = false
		grid_ui.visible = false
		set_process(false)
		set_process_input(false)
		set_process_unhandled_input(false)
		return
	var level_config := GameManager.get_selected_level_config()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	_build_move_menu()
	ally_ship_button.pressed.connect(begin_ally_ship_placement)
	defense_block_button.pressed.connect(begin_defense_block_placement)
	reset_button.pressed.connect(reset_prototype)
	start_button.pressed.connect(start_wave)
	return_button.visible = is_instance_valid(level_config) and level_config.level_number <= 0
	return_button.pressed.connect(return_to_first_level)
	defense_turret_button.pressed.connect(_begin_defense_turret_placement)
	laser_turret_button.pressed.connect(_begin_laser_turret_placement)
	turret_miner_button.pressed.connect(_begin_turret_miner_placement)
	GameManager.state_changed.connect(_on_game_state_changed)
	if not standard_preparation_controller.layout_changed.is_connected(_on_turret_layout_changed):
		standard_preparation_controller.layout_changed.connect(_on_turret_layout_changed)
	rotation_hints.visible = false
	arrows.draw.connect(_draw_rotation_arrows)
	_enable_standard_preparation_ui()
	call_deferred("_enable_standard_preparation_ui")
	_sync_prototype_runtime_state()
	call_deferred("_sync_prototype_runtime_state")
	_set_status("Prepare the defense grid, then start the wave.")
	_update_ui()
	call_deferred("_restore_saved_layout")


func _exit_tree() -> void:
	if active and not wave_started:
		save_layout()

func _process(delta: float) -> void:
	if wave_started and not get_tree().paused and GameManager.current_state == GameManager.GameState.PLAYING:
		_advance_ship_routes(delta)
	if not active:
		return
	if placement_mode == PlacementMode.PLACING and is_instance_valid(preview_actor):
		var pointer_world: Vector3 = project_mouse_to_world()
		preview_anchor_cell = board.world_to_cell(pointer_world)
		var footprint: Array[Vector2i] = _get_footprint_cells(
			selected_placeable_type,
			preview_anchor_cell,
			preview_orientation
		)
		var valid := board.are_cells_available(footprint, moving_actor)
		board.set_highlight_cells(footprint, valid)
		if not footprint.is_empty() and board.is_cell_inside(preview_anchor_cell):
			_set_actor_transform(preview_actor, footprint, preview_orientation)
		_update_moving_route_preview()
	else:
		board.clear_highlight()
	_update_rotation_hint_positions()
	if rotation_hints.visible:
		arrows.rotation = fposmod(arrows.rotation + delta * TAU, TAU)
	_update_turret_ui()
	_sync_turret_status()
	_update_move_menu()

func _input(event: InputEvent) -> void:
	if not active:
		return
	if _handle_input_event(event):
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if _handle_input_event(event):
		get_viewport().set_input_as_handled()

func _handle_input_event(event: InputEvent) -> bool:
	# PreparationController owns mouse input while a turret is being positioned
	# or aimed. The grid controller must not select ships or consume that click.
	if _is_turret_interaction_active():
		return false
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and key_event.keycode == KEY_ESCAPE and is_instance_valid(selected_ship):
			_close_move_menu()
			return true
		if placement_mode == PlacementMode.PLACING and key_event.pressed and not key_event.echo:
			if key_event.keycode == KEY_A:
				_rotate_active_ship(-1)
				return true
			elif key_event.keycode == KEY_D:
				_rotate_active_ship(1)
				return true
		return false
	if not event is InputEventMouseButton:
		return false
	var mouse_event := event as InputEventMouseButton
	if not mouse_event.pressed or _pointer_over_move_menu(mouse_event.position):
		return false
	# A placed turret owns clicks on its own footprint. This lets the
	# PreparationController select/configure it before the grid can react.
	if placement_mode == PlacementMode.IDLE and _is_turret_at_screen_position(mouse_event.position):
		return false
	if mouse_event.button_index == MOUSE_BUTTON_RIGHT:
		_close_move_menu()
		if placement_mode == PlacementMode.PLACING:
			var was_moving := is_instance_valid(moving_actor)
			_cancel_preview()
			_set_status("Object restored to its original position." if was_moving else "Placement cancelled.")
		return true
	if mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return false
	# The prototype UI is layered over the inherited production scene. Route
	# this critical action here so an ancestor Control or gameplay input handler
	# cannot swallow the click before Button.pressed is emitted.
	if is_instance_valid(start_button) and start_button.get_global_rect().has_point(mouse_event.position):
		if not start_button.disabled:
			start_wave()
		return true
	if _is_pointer_over_ui(mouse_event.position):
		return false
	var pointer_world: Vector3 = project_screen_to_world(mouse_event.position)
	if placement_mode == PlacementMode.PLACING:
		_commit_preview(board.world_to_cell(pointer_world))
	else:
		var actor := board.occupied_cells.get(board.world_to_cell(pointer_world)) as Node
		if is_instance_valid(actor) and type_by_actor.get(actor) == PlaceableType.ALLY_SHIP:
			_select_move_ship(actor as Barrier)
			return true
		_close_move_menu()
		if is_instance_valid(actor) and type_by_actor.has(actor):
			_begin_actor_move(actor)
	return true

func _begin_actor_move(actor: Node) -> void:
	moving_route_mode = int(ship_movement.get(actor, ShipMovement.STATIONARY))
	if actor == selected_ship and patrol_modes.visible:
		moving_route_mode = pending_movement
	last_route_preview_pose = Vector3i(-1, -1, -1)
	_close_move_menu()
	moving_actor = actor
	preview_actor = actor
	selected_placeable_type = type_by_actor[actor]
	preview_anchor_cell = anchor_by_actor[actor]
	preview_orientation = orientation_by_actor[actor]
	actor.call("set_preview", true)
	placement_mode = PlacementMode.PLACING
	_update_rotation_hint_positions()
	_set_status("A/D gira. Clique para posicionar. Clique direito para cancelar.")


func _move_selected_ship() -> void:
	if is_instance_valid(selected_ship):
		_begin_actor_move(selected_ship)


func begin_ally_ship_placement() -> void:
	_begin_placement(PlaceableType.ALLY_SHIP)

func begin_defense_block_placement() -> void:
	_begin_placement(PlaceableType.DEFENSE_BLOCK)

func _begin_placement(placeable_type: PlaceableType) -> void:
	if not active or _get_remaining(placeable_type) <= 0:
		return
	if _is_turret_interaction_active():
		standard_preparation_controller.commit_pending_layout_changes()
	_cancel_preview()
	moving_route_mode = ShipMovement.STATIONARY
	last_route_preview_pose = Vector3i(-1, -1, -1)
	selected_placeable_type = placeable_type
	preview_anchor_cell = Vector2i(-1, -1)
	preview_orientation = 0
	var scene: PackedScene = GridAllyShipScene if placeable_type == PlaceableType.ALLY_SHIP else GridDefenseBlockScene
	preview_actor = scene.instantiate()
	if not is_instance_valid(preview_actor):
		_set_status("Could not create the placement preview.")
		return
	var structure := preview_actor as Barrier
	var cells_long := 2.9 if placeable_type == PlaceableType.DEFENSE_BLOCK else 1.9
	structure.barrier_config = structure.barrier_config.duplicate() as BarrierConfig
	structure.barrier_config.size = Vector2(0.9, cells_long) * board.config.cell_size
	structure.placed = false
	structure.previewing = true
	ally_ships_root.add_child(structure)
	structure.remove_from_group("barrier")
	structure.set_preview(true)
	placement_mode = PlacementMode.PLACING
	_update_rotation_hint_positions()
	if placeable_type == PlaceableType.ALLY_SHIP:
		_set_status("Ally Ship occupies two cells. A/D rotates; left-click places; right-click cancels.")
	else:
		_set_status("Barrier occupies three cells. The center holds one turret. A/D rotates. Left-click places; right-click cancels.")
	_update_ui()

func reset_prototype() -> void:
	if not active:
		return
	_cancel_preview()
	if is_instance_valid(standard_preparation_controller) and standard_preparation_controller.active:
		standard_preparation_controller.return_all_turrets()
	for actor in placed_actors.duplicate():
		_destroy_actor(actor as Node)
	placed_actors.clear()
	placed_ally_ships.clear()
	anchor_by_actor.clear()
	orientation_by_actor.clear()
	type_by_actor.clear()
	ship_movement.clear()
	active_ship_routes.clear()
	board.clear_occupancy()
	ally_ships_remaining = starting_ally_ships
	defense_blocks_remaining = starting_defense_blocks
	wave_started = false
	_set_status("Grid reset. Select an Ally Ship or Barrier to begin.")
	_update_ui()
	save_layout()

func start_wave() -> void:
	if not active:
		return
	if placed_ally_ships.size() < minimum_ally_ships_to_start:
		_set_status("Place at least %d Ally Ship(s) before starting the wave." % minimum_ally_ships_to_start)
		return
	_cancel_preview()
	var level_config := GameManager.get_selected_level_config()
	if not is_instance_valid(level_config):
		_set_status("Could not load the grid prototype level configuration.")
		return
	if is_instance_valid(standard_preparation_controller):
		standard_preparation_controller.commit_pending_layout_changes()
	save_layout()
	# Re-apply config here. This removes startup-order dependency on main.gd.
	spawner.set_level_config(level_config)
	_enter_gameplay_handoff()
	GameManager.begin_gameplay()
	# Spawner normally starts from state_changed. Explicit call makes this safe
	# when prototype scene entered after the signal connection window.
	if GameManager.current_state == GameManager.GameState.PLAYING:
		spawner.start_spawning()
		_sync_prototype_runtime_state()

func _on_game_state_changed(new_state: GameManager.GameState) -> void:
	if new_state != GameManager.GameState.PLAYING or wave_started:
		return
	# Production PreparationController can also start the shared wave. Keep
	# prototype UI/spawner state synchronized when its Start Wave is clicked.
	_enter_gameplay_handoff()
	spawner.start_spawning()
	_sync_prototype_runtime_state()

func _enter_gameplay_handoff() -> void:
	save_layout()
	_cancel_preview()
	active = false
	wave_started = true
	_start_ship_routes()
	spawner.set_start_blocked(false)
	board.clear_highlight()
	board.hide_placement_guides()
	rotation_hints.visible = false
	grid_ui.visible = false

func return_to_first_level() -> void:
	save_layout()
	var loaded_resource: Resource = load(FIRST_LEVEL_CONFIG_PATH)
	if loaded_resource is LevelConfig:
		GameManager.start_level(loaded_resource as LevelConfig)

func get_placed_ship_count() -> int:
	return placed_ally_ships.size()

func get_placed_defense_block_count() -> int:
	var count: int = 0
	for actor in placed_actors:
		if is_instance_valid(actor) and actor is GridDefenseBlock:
			count += 1
	return count

func get_ships_remaining() -> int:
	return ally_ships_remaining

func get_defense_blocks_remaining() -> int:
	return defense_blocks_remaining

func rotate_selected_left() -> void:
	_rotate_active_ship(-1)

func rotate_selected_right() -> void:
	_rotate_active_ship(1)

func _commit_preview(anchor_cell: Vector2i) -> void:
	if not is_instance_valid(preview_actor):
		return
	var footprint: Array[Vector2i] = _get_footprint_cells(
		selected_placeable_type,
		anchor_cell,
		preview_orientation
	)
	if not board.are_cells_available(footprint, moving_actor):
		_set_status("Every required grid cell must be free and inside the board.")
		return
	var placed_actor := preview_actor as Barrier
	if not board.occupy_cells(footprint, placed_actor):
		return
	_set_actor_transform(placed_actor, footprint, preview_orientation)
	placed_actor.call("set_preview", false)
	rotation_hints.hide()
	board.clear_highlight()
	if placed_actor == moving_actor:
		anchor_by_actor[placed_actor] = anchor_cell
		orientation_by_actor[placed_actor] = preview_orientation
		moving_actor = null
		preview_actor = null
		placement_mode = PlacementMode.IDLE
		_set_status("Peça reposicionada.")
		if selected_placeable_type == PlaceableType.ALLY_SHIP:
			var mode := int(ship_movement.get(placed_actor, ShipMovement.STATIONARY))
			if mode != ShipMovement.STATIONARY and _make_ship_route(placed_actor, mode) == null:
				ship_movement[placed_actor] = ShipMovement.STATIONARY
				_align_placed_ship(placed_actor, ShipMovement.STATIONARY)
				_set_status("Nave reposicionada. A patrulha ficou indisponível nesta posição.")
			_select_move_ship(placed_actor)
		_update_ui()
		save_layout()
		return
	placed_actor.call("set_placed", true)
	placed_actor.add_to_group("barrier")
	placed_actors.append(placed_actor)
	anchor_by_actor[placed_actor] = anchor_cell
	orientation_by_actor[placed_actor] = preview_orientation
	type_by_actor[placed_actor] = selected_placeable_type
	preview_actor = null
	placement_mode = PlacementMode.IDLE

	placed_actor.set_mount_spots_visible(true)
	if selected_placeable_type == PlaceableType.ALLY_SHIP:
		ally_ships_remaining -= 1
		placed_ally_ships.append(placed_actor)
		if not _layout_io_suspended:
			_select_move_ship(placed_actor)
	else:
		defense_blocks_remaining -= 1
	_set_status("Use MOVE para reposicionar a nave ou PATRULHA para escolher o trajeto.")
	_update_ui()
	save_layout()

func _rotate_active_ship(direction: int) -> void:
	if placement_mode == PlacementMode.PLACING and is_instance_valid(preview_actor):
		preview_orientation = posmod(preview_orientation + direction, 4)
		var footprint: Array[Vector2i] = _get_footprint_cells(
			selected_placeable_type,
			preview_anchor_cell,
			preview_orientation
		)
		if board.is_cell_inside(preview_anchor_cell):
			_set_actor_transform(preview_actor, footprint, preview_orientation)
		_set_status("Object rotated 90 degrees.")

func _get_footprint_cells(
	placeable_type: PlaceableType,
	anchor_cell: Vector2i,
	orientation: int
) -> Array[Vector2i]:
	var direction: Vector2i
	var hull_orientation := orientation + 1 if placeable_type == PlaceableType.ALLY_SHIP else orientation
	match posmod(hull_orientation, 4):
		1:
			direction = Vector2i(1, 0)
		2:
			direction = Vector2i(0, -1)
		3:
			direction = Vector2i(-1, 0)
		_:
			direction = Vector2i(0, 1)
	if placeable_type == PlaceableType.DEFENSE_BLOCK:
		return [anchor_cell - direction, anchor_cell, anchor_cell + direction]
	return [anchor_cell, anchor_cell + direction]

func _set_actor_transform(actor: Node, footprint: Array[Vector2i], orientation: int) -> void:
	if not is_instance_valid(actor) or footprint.is_empty():
		return
	var world_position := Vector3.ZERO
	for cell in footprint:
		world_position += board.cell_to_world(cell)
	world_position /= float(footprint.size())
	var hull_orientation := orientation
	if selected_placeable_type == PlaceableType.ALLY_SHIP:
		hull_orientation += _ship_heading_offset(int(ship_movement.get(actor, ShipMovement.STATIONARY)))
	var yaw := float(posmod(hull_orientation, 4)) * PI * 0.5
	actor.call("set_deployment_world_transform", world_position, yaw)


func _ship_heading_offset(mode: int) -> int:
	return -1 if mode == ShipMovement.COUNTERCLOCKWISE else 1


func _align_placed_ship(ship: Barrier, mode: int) -> void:
	var orientation: int = orientation_by_actor[ship]
	var yaw := float(posmod(orientation + _ship_heading_offset(mode), 4)) * PI * 0.5
	ship.set_deployment_world_transform(ship.get_world_position(), yaw)

func project_mouse_to_world() -> Vector3:
	return project_screen_to_world(get_viewport().get_mouse_position())

func project_screen_to_world(screen_position: Vector2) -> Vector3:
	var ray_origin: Vector3 = camera.project_ray_origin(screen_position)
	var ray_direction: Vector3 = camera.project_ray_normal(screen_position)
	if absf(ray_direction.y) < 0.0001:
		return Vector3(ray_origin.x, 0.0, ray_origin.z)
	var distance: float = -ray_origin.y / ray_direction.y
	return ray_origin + ray_direction * distance

func _update_rotation_hint_positions() -> void:
	if not is_instance_valid(preview_actor):
		rotation_hints.hide()
		return
	var world_position := (preview_actor as Barrier).get_world_position()
	world_position.y += 18.0
	if camera.is_position_behind(world_position):
		rotation_hints.visible = false
		return
	rotation_hints.visible = true
	var screen_position := camera.unproject_position(world_position)
	var hint_x := screen_position.x - 194.0
	if hint_x < 0.0:
		hint_x = screen_position.x + 56.0
	rotation_hints.position = Vector2(hint_x, screen_position.y - 28.0)

func _draw_rotation_arrows() -> void:
	for start_angle: float in [0.0, PI]:
		var end_angle := start_angle + PI * 0.72
		arrows.draw_arc(Vector2.ZERO, 13.0, start_angle, end_angle, 16, Color.WHITE, 2.5, true)
		var tip := Vector2.from_angle(end_angle) * 13.0
		var back := Vector2.from_angle(end_angle - PI * 0.5) * 6.0
		var wing := Vector2.from_angle(end_angle) * 4.0
		arrows.draw_line(tip, tip + back + wing, Color.WHITE, 2.5, true)
		arrows.draw_line(tip, tip + back - wing, Color.WHITE, 2.5, true)

func _is_turret_at_screen_position(screen_position: Vector2) -> bool:
	var pointer_world := project_screen_to_world(screen_position)
	var pointer := Vector2(pointer_world.x, pointer_world.z)
	for actor in placed_actors:
		var ship := actor as Barrier
		if not is_instance_valid(ship):
			continue
		for turret_variant in ship.turrets:
			if is_instance_valid(turret_variant) and turret_variant.has_method("contains_world_point"):
				if turret_variant.contains_world_point(pointer):
					return true
	return false

func _is_pointer_over_ui(screen_position: Vector2) -> bool:
	var top_panel := grid_ui.get_node("TopPanel") as Control
	var footer := grid_ui.get_node("Footer") as Control
	var standard_panel := standard_preparation_footer.get_node_or_null("Panel") as Control
	var over_standard_footer: bool = (
		is_instance_valid(standard_panel)
		and standard_panel.is_visible_in_tree()
		and standard_panel.get_global_rect().has_point(screen_position)
	)
	return (
		(grid_ui.get_node("Commands") as Control).get_global_rect().has_point(screen_position)
		or (placement_mode == PlacementMode.IDLE and top_panel.get_global_rect().has_point(screen_position))
		or footer.get_global_rect().has_point(screen_position)
		or over_standard_footer
	)

func _is_turret_interaction_active() -> bool:
	return (
		is_instance_valid(standard_preparation_controller)
		and standard_preparation_controller.active
		and standard_preparation_controller.placement_mode != PreparationController.PlacementMode.NONE
	)

func _cancel_preview() -> void:
	_close_move_menu()
	if is_instance_valid(moving_actor):
		var anchor: Vector2i = anchor_by_actor[moving_actor]
		var orientation: int = orientation_by_actor[moving_actor]
		var footprint := _get_footprint_cells(selected_placeable_type, anchor, orientation)
		_set_actor_transform(moving_actor, footprint, orientation)
		moving_actor.call("set_preview", false)
	elif is_instance_valid(preview_actor):
		_destroy_actor(preview_actor)
	moving_actor = null
	preview_actor = null
	placement_mode = PlacementMode.IDLE
	rotation_hints.hide()
	board.clear_highlight()
	_update_ui()

func _destroy_actor(actor: Node) -> void:
	if not is_instance_valid(actor):
		return
	board.release_occupant(actor)
	if actor is Barrier:
		var ship := actor as Barrier
		ship.clear_turrets()
		if is_instance_valid(ship.visual_3d):
			ship.visual_3d.queue_free()
	actor.queue_free()

func _get_remaining(placeable_type: PlaceableType) -> int:
	return ally_ships_remaining if placeable_type == PlaceableType.ALLY_SHIP else defense_blocks_remaining

func _enable_standard_preparation_ui() -> void:
	var default_controller := standard_preparation_controller
	if is_instance_valid(default_controller):
		default_controller.process_mode = Node.PROCESS_MODE_ALWAYS
		default_controller.set_process_input(true)
		default_controller.set_process_unhandled_input(true)
		var state_callback := Callable(default_controller, "_on_state_changed")
		if not GameManager.state_changed.is_connected(state_callback):
			GameManager.state_changed.connect(state_callback)
	if is_instance_valid(standard_preparation_footer):
		# The grid footer is the only preparation footer in this prototype.
		standard_preparation_footer.process_mode = Node.PROCESS_MODE_DISABLED
		standard_preparation_footer.visible = false

func _sync_prototype_runtime_state() -> void:
	if is_instance_valid(standard_preparation_footer):
		standard_preparation_footer.process_mode = Node.PROCESS_MODE_DISABLED
		standard_preparation_footer.visible = false
	if is_instance_valid(spawner):
		# Never reset Spawner after wave started: set_level_config() clears its
		# batch counters and would silently stop an active wave.
		if not wave_started:
			var level_config := GameManager.get_selected_level_config()
			if is_instance_valid(level_config):
				spawner.set_level_config(level_config)
			spawner.set_start_blocked(true)
		else:
			spawner.set_start_blocked(false)
	if is_instance_valid(player_cursor) and player_cursor.has_method("refresh_state"):
		player_cursor.refresh_state()

func _set_status(message: String) -> void:
	if status_label:
		status_label.text = message

func _update_ui() -> void:
	if inventory_label:
		inventory_label.text = GameManager.get_selected_level_config().level_name
		if minimum_ally_ships_to_start > 0:
			inventory_label.text += "   |   Deploy %d ally ships to start" % minimum_ally_ships_to_start
	if ally_ship_button:
		ally_ship_button.visible = starting_ally_ships > 0
		ally_ship_button.text = "ALLY SHIP (2 CELLS)  x%d" % ally_ships_remaining
		ally_ship_button.disabled = ally_ships_remaining <= 0 or not active
	if defense_block_button:
		defense_block_button.text = "BARRIER (3 CELLS)  x%d" % defense_blocks_remaining
		defense_block_button.disabled = defense_blocks_remaining <= 0 or not active
	if start_button:
		start_button.disabled = not active or placed_ally_ships.size() < minimum_ally_ships_to_start
	_update_turret_ui()

func _begin_defense_turret_placement() -> void:
	if is_instance_valid(standard_preparation_controller):
		_cancel_preview()
		standard_preparation_controller.begin_turret_placement()

func _begin_laser_turret_placement() -> void:
	if is_instance_valid(standard_preparation_controller):
		_cancel_preview()
		standard_preparation_controller.begin_laser_turret_placement()

func _begin_turret_miner_placement() -> void:
	if is_instance_valid(standard_preparation_controller):
		_cancel_preview()
		standard_preparation_controller.begin_turret_miner_placement()

func _update_turret_ui() -> void:
	if not is_instance_valid(standard_preparation_controller):
		return
	# Refresh the production controller's barrier scan because its footer is hidden.
	standard_preparation_controller.get_barrier_count()
	var can_mount := placed_actors.any(func(actor: Barrier) -> bool: return is_instance_valid(actor) and actor.has_available_mount())
	var defense_unlocked := standard_preparation_controller.is_defense_blaster_unlocked()
	var laser_unlocked := standard_preparation_controller.is_laser_turret_unlocked()
	var miner_unlocked := standard_preparation_controller.is_turret_miner_unlocked()
	var defense_available := standard_preparation_controller.get_available_turrets()
	var laser_available := standard_preparation_controller.get_available_laser_turrets()
	var miner_available := standard_preparation_controller.get_available_turret_miners()
	defense_turret_button.text = ("DEFENSE BLASTER  x%d" % defense_available) if defense_unlocked else "DEFENSE BLASTER  LOCKED"
	laser_turret_button.text = ("LASER TURRET  x%d" % laser_available) if laser_unlocked else "LASER TURRET  LOCKED"
	turret_miner_button.text = ("TURRET MINER  x%d" % miner_available) if miner_unlocked else "TURRET MINER  LOCKED"
	defense_turret_button.disabled = not active or not can_mount or not defense_unlocked or defense_available <= 0
	laser_turret_button.disabled = not active or not can_mount or not laser_unlocked or laser_available <= 0
	turret_miner_button.disabled = not active or not can_mount or not miner_unlocked or miner_available <= 0

func _sync_turret_status() -> void:
	if not active or not is_instance_valid(standard_preparation_controller):
		return
	match standard_preparation_controller.placement_mode:
		PreparationController.PlacementMode.POSITIONING:
			_set_status("Click a gold mount on an Ally Ship or Barrier. Right-click cancels.")
		PreparationController.PlacementMode.AIMING:
			_set_status("Aim the turret cone. Drag the handle; left-click confirms; right-click cancels.")


func save_layout() -> bool:
	if _layout_io_suspended or not GridLayoutStoreScript.is_available():
		return false
	var layout_key := _get_layout_key()
	if layout_key.is_empty():
		return false
	var actor_entries: Array = []
	for actor in placed_actors:
		if not is_instance_valid(actor) or not anchor_by_actor.has(actor):
			continue
		var placeable_type: int = int(type_by_actor.get(actor, PlaceableType.DEFENSE_BLOCK))
		var anchor: Vector2i = anchor_by_actor[actor] as Vector2i
		var entry := {
			"type": "ally_ship" if placeable_type == PlaceableType.ALLY_SHIP else "defense_block",
			"anchor": {"x": anchor.x, "y": anchor.y},
			"orientation": int(orientation_by_actor.get(actor, 0)),
		}
		if placeable_type == PlaceableType.ALLY_SHIP:
			entry["movement"] = int(ship_movement.get(actor, ShipMovement.STATIONARY))
		if actor is Barrier:
			entry["turrets"] = _serialize_ship_turrets(actor as Barrier)
		actor_entries.append(entry)
	var layout := {
		"actors": actor_entries,
		"grid_rows": board.config.rows,
	}
	return GridLayoutStoreScript.save_layout(layout_key, layout) == OK


func restore_saved_layout() -> bool:
	return await _restore_saved_layout()


func _restore_saved_layout() -> bool:
	if not active or _layout_io_suspended or not GridLayoutStoreScript.is_available():
		return false
	var layout_key := _get_layout_key()
	if layout_key.is_empty() or not GridLayoutStoreScript.has_layout(layout_key):
		return false
	var layout := GridLayoutStoreScript.load_layout(layout_key)
	var actor_variants: Variant = layout.get("actors", [])
	if not actor_variants is Array:
		return false

	_layout_io_suspended = true
	_clear_deployed_layout_for_restore()
	# Legacy layouts used six centered rows. Keep their world positions.
	var saved_rows := int(layout.get("grid_rows", 6))
	var row_offset := floori(float(board.config.rows - saved_rows) * 0.5)
	var pending_turrets: Array = []
	var restored_turret_count: int = 0
	for actor_variant in actor_variants as Array:
		if not actor_variant is Dictionary:
			continue
		var entry := actor_variant as Dictionary
		var restored_actor := _restore_actor_entry(entry, row_offset)
		if not restored_actor is Barrier:
			continue
		var turret_variants: Variant = entry.get("turrets", [])
		if turret_variants is Array and not (turret_variants as Array).is_empty():
			pending_turrets.append({"ship": restored_actor, "turrets": turret_variants})

	# Barrier visuals define the authored mount offsets and are added deferred.
	# Wait one frame before mounting turrets so restored slots match those visuals.
	if not pending_turrets.is_empty():
		await get_tree().process_frame
	for pending_variant in pending_turrets:
		var pending := pending_variant as Dictionary
		var ship := pending.get("ship") as Barrier
		if not is_instance_valid(ship):
			continue
		for turret_variant in pending.get("turrets", []) as Array:
			if turret_variant is Dictionary and _restore_turret_entry(
				ship,
				turret_variant as Dictionary
			):
				restored_turret_count += 1
	_layout_io_suspended = false
	_set_status("Saved defense layout restored. You can edit it or start the wave.")
	_update_ui()
	layout_restored.emit(placed_actors.size(), restored_turret_count)
	return true


func _clear_deployed_layout_for_restore() -> void:
	_cancel_preview()
	if is_instance_valid(standard_preparation_controller):
		standard_preparation_controller.prepare_inventory_for_layout_restore()
	for actor in placed_actors.duplicate():
		_destroy_actor(actor as Node)
	placed_actors.clear()
	placed_ally_ships.clear()
	anchor_by_actor.clear()
	orientation_by_actor.clear()
	type_by_actor.clear()
	ship_movement.clear()
	active_ship_routes.clear()
	board.clear_occupancy()
	ally_ships_remaining = starting_ally_ships
	defense_blocks_remaining = starting_defense_blocks


func _restore_actor_entry(entry: Dictionary, row_offset: int = 0) -> Node:
	var type_name := String(entry.get("type", ""))
	var placeable_type: PlaceableType
	match type_name:
		"ally_ship":
			placeable_type = PlaceableType.ALLY_SHIP
		"defense_block":
			placeable_type = PlaceableType.DEFENSE_BLOCK
		_:
			return null
	var anchor_data: Variant = entry.get("anchor", {})
	if not anchor_data is Dictionary:
		return null
	var anchor_dictionary := anchor_data as Dictionary
	var anchor := Vector2i(
		int(anchor_dictionary.get("x", -1)),
		int(anchor_dictionary.get("y", -1))
	)
	if anchor.x < 0 or anchor.y < 0:
		return null
	anchor.y += row_offset
	var actor_count_before := placed_actors.size()
	_begin_placement(placeable_type)
	if not is_instance_valid(preview_actor):
		return null
	preview_orientation = posmod(int(entry.get("orientation", 0)), 4)
	_commit_preview(anchor)
	if placed_actors.size() <= actor_count_before:
		_cancel_preview()
		return null
	var actor := placed_actors[-1]
	if placeable_type == PlaceableType.ALLY_SHIP:
		var movement := int(entry.get("movement", ShipMovement.STATIONARY))
		if movement == ShipMovement.CLOCKWISE or movement == ShipMovement.COUNTERCLOCKWISE:
			ship_movement[actor] = movement
			_align_placed_ship(actor as Barrier, movement)
	return actor


func _restore_turret_entry(ship: Barrier, entry: Dictionary) -> bool:
	if not is_instance_valid(standard_preparation_controller):
		return false
	return standard_preparation_controller.restore_turret_configuration(
		ship,
		String(entry.get("type", "defense_blaster")),
		int(entry.get("mount_slot", -1)),
		float(entry.get("center_yaw", 0.0)),
		float(entry.get("cone_angle", 90.0))
	)


func _serialize_ship_turrets(ship: Barrier) -> Array:
	var result: Array = []
	for turret_variant in ship.turrets:
		var turret := turret_variant as DefenseBlaster
		if not is_instance_valid(turret):
			continue
		var mount_slot := _get_turret_mount_slot(ship, turret)
		if mount_slot < 0:
			continue
		result.append({
			"type": turret.get_turret_type_id(),
			"mount_slot": mount_slot,
			"center_yaw": turret.get_center_yaw(),
			"cone_angle": turret.get_cone_angle(),
		})
	return result


func _get_turret_mount_slot(ship: Barrier, turret: DefenseBlaster) -> int:
	for slot_index in range(ship.mount_slot_offsets.size()):
		if turret.local_offset.is_equal_approx(ship.get_mount_slot_offset(slot_index)):
			return slot_index
	return -1


func _get_layout_key() -> String:
	if not is_instance_valid(GameManager):
		return ""
	if not GameManager.selected_level_config_path.is_empty():
		return GameManager.selected_level_config_path
	var level_config := GameManager.get_selected_level_config()
	return level_config.resource_path if is_instance_valid(level_config) else ""


func _on_turret_layout_changed() -> void:
	if active and not wave_started:
		save_layout()


func _build_move_menu() -> void:
	ship_actions = HBoxContainer.new()
	ship_actions.name = "ShipActions"
	ship_actions.theme = _make_ship_action_theme()
	ship_actions.add_theme_constant_override("separation", 6)
	grid_ui.add_child(ship_actions)
	ship_actions.add_to_group("placement_panels")
	ship_actions.hide()

	move_button = Button.new()
	move_button.name = "MoveButton"
	move_button.text = "MOVE"
	move_button.icon = preload("res://src/assets/UI/ship_move.png")
	move_button.add_theme_constant_override("icon_max_width", 20)
	move_button.pressed.connect(_move_selected_ship)
	ship_actions.add_child(move_button)

	patrol_button = Button.new()
	patrol_button.name = "PatrolButton"
	patrol_button.text = "PATRULHA"
	patrol_button.toggle_mode = true
	patrol_button.icon = preload("res://src/assets/UI/ship_patrol.png")
	patrol_button.add_theme_constant_override("icon_max_width", 20)
	patrol_button.pressed.connect(_open_move_panel)
	ship_actions.add_child(patrol_button)

	patrol_modes = HBoxContainer.new()
	patrol_modes.name = "PatrolModes"
	patrol_modes.add_theme_constant_override("separation", 4)
	ship_actions.add_child(patrol_modes)
	move_options = ButtonGroup.new()
	var labels: Array[String] = ["Estacionário", "Horário", "Anti-horário"]
	var symbols: Array[String] = ["■", "↻", "↺"]
	movement_buttons.resize(labels.size())
	for mode in [ShipMovement.CLOCKWISE, ShipMovement.COUNTERCLOCKWISE, ShipMovement.STATIONARY]:
		var option := Button.new()
		option.text = symbols[mode]
		option.tooltip_text = labels[mode]
		option.add_theme_font_size_override("font_size", 20)
		option.toggle_mode = true
		option.button_group = move_options
		option.pressed.connect(_preview_ship_movement.bind(mode))
		patrol_modes.add_child(option)
		movement_buttons[mode] = option

	var confirm := Button.new()
	confirm.text = "✓"
	confirm.tooltip_text = "Confirmar patrulha"
	confirm.add_theme_font_size_override("font_size", 20)
	confirm.pressed.connect(_confirm_ship_movement)
	patrol_modes.add_child(confirm)
	patrol_modes.hide()


func _make_ship_action_theme() -> Theme:
	var theme := Theme.new()
	theme.set_font_size("font_size", "Button", 15)
	theme.set_constant("h_separation", "Button", 7)
	theme.set_stylebox("normal", "Button", _ship_action_frame(Color("#202a40"), SHIP_ACTION_CYAN, 10.0, 7.0))
	theme.set_stylebox("hover", "Button", _ship_action_frame(Color("#294357"), SHIP_ACTION_CYAN, 10.0, 7.0))
	var selected := _ship_action_frame(SHIP_ACTION_CYAN, SHIP_ACTION_CYAN, 10.0, 7.0)
	theme.set_stylebox("pressed", "Button", selected)
	theme.set_stylebox("hover_pressed", "Button", selected)
	theme.set_stylebox("disabled", "Button", _ship_action_frame(Color("#202637"), Color("#546277"), 10.0, 7.0))
	var focus := _ship_action_frame(Color.TRANSPARENT, Color("#eafcff"), 0.0, 0.0)
	focus.draw_center = false
	focus.set_expand_margin_all(2.0)
	theme.set_stylebox("focus", "Button", focus)
	theme.set_color("font_color", "Button", Color("#f5fbff"))
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", SHIP_ACTION_INK)
	theme.set_color("font_hover_pressed_color", "Button", SHIP_ACTION_INK)
	theme.set_color("font_disabled_color", "Button", Color("#a4b0c3"))
	theme.set_color("icon_pressed_color", "Button", SHIP_ACTION_INK)
	theme.set_color("icon_hover_pressed_color", "Button", SHIP_ACTION_INK)
	return theme


func _ship_action_frame(fill: Color, border: Color, horizontal: float, vertical: float) -> StyleBoxFlat:
	var frame := StyleBoxFlat.new()
	frame.bg_color = fill
	frame.border_color = border
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(6)
	frame.corner_detail = 1
	frame.content_margin_left = horizontal
	frame.content_margin_right = horizontal
	frame.content_margin_top = vertical
	frame.content_margin_bottom = vertical
	return frame


func _select_move_ship(ship: Barrier) -> void:
	_close_move_menu()
	selected_ship = ship
	ship_actions.show()
	ship_actions.reset_size()
	_position_move_menu()
	_show_route_outline(ship, anchor_by_actor[ship])


func _open_move_panel() -> void:
	if not is_instance_valid(selected_ship):
		return
	if patrol_modes.visible:
		patrol_button.set_pressed_no_signal(false)
		patrol_modes.hide()
		ship_actions.reset_size()
		_restore_selected_ship_heading()
		_show_route_outline(selected_ship, anchor_by_actor[selected_ship])
		return
	patrol_button.set_pressed_no_signal(true)
	patrol_modes.show()
	ship_actions.reset_size()
	var mode := int(ship_movement.get(selected_ship, ShipMovement.STATIONARY))
	_preview_ship_movement(mode)
	movement_buttons[mode].grab_focus()


func _close_move_menu() -> void:
	_restore_selected_ship_heading()
	selected_ship = null
	_clear_route_preview()
	if is_instance_valid(ship_actions):
		ship_actions.hide()
		patrol_button.set_pressed_no_signal(false)
		patrol_modes.hide()


func _clear_route_preview() -> void:
	route_preview = null
	if is_instance_valid(preview_track):
		preview_track.hide()
		preview_track.queue_free()
	preview_track = null


func _restore_selected_ship_heading() -> void:
	if is_instance_valid(selected_ship):
		var mode := int(ship_movement.get(selected_ship, ShipMovement.STATIONARY))
		_align_placed_ship(selected_ship, mode)


func _pointer_over_move_menu(point: Vector2) -> bool:
	return ship_actions.visible and ship_actions.get_global_rect().has_point(point)


func _position_move_menu() -> void:
	var screen := camera.unproject_position(selected_ship.get_world_position())
	var viewport_size := get_viewport().get_visible_rect().size
	var offset := Vector2(-ship_actions.size.x * 0.5, 22.0)
	ship_actions.global_position = (screen + offset).clamp(
		Vector2.ZERO, (viewport_size - ship_actions.size).max(Vector2.ZERO)
	)


func _update_move_menu() -> void:
	if not is_instance_valid(selected_ship) or _is_turret_interaction_active():
		if ship_actions.visible:
			_close_move_menu()
		return
	_position_move_menu()


func _preview_ship_movement(mode: int) -> void:
	if not is_instance_valid(selected_ship):
		return
	_clear_route_preview()
	pending_movement = mode as ShipMovement
	movement_buttons[mode].set_pressed_no_signal(true)
	_align_placed_ship(selected_ship, mode)
	var anchor: Vector2i = anchor_by_actor[selected_ship]
	if pending_movement == ShipMovement.STATIONARY:
		_show_route_outline(selected_ship, anchor)
		_set_status("Nave estacionária.")
		return
	var block_reason := _show_route_preview(selected_ship, anchor, pending_movement)
	_set_status("Patrulha disponível." if block_reason.is_empty() else block_reason)


func _update_moving_route_preview() -> void:
	if selected_placeable_type != PlaceableType.ALLY_SHIP:
		return
	var cell := preview_anchor_cell
	var pose_key := Vector3i(cell.x, cell.y, preview_orientation)
	if pose_key == last_route_preview_pose:
		return
	last_route_preview_pose = pose_key
	_clear_route_preview()
	if not board.is_cell_inside(cell):
		_set_status("Não é possível posicionar a nave fora do grid.")
		return
	var ship := preview_actor as Barrier
	var mode := moving_route_mode
	if mode == ShipMovement.STATIONARY:
		mode = ShipMovement.CLOCKWISE
	var block_reason := _show_route_preview(ship, cell, mode, true)
	_set_status("Clique para posicionar a nave." if block_reason.is_empty() else block_reason)



func _show_route_outline(ship: Barrier, anchor: Vector2i) -> void:
	_clear_route_preview()
	route_preview = _make_ship_route(ship, ShipMovement.CLOCKWISE, anchor, true)
	_draw_preview_track(Color.WHITE, false)


func _show_route_preview(ship: Barrier, anchor: Vector2i, mode: int, moving: bool = false) -> String:
	route_preview = _make_ship_route(ship, mode, anchor, true)
	var block_reason := _route_block_reason(route_preview)
	_draw_preview_track(Color.WHITE if block_reason.is_empty() else SHIP_ROUTE_BLOCKED, not moving)
	return block_reason


func _route_block_reason(route: ShipRoute) -> String:
	var blocked_cell: Variant = route.first_blocked_cell()
	if blocked_cell == null:
		return ""
	var cell: Vector2i = blocked_cell
	if not board.is_cell_inside(cell):
		return "Patrulha bloqueada: o casco sairia do grid."
	var location := " (coluna %d, linha %d)." % [cell.x + 1, cell.y + 1]
	if board.config.is_cell_blocked(cell):
		return "Patrulha bloqueada: área reservada ao planeta" + location
	var occupant: Node = board.occupied_cells.get(cell)
	if type_by_actor.get(occupant) == PlaceableType.ALLY_SHIP:
		return "Patrulha bloqueada: outra nave" + location
	if type_by_actor.get(occupant) == PlaceableType.DEFENSE_BLOCK:
		return "Patrulha bloqueada: barreira" + location
	return "Patrulha bloqueada: célula ocupada" + location


func _confirm_ship_movement() -> void:
	if not is_instance_valid(selected_ship):
		return
	var mode := pending_movement
	var blocked := mode != ShipMovement.STATIONARY and _make_ship_route(selected_ship, mode) == null
	if blocked:
		mode = ShipMovement.STATIONARY
	ship_movement[selected_ship] = mode
	_align_placed_ship(selected_ship, mode)
	_set_status("Rota bloqueada. Nave mantida na posição original." if blocked else "Movimento da nave salvo.")
	save_layout()
	_close_move_menu()


func _draw_preview_track(color: Color, show_direction: bool) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	preview_track = MeshInstance3D.new()
	preview_track.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var track_mesh := ImmediateMesh.new()
	track_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	var width := board.config.cell_size * 0.045
	for index in range(route_preview.path.size() - 1):
		var start := to_local(board.cell_to_world(route_preview.path[index]) + Vector3.UP * 6.0)
		var finish := to_local(board.cell_to_world(route_preview.path[index + 1]) + Vector3.UP * 6.0)
		if start.is_equal_approx(finish):
			continue
		var direction := (finish - start).normalized()
		var side := direction.cross(Vector3.UP) * width
		var head := start if index == 0 else start - direction * width
		var tail := finish + direction * width
		var corners := [head + side, head - side, tail + side, tail - side]
		for corner_index in [0, 1, 2, 2, 1, 3]:
			track_mesh.surface_add_vertex(corners[corner_index])
		if show_direction and index % 3 == 1:
			var center := start.lerp(finish, 0.5)
			var base := center - direction * width * 1.5
			track_mesh.surface_add_vertex(base + side * 2.7)
			track_mesh.surface_add_vertex(base - side * 2.7)
			track_mesh.surface_add_vertex(center + direction * width * 3.0)
	track_mesh.surface_end()
	preview_track.mesh = track_mesh
	add_child(preview_track)


func _make_ship_route(
	ship: Barrier, mode: int, anchor: Vector2i = Vector2i(-1, -1), allow_blocked: bool = false
) -> ShipRoute:
	if anchor == Vector2i(-1, -1):
		anchor = anchor_by_actor[ship]
	var orientation := preview_orientation if ship == preview_actor else int(orientation_by_actor[ship])
	var route := ShipRoute.new(board, ship, anchor, orientation, mode == ShipMovement.CLOCKWISE)
	return route if allow_blocked or route.is_clear() else null


func _start_ship_routes() -> void:
	for ship in placed_ally_ships:
		var mode := int(ship_movement.get(ship, ShipMovement.STATIONARY))
		if mode == ShipMovement.STATIONARY or not is_instance_valid(ship) or not ship.active:
			continue
		var route := _make_ship_route(ship, mode)
		if route != null:
			active_ship_routes[ship] = route


func _advance_ship_routes(delta: float) -> void:
	for actor in active_ship_routes.keys():
		var ship := actor as Barrier if is_instance_valid(actor) else null
		if not is_instance_valid(ship) or not ship.active:
			active_ship_routes.erase(actor)
			continue
		var route: ShipRoute = active_ship_routes[actor]
		if not route.advance(delta):
			active_ship_routes.erase(actor)
