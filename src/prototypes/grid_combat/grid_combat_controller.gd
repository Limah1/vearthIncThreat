extends Node3D
class_name GridCombatController

const GridAllyShipScene: PackedScene = preload("res://src/prototypes/grid_combat/grid_ally_ship.tscn")
const ShipScene: PackedScene = preload("res://src/prototypes/grid_combat/ship.tscn")
const GridDefenseBlockScene: PackedScene = preload("res://src/prototypes/grid_combat/grid_defense_block.tscn")
const GridRingScene: PackedScene = preload("res://src/prototypes/grid_combat/grid_ring.tscn")
const SHIP_ACTION_LINE := Color("#faf9f2")
const ROUTE_COLOR := Color("#ffdf36")
const SHIP_ROUTE_BLOCKED := Color("#ff4967")
const SHIP_ACTION_INK := Color("#080908")
const ROUTE_HANDLE_RADIUS := 13.0
const STEP := TAU / 36.0
const REPEAT_DELAY := 0.32
const REPEAT_INTERVAL := 0.105
const SNAP_RANGE := 0.55
const SIZES := [Vector2(2, 3), Vector2(0.9, 2.9), Vector2(1.9, 1.9), Vector2(0.9, 1.1)]

const ShipRoute = preload("res://src/prototypes/grid_combat/grid_ship_route.gd")
const GridLayoutStoreScript = preload("res://src/core/grid_layout_store.gd")
const FIRST_LEVEL_CONFIG_PATH: String = "res://src/resources/levels/FirstLevelConfig.tres"
const DEFAULT_STARTING_ALLY_SHIPS: int = 4
const DEFAULT_STARTING_DEFENSE_BLOCKS: int = 4

enum ShipMovement { STATIONARY, CLOCKWISE, COUNTERCLOCKWISE }
enum PlacementMode { IDLE, PLACING }
enum PlaceableType { ALLY_SHIP, DEFENSE_BLOCK, RING, SHIP }
const PLACEABLE_NAMES := ["ally_ship", "defense_block", "ring", "ship"]
const SHIP_TYPES := [PlaceableType.ALLY_SHIP, PlaceableType.SHIP]

signal layout_restored(restored_actor_count: int, restored_turret_count: int)

@onready var board: GridBoard = $"../GridBoard"
@onready var ally_ships_root: Node2D = $"../AllyShips"
@onready var camera: Camera3D = $"../CameraController"
@onready var spawner: Spawner = $"../Spawner"
@onready var player_cursor: PlayerCursor = $"../PlayerCursor"
@onready var standard_preparation_controller: PreparationController = $"../PreparationController"
@onready var standard_preparation_footer: Control = $"../CanvasLayer/PreparationFooter"
@onready var grid_ui: Control = $"../CanvasLayer/GridPrototypeUI"
@onready var title: Label = $"../CanvasLayer/GridPrototypeUI/TopPanel/Margin/VBox/Title"
@onready var status_label: Label = $"../CanvasLayer/GridPrototypeUI/TopPanel/Margin/VBox/StatusLabel"
@onready var inventory_label: Label = $"../CanvasLayer/GridPrototypeUI/TopPanel/Margin/VBox/InventoryLabel"
@onready var ship_button: Button = $"../CanvasLayer/GridPrototypeUI/Footer/Margin/Buttons/ShipButton"
@onready var ally_ship_button: Button = $"../CanvasLayer/GridPrototypeUI/Footer/Margin/Buttons/AllyShipButton"
@onready var defense_block_button: Button = $"../CanvasLayer/GridPrototypeUI/Footer/Margin/Buttons/DefenseBlockButton"
@onready var ring_button: Button = $"../CanvasLayer/GridPrototypeUI/Footer/Margin/Buttons/RingButton"
@onready var reset_button: Button = $"../CanvasLayer/GridPrototypeUI/Commands/ResetButton"
@onready var start_button: Button = $"../CanvasLayer/GridPrototypeUI/Commands/StartButton"
const HoldToConfirm := preload("res://ui_kit/hold_to_confirm.gd")
var start_hold: HoldToConfirm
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
var starting_rotating_barriers: int = 0
var minimum_ally_ships_to_start: int = 1
var ally_ships_remaining: int = DEFAULT_STARTING_ALLY_SHIPS
var defense_blocks_remaining: int = DEFAULT_STARTING_DEFENSE_BLOCKS
var rotating_barriers_remaining: int = 0
var preview_actor: Node = null
var preview_center := Vector2.ZERO
var measure := Label.new()
var ruler := Control.new()
var preview_orientation: int = 0
var _held_turn := 0
var _repeat_time := 0.0
var _turn_error := 0.0
var _angular_velocity := 0.0
var _snapped := false
var _snap_highlighted := false
var _snap_elapsed := 0.0
var _placement_hint: Label
var _placement_outline: GridBoard.Footprint
var _patrol_conflict: GridBoard.Footprint
var moving_actor: Node = null
var wave_started: bool = false
var _returned_turrets: Dictionary = {}
var _undo_return_button: Button

var placed_actors: Array[Node] = []
var placed_ally_ships: Array[Barrier] = []
var anchor_by_actor: Dictionary = {}
var orientation_by_actor: Dictionary = {}
var type_by_actor: Dictionary = {}
var _layout_io_suspended: bool = false
var ship_movement: Dictionary = {}
var ship_route_extensions: Dictionary = {}
var ship_route_shapes: Dictionary = {}
var active_ship_routes: Dictionary = {}
var selected_ship: Barrier
var pending_movement: ShipMovement = ShipMovement.STATIONARY
var ship_actions: HBoxContainer
var move_button: Button
var patrol_button: Button
var preview_track: MeshInstance3D
var confirmed_tracks: Dictionary = {}
var confirmed_routes: Dictionary = {}
var moving_route_mode: int = ShipMovement.STATIONARY
var last_route_preview_pose := Vector3.INF
var _moving_route_blocker := ""
var patrol_modes: HBoxContainer
var move_options: ButtonGroup
var movement_buttons: Array[Button] = []
var route_preview: ShipRoute
var _patrol_preview_label: Label
var _patrol_preview_blocked := false
var route_overlay: Control
var dragged_route_side := -1
var route_drag_origin: Vector3
var route_drag_extension: Vector3i
var route_drag_factors: PackedFloat32Array
var route_drag_radius: float
var draft_route_extension := Vector3i(-1, -1, -1)
var draft_route_factors := PackedFloat32Array()


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	if is_instance_valid(GameManager):
		var level_config := GameManager.get_selected_level_config()
		active = is_instance_valid(level_config) and level_config.grid_combat_enabled
		if active:
			var grid_board := $"../GridBoard" as GridBoard
			if is_instance_valid(level_config.grid_board_config):
				grid_board.config = level_config.grid_board_config
			grid_board.placement_area_bonus = UpgradeManager.grid_expansion_for_level(level_config)
			starting_ally_ships = maxi(level_config.starting_ally_ships, 0)
			starting_defense_blocks = level_config.starting_defense_blocks
			if level_config.use_player_inventory:
				starting_ally_ships += int(UpgradeManager.get_total_bonus("AllyShipAmount"))
				var barrier_bonus := int(UpgradeManager.get_total_bonus("BarrierAmount"))
				starting_defense_blocks = GameManager.starting_barriers + barrier_bonus
			minimum_ally_ships_to_start = clampi(
				level_config.minimum_ally_ships_to_start,
				0,
				starting_ally_ships
			)
			ally_ships_remaining = starting_ally_ships
			defense_blocks_remaining = starting_defense_blocks
			starting_rotating_barriers = int(UpgradeManager.get_total_bonus("RotatingBarrierAmount"))
			rotating_barriers_remaining = starting_rotating_barriers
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
	preload("res://src/ui/terminal/vearth_theme.gd").apply(grid_ui)
	title.text = "VEARTH OS  /  PREPARAÇÃO  /  MISSÃO %02d" % level_config.level_number
	var title_plate := StyleBoxFlat.new()
	title_plate.bg_color = SHIP_ACTION_LINE
	title.add_theme_stylebox_override("normal", title_plate)
	title.draw.connect(_draw_title_stripes)
	_build_move_menu()
	ship_button.pressed.connect(_begin_placement.bind(PlaceableType.SHIP))
	ally_ship_button.pressed.connect(begin_ally_ship_placement)
	defense_block_button.pressed.connect(begin_defense_block_placement)
	ring_button.pressed.connect(_begin_placement.bind(PlaceableType.RING))
	reset_button.pressed.connect(reset_prototype)
	start_button.tooltip_text = "Segure por 1,5 s para iniciar a onda. Solte para cancelar."
	start_hold = HoldToConfirm.new(start_button)
	start_hold.confirmed.connect(start_wave)
	return_button.visible = is_instance_valid(level_config) and level_config.level_number <= 0
	return_button.pressed.connect(return_to_first_level)
	defense_turret_button.pressed.connect(_begin_defense_turret_placement)
	laser_turret_button.pressed.connect(_begin_laser_turret_placement)
	turret_miner_button.pressed.connect(_begin_turret_miner_placement)
	GameManager.state_changed.connect(_on_game_state_changed)
	if not standard_preparation_controller.layout_changed.is_connected(_on_turret_layout_changed):
		standard_preparation_controller.layout_changed.connect(_on_turret_layout_changed)
	standard_preparation_controller.status_changed.connect(_on_turret_status_changed)
	standard_preparation_controller.return_shortcut_pressed.connect(_return_turrets_with_undo)
	standard_preparation_controller.turret_mounted.connect(_expire_turret_return_undo)
	_undo_return_button = Button.new()
	_undo_return_button.text = "TORRES DEVOLVIDAS  /  DESFAZER"
	_undo_return_button.hide()
	_undo_return_button.pressed.connect(_undo_turret_return)
	status_label.get_parent().add_child(_undo_return_button)
	rotation_hints.visible = false
	arrows.draw.connect(_draw_rotation_arrows)
	measure.mouse_filter = Control.MOUSE_FILTER_IGNORE
	measure.position = Vector2(-28, 58)
	measure.size.x = 200
	measure.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	measure.add_theme_font_size_override("font_size", 15)
	measure.add_theme_constant_override("outline_size", 5)
	measure.add_theme_color_override("font_outline_color", SHIP_ACTION_INK)
	rotation_hints.add_child(measure)
	ruler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ruler.position = Vector2(72, 91)
	ruler.draw.connect(_draw_unit_ruler)
	rotation_hints.add_child(ruler)
	_enable_standard_preparation_ui()
	call_deferred("_enable_standard_preparation_ui")
	_sync_prototype_runtime_state()
	call_deferred("_sync_prototype_runtime_state")
	if GameManager.current_state == GameManager.GameState.PREPARATION:
		_on_game_state_changed(GameManager.GameState.PREPARATION)
	_set_status("Posicione as defesas dentro do círculo. Use A/D para girar a peça.")
	_update_ui()
	call_deferred("_restore_saved_layout")


