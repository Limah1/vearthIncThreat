extends Node

const PrototypeScene: PackedScene = preload("res://src/prototypes/grid_combat/GridCombatPrototype.tscn")
const FirstLevelScene: PackedScene = preload("res://src/levels/Level01.tscn")
const SecondLevelScene: PackedScene = preload("res://src/levels/Level02.tscn")
const DamageSystemScript = preload("res://src/core/damage_system.gd")

var failures: int = 0

func _ready() -> void:
	# When this scene is played from the editor, behave as an interactive
	# prototype launcher. Automated placement/completion is reserved for the
	# headless test runner so it cannot take control away from the player.
	if DisplayServer.get_name() != "headless":
		var interactive_prototype := PrototypeScene.instantiate() as Node3D
		add_child(interactive_prototype)
		return

	var first_level_resource: Resource = load("res://src/resources/levels/FirstLevelConfig.tres")
	_expect(first_level_resource is LevelConfig, "Level 1 must use a valid LevelConfig.")
	if not first_level_resource is LevelConfig:
		get_tree().quit(1)
		return
	var first_level_config := first_level_resource as LevelConfig
	_expect(first_level_config.grid_combat_enabled, "Level 1 must enable production grid combat.")
	_expect(first_level_config.level_scene == FirstLevelScene, "Level 1 must load its own grid-combat scene.")
	_expect(first_level_config.starting_ally_ships == 0, "Level 1 must start without Ally Ships.")
	var second_level_resource: Resource = load("res://src/resources/levels/SecondtLevelConfig.tres")
	_expect(second_level_resource is LevelConfig, "Level 2 must use a valid LevelConfig.")
	if second_level_resource is LevelConfig:
		var second_level_config := second_level_resource as LevelConfig
		_expect(second_level_config.grid_combat_enabled, "Level 2 must enable production grid combat.")
		_expect(second_level_config.level_scene == SecondLevelScene, "Level 2 must load its own grid-combat scene.")
		_expect(second_level_config.starting_ally_ships == 0, "Level 2 must start without Ally Ships.")
	GameManager.selected_level_config = first_level_config
	GameManager.selected_level_config_path = first_level_config.resource_path
	GameManager.current_zone = first_level_config.level_number
	GameManager.change_state(GameManager.GameState.PREPARATION, false)

	var prototype_scene_root := first_level_config.level_scene.instantiate() as Node3D
	add_child(prototype_scene_root)
	await get_tree().process_frame
	await get_tree().process_frame
	var prototype := prototype_scene_root.get_node("GridCombatController") as GridCombatController

	_expect(is_instance_valid(prototype), "The production gameplay scene must contain the grid controller.")
	_expect(
		GameManager.selected_level_config_path == "res://src/resources/levels/FirstLevelConfig.tres",
		"Production grid combat must preserve the level selected by the player."
	)
	_expect(GameManager.current_state == GameManager.GameState.PREPARATION, "Grid gameplay must begin in preparation.")
	var damage_cursor := prototype_scene_root.get_node("PlayerCursor") as PlayerCursor
	await get_tree().process_frame
	_expect(not damage_cursor.mouse_circle_visual.visible, "Preparation must use the normal mouse cursor without the damage circle.")
	_expect(damage_cursor.preparation_cursor_active, "Preparation must use the white triangular placement cursor.")
	_expect(not prototype_scene_root.get_node("CanvasLayer/PreparationFooter").visible, "The production preparation footer must stay hidden in the grid prototype.")
	_expect(prototype.get_ships_remaining() == 0, "Campaign preparation must start without Ally Ships.")
	_expect(prototype.get_defense_blocks_remaining() == 4, "Level 1 must begin with four Barriers.")
	_expect(not is_instance_valid(prototype.preview_actor), "The player must select which object to place first.")
	_expect(not prototype.ally_ship_button.visible, "Preparation must hide Ally Ships with no starting stock.")
	_expect(prototype.defense_block_button.visible and prototype.defense_turret_button.visible,
		"Preparation must show the starting Barriers and Defense Blasters.")
	_expect(not prototype.laser_turret_button.visible and not prototype.turret_miner_button.visible,
		"Preparation must hide locked turrets.")
	_expect(not prototype.start_button.disabled, "Start Wave must be available without Ally Ships.")
	_expect(prototype.board.config.columns == 11 and prototype.board.config.rows == 11,
		"The initial grid must be 11 by 11.")
	var planet_cell := prototype.board.world_to_cell(Vector3.ZERO)
	_expect(prototype.board.cell_to_world(planet_cell).is_zero_approx(), "The planet must sit at the center of its cell.")
	_expect(prototype.board.config.blocked_cells.size() == 1 and not prototype.board.is_cell_available(planet_cell),
		"Only the planet cell must reject placement.")
	var spawner := prototype_scene_root.get_node("Spawner") as Spawner
	_expect(spawner.start_blocked, "The prototype spawner must be explicitly blocked during preparation.")
	spawner.start_level(GameManager.get_selected_level_config())
	await get_tree().create_timer(1.1).timeout
	_expect(spawner.get_spawned_actor_count() == 0, "Preparation must never spawn enemies, even if the spawner receives a start request.")

	# Give the fixture ships to exercise mounting and patrols with the campaign board.
	prototype.starting_ally_ships = 4
	prototype.reset_prototype()
	var ship := prototype._restore_actor_entry({"type": "ally_ship", "anchor": {"x": 2, "y": 2}}) as Barrier
	_expect(is_instance_valid(ship), "Ally Ships must be placeable when the level supplies them.")

	prototype.defense_block_button.pressed.emit()
	var barrier_click := InputEventMouseButton.new()
	barrier_click.button_index = MOUSE_BUTTON_LEFT
	barrier_click.pressed = true
	barrier_click.position = prototype.camera.unproject_position(prototype.board.cell_to_world(Vector2i(1, 3)))
	prototype._input(barrier_click)
	await get_tree().process_frame
	_expect(prototype.get_placed_defense_block_count() == 1, "A three-cell Barrier must consume a single placement.")
	_expect(prototype.get_defense_blocks_remaining() == 3, "Placing a Barrier must consume one inventory unit.")
	var defense_block: GridDefenseBlock = null
	for actor in prototype.placed_actors:
		if actor is GridDefenseBlock:
			defense_block = actor as GridDefenseBlock
			break
	_expect(is_instance_valid(defense_block), "The placed Barrier must use the destructible grid actor.")
	if is_instance_valid(defense_block):
		_expect(defense_block.max_hp == 200.0 and defense_block.hp == 200.0, "Every placed grid Barrier must start with 200 HP.")
		_expect(
			GameManager.get_barrier_collision(defense_block.get_world_position(), 0.0) == defense_block,
			"Production asteroid collision queries must find the brown Barrier."
		)
		for row in range(2, 5):
			_expect(prototype.board.occupied_cells.get(Vector2i(1, row)) == defense_block, "All three cells must belong to the Barrier.")
		var preparation := prototype.standard_preparation_controller
		_expect(preparation.is_defense_blaster_unlocked() and preparation.get_available_turrets() == 4, "Four Defense Blasters must be ready without an upgrade.")
		var end_cell := prototype.board.cell_to_world(Vector2i(1, 4))
		_expect(defense_block.get_available_mount_world_position_near(Vector2(end_cell.x, end_cell.z)) == null, "End cells must reject turrets.")
		_click_blaster_mount(prototype, defense_block, Vector3.ZERO)
		_expect(defense_block.turrets.size() == 1, "A Barrier center mount must accept a Defense Blaster anywhere on the board.")
	if is_instance_valid(defense_block) and defense_block.turrets.size() == 1:
		_expect(defense_block.get_available_mount_world_position_near(defense_block.global_position) == null, "The occupied center must reject a second turret.")
		defense_block.receive_damage(200.0, DamageSystemScript.Team.ENEMY)
		var turret := defense_block.turrets[0] as DefenseBlaster
		_expect(not defense_block.active and defense_block.visual_3d.visible and not turret.active and turret.visible, "Destroyed defenses and their turrets must stay visible and disabled.")
		_expect(not prototype.board.is_cell_available(Vector2i(1, 3)), "A wreck must retain its grid cells.")
		defense_block.restore_defense()
		_expect(defense_block.hp == defense_block.max_hp and turret.active, "Restoring a wreck must reactivate its turret.")

	if is_instance_valid(ship):
		_click_blaster_mount(prototype, ship, Vector3(15.0, 0.0, 0.0))
		_expect(ship.turrets.size() == 1, "A click on the visible rim of a ship mount must attach a Defense Blaster.")
		_expect(ship.has_available_mount(), "The second ship mount must remain available.")
		if ship.turrets.size() == 1:
			var turret := ship.turrets[0] as DefenseBlaster
			var turret_click := InputEventMouseButton.new()
			turret_click.button_index = MOUSE_BUTTON_LEFT
			turret_click.pressed = true
			turret_click.position = prototype.camera.unproject_position(turret.global_position)
			var preparation := prototype.standard_preparation_controller
			prototype._input(turret_click)
			_expect(preparation.aiming_turret == turret, "Clicking a turret mounted on a ship must open its aiming controls.")
			_expect(not prototype.ship_actions.visible, "A turret click must leave the ship controls closed.")
			preparation.commit_pending_layout_changes()

	prototype.reset_prototype()
	_test_ship_route_drag(prototype)
	prototype.reset_prototype()
	_test_patrol_at_grid_edge(prototype)
	prototype.reset_prototype()
	_test_conflicting_patrols(prototype)
	prototype.reset_prototype()
	_expect(not prototype.start_button.disabled, "Start Wave must remain available after resetting preparation.")
	var start_click := InputEventMouseButton.new()
	start_click.button_index = MOUSE_BUTTON_LEFT
	start_click.pressed = true
	start_click.position = prototype.start_button.get_global_rect().get_center()
	prototype._input(start_click)
	await get_tree().process_frame
	_expect(GameManager.current_state == GameManager.GameState.PLAYING, "Start Wave must enter production gameplay.")
	_expect(not damage_cursor.preparation_cursor_active, "The preparation cursor must be removed when gameplay starts.")
	_expect(not prototype.grid_ui.visible, "Grid preparation controls must hide when gameplay starts.")
	_expect(not spawner.start_blocked, "Start Wave must release the prototype spawn gate.")
	_expect(spawner.get_spawned_actor_count() > 0, "The production spawner must spawn the grid level's asteroids.")

	var lifetime_before_completion: float = GameManager.lifetime_credits
	GameManager.run_credits = 7.0
	GameManager.register_eliminated_threat()
	GameManager.end_round(true)
	await get_tree().process_frame
	_expect(GameManager.current_state == GameManager.GameState.END_SESSION, "Clearing the wave must open the balance summary state.")
	var result_overlay := prototype_scene_root.get_node("CanvasLayer/PauseOverlay") as PauseOverlay
	_expect(result_overlay.visible, "The balance summary must be visible after clearing the wave.")
	_expect(result_overlay.title_label.text == "MISSION VICTORY", "The result must identify a victory.")
	_expect(result_overlay.stats_label.text.contains("Mission bonus"), "The victory summary must show the mission bonus.")
	_expect(GameManager.lifetime_credits == lifetime_before_completion + 8.0, "Combat credits and the mission bonus must be banked before the victory summary opens.")
	result_overlay.skill_tree_button.pressed.emit()
	_expect(GameManager.current_state == GameManager.GameState.UPGRADE_SCREEN, "Continuing from victory must open the skill tree.")

	for attempt in range(2):
		GameManager.select_level(first_level_config)
		GameManager.change_state(GameManager.GameState.PLAYING, false)
		GameManager.register_eliminated_threat()
		GameManager.end_round()
		_expect(result_overlay.visible, "Defeat %d must keep the result open." % (attempt + 1))
		_expect(result_overlay.title_label.text == "MISSION DEFEAT", "The result must identify a defeat.")
		_expect(result_overlay.stats_label.text.contains("Threats eliminated   1 /"), "The defeat summary must show the eliminated threat count.")
		result_overlay.skill_tree_button.pressed.emit()
		_expect(GameManager.current_state == GameManager.GameState.UPGRADE_SCREEN, "Continuing from defeat must open the skill tree.")

	if failures == 0:
		print("Grid combat prototype tests passed.")
	else:
		push_error("Grid combat prototype tests failed: %d" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _test_ship_route_drag(prototype: GridCombatController) -> void:
	var anchor := Vector2i(4, 9)
	prototype.begin_ally_ship_placement()
	prototype._commit_preview(anchor)
	var ship := prototype.selected_ship
	_expect(is_instance_valid(ship), "A placed ship must open its route editor.")
	if not is_instance_valid(ship):
		return
	_expect(prototype._selected_ship_mode() == GridCombatController.ShipMovement.STATIONARY,
		"A new ship must show its stationary status.")
	var original_center := ship.get_world_position()
	var original_path_length := prototype.route_preview.path.size()
	_drag_route_side(prototype, 2, -2)
	_expect(prototype.route_preview.extension.z == -2, "The far side must fit a shorter route on the board.")
	_drag_route_side(prototype, 0, 1)
	_drag_route_side(prototype, 2, 1)
	_expect(prototype.route_preview.extension == Vector3i(1, 0, -1),
		"Dragging two sides must extend the route on both axes.")
	_expect(prototype.route_preview.path.size() == original_path_length,
		"Adding a cell to one axis and removing one from the other must keep the patrol length.")
	_expect(ship.get_world_position().is_equal_approx(original_center),
		"Resizing the route must keep the ship in place.")
	_drag_route_side(prototype, 2, 10)
	_expect(prototype.route_preview.extension == Vector3i(1, 0, -1),
		"A drag outside the grid must restore the last saved route.")
	prototype._open_move_panel()
	prototype._preview_ship_movement(GridCombatController.ShipMovement.COUNTERCLOCKWISE)
	prototype._confirm_ship_movement()
	var confirmed_track := prototype.confirmed_tracks.get(ship) as MeshInstance3D
	_expect(is_instance_valid(confirmed_track) and confirmed_track.visible,
		"A confirmed patrol must appear on the grid after leaving the editor.")
	prototype._select_move_ship(ship)
	_expect(is_instance_valid(confirmed_track) and not confirmed_track.visible,
		"The selected route preview must replace the confirmed path while editing.")
	_expect(prototype._selected_ship_mode() == GridCombatController.ShipMovement.COUNTERCLOCKWISE,
		"Reselecting a ship must show its confirmed direction.")
	_expect(prototype.route_preview.path[1] - prototype.route_preview.path[0] == Vector2i.RIGHT,
		"The selected preview must follow the counterclockwise patrol.")
	prototype._start_ship_routes()
	var active_route = prototype.active_ship_routes.get(ship)
	_expect(active_route != null and active_route.extension == Vector3i(1, 0, -1),
		"Combat patrol must use the resized route.")


func _test_patrol_at_grid_edge(prototype: GridCombatController) -> void:
	prototype.begin_ally_ship_placement()
	prototype._commit_preview(Vector2i(5, 9))
	prototype.begin_ally_ship_placement()
	prototype.preview_orientation = 1
	var anchor := Vector2i(8, 6)
	prototype._commit_preview(anchor)
	var ship := prototype.selected_ship
	var extension := Vector3i(0, 0, 1)
	for mode: int in [GridCombatController.ShipMovement.CLOCKWISE, GridCombatController.ShipMovement.COUNTERCLOCKWISE]:
		var route := prototype._make_ship_route(ship, mode, anchor, true, extension)
		var blocked: Variant = route.first_blocked_cell()
		_expect(blocked == null, "The pictured patrol along column 1 must be clear, got %s." % str(blocked))
		for step in range(route.path.size() - 1):
			if not route.advance(1.0):
				_expect(false, "The pictured patrol must complete a lap. Stopped at %s." % route.path[route.leg])
				break
		_expect(route.leg == 0, "A complete lap must return to its first leg.")
	var clockwise := GridCombatController.ShipMovement.CLOCKWISE
	var outside := prototype._make_ship_route(ship, clockwise, anchor, true, Vector3i(0, 0, 2))
	var planet := prototype._make_ship_route(ship, clockwise, anchor + Vector2i.DOWN, true, extension)
	_expect(outside.first_blocked_cell() == Vector2i(-1, 7), "A route crossing the grid edge must be blocked.")
	_expect(planet.first_blocked_cell() == prototype.board.world_to_cell(Vector3.ZERO), "A route crossing the planet must be blocked.")
	prototype.begin_defense_block_placement()
	prototype._commit_preview(Vector2i(2, 4))
	var wall := prototype._make_ship_route(ship, clockwise, anchor, true, extension)
	_expect(wall.first_blocked_cell() == Vector2i(2, 4), "A route crossing another structure must be blocked.")
	_expect(wall.blocked_edges() == {1: Vector2i(2, 4)}, "Only the edge crossing the structure must be marked.")
	var resized := prototype._make_ship_route(ship, clockwise, anchor, true, Vector3i(1, 0, 1))
	_expect(resized.resize_blocker(0, wall.path) == null,
		"Resizing a clear edge must work while the opposite edge remains blocked.")
	_expect(resized.resize_blocker(1, wall.path) == Vector2i(2, 4),
		"The blocked edge must still reject confirmation.")


func _test_conflicting_patrols(prototype: GridCombatController) -> void:
	var clockwise := GridCombatController.ShipMovement.CLOCKWISE
	var stationary := GridCombatController.ShipMovement.STATIONARY
	prototype.begin_ally_ship_placement()
	prototype._commit_preview(Vector2i(3, 9))
	var first_ship := prototype.selected_ship
	prototype.ship_route_extensions[first_ship] = Vector3i(0, 1, 0)
	prototype._open_move_panel()
	prototype._preview_ship_movement(clockwise)
	prototype._confirm_ship_movement()
	_expect(prototype.confirmed_tracks.has(first_ship), "The first patrol must be confirmed.")

	prototype.begin_ally_ship_placement()
	prototype.preview_orientation = 1
	var anchor := Vector2i(8, 6)
	prototype._commit_preview(anchor)
	var second_ship := prototype.selected_ship
	prototype._open_move_panel()
	prototype._preview_ship_movement(clockwise)
	_expect(prototype.route_preview.first_patrol_conflict() == Vector2i(6, 7),
		"The second patrol must detect its first crossing with the confirmed route.")
	prototype._confirm_ship_movement()
	_expect(prototype.ship_movement.get(second_ship) == stationary,
		"The second ship must stay stationary after the conflict.")
	_expect(prototype.board.occupied_cells.get(anchor) == second_ship,
		"The route conflict must keep the second ship deployed.")
	_expect(prototype.confirmed_tracks.has(first_ship) and not prototype.confirmed_tracks.has(second_ship),
		"Only the first confirmed route must stay on the grid.")

	prototype._select_move_ship(first_ship)
	prototype._open_move_panel()
	prototype._preview_ship_movement(stationary)
	prototype._confirm_ship_movement()
	prototype._select_move_ship(second_ship)
	prototype._open_move_panel()
	prototype._preview_ship_movement(clockwise)
	prototype._confirm_ship_movement()
	_expect(prototype.confirmed_tracks.has(second_ship),
		"The crossing cells must become available when the first patrol is cancelled.")


func _drag_route_side(prototype: GridCombatController, side_index: int, cells: int) -> void:
	var route := prototype.route_preview
	var axis := route.resize_directions[side_index]
	var offset := Vector3(axis.x, 0, axis.y) * prototype.board.config.cell_size * cells
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	mouse.position = prototype._route_handle_position(side_index)
	prototype._input(mouse)
	_expect(prototype.dragged_route_side == side_index,
		"Route handle %d must capture the click at %s." % [side_index, mouse.position])
	var motion := InputEventMouseMotion.new()
	motion.position = prototype.camera.unproject_position(route.resize_centers[side_index] + offset)
	prototype._input(motion)
	mouse.pressed = false
	mouse.position = motion.position
	prototype._input(mouse)


func _click_blaster_mount(prototype: GridCombatController, actor: Barrier, offset: Vector3) -> void:
	_expect(not actor.mount_spot_visuals.is_empty(), "The placed defense must show its mount.")
	if actor.mount_spot_visuals.is_empty():
		return
	var spot := actor.mount_spot_visuals[0]
	_expect(spot.visible, "The empty mount must be visible in preparation.")
	prototype.defense_turret_button.pressed.emit()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = prototype.camera.unproject_position(spot.global_position + offset)
	var preparation := prototype.standard_preparation_controller
	preparation._handle_mouse_event(click)
	_expect(preparation.placement_mode == PreparationController.PlacementMode.AIMING, "A mount click must open aiming.")
	preparation.commit_pending_layout_changes()

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	push_error(message)
