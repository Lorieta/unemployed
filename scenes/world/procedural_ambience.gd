class_name ProceduralAmbience
extends RefCounted

## Procedural soundscape for a single region. A banker of filtered-noise
## layers (wind, leaves, rain, surf, stream, insect shimmer, fire hiss, void
## drone) is blended with scheduled one-shot voices (songbirds, gulls, crows,
## ravens, hawks, owls, frogs, wolves, moon-whales, drips, bubbles, wind
## chimes, thunder and ember crackles). Every region owns a distinct mix and
## its own species list, and the mix reacts live to the WeatherDirector
## (cloud, rain, wind) and to dungeon/indoor ducking.
##
## `render(frames, rate)` returns stereo samples like ProceduralMusic, so the
## AudioDirector can stream it through an `AudioStreamGeneratorPlayback`.

const PLANS := {
	"hearthmere": {
		"wind": 0.50, "leaves": 0.32, "rain_gain": 1.0, "birds": 0.52, "bird_kind": 10,
		"water": 0.24, "water_kind": "stream", "insects": 0.16, "wildlife": 0.06, "wildlife_kind": 23,
		"chimes": 0.05, "fire": 0.0, "void": 0.0, "thunder": 0.0,
	},
	"furrows": {
		"wind": 0.62, "leaves": 0.58, "rain_gain": 1.0, "birds": 0.36, "bird_kind": 10,
		"water": 0.0, "water_kind": "none", "insects": 0.28, "wildlife": 0.04, "wildlife_kind": 24,
		"chimes": 0.10, "fire": 0.0, "void": 0.0, "thunder": 0.0,
	},
	"tideglass": {
		"wind": 0.70, "leaves": 0.04, "rain_gain": 1.1, "birds": 0.50, "bird_kind": 11,
		"water": 0.86, "water_kind": "waves", "insects": 0.0, "wildlife": 0.06, "wildlife_kind": 22,
		"chimes": 0.07, "fire": 0.0, "void": 0.0, "thunder": 0.5,
	},
	"whisperwood": {
		"wind": 0.30, "leaves": 0.34, "rain_gain": 0.9, "birds": 0.46, "bird_kind": 10,
		"water": 0.16, "water_kind": "stream", "insects": 0.22, "wildlife": 0.10, "wildlife_kind": 23,
		"chimes": 0.05, "fire": 0.0, "void": 0.04, "thunder": 0.0,
	},
	"greyspire": {
		"wind": 0.78, "leaves": 0.10, "rain_gain": 1.0, "birds": 0.24, "bird_kind": 12,
		"water": 0.0, "water_kind": "none", "insects": 0.0, "wildlife": 0.04, "wildlife_kind": 21,
		"chimes": 0.06, "fire": 0.0, "void": 0.0, "thunder": 0.25,
	},
	"cinder": {
		"wind": 0.48, "leaves": 0.0, "rain_gain": 0.7, "birds": 0.0, "bird_kind": -1,
		"water": 0.0, "water_kind": "none", "insects": 0.0, "wildlife": 0.0, "wildlife_kind": 0,
		"chimes": 0.0, "fire": 0.60, "void": 0.16, "thunder": 0.35,
	},
	"vault": {
		"wind": 0.34, "leaves": 0.04, "rain_gain": 0.8, "birds": 0.12, "bird_kind": 14,
		"water": 0.44, "water_kind": "drip", "insects": 0.0, "wildlife": 0.08, "wildlife_kind": 22,
		"chimes": 0.07, "fire": 0.0, "void": 0.30, "thunder": 0.0,
	},
	"barrows": {
		"wind": 0.74, "leaves": 0.12, "rain_gain": 1.0, "birds": 0.26, "bird_kind": 14,
		"water": 0.06, "water_kind": "drip", "insects": 0.0, "wildlife": 0.10, "wildlife_kind": 23,
		"chimes": 0.03, "fire": 0.0, "void": 0.26, "thunder": 0.25,
	},
	"frostspine": {
		"wind": 0.84, "leaves": 0.0, "rain_gain": 0.9, "birds": 0.12, "bird_kind": 13,
		"water": 0.12, "water_kind": "stream", "insects": 0.0, "wildlife": 0.07, "wildlife_kind": 21,
		"chimes": 0.24, "fire": 0.0, "void": 0.04, "thunder": 0.0,
	},
	"sunscar": {
		"wind": 0.58, "leaves": 0.06, "rain_gain": 0.8, "birds": 0.16, "bird_kind": 13,
		"water": 0.26, "water_kind": "stream", "insects": 0.10, "wildlife": 0.03, "wildlife_kind": 24,
		"chimes": 0.05, "fire": 0.04, "void": 0.0, "thunder": 0.10,
	},
	"skyhold": {
		"wind": 0.88, "leaves": 0.0, "rain_gain": 1.0, "birds": 0.26, "bird_kind": 13,
		"water": 0.0, "water_kind": "none", "insects": 0.0, "wildlife": 0.05, "wildlife_kind": 25,
		"chimes": 0.32, "fire": 0.0, "void": 0.10, "thunder": 0.8,
	},
	"crown": {
		"wind": 0.44, "leaves": 0.0, "rain_gain": 0.9, "birds": 0.10, "bird_kind": 14,
		"water": 0.0, "water_kind": "none", "insects": 0.0, "wildlife": 0.08, "wildlife_kind": 25,
		"chimes": 0.11, "fire": 0.0, "void": 0.74, "thunder": 0.5,
	},
}

