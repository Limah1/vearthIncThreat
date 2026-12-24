extends "res://src/ui/terminal/monitor.gd"

signal return_requested
signal buy_requested
signal module_selected
signal tool_pressed
signal wave_requested
signal setting_changed(index: int, direction: int)
signal leave_requested

const CIRCUITS_TAB := Rect2(160,49,190,37)
const ACTIONS := ["INICIAR PRÓXIMA WAVE", "OPÇÕES", "MENU PRINCIPAL"]
var options_open := false
var configuring := false
var cursor := 0
var settings := PackedStringArray()

func _switch_tab(options: bool, configure := false) -> void:
	cancel_pointer()
	search.release_focus()
	options_open = options
	configuring = configure
	graph.visible = not options
	search.visible = not options
	cursor = 0
	queue_redraw()

func _row_rect(index: int) -> Rect2:
	return Rect2(56, 104 + index * 65, 564, 54)

func _activate_row(direction := 1) -> void:
	if configuring:
		if cursor == settings.size():
			_switch_tab(true)
		else:
			setting_changed.emit(cursor, direction)
	else:
		match cursor:
			0: wave_requested.emit()
			1: _switch_tab(true, true)
			2: leave_requested.emit()
	queue_redraw()

const CircuitMap := preload("res://src/ui/terminal/circuit_map.gd")
const Console := preload("res://src/ui/terminal/console.gd")
const MAP := Rect2(31,139,614,264)
const FIELD := Rect2(38,93,247,38)
const PREV := Rect2(355,93,34,38)
const NEXT := Rect2(392,93,34,38)
const LESS := Rect2(437,93,35,38)
const RESET := Rect2(475,93,68,38)
const MORE := Rect2(546,93,35,38)
const FIT := Rect2(584,93,56,38)
const BUY := Rect2(686,380,287,54)
const CLOSE := Rect2(29,49,43,34)
const MENU_TAB := Rect2(350,50,156,35)
const TOOL := Rect2(561,4,227,31)
var tool_caption := ""
var show_menu_tab := true
var graph := CircuitMap.new()
var search := LineEdit.new()
var editing_mouse := false
var result := ""
var result_timer: Timer

func _ready() -> void:
	super()
	title = "MELHORIAS"
	var clip := Control.new()
	clip.position = MAP.position
	clip.size = MAP.size
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)
	clip.add_child(graph)
	graph.size = MAP.size
	graph.setup(mono)
	graph.selection_changed.connect(_selected)
	graph.scale_changed.connect(queue_redraw)
	_setup_search()
	result_timer = Timer.new()
	result_timer.one_shot = true
	result_timer.timeout.connect(_clear_result)
	add_child(result_timer)
	GameManager.credits_changed.connect(_credits_changed)

func _setup_search() -> void:
	get_viewport().handle_input_locally = true
	search.placeholder_text = "Buscar  [Ctrl+F]"
	search.context_menu_enabled = false
	search.position = FIELD.position
	search.size = FIELD.size
	search.max_length = 60
	search.clear_button_enabled = true
	search.add_theme_font_override("font",mono)
	search.add_theme_font_size_override("font_size",22)
	for key in ["font_color","font_placeholder_color","caret_color","selection_color","clear_button_color","clear_button_color_pressed"]:
		search.add_theme_color_override(key,BLACK)
	search.add_theme_color_override("font_selected_color",WHITE)
	var frame := StyleBoxFlat.new()
	frame.bg_color = WHITE
	frame.border_color = BLACK
	frame.set_border_width_all(2)
	frame.set_content_margin_all(5.0)
	search.add_theme_stylebox_override("normal",frame)
	var active := frame.duplicate() as StyleBoxFlat
	active.set_border_width_all(4)
	search.add_theme_stylebox_override("focus",active)
	add_child(search)
	search.text_changed.connect(_find)

func open() -> void:
	_switch_tab(false)
	bank = int(GameManager.lifetime_credits)
	show()
	graph.queue_redraw()
	queue_redraw()

func reset_view() -> void:
	cancel_pointer()
	_dismiss_search()
	result_timer.stop()
	_clear_result()
	graph.reset_view()

func close() -> void:
	cancel_pointer()
	search.release_focus()
	search.text = ""
	_find("")
	_clear_result()
	hide()

func cancel_pointer() -> void:
	graph.drag_button = 0
	editing_mouse = false

func _credits_changed(_run: float, credits: float) -> void:
	bank = int(credits)
	queue_redraw()

