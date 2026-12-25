extends Node3D

signal exit_upgrades

@export var start_in_upgrades := false

const UpgradeScreen := preload("res://src/ui/terminal/upgrades.gd")
const Monitor := preload("res://src/ui/terminal/monitor.gd")
const Console := preload("res://src/ui/terminal/console.gd")
const MissionTransition := preload("res://src/ui/terminal/mission_transition.tscn")
const MonitorZoom := preload("res://teste_zoom_monitor/zoom_monitor.gd")
enum Page { HOME, MISSIONS, OPTIONS, EXIT_CONFIRM }
const HOME := ["MISSÕES", "MELHORIAS", "OPÇÕES", "SAIR"]
const HOLD_SECONDS := 1.5

@onready var hardware: Console = $Hardware
@onready var monitor: Monitor = $Raster/Monitor
@onready var audio: ConstructionAudio = $Audio
@onready var earth: Sprite2D = $Raster/Earth
var campaign: Array[LevelConfig] = []
var page := Page.HOME
var selection := 0
var parent_row := 0
var first := 0
@onready var upgrades: UpgradeScreen = $Raster/Upgrades
var orbit_time := 0.0
var animating := false
var pending_step := 0
var deploying := false
var hold_input: InputEvent
var hold_progress := 0.0
var key_travel: Tween

func _ready() -> void:
	add_to_group("computer_terminals")
	GameManager.credits_changed.connect(_credits)
	upgrades.return_requested.connect(_close_upgrades)
	upgrades.wave_requested.connect(_start_next_wave)
	upgrades.leave_requested.connect(_leave_mission)
	upgrades.setting_changed.connect(_adjust_setting)
	upgrades.buy_requested.connect(_buy_upgrade)
	upgrades.module_selected.connect(_select_upgrade)
	hardware.set_steady(GameManager.combat_feedback.reduce_flashes)
	if start_in_upgrades:
		selection = 1
		_show_upgrades()
		return
	GameManager.change_state(GameManager.GameState.MISSION_SELECT)
	campaign = LevelConfig.get_campaign_levels()
	_refresh()

func _credits(_earned: float, bank: float) -> void:
	monitor.bank = int(bank)
	monitor.queue_redraw()

func _volume() -> int:
	return clampi(roundi(db_to_linear(AudioServer.get_bus_volume_db(0)) * 100.0), 0, 100)

func _fullscreen() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]

func _refresh() -> void:
	monitor.question = ""
	monitor.bank = int(GameManager.lifetime_credits)
	monitor.info = "[ENTER] CONFIRMAR   [ESC] VOLTAR"
	monitor.message = ""
	var items := PackedStringArray()
	match page:
		Page.HOME:
			monitor.title = ""
			items = PackedStringArray(HOME)
			monitor.hint = "SELECIONE UM SISTEMA"
		Page.MISSIONS:
			monitor.title = "MISSÕES"
			for config in campaign:
				var mark := " "
				if GameManager.is_level_completed(config.level_number):
					mark = "+"
				elif not GameManager.is_level_unlocked(config.level_number):
					mark = "×"
				items.append("%s%02d %s" % [mark, config.level_number, config.level_name.to_upper()])
			if campaign.is_empty():
				monitor.hint = "NENHUMA MISSÃO DISPONÍVEL"
			else:
				var config := campaign[selection]
				monitor.hint = "%d ALVOS   %d–%d HP   %d S" % [config.get_total_configured_enemies(),config.enemy_hp_range.x,config.enemy_hp_range.y,roundi(config.wave_duration_seconds)]
				monitor.info = "SEGURE CONFIRMAR 1,5 S  /  ESC VOLTA" if GameManager.is_level_unlocked(config.level_number) else "CONCLUA A MISSÃO %02d PARA LIBERAR" % (config.level_number - 1)
		Page.EXIT_CONFIRM:
			monitor.title = ""
			monitor.question = "SAIR DO GAME?"
			items = PackedStringArray(["SIM", "NÃO"])
			monitor.hint = ""
			monitor.info = "[ENTER] CONFIRMAR   [ESC] CANCELAR"
		Page.OPTIONS:
			monitor.title = "OPÇÕES"
			items = _settings()
			monitor.hint = "USE ESQUERDA / DIREITA PARA AJUSTAR"
	_fit_radar()
	first = clampi(first, maxi(0, selection-3), selection)
	monitor.rows = items.slice(first,mini(first+4,items.size()))
	monitor.selected = selection-first
	monitor.queue_redraw()

