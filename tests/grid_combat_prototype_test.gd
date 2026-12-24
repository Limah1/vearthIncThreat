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
	_expect(first_level_config.starting_ally_ships == 2, "Level 1 must start with two Ally Ships.")
	var second_level_resource: Resource = load("res://src/resources/levels/SecondtLevelConfig.tres")
	_expect(second_level_resource is LevelConfig, "Level 2 must use a valid LevelConfig.")
	if second_level_resource is LevelConfig:
		var second_level_config := second_level_resource as LevelConfig
		_expect(second_level_config.grid_combat_enabled, "Level 2 must enable production grid combat.")
		_expect(second_level_config.level_scene == SecondLevelScene, "Level 2 must load its own grid-combat scene.")
		_expect(second_level_config.starting_ally_ships == 2, "Level 2 must start with two Ally Ships.")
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
	_expect(prototype.get_ships_remaining() == 2, "Campaign preparation must start with two Ally Ships.")
	_expect(prototype.get_defense_blocks_remaining() == 4, "Level 1 must begin with four Barriers.")
	_expect(not is_instance_valid(prototype.preview_actor), "The player must select which object to place first.")
	_expect(prototype.ally_ship_button.visible, "Preparation must show the starting Ally Ships.")
	_expect(prototype.defense_block_button.visible and prototype.defense_turret_button.visible,
		"Preparation must show the starting Barriers and Defense Blasters.")
	_expect(not prototype.laser_turret_button.visible and not prototype.turret_miner_button.visible,
		"Preparation must hide locked turrets.")
	_expect(not prototype.start_button.disabled, "Start Wave must be available without Ally Ships.")
	var unit := prototype.board.config.cell_size
	_expect(is_equal_approx(prototype.board.radius, 5.5 * unit), "Initial area diameter must be 11 units.")
	prototype.begin_defense_block_placement()
	_expect(not prototype._placement_reason(prototype._preview_area(Vector2.ZERO)).is_empty(),
		"The central planet must reject placement.")
	prototype.rotate_selected_left()
	_expect(is_equal_approx(prototype._target_yaw(), deg_to_rad(10.0)), "A single tap must turn ten degrees.")
	_expect(not prototype._placement_reason(prototype._preview_area(Vector2.DOWN * 4.5 * unit)).is_empty(),
		"The entire rotated hull must stay inside the circle.")
	prototype._cancel_preview()
	var spawner := prototype_scene_root.get_node("Spawner") as Spawner
	_expect(spawner.start_blocked, "The prototype spawner must be explicitly blocked during preparation.")
	spawner.start_level(GameManager.get_selected_level_config())
	await get_tree().create_timer(1.1).timeout
	_expect(spawner.get_spawned_actor_count() == 0, "Preparation must never spawn enemies, even if the spawner receives a start request.")

	# Give the fixture ships to exercise mounting and patrols with the campaign board.
	prototype.starting_ally_ships = 4
	prototype.reset_prototype()
	var ship := prototype._restore_actor_entry({"type": "ally_ship", "anchor": {"x": 2, "y": 2}}, Vector2i(11, 11)) as Barrier
	_expect(is_instance_valid(ship), "Ally Ships must be placeable when the level supplies them.")

	prototype.defense_block_button.pressed.emit()
	var barrier_click := InputEventMouseButton.new()
	barrier_click.button_index = MOUSE_BUTTON_LEFT
	barrier_click.pressed = true
	barrier_click.position = prototype.camera.unproject_position(Vector3(-2.75 * unit, 0, 0.45 * unit))
	prototype._input(barrier_click)
	await get_tree().process_frame
	_expect(prototype.get_placed_defense_block_count() == 1, "A full Barrier must consume a single placement.")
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
		for offset in [-1, 0, 1]:
			_expect(prototype.board.pick(defense_block.global_position + Vector2.DOWN * unit * offset) == defense_block,
				"The entire hull must be selectable.")
		prototype.begin_defense_block_placement()
		var next := defense_block.get_world_position() + Vector3.BACK * 2.8 * unit
		var snapped := prototype._placement_anchor(next)
		_expect(prototype._snapped and snapped.y > next.z, "Nearby tips should connect without overlapping.")
		prototype._cancel_preview()
		var preparation := prototype.standard_preparation_controller
		_expect(preparation.is_defense_blaster_unlocked() and preparation.get_available_turrets() == 2, "Two Defense Blasters must be ready without an upgrade.")
		var end_cell := defense_block.get_world_position() + Vector3.BACK * unit
		_expect(defense_block.get_available_mount_world_position_near(Vector2(end_cell.x, end_cell.z)) == null, "End cells must reject turrets.")
		_expect(not defense_block.has_available_mount() and defense_block.mount_spot_visuals.is_empty(), "Barrier must have no socket.")
		_expect(defense_block.add_turret_at(defense_block.global_position) == null, "Barrier must reject turrets.")
		defense_block.receive_damage(200.0, DamageSystemScript.Team.ENEMY)
		_expect(not defense_block.active and defense_block.visual_3d.visible, "Destroyed barriers must stay visible and disabled.")
		_expect(prototype.board.pick(defense_block.global_position) == defense_block, "A wreck must retain its footprint.")
		defense_block.restore_defense()
		_expect(defense_block.hp == defense_block.max_hp, "Restoring a wreck must restore full HP.")

	if is_instance_valid(ship):
		_expect(ship.mount_spot_visuals.size() == 4, "Cruiser Ship must have four side mounts.")
		_click_blaster_mount(prototype, ship, Vector3(15.0, 0.0, 0.0))
		_expect(ship.turrets.size() == 1, "A click on the visible rim of a ship mount must attach a Defense Blaster.")
		_expect(ship.has_available_mount(), "Other cruiser mounts must remain available.")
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
	var small := prototype._restore_actor_entry({"type": "ship", "center_units": {"x": 2, "y": 0}}, Vector2i(11, 11)) as Barrier
	await get_tree().process_frame
	_expect(is_instance_valid(small), "Ship must restore as a distinct type.")
	if is_instance_valid(small):
		_expect(small.mount_spot_visuals.size() == 2, "Ship must have two visible sockets.")
		var port := small.get_mount_slot_offset(0)
		var starboard := small.get_mount_slot_offset(1)
		_expect(port.x < 0 and port.y < 0 and starboard.is_equal_approx(Vector2(-port.x, port.y)),
			"Ship sockets must form a mirrored pair ahead of the center.")
		var hover_controller := prototype.standard_preparation_controller
		prototype.defense_turret_button.pressed.emit()
		var inside := small.get_world_position_for_local_offset(port * 0.2)
		var port_world := small.get_world_position_for_local_offset(port)
		hover_controller._update_turret_preview(inside)
		var ghost := hover_controller.preview_turret.global_position
		_expect(Vector2(ghost.x, ghost.z).is_equal_approx(port_world), "Hovering inside the hull must snap to the nearest mount.")
		_expect(not small.mount_spot_visuals[0].visible and small.mount_spot_visuals[1].visible,
			"Only the marker beneath the preview should disappear.")
		hover_controller._update_turret_preview(small.get_world_position_for_local_offset(starboard * 0.2))
		_expect(small.mount_spot_visuals[0].visible and not small.mount_spot_visuals[1].visible,
			"Crossing the hull must restore the previous marker.")
		hover_controller.discard_pending_layout_changes()
		_expect(small.mount_spot_visuals[0].visible and small.mount_spot_visuals[1].visible,
			"Canceling the preview must restore both free markers.")
		_click_blaster_mount(prototype, small, Vector3(inside.x - port_world.x, 0, inside.y - port_world.y))
		_expect(small.turrets.size() == 1 and small.has_available_mount(), "One forward socket must remain free.")
		_click_blaster_mount(prototype, small, Vector3.ZERO, 1)
		_expect(small.turrets.size() == 2 and not small.has_available_mount(), "Two turrets must fill the Ship.")
		prototype.standard_preparation_controller.commit_pending_layout_changes()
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
	var unit := prototype.board.config.cell_size
	var anchor := Vector2(0, 3.5) * unit
	prototype.begin_ally_ship_placement()
	prototype.preview_orientation = 27
	prototype._commit_preview(anchor)
	var ship := prototype.selected_ship
	_expect(is_instance_valid(ship), "A placed ship must open its route editor.")
	if not is_instance_valid(ship):
		return
	_expect(prototype._selected_ship_mode() == GridCombatController.ShipMovement.STATIONARY,
		"A new ship must show its stationary status.")
	var original_center := ship.get_world_position()
	_expect(prototype.route_preview == null, "A stationary ship must not show a hypothetical patrol.")
	prototype._open_move_panel()
	prototype._preview_ship_movement(GridCombatController.ShipMovement.COUNTERCLOCKWISE)
	var original_half_length := prototype.route_preview.half_length
	_expect(Vector2.UP.rotated(-ship.world_yaw).is_equal_approx(Vector2.RIGHT),
		"Choosing the right departure must turn the ship immediately.")
	prototype._preview_ship_movement(GridCombatController.ShipMovement.CLOCKWISE)
	_expect(Vector2.UP.rotated(-ship.world_yaw).is_equal_approx(Vector2.LEFT),
		"Choosing the left departure must turn the ship immediately.")
	_drag_route_side(prototype, 0, -2)
	_expect(prototype.route_preview.extension.z == -2, "A shorter patrol should fit.")
	_drag_route_side(prototype, 0, 1)
	_expect(is_equal_approx(prototype.route_preview.half_length, original_half_length - unit * 0.5),
		"Dragging the front handle must adjust the length.")
	_drag_route_side(prototype, 1, -1)
	_expect(prototype.route_preview.extension == Vector3i(-2, 0, -1),
		"Dragging a side handle must change the width independently.")
	_drag_route_side(prototype, 3, 1)
	_expect(prototype.route_preview.shape_factors[0] > 1.0
		and is_equal_approx(prototype.route_preview.shape_factors[1], 1.0),
		"A diagonal handle must deform just its sector.")
	_expect(not prototype.ship_route_shapes.has(ship), "Dragging must not save the draft.")
	prototype.draft_route_factors = PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
	prototype._show_selected_route()
	_expect(ship.get_world_position().is_equal_approx(original_center), "Resizing must keep the ship in place.")
	_drag_route_side(prototype, 0, 10)
	_expect(prototype.route_preview.extension.z > 0 and not prototype.route_preview.is_clear(),
		"Keep a blocked draft visible after releasing the handle.")
	prototype._preview_ship_movement(GridCombatController.ShipMovement.CLOCKWISE)
	prototype._confirm_ship_movement()
	_expect(prototype.patrol_modes.visible and not prototype.confirmed_tracks.has(ship),
		"Reject a blocked draft only on confirmation and leave it open for editing.")
	prototype.draft_route_extension = Vector3i(-2, 0, -1)
	prototype._show_selected_route()
	prototype._confirm_ship_movement()
	var confirmed_track := prototype.confirmed_tracks.get(ship) as MeshInstance3D
	_expect(is_instance_valid(confirmed_track) and confirmed_track.visible,
		"A confirmed patrol must appear on the grid after leaving the editor.")
	prototype._select_move_ship(ship)
	_expect(is_instance_valid(confirmed_track) and confirmed_track.visible,
		"A confirmed path must stay visible when selecting its ship.")
	prototype._open_move_panel()
	_expect(is_instance_valid(confirmed_track) and not confirmed_track.visible,
		"The selected route preview must replace the confirmed path while editing.")
	_expect(prototype._selected_ship_mode() == GridCombatController.ShipMovement.CLOCKWISE,
		"Reselecting a ship must show its confirmed direction.")
	var to_orbit := prototype.route_preview.orbit_center - ship.global_position
	_expect(to_orbit.normalized().is_equal_approx(Vector2.UP),
		"Turning the hull for departure must leave the route in front of the placement heading.")
	_expect(Vector2.UP.rotated(-ship.world_yaw).is_equal_approx(Vector2.LEFT),
		"The confirmed ship must face its patrol tangent before combat starts.")
	prototype._start_ship_routes()
	var active_route = prototype.active_ship_routes.get(ship)
	_expect(active_route != null and active_route.extension == Vector3i(-2, 0, -1),
		"Combat patrol must use the resized route.")


