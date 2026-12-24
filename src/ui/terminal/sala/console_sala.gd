extends "res://src/ui/terminal/console.gd"

const Parts := preload("res://src/ui/terminal/sala/pecas.gd")

var steel := Parts.paint(Color("42494b"), 0.52)
var trim := Parts.paint(Color("929183"), 0.43)
var rubber := Parts.finish(Color("191e20"))
var enamel := Parts.paint(Color("536065"))
var orange := Parts.paint(Color("b44924"))
var skin := Parts.finish(Color.WHITE)

# Override only the scenery hook. The original console owns the camera, CRT,
# key hit planes, finger pivots, sleeves and animation.
func _build_cabin() -> void:
	_show_hands()
	# Only the printed overlays of the forty small keys. Keep the action labels.
	for i in BACK:
		for legend: MeshInstance3D in keys[i].find_children("Legenda*", "MeshInstance3D", true, false):
			legend.hide()
	$Identificacao.setup(TerminalRoster.current(), skin)
	_build_wall()
	_build_desk()

func _frame_monitor() -> void:
	super()
	var size := get_viewport().get_visible_rect().size
	var half_width := tan(deg_to_rad(camera.fov) * 0.5) * size.x / maxf(size.y, 1.0)
	$Identificacao.fit(half_width)

func _show_hands() -> void:
	skin.metallic_specular = 0.24
	for i in hands.size():
		for part: MeshInstance3D in hands[i].find_children("*", "MeshInstance3D", true, false):
			if cuffs[i].is_ancestor_of(part):
				continue
			# In terminal.glb the palms and finger segments are the Luva meshes.
			# Hide only the attached armor, rubber straps and dorsal vents.
			if part.name.begins_with("Luva"):
				part.material_override = skin
			else:
				part.hide()

func _build_wall() -> void:
	rain.shader = RAIN
	var window := MeshInstance3D.new()
	var pane := QuadMesh.new()
	pane.size = Vector2(76, 20)
	window.position = Vector3(0, 0, -17.1)
	window.mesh = pane
	window.material_override = rain
	window.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(window)
	# Keep the blue and sodium reflections of the orbital cabin in the side windows.
	Parts.box(self, Vector3(0, -6.4, -8), Vector3(76, 0.4, 20), rubber)
	Parts.box(self, Vector3(0, -3.5, -16.8), Vector3(76, 7, 0.4), steel)
	for x: float in [-24.0, -18.0, -11.0, -5.0, 5.0, 11.0, 18.0, 24.0]:
		Parts.box(self, Vector3(x, 1, -16.45), Vector3(0.31, 15, 0.66), steel)
		Parts.box(self, Vector3(x, 1, -16.09), Vector3(0.09, 15, 0.06), trim)
	Parts.box(self, Vector3(0, 0, -16.45), Vector3(35.0, 12, 0.62), enamel)
	Parts.box(self, Vector3(0, 0.07, -16.34), Vector3(76, 0.26, 0.42), steel)
	Parts.box(self, Vector3(0, 5.06, -16.34), Vector3(76, 0.3, 0.42), steel)
	for side: float in [-1.0, 1.0]:
		var lamp := Parts.finish(Color("77c4cf") if side < 0 else Color("ffb363"), 1.45)
		Parts.box(self, Vector3(side * 13.9, 5.04, -16.03), Vector3(5.4, 0.08, 0.11), lamp)

func _build_desk() -> void:
	Parts.box(self, Vector3(0, -0.69, 2.2), Vector3(31, 0.51, 11.4), steel)
	Parts.box(self, Vector3(0, -0.36, -3.23), Vector3(31, 0.24, 0.42), trim)
	for side: float in [-1.0, 1.0]:
		Parts.box(self, Vector3(side * 7.5, -0.34, 2.1), Vector3(3.85, 0.2, 9.9), enamel)
		Parts.box(self, Vector3(side * 5.68, -0.21, 2.1), Vector3(0.055, 0.07, 9.9), trim)
		for j in 9:
			Parts.box(self, Vector3(side * 7.44, -0.23, -2.4 + j * 0.24), Vector3(2.48, 0.04, 0.105), rubber)
		Parts.box(self, Vector3(side * 7.48, -0.22, 4.92), Vector3(3.6, 0.05, 0.12), orange)