func _draw_title_stripes() -> void:
	# Leave room for the caption when the OS substitutes a wider font.
	var text_width := title.get_theme_font("font").get_string_size(
		title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title.get_theme_font_size("font_size")).x
	var edge := floorf((title.size.x - text_width) * 0.5) - 12.0
	if edge <= 6.0:
		return
	for y in range(6, int(title.size.y) - 4, 4):
		title.draw_line(Vector2(6, y), Vector2(edge, y), SHIP_ACTION_INK, 2)
		title.draw_line(Vector2(title.size.x - edge, y), Vector2(title.size.x - 6, y), SHIP_ACTION_INK, 2)

func _exit_tree() -> void:
	if active and not wave_started:
		save_layout()

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if wave_started and GameManager.current_state == GameManager.GameState.PLAYING:
		_advance_ship_routes(delta)
	if not active or GameManager.current_state != GameManager.GameState.PREPARATION:
		return
	if placement_mode == PlacementMode.PLACING and is_instance_valid(preview_actor):
		_advance_turn(delta)
		preview_center = _placement_anchor(project_mouse_to_world())
		var area := _preview_area(preview_center)
		var reason := _placement_reason(area)
		board.show_area(area, reason.is_empty(), _snapped)
		_apply_pose(preview_actor as Barrier, area, _turn_error)
		_update_moving_route_preview()
		_update_placement_feedback(area, reason, delta)
	else:
		board.clear_highlight()
	_update_rotation_hint_positions()
	if rotation_hints.visible:
		arrows.rotation = -(_target_yaw() + _turn_error)
	_update_turret_ui()
	_sync_selected_tool()
	_update_move_menu()
	if _patrol_preview_label.visible and route_preview != null:
		route_preview.advance_phase(delta)
		var screen := camera.unproject_position(route_preview.current_position())
		_patrol_preview_label.position = (screen + Vector2(16.0, -30.0)).clamp(
			Vector2.ZERO, (get_viewport().get_visible_rect().size - _patrol_preview_label.size).max(Vector2.ZERO))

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
	if get_tree().paused or GameManager.current_state != GameManager.GameState.PREPARATION:
		return false
	# PreparationController owns mouse input while a turret is being positioned
	# or aimed. The grid controller must not select ships or consume that click.
	if _is_turret_interaction_active():
		return false
	if dragged_route_side >= 0 and event is InputEventMouseMotion:
		_update_route_drag(event.position)
		return true
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and key_event.keycode == KEY_ESCAPE and is_instance_valid(selected_ship):
			_close_move_menu()
			return true
		if placement_mode == PlacementMode.PLACING and key_event.keycode in [KEY_A, KEY_D]:
			var direction := 1 if key_event.keycode == KEY_A else -1
			if not key_event.echo:
				if key_event.pressed:
					_held_turn = direction
					_repeat_time = REPEAT_DELAY
					_rotate_active_ship(direction)
				elif _held_turn == direction:
					_held_turn = 0
			return true
		return false
	if not event is InputEventMouseButton:
		return false
	var mouse_event := event as InputEventMouseButton
	if mouse_event.button_index == MOUSE_BUTTON_LEFT and dragged_route_side >= 0:
		if not mouse_event.pressed:
			_finish_route_drag(mouse_event.position)
		return true
	if not mouse_event.pressed or _pointer_over_move_menu(mouse_event.position):
		return false
	if mouse_event.button_index == MOUSE_BUTTON_LEFT and not _is_pointer_over_ui(mouse_event.position):
		if _begin_route_drag(mouse_event.position):
			return true
	if mouse_event.button_index == MOUSE_BUTTON_RIGHT:
		_close_move_menu()
		if placement_mode == PlacementMode.PLACING:
			var was_moving := is_instance_valid(moving_actor)
			_cancel_preview()
			standard_preparation_controller.play_interaction_sound(ConstructionAudio.Event.CANCEL)
			_set_status("Peça restaurada à posição original." if was_moving else "Posicionamento cancelado.")
		return true
	if mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return false
	# The inherited UI can intercept the press before it reaches the button.
	if is_instance_valid(start_button) and start_button.get_global_rect().has_point(mouse_event.position):
		start_button.grab_focus()
		start_hold.begin()
		return true
	if _is_pointer_over_ui(mouse_event.position):
		return false
	if placement_mode == PlacementMode.IDLE and standard_preparation_controller.try_select_placed_turret(mouse_event.position):
		_close_move_menu()
		return true
	var pointer_world: Vector3 = project_screen_to_world(mouse_event.position)
	if placement_mode == PlacementMode.PLACING:
		_commit_preview(_placement_anchor(pointer_world))
	else:
		var actor := board.pick(Vector2(pointer_world.x, pointer_world.z))
		if is_instance_valid(actor) and type_by_actor.has(actor):
			_select_move_ship(actor as Barrier)
			return true
		_close_move_menu()
	return true