func _selected() -> void:
	_clear_result()
	module_selected.emit()

func _clear_result() -> void:
	result = ""
	queue_redraw()

func _normalize(value: String) -> String:
	var text := value.to_lower().strip_edges()
	for pair in ["áa","àa","âa","ãa","ée","êe","íi","óo","ôo","õo","úu","çc","×x"]:
		text = text.replace(pair[0],pair[1])
	return text

func _find(value: String) -> void:
	var query := _normalize(value)
	graph.matches.clear()
	if not query.is_empty():
		for i in graph.nodes.size():
			var data := graph.nodes[i].upgrade
			if _normalize(data.upgrade_name).contains(query) or _normalize(graph.label(data)).contains(query):
				graph.matches.append(i)
	if not graph.matches.is_empty():
		graph.select(graph.matches[0])
	graph.queue_redraw()
	queue_redraw()

func _cycle(direction: int) -> void:
	if graph.matches.is_empty():
		return
	var index := graph.matches.find(graph.selected)
	index = wrapi(index+direction,0,graph.matches.size()) if index >= 0 else 0
	graph.select(graph.matches[index])

func _focus_search() -> void:
	cancel_pointer()
	search.grab_focus()
	search.select_all()

func _dismiss_search() -> void:
	search.text = ""
	search.release_focus()
	_find("")

func handle_key(event: InputEvent) -> void:
	if options_open:
		var count := settings.size() + 1 if configuring else ACTIONS.size()
		if event.is_action_pressed("ui_cancel"):
			_switch_tab(configuring)
		elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
			cursor = wrapi(cursor + (1 if event.is_action_pressed("ui_down") else -1), 0, count)
			queue_redraw()
		elif event.is_action_pressed("ui_accept"):
			_activate_row()
		elif configuring and cursor < settings.size() and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
			_activate_row(-1 if event.is_action_pressed("ui_left") else 1)
		return
	if graph.drag_button:
		if event.is_action_pressed("ui_cancel"):
			cancel_pointer()
		return
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_F and event.is_command_or_control_pressed():
			_focus_search()
			return
		if event.keycode == KEY_F3:
			_cycle(-1 if event.shift_pressed else 1)
			return
	if search.has_focus():
		if event.is_action_pressed("ui_cancel"):
			_dismiss_search()
		elif event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
			_cycle(-1 if event.shift_pressed else 1)
		elif event is InputEventKey and event.keycode == KEY_TAB:
			search.release_focus()
		elif event is InputEventKey:
			get_viewport().push_input(event,true)
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_BACKSPACE):
		return_requested.emit()
	elif event.is_action_pressed("ui_accept"):
		buy_requested.emit()
	elif event.is_action_pressed("ui_left"):
		graph.navigate(Vector2.LEFT)
	elif event.is_action_pressed("ui_right"):
		graph.navigate(Vector2.RIGHT)
	elif event.is_action_pressed("ui_up"):
		graph.navigate(Vector2.UP)
	elif event.is_action_pressed("ui_down"):
		graph.navigate(Vector2.DOWN)
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_PLUS, KEY_EQUAL, KEY_KP_ADD: graph.zoom_at(graph.zoom+0.1,MAP.size*0.5)
			KEY_MINUS, KEY_KP_SUBTRACT: graph.zoom_at(graph.zoom-0.1,MAP.size*0.5)
			KEY_0, KEY_KP_0: graph.reset_zoom()
			KEY_W: graph.step(-1)
			KEY_S: graph.step(1)

func _edit_pointer(event: InputEventMouse, point: Vector2) -> void:
	# Only the native LineEdit receives translated viewport events.
	var local := event.duplicate() as InputEventMouse
	local.position = point
	local.global_position = point
	get_viewport().push_input(local,true)

