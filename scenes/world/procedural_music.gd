class_name ProceduralMusic
extends RefCounted

## A tiny, self-contained generative score engine. Every region owns a distinct
## musical identity (scale, tempo, chord progression, lead motif, instruments
## and percussion) and the engine streams it as a never-repeating performance:
## a step sequencer schedules voices, each voice is a hand-written synthesiser
## (sine, triangle, soft saw, flute, crystal bell, Karplus-Strong pluck, organ,
## choir, horn, theremin, reed, fiddle, mallet and a percussion kit) and a
## cheap feedback comb adds air. No samples, no external files.
##
## `render(frames, rate)` returns interleaved stereo samples ready for an
## `AudioStreamGeneratorPlayback.push_buffer` call. Rendering is deterministic
## per region (the humanisation LCG is seeded from the region id) so the same
## region always opens with the same first bar.

const A4_FREQ := 440.0
const A4_MIDI := 69.0
const MAX_VOICES := 22

## Instrument wave ids used by the voices below.
##  0 sine          1 triangle      2 soft saw       3 warm square
##  4 flute         5 bell          6 Karplus pluck  7 organ
##  8 choir         9 horn (lp saw) 10 kick          11 frame drum
## 12 snare/rim    13 shaker/click 14 tambourine    15 gong
## 16 crystal bell 17 theremin     18 reed (ney)    19 fiddle