func _begin_actor_move(actor: Node) -> void:
	_reset_turn()
	moving_route_mode = int(ship_movement.get(actor, ShipMovement.STATIONARY))
	if actor == selected_ship and patrol_modes.visible:
		moving_route_mode = pending_movement
	last_route_preview_pose = Vector3.INF
	_close_move_menu()
	moving_actor = actor
	_update_confirmed_track_visibility()
	preview_actor = actor
	selected_placeable_type = type_by_actor[actor]
	preview_center = anchor_by_actor[actor]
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
	if not active:
		return
	if _get_remaining(placeable_type) <= 0:
		standard_preparation_controller.play_interaction_sound(ConstructionAudio.Event.REJECT)
		_set_status("Sem unidades dessa estrutura no inventário.")
		return
	var scene: PackedScene = GridAllyShipScene if placeable_type in SHIP_TYPES else GridDefenseBlockScene
	if placeable_type == PlaceableType.SHIP:
		scene = ShipScene
	elif placeable_type == PlaceableType.RING:
		scene = GridRingScene
	var next_preview := scene.instantiate() as Barrier
	if not is_instance_valid(next_preview):
		standard_preparation_controller.play_interaction_sound(ConstructionAudio.Event.REJECT)
		_set_status("Não foi possível criar a prévia da peça.")
		return
	if _is_turret_interaction_active():
		standard_preparation_controller.commit_pending_layout_changes()
	_cancel_preview()
	moving_route_mode = ShipMovement.STATIONARY
	last_route_preview_pose = Vector3.INF
	selected_placeable_type = placeable_type
	preview_center = Vector2.ZERO
	preview_orientation = 0
	preview_actor = next_preview
	var structure := next_preview
	structure.barrier_config = structure.barrier_config.duplicate() as BarrierConfig
	structure.barrier_config.size = SIZES[placeable_type] * board.config.cell_size
	structure.placed = false
	structure.previewing = true
	ally_ships_root.add_child(structure)
	structure.remove_from_group("barrier")
	structure.set_preview(true)
	placement_mode = PlacementMode.PLACING
	standard_preparation_controller.play_interaction_sound(ConstructionAudio.Event.SELECT)
	_update_rotation_hint_positions()
	var armor := BarrierConfig.armor_label(structure.barrier_config.armor)
	if placeable_type in SHIP_TYPES:
		_set_status("%s   |   A/D gira 10°. Segure para repetir. Clique para posicionar." % armor)
	elif placeable_type == PlaceableType.RING:
		_set_status("%s   |   Plataforma giratória de Ø 1,9 u. Clique para posicionar." % armor)
	else:
		_set_status("%s   |   A/D gira. Dourado indica encaixe. Shift solta. Clique direito cancela." % armor)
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
	ship_route_extensions.clear()
	ship_route_shapes.clear()
	active_ship_routes.clear()
	_clear_confirmed_tracks()
	confirmed_routes.clear()
	board.footprints.clear()
	ally_ships_remaining = starting_ally_ships
	defense_blocks_remaining = starting_defense_blocks
	rotating_barriers_remaining = starting_rotating_barriers
	wave_started = false
	_set_status("Área livre. Escolha uma defesa.")
	_update_ui()
	save_layout()

func start_wave() -> void:
	if not active or GameManager.current_state != GameManager.GameState.PREPARATION:
		return
	if placed_ally_ships.size() < minimum_ally_ships_to_start:
		_set_status("Instale pelo menos %d nave(s) antes de iniciar a onda." % minimum_ally_ships_to_start)
		return
	_cancel_preview()
	var level_config := GameManager.get_selected_level_config()
	if not is_instance_valid(level_config):
		_set_status("Não foi possível carregar a configuração da missão.")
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
	if active and new_state in [GameManager.GameState.TRANSITION, GameManager.GameState.UPGRADE_SCREEN]:
		grid_ui.hide()
		return
	if active and new_state == GameManager.GameState.PREPARATION:
		grid_ui.show()
		_enable_standard_preparation_ui()
		_update_ui()
		return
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
	_clear_confirmed_tracks()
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
		if is_instance_valid(actor) and type_by_actor.get(actor) in [PlaceableType.DEFENSE_BLOCK, PlaceableType.RING]:
			count += 1
	return count

func get_ships_remaining() -> int:
	return ally_ships_remaining

func get_defense_blocks_remaining() -> int:
	return defense_blocks_remaining

func rotate_selected_left() -> void:
	_rotate_active_ship(1)

func rotate_selected_right() -> void:
	_rotate_active_ship(-1)

func _commit_preview(center: Vector2) -> void:
	if not is_instance_valid(preview_actor):
		return
	var area := _preview_area(center)
	var placement_error := _placement_reason(area)
	if not placement_error.is_empty():
		standard_preparation_controller.play_interaction_sound(ConstructionAudio.Event.REJECT)
		_set_status(placement_error)
		return
	var placed_actor := preview_actor as Barrier
	board.footprints[placed_actor] = area
	_apply_pose(placed_actor, area)
	_reset_turn()
	placed_actor.set_preview(false)
	if not _layout_io_suspended:
		placed_actor.play_install_feedback()
		standard_preparation_controller.play_interaction_sound(ConstructionAudio.Event.INSTALL)
	_clear_placement_feedback()
	rotation_hints.hide()
	board.clear_highlight()
	if placed_actor == moving_actor:
		anchor_by_actor[placed_actor] = center
		orientation_by_actor[placed_actor] = preview_orientation
		moving_actor = null
		preview_actor = null
		placement_mode = PlacementMode.IDLE
		_set_status("Peça reposicionada.")
		if selected_placeable_type in SHIP_TYPES:
			var mode := int(ship_movement.get(placed_actor, ShipMovement.STATIONARY))
			if mode != ShipMovement.STATIONARY:
				var route := _make_ship_route(placed_actor, mode, center, true)
				var reason := _route_block_reason(route)
				if not reason.is_empty():
					ship_movement[placed_actor] = ShipMovement.STATIONARY
					mode = ShipMovement.STATIONARY
					_set_status(reason + " Nave posicionada em modo estacionário.")
			_align_placed_ship(placed_actor, mode)
		_select_move_ship(placed_actor)
		_refresh_confirmed_tracks()
		_update_ui()
		save_layout()
		return
	placed_actor.call("set_placed", true)
	placed_actor.add_to_group("barrier")
	placed_actors.append(placed_actor)
	anchor_by_actor[placed_actor] = center
	orientation_by_actor[placed_actor] = preview_orientation
	type_by_actor[placed_actor] = selected_placeable_type
	preview_actor = null
	placement_mode = PlacementMode.IDLE

	placed_actor.set_mount_spots_visible(true)
	if selected_placeable_type in SHIP_TYPES:
		ally_ships_remaining -= 1
		placed_ally_ships.append(placed_actor)
		if not _layout_io_suspended:
			_select_move_ship(placed_actor)
	elif selected_placeable_type == PlaceableType.RING:
		rotating_barriers_remaining -= 1
		if not _layout_io_suspended:
			_select_move_ship(placed_actor)
	else:
		defense_blocks_remaining -= 1
	_refresh_confirmed_tracks()
	_set_status("Clique na estrutura para ver as ações disponíveis.")
	_update_ui()
	save_layout()

func _reset_turn() -> void:
	_held_turn = 0
	_angular_velocity = 0.0
	_turn_error = 0.0

func _rotate_active_ship(direction: int) -> void:
	if placement_mode == PlacementMode.PLACING and is_instance_valid(preview_actor):
		preview_orientation = posmod(preview_orientation + direction, 36)
		_turn_error -= direction * STEP

func _advance_turn(delta: float) -> void:
	if _held_turn != 0:
		if not Input.is_key_pressed(KEY_A if _held_turn > 0 else KEY_D):
			_held_turn = 0
		else:
			_repeat_time -= minf(delta, 0.25)
			while _repeat_time <= 0.0:
				_rotate_active_ship(_held_turn)
				_repeat_time += REPEAT_INTERVAL
	# A damped angular spring keeps momentum through successive key presses.
	var remaining := minf(delta, 0.25)
	while remaining > 0.0:
		var dt := minf(remaining, 1.0 / 120.0)
		_angular_velocity -= (225.0 * _turn_error + 23.0 * _angular_velocity) * dt
		_turn_error += _angular_velocity * dt
		remaining -= dt
	if absf(_turn_error) < 0.0004 and absf(_angular_velocity) < 0.004:
		_turn_error = 0.0
		_angular_velocity = 0.0

func _target_yaw() -> float:
	return preview_orientation * STEP + (PI * 0.5 if selected_placeable_type in SHIP_TYPES else 0.0)

func _preview_area(point: Vector2) -> GridBoard.Footprint:
	var size := (preview_actor as Barrier).barrier_config.size
	return GridBoard.Footprint.new(point, size, _target_yaw(), selected_placeable_type == PlaceableType.RING)

func _placement_reason(area: GridBoard.Footprint) -> String:
	var reason := board.block_reason(area, moving_actor)
	if not reason.is_empty():
		return reason
	return "Espaço reservado para patrulha." if _blocking_patrol_segment(area) != null else ""


