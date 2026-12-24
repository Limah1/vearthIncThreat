extends RefCounted

# One cached theme for the ship's instruments. Keep the standalone UI kit portable.
const INK := Color("0c0e0e")
const PAPER := Color("f2f1e8")
const STEEL := Color("9e9f99")
const AMBER := Color("ffd252")
const BED := Color("242625")
static var _theme: Theme

static func apply(root: Control) -> void:
	if _theme == null:
		_theme = _build()
	root.theme = _theme

static func title_bar(label: Label) -> void:
	label.add_theme_stylebox_override("normal", _plate(PAPER, INK, 0, 10, 5))
	label.add_theme_color_override("font_color", INK)
	label.add_theme_font_size_override("font_size", 22)

static func _plate(fill: Color, line: Color, edge: int, x := 0, y := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = line
	box.set_border_width_all(edge)
	box.content_margin_left = x
	box.content_margin_right = x
	box.content_margin_top = y
	box.content_margin_bottom = y
	box.anti_aliasing = false
	return box

static func _key(t: Theme, kind: StringName, state: String, fill: Color, ink: Color, line: Color) -> void:
	var down := state == "pressed" or state == "hover_pressed"
	var box := _plate(fill, line, 1, 10, 7)
	# A three-pixel lip disappears under the key. Keep the total height constant.
	box.border_width_bottom = 1 if down else 4
	box.content_margin_top = 9 if down else 6
	box.content_margin_bottom = 5 if down else 8
	t.set_stylebox(state, kind, box)
	var suffix := "_color" if state == "normal" else "_" + state + "_color"
	t.set_color("font" + suffix, kind, ink)
	t.set_color("icon" + suffix, kind, ink)

static func _build() -> Theme:
	var t := Theme.new()
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Consolas", "Liberation Mono", "DejaVu Sans Mono", "monospace"])
	mono.font_weight = 700
	t.default_font = mono
	t.default_font_size = 18
	var panel := _plate(Color("101212f7"), STEEL, 2, 6, 6)
	panel.shadow_color = Color(0, 0, 0, 0.65)
	panel.shadow_size = 3
	panel.shadow_offset = Vector2(3, 4)
	for kind in [&"Panel", &"PanelContainer", &"TooltipPanel"]:
		t.set_stylebox("panel", kind, panel)
	var focus := _plate(Color.TRANSPARENT, PAPER, 2)
	focus.draw_center = false
	focus.set_expand_margin_all(3)
	var inset := _plate(INK, STEEL, 1, 8, 4)
	for kind in [&"Label", &"TooltipLabel", &"Button", &"CheckBox", &"LineEdit", &"ProgressBar"]:
		t.set_font("font", kind, mono)
		t.set_font_size("font_size", kind, 18)
		t.set_color("font_color", kind, PAPER)
		t.set_color("font_focus_color", kind, PAPER)
		t.set_stylebox("focus", kind, focus)
	var sizes := {&"Heading": 31, &"Eyebrow": 17, &"Caption": 16, &"Secondary": 17,
			&"Readout": 20, &"Credits": 23, &"Chip": 17}
	for kind: StringName in sizes:
		t.set_type_variation(kind, &"Label")
		t.set_font_size("font_size", kind, sizes[kind])
		t.set_color("font_color", kind, Color("c2c3bc") if kind in [&"Secondary", &"Caption"] else PAPER)
	for kind in [&"Readout", &"Credits", &"Chip"]:
		t.set_stylebox("normal", kind, inset)
	for kind in [&"Button", &"VearthPrimary", &"VearthWarning", &"CheckBox"]:
		var primary: bool = kind == &"VearthPrimary"
		var warning: bool = kind == &"VearthWarning"
		if primary or warning:
			t.set_type_variation(kind, &"Button")
		var face := AMBER if warning else PAPER
		var inverse := primary or warning
		_key(t, kind, "normal", face if inverse else BED, INK if inverse else PAPER, STEEL)
		_key(t, kind, "hover", INK if inverse else PAPER, face if inverse else INK, face)
		_key(t, kind, "pressed", face.darkened(0.22), INK, INK)
		_key(t, kind, "hover_pressed", face.darkened(0.22), INK, INK)
		_key(t, kind, "disabled", Color("181a19"), Color("92938e"), Color("515450"))
		t.set_color("font_focus_color", kind, INK if inverse else PAPER)
		t.set_constant("h_separation", kind, 8)
	for kind in [&"Selected", &"Primary", &"Complete"]:
		t.set_type_variation(kind, &"VearthPrimary")
	# Mission rows have their own multi-line labels, so keep a dark plate
	# behind them even when hovered, focused or held.
	t.set_type_variation(&"VearthMission", &"Button")
	t.set_stylebox("normal", "VearthMission", inset)
	t.set_stylebox("hover", "VearthMission", _plate(BED, PAPER, 2))
	t.set_stylebox("disabled", "VearthMission", _plate(INK, Color("434542"), 1))
	for state in [&"pressed", &"hover_pressed"]:
		t.set_stylebox(state, "VearthMission", _plate(BED, PAPER, 3))
	t.set_type_variation(&"Alert", &"VearthWarning")
	t.set_type_variation(&"Compact", &"Button")
	t.set_font_size("font_size", "Compact", 16)
	t.set_icon("checked", "CheckBox", preload("res://src/ui/terminal/checked.svg"))
	t.set_icon("unchecked", "CheckBox", preload("res://src/ui/terminal/unchecked.svg"))
	t.set_stylebox("normal", "LineEdit", inset)
	t.set_stylebox("read_only", "LineEdit", inset)
	t.set_color("caret_color", "LineEdit", PAPER)
	t.set_color("selection_color", "LineEdit", PAPER)
	t.set_color("font_selected_color", "LineEdit", INK)
	var track := _plate(INK, STEEL, 1, 4, 4)
	var fill := _plate(PAPER, PAPER, 0)
	t.set_stylebox("background", "ProgressBar", track)
	t.set_stylebox("fill", "ProgressBar", fill)
	for kind in [&"Shield", &"Critical"]:
		t.set_type_variation(kind, &"ProgressBar")
		t.set_stylebox("fill", kind, fill if kind == &"Shield" else _plate(AMBER, AMBER, 0))
	for kind in [&"VScrollBar", &"HScrollBar"]:
		t.set_stylebox("scroll", kind, track)
		t.set_stylebox("grabber", kind, _plate(STEEL, INK, 1, 6, 6))
		t.set_stylebox("grabber_highlight", kind, fill)
		t.set_stylebox("grabber_pressed", kind, fill)
	for kind in [&"HSeparator", &"VSeparator"]:
		t.set_stylebox("separator", kind, _plate(STEEL, STEEL, 0, 1, 1))
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	for state in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		t.set_icon(state, "HSlider", preload("res://src/ui/terminal/handle.svg"))
	return t
