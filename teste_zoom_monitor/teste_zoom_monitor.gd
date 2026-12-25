extends Control

const Console := preload("res://src/ui/terminal/console.gd")
const Monitor := preload("res://src/ui/terminal/monitor.gd")
const Zoom := preload("res://teste_zoom_monitor/zoom_monitor.gd")

## Deixe vazio para repetir o teste com o radar, ou escolha uma cena para abrir.
@export var cena_destino: PackedScene

@onready var zoom: Zoom = $ZoomMonitor
@onready var sala: Node3D = $ZoomMonitor/Visao/Sala
@onready var hardware: Console = sala.get_node("Hardware")
@onready var monitor: Monitor = sala.get_node("Raster/Monitor")
@onready var terra: Sprite2D = sala.get_node("Raster/Earth")
@onready var radar: Control = $Radar

var preparando := false
var tempo := 0.0


func _ready() -> void:
	# A instância usa a sala original sem o controlador de campanha do menu.
	hardware.set_steady(GameManager.combat_feedback.reduce_flashes)
	monitor.title = "MISSÕES  /  TESTE"
	monitor.rows = PackedStringArray(["INICIAR MISSÃO"])
	monitor.hint = "SIMULAÇÃO   /   SETOR 07"
	monitor.info = "[ENTER] OU [ESPAÇO] INICIAR"
	monitor.bank = int(GameManager.lifetime_credits)
	monitor.queue_redraw()
	terra.position = Vector2((Monitor.RADAR_X + monitor.size.x) * 0.5, 257)
	terra.scale = Vector2(2.0, 1.94) * 1.02


func _process(delta: float) -> void:
	if zoom.em_curso or radar.visible:
		return
	tempo += delta
	terra.frame = floori(tempo * 6.0) % 96


func _input(event: InputEvent) -> void:
	if preparando or zoom.em_curso or event.is_echo():
		return
	var tecla: bool = event is InputEventKey and event.pressed and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
	if event.is_action_pressed("ui_cancel") and radar.visible:
		_voltar()
	elif event.is_action_pressed("ui_accept") or tecla:
		_iniciar()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var ponto := zoom.make_canvas_position_local(event.position) * Vector2(zoom.visao.size) / zoom.size
		var visor := Rect2(0, 0, 1, 1).has_point(hardware.monitor_uv(ponto))
		if radar.visible or visor or hardware.key_at(ponto) == Console.CONFIRM:
			_iniciar()


func _iniciar() -> void:
	preparando = true
	if radar.visible:
		_voltar()
		await get_tree().create_timer(0.45).timeout
	# Interrompe o movimento no contato da mão com a tecla.
	var toque := create_tween()
	toque.tween_method(func(t: float): hardware.pose(Console.CONFIRM, t), 0.0, 0.5, 0.18)
	await toque.finished
	preparando = false
	zoom.iniciar(
		hardware.camera, hardware.glass, Console.SCREEN_SIZE,
		GameManager.combat_feedback.reduce_flashes
	)


func _abrir_destino() -> void:
	if cena_destino != null:
		var erro := get_tree().change_scene_to_packed(cena_destino)
		if erro == OK:
			return
		push_warning("Não foi possível abrir a cena de destino. Exibindo o radar de teste.")
	radar.show()


func _voltar() -> void:
	hardware.pose(Console.CONFIRM, 1.0)
	zoom.voltar()
	radar.hide()