func _blocking_patrol_segment(area: GridBoard.Footprint) -> GridBoard.Footprint:
	for owner in confirmed_routes:
		if owner == moving_actor:
			continue
		for corridor: GridBoard.Footprint in confirmed_routes[owner]:
			if area.overlaps(corridor):
				return corridor
	return null


func _update_placement_feedback(area: GridBoard.Footprint, reason: String, delta: float) -> void:
	if _snap_highlighted != _snapped:
		_snap_highlighted = _snapped
		if _snapped and not _is_pointer_over_ui(get_viewport().get_mouse_position()):
			standard_preparation_controller.play_interaction_sound(ConstructionAudio.Event.SNAP)
		_snap_elapsed = 0.0
	_snap_elapsed += delta
	_placement_outline = area
	_patrol_conflict = _blocking_patrol_segment(area) if not reason.is_empty() else null
	var hint := reason
	if hint.is_empty() and not _moving_route_blocker.is_empty():
		hint = "Patrulha bloqueada · " + _moving_route_blocker
	if hint.is_empty() and selected_placeable_type == PlaceableType.DEFENSE_BLOCK and Input.is_key_pressed(KEY_SHIFT):
		hint = "Encaixe suspenso · Shift"
	if _placement_hint.text != hint:
		_placement_hint.text = hint
		_placement_hint.reset_size()
	var pointer := get_viewport().get_mouse_position()
	_placement_hint.visible = not hint.is_empty() and not _is_pointer_over_ui(pointer)
	_placement_hint.position = (pointer + Vector2(18.0, 16.0)).clamp(
		Vector2.ZERO, (get_viewport().get_visible_rect().size - _placement_hint.size).max(Vector2.ZERO))
	route_overlay.queue_redraw()


func _clear_placement_feedback() -> void:
	_snap_highlighted = false
	_snap_elapsed = 1.0
	_placement_outline = null
	_patrol_conflict = null
	if is_instance_valid(_placement_hint):
		_placement_hint.hide()
	if is_instance_valid(route_overlay):
		route_overlay.queue_redraw()


func _placement_anchor(pointer: Vector3) -> Vector2:
	_snapped = false
	var raw := Vector2(pointer.x, pointer.z)
	if selected_placeable_type != PlaceableType.DEFENSE_BLOCK or Input.is_key_pressed(KEY_SHIFT):
		return raw
	var axis := Vector2.DOWN.rotated(-_target_yaw())
	var half := (preview_actor as Barrier).barrier_config.size * 0.5
	var best := raw
	var distance := SNAP_RANGE * board.config.cell_size
	for actor in placed_actors:
		if actor == moving_actor or type_by_actor.get(actor) != PlaceableType.DEFENSE_BLOCK:
			continue
		var fixed: GridBoard.Footprint = board.footprints[actor]
		var along := Vector2.DOWN.rotated(-fixed.yaw)
		for outward: Vector2 in [along, -along]:
			var tip := fixed.center + outward * fixed.size.y * 0.5
			for next: Vector2 in [axis, -axis]:
				if outward.dot(next) < -0.001:
					continue
				# Match the inside corners of the two end faces at any bend.
				var bend := outward.cross(next)
				var shift := Vector2.ZERO
				if absf(bend) > 0.001:
					shift = (next - outward).orthogonal() * signf(bend) * half.x
				var joint := tip + next * half.y
				var candidates: Array[Vector2] = [joint + shift + outward * 0.25]
				if absf(outward.dot(next)) < 0.001:
					shift = (outward - next) * half.x
					candidates[0] = joint + shift + outward * 0.25
					candidates.append(joint - shift + next * 0.25)
				for candidate in candidates:
					var gap := raw.distance_to(candidate)
					if gap < distance and _placement_reason(_preview_area(candidate)).is_empty():
						distance = gap
						best = candidate
						_snapped = true
	return best

func _apply_pose(actor: Barrier, area: GridBoard.Footprint, offset: float = 0.0) -> void:
	actor.set_deployment_world_transform(Vector3(area.center.x, 0, area.center.y), area.yaw + offset)

func _align_placed_ship(ship: Barrier, mode: int) -> void:
	if type_by_actor.get(ship) in SHIP_TYPES:
		var heading_offset := 0.0
		# The ship starts at the near edge of the route, where the tangent is sideways.
		if mode == ShipMovement.CLOCKWISE:
			heading_offset = PI * 0.5
		elif mode == ShipMovement.COUNTERCLOCKWISE:
			heading_offset = -PI * 0.5
		_apply_pose(ship, board.footprints[ship], heading_offset)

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
	var size: Vector2 = SIZES[selected_placeable_type]
	var dimensions := "Ø %.1f" % size.x if selected_placeable_type == PlaceableType.RING else "%.1f × %.1f" % [size.x, size.y]
	measure.text = "%s u   ·   %d°" % [dimensions, preview_orientation * 10]
	measure.modulate = ROUTE_COLOR if _snapped else Color.WHITE
	var screen_position := camera.unproject_position(world_position)
	var hint_x := screen_position.x - 194.0
	if hint_x < 30.0:
		hint_x = screen_position.x + 56.0
	var viewport_size := get_viewport().get_visible_rect().size
	rotation_hints.position = Vector2(hint_x, screen_position.y - 28.0).clamp(
		Vector2(30, 0), viewport_size - Vector2(174, 118))
	ruler.queue_redraw()

func _draw_unit_ruler() -> void:
	if not is_instance_valid(preview_actor):
		return
	var point := (preview_actor as Barrier).get_world_position()
	var delta_x := Vector3.RIGHT * board.config.cell_size * 0.5
	var length := camera.unproject_position(point - delta_x).distance_to(camera.unproject_position(point + delta_x))
	var edge := Vector2.RIGHT * length * 0.5
	ruler.draw_line(-edge, edge, SHIP_ACTION_LINE, 2.0)
	for end: Vector2 in [-edge, edge]:
		ruler.draw_line(end + Vector2.UP * 4, end + Vector2.DOWN * 4, SHIP_ACTION_LINE, 2.0)
	ruler.draw_string(measure.get_theme_font("font"), Vector2(-30, 17), "1 u", HORIZONTAL_ALIGNMENT_CENTER, 60, 13)

func _draw_rotation_arrows() -> void:
	for start_angle: float in [0.0, PI]:
		var end_angle := start_angle + PI * 0.72
		arrows.draw_arc(Vector2.ZERO, 13.0, start_angle, end_angle, 16, SHIP_ACTION_LINE, 2.5, true)
		var tip := Vector2.from_angle(end_angle) * 13.0
		var back := Vector2.from_angle(end_angle - PI * 0.5) * 6.0
		var wing := Vector2.from_angle(end_angle) * 4.0
		arrows.draw_line(tip, tip + back + wing, SHIP_ACTION_LINE, 2.5, true)
		arrows.draw_line(tip, tip + back - wing, SHIP_ACTION_LINE, 2.5, true)

func _is_pointer_over_ui(screen_position: Vector2) -> bool:
	var top_panel := grid_ui.get_node("TopPanel") as Control
	var footer := grid_ui.get_node("Footer") as ArsenalDrawer
	var standard_panel := standard_preparation_footer.get_node_or_null("Panel") as Control
	var over_standard_footer: bool = (
		is_instance_valid(standard_panel)
		and standard_panel.is_visible_in_tree()
		and standard_panel.get_global_rect().has_point(screen_position)
	)
	return (
		(grid_ui.get_node("Commands") as Control).get_global_rect().has_point(screen_position)
		or (placement_mode == PlacementMode.IDLE and top_panel.get_global_rect().has_point(screen_position))
		or (_undo_return_button.visible and _undo_return_button.get_global_rect().has_point(screen_position))
		or footer.get_global_rect().has_point(screen_position)
		or footer.covers_handle(screen_position)
		or over_standard_footer
	)

func _is_turret_interaction_active() -> bool:
	return (
		is_instance_valid(standard_preparation_controller)
		and standard_preparation_controller.active
		and standard_preparation_controller.placement_mode != PreparationController.PlacementMode.NONE
	)

