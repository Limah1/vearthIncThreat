extends Node3D

const Parts := preload("res://src/ui/terminal/sala/pecas.gd")
const Roster := preload("res://src/ui/terminal/sala/registro.gd")
const INK := Color("191f23")
const RED := Color("a52d23")
const WIDTH := 34.0
const HEIGHT := 9.36
const ROWS_PER_SIDE := 3

@onready var card: Node3D = $Ficha
@onready var board: Node3D = $Quadro
var metal := Parts.paint(Color("747874"), 0.58)
var dark := Parts.finish(INK)
var amber := Parts.finish(Color("d86124"), 0.19)
var print_font := SystemFont.new()
var marker := SystemFont.new()
var roster: Roster
var skin: StandardMaterial3D
var tag_label: Label3D
var entries: Array[Label3D] = []
var stamps: Array[Label3D] = []
var frame := Node3D.new()

func setup(record: Roster, skin_material: StandardMaterial3D) -> void:
	roster = record
	skin = skin_material
	print_font.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "Courier New"])
	print_font.font_weight = 700
	marker.font_names = PackedStringArray(["Segoe Print", "Chalkboard SE", "DejaVu Sans"])
	marker.font_weight = 700
	_build_card()
	_build_board()
	roster.changed.connect(_refresh)
	_refresh()

func fit(half_width: float) -> void:
	card.scale.x = clampf((half_width - 0.46) * 11.5, 0.84, 1.0)
	# Scale only the frame. Keep the writing in the exposed margins of the CRT.
	var edge := clampf(half_width * 29.0 - 0.42, 15.0, WIDTH * 0.5)
	frame.scale.x = edge / (WIDTH * 0.5)
	var stacked := edge < 16.75
	for i in Roster.ROWS:
		var side := -1.0 if i < ROWS_PER_SIDE else 1.0
		var x := side * (12.32 + edge - 0.38) * 0.5
		var y := 2.23 - (i % ROWS_PER_SIDE) * 2.36
		if stacked:
			entries[i].position = Vector3(x, y + 0.36, 0.072)
			stamps[i].position = Vector3(x, y - 0.36, 0.072)
		else:
			entries[i].position = Vector3(x - 1.12, y, 0.072)
			stamps[i].position = Vector3(x + 1.02, y, 0.072)

func _refresh() -> void:
	skin.albedo_color = Roster.TONES[roster.tone]
	tag_label.text = roster.tag
	for i in Roster.ROWS:
		var recorded := i < roster.failed.size()
		entries[i].text = roster.failed[i] if recorded else ""
		stamps[i].visible = recorded

func _label(parent: Node3D, at: Vector3, value: String, font: Font, width: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.font = font
	label.font_size = 64
	label.outline_size = 0
	label.pixel_size = width / maxf(font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x, 1.0)
	label.text = value
	label.modulate = color
	label.position = at
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(label)
	return label

func _build_card() -> void:
	var paper := Parts.finish(Color("ecdfbd"), 0.36)
	# Slot and weighted base sit on the left steel panel, away from the keyboard.
	var stand := Node3D.new()
	stand.position = Vector3(card.position.x, -0.14, card.position.z + 0.37)
	stand.rotation.y = card.rotation.y
	add_child(stand)
	Parts.box(stand, Vector3.ZERO, Vector3(2.3, 0.2, 0.93), dark)
	Parts.box(stand, Vector3(0, 0.25, 0), Vector3(1.97, 0.35, 0.29), metal)
	Parts.box(card, Vector3.ZERO, Vector3(2.24, 1.42, 0.095), paper)
	Parts.box(card, Vector3(0, -0.64, 0.04), Vector3(2.3, 0.17, 0.12), metal)
	Parts.box(card, Vector3(-1.0, 0.07, 0.052), Vector3(0.12, 1.25, 0.009), amber)
	tag_label = _label(card, Vector3(0.08, 0.21, 0.063), "K-000", print_font, 1.76, INK)
	var x := -0.78
	for thickness: int in [2, 1, 4, 2, 1, 3, 1, 2, 4, 1, 3, 1, 2, 2, 1, 4, 1, 3, 1, 2, 1, 4, 2, 1]:
		var w := thickness * 0.019
		Parts.box(card, Vector3(x + w * 0.5, -0.27, 0.055), Vector3(w, 0.23, 0.01), dark)
		x += w + 0.033

func _build_board() -> void:
	var ivory := Parts.finish(Color("cee0d9"), 0.42)
	var rule := Parts.finish(Color("8b9d9b"), 0.38)
	board.add_child(frame)
	Parts.box(frame, Vector3(0, 0, -0.11), Vector3(WIDTH, HEIGHT, 0.21), metal)
	Parts.box(frame, Vector3(0, 0, 0.012), Vector3(WIDTH - 0.32, HEIGHT - 0.32, 0.07), ivory)
	for row in ROWS_PER_SIDE:
		Parts.box(frame, Vector3(0, 1.08 - row * 2.36, 0.054), Vector3(WIDTH - 1.0, 0.023, 0.01), rule)
	# Continuous lower rail, with the eraser and marker on opposite ends.
	Parts.box(frame, Vector3(0, -4.58, 0.12), Vector3(WIDTH, 0.16, 0.42), metal)
	Parts.box(frame, Vector3(15.35, -4.34, 0.17), Vector3(1.27, 0.32, 0.23), dark)
	Parts.box(frame, Vector3(-15.1, -4.4, 0.16), Vector3(1.16, 0.2, 0.18), ivory)
	Parts.box(frame, Vector3(-15.83, -4.4, 0.16), Vector3(0.3, 0.2, 0.18), Parts.finish(RED))
	for i in Roster.ROWS:
		var entry := _label(board, Vector3.ZERO, "K-000", marker, 1.84, INK)
		var stamp := _label(board, Vector3.ZERO, "FAILED", marker, 2.04, RED)
		entry.rotation_degrees.z = -1.4 if i % 2 else 1.0
		stamp.rotation_degrees.z = 1.4 + (i % 3) * 0.8
		entries.append(entry)
		stamps.append(stamp)
