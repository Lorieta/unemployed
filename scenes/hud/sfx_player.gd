class_name HudSfx
extends Node

## Tiny procedural sound board for the HUD. Every cue is synthesised once at
## boot into an AudioStreamWAV, so the game needs no audio files and the whole
## layer stays optional: if the audio bus is muted the cues are simply silent.

const RATE := 22050
const VOICES := 6

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next_voice := 0

func _ready() -> void:
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		player.volume_db = -9.0
		add_child(player)
		_players.append(player)
	_streams = {
		"ui": _arpeggio([640.0], 0.055, 0.22),
		"loot": _arpeggio([523.25, 659.25, 783.99], 0.055, 0.30),
		"relic": _arpeggio([392.0, 523.25, 659.25, 880.0], 0.07, 0.34),
		"level": _arpeggio([523.25, 659.25, 783.99, 1046.5], 0.085, 0.34),
		"hit": _thud(96.0, 0.09, 0.26),
		"boss": _arpeggio([196.0, 155.56, 116.54], 0.16, 0.34),
		"death": _arpeggio([174.61, 130.81, 87.31], 0.18, 0.32),
		# Weapon and skill cues
		"swing": _whoosh(0.15, 0.22, 820.0, 240.0),
		"heavy": _thud(70.0, 0.24, 0.36),
		"skill_sword": _arpeggio([392.0, 587.33], 0.055, 0.28),
		"skill_bow": _whoosh(0.13, 0.25, 1500.0, 460.0),
		"skill_staff": _arpeggio([523.25, 783.99, 987.77], 0.06, 0.28),
		"skill_dagger": _whoosh(0.10, 0.23, 1850.0, 680.0),
		"skill_kitsune": _arpeggio([659.25, 880.0, 1174.66], 0.07, 0.28),
		"skill": _arpeggio([440.0, 659.25], 0.06, 0.26),
		# Boss and world event cues
		"boss_roar": _arpeggio([110.0, 92.5, 73.42], 0.17, 0.36),
		"boss_slam": _thud(52.0, 0.36, 0.42),
		"boss_phase": _arpeggio([146.83, 174.61, 130.81, 196.0], 0.11, 0.34),
		"sigil": _arpeggio([440.0, 554.37, 659.25, 880.0], 0.1, 0.32),
		"portal": _whoosh(0.42, 0.28, 240.0, 1400.0),
		"summon": _arpeggio([220.0, 293.66, 349.23], 0.06, 0.26),
		"heal": _arpeggio([392.0, 523.25], 0.09, 0.24),
		"quest": _arpeggio([587.33, 739.99, 880.0], 0.08, 0.30),
		"victory": _arpeggio([523.25, 659.25, 783.99, 1046.5, 1318.51], 0.09, 0.34),
		"buy": _arpeggio([880.0, 1174.66], 0.05, 0.22),
		"deny": _thud(140.0, 0.1, 0.24),
	}

func play(cue: String) -> void:
	var stream: AudioStream = _streams.get(cue)
	if stream == null or _players.is_empty():
		return
	var player := _players[_next_voice % _players.size()]
	_next_voice += 1
	player.stream = stream
	player.play()

func _arpeggio(frequencies: Array, step_seconds: float, volume: float) -> AudioStreamWAV:
	var step_frames := maxi(1, int(RATE * step_seconds))
	var frames := step_frames * frequencies.size()
	var data := PackedByteArray()
	data.resize(frames * 2)
	for note_index in frequencies.size():
		var frequency := float(frequencies[note_index])
		for i in step_frames:
			var frame := note_index * step_frames + i
			var t := float(i) / RATE
			var envelope := minf(1.0, float(i) / (RATE * 0.008))
			envelope *= pow(1.0 - float(i) / float(step_frames), 1.7)
			var sample := sin(TAU * frequency * t)
			sample += sin(TAU * frequency * 2.0 * t) * 0.18
			var value := int(clampf(sample * envelope * volume, -1.0, 1.0) * 32767.0)
			data.encode_s16(frame * 2, value)
	return _make_stream(data, frames)

func _thud(frequency: float, seconds: float, volume: float) -> AudioStreamWAV:
	var frames := maxi(1, int(RATE * seconds))
	var data := PackedByteArray()
	data.resize(frames * 2)
	var phase := 0.0
	for i in frames:
		var t := float(i) / RATE
		phase += TAU * frequency * (1.0 - 0.55 * t / seconds) / RATE
		var envelope := pow(1.0 - float(i) / float(frames), 2.4)
		var sample := sin(phase) + sin(phase * 0.5) * 0.4
		var value := int(clampf(sample * envelope * volume, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, value)
	return _make_stream(data, frames)

func _whoosh(seconds: float, volume: float, freq_from: float, freq_to: float) -> AudioStreamWAV:
	var frames := maxi(1, int(RATE * seconds))
	var data := PackedByteArray()
	data.resize(frames * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(freq_from * 13.0 + freq_to * 7.0)
	var phase := 0.0
	var lp := 0.0
	for i in frames:
		var u := float(i) / float(frames)
		var freq := lerpf(freq_from, freq_to, u * u)
		phase += TAU * freq / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.28)
		var env := sin(u * PI)
		env *= env
		var sample := sin(phase) * 0.45 + lp * 0.8
		var value := int(clampf(sample * env * volume, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, value)
	return _make_stream(data, frames)

func _make_stream(data: PackedByteArray, _frames: int) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	return stream