const CHIME_NOTES := [523.25, 587.33, 659.25, 783.99, 880.0, 1046.5, 1174.66, 1318.51]

class Sound:
	var kind := 0
	var age := 0.0
	var total := 0.4
	var next_at := 0.0
	var notes_left := 1
	var note_age := 0.0
	var note_dur := 0.08
	var note_gap := 0.05
	var phase := 0.0
	var freq := 440.0
	var freq_end := 440.0
	var seed_freq := 2200.0
	var pan := 0.0
	var gain := 0.12
	var rng := 12345
	var lp := 0.0
	var lp2 := 0.0

var region_id := ""
var plan: Dictionary = {}
var _rate := 16000.0
var _rng := 246353421
var _time := 0.0

var target_cloud := 0.12
var target_rain := 0.0
var target_wind := 0.34
var target_indoor := 0.0
var _cloud := 0.12
var _rain := 0.0
var _wind := 0.34
var _indoor := 0.0

var _wind_lp_l := 0.0
var _wind_lp_r := 0.0
var _wind_bp_l := 0.0
var _wind_bp_r := 0.0
var _rain_lp_l := 0.0
var _rain_lp_r := 0.0
var _leaf_l := 0.0
var _leaf_r := 0.0
var _water_lp_l := 0.0
var _water_lp_r := 0.0
var _water_hp_l := 0.0
var _water_hp_r := 0.0
var _void_lp_l := 0.0
var _void_lp_r := 0.0
var _fire_lp := 0.0

var _bird_timer := 1.2
var _wild_timer := 8.0
var _water_timer := 0.8
var _chime_timer := 1.8
var _crackle_timer := 0.08
var _thunder_timer := 14.0
var _sounds: Array[Sound] = []

func _init(region: String = "hearthmere") -> void:
	region_id = region if PLANS.has(region) else "hearthmere"
	plan = PLANS[region_id]
	var seed_value := 41
	for i in region_id.length():
		seed_value = (seed_value * 137 + region_id.unicode_at(i)) & 0x7fffffff
	_rng = seed_value if seed_value != 0 else 41
	_bird_timer = 0.8 + _rnd() * 1.6
	_wild_timer = 6.0 + _rnd() * 8.0

static func plan_ids() -> Array:
	return PLANS.keys()

func set_weather(cloud: float, rain: float, wind: float) -> void:
	target_cloud = clampf(cloud, 0.0, 1.0)
	target_rain = clampf(rain, 0.0, 1.0)
	target_wind = clampf(wind, 0.0, 1.0)

func set_indoor(inside: bool) -> void:
	target_indoor = 1.0 if inside else 0.0

func _rnd() -> float:
	_rng = (_rng * 1103515245 + 12345) & 0x7fffffff
	return float(_rng) / 2147483648.0

func _rand_range(lo: float, hi: float) -> float:
	return lo + (hi - lo) * _rnd()