func _fit_radar() -> void:
	var full_height := monitor.title.is_empty()
	earth.position = Vector2((Monitor.RADAR_X + monitor.size.x) * 0.5, 236 if full_height else 257)
	earth.scale = Vector2(2.0, 1.94) * (1.1 if full_height else 1.02)

func _open(next: Page) -> void:
	if page == Page.HOME:
		parent_row = selection
	page = next
	first = 0
	selection = parent_row if page == Page.HOME else 0
	if page == Page.EXIT_CONFIRM:
		selection = 1
	if page == Page.MISSIONS:
		if campaign.is_empty():
			campaign = LevelConfig.get_campaign_levels()
		for i in campaign.size():
			if GameManager.is_level_unlocked(campaign[i].level_number):
				selection = i
	_refresh()

func _option(direction: int) -> void:
	_adjust_setting(selection, direction)
	_refresh()

func _settings() -> PackedStringArray:
	return PackedStringArray([
		"VOLUME  %d%%" % _volume(),
		"TELA CHEIA  " + ("SIM" if _fullscreen() else "NÃO"),
		"CRT  %d%%" % roundi(hardware.crt_strength*100)
	])

func _adjust_setting(index: int, direction: int) -> void:
	match index:
		0:
			var volume := _volume()
			if (volume == 100 and direction > 0) or (volume == 0 and direction < 0):
				volume = 100 - volume
			else:
				volume = clampi(volume + direction * 10, 0, 100)
			AudioServer.set_bus_volume_db(0,linear_to_db(volume/100.0) if volume else -80.0)
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if _fullscreen() else DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		2:
			hardware.crt_strength = wrapi(roundi(hardware.crt_strength*10)+direction,0,11)/10.0
			hardware.crt.set_shader_parameter("strength", hardware.crt_strength)
	upgrades.settings = _settings()

func _show_upgrades() -> void:
	if GameManager.current_state != GameManager.GameState.UPGRADE_SCREEN:
		GameManager.change_state(GameManager.GameState.UPGRADE_SCREEN)
	monitor.hide()
	earth.hide()
	upgrades.settings = _settings()
	upgrades.open()

func _close_upgrades() -> void:
	if not exit_upgrades.get_connections().is_empty():
		exit_upgrades.emit()
		return
	upgrades.close()
	monitor.show()
	earth.show()
	# The campaign host would replace the console with its legacy mission picker.
	if not start_in_upgrades:
		GameManager.change_state(GameManager.GameState.MISSION_SELECT)
	page = Page.HOME
	first = 0
	selection = 0
	_refresh()
	if not animating:
		_press(Console.BACK,0.31)

func _select_upgrade() -> void:
	if not animating and not upgrades.search.has_focus():
		_press(randi_range(0,39),0.23)

func _buy_upgrade() -> void:
	if upgrades.graph.drag_button:
		return
	var success := upgrades.purchase()
	audio.play_feedback(ConstructionAudio.Event.CONFIRM if success else ConstructionAudio.Event.REJECT)
	if not animating:
		_press(Console.CONFIRM,0.34)

func _process(delta: float) -> void:
	if deploying or upgrades.visible:
		return
	orbit_time += delta
	earth.frame = floori(orbit_time*6.0) % 96
	if hold_input != null:
		if hold_progress >= 1.0:
			return
		hold_progress = minf(hold_progress+delta/HOLD_SECONDS,1.0)
		monitor.message = "PARTIDA   %03d%%" % roundi(hold_progress*100.0)
		monitor.queue_redraw()
		if hold_progress >= 1.0:
			monitor.message = "SOLTE PARA PREPARAR"
			audio.play_feedback(ConstructionAudio.Event.CONFIRM)

func _cancel_hold() -> void:
	if hold_input == null:
		return
	hold_input = null
	_release_key()
	audio.play_feedback(ConstructionAudio.Event.CANCEL)
	_refresh()