const PLANS := {
	"hearthmere": {
		"root": 62, "bpm": 84.0, "scale": [0, 2, 4, 5, 7, 9, 11],
		"chords": [[0, 4, 7], [7, 11, 14], [9, 12, 16], [5, 9, 12]],
		"pad_wave": 7, "pad_octave": -1, "pad_gain": 0.06,
		"arp_wave": 6, "arp_octave": 0, "arp_gain": 0.20,
		"arp_pattern": [0, -1, 1, 2, 3, -1, 2, 1, 0, -1, 1, 2, 3, -1, 4, -1],
		"lead_wave": 4, "lead_octave": 1, "lead_gain": 0.20, "lead_vib": 0.006, "lead_hold": 2.0,
		"lead": [4, -1, 5, 4, 2, -1, 4, -1, 6, -1, 5, 4, 2, 3, 4, -1,
			5, -1, 4, 2, 1, -1, 2, -1, 4, 3, 2, -1, 0, -1, 2, -1],
		"bass_wave": 0, "bass_gain": 0.20,
		"bass_pattern": [0, -1, -1, -1, -1, -1, 1, -1, 0, -1, -1, -1, -1, -1, 1, -1],
		"perc_pattern": "f.......h.......", "perc_gain": 0.40,
		"reverb": 0.34,
	},
	"furrows": {
		"root": 67, "bpm": 108.0, "scale": [0, 2, 4, 5, 7, 9, 11],
		"chords": [[0, 4, 7], [5, 9, 12], [7, 11, 14], [0, 4, 7]],
		"pad_wave": 7, "pad_octave": -1, "pad_gain": 0.05,
		"arp_wave": 6, "arp_octave": 0, "arp_gain": 0.19,
		"arp_pattern": [0, 1, 2, 3, 2, 1, 0, 2, 1, 2, 3, 4, 3, 2, 1, 2],
		"lead_wave": 19, "lead_octave": 1, "lead_gain": 0.15, "lead_vib": 0.007, "lead_hold": 1.5,
		"lead": [4, -1, 4, 2, 4, -1, 5, -1, 6, 5, 4, -1, 2, 4, -1, -1,
			5, -1, 5, 4, 2, -1, 4, -1, 3, 2, 1, 2, 4, -1, -1, -1],
		"bass_wave": 6, "bass_gain": 0.20,
		"bass_pattern": [0, -1, -1, 0, -1, -1, 1, -1, 0, -1, -1, 0, -1, -1, 1, -1],
		"perc_pattern": "f...h.s.f...h.ts", "perc_gain": 0.52,
		"reverb": 0.24,
	},
	"tideglass": {
		"root": 69, "bpm": 74.0, "scale": [0, 2, 3, 5, 7, 9, 10],
		"chords": [[0, 3, 7], [5, 9, 12], [10, 14, 17], [0, 3, 7]],
		"pad_wave": 8, "pad_octave": -1, "pad_gain": 0.075,
		"arp_wave": 5, "arp_octave": 0, "arp_gain": 0.14,
		"arp_pattern": [0, -1, -1, 2, -1, 1, -1, -1, 3, -1, 2, -1, -1, 1, -1, -1],
		"lead_wave": 16, "lead_octave": 1, "lead_gain": 0.13, "lead_vib": 0.004, "lead_hold": 3.0,
		"lead": [4, -1, -1, -1, 3, -1, 2, -1, 5, -1, -1, -1, 4, -1, 2, -1,
			3, -1, 2, -1, 1, -1, -1, -1, 2, -1, 4, -1, 3, -1, -1, -1],
		"bass_wave": 0, "bass_gain": 0.16,
		"bass_pattern": [0, -1, -1, -1, -1, -1, -1, -1, 0, -1, -1, -1, -1, -1, -1, 1],
		"perc_pattern": "h.......h...h...", "perc_gain": 0.32,
		"reverb": 0.46,
	},
	"whisperwood": {
		"root": 64, "bpm": 68.0, "scale": [0, 2, 3, 5, 7, 9, 10],
		"chords": [[0, 3, 7], [8, 12, 15], [5, 9, 12], [3, 7, 10]],
		"pad_wave": 8, "pad_octave": -1, "pad_gain": 0.07,
		"arp_wave": 6, "arp_octave": 0, "arp_gain": 0.17,
		"arp_pattern": [0, -1, 1, 2, -1, 3, -1, 1, 2, -1, 0, 1, -1, 2, -1, -1],
		"lead_wave": 5, "lead_octave": 1, "lead_gain": 0.17, "lead_vib": 0.003, "lead_hold": 2.5,
		"lead": [4, -1, -1, 6, -1, 5, 4, -1, -1, 2, -1, 3, -1, 4, -1, -1,
			7, -1, 6, -1, 5, -1, 4, -1, 2, -1, 3, 4, -1, -1, -1, -1],
		"bass_wave": 0, "bass_gain": 0.15,
		"bass_pattern": [0, -1, -1, -1, -1, -1, -1, -1, 0, -1, -1, -1, -1, -1, -1, -1],
		"perc_pattern": "c.......c...c...", "perc_gain": 0.28,
		"reverb": 0.50,
	},
	"greyspire": {
		"root": 62, "bpm": 90.0, "scale": [0, 2, 3, 5, 7, 8, 10],
		"chords": [[0, 3, 7], [5, 8, 12], [3, 7, 10], [7, 10, 14]],
		"pad_wave": 9, "pad_octave": -1, "pad_gain": 0.085,
		"arp_wave": 6, "arp_octave": 0, "arp_gain": 0.13,
		"arp_pattern": [0, -1, -1, 1, -1, -1, 2, -1, 0, -1, -1, 1, -1, -1, 3, -1],
		"lead_wave": 9, "lead_octave": 1, "lead_gain": 0.18, "lead_vib": 0.004, "lead_hold": 2.5,
		"lead": [4, -1, 4, -1, 3, -1, 2, -1, 4, -1, 5, -1, 4, -1, -1, -1,
			6, -1, 5, -1, 4, -1, 3, -1, 2, -1, 3, -1, 4, -1, -1, -1],
		"bass_wave": 0, "bass_gain": 0.20,
		"bass_pattern": [0, -1, 0, -1, -1, -1, 1, -1, 0, -1, 0, -1, -1, -1, 1, -1],
		"perc_pattern": "k...s...k.k.s.h.", "perc_gain": 0.58,
		"reverb": 0.32,
	},
	"cinder": {
		"root": 60, "bpm": 114.0, "scale": [0, 1, 3, 5, 7, 8, 10],
		"chords": [[0, 3, 7], [1, 5, 8], [0, 3, 7], [8, 12, 15]],
		"pad_wave": 2, "pad_octave": -1, "pad_gain": 0.075,
		"arp_wave": 6, "arp_octave": 0, "arp_gain": 0.15,
		"arp_pattern": [0, 0, 1, 0, 2, 0, 1, 3, 0, 0, 1, 0, 2, 1, 0, 2],
		"lead_wave": 19, "lead_octave": 1, "lead_gain": 0.14, "lead_vib": 0.008, "lead_hold": 1.5,
		"lead": [4, -1, 4, 5, 4, -1, 3, 2, 1, -1, 2, 3, 4, -1, -1, -1,
			5, -1, 5, 6, 5, -1, 4, 3, 2, -1, 3, 2, 1, -1, 0, -1],
		"bass_wave": 2, "bass_gain": 0.20,
		"bass_pattern": [0, 0, -1, 0, 0, -1, 0, -1, 0, 0, -1, 0, 0, -1, 1, -1],
		"perc_pattern": "k.h.k.s.k.h.k.s.", "perc_gain": 0.60,
		"reverb": 0.30,
	},
	"vault": {
		"root": 66, "bpm": 60.0, "scale": [0, 2, 3, 5, 7, 8, 10],
		"chords": [[0, 3, 7], [8, 12, 15], [5, 8, 12], [0, 3, 7]],
		"pad_wave": 7, "pad_octave": -1, "pad_gain": 0.075,
		"arp_wave": 6, "arp_octave": 0, "arp_gain": 0.15,
		"arp_pattern": [0, -1, -1, -1, 2, -1, -1, -1, 1, -1, -1, -1, 2, -1, -1, -1],
		"lead_wave": 8, "lead_octave": 1, "lead_gain": 0.18, "lead_vib": 0.005, "lead_hold": 3.0,
		"lead": [4, -1, -1, -1, -1, -1, 3, -1, 4, -1, -1, -1, 2, -1, -1, -1,
			5, -1, -1, -1, 4, -1, -1, -1, 3, -1, -1, -1, 2, -1, -1, -1],
		"bass_wave": 0, "bass_gain": 0.18,
		"bass_pattern": [0, -1, -1, -1, -1, -1, -1, -1, 0, -1, -1, -1, -1, -1, -1, -1],
		"perc_pattern": "g.......b.......", "perc_gain": 0.42,
		"reverb": 0.55,
	},
	"barrows": {
		"root": 59, "bpm": 64.0, "scale": [0, 2, 3, 5, 7, 8, 11],
		"chords": [[0, 3, 7], [8, 12, 15], [5, 8, 12], [7, 11, 14]],
		"pad_wave": 8, "pad_octave": -1, "pad_gain": 0.08,
		"arp_wave": 6, "arp_octave": 0, "arp_gain": 0.12,
		"arp_pattern": [0, -1, -1, 1, -1, -1, 2, -1, -1, -1, 1, -1, -1, -1, 0, -1],
		"lead_wave": 17, "lead_octave": 1, "lead_gain": 0.16, "lead_vib": 0.012, "lead_hold": 3.0,
		"lead": [4, -1, -1, -1, 6, -1, -1, -1, 5, -1, 4, -1, -1, -1, 3, -1,
			2, -1, -1, -1, 4, -1, -1, -1, 3, -1, 2, -1, 0, -1, -1, -1],
		"bass_wave": 0, "bass_gain": 0.17,
		"bass_pattern": [0, -1, -1, -1, -1, -1, -1, -1, 0, -1, -1, -1, -1, -1, 1, -1],
		"perc_pattern": "g.......b.......", "perc_gain": 0.38,
		"reverb": 0.55,
	},
	"frostspine": {
		"root": 64, "bpm": 72.0, "scale": [0, 2, 4, 6, 7, 9, 11],
		"chords": [[0, 4, 7], [2, 6, 9], [9, 12, 16], [7, 11, 14]],
		"pad_wave": 8, "pad_octave": -1, "pad_gain": 0.075,
		"arp_wave": 16, "arp_octave": 0, "arp_gain": 0.12,
		"arp_pattern": [0, -1, -1, 2, -1, -1, 1, -1, 3, -1, -1, 2, -1, -1, 1, -1],
		"lead_wave": 5, "lead_octave": 1, "lead_gain": 0.18, "lead_vib": 0.003, "lead_hold": 2.5,
		"lead": [4, -1, -1, 5, -1, -1, 6, -1, -1, 5, -1, 4, -1, 2, -1, -1,
			3, -1, 4, -1, 5, -1, -1, -1, 6, -1, 5, -1, 4, -1, -1, -1],
		"bass_wave": 0, "bass_gain": 0.15,
		"bass_pattern": [0, -1, -1, -1, -1, -1, -1, -1, 0, -1, -1, -1, -1, -1, 1, -1],
		"perc_pattern": "h...h...h...h...", "perc_gain": 0.20,
		"reverb": 0.50,
	},
	"sunscar": {
		"root": 62, "bpm": 96.0, "scale": [0, 1, 4, 5, 7, 8, 10],
		"chords": [[0, 4, 7], [1, 5, 8], [5, 9, 12], [10, 14, 17]],
		"pad_wave": 8, "pad_octave": -1, "pad_gain": 0.055,
		"arp_wave": 6, "arp_octave": 0, "arp_gain": 0.18,
		"arp_pattern": [0, -1, 1, 0, 2, -1, 1, 0, 3, -1, 2, 1, 0, -1, 2, -1],
		"lead_wave": 18, "lead_octave": 1, "lead_gain": 0.17, "lead_vib": 0.007, "lead_hold": 2.25,
		"lead": [4, -1, 5, 4, 2, -1, 4, -1, 5, -1, 6, -1, 5, 4, -1, -1,
			3, -1, 4, 3, 2, -1, 1, -1, 2, -1, 4, -1, 3, -1, -1, -1],
		"bass_wave": 6, "bass_gain": 0.17,
		"bass_pattern": [0, -1, -1, 0, -1, -1, 1, -1, 0, -1, -1, 0, -1, -1, 1, -1],
		"perc_pattern": "f..s..h.f..s..h.", "perc_gain": 0.52,
		"reverb": 0.32,
	},
	"skyhold": {
		"root": 69, "bpm": 98.0, "scale": [0, 2, 4, 6, 7, 9, 11],
		"chords": [[0, 4, 7], [9, 12, 16], [5, 9, 12], [7, 11, 14]],
		"pad_wave": 8, "pad_octave": -1, "pad_gain": 0.075,
		"arp_wave": 6, "arp_octave": 0, "arp_gain": 0.17,
		"arp_pattern": [0, 1, 2, 3, 4, 3, 2, 1, 0, 2, 1, 3, 2, 4, 3, 2],
		"lead_wave": 16, "lead_octave": 1, "lead_gain": 0.13, "lead_vib": 0.004, "lead_hold": 2.5,
		"lead": [4, -1, -1, 5, -1, 6, -1, -1, 5, -1, 4, -1, 2, -1, -1, -1,
			3, -1, -1, 4, -1, 5, -1, -1, 4, -1, 3, -1, 2, -1, -1, -1],
		"bass_wave": 0, "bass_gain": 0.17,
		"bass_pattern": [0, -1, -1, -1, -1, -1, 1, -1, 0, -1, -1, -1, -1, -1, 1, -1],
		"perc_pattern": "f...h.s.f...h.hs", "perc_gain": 0.40,
		"reverb": 0.42,
	},
	"crown": {
		"root": 58, "bpm": 76.0, "scale": [0, 1, 3, 5, 6, 8, 10],
		"chords": [[0, 3, 6], [1, 5, 8], [0, 3, 7], [6, 10, 13]],
		"pad_wave": 7, "pad_octave": -1, "pad_gain": 0.085,
		"arp_wave": 6, "arp_octave": 0, "arp_gain": 0.13,
		"arp_pattern": [0, -1, -1, -1, -1, -1, 2, -1, -1, 1, -1, -1, -1, -1, -1, 2],
		"lead_wave": 17, "lead_octave": 1, "lead_gain": 0.16, "lead_vib": 0.016, "lead_hold": 3.5,
		"lead": [4, -1, -1, -1, -1, -1, 5, -1, -1, -1, -1, -1, 3, -1, -1, -1,
			2, -1, -1, -1, 4, -1, -1, -1, -1, -1, 3, -1, 2, -1, -1, -1],
		"bass_wave": 0, "bass_gain": 0.20,
		"bass_pattern": [0, -1, -1, -1, -1, -1, -1, -1, 0, -1, -1, -1, -1, -1, -1, -1],
		"perc_pattern": "g.......k.......", "perc_gain": 0.44,
		"reverb": 0.58,
	},
}