func _spawn(kind: int, gain: float, pan: float, total: float, notes_left: int) -> Sound:
	if _sounds.size() >= 16:
		_sounds.remove_at(0)
	var s := Sound.new()
	s.kind = kind
	s.gain = gain
	s.pan = clampf(pan, -1.0, 1.0)
	s.total = total
	s.notes_left = notes_left
	s.next_at = 0.0
	s.age = 0.0
	s.note_age = 0.0
	s.note_dur = 0.0
	s.rng = (int(_rnd() * 2147483000.0) + kind * 9973) & 0x7fffffff
	if s.rng == 0:
		s.rng = 7919
	_sounds.append(s)
	return s

# ---------------------------------------------------------------------------
# Event scheduling
# ---------------------------------------------------------------------------

func _schedule(dt: float) -> void:
	var calm := clampf(1.0 - _rain * 1.15, 0.0, 1.0)
	var outdoor := 1.0 - _indoor * 0.85

	# Birds
	var bird_rate := float(plan["birds"]) * calm * outdoor
	if bird_rate > 0.015 and int(plan["bird_kind"]) > 0:
		_bird_timer -= dt
		if _bird_timer <= 0.0:
			_bird_timer = _rand_range(1.5, 4.8) / bird_rate
			_spawn_bird(int(plan["bird_kind"]), outdoor)

	# Distant wildlife
	var wild_rate := float(plan["wildlife"]) * (1.0 - _rain * 0.5) * (0.35 + 0.65 * outdoor)
	if wild_rate > 0.005 and int(plan["wildlife_kind"]) > 0:
		_wild_timer -= dt
		if _wild_timer <= 0.0:
			_wild_timer = _rand_range(9.0, 24.0) / maxf(wild_rate * 10.0, 0.05)
			_spawn_wildlife(int(plan["wildlife_kind"]), outdoor)

	# Water one-shots (drips, bubbles)
	var water_base := float(plan["water"]) * (1.0 - _indoor * 0.7)
	if water_base > 0.02:
		_water_timer -= dt
		if _water_timer <= 0.0:
			var wkind := str(plan["water_kind"])
			if wkind == "drip":
				_water_timer = _rand_range(0.35, 1.9) / maxf(water_base, 0.15)
				var s := _spawn(9, _rand_range(0.05, 0.12) * water_base, _rand_range(-0.8, 0.8), 0.14, 1)
				s.freq = _rand_range(1300.0, 2000.0)
				s.freq_end = _rand_range(650.0, 950.0)
			elif wkind == "waves":
				_water_timer = _rand_range(0.9, 2.4)
				var s := _spawn(9, _rand_range(0.025, 0.06) * water_base, _rand_range(-0.8, 0.8), 0.11, 1)
				s.freq = _rand_range(420.0, 640.0)
				s.freq_end = _rand_range(1000.0, 1500.0)
			else:
				_water_timer = _rand_range(0.6, 1.8) / maxf(water_base, 0.2)
				var s := _spawn(9, _rand_range(0.03, 0.07) * water_base, _rand_range(-0.7, 0.7), 0.1, 1)
				s.freq = _rand_range(520.0, 760.0)
				s.freq_end = _rand_range(1050.0, 1600.0)

	# Wind chimes
	var chime_rate := float(plan["chimes"]) * (0.25 + _wind * 0.95) * (1.0 - _indoor * 0.7)
	if chime_rate > 0.008:
		_chime_timer -= dt
		if _chime_timer <= 0.0:
			_chime_timer = _rand_range(1.4, 4.6) / chime_rate
			var count := 1 + int(_rnd() * 2.99)
			for i in count:
				var note := float(CHIME_NOTES[int(_rnd() * float(CHIME_NOTES.size())) % CHIME_NOTES.size()])
				var s := _spawn(8, _rand_range(0.045, 0.095) * (0.55 + _wind * 0.6), _rand_range(-0.85, 0.85), _rand_range(1.5, 2.6), 1)
				s.freq = note * (0.5 if _rnd() < 0.18 else 1.0)
				s.age = -float(i) * _rand_range(0.08, 0.22)

	# Ember crackle and fire hiss pops
	var fire_base := float(plan["fire"]) * (1.0 - _indoor * 0.6)
	if fire_base > 0.01:
		_crackle_timer -= dt
		if _crackle_timer <= 0.0:
			_crackle_timer = _rand_range(0.012, 0.11) / maxf(fire_base * (0.6 + _wind * 0.7), 0.1)
			var s := _spawn(31, _rand_range(0.03, 0.11) * fire_base, _rand_range(-0.8, 0.8), _rand_range(0.025, 0.05), 1)
			s.rng = (int(_rnd() * 2147483000.0) + 31) & 0x7fffffff

	# Thunder (only when the storm really rolls in)
	var thunder_base := float(plan["thunder"]) * outdoor
	if thunder_base > 0.01:
		if _rain > 0.55:
			_thunder_timer -= dt * (0.4 + _rain)
			if _thunder_timer <= 0.0:
				_thunder_timer = _rand_range(9.0, 24.0) / maxf(thunder_base, 0.1)
				var s := _spawn(30, _rand_range(0.28, 0.46) * thunder_base * (0.55 + 0.45 * _rain), _rand_range(-0.45, 0.45), _rand_range(3.0, 4.2), 1)
				s.lp = 0.0
		else:
			_thunder_timer = maxf(_thunder_timer, 3.0)