func _release_key() -> void:
	if key_travel and key_travel.is_valid():
		key_travel.kill()
	hardware.pose(Console.CONFIRM,1.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_hold()
		if is_instance_valid(upgrades):
			upgrades.cancel_pointer()

func _input(event: InputEvent) -> void:
	if deploying:
		return
	if upgrades.visible:
		get_viewport().set_input_as_handled()
		if event is InputEventMouse:
			var point := hardware.monitor_uv(event.position) * upgrades.size
			var key := hardware.key_at(event.position) if event is InputEventMouseButton and event.pressed else -1
			upgrades.handle_mouse(event,point,key)
		else:
			upgrades.handle_key(event)
		return
	if hold_input != null:
		if _is_back(event):
			_cancel_hold()
		elif event.is_released() and event.device == hold_input.device and event.is_match(hold_input):
			if hold_progress >= 1.0:
				hold_input = null
				_deploy(campaign[selection])
			else:
				_cancel_hold()
		elif hold_progress < 1.0 and hold_input is InputEventMouseButton and event is InputEventMouseMotion and not _over_confirm(event.position):
			_cancel_hold()
		get_viewport().set_input_as_handled()
		return
	if _is_back(event):
		_act(Console.BACK)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: _step(-1)
			MOUSE_BUTTON_WHEEL_DOWN: _step(1)
			MOUSE_BUTTON_LEFT: _click(event)
			_: return
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_W, KEY_S]:
		_step(-1 if event.physical_keycode == KEY_W else 1)
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		_step(-1 if event.is_action_pressed("ui_up") else 1)
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		var direction := -1 if event.is_action_pressed("ui_left") else 1
		if page == Page.OPTIONS:
			_act(Console.CONFIRM, null, direction)
		else:
			_step(direction)
	elif event.is_action_pressed("ui_accept") or _joypad_pressed(event, JOY_BUTTON_A):
		_act(Console.CONFIRM, event)
	else:
		return
	get_viewport().set_input_as_handled()

func _is_back(event: InputEvent) -> bool:
	return event.is_action_pressed("ui_cancel") or _joypad_pressed(event, JOY_BUTTON_B) or (
		event is InputEventKey and event.pressed and event.keycode == KEY_BACKSPACE
	) or (
		event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT
	)

func _joypad_pressed(event: InputEvent, button: JoyButton) -> bool:
	return event is InputEventJoypadButton and event.pressed and event.button_index == button

func _over_confirm(point: Vector2) -> bool:
	return hardware.key_at(point) == Console.CONFIRM or monitor.row_at(hardware.monitor_uv(point)) == monitor.selected

func _click(event: InputEventMouseButton) -> void:
	var point := event.position
	var key := hardware.key_at(point)
	if key >= Console.BACK:
		_act(key, event)
	elif key >= 0:
		_step(-1 if key%10 < 5 else 1,key)
	else:
		var row := monitor.row_at(hardware.monitor_uv(point))
		if page == Page.EXIT_CONFIRM and row >= 0 and not animating:
			selection = row
			_refresh()
			_act(Console.CONFIRM, event)
		elif row == monitor.selected:
			_act(Console.CONFIRM, event)
		elif row >= 0 and not animating:
			_navigate(first+row,randi_range(0,39))

func _step(direction: int, key := -1) -> void:
	if animating:
		pending_step = direction
		return
	var count := campaign.size() if page == Page.MISSIONS else monitor.rows.size()
	if count:
		_navigate(wrapi(selection+direction,0,count),randi_range(0,39) if key < 0 else key)

func _navigate(target: int, key: int) -> void:
	selection = target
	_refresh()
	_press(key,0.29)

func _press(key: int, duration: float) -> void:
	animating = true
	var tween := create_tween()
	tween.tween_method(func(t: float): hardware.pose(key,t),0.0,0.48,duration*0.48)
	tween.tween_callback(audio.play_feedback.bind(ConstructionAudio.Event.SNAP if key < Console.BACK else ConstructionAudio.Event.INSTALL))
	tween.tween_method(func(t: float): hardware.pose(key,t),0.48,1.0,duration*0.52)
	await tween.finished
	animating = false
	if key < Console.BACK and pending_step:
		var direction := pending_step
		pending_step = 0
		_step(direction)