class Voice:
	var kind := 0
	var base_freq := 440.0
	var phase := 0.0
	var vel := 0.5
	var pan := 0.0
	var age := 0.0
	var total := 1.0
	var attack := 0.02
	var decay := 0.3
	var sustain := 0.7
	var release := 0.2
	var inv_attack := 50.0
	var inv_decay := 3.3
	var inv_release := 5.0
	var inv_rate := 0.000045
	var vib_depth := 0.0
	var vib_omega := 0.0
	var lp := 0.0
	var lp_alpha := 0.35
	var rng := 1
	var ks := PackedFloat32Array()
	var ks_idx := 0
	var ks_fb := 0.996

var region_id := ""
var plan: Dictionary = {}
var _root := 60
var _scale: Array = []
var _chords: Array = []
var _rate := 22050.0
var _step_dur := 0.15
var _step := 0
var _step_timer := 0.0
var _rng := 987654321
var _voices: Array[Voice] = []

var _rev_l := PackedFloat32Array()
var _rev_r := PackedFloat32Array()
var _rev_len := 1
var _rev_idx := 0
var _rev_fb := 0.45
var _rev_wet := 0.17
var _rev_rate := 0.0

func _init(region: String = "hearthmere") -> void:
	region_id = region if PLANS.has(region) else "hearthmere"
	plan = PLANS[region_id]
	_root = int(plan["root"])
	_scale = plan["scale"]
	_chords = plan["chords"]
	_step_dur = 60.0 / float(plan["bpm"]) / 4.0
	# Seed the humanisation generator from the region name so every realm has
	# its own stable voice.
	var seed_value := 17
	for i in region_id.length():
		seed_value = (seed_value * 131 + region_id.unicode_at(i)) & 0x7fffffff
	_rng = seed_value if seed_value != 0 else 17

