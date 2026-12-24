extends Control

# Fixed logical raster. The 3D screen and the camera scale it together.
const BLACK := Color.BLACK
const WHITE := Color.WHITE
const NAV_WIDTH := 496
const RADAR_X := 504
const FOOTER_Y := 387
var title := ""
var question := ""
var rows := PackedStringArray()
var selected := 0
var hint := ""
var info := ""
var message := ""
var bank := 0
var mono := SystemFont.new()

func _ready() -> void:
	mono.font_names = PackedStringArray(["Consolas", "Liberation Mono", "DejaVu Sans Mono", "monospace"])
	mono.font_weight = 700
	mono.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _panel_top() -> int:
	return 0 if title.is_empty() else 48

# Use identical bounds for drawing and pointer selection on every menu page.
func _menu_row(index: int) -> Rect2:
	var top := _panel_top() + 56
	var height := floori((FOOTER_Y - 7 - top) / 4.0)
	if not question.is_empty():
		top += height
	return Rect2(15, top + index * height, NAV_WIDTH - 25, height)

func row_at(uv: Vector2) -> int:
	var point := uv * size
	for i in rows.size():
		if _menu_row(i).has_point(point):
			return i
	return -1

func _text(value: String, x: int, y: int, pixels: int, tint := BLACK, width := 900) -> void:
	draw_string(mono, Vector2(x,y), value, HORIZONTAL_ALIGNMENT_LEFT, width, pixels, tint)

func _panel(x: int, width: int, caption: String, show_icon := true) -> void:
	var top := _panel_top()
	draw_rect(Rect2(x, top, width, size.y - top), WHITE)
	var band := top + (7 if title.is_empty() else 0)
	for y in range(band + 7, band + 32, 5):
		draw_line(Vector2(x+14,y), Vector2(x+width-14,y), BLACK, 2)
	var center := x + width / 2.0
	draw_rect(Rect2(center-108, band+4, 216, 30), WHITE)
	draw_string(mono, Vector2(center-104,band+27), caption, HORIZONTAL_ALIGNMENT_CENTER, 208, 23, BLACK)
	if show_icon:
		draw_rect(Rect2(x+19, band+7, 21, 21), WHITE)
		draw_rect(Rect2(x+19, band+7, 21, 21), BLACK, false, 3)
	draw_line(Vector2(x,band+37),Vector2(x+width,band+37), BLACK, 2)

func _draw_header() -> void:
	draw_rect(Rect2(Vector2.ZERO,size), BLACK)
	if title.is_empty():
		return
	draw_rect(Rect2(0,0,1024,39), WHITE)
	_text("▣  VEARTH OS  /  " + title, 44, 30, 23)
	_text("%06d CR" % bank, 817, 30, 23)

func _draw() -> void:
	_draw_header()
	_panel(0, NAV_WIDTH, "NAVEGAÇÃO")
	_panel(RADAR_X, int(size.x) - RADAR_X, "RADAR ORBITAL")
	if not question.is_empty():
		draw_string(mono, Vector2(0,108), question, HORIZONTAL_ALIGNMENT_CENTER, NAV_WIDTH, 32, BLACK)
	for i in rows.size():
		var row := _menu_row(i)
		var baseline := roundi(row.get_center().y) + 10
		var tint := BLACK
		if i == selected:
			draw_rect(row.grow_individual(0, -2, 0, -2), BLACK)
			tint = WHITE
		var label := rows[i]
		var pixels := clampi(floori(649.0 / maxi(1,label.length())), 22, 35)
		_text(label, 33, baseline, pixels, tint, 409)
		_text(">", 455, baseline, 32, tint)
	draw_line(Vector2(20,FOOTER_Y), Vector2(482,FOOTER_Y), BLACK, 2)
	_text(hint, 26, 421, 21, BLACK, 456)
	_text(info, 26, 454, 20, BLACK, 456)
	draw_string(mono, Vector2(RADAR_X,454), "TERRA   /   SOL 03", HORIZONTAL_ALIGNMENT_CENTER, size.x - RADAR_X, 21, BLACK)
	if not message.is_empty():
		draw_rect(Rect2(37,178,443,96),BLACK)
		draw_rect(Rect2(42,183,433,86),WHITE)
		draw_rect(Rect2(47,188,423,76),BLACK,false,3)
		draw_string(mono,Vector2(53,237),message,HORIZONTAL_ALIGNMENT_CENTER,411,29,BLACK)