func _test_patrol_at_grid_edge(prototype: GridCombatController) -> void:
	var unit := prototype.board.config.cell_size
	var angle := deg_to_rad(20.0)
	var anchor := Vector2(0, 3.5).rotated(-angle) * unit
	prototype.begin_ally_ship_placement()
	prototype.preview_orientation = 29
	prototype._commit_preview(anchor)
	var ship := prototype.selected_ship
	var mode := GridCombatController.ShipMovement.CLOCKWISE
	var route := prototype._make_ship_route(ship, mode, anchor, true)
	_expect(route.is_clear(), "An angled patrol inside the circle must be clear.")
	_expect(route.path[0] == route.path[-1], "The patrol preview must be closed.")
	var quarter_lap := TAU * route.half_length / (8.0 * unit)
	var reversed := prototype._make_ship_route(ship, GridCombatController.ShipMovement.COUNTERCLOCKWISE,
		anchor, true)
	route.advance(quarter_lap)
	var first_quarter := ship.global_position
	reversed.advance(quarter_lap)
	_expect((first_quarter + ship.global_position).distance_to(route.orbit_center * 2.0) < 0.01,
		"Clockwise and counterclockwise patrols must travel opposite ways around the same circle.")
	_expect(is_equal_approx(ship.global_position.distance_to(route.orbit_center), route.half_length),
		"Ships must move on the circle itself.")
	route.advance(quarter_lap * 3.0)
	_expect(ship.global_position.distance_to(anchor) < 0.01,
		"A complete lap must return to the ship's anchor.")
	var outside := prototype._make_ship_route(ship, mode, anchor, true, Vector3i(0, 0, 2))
	_expect(outside.block_reason() == "Fora da área circular.",
		"The circular boundary must block the extended patrol even if the anchor fits.")
	var planet_anchor := Vector2(0, 2.7).rotated(-angle) * unit
	var planet := prototype._make_ship_route(ship, mode, planet_anchor, true, Vector3i(-4, 0, -4))
	_expect(planet.block_reason() == "Área reservada ao planeta.", "The planet must block a crossing patrol.")
	prototype.begin_defense_block_placement()
	prototype._commit_preview(-anchor)
	_expect(not route.is_clear(), "A new barrier must block a crossing patrol.")


