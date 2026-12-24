class_name TerminalRoster
extends Node

## A single record follows the campaign between the terminal and missions.
signal changed

const FILE := "user://terminal_sala.cfg"
const ROWS := 6
const TONES := [
	Color("683e31"), Color("814d38"), Color("9e6043"), Color("b97a54"),
	Color("cc9169"), Color("dba47f"), Color("e8b997"), Color("f1c9ac")
]

var tag := ""
var tone := -1
var failed := PackedStringArray()
var _rng := RandomNumberGenerator.new()

static func current() -> TerminalRoster:
	var record := GameManager.get_node_or_null("TrainingRoster") as TerminalRoster
	if record == null:
		record = TerminalRoster.new()
		record.name = "TrainingRoster"
		GameManager.add_child(record)
	return record

func _is_campaign() -> bool:
	var level := GameManager.get_selected_level_config()
	return (DisplayServer.get_name() != "headless"
		and GameManager.progress_save_path == GameManager.SAVE_PATH
		and is_instance_valid(level) and not level.is_playtest)

func _ready() -> void:
	_rng.randomize()
	GameManager.state_changed.connect(_on_state_changed)
	if not _is_campaign():
		_assign_operator()
		return
	var data := ConfigFile.new()
	var error := data.load(FILE)
	if error == OK:
		tag = data.get_value("operator", "tag", "")
		tone = data.get_value("operator", "tone", -1)
		failed = data.get_value("board", "failed", PackedStringArray())
	elif error != ERR_FILE_NOT_FOUND:
		push_warning("Não foi possível ler o registro da sala.")
	if tag.is_empty() or tone < 0 or tone >= TONES.size():
		_assign_operator()

func _on_state_changed(state: int) -> void:
	if state != GameManager.GameState.END_SESSION or GameManager.is_current_level_complete() or not _is_campaign():
		return
	failed.insert(0, tag)
	if failed.size() > ROWS:
		failed.resize(ROWS)
	_assign_operator()
	changed.emit()

func _assign_operator() -> void:
	while tag.is_empty() or tag in failed:
		tag = "K-%03d" % _rng.randi_range(1, 999)
	var previous := tone
	while tone == previous:
		tone = _rng.randi_range(0, TONES.size() - 1)
	if not _is_campaign():
		return
	var data := ConfigFile.new()
	data.set_value("operator", "tag", tag)
	data.set_value("operator", "tone", tone)
	data.set_value("board", "failed", failed)
	if data.save(FILE) != OK:
		push_warning("Não foi possível salvar o registro da sala.")