func _spawn_bird(bird_kind: int, outdoor: float) -> void:
	var pan := _rand_range(-0.85, 0.85)
	var dist := _rand_range(0.45, 1.0) * outdoor
	match bird_kind:
		10:
			var n := 2 + int(_rnd() * 4.99)
			var s := _spawn(10, _rand_range(0.05, 0.095) * dist, pan, 30.0, n)
			s.seed_freq = _rand_range(2100.0, 3400.0)
		11:
			var n := 1 + int(_rnd() * 2.99)
			var s := _spawn(11, _rand_range(0.06, 0.10) * dist, pan, 30.0, n)
			s.seed_freq = _rand_range(1500.0, 1900.0)
		12:
			var n := 2 + int(_rnd() * 2.99)
			var s := _spawn(12, _rand_range(0.06, 0.10) * dist, pan, 30.0, n)
			s.seed_freq = _rand_range(470.0, 600.0)
		13:
			var s := _spawn(13, _rand_range(0.045, 0.08) * dist, pan, 30.0, 1 + int(_rnd() * 1.99))
			s.seed_freq = _rand_range(2100.0, 2600.0)
		14:
			var n := 1 + int(_rnd() * 1.99)
			var s := _spawn(14, _rand_range(0.055, 0.09) * dist, pan, 30.0, n)
			s.seed_freq = _rand_range(280.0, 380.0)
		_:
			pass

func _spawn_wildlife(wild_kind: int, outdoor: float) -> void:
	var pan := _rand_range(-0.8, 0.8)
	var dist := _rand_range(0.4, 0.9) * outdoor
	match wild_kind:
		21:
			var s := _spawn(21, _rand_range(0.07, 0.12) * dist, pan, 30.0, 1 + int(_rnd() * 1.99))
			s.seed_freq = 0.0
		22:
			var s := _spawn(22, _rand_range(0.08, 0.13) * dist, pan, 30.0, 1 + int(_rnd() * 1.99))
			s.seed_freq = 0.0
		23:
			var s := _spawn(23, _rand_range(0.06, 0.10) * dist, pan, 30.0, 2 + int(_rnd() * 1.99))
			s.seed_freq = 0.0
		24:
			var s := _spawn(24, _rand_range(0.04, 0.07) * dist, pan, 30.0, 1 + int(_rnd() * 1.99))
			s.seed_freq = 0.0
		25:
			var s := _spawn(25, _rand_range(0.055, 0.09) * dist, pan, 30.0, 1 + int(_rnd() * 2.99))
			s.seed_freq = 0.0
		26:
			var s := _spawn(26, _rand_range(0.05, 0.09) * dist, pan, 30.0, 2 + int(_rnd() * 2.99))
			s.seed_freq = 0.0
		_:
			pass

# ---------------------------------------------------------------------------
# Rendering
# ---------------------------------------------------------------------------

