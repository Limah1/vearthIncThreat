@tool
extends PanelContainer
class_name UpgradeSlotUI

@export var upgrade_data: UpgradeData:
	set(value):
		upgrade_data = value
		if Engine.is_editor_hint():
			_update_editor_icon()

@onready var icon_button: Button = $IconButton
@onready var placeholder_rect: ColorRect = get_node_or_null("IconButton/PlaceholderRect")
@onready var icon_rect: TextureRect = $IconRect

var _scale_tween: Tween

func _ready() -> void:
	if Engine.is_editor_hint():
		_update_editor_icon()
		return
		
	icon_button.self_modulate = Color.TRANSPARENT
	icon_button.focus_entered.connect(_on_keyboard_focus, CONNECT_DEFERRED)
	icon_button.focus_exited.connect(_on_mouse_exited)
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		
	# Connect local button signals
	if not icon_button.pressed.is_connected(_on_buy_pressed):
		icon_button.pressed.connect(_on_buy_pressed)
		
	# Connect mouse entered/exited for floating tooltip
	if not icon_button.mouse_entered.is_connected(_on_mouse_entered):
		icon_button.mouse_entered.connect(_on_mouse_entered)
	if not icon_button.mouse_exited.is_connected(_on_mouse_exited):
		icon_button.mouse_exited.connect(_on_mouse_exited)
		
	if upgrade_data:
		setup(upgrade_data)

func _update_icon_node(rect: TextureRect, placeholder: ColorRect) -> void:
	if placeholder:
		placeholder.hide()
	rect.visible = upgrade_data != null
	if not upgrade_data:
		rect.texture = null
		return
	match upgrade_data.upgrade_id:
		"DA_UnlockLaserTurret_T0":
			rect.texture = preload("res://src/assets/UI/PreparationIcons/ruby_laser.svg")
		"DA_UnlockTurretMiner_T0":
			rect.texture = preload("res://src/assets/UI/PreparationIcons/amber_mine.svg")
		"DA_TurretAmmount_T0":
			rect.texture = preload("res://src/assets/UI/PreparationIcons/pulse_pair.svg")
		"DA_RotBarrier_T0":
			rect.texture = preload("res://src/ui/orbital/orbit.svg")
		"DA_AllyShipsQtd_T0":
			rect.texture = preload("res://src/ui/orbital/ship.svg")
		"DA_BarrierQTD_T0":
			rect.texture = preload("res://src/ui/orbital/bastion.svg")
		_:
			rect.texture = upgrade_data.icon if upgrade_data.icon else preload("res://src/ui/orbital/upgrades.svg")


func _update_editor_icon() -> void:
	# Safely access nodes in the editor before _ready is called
	var rect = get_node_or_null("IconRect") as TextureRect
	var placeholder = get_node_or_null("IconButton/PlaceholderRect") as ColorRect
	if rect:
		_update_icon_node(rect, placeholder)

func setup(data: UpgradeData) -> void:
	upgrade_data = data
	_refresh_ui()

func _refresh_ui() -> void:
	if not upgrade_data:
		return
		
	_update_icon_node(icon_rect, placeholder_rect)
		
	var upgrade_mgr = get_node("/root/UpgradeManager")
	var current_lvl: int = upgrade_mgr.get_upgrade_level(upgrade_data.upgrade_id)
	
	icon_button.accessibility_name = upgrade_data.upgrade_name
	
	# Center and size IconRect to be 25% smaller than the button
	icon_rect.custom_minimum_size = custom_minimum_size * 0.75
	icon_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_rect.scale = Vector2.ONE
	
	var maxed := current_lvl >= upgrade_data.max_level
	var cost := upgrade_data.get_cost(current_lvl)
	var affordable: bool = get_node("/root/GameManager").lifetime_credits >= cost
	icon_button.disabled = maxed or not upgrade_mgr.can_unlock_upgrade(upgrade_data) or not affordable
	icon_rect.modulate = Color("9eb4cf") if icon_button.disabled and not maxed else Color.WHITE
	if maxed:
		icon_rect.modulate = Color("ffd54a")
	elif not affordable:
		icon_rect.modulate = Color("ffd9aa")

func _on_buy_pressed() -> void:
	var upgrade_mgr = get_node("/root/UpgradeManager")
	var current_lvl: int = upgrade_mgr.get_upgrade_level(upgrade_data.upgrade_id)
	if current_lvl >= upgrade_data.max_level:
		return # Already purchased
		
	if upgrade_mgr.purchase_upgrade(upgrade_data):
		_refresh_ui()
		play_bounce_animation()
		_show_tooltip()

func _get_value_change(previous_level: int) -> String:
	if is_zero_approx(upgrade_data.value_increment) or upgrade_data.category.begins_with("Unlock"):
		return ""
	return "%s to %s" % [
		_format_rank_value(previous_level),
		_format_rank_value(previous_level + 1),
	]

func _format_rank_value(level: int) -> String:
	match upgrade_data.category:
		"ClickDamage":
			return "×%s" % String.num(upgrade_data.calculate_multiplier(level), 2)
		"AutoClickRate", "TurretAttackSpeed", "TurretRange", "DebrisDamage", "SatelliteSpeed", "SatelliteProjectileSpeed", "SatelliteDamage":
			return "+%s%%" % String.num((upgrade_data.calculate_multiplier(level) - 1.0) * 100.0, 2)
		"GridExpansion":
			return "+%s%%" % String.num(upgrade_data.value_increment * level * 100.0, 2)
		"LaserCooldownReduction":
			return "−%ss" % String.num(upgrade_data.value_increment * level, 2)
		_:
			return "+%s" % String.num(upgrade_data.value_increment * level, 2)

func _on_keyboard_focus() -> void:
	if icon_button.has_focus() and not icon_button.is_hovered():
		_on_mouse_entered()

func _animate_scale(target: float) -> void:
	if _scale_tween and _scale_tween.is_valid():
		_scale_tween.kill()
	pivot_offset = size / 2.0
	_scale_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_scale_tween.tween_property(self, "scale", Vector2.ONE * target, 0.2)

func _on_mouse_entered() -> void:
	if Engine.is_editor_hint():
		return
		
		
	_animate_scale(1.05)
	_show_tooltip()

func _show_tooltip() -> void:
	var skill_tree := _find_tree_control()
	if skill_tree and upgrade_data:
		var level: int = get_node("/root/UpgradeManager").get_upgrade_level(upgrade_data.upgrade_id)
		skill_tree.show_tooltip(upgrade_data, global_position, _get_value_change(level) if level < upgrade_data.max_level else "")

func _on_mouse_exited() -> void:
	if Engine.is_editor_hint():
		return
		
	_animate_scale(1.0)
	
	var skill_tree := _find_tree_control()
	if skill_tree and skill_tree.has_method("hide_tooltip"):
		skill_tree.hide_tooltip()

func _find_tree_control() -> Node:
	var parent := get_parent()
	while parent and not parent.has_method("show_tooltip"):
		parent = parent.get_parent()
	return parent

func play_bounce_animation() -> void:
	if Engine.is_editor_hint():
		return
	_animate_scale(1.08)
	_scale_tween.tween_property(self, "scale", Vector2.ONE, 0.2)