func _cancel_preview() -> void:
	_clear_placement_feedback()
	_reset_turn()
	_snapped = false
	_close_move_menu()
	if is_instance_valid(moving_actor):
		_apply_pose(moving_actor as Barrier, board.footprints[moving_actor])
		moving_actor.call("set_preview", false)
	elif is_instance_valid(preview_actor):
		_destroy_actor(preview_actor)
	moving_actor = null
	preview_actor = null
	placement_mode = PlacementMode.IDLE
	_update_confirmed_track_visibility()
	rotation_hints.hide()
	board.clear_highlight()
	_update_ui()

func _destroy_actor(actor: Node) -> void:
	if not is_instance_valid(actor):
		return
	board.footprints.erase(actor)
	if actor is Barrier:
		var ship := actor as Barrier
		ship.clear_turrets()
		if is_instance_valid(ship.visual_3d):
			ship.visual_3d.queue_free()
	actor.queue_free()

func _get_remaining(placeable_type: PlaceableType) -> int:
	match placeable_type:
		PlaceableType.ALLY_SHIP, PlaceableType.SHIP:
			return ally_ships_remaining
		PlaceableType.RING:
			return rotating_barriers_remaining
		_:
			return defense_blocks_remaining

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
		inventory_label.text = GameManager.get_selected_level_config().level_name.to_upper()
		inventory_label.text += "  |  ÁREA Ø %.1f u" % (2.0 * board.radius / board.config.cell_size)
		if minimum_ally_ships_to_start > 0:
			inventory_label.text += "  |  NAVES %02d  MÍN %02d" % [placed_ally_ships.size(), minimum_ally_ships_to_start]
	if ship_button:
		ship_button.visible = starting_ally_ships > 0
		ship_button.text = "CAÇA\n1,1u ×%02d" % ally_ships_remaining
		ship_button.disabled = ally_ships_remaining <= 0 or not active
	if ally_ship_button:
		ally_ship_button.visible = starting_ally_ships > 0
		ally_ship_button.text = "CORVETA\n2×3  ×%02d" % ally_ships_remaining
		ally_ship_button.disabled = ally_ships_remaining <= 0 or not active
	if defense_block_button:
		defense_block_button.visible = starting_defense_blocks > 0
		defense_block_button.text = "BARREIRA\n2,9u ×%02d" % defense_blocks_remaining
		defense_block_button.disabled = defense_blocks_remaining <= 0 or not active
	if ring_button:
		ring_button.visible = starting_rotating_barriers > 0
		ring_button.disabled = rotating_barriers_remaining <= 0 or not active
		ring_button.text = "ANEL\nØ1,9u ×%02d" % rotating_barriers_remaining
	if start_button:
		start_button.disabled = not active or placed_ally_ships.size() < minimum_ally_ships_to_start
	_update_turret_ui()

func _begin_defense_turret_placement() -> void:
	_begin_turret_tool(PreparationController.TurretType.DEFENSE_BLASTER)

func _begin_laser_turret_placement() -> void:
	_begin_turret_tool(PreparationController.TurretType.LASER_TURRET)

func _begin_turret_miner_placement() -> void:
	_begin_turret_tool(PreparationController.TurretType.TURRET_MINER)

func _begin_turret_tool(kind: PreparationController.TurretType) -> void:
	if is_instance_valid(standard_preparation_controller) and standard_preparation_controller.begin_turret_placement(kind):
		_cancel_preview()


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
	defense_turret_button.visible = defense_unlocked
	laser_turret_button.visible = laser_unlocked
	turret_miner_button.visible = miner_unlocked
	defense_turret_button.text = "CANHÃO\n×%02d" % defense_available
	laser_turret_button.text = "LASER\n×%02d" % laser_available
	turret_miner_button.text = "GRANADA\n×%02d" % miner_available
	defense_turret_button.disabled = not active or not can_mount or not defense_unlocked or defense_available <= 0
	laser_turret_button.disabled = not active or not can_mount or not laser_unlocked or laser_available <= 0
	turret_miner_button.disabled = not active or not can_mount or not miner_unlocked or miner_available <= 0

func _sync_selected_tool() -> void:
	if not active or not is_instance_valid(standard_preparation_controller):
		return
	var placing := placement_mode == PlacementMode.PLACING
	_mark_tool(ship_button, placing and selected_placeable_type == PlaceableType.SHIP)
	_mark_tool(ally_ship_button, placing and selected_placeable_type == PlaceableType.ALLY_SHIP)
	_mark_tool(defense_block_button, placing and selected_placeable_type == PlaceableType.DEFENSE_BLOCK)
	_mark_tool(ring_button, placing and selected_placeable_type == PlaceableType.RING)
	var selecting := standard_preparation_controller.placement_mode != PreparationController.PlacementMode.NONE
	var kind := standard_preparation_controller.selected_turret_type
	_mark_tool(defense_turret_button, selecting and kind == PreparationController.TurretType.DEFENSE_BLASTER)
	_mark_tool(laser_turret_button, selecting and kind == PreparationController.TurretType.LASER_TURRET)
	_mark_tool(turret_miner_button, selecting and kind == PreparationController.TurretType.TURRET_MINER)

func _on_turret_status_changed(message: String) -> void:
	if active and GameManager.current_state == GameManager.GameState.PREPARATION:
		_set_status(message)


func _mark_tool(button: Button, selected: bool) -> void:
	var variant := &"Selected" if selected else &""
	if button.theme_type_variation != variant:
		button.theme_type_variation = variant


func save_layout() -> bool:
	_expire_turret_return_undo()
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
		var anchor: Vector2 = (anchor_by_actor[actor] - board.config.world_origin) / board.config.cell_size
		var entry := {
			"type": PLACEABLE_NAMES[placeable_type],
			"center_units": {"x": anchor.x, "y": anchor.y},
			"angle_steps": int(orientation_by_actor.get(actor, 0)),
		}
		if placeable_type in SHIP_TYPES:
			entry["movement"] = int(ship_movement.get(actor, ShipMovement.STATIONARY))
			var extension: Vector3i = ship_route_extensions.get(actor, Vector3i.ZERO)
			if extension != Vector3i.ZERO:
				entry["route_extension"] = [extension.x, extension.y, extension.z]
			if ship_route_shapes.has(actor):
				entry["route_shape"] = Array(ship_route_shapes[actor])
		if placeable_type == PlaceableType.RING:
			entry["movement"] = int(ship_movement.get(actor, ShipMovement.STATIONARY))
		if actor is Barrier:
			entry["turrets"] = _serialize_ship_turrets(actor as Barrier)
		actor_entries.append(entry)
	var layout := {
		"actors": actor_entries,
		"grid_columns": board.config.columns,
		"grid_rows": board.config.rows,
	}
	return GridLayoutStoreScript.save_layout(layout_key, layout) == OK


func restore_saved_layout() -> bool:
	return await _restore_saved_layout()


func _restore_saved_layout() -> bool:
	if not active or _layout_io_suspended or not GridLayoutStoreScript.is_available():
		return false
	var layout_key := _get_layout_key()
	if layout_key.is_empty():
		return false
	# A new campaign mission can start with the preceding defense. Each
	# mission still saves independently, including an explicitly reset grid.
	var inherited := not GridLayoutStoreScript.has_layout(layout_key)
	if inherited:
		var config := GameManager.get_selected_level_config()
		var previous := config.level_number - 1
		if config.wave_duration_seconds <= 0.0 or previous < 1 or not GameManager.is_level_completed(previous):
			return false
		layout_key = ""
		for other in LevelConfig.get_campaign_levels():
			if other.level_number == previous and other.grid_combat_enabled:
				layout_key = other.resource_path
				break
		if not GridLayoutStoreScript.has_layout(layout_key):
			return false
	var layout := GridLayoutStoreScript.load_layout(layout_key)
	var actor_variants: Variant = layout.get("actors", [])
	if not actor_variants is Array:
		return false

	_layout_io_suspended = true
	_clear_deployed_layout_for_restore()
	# Previously only rows were saved. Campaign boards had 11 columns.
	var saved_size := Vector2i(int(layout.get("grid_columns", 11)), int(layout.get("grid_rows", 6)))
	var pending_turrets: Array = []
	var restored_turret_count: int = 0
	for actor_variant in actor_variants as Array:
		if not actor_variant is Dictionary:
			continue
		var entry := actor_variant as Dictionary
		var restored_actor := _restore_actor_entry(entry, saved_size)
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
	_refresh_confirmed_tracks()
	if placed_actors.size() < (actor_variants as Array).size():
		_set_status("Algumas peças não couberam na área e voltaram ao inventário.")
	elif inherited:
		_set_status("Defesa da missão anterior copiada. Ajuste a formação ou inicie a onda.")
	else:
		_set_status("Formação salva restaurada. Ajuste a defesa ou inicie a onda.")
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
	ship_route_extensions.clear()
	ship_route_shapes.clear()
	active_ship_routes.clear()
	_clear_confirmed_tracks()
	confirmed_routes.clear()
	board.footprints.clear()
	ally_ships_remaining = starting_ally_ships
	defense_blocks_remaining = starting_defense_blocks
	rotating_barriers_remaining = starting_rotating_barriers