func _act(key: int, trigger: InputEvent = null, direction := 1) -> void:
	if animating:
		return
	if key == Console.CONFIRM and page == Page.MISSIONS:
		if campaign.is_empty() or not GameManager.is_level_unlocked(campaign[selection].level_number):
			audio.play_feedback(ConstructionAudio.Event.REJECT)
			return
		hold_progress = 0.0
		hold_input = trigger
		key_travel = create_tween()
		key_travel.tween_method(func(t: float): hardware.pose(key,t), 0.0, 0.5, 0.18)
		key_travel.tween_callback(audio.play_feedback.bind(ConstructionAudio.Event.INSTALL))
		return
	monitor.message = "VOLTAR" if key == Console.BACK else "CONFIRMADO"
	monitor.queue_redraw()
	await _press(key,0.43)
	pending_step = 0
	audio.play_feedback(ConstructionAudio.Event.CANCEL if key == Console.BACK else ConstructionAudio.Event.CONFIRM)
	if key == Console.BACK:
		if page != Page.HOME:
			_open(Page.HOME)
		else:
			_open(Page.EXIT_CONFIRM)
	elif page == Page.EXIT_CONFIRM:
		if selection == 0:
			GameManager.request_shutdown()
		else:
			_open(Page.HOME)
	elif page == Page.OPTIONS:
		_option(direction)
	elif selection == 1:
		_show_upgrades()
	elif selection == 0:
		_open(Page.MISSIONS)
	elif selection == 2:
		_open(Page.OPTIONS)
	else:
		_open(Page.EXIT_CONFIRM)

func play_shutdown() -> void:
	deploying = true
	set_process_input(false)
	upgrades.hide()
	monitor.show()
	earth.show()
	monitor.rows = PackedStringArray()
	monitor.question = ""
	monitor.title = ""
	_fit_radar()
	monitor.hint = ""
	monitor.info = ""
	monitor.message = "DESLIGANDO..."
	monitor.queue_redraw()
	var overlay := CanvasLayer.new()
	overlay.layer = 100
	add_child(overlay)
	var fade := ColorRect.new()
	overlay.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0, 0, 0, 0)
	await RenderingServer.frame_post_draw
	var shutdown := create_tween().set_trans(Tween.TRANS_SINE).set_ignore_time_scale(true)
	shutdown.tween_interval(0.65)
	shutdown.tween_method(_set_screen_power_off, 0.0, 1.0, 0.95)
	shutdown.parallel().tween_property($Hardware/GlassLight, "light_energy", 0.0, 0.95)
	shutdown.tween_interval(0.2)
	shutdown.tween_property(fade, "color:a", 1.0, 0.65)
	shutdown.tween_interval(0.2)
	await shutdown.finished
	await RenderingServer.frame_post_draw
	get_tree().quit()

func _set_screen_power_off(amount: float) -> void:
	hardware.crt.set_shader_parameter("power_off", amount)

func _leave_mission() -> void:
	if start_in_upgrades:
		get_tree().change_scene_to_file.call_deferred(scene_file_path)
	else:
		_close_upgrades()

func _deploy(level: LevelConfig) -> void:
	if deploying:
		return
	deploying = true
	# Keep the hand on the key until the monitor has filled the screen.
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if not image or image.is_empty():
		GameManager.start_level.call_deferred(level)
		return
	var overlay := MissionTransition.instantiate() as CanvasLayer
	var frame := overlay.get_node("Frame") as TextureRect
	frame.texture = ImageTexture.create_from_image(image)
	get_tree().root.add_child(overlay)
	var zoom := overlay.get_node("Frame") as MonitorZoom
	zoom.enquadrado.connect(GameManager.start_level.bind(level), CONNECT_ONE_SHOT)
	zoom.iniciar(hardware.camera, hardware.glass, Console.SCREEN_SIZE,
			GameManager.combat_feedback.reduce_flashes)


func _start_next_wave() -> void:
	var current := GameManager.get_selected_level_config()
	if not is_instance_valid(current):
		_close_upgrades()
		_open(Page.MISSIONS)
		return
	if GameManager.is_current_level_complete():
		for level in LevelConfig.get_campaign_levels():
			if level.level_number == current.level_number + 1 and GameManager.is_level_unlocked(level.level_number):
				_deploy(level)
				return
		_close_upgrades()
		_open(Page.MISSIONS)
		return
	_deploy(current)