func handle_mouse(event: InputEventMouse, point: Vector2, key: int) -> void:
	var local := point-MAP.position
	if graph.drag_button:
		if event is InputEventMouseMotion:
			if (event.button_mask & (1 << (graph.drag_button-1))) == 0:
				cancel_pointer()
			else:
				graph.drag(local)
		elif event is InputEventMouseButton and not event.pressed and event.button_index == graph.drag_button:
			graph.end_drag(local)
		return
	if editing_mouse:
		_edit_pointer(event,point)
		if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			editing_mouse = false
		return
	if not event is InputEventMouseButton or not event.pressed:
		return
	if show_menu_tab and event.button_index == MOUSE_BUTTON_LEFT:
		if MENU_TAB.has_point(point) or CIRCUITS_TAB.has_point(point):
			_switch_tab(MENU_TAB.has_point(point))
			return
	if options_open:
		if event.button_index == MOUSE_BUTTON_RIGHT or key == Console.BACK or CLOSE.has_point(point):
			_switch_tab(configuring)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if BUY.has_point(point):
				buy_requested.emit()
			elif key == Console.CONFIRM:
				_activate_row()
			elif not tool_caption.is_empty() and TOOL.has_point(point):
				tool_pressed.emit()
			else:
				for i in range(settings.size() + 1 if configuring else ACTIONS.size()):
					if _row_rect(i).has_point(point):
						cursor = i
						_activate_row(-1 if configuring and point.x < 140 else 1)
						break
		return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if MAP.has_point(point):
			var step := 0.1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.1
			graph.zoom_at(graph.zoom+step,local)
		return
	if event.button_index == MOUSE_BUTTON_LEFT and FIELD.has_point(point):
		editing_mouse = true
		search.grab_focus()
		_edit_pointer(event,point)
		return
	search.release_focus()
	if event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_RIGHT] and MAP.has_point(point):
		graph.begin_drag(local,event.button_index)
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		return_requested.emit()
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if not tool_caption.is_empty() and TOOL.has_point(point):
			tool_pressed.emit()
		elif key == Console.BACK or CLOSE.has_point(point):
			return_requested.emit()
		elif key == Console.CONFIRM or BUY.has_point(point):
			buy_requested.emit()
		elif key >= 0:
			graph.step(-1 if key%10 < 5 else 1)
		elif PREV.has_point(point):
			_cycle(-1)
		elif NEXT.has_point(point):
			_cycle(1)
		elif RESET.has_point(point):
			graph.reset_zoom()
		elif FIT.has_point(point):
			graph.fit_all()
		elif MORE.has_point(point) or LESS.has_point(point):
			graph.zoom_at(graph.zoom + (0.1 if MORE.has_point(point) else -0.1),MAP.size*0.5)

func purchase() -> bool:
	var data := graph.current()
	var purchased := data != null and UpgradeManager.purchase_upgrade(data)
	if purchased:
		result = "INSTALADO"
	elif data and UpgradeManager.can_unlock_upgrade(data):
		result = "SEM CRÉDITOS"
	result_timer.start(0.6)
	queue_redraw()
	return purchased

func _box(rect: Rect2, caption: String, pixels: int, invert := false) -> void:
	draw_rect(rect,BLACK if invert else WHITE)
	draw_rect(rect,BLACK,false,2)
	var baseline := rect.position + Vector2(0,(rect.size.y + pixels*0.68)*0.5)
	draw_string(mono,baseline,caption,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,pixels,WHITE if invert else BLACK)

func _draw() -> void:
	_draw_header()
	if not tool_caption.is_empty():
		_box(TOOL,tool_caption,20,true)
	_panel(0,649,"" if show_menu_tab else "CIRCUITOS",false)
	if show_menu_tab:
		_box(MENU_TAB, "OPÇÕES", 22, not options_open)
		_box(CIRCUITS_TAB, "CIRCUITOS", 22, options_open)
		var active := MENU_TAB if options_open else CIRCUITS_TAB
		draw_rect(Rect2(active.position.x + 2,83,active.size.x - 4,5), WHITE)
	_panel(662,int(size.x)-662,"MÓDULO %02d" % (graph.selected+1))
	_box(Rect2(36,52,28,28),"X",21,true)
	var data := graph.current()
	if data:
		_draw_details(data)
	if options_open:
		if configuring:
			for i in settings.size():
				_box(_row_rect(i), "<    " + settings[i] + "    >", 23, i == cursor)
			_box(_row_rect(settings.size()), "VOLTAR", 23, cursor == settings.size())
		else:
			for i in ACTIONS.size():
				_box(_row_rect(i), ACTIONS[i], 24, cursor == i)
			_text("ESC  /  VOLTAR A CIRCUITOS",56,432,20)
		return
	if not search.text.strip_edges().is_empty():
		var count := "%d/%d" % [graph.matches.find(graph.selected)+1,graph.matches.size()]
		_text(count,290,119,18,BLACK,64)
	_box(PREV,"<",23)
	_box(NEXT,">",23)
	_box(LESS,"–",23)
	_box(RESET,"%d%%" % roundi(graph.zoom*100),21)
	_box(MORE,"+",23)
	_box(FIT,"TUDO",19)
	draw_line(Vector2(30,136),Vector2(646,136),BLACK,2)
	draw_line(Vector2(30,407),Vector2(646,407),BLACK,2)
	if not search.text.strip_edges().is_empty() and graph.matches.is_empty():
		_text("NENHUM MÓDULO ENCONTRADO",44,436,21)
	else:
		_text("ARRASTE PARA MOVER   /   RODA PARA ZOOM",44,436,21)