func _restore_actor_entry(entry: Dictionary, saved_size: Vector2i) -> Node:
	var type_name := String(entry.get("type", ""))
	var placeable_type: PlaceableType
	match type_name:
		"ship":
			placeable_type = PlaceableType.SHIP
		"ally_ship":
			placeable_type = PlaceableType.ALLY_SHIP
		"ring":
			placeable_type = PlaceableType.RING
		"defense_block":
			placeable_type = PlaceableType.DEFENSE_BLOCK
		_:
			return null
	var legacy := not entry.has("center_units")
	var data: Variant = entry.get("anchor" if legacy else "center_units")
	if not data is Dictionary or not data.has("x") or not data.has("y"):
		return null
	var point := Vector2(float(data.x), float(data.y))
	if not point.is_finite():
		return null
	var actor_count_before := placed_actors.size()
	_begin_placement(placeable_type)
	if not is_instance_valid(preview_actor):
		return null
	preview_orientation = posmod(int(entry.get("angle_steps", 0)), 36)
	var center := board.config.world_origin + point * board.config.cell_size
	if legacy:
		preview_orientation = posmod(int(entry.get("orientation", 0)), 4) * 9
		center = board.legacy_center(board.config.remap_cell(Vector2i(point), saved_size))
		if placeable_type in SHIP_TYPES:
			center += Vector2.DOWN.rotated(-_target_yaw()) * board.config.cell_size * 0.5
		elif placeable_type == PlaceableType.RING:
			center += Vector2.ONE * board.config.cell_size * 0.5
	_commit_preview(center)
	if placed_actors.size() <= actor_count_before:
		_cancel_preview()
		return null
	var actor := placed_actors[-1]
	if placeable_type == PlaceableType.RING:
		ship_movement[actor] = clampi(int(entry.get("movement", 0)), 0, 2)
	if placeable_type in SHIP_TYPES:
		var extension: Variant = entry.get("route_extension")
		if extension is Array and extension.size() == 3:
			var limit := ceili(2.0 * board.radius / board.config.cell_size)
			ship_route_extensions[actor] = Vector3i(
				clampi(int(extension[0]), ShipRoute.MIN_DIAMETER_EXTENSION, limit),
				clampi(int(extension[1]), 0, limit),
				clampi(int(extension[2]), ShipRoute.MIN_DIAMETER_EXTENSION, limit)
			)
		var movement := int(entry.get("movement", ShipMovement.STATIONARY))
		var factors: Variant = entry.get("route_shape")
		if factors is Array and factors.size() == ShipRoute.SHAPE_HANDLES:
			var shape := PackedFloat32Array()
			for factor in factors:
				var value := float(factor)
				shape.append(clampf(value, 0.0, 128.0) if is_finite(value) else 1.0)
			ship_route_shapes[actor] = shape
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
	var level_config := GameManager.get_selected_level_config()
	if not is_instance_valid(level_config) or level_config.is_playtest:
		return ""
	if not GameManager.selected_level_config_path.is_empty():
		return GameManager.selected_level_config_path
	return level_config.resource_path


func _return_turrets_with_undo() -> void:
	if not active or wave_started:
		return
	if placement_mode == PlacementMode.PLACING:
		_cancel_preview()
	standard_preparation_controller.discard_pending_layout_changes()
	var snapshot: Dictionary = {}
	for actor in placed_actors:
		var ship := actor as Barrier
		if not is_instance_valid(ship):
			continue
		var entries := _serialize_ship_turrets(ship)
		if not entries.is_empty():
			snapshot[ship] = entries
	if snapshot.is_empty() and not _returned_turrets.is_empty():
		return
	standard_preparation_controller.return_all_turrets()
	_returned_turrets = snapshot
	_undo_return_button.visible = not _returned_turrets.is_empty()


func _undo_turret_return() -> void:
	if not active or wave_started or _returned_turrets.is_empty():
		return
	standard_preparation_controller.discard_pending_layout_changes()
	for ship: Barrier in _returned_turrets:
		for entry: Dictionary in _returned_turrets[ship]:
			if not is_instance_valid(ship) or not _restore_turret_entry(ship, entry):
				var snapshot := _returned_turrets.duplicate()
				standard_preparation_controller.return_all_turrets()
				_returned_turrets = snapshot
				_undo_return_button.show()
				_set_status("Não foi possível restaurar as torres.")
				return
	var saved := save_layout()
	if not saved and not _get_layout_key().is_empty():
		_set_status("Torres restauradas, mas não foi possível salvar a formação.")
	else:
		_set_status("Torres restauradas nas vagas originais.")
	_update_ui()


func _expire_turret_return_undo() -> void:
	_returned_turrets.clear()
	if is_instance_valid(_undo_return_button):
		_undo_return_button.hide()


func _on_turret_layout_changed() -> void:
	if active and not wave_started:
		save_layout()


func _build_move_menu() -> void:
	route_overlay = Control.new()
	route_overlay.name = "RouteOverlay"
	route_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	route_overlay.draw.connect(_draw_route_overlay)
	grid_ui.add_child(route_overlay)
	_placement_hint = Label.new()
	_placement_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_placement_hint.add_theme_color_override("font_outline_color", SHIP_ACTION_INK)
	_placement_hint.add_theme_constant_override("outline_size", 6)
	_placement_hint.hide()
	grid_ui.add_child(_placement_hint)
	_patrol_preview_label = Label.new()
	_patrol_preview_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_patrol_preview_label.add_theme_color_override("font_outline_color", SHIP_ACTION_INK)
	_patrol_preview_label.add_theme_constant_override("outline_size", 6)
	_patrol_preview_label.hide()
	grid_ui.add_child(_patrol_preview_label)

	ship_actions = HBoxContainer.new()
	ship_actions.name = "ShipActions"
	ship_actions.add_theme_constant_override("separation", 6)
	grid_ui.add_child(ship_actions)
	ship_actions.add_to_group("placement_panels")
	ship_actions.hide()

	move_button = Button.new()
	move_button.name = "MoveButton"
	move_button.custom_minimum_size = Vector2(100, 44)
	move_button.text = "MOVER"
	move_button.icon = preload("res://src/assets/UI/ship_move.png")
	move_button.add_theme_constant_override("icon_max_width", 20)
	move_button.pressed.connect(_move_selected_ship)
	ship_actions.add_child(move_button)

	patrol_button = Button.new()
	patrol_button.name = "PatrolButton"
	patrol_button.text = "PATRULHA"
	patrol_button.custom_minimum_size = Vector2(136, 44)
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
		option.custom_minimum_size = Vector2(44, 44)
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
	confirm.theme_type_variation = &"VearthPrimary"
	confirm.custom_minimum_size = Vector2(44, 44)
	confirm.tooltip_text = "Confirmar patrulha"
	confirm.add_theme_font_size_override("font_size", 20)
	confirm.pressed.connect(_confirm_ship_movement)
	patrol_modes.add_child(confirm)
	patrol_modes.hide()


func _select_move_ship(ship: Barrier) -> void:
	_close_move_menu()
	selected_ship = ship
	move_button.tooltip_text = "Mover   |   " + BarrierConfig.armor_label(ship.barrier_config.armor)
	var is_ring: bool = type_by_actor.get(ship) == PlaceableType.RING
	patrol_button.disabled = type_by_actor.get(ship) == PlaceableType.DEFENSE_BLOCK
	if patrol_button.disabled:
		patrol_button.tooltip_text = "Blocos de defesa não possuem rota."
	elif is_ring:
		patrol_button.tooltip_text = "Configurar rotação"
	else:
		patrol_button.tooltip_text = "Configurar rota de patrulha"
	var clockwise_button := movement_buttons[ShipMovement.CLOCKWISE]
	var counterclockwise_button := movement_buttons[ShipMovement.COUNTERCLOCKWISE]
	clockwise_button.text = "↻" if is_ring else "←"
	clockwise_button.tooltip_text = "Horário" if is_ring else "Saída à esquerda"
	counterclockwise_button.text = "↺" if is_ring else "→"
	counterclockwise_button.tooltip_text = "Anti-horário" if is_ring else "Saída à direita"
	_update_confirmed_track_visibility()
	ship_actions.show()
	ship_actions.reset_size()
	_position_move_menu()
	_show_selected_route()