static func midi_freq(midi: float) -> float:
	return A4_FREQ * pow(2.0, (midi - A4_MIDI) / 12.0)

static func plan_ids() -> Array:
	return PLANS.keys()

func _randf() -> float:
	_rng = (_rng * 1103515245 + 12345) & 0x7fffffff
	return float(_rng) / 1073741824.0 - 1.0

func _init_reverb(rate: float) -> void:
	if is_equal_approx(_rev_rate, rate):
		return
	_rev_rate = rate
	_rev_len = maxi(64, int(rate * 0.137))
	_rev_l.resize(_rev_len)
	_rev_r.resize(_rev_len)
	_rev_l.fill(0.0)
	_rev_r.fill(0.0)
	_rev_idx = 0
	var rev := clampf(float(plan.get("reverb", 0.35)), 0.0, 1.0)
	_rev_fb = 0.30 + 0.48 * rev
	_rev_wet = 0.46 * rev

# ---------------------------------------------------------------------------
# Voices
# ---------------------------------------------------------------------------

func _spawn(kind: int, midi: float, vel: float, pan: float, total: float, attack: float, decay: float, sustain: float, release: float, vib_depth: float = 0.0, vib_rate: float = 5.2, ks_fb: float = 0.996, lp_alpha: float = 0.4) -> void:
	if _voices.size() >= MAX_VOICES:
		_voices.remove_at(0)
	var v := Voice.new()
	v.kind = kind
	v.base_freq = midi_freq(midi)
	v.vel = vel
	v.pan = clampf(pan, -1.0, 1.0)
	v.total = maxf(total, 0.06)
	v.attack = clampf(attack, 0.001, v.total * 0.6)
	v.decay = maxf(decay, 0.008)
	v.sustain = clampf(sustain, 0.0, 1.0)
	v.release = clampf(release, 0.004, maxf(0.02, v.total - v.attack))
	v.inv_attack = 1.0 / v.attack
	v.inv_decay = 1.0 / v.decay
	v.inv_release = 1.0 / v.release
	v.vib_depth = vib_depth
	v.vib_omega = TAU * vib_rate
	v.lp_alpha = lp_alpha
	v.ks_fb = ks_fb
	v.rng = (int(midi * 977.0) + kind * 7919 + _step * 104729) & 0x7fffffff
	if v.rng == 0:
		v.rng = 12345
	v.phase = float(v.rng % 1000) / 1000.0
	if kind == 6:
		var n := maxi(2, int(_rate / maxf(v.base_freq, 30.0) - 0.5))
		v.ks.resize(n)
		var prev := 0.0
		for i in n:
			v.rng = (v.rng * 1103515245 + 12345) & 0x7fffffff
			var raw := float(v.rng) / 1073741824.0 - 1.0
			prev = prev * 0.45 + raw * 0.55
			v.ks[i] = prev * 0.85
		v.ks_idx = 0
	_voices.append(v)