func _center(value: String, y: int, pixels: int) -> void:
	draw_string(mono,Vector2(673,y),value,HORIZONTAL_ALIGNMENT_CENTER,313,pixels,BLACK)

func _effect(data: UpgradeData) -> String:
	var amount := String.num(data.value_increment,2).trim_suffix(".00")
	var percent := String.num(data.value_increment*100,1).trim_suffix(".0")
	match data.category:
		"RingDamage": return "+%s de dano por acerto do cursor." % amount
		"ClickDamage": return "Multiplica o dano do cursor por %s." % String.num(data.calculate_multiplier(1),2).trim_suffix(".00")
		"PlanetHealth": return "+%s de vida máxima para a Terra." % amount
		"TurretDamage": return "+%s de dano por disparo do canhão." % amount
		"TurretAttackSpeed": return "+%s%% na cadência do canhão." % percent
		"TurretRange": return "+%s%% de alcance por nível." % percent
		"TurretAmount": return "+%s canhões para encaixes livres." % amount
		"BarrierAmount": return "+%s barreiras por nível." % amount
		"AllyShipAmount": return "+%s naves para a frota." % amount
		"RotatingBarrierAmount": return "Libera uma barreira giratória com quatro encaixes."
		"GridExpansion":
			var config := GameManager.get_selected_level_config()
			if config and config.is_playtest:
				return "+%s%% de área após reiniciar." % percent
			return "+%s%% de área a partir da missão %d." % [percent,UpgradeManager.GRID_EXPANSION_FIRST_LEVEL]
		"UnlockLaserTurret": return "Libera uma torre laser de feixe contínuo."
		"LaserCooldownReduction": return "Reduz a recarga do laser em %s s." % amount
		"UnlockTurretMiner": return "Libera dois lança-granadas."
		"MinerRadius": return "+%s de raio por explosão." % amount
		"AutoClickRate": return "+%s%% de velocidade do cursor automático." % percent
		"ClickRadius":
			var gain := percent + "%" if data.is_percentage else amount
			return "+%s no raio do cursor." % gain
	return data.description

func _draw_details(data: UpgradeData) -> void:
	var rank := UpgradeManager.get_upgrade_level(data.upgrade_id)
	var locked := not UpgradeManager.is_upgrade_visible(data)
	var maximum := rank >= data.max_level
	var cost := data.get_cost(rank)
	draw_texture_rect(graph.symbol(data.category),Rect2(790,94,78,78),false,BLACK)
	_center(graph.label(data).to_upper(),194,28)
	_center(data.upgrade_name,219,20)
	_center("NÍVEL  %d / %d" % [rank,data.max_level],249,22)
	var description := _effect(data)
	if locked:
		var missing := PackedStringArray()
		var entry := graph.nodes[graph.selected]
		for parent in entry.prerequisites:
			if parent and UpgradeManager.get_upgrade_level(parent.upgrade_id) == 0:
				missing.append(graph.label(parent))
		var divider := " + " if entry.requirement_mode == SkillTreeNodeData.RequirementMode.ALL else " / "
		description = "Requer " + divider.join(missing)
	var pixels := 17 if description.length() > 80 else 19
	draw_multiline_string(mono,Vector2(676,274),description,HORIZONTAL_ALIGNMENT_CENTER,307,pixels,3,BLACK)
	draw_line(Vector2(682,334),Vector2(979,334),BLACK,2)
	_center("MAX" if maximum else "%s CR" % String.num(cost,2).trim_suffix(".00"),366,26)
	var action := "COMPRAR"
	if maximum:
		action = "NÍVEL MÁXIMO"
	elif locked:
		action = "BLOQUEADO"
	elif cost > GameManager.lifetime_credits:
		action = "SEM CRÉDITOS"
	_box(BUY,result if result else action,25,action == "COMPRAR" or result == "INSTALADO")