func _open_move_panel() -> void:
	if not is_instance_valid(selected_ship) or patrol_button.disabled:
		return
	if patrol_modes.visible:
		patrol_button.set_pressed_no_signal(false)
		patrol_modes.hide()
		dragged_route_side = -1
		draft_route_extension = Vector3i(-1, -1, -1)
		draft_route_factors = PackedFloat32Array()
		ship_actions.reset_size()
		_restore_selected_ship_heading()
		_show_selected_route()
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
	_update_confirmed_track_visibility()
	dragged_route_side = -1
	draft_route_extension = Vector3i(-1, -1, -1)
	draft_route_factors = PackedFloat32Array()
	_clear_route_preview()
	if is_instance_valid(ship_actions):
		ship_actions.hide()
		patrol_button.set_pressed_no_signal(false)
		patrol_modes.hide()


func _clear_route_preview() -> void:
	route_preview = null
	_moving_route_blocker = ""
	_update_confirmed_track_visibility()
	_patrol_preview_label.hide()
	route_overlay.queue_redraw()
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
	route_overlay.queue_redraw()


func _preview_ship_movement(mode: int) -> void:
	if not is_instance_valid(selected_ship):
		return
	pending_movement = mode as ShipMovement
	movement_buttons[mode].set_pressed_no_signal(true)
	if type_by_actor.get(selected_ship) == PlaceableType.RING:
		_set_status("Confirme o sentido de giro da barreira.")
		return
	_align_placed_ship(selected_ship, mode)
	var block_reason := _show_selected_route()
	if mode == ShipMovement.STATIONARY:
		_set_status("Nave estacionária. Escolha um sentido de patrulha para confirmar a rota.")
	elif block_reason.is_empty():
		_set_status("Arraste as alças para moldar a rota. Use ✓ para confirmar.")
	else:
		_set_status(block_reason)


func _update_moving_route_preview() -> void:
	if selected_placeable_type not in SHIP_TYPES or moving_route_mode == ShipMovement.STATIONARY:
		return
	var pose_key := Vector3(preview_center.x, preview_center.y, preview_orientation)
	if pose_key == last_route_preview_pose:
		return
	last_route_preview_pose = pose_key
	_clear_route_preview()
	var ship := preview_actor as Barrier
	route_preview = _make_ship_route(ship, moving_route_mode, preview_center, true)
	_moving_route_blocker = _route_block_reason(route_preview)
	preview_track = _create_route_track(route_preview, 0.045)


func _selected_ship_mode() -> int:
	return pending_movement if patrol_modes.visible else int(
		ship_movement.get(selected_ship, ShipMovement.STATIONARY)
	)


func _show_selected_route() -> String:
	var previous_phase := route_preview.phase if _patrol_preview_label.visible and route_preview != null else 0.0
	_clear_route_preview()
	if type_by_actor.get(selected_ship) not in SHIP_TYPES:
		return ""
	var mode := _selected_ship_mode()
	if not patrol_modes.visible or mode == ShipMovement.STATIONARY:
		return ""
	route_preview = _make_ship_route(selected_ship, mode, Vector2.INF, true,
		draft_route_extension, draft_route_factors)
	preview_track = _create_route_track(route_preview, 0.045)
	_update_confirmed_track_visibility()
	var blocker := _route_block_reason(route_preview)
	route_preview.phase = previous_phase
	_patrol_preview_blocked = not blocker.is_empty()
	var lap_time := "%.1f s/volta" % route_preview.lap_duration()
	_patrol_preview_label.text = blocker.trim_suffix(".") + " · " + lap_time if _patrol_preview_blocked else lap_time
	_patrol_preview_label.show()
	_patrol_preview_label.reset_size()
	return blocker


func _draw_placement_outline(footprint: GridBoard.Footprint, color: Color, width: float) -> void:
	var points := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
		var point := footprint.center + (corner * footprint.size * 0.5).rotated(-footprint.yaw)
		points.append(camera.unproject_position(Vector3(point.x, 1.0, point.y)))
	route_overlay.draw_polyline(points, color, width, true)


func _draw_patrol_ghost() -> void:
	var center := route_preview.current_position() + Vector3.UP * 7.0
	var yaw := route_preview.current_yaw()
	var hull_size := selected_ship.barrier_config.size
	var points := PackedVector2Array()
	for vertex: Vector2 in [Vector2(0, -0.58), Vector2(-0.5, 0.4), Vector2(0, 0.23), Vector2(0.5, 0.4)]:
		var offset := (vertex * hull_size).rotated(-yaw)
		points.append(camera.unproject_position(center + Vector3(offset.x, 0.0, offset.y)))
	var color := SHIP_ROUTE_BLOCKED if _patrol_preview_blocked else SHIP_ACTION_LINE
	color.a = 0.48
	route_overlay.draw_colored_polygon(points, color)


func _draw_route_overlay() -> void:
	if _patrol_conflict != null:
		_draw_placement_outline(_patrol_conflict, SHIP_ROUTE_BLOCKED, 2.5)
	if _placement_outline != null and (_snap_highlighted or _snap_elapsed < 0.08):
		var gold := Color(1.0, 0.72, 0.18)
		var pulse := 1.0 - clampf(_snap_elapsed / 0.12, 0.0, 1.0) if _snap_highlighted else 0.0
		gold.a = 0.72 + pulse * 0.28 if _snap_highlighted else 0.72 * (1.0 - _snap_elapsed / 0.08)
		_draw_placement_outline(_placement_outline, gold, 2.0 + pulse * 3.0)
	if not patrol_modes.visible or not is_instance_valid(selected_ship):
		return
	if _selected_ship_mode() == ShipMovement.STATIONARY:
		var center := camera.unproject_position(selected_ship.get_world_position()) + Vector2(0, -24)
		route_overlay.draw_circle(center, ROUTE_HANDLE_RADIUS, SHIP_ACTION_INK, true, -1.0, true)
		for x: float in [-5.0, 2.0]:
			route_overlay.draw_rect(Rect2(center + Vector2(x, -6), Vector2(3, 12)), Color.WHITE)
		return
	if route_preview == null:
		return
	if _patrol_preview_label.visible:
		_draw_patrol_ghost()
	for side_index in route_preview.resize_centers.size():
		var center := _route_handle_position(side_index)
		var direction := route_preview.resize_directions[side_index]
		var outer_world := route_preview.resize_centers[side_index] + Vector3(direction.x, 0, direction.y) * board.config.cell_size
		var outward := (camera.unproject_position(outer_world) - center).normalized()
		var tip := center + outward * 4.0
		var base := center - outward * 4.0
		var wing := outward.orthogonal() * 5.0
		var color := ROUTE_COLOR if side_index == dragged_route_side else SHIP_ACTION_LINE
		route_overlay.draw_circle(center, ROUTE_HANDLE_RADIUS, SHIP_ACTION_INK, true, -1.0, true)
		route_overlay.draw_circle(center, ROUTE_HANDLE_RADIUS, color, false, 2.0, true)
		route_overlay.draw_polyline(PackedVector2Array([base + wing, tip, base - wing]), color, 2.0, true)


func _route_handle_position(side_index: int) -> Vector2:
	return camera.unproject_position(route_preview.resize_centers[side_index])


func _begin_route_drag(screen_position: Vector2) -> bool:
	if route_preview == null or not patrol_modes.visible or not is_instance_valid(selected_ship):
		return false
	for side_index in route_preview.resize_centers.size():
		if screen_position.distance_to(_route_handle_position(side_index)) <= ROUTE_HANDLE_RADIUS:
			dragged_route_side = side_index
			route_drag_origin = project_screen_to_world(screen_position)
			route_drag_extension = route_preview.extension
			route_drag_factors = route_preview.shape_factors.duplicate()
			var handle := route_preview.resize_centers[side_index]
			route_drag_radius = Vector2(handle.x, handle.z).distance_to(route_preview.orbit_center)
			return true
	return false


