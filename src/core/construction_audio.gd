extends Node
class_name ConstructionAudio

enum Event { SELECT, SNAP, INSTALL, CONFIRM, CANCEL, REJECT }

const MIX_RATE := 22050
const VOICE_LIMIT := 3
const CUE_VOLUME_DB := -12.0
const COOLDOWN_MS := [75, 110, 0, 50, 75, 180]

var _player: AudioStreamPlayer
var _playback: AudioStreamPlaybackPolyphonic
var _cues: Array[AudioStreamWAV] = []
var _last_played_ms: Dictionary[Event, int] = {}

func _ready() -> void:
	_cues = [
		make_cue(Vector2(420.0, 550.0), 0.06, 0.24),
		make_cue(Vector2(960.0, 780.0), 0.055, 0.30),
		make_cue(Vector2(205.0, 114.0), 0.15, 0.52),
		make_cue(Vector2(520.0, 780.0), 0.14, 0.22),
		make_cue(Vector2(420.0, 220.0), 0.10, 0.18),
		make_cue(Vector2(170.0, 135.0), 0.13, 0.67),
	]
	_player = AudioStreamPlayer.new()
	var stream := AudioStreamPolyphonic.new()
	stream.polyphony = VOICE_LIMIT
	_player.stream = stream
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamPlaybackPolyphonic

func play_feedback(event: Event) -> void:
	if not _playback:
		return
	var now := Time.get_ticks_msec()
	var cooldown: int = COOLDOWN_MS[event]
	if _last_played_ms.has(event) and now - _last_played_ms[event] < cooldown:
		return
	if _playback.play_stream(_cues[event], 0.0, CUE_VOLUME_DB) >= 0:
		_last_played_ms[event] = now

static func make_cue(pitch_range: Vector2, duration: float, overtone: float) -> AudioStreamWAV:
	var sample_count := roundi(duration * MIX_RATE)
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	var phase := 0.0
	for index in sample_count:
		var time := float(index) / MIX_RATE
		var progress := time / duration
		var attack := minf(time / 0.003, 1.0)
		var envelope := attack * pow(1.0 - progress, 2.0)
		var pitch := lerpf(pitch_range.x, pitch_range.y, progress)
		phase += TAU * pitch / MIX_RATE
		var sample := lerpf(sin(phase), sin(phase * 2.0), overtone) * envelope
		pcm.encode_s16(index * 2, roundi(sample * 32767.0))

	var cue := AudioStreamWAV.new()
	cue.format = AudioStreamWAV.FORMAT_16_BITS
	cue.mix_rate = MIX_RATE
	cue.data = pcm
	return cue