func _test_conflicting_patrols(prototype: GridCombatController) -> void:
	var clockwise := GridCombatController.ShipMovement.CLOCKWISE
	var stationary := GridCombatController.ShipMovement.STATIONARY
	prototype.begin_ally_ship_placement()
	prototype.preview_orientation = 27
	prototype._commit_preview(Vector2(0, 3.5) * prototype.board.config.cell_size)
	var first_ship := prototype.selected_ship
	prototype.ship_route_extensions[first_ship] = Vector3i(0, 1, 0)
	prototype._open_move_panel()
	prototype._preview_ship_movement(clockwise)
	prototype._confirm_ship_movement()
	_expect(prototype.confirmed_tracks.has(first_ship), "The first patrol must be confirmed.")

	prototype._begin_placement(GridCombatController.PlaceableType.SHIP)
	prototype.preview_orientation = 9
	var anchor := Vector2(0, -1.5) * prototype.board.config.cell_size
	prototype._commit_preview(anchor)
	var second_ship := prototype.selected_ship
	prototype.ship_route_extensions[second_ship] = Vector3i(-4, 0, -4)
	prototype._open_move_panel()
	prototype._preview_ship_movement(clockwise)
	_expect(not prototype.route_preview.conflict().is_empty(),
		"The second patrol must detect its first crossing with the confirmed route.")
	_expect(prototype.route_preview.blocking_footprints().has(prototype.board.footprints[first_ship]),
		"A crossing patrol must highlight the other ship.")
	prototype._confirm_ship_movement()
	_expect(prototype.ship_movement.get(second_ship, stationary) == stationary,
		"The second ship must stay stationary after the conflict.")
	_expect(prototype.board.pick(anchor) == second_ship,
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


func _click_blaster_mount(prototype: GridCombatController, actor: Barrier, offset: Vector3, slot: int = 0) -> void:
	_expect(slot < actor.mount_spot_visuals.size(), "The placed defense must show its mount.")
	if slot >= actor.mount_spot_visuals.size():
		return
	var spot := actor.mount_spot_visuals[slot]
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