func _update_route_drag(screen_position: Vector2) -> void:
	var offset := project_screen_to_world(screen_position) - route_drag_origin
	var direction := route_preview.resize_directions[dragged_route_side]
	var displacement := Vector2(offset.x, offset.z).dot(direction)
	var distance := displacement / board.config.cell_size
	var extension := route_drag_extension
	var factors := route_drag_factors.duplicate()
	var limit := ceili(2.0 * board.radius / board.config.cell_size)
	var minimum := ShipRoute.MIN_DIAMETER_EXTENSION
	if dragged_route_side == 0:
		extension.z = clampi(extension.z + roundi(distance), minimum, limit)
	elif dragged_route_side < 3:
		extension.x = clampi(extension.x + roundi(distance * 2.0), minimum, limit)
	else:
		var index := dragged_route_side - 3
		var base_radius := route_drag_radius / route_drag_factors[index]
		var min_factor := board.config.cell_size / minf(route_preview.half_width, route_preview.half_length)
		factors[index] = clampf((route_drag_radius + displacement) / base_radius, min_factor, 128.0)
	if extension == route_preview.extension and factors == route_preview.shape_factors:
		return
	draft_route_extension = extension
	draft_route_factors = factors
	var block_reason := _show_selected_route()
	_set_status("Clique em ✓ para confirmar a rota." if block_reason.is_empty() else block_reason)


func _finish_route_drag(screen_position: Vector2) -> void:
	_update_route_drag(screen_position)
	dragged_route_side = -1


func _route_block_reason(route: ShipRoute) -> String:
	return route.block_reason()

func _confirm_ship_movement() -> void:
	if not is_instance_valid(selected_ship):
		return
	var mode := pending_movement
	if type_by_actor.get(selected_ship) == PlaceableType.RING:
		ship_movement[selected_ship] = mode
		save_layout()
		_close_move_menu()
		standard_preparation_controller.play_interaction_sound(ConstructionAudio.Event.CONFIRM)
		_set_status("Giro da barreira salvo.")
		return
	var status := "Movimento da nave salvo."
	if mode != ShipMovement.STATIONARY:
		var route := _make_ship_route(selected_ship, mode, Vector2.INF, true,
			draft_route_extension, draft_route_factors)
		var block_reason := _route_block_reason(route)
		if not block_reason.is_empty():
			_set_status(block_reason)
			return
		ship_route_extensions[selected_ship] = route.extension
		ship_route_shapes[selected_ship] = route.shape_factors
	ship_movement[selected_ship] = mode
	_align_placed_ship(selected_ship, mode)
	standard_preparation_controller.play_interaction_sound(ConstructionAudio.Event.CONFIRM)
	_set_status(status)
	save_layout()
	_close_move_menu()
	_refresh_confirmed_tracks()


func _clear_confirmed_tracks() -> void:
	for track: MeshInstance3D in confirmed_tracks.values():
		track.hide()
		track.queue_free()
	confirmed_tracks.clear()


func _refresh_confirmed_tracks() -> void:
	if _layout_io_suspended:
		return
	_clear_confirmed_tracks()
	confirmed_routes.clear()
	for ship in placed_ally_ships:
		var mode := int(ship_movement.get(ship, ShipMovement.STATIONARY))
		if is_instance_valid(ship) and mode != ShipMovement.STATIONARY:
			var route := _make_ship_route(ship, mode, Vector2.INF, true)
			if not route.is_clear():
				# Older layouts could contain overlapping routes. Keep the first ship's claim.
				ship_movement[ship] = ShipMovement.STATIONARY
				_align_placed_ship(ship, ShipMovement.STATIONARY)
				continue
			confirmed_routes[ship] = route.swept
			confirmed_tracks[ship] = _create_route_track(
				route, 0.034, Color("79dbe8")
			)
	_update_confirmed_track_visibility()


func _update_confirmed_track_visibility() -> void:
	for ship in confirmed_tracks:
		var track: MeshInstance3D = confirmed_tracks[ship]
		track.visible = ship != moving_actor and (ship != selected_ship or route_preview == null)


func _create_route_track(
	route: ShipRoute, width_ratio: float, clear_color := Color.WHITE
) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var track := MeshInstance3D.new()
	track.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var track_mesh := ImmediateMesh.new()
	var blocker := route.block_reason()
	var color := clear_color if blocker.is_empty() else SHIP_ROUTE_BLOCKED
	track_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	var width := board.config.cell_size * width_ratio
	var orbit_center := to_local(Vector3(route.orbit_center.x, 6.0, route.orbit_center.y))
	for index in range(route.path.size() - 1):
		var start := to_local(route.path[index] + Vector3.UP * 6.0)
		var finish := to_local(route.path[index + 1] + Vector3.UP * 6.0)
		if start.is_equal_approx(finish):
			continue
		var direction := (finish - start).normalized()
		var side := direction.cross(Vector3.UP) * width
		var start_edge := (start - orbit_center).normalized() * width
		var end_edge := (finish - orbit_center).normalized() * width
		var corners := [start + start_edge, start - start_edge, finish + end_edge, finish - end_edge]
		track_mesh.surface_set_color(color)
		for corner_index in [0, 1, 2, 2, 1, 3]:
			track_mesh.surface_add_vertex(corners[corner_index])
		if index % 12 == 6:
			var center := start.lerp(finish, 0.5)
			var base := center - direction * width * 1.5
			track_mesh.surface_add_vertex(base + side * 2.7)
			track_mesh.surface_add_vertex(base - side * 2.7)
			track_mesh.surface_add_vertex(center + direction * width * 3.0)
	track_mesh.surface_end()
	if not blocker.is_empty():
		var outline_material := material.duplicate() as StandardMaterial3D
		outline_material.no_depth_test = true
		for obstacle in route.blocking_footprints():
			_draw_route_obstacle(track_mesh, outline_material, obstacle)
	track.mesh = track_mesh
	add_child(track)
	return track


func _draw_route_obstacle(mesh: ImmediateMesh, material: Material, area: GridBoard.Footprint) -> void:
	var outline: Array[Vector2] = []
	if area.round_shape:
		for index in range(48):
			outline.append(Vector2.from_angle(index * TAU / 48.0) * area.size.x * 0.5)
	else:
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			outline.append((corner * area.size * 0.5).rotated(-area.yaw))
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)
	mesh.surface_set_color(SHIP_ROUTE_BLOCKED)
	for index in range(outline.size()):
		for offset: Vector2 in [outline[index], outline[(index + 1) % outline.size()]]:
			var point := area.center + offset
			mesh.surface_add_vertex(to_local(Vector3(point.x, 6.0, point.y)))
	mesh.surface_end()


func _make_ship_route(
	ship: Barrier, mode: int, center: Vector2 = Vector2.INF, allow_blocked: bool = false,
	extension: Vector3i = Vector3i(-1, -1, -1), factors := PackedFloat32Array()
) -> ShipRoute:
	if center == Vector2.INF:
		center = anchor_by_actor[ship]
	var angle: float = _target_yaw() if ship == preview_actor else board.footprints[ship].yaw
	if extension.y < 0:
		extension = ship_route_extensions.get(ship, Vector3i.ZERO)
	if factors.is_empty():
		factors = ship_route_shapes.get(ship, PackedFloat32Array())
	var route := ShipRoute.new(board, ship, center, angle, mode != ShipMovement.COUNTERCLOCKWISE,
		extension, confirmed_routes, factors)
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
	for actor in placed_actors:
		if not is_instance_valid(actor) or type_by_actor.get(actor) != PlaceableType.RING:
			continue
		var ring := actor as Barrier
		var mode := int(ship_movement.get(ring, ShipMovement.STATIONARY))
		if ring.active and mode != ShipMovement.STATIONARY:
			var speed := -PI / 4.0 if mode == ShipMovement.CLOCKWISE else PI / 4.0
			ring.set_deployment_world_transform(ring.get_world_position(), ring.world_yaw + speed * delta)
	for actor in active_ship_routes.keys():
		var ship := actor as Barrier if is_instance_valid(actor) else null
		if not is_instance_valid(ship) or not ship.active:
			active_ship_routes.erase(actor)
			continue
		var route: ShipRoute = active_ship_routes[actor]
		if not route.advance(delta):
			active_ship_routes.erase(actor)
