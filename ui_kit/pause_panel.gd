extends Control

const OptionsPanel = preload("res://ui_kit/options_panel.gd")

signal resume_requested
signal restart_requested
signal quit_requested
signal options_opened

@export var restart_text := "RESTART"
@export var restart_tooltip := ""

@onready var menu: VBoxContainer = $PanelContainer/MarginContainer/Menu
@onready var options_panel: OptionsPanel = $PanelContainer/MarginContainer/OptionsPanel
@onready var resume_button: Button = $PanelContainer/MarginContainer/Menu/ResumeButton
@onready var restart_button: Button = $PanelContainer/MarginContainer/Menu/RestartButton
@onready var options_button: Button = $PanelContainer/MarginContainer/Menu/OptionsButton
@onready var quit_button: Button = $PanelContainer/MarginContainer/Menu/QuitButton


func _ready() -> void:
	restart_button.text = restart_text
	restart_button.tooltip_text = restart_tooltip
	resume_button.pressed.connect(resume_requested.emit)
	restart_button.pressed.connect(restart_requested.emit)
	quit_button.pressed.connect(quit_requested.emit)
	options_button.pressed.connect(show_options)
	options_panel.back_requested.connect(show_pause_menu)


func show_pause_menu() -> void:
	options_panel.hide()
	menu.show()
	resume_button.grab_focus()


func show_options() -> void:
	menu.hide()
	options_panel.show()
	options_opened.emit()
	options_panel.focus_default()


func is_showing_options() -> bool:
	return options_panel.visible