func _chord_tone(chord: Array, idx: int) -> int:
	var size := chord.size()
	if size <= 0:
		return 0
	return int(chord[idx % size]) + 12 * (idx / size)

func _schedule_step() -> void:
	var step := _step % 16
	var bar := (_step / 16) % _chords.size()
	var chord: Array = _chords[bar]
	if step == 0:
		_schedule_pad(chord)
	_schedule_bass(chord, step)
	_schedule_arp(chord, step)
	_schedule_lead()
	_schedule_perc(step)
	_step += 1

func _schedule_pad(chord: Array) -> void:
	var wave := int(plan["pad_wave"])
	var gain := float(plan["pad_gain"])
	var oct := int(plan["pad_octave"]) * 12
	var total := _step_dur * 16.0 * 1.06
	var attack := minf(0.9, total * 0.26)
	var release := minf(1.4, total * 0.32)
	var decay := maxf(0.5, total * 0.5)
	var vib := 0.0035 if wave == 8 else 0.0015
	var count := chord.size()
	for i in count:
		var note := _root + int(chord[i]) + oct
		var pan := 0.0
		if count > 1:
			pan = -0.45 + 0.9 * float(i) / float(count - 1)
		_spawn(wave, float(note), gain, pan, total, attack, decay, 0.86, release, vib, 4.6, 0.996, 0.20)

