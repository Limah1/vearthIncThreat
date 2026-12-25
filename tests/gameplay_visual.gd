extends Node3D

const Shapes := preload("res://tests/gameplay_fleet.gd")
const Hardware := preload("res://src/prototypes/grid_combat/retro_silhouettes.gd")
const EnginePlume := preload("res://src/assets/3d/orbita/engine_plume.tres")
const EnemyShape := preload("res://tests/gameplay_enemy.gd")
const ZERG_SCENE := preload("res://src/assets/3d/prefabs/enemies/asteroid_small_visual.tscn")
const ZERG_SCALES: Array[float] = [1.0, 1.15, 1.35]
const BOLT := preload("res://src/entities/visuals/common_projectile.tres")
const HEADINGS := [62.0, 132.0, 244.0, 313.0]

@onready var camera: Camera3D = %Camera3D
@onready var foreground: Node3D = %Foreground
@onready var earth: Node3D = %Earth
@onready var fleet: Node3D = %Fleet
@onready var swarm: Node3D = %Swarm
@onready var shots: Node3D = %Shots
@onready var initial_size := camera.size

var elapsed := 0.0
var swarm_origins := PackedVector3Array()


func _ready() -> void:
	var slider: HSlider = %PixelSlider
	slider.value = $Pixels.stretch_shrink
	slider.value_changed.connect(_set_pixelation)
	_set_pixelation(slider.value)

	var fighter := Shapes.new().fighter()
	fighter.surface_set_material(0, Shapes.MATERIAL)
	var defenses: Array[ArrayMesh] = [
		Hardware.new().double_blaster(), Hardware.new().laser_tower(),
		Hardware.new().mine_launcher()
	]
	for defense in defenses:
		defense.surface_set_material(0, Hardware.MATERIAL)
	_show_frigates(defenses)
	var enemy_meshes: Array[ArrayMesh] = []
	for variant_index in ZERG_SCALES.size():
		enemy_meshes.append(EnemyShape.new().compact(variant_index))

	for sector in HEADINGS.size():
		var angle := deg_to_rad(HEADINGS[sector])
		_place(fleet, defenses[sector % defenses.size()], angle + PI, Vector3(0, 0, 155), 6.0)
		_place(fleet, fighter, angle, Vector3(0, 0, -340), 6.0)
		_place(fleet, fighter, angle, Vector3(-88, 0, -265), 5.0)
		_place(fleet, fighter, angle, Vector3(88, 0, -265), 5.0)
		var bolt := _place(shots, BOLT, angle + PI / 2.0, Vector3.ZERO, 1.0)
		bolt.extra_cull_margin = 26.0
		for index in 12:
			var column := index % 4
			var row := floorf(index / 4.0)
			var offset := Vector3((column - 1.5) * 69.0, 0, -605.0 - row * 106.0)
			offset.z += 29.0 * sin(index * 5.0 + angle)
			var form := index % ZERG_SCALES.size()
			var enemy := ZERG_SCENE.instantiate() as Node3D
			enemy.rotation.y = angle
			enemy.position = offset.rotated(Vector3.UP, angle)
			enemy.scale = Vector3.ONE * ZERG_SCALES[form]
			swarm.add_child(enemy)
			swarm_origins.append(enemy.position)
			var model := enemy.get_node("Model") as MeshInstance3D
			model.mesh = enemy_meshes[form]
			model.set_instance_shader_parameter(&"swarm_variant", float(form))
			model.set_instance_shader_parameter(&"tail_seed", float(enemy.get_index()))


func _show_frigates(defenses: Array[ArrayMesh]) -> void:
	var hull := Hardware.new().corvette()
	hull.surface_set_material(0, Hardware.MATERIAL)
	var units := 300.0 / Hardware.REFERENCE_SIZE.y
	for side: float in [-1.0, 1.0]:
		var ship := _place(fleet, hull, 0, Vector3(side * 540, 0, 0), 1.0)
		ship.scale = Vector3(units, 1, units)
		for s: float in [-1.0, 1.0]:
			_place(ship, EnginePlume, 0, Vector3(s * Hardware.ENGINE_X, 4, Hardware.EXHAUST_Z), 1.0)
		# Show the empty deck opposite the fitted ship for direct comparison.
		if side < 0:
			continue
		for i in Hardware.MOUNTS.size():
			var slot: Vector2 = Hardware.MOUNTS[i]
			var gun := _place(ship, defenses[i % defenses.size()], 0, Vector3(slot.x, 4, slot.y), 1.0)
			gun.rotation.y = signf(slot.x) * PI * 0.5
			gun.scale = Vector3(4.5 / units, 6, 4.5 / units)


func _set_pixelation(value: float) -> void:
	$Pixels.stretch_shrink = int(value)
	%PixelValue.text = "%d×" % int(value)


func _place(parent: Node3D, mesh: Mesh, angle: float, offset: Vector3, factor: float) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.rotation.y = angle
	visual.position = offset.rotated(Vector3.UP, angle)
	visual.scale = Vector3.ONE * factor
	parent.add_child(visual)
	return visual


func _process(delta: float) -> void:
	elapsed += delta
	earth.rotate_y(delta * 0.3)
	fleet.rotation.y = 0.12 * sin(elapsed * 0.35)
	shots.rotation.y = fleet.rotation.y
	swarm.rotation.y = 0.09 * sin(elapsed * 0.48)
	for enemy: Node3D in swarm.get_children():
		var index := enemy.get_index()
		var drift := 45.0 * sin(elapsed * 0.8 + index)
		enemy.position = swarm_origins[index] + enemy.basis.z.normalized() * drift
	for bolt: MeshInstance3D in shots.get_children():
		var progress := fmod(elapsed * 1.4 + bolt.get_index() * 0.27, 1.0)
		bolt.position = bolt.basis.x * lerpf(395.0, 590.0, progress)
		bolt.visible = progress < 0.88


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_B:
				foreground.visible = not foreground.visible
			KEY_1:
				earth.visible = not earth.visible
			KEY_2:
				fleet.visible = not fleet.visible
			KEY_3:
				swarm.visible = not swarm.visible
			KEY_4:
				shots.visible = not shots.visible
			KEY_R:
				camera.size = initial_size
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.size = maxf(300.0, camera.size / 1.15)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.size = minf(2400.0, camera.size * 1.15)