func render(frames: int, rate: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(frames)
	_rate = rate
	var inv_rate := 1.0 / rate
	var dt := float(frames) * inv_rate
	var blend := clampf(1.0 - exp(-dt * 1.1), 0.0, 1.0)
	_cloud += (target_cloud - _cloud) * blend
	_rain += (target_rain - _rain) * blend
	_wind += (target_wind - _wind) * blend
	_indoor += (target_indoor - _indoor) * blend

	_schedule(dt)

	var wind_lp_l := _wind_lp_l
	var wind_lp_r := _wind_lp_r
	var wind_bp_l := _wind_bp_l
	var wind_bp_r := _wind_bp_r
	var rain_lp_l := _rain_lp_l
	var rain_lp_r := _rain_lp_r
	var leaf_l := _leaf_l
	var leaf_r := _leaf_r
	var water_lp_l := _water_lp_l
	var water_lp_r := _water_lp_r
	var water_hp_l := _water_hp_l
	var water_hp_r := _water_hp_r
	var void_lp_l := _void_lp_l
	var void_lp_r := _void_lp_r
	var fire_lp := _fire_lp
	var rng := _rng
	var t0 := _time

	var wind_base := float(plan["wind"]) * (0.45 + _wind * 1.1) * (1.0 - _indoor * 0.72)
	var rain_base := _rain * _rain * 0.15 * float(plan["rain_gain"]) * (1.0 - _indoor * 0.85)
	var leaf_base := float(plan["leaves"]) * (0.25 + _wind * 0.95) * (1.0 - _indoor * 0.8)
	var water_base := float(plan["water"]) * (1.0 - _indoor * 0.6)
	var water_kind := str(plan["water_kind"])
	var insect_base := float(plan["insects"]) * (1.0 - _rain * 0.6) * (1.0 - _indoor) * clampf(1.0 - _cloud * 0.5, 0.2, 1.0)
	var void_base := float(plan["void"]) * (1.0 - _indoor * 0.45)
	var fire_base := float(plan["fire"]) * (1.0 - _indoor * 0.6)

	for i in frames:
		var tt := t0 + float(i) * inv_rate
		rng = (rng * 1103515245 + 12345) & 0x7fffffff
		var nl := float(rng) * 9.313225746e-10 - 1.0
		rng = (rng * 1103515245 + 12345) & 0x7fffffff
		var nr := float(rng) * 9.313225746e-10 - 1.0
		var sl := 0.0
		var sr := 0.0

		# Wind: slow gusting low-passed noise with a brighter whistle band.
		if wind_base > 0.002:
			var gust := 0.55 + 0.25 * sin(TAU * (0.071 * tt + 0.13)) + 0.20 * sin(TAU * 0.193 * tt + 1.3)
			gust = clampf(gust, 0.06, 1.15)
			wind_lp_l += 0.022 * (nl - wind_lp_l)
			wind_lp_r += 0.022 * (nr - wind_lp_r)
			wind_bp_l += 0.085 * (nl - wind_bp_l)
			wind_bp_r += 0.085 * (nr - wind_bp_r)
			var wg := gust * wind_base * 0.5
			sl += (wind_lp_l * 2.3 + wind_bp_l * 0.85 * gust) * wg
			sr += (wind_lp_r * 2.3 + wind_bp_r * 0.85 * gust) * wg

		# Wind-blown leaves / grass rustle: flickering mid-band noise.
		if leaf_base > 0.002:
			leaf_l += 0.30 * (nl - leaf_l)
			leaf_r += 0.30 * (nr - leaf_r)
			var flick := 0.35 + 0.65 * absf(sin(tt * 2.1 + 0.7 * sin(tt * 0.37)))
			var lg := leaf_base * flick * 0.42
			sl += leaf_l * lg
			sr += leaf_r * lg

		# Rain: bright hiss plus a soft roar bed.
		if rain_base > 0.0005:
			rain_lp_l += 0.50 * (nl - rain_lp_l)
			rain_lp_r += 0.50 * (nr - rain_lp_r)
			var flicker := 0.86 + 0.14 * sin(tt * 13.0 + sin(tt * 1.7) * 2.0)
			sl += ((nl - rain_lp_l) + rain_lp_l * 0.45) * rain_base * flicker
			sr += ((nr - rain_lp_r) + rain_lp_r * 0.45) * rain_base * flicker

		# Water bodies.
		if water_base > 0.002 and water_kind != "none" and water_kind != "drip":
			if water_kind == "waves":
				var swell := 0.5 + 0.5 * sin(TAU * 0.105 * tt + 0.6 * sin(TAU * 0.031 * tt))
				var wash := swell * swell
				water_lp_l += 0.052 * (nl - water_lp_l)
				water_lp_r += 0.052 * (nr - water_lp_r)
				water_hp_l += 0.22 * (nl - water_hp_l)
				water_hp_r += 0.22 * (nr - water_hp_r)
				var wgn := water_base * (0.2 + 0.8 * wash) * 0.42
				sl += (water_lp_l * 2.0 + (nr - water_hp_r) * 0.24 * wash) * wgn
				sr += (water_lp_r * 2.0 + (nl - water_hp_l) * 0.24 * wash) * wgn
			else:
				var am := 0.55 + 0.45 * sin(TAU * 1.85 * tt + sin(TAU * 0.41 * tt) * 2.2)
				water_lp_l += 0.17 * (nl - water_lp_l)
				water_lp_r += 0.19 * (nr - water_lp_r)
				var sg := water_base * am * 0.62
				sl += water_lp_l * sg
				sr += water_lp_r * sg

		# Insect shimmer (crickets / hot summer air).
		if insect_base > 0.002:
			var pulse := 0.5 + 0.5 * sin(TAU * 38.0 * tt)
			var gate := 0.5 + 0.5 * sin(TAU * 0.31 * tt + 1.0)
			var ins := sin(TAU * 4250.0 * tt) * pulse * pulse * gate * gate * insect_base * 0.032
			sl += ins
			sr += ins * 0.8

		# Ember hiss / forge breath.
		if fire_base > 0.002:
			fire_lp += 0.035 * (nl - fire_lp)
			var fg := fire_base * (0.6 + 0.4 * sin(TAU * 0.57 * tt + sin(TAU * 0.23 * tt) * 2.0)) * 0.85
			sl += fire_lp * fg
			sr += fire_lp * fg * 0.85

		# Void resonance: beating sub drone with whispering noise bands.
		if void_base > 0.002:
			void_lp_l += 0.075 * (nl - void_lp_l)
			void_lp_r += 0.075 * (nr - void_lp_r)
			var sub := (sin(TAU * 41.0 * tt) + sin(TAU * 41.6 * tt)) * 0.5
			var drift := 0.7 + 0.3 * sin(TAU * 0.052 * tt)
			var whisper_l := 0.35 + 0.65 * (0.5 + 0.5 * sin(TAU * 0.127 * tt + 0.5))
			var whisper_r := 0.35 + 0.65 * (0.5 + 0.5 * sin(TAU * 0.113 * tt + 2.1))
			sl += (sub * 0.5 + void_lp_l * 0.9 * whisper_l) * void_base * drift * 0.42
			sr += (sub * 0.5 + void_lp_r * 0.9 * whisper_r) * void_base * drift * 0.42

		out[i] = Vector2(clampf(sl, -0.95, 0.95), clampf(sr, -0.95, 0.95))

	_wind_lp_l = wind_lp_l
	_wind_lp_r = wind_lp_r
	_wind_bp_l = wind_bp_l
	_wind_bp_r = wind_bp_r
	_rain_lp_l = rain_lp_l
	_rain_lp_r = rain_lp_r
	_leaf_l = leaf_l
	_leaf_r = leaf_r
	_water_lp_l = water_lp_l
	_water_lp_r = water_lp_r
	_water_hp_l = water_hp_l
	_water_hp_r = water_hp_r
	_void_lp_l = void_lp_l
	_void_lp_r = void_lp_r
	_fire_lp = fire_lp
	_rng = rng
	_time = t0 + dt

	_render_sounds(out, frames, inv_rate)
	return out

func _render_sounds(out: PackedVector2Array, frames: int, inv_rate: float) -> void:
	for si in range(_sounds.size() - 1, -1, -1):
		var s := _sounds[si]
		var finished := false
		var gl := 1.0 - s.pan * 0.5
		var gr := 1.0 + s.pan * 0.5
		var kind := s.kind
		match kind:
			8, 9, 30, 31:
				for j in frames:
					if s.age >= s.total:
						finished = true
						break
					var smp := 0.0
					if kind == 8:
						s.phase += s.freq * inv_rate
						var pc := TAU * s.phase
						var e8 := exp(-s.age * 2.3) * clampf(s.age * 90.0, 0.0, 1.0)
						smp = (sin(pc) + 0.45 * sin(2.76 * pc) * exp(-s.age * 2.0) + 0.22 * sin(5.4 * pc) * exp(-s.age * 5.0)) * e8
					elif kind == 9:
						var prog := clampf(s.age / s.total, 0.0, 1.0)
						s.phase += (s.freq + (s.freq_end - s.freq) * prog) * inv_rate
						smp = sin(TAU * s.phase) * sin(PI * prog)
					elif kind == 30:
						s.rng = (s.rng * 1103515245 + 12345) & 0x7fffffff
						var n30 := float(s.rng) * 9.313225746e-10 - 1.0
						s.lp += 0.012 * (n30 - s.lp)
						var e30 := (1.0 - exp(-s.age * 9.0)) * exp(-s.age * 0.85)
						smp = (s.lp * 3.4 + sin(TAU * 37.0 * s.age) * 0.22 * exp(-s.age * 1.6)) * e30
					else:
						s.rng = (s.rng * 1103515245 + 12345) & 0x7fffffff
						var n31 := float(s.rng) * 9.313225746e-10 - 1.0
						s.lp += 0.25 * (n31 - s.lp)
						smp = (n31 - s.lp) * exp(-s.age * 42.0) * clampf(s.age * 500.0, 0.0, 1.0) * 2.2
					var val := smp * s.gain
					var fr := out[j]
					out[j] = Vector2(clampf(fr.x + val * gl, -0.96, 0.96), clampf(fr.y + val * gr, -0.96, 0.96))
					s.age += inv_rate
			_:
				for j in frames:
					if s.notes_left > 0 and s.age >= s.next_at:
						s.notes_left -= 1
						s.note_age = 0.0
						s.phase = 0.0
						_begin_note(s)
					if s.notes_left <= 0 and s.age >= s.next_at:
						finished = true
						break
					var local := s.note_age
					if local < s.note_dur:
						var prog := clampf(local / s.note_dur, 0.0, 1.0)
						var env := sin(PI * prog)
						var sample := 0.0
						var f := s.freq
						match kind:
							10:
								f = s.freq + (s.freq_end - s.freq) * prog
								s.phase += f * inv_rate
								var p10 := TAU * s.phase
								sample = (sin(p10) + 0.22 * sin(2.0 * p10)) * env
							11:
								f = s.freq + (s.freq_end - s.freq) * prog
								s.phase += f * inv_rate
								var p11 := TAU * s.phase
								sample = (sin(p11) + 0.5 * sin(2.0 * p11) + 0.3 * sin(3.0 * p11)) * (0.55 + 0.45 * sin(TAU * 24.0 * local)) * env * 0.7
							12, 14, 25:
								f = s.freq + (s.freq_end - s.freq) * prog
								s.phase += f * inv_rate
								var p12 := TAU * s.phase
								s.rng = (s.rng * 1103515245 + 12345) & 0x7fffffff
								var n12 := float(s.rng) * 9.313225746e-10 - 1.0
								s.lp += 0.28 * (n12 - s.lp)
								sample = ((sin(p12) + 0.5 * sin(2.0 * p12) + 0.35 * sin(3.0 * p12)) * 0.48 + s.lp * 0.72) * env
							13, 24:
								f = s.freq + (s.freq_end - s.freq) * prog
								s.phase += f * inv_rate
								var p13 := TAU * s.phase
								sample = (sin(p13) + 0.42 * sin(2.0 * p13) + 0.3 * sin(3.0 * p13)) * env
							15, 23:
								f = s.freq + (s.freq_end - s.freq) * prog + sin(TAU * 5.5 * local) * 4.0
								s.phase += f * inv_rate
								var p15 := TAU * s.phase
								sample = (sin(p15) + 0.12 * sin(2.0 * p15)) * env * (0.7 + 0.3 * env)
							16, 26:
								f = s.freq + (s.freq_end - s.freq) * prog
								s.phase += f * inv_rate
								var pul := maxf(sin(TAU * 27.0 * local), 0.0)
								sample = sin(TAU * s.phase) * pul * pul * env
							21:
								var gl21 := sin(PI * prog)
								f = (260.0 + 170.0 * gl21) * (s.seed_freq if s.seed_freq > 0.0 else 1.0) + sin(TAU * 5.1 * local) * 5.0
								s.phase += f * inv_rate
								var p21 := TAU * s.phase
								sample = (sin(p21) + 0.25 * sin(2.0 * p21) + 0.1 * sin(3.0 * p21)) * pow(env, 0.7) * (0.7 + 0.3 * env)
							22:
								var gl22 := sin(PI * prog)
								f = 100.0 + 78.0 * gl22 + sin(TAU * 4.2 * local) * 3.0
								s.phase += f * inv_rate
								var p22 := TAU * s.phase
								sample = (sin(p22) + 0.36 * sin(2.0 * p22) + 0.16 * sin(3.0 * p22) + 0.07 * sin(4.0 * p22)) * env * (0.65 + 0.35 * env)
							_:
								sample = 0.0
						var val := sample * s.gain
						var fr := out[j]
						out[j] = Vector2(clampf(fr.x + val * gl, -0.96, 0.96), clampf(fr.y + val * gr, -0.96, 0.96))
						s.note_age += inv_rate
					s.age += inv_rate
		if finished:
			_sounds.remove_at(si)

func _begin_note(s: Sound) -> void:
	var k := s.kind
	match k:
		10:
			s.note_dur = _rand_range(0.05, 0.125)
			s.note_gap = _rand_range(0.022, 0.065)
			var steps := [0, 2, 4, 7, 9, 12, 14, 16, -5, -3]
			var step := int(steps[int(_rnd() * float(steps.size())) % steps.size()])
			s.freq = s.seed_freq * pow(2.0, float(step) / 12.0)
			s.freq_end = s.freq * (1.0 + _rand_range(-0.10, 0.22))
		11:
			s.note_dur = _rand_range(0.26, 0.38)
			s.note_gap = _rand_range(0.26, 0.48)
			s.freq = _rand_range(1450.0, 1800.0)
			s.freq_end = _rand_range(1000.0, 1250.0)
		12:
			s.note_dur = _rand_range(0.14, 0.20)
			s.note_gap = _rand_range(0.13, 0.22)
			s.freq = _rand_range(480.0, 600.0)
			s.freq_end = _rand_range(370.0, 450.0)
		13:
			s.note_dur = _rand_range(0.38, 0.52)
			s.note_gap = _rand_range(0.28, 0.42)
			s.freq = _rand_range(2100.0, 2600.0)
			s.freq_end = _rand_range(1250.0, 1500.0)
		14:
			s.note_dur = _rand_range(0.24, 0.34)
			s.note_gap = _rand_range(0.28, 0.42)
			s.freq = _rand_range(280.0, 380.0)
			s.freq_end = _rand_range(190.0, 240.0)
		15:
			s.note_dur = _rand_range(0.30, 0.40)
			s.note_gap = _rand_range(0.48, 0.62)
			s.freq = _rand_range(320.0, 360.0)
			s.freq_end = _rand_range(290.0, 320.0)
		16:
			s.note_dur = _rand_range(0.32, 0.55)
			s.note_gap = _rand_range(0.16, 0.26)
			s.freq = _rand_range(150.0, 220.0)
			s.freq_end = _rand_range(140.0, 200.0)
		21:
			s.note_dur = _rand_range(1.3, 1.8)
			s.note_gap = _rand_range(1.3, 1.9)
			s.seed_freq = _rand_range(0.9, 1.15)
		22:
			s.note_dur = _rand_range(2.2, 2.8)
			s.note_gap = _rand_range(1.5, 2.2)
		23:
			s.note_dur = _rand_range(0.34, 0.44)
			s.note_gap = _rand_range(0.5, 0.65)
			s.freq = _rand_range(280.0, 310.0)
			s.freq_end = _rand_range(250.0, 280.0)
		24:
			s.note_dur = _rand_range(0.42, 0.52)
			s.note_gap = _rand_range(0.3, 0.42)
			s.freq = _rand_range(1900.0, 2200.0)
			s.freq_end = _rand_range(1200.0, 1400.0)
		25:
			s.note_dur = _rand_range(0.26, 0.34)
			s.note_gap = _rand_range(0.28, 0.4)
			s.freq = _rand_range(300.0, 380.0)
			s.freq_end = _rand_range(200.0, 250.0)
		26:
			s.note_dur = _rand_range(0.28, 0.45)
			s.note_gap = _rand_range(0.16, 0.24)
			s.freq = _rand_range(150.0, 200.0)
			s.freq_end = _rand_range(140.0, 180.0)
		_:
			s.note_dur = 0.1
			s.note_gap = 0.1
			s.freq = 440.0
			s.freq_end = 440.0
	s.next_at = s.age + s.note_dur + s.note_gap