func _schedule_bass(chord: Array, step: int) -> void:
	var pattern: Array = plan["bass_pattern"]
	var val := int(pattern[step % pattern.size()])
	if val < 0:
		return
	var tone := int(chord[0])
	if val == 1 and chord.size() > 2:
		tone = int(chord[2])
	elif val == 2 and chord.size() > 1:
		tone = int(chord[1])
	var midi := float(_root + tone - 12)
	var wave := int(plan["bass_wave"])
	var gain := float(plan["bass_gain"])
	var total := _step_dur * 2.4 + 0.2
	if wave == 6:
		total = _step_dur * 3.2 + 0.3
		_spawn(wave, midi, gain, 0.0, total, 0.004, 0.45, 0.0, 0.25, 0.0, 5.0, 0.9965, 0.18)
	else:
		_spawn(wave, midi, gain, 0.0, total, 0.014, 0.4, 0.62, 0.16, 0.0, 5.0, 0.996, 0.12)

func _schedule_arp(chord: Array, step: int) -> void:
	var pattern: Array = plan["arp_pattern"]
	var idx := int(pattern[step % pattern.size()])
	if idx < 0:
		return
	var wave := int(plan["arp_wave"])
	var gain := float(plan["arp_gain"])
	var oct := int(plan["arp_octave"]) * 12
	var note := _root + _chord_tone(chord, idx) + oct
	var accent := 1.12 if step % 4 == 0 else 1.0
	var humanize := 1.0 + 0.05 * _randf()
	var pan := 0.24 if step % 2 == 0 else -0.24
	var total := _step_dur * 3.6 + 0.35
	if wave == 6:
		total = _step_dur * 4.2 + 0.4
	elif wave == 5 or wave == 16:
		total = maxf(1.4, _step_dur * 6.0)
	_spawn(wave, float(note), gain * accent * humanize, pan, total, 0.004, 0.55, 0.10, 0.30, 0.0, 5.0, 0.9968, 0.55)

func _schedule_lead() -> void:
	var motif: Array = plan["lead"]
	var deg := int(motif[_step % motif.size()])
	if deg < 0:
		return
	var scale: Array = _scale
	var note := _root + int(scale[deg % scale.size()]) + 12 * (deg / scale.size()) + 12 * int(plan["lead_octave"])
	var wave := int(plan["lead_wave"])
	var hold := float(plan["lead_hold"])
	var total := _step_dur * hold + 0.3
	var attack := 0.05
	var sustain := 0.82
	var decay := 0.6
	var release := 0.26
	var vib_rate := 5.3
	match wave:
		5, 16:
			attack = 0.004
			sustain = 0.05
			decay = maxf(0.6, total * 0.7)
			release = minf(0.5, total * 0.4)
		17:
			attack = 0.22
			sustain = 0.9
			decay = 1.0
			vib_rate = 4.3
		8:
			attack = 0.24
			sustain = 0.88
			decay = 0.8
		4, 18:
			attack = 0.07
			sustain = 0.86
			decay = 0.7
		19, 9:
			attack = 0.06
			sustain = 0.84
			decay = 0.65
	var vel := float(plan["lead_gain"]) * (1.0 + 0.04 * _randf())
	_spawn(wave, float(note), vel, 0.06, total, attack, decay, sustain, release, float(plan["lead_vib"]), vib_rate, 0.996, 0.42)

func _schedule_perc(step: int) -> void:
	var pattern := str(plan["perc_pattern"])
	if pattern.is_empty():
		return
	var ch := pattern[step % pattern.length()]
	var gain := float(plan["perc_gain"])
	if gain <= 0.0 or ch == "." or ch == " ":
		return
	var accent := 1.06 if step % 4 == 0 else 0.92
	var vel := gain * accent * (1.0 + 0.06 * _randf())
	match ch:
		"k":
			_spawn(10, 47.0, vel * 0.8, 0.0, 0.5, 0.002, 0.075, 0.0, 0.2)
		"f":
			_spawn(11, 82.0, vel * 0.75, -0.12, 0.45, 0.002, 0.085, 0.0, 0.18)
		"s":
			_spawn(12, 185.0, vel * 0.55, 0.14, 0.26, 0.001, 0.05, 0.0, 0.12)
		"h":
			_spawn(13, 6000.0, vel * 0.32, 0.2, 0.16, 0.001, 0.035, 0.0, 0.08)
		"t":
			_spawn(14, 4000.0, vel * 0.36, -0.25, 0.4, 0.002, 0.1, 0.0, 0.18)
		"b":
			_spawn(5, 74.0, vel * 0.34, -0.2, 2.6, 0.004, 0.85, 0.0, 0.6, 0.0, 5.0, 0.996, 0.5)
		"g":
			_spawn(15, 38.0, vel * 0.5, 0.0, 4.2, 0.01, 1.3, 0.0, 0.9)
		"c":
			_spawn(13, 2200.0, vel * 0.5, -0.15, 0.1, 0.001, 0.022, 0.0, 0.05, 0.0, 5.0, 0.996, 0.3)

