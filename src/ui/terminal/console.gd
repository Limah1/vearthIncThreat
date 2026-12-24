extends Node3D

const CRT := preload("res://src/ui/terminal/crt.gdshader")
const PATINA := preload("res://src/ui/terminal/patina.gdshader")
const RAIN := preload("res://src/ui/terminal/rain.gdshader")
const SCREEN_SIZE := Vector2(8.24, 3.865)
const BEND := 0.023
const BACK := 40
const CONFIRM := 41

@export_range(0.0, 1.0) var wear := 0.84
@export_range(0.0, 1.0) var crt_strength := 0.7
@onready var camera: Camera3D = $Camera
@onready var model: Node3D = $Computer
@onready var deck := model.find_child("Teclado", true, false) as Node3D
@onready var glass := model.find_child("Visor_1bit*", true, false) as MeshInstance3D
var keys: Array[Node3D] = []
var hands: Array[Node3D] = []
var cuffs: Array[Node3D] = []
var crt := ShaderMaterial.new()
var rain := ShaderMaterial.new()

func _ready() -> void:
	for i in 42:
		var key_name := "Tecla_%d" % i
		if i >= BACK:
			key_name = "Voltar" if i == BACK else "Confirmar"
		keys.append(deck.get_node(key_name) as Node3D)
	for hand_name in ["Operador_E", "Operador_D"]:
		var hand := deck.get_node(hand_name) as Node3D
		hands.append(hand)
		# Godot imports the second sleeve as Manga2.
		cuffs.append(hand.find_child("Manga*", true, false) as Node3D)
	_finish_materials()
	_build_cabin()
	get_viewport().size_changed.connect(_frame_monitor)
	_frame_monitor()

func _frame_monitor() -> void:
	var size := get_viewport().get_visible_rect().size
	var base := maxf(37.5, rad_to_deg(2.0 * atan(0.536 * size.y / maxf(size.x, 1.0))))
	camera.fov = base

func _finish_materials() -> void:
	var finishes: Dictionary = {}
	for item in model.find_children("*", "MeshInstance3D", true, false):
		var part := item as MeshInstance3D
		if part == glass:
			continue
		var mat := part.get_active_material(0) as StandardMaterial3D
		if not mat or mat.albedo_texture or mat.emission_enabled or mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			continue
		if not finishes.has(mat):
			var paint := ShaderMaterial.new()
			paint.shader = PATINA
			paint.set_shader_parameter("enamel", mat.albedo_color)
			paint.set_shader_parameter("metal", mat.metallic)
			paint.set_shader_parameter("wear", wear)
			finishes[mat] = paint
		part.material_override = finishes[mat]
	crt.shader = CRT
	crt.set_shader_parameter("bend", BEND)
	crt.set_shader_parameter("strength", crt_strength)
	crt.set_shader_parameter("phosphor", $"../Raster".get_texture())
	glass.material_override = crt
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func set_steady(enabled: bool) -> void:
	rain.set_shader_parameter("steady", enabled)

func _block(at: Vector3, dimensions: Vector3, material: Material) -> void:
	var body := MeshInstance3D.new()
	var slab := BoxMesh.new()
	slab.size = dimensions
	body.mesh = slab
	body.material_override = material
	body.position = at
	add_child(body)

func _build_cabin() -> void:
	rain.shader = RAIN
	var window := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2(31, 15)
	window.mesh = plane
	window.material_override = rain
	window.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	window.position = Vector3(0, 4, -5)
	add_child(window)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("24262a")
	steel.metallic = 0.63
	steel.roughness = 0.52
	_block(Vector3(0,-0.69,0),Vector3(34,0.51,19),steel)
	_block(Vector3(0,6.8,-3.7),Vector3(29,0.37,0.48),steel)
	for sign_x: float in [-1.0, 1.0]:
		_block(Vector3(sign_x*6.15,3,-3.6),Vector3(0.26,14,0.72),steel)
		_block(Vector3(sign_x*7.34,0.42,0.6),Vector3(3.4,1.92,6.75),steel)
		for j in 14:
			_block(Vector3(sign_x*7.3,1.45,-2+j*0.43),Vector3(2.74,0.17,0.22),steel)

# Intersect the authored local planes directly. No physics colliders are required.
func _pointer_plane(part: Node3D, mouse: Vector2, normal: Vector3, depth: float) -> Variant:
	var origin := part.to_local(camera.project_ray_origin(mouse))
	var direction := part.global_basis.inverse() * camera.project_ray_normal(mouse)
	return Plane(normal, depth).intersects_ray(origin,direction)

func monitor_uv(mouse: Vector2) -> Vector2:
	var hit: Variant = _pointer_plane(glass,mouse,Vector3.BACK,0.0)
	if hit == null:
		return Vector2(-1,-1)
	var q := Vector2(hit.x,-hit.y) * 2.0 / SCREEN_SIZE
	# Keep coordinates continuous when dragging the upgrade map past the bezel.
	return Vector2(0.5,0.5) + 0.5 * q * (1.0 + BEND * q.length_squared()) / (1.0 + 2.0 * BEND)

func key_at(mouse: Vector2) -> int:
	var hit: Variant = _pointer_plane(deck,mouse,Vector3.UP,0.706)
	if hit == null:
		return -1
	for i in keys.size():
		var d := Vector2(hit.x-keys[i].position.x,hit.z-keys[i].position.z).abs()
		var half := Vector2(0.98,0.83) if i >= BACK else Vector2(0.36,0.42)
		if d.x < half.x and d.y < half.y:
			return i
	return -1

# The index pad is the hand origin. Keep it on the key throughout its travel.
func pose(index: int, t: float) -> void:
	var side := 0 if index < BACK else 1
	var sx := -1.0 if side == 0 else 1.0
	var reach := smoothstep(0.0,0.39,t) * (1.0 - smoothstep(0.61,1.0,t))
	var press := smoothstep(0.39,0.485,t) * (1.0 - smoothstep(0.515,0.61,t))
	var key := keys[index]
	key.position.y = -0.122 * press
	var x := lerpf(sx * 4.17,key.position.x,reach)
	var z := lerpf(2.33,key.position.z,reach)
	var y := lerpf(0.99,0.708,reach) + 0.42 * sin(PI*reach) + key.position.y
	var yaw := atan2(sx*5.1-x,5.55-z)
	hands[side].position = Vector3(x,y,z)
	hands[side].rotation.y = yaw * 0.82
	cuffs[side].rotation = Vector3(0.24 - 0.12*reach,yaw*0.33,0)
