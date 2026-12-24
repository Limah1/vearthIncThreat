extends Control
class_name PreparationFooter

@onready var status_label: Label = $Panel/Margin/VBox/StatusLabel
@onready var turret_button: Button = $Panel/Margin/VBox/Controls/TurretButton
@onready var laser_button: Button = $Panel/Margin/VBox/Controls/LaserButton
@onready var miner_button: Button = $Panel/Margin/VBox/Controls/MinerButton
@onready var reset_button: Button = $Panel/Margin/VBox/Controls/ResetButton
@onready var start_button: Button = $Panel/Margin/VBox/Controls/StartButton
@onready var panel: PanelContainer = $Panel
@onready var drawer_toggle_button: Button = $DrawerToggleButton

var controller: PreparationController = null
var drawer_collapsed: bool = false
var drawer_tween: Tween
const DRAWER_COLLAPSE_OFFSET: float = 150.0
const HoldToConfirm := preload("res://ui_kit/hold_to_confirm.gd")

func _ready() -> void:
	preload("res://src/ui/terminal/vearth_theme.gd").apply(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	turret_button.pressed.connect(_on_turret_pressed)
	laser_button.pressed.connect(_on_laser_pressed)
	miner_button.pressed.connect(_on_miner_pressed)
	reset_button.pressed.connect(_on_reset_pressed)
	start_button.tooltip_text = "Segure por 1,5 s para iniciar a onda. Solte para cancelar."
	HoldToConfirm.new(start_button).confirmed.connect(_start_wave)
	drawer_toggle_button.pressed.connect(_on_drawer_toggle_pressed)
	call_deferred("_find_controller")

func _find_controller() -> void:
	controller = get_tree().get_first_node_in_group("preparation_controller") as PreparationController
	_refresh_controls()

func set_controller(new_controller: Node) -> void:
	controller = new_controller as PreparationController
	_refresh_controls()

func set_status(message: String) -> void:
	if status_label:
		status_label.text = message
	_refresh_controls()

func _process(_delta: float) -> void:
	if not visible:
		return
	if not is_instance_valid(controller):
		_find_controller()
	_refresh_controls()

func _refresh_controls() -> void:
	if not turret_button or not start_button:
		return
	if not is_instance_valid(controller):
		turret_button.text = "CANHÃO  ×04"
		laser_button.text = "LASER  BLOQUEADO"
		miner_button.text = "GRANADA  BLOQUEADA"
		turret_button.disabled = true
		laser_button.disabled = true
		miner_button.disabled = true
		start_button.disabled = true
		return
	var has_barrier: bool = controller.get_barrier_count() > 0
	var selecting := controller.placement_mode != PreparationController.PlacementMode.NONE
	var kind := controller.selected_turret_type
	turret_button.theme_type_variation = &"Selected" if selecting and kind == PreparationController.TurretType.DEFENSE_BLASTER else &""
	laser_button.theme_type_variation = &"Selected" if selecting and kind == PreparationController.TurretType.LASER_TURRET else &""
	miner_button.theme_type_variation = &"Selected" if selecting and kind == PreparationController.TurretType.TURRET_MINER else &""
	var defense_unlocked: bool = controller.is_defense_blaster_unlocked()
	var laser_unlocked: bool = controller.is_laser_turret_unlocked()
	var miner_unlocked: bool = controller.is_turret_miner_unlocked()
	turret_button.text = "CANHÃO  ×%02d" % controller.get_available_turrets() if defense_unlocked else "CANHÃO  BLOQUEADO"
	laser_button.text = "LASER  ×%02d" % controller.get_available_laser_turrets() if laser_unlocked else "LASER  BLOQUEADO"
	miner_button.text = "GRANADA  ×%02d" % controller.get_available_turret_miners() if miner_unlocked else "GRANADA  BLOQUEADA"
	turret_button.disabled = not defense_unlocked or controller.get_available_turrets() <= 0 or not has_barrier
	laser_button.disabled = not laser_unlocked or controller.get_available_laser_turrets() <= 0 or not has_barrier
	miner_button.disabled = not miner_unlocked or controller.get_available_turret_miners() <= 0 or not has_barrier
	start_button.disabled = not controller.can_start_wave()

func _on_turret_pressed() -> void:
	if is_instance_valid(controller):
		controller.begin_turret_placement()

func _on_laser_pressed() -> void:
	if is_instance_valid(controller):
		controller.begin_laser_turret_placement()

func _on_miner_pressed() -> void:
	if is_instance_valid(controller):
		controller.begin_turret_miner_placement()

func _on_reset_pressed() -> void:
	if is_instance_valid(controller):
		controller.reset_layout()

func _start_wave() -> void:
	if is_instance_valid(controller) and controller.can_start_wave():
		controller.start_wave()

func _on_drawer_toggle_pressed() -> void:
	drawer_collapsed = not drawer_collapsed
	if is_instance_valid(drawer_tween) and drawer_tween.is_running():
		drawer_tween.kill()
	var target_offset := DRAWER_COLLAPSE_OFFSET if drawer_collapsed else 0.0
	drawer_tween = create_tween()
	drawer_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	drawer_tween.set_trans(Tween.TRANS_CUBIC)
	drawer_tween.set_ease(Tween.EASE_IN_OUT)
	drawer_tween.set_parallel(true)
	drawer_tween.tween_property(panel, "offset_top", -164.0 + target_offset, 0.28)
	drawer_tween.tween_property(panel, "offset_bottom", -30.0 + target_offset, 0.28)
	drawer_tween.tween_property(drawer_toggle_button, "offset_top", -194.0 + target_offset, 0.28)
	drawer_tween.tween_property(drawer_toggle_button, "offset_bottom", -164.0 + target_offset, 0.28)
	drawer_tween.set_parallel(false)
	drawer_tween.tween_property(drawer_toggle_button, "rotation_degrees", 180.0 if drawer_collapsed else 0.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	drawer_toggle_button.text = "⌃" if drawer_collapsed else "⌄"
	drawer_toggle_button.tooltip_text = "Abrir gaveta de preparação" if drawer_collapsed else "Recolher gaveta de preparação"