# ---------------------------------------------------------------------------
# Rendering
# ---------------------------------------------------------------------------

func render(frames: int, rate: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(frames)
	_rate = rate
	_init_reverb(rate)
	var inv_rate := 1.0 / rate
	var done := 0
	while done < frames:
		while _step_timer <= 0.0:
			_step_timer += _step_dur
			_schedule_step()
		var seg := mini(frames - done, maxi(1, int(_step_timer * rate)))
		_render_voices(out, done, seg, inv_rate)
		_apply_reverb(out, done, seg)
		_step_timer -= float(seg) * inv_rate
		done += seg
	return out

func _render_voices(out: PackedVector2Array, start: int, count: int, inv_rate: float) -> void:
	for vi in range(_voices.size() - 1, -1, -1):
		var v := _voices[vi]
		v.inv_rate = inv_rate
		var kind := v.kind
		var vel := v.vel
		var pan_l := 1.0 - v.pan * 0.5
		var pan_r := 1.0 + v.pan * 0.5
		var age := v.age
		var phase := v.phase
		var base_freq := v.base_freq
		var total := v.total
		var attack := v.attack
		var sustain := v.sustain
		var lp := v.lp
		var lp_alpha := v.lp_alpha
		var rng := v.rng
		var ks := v.ks
		var ks_idx := v.ks_idx
		var ks_len := ks.size()
		var ks_fb := v.ks_fb
		var vib_depth := v.vib_depth
		var vib_omega := v.vib_omega
		var inv_attack := v.inv_attack
		var inv_decay := v.inv_decay
		var inv_release := v.inv_release
		var decay := v.decay
		for j in count:
			if age >= total:
				break
			var env := 1.0
			if age < attack:
				env = age * inv_attack
			else:
				var e := sustain + (1.0 - sustain) * exp(-(age - attack) * inv_decay)
				var rel_t := (total - age) * inv_release
				env = e if rel_t >= 1.0 else e * maxf(rel_t, 0.0)
			var s := 0.0
			if kind >= 10 and kind <= 15:
				rng = (rng * 1103515245 + 12345) & 0x7fffffff
				var noise := float(rng) * 9.313225746e-10 - 1.0
				match kind:
					10:
						var f := 48.0 + 95.0 * exp(-age * 32.0)
						phase += f * inv_rate
						s = sin(TAU * phase) * exp(-age * 13.0) + noise * exp(-age * 170.0) * 0.35
					11:
						var f11 := 72.0 + 55.0 * exp(-age * 18.0)
						phase += f11 * inv_rate
						lp += 0.06 * (noise - lp)
						s = sin(TAU * phase) * exp(-age * 14.0) * 0.9 + lp * exp(-age * 18.0) * 0.5
					12:
						lp += 0.32 * (noise - lp)
						phase += 185.0 * inv_rate
						s = (noise - lp) * exp(-age * 26.0) * 0.72 + sin(TAU * phase) * exp(-age * 42.0) * 0.3
					13:
						lp += 0.24 * (noise - lp)
						s = (noise - lp) * exp(-age * 46.0) * 0.62
					14:
						lp += 0.18 * (noise - lp)
						s = (noise - lp) * exp(-age * 13.0) * (0.55 + 0.45 * sin(TAU * 44.0 * age)) * 0.66
					15:
						phase += base_freq * inv_rate
						if phase >= 1.0:
							phase -= 1.0
						var pg := phase * TAU
						s = (sin(pg) + 0.5 * sin(2.02 * pg) + 0.3 * sin(3.41 * pg) + 0.22 * sin(5.12 * pg) + 0.15 * sin(7.3 * pg)) * 0.42 + noise * exp(-age * 30.0) * 0.2
				if phase >= 1.0:
					phase -= floorf(phase)
			else:
				if kind != 6:
					var eff := base_freq
					if vib_depth > 0.0:
						eff *= 1.0 + vib_depth * sin(vib_omega * age)
					phase += eff * inv_rate
					if phase >= 1.0:
						phase -= 1.0
				var p := phase * TAU
				match kind:
					0:
						s = sin(p)
					1:
						s = 4.0 * absf(phase - 0.5) - 1.0
					2:
						s = (sin(p) + 0.5 * sin(2.0 * p) + 0.33 * sin(3.0 * p) + 0.25 * sin(4.0 * p) + 0.2 * sin(5.0 * p)) * 0.46
					3:
						s = (sin(p) + sin(3.0 * p) / 3.0 + sin(5.0 * p) / 5.0) * 0.8
					4:
						rng = (rng * 1103515245 + 12345) & 0x7fffffff
						var n4 := float(rng) * 9.313225746e-10 - 1.0
						s = (sin(p) + 0.16 * sin(2.0 * p)) * 0.85 + n4 * 0.05
					5:
						s = (sin(p) + 0.42 * sin(2.76 * p) * exp(-age * 3.0) + 0.2 * sin(5.4 * p) * exp(-age * 6.0)) * 0.78
					6:
						var cur := ks[ks_idx]
						var nxt := ks[(ks_idx + 1) % ks_len]
						ks[ks_idx] = (cur + nxt) * 0.5 * ks_fb
						ks_idx = (ks_idx + 1) % ks_len
						lp += 0.5 * (cur - lp)
						s = lp * 1.45
					7:
						s = (sin(p) + 0.5 * sin(2.0 * p) + 0.32 * sin(3.0 * p) + 0.12 * sin(4.0 * p)) * 0.5
					8:
						rng = (rng * 1103515245 + 12345) & 0x7fffffff
						var n8 := float(rng) * 9.313225746e-10 - 1.0
						s = (sin(p) + 0.32 * sin(2.0 * p) + 0.1 * sin(3.0 * p)) * 0.8 + n8 * 0.022
					9:
						var raw9 := (sin(p) + 0.5 * sin(2.0 * p) + 0.33 * sin(3.0 * p) + 0.25 * sin(4.0 * p) + 0.2 * sin(5.0 * p) + 0.16 * sin(6.0 * p)) * 0.42
						lp += lp_alpha * (raw9 - lp)
						s = lp
					16:
						s = (sin(p) + 0.28 * sin(3.01 * p) * exp(-age * 4.0) + 0.12 * sin(6.2 * p) * exp(-age * 9.0)) * (0.85 + 0.15 * sin(TAU * 7.3 * age)) * 0.8
					17:
						s = (sin(p) + 0.16 * sin(2.0 * p)) * (0.88 + 0.12 * sin(TAU * 5.1 * age)) * 0.86
					18:
						rng = (rng * 1103515245 + 12345) & 0x7fffffff
						var n18 := float(rng) * 9.313225746e-10 - 1.0
						var tri := 4.0 * absf(phase - 0.5) - 1.0
						s = (tri * 0.72 + 0.22 * sin(2.0 * p)) + n18 * 0.07
					19:
						var raw19 := (sin(p) + 0.6 * sin(2.0 * p) + 0.4 * sin(3.0 * p) + 0.3 * sin(4.0 * p) + 0.2 * sin(5.0 * p) + 0.15 * sin(6.0 * p)) * 0.36
						lp += lp_alpha * (raw19 - lp)
						s = lp
					_:
						s = sin(p)
			var sample := s * env * vel
			var oi := start + j
			var prev := out[oi]
			out[oi] = Vector2(prev.x + sample * pan_l, prev.y + sample * pan_r)
			age += inv_rate
		v.age = age
		v.phase = phase
		v.lp = lp
		v.rng = rng
		if kind == 6:
			v.ks = ks
			v.ks_idx = ks_idx
		if age >= total:
			_voices.remove_at(vi)

func _apply_reverb(out: PackedVector2Array, start: int, count: int) -> void:
	var fb := _rev_fb
	var wet := _rev_wet
	var idx := _rev_idx
	var length := _rev_len
	var buf_l := _rev_l
	var buf_r := _rev_r
	for j in count:
		var oi := start + j
		var frame := out[oi]
		var dl := buf_l[idx]
		var dr := buf_r[idx]
		# Soften the echo tail so repeats stay warm rather than metallic.
		var sl := frame.x + (dl * 0.78 + dr * 0.22) * fb
		var sr := frame.y + (dr * 0.78 + dl * 0.22) * fb
		buf_l[idx] = sl
		buf_r[idx] = sr
		idx += 1
		if idx >= length:
			idx = 0
		var l := frame.x + dl * wet
		var r := frame.y + dr * wet
		out[oi] = Vector2(clampf(l, -0.96, 0.96), clampf(r, -0.96, 0.96))
	_rev_idx = idx
	_rev_l = buf_l
	_rev_r = buf_r
