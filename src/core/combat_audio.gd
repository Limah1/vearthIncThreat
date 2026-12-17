extends Node
class_name CombatAudio

enum Event { BLASTER, LASER, MINER_PREPARE, MINER_LAUNCH, PLANET_DAMAGE }

const COOLDOWN_MS := [90, 240, 170, 140, 280]

var _turrets := AudioStreamPlayer.new()
var _planet := AudioStreamPlayer.new()
var _playback: AudioStreamPlaybackPolyphonic
var _voices: Array[int] = []
var _last_played: Dictionary[Event, int] = {}
var _cues: Array[AudioStreamWAV] = []


static func play_event(event: Event) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
	var root := GameManager.get_tree().root
	var mixer := root.get_node_or_null("CombatAudio") as CombatAudio
	if not is_instance_valid(mixer):
		mixer = CombatAudio.new()
		mixer.name = "CombatAudio"
		root.add_child(mixer)
	mixer._play(event)


func _ready() -> void:
	_cues = [
		ConstructionAudio.make_cue(Vector2(560.0, 155.0), 0.075, 0.50),
		ConstructionAudio.make_cue(Vector2(690.0, 560.0), 0.36, 0.32),
		ConstructionAudio.make_cue(Vector2(170.0, 315.0), 0.10, 0.72),
		ConstructionAudio.make_cue(Vector2(365.0, 125.0), 0.16, 0.74),
		ConstructionAudio.make_cue(Vector2(145.0, 63.0), 0.36, 0.54),
	]
	var stream := AudioStreamPolyphonic.new()
	stream.polyphony = 3
	_turrets.stream = stream
	add_child(_turrets)
	_turrets.play()
	_playback = _turrets.get_stream_playback() as AudioStreamPlaybackPolyphonic
	_planet.stream = _cues[Event.PLANET_DAMAGE]
	_planet.volume_db = -8.0
	add_child(_planet)


func _play(event: Event) -> void:
	var now := Time.get_ticks_msec()
	if _playback == null or now - _last_played.get(event, -1000) < COOLDOWN_MS[event]:
		return
	if event == Event.PLANET_DAMAGE:
		for voice in _voices:
			if _playback.is_stream_playing(voice):
				_playback.stop_stream(voice)
		_voices.clear()
		_planet.play()
	elif not _planet.playing:
		for index in range(_voices.size() - 1, -1, -1):
			if not _playback.is_stream_playing(_voices[index]):
				_voices.remove_at(index)
		var voice := _playback.play_stream(_cues[event], 0.0, -17.0)
		if voice < 0:
			return
		_voices.append(voice)
	else:
		return
	_last_played[event] = now
