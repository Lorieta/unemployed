extends Node

## Audio smoke test: renders every region's procedural score and soundscape
## offline, checks plans, levels, distinctness, weather response and realtime
## headroom. Runs headless without touching an audio device.

var _failures := 0

func _check(condition: bool, message: String) -> void:
	if condition:
		print("ok: ", message)
	else:
		_failures += 1
		print("FAIL: ", message)

func _ready() -> void:
	_run.call_deferred()

func _window_stats(buf: PackedVector2Array) -> Dictionary:
	var peak := 0.0
	var sum_sq := 0.0
	var zc := 0
	var rough := 0.0
	var stereo := 0.0
	var prev := 0.0
	var bad := false
	for f in buf:
		if is_nan(f.x) or is_nan(f.y) or is_inf(f.x) or is_inf(f.y):
			bad = true
			continue
		var m := maxf(absf(f.x), absf(f.y))
		if m > peak:
			peak = m
		sum_sq += (f.x * f.x + f.y * f.y) * 0.5
		stereo += absf(f.x - f.y)
		var mono := (f.x + f.y) * 0.5
		if (mono >= 0.0) != (prev >= 0.0):
			zc += 1
		rough += absf(mono - prev)
		prev = mono
	var n := maxf(1.0, float(buf.size()))
	return {
		"peak": peak, "rms": sqrt(sum_sq / n), "zc": float(zc) / n,
		"rough": rough / n, "stereo": stereo / n, "bad": bad,
	}

func _render_music(music: ProceduralMusic, rate: float, window_s: float, windows: int) -> Dictionary:
	var chunk := int(rate * window_s)
	var rms_list: Array[float] = []
	var peak := 0.0
	var rough_total := 0.0
	var zc_total := 0.0
	var stereo_total := 0.0
	var bad := false
	for i in windows:
		var buf := music.render(chunk, rate)
		var st := _window_stats(buf)
		rms_list.append(float(st["rms"]))
		peak = maxf(peak, float(st["peak"]))
		rough_total += float(st["rough"])
		zc_total += float(st["zc"])
		stereo_total += float(st["stereo"])
		if bool(st["bad"]):
			bad = true
	var sig := ""
	for v in rms_list:
		sig += "%.3f," % v
	return {
		"rms_list": rms_list, "peak": peak, "bad": bad, "sig": sig,
		"rough": rough_total / float(windows), "zc": zc_total / float(windows),
		"stereo": stereo_total / float(windows),
	}

func _render_ambience(amb: ProceduralAmbience, rate: float, seconds: float) -> Dictionary:
	var chunk := int(rate * 0.25)
	var count := int(ceil(seconds / 0.25))
	var rms_list: Array[float] = []
	var peak := 0.0
	var bad := false
	for i in count:
		var buf := amb.render(chunk, rate)
		var st := _window_stats(buf)
		rms_list.append(float(st["rms"]))
		peak = maxf(peak, float(st["peak"]))
		if bool(st["bad"]):
			bad = true
	return {"rms_list": rms_list, "peak": peak, "bad": bad}

func _mean_tail(rms_list: Array[float], fraction: float) -> float:
	var start := int(float(rms_list.size()) * (1.0 - fraction))
	var total := 0.0
	var count := 0
	for i in range(start, rms_list.size()):
		total += rms_list[i]
		count += 1
	return total / maxf(1.0, float(count))

func _run() -> void:
	var ids: Array = RegionAtlas.REGION_ORDER
	_check(ids.size() == 10, "ten realms")
	_check(ProceduralMusic.plan_ids().size() >= 10, "music plans for every realm")
	_check(ProceduralAmbience.plan_ids().size() >= 10, "ambience plans for every realm")

	var music_sigs := {}
	var amb_sigs := {}
	var plan_sigs := {}
	var total_music_ms := 0
	var total_amb_ms := 0
	var max_music_ms := 0
	var max_amb_ms := 0
	for rid in ids:
		var region := str(rid)
		_check(ProceduralMusic.PLANS.has(region), "music plan exists: %s" % region)
		_check(ProceduralAmbience.PLANS.has(region), "ambience plan exists: %s" % region)
		var music := ProceduralMusic.new(region)
		var plan := music.plan
		var scale: Array = plan["scale"]
		var chords: Array = plan["chords"]
		var arp: Array = plan["arp_pattern"]
		var lead: Array = plan["lead"]
		var bass: Array = plan["bass_pattern"]
		var perc := str(plan["perc_pattern"])
		var bpm := float(plan["bpm"])
		_check(scale.size() == 7 and chords.size() >= 4, "%s: seven-note scale and four-bar progression" % region)
		_check(arp.size() == 16 and bass.size() == 16 and lead.size() == 32, "%s: full 16-step patterns and 2-bar lead" % region)
		_check(perc.length() == 16, "%s: 16-step percussion pattern" % region)
		_check(bpm >= 55.0 and bpm <= 120.0, "%s: sensible tempo (%.0f bpm)" % [region, bpm])
		var arp_ok := true
		for v in arp:
			if int(v) > 4 or int(v) < -1:
				arp_ok = false
		_check(arp_ok, "%s: arpeggio indices stay inside chord + octave" % region)
		var chord_ok := true
		for chord in chords:
			if not (chord is Array) or chord.size() < 3:
				chord_ok = false
		_check(chord_ok, "%s: every bar has at least a triad" % region)

		var plan_sig := "%d|%.1f|%d|%d|%s|%s" % [int(plan["root"]), bpm, int(plan["lead_wave"]), int(plan["arp_wave"]), str(arp), perc]
		_check(not plan_sigs.has(plan_sig), "%s: music identity is unique" % region)
		plan_sigs[plan_sig] = region

		var t0 := Time.get_ticks_msec()
		var mres := _render_music(music, 22050.0, 0.25, 12)
		var mms := Time.get_ticks_msec() - t0
		total_music_ms += mms
		max_music_ms = maxi(max_music_ms, mms)
		var rms_list: Array[float] = mres["rms_list"]
		var music_rms := 0.0
		for v in rms_list:
			music_rms += v
		music_rms /= float(rms_list.size())
		_check(not bool(mres["bad"]), "%s: score has no NaN/Inf" % region)
		_check(float(mres["peak"]) <= 0.9601, "%s: score stays below full scale (peak %.3f)" % [region, float(mres["peak"])])
		_check(music_rms > 0.012 and music_rms < 0.45, "%s: score level sits in a healthy band (rms %.3f)" % [region, music_rms])
		_check(float(mres["stereo"]) > 0.001, "%s: score is genuinely stereo" % region)
		_check(float(mres["rough"]) > 0.001, "%s: score has audible movement" % region)
		var msig := str(mres["sig"])
		_check(not music_sigs.has(msig), "%s: rendered score fingerprint is unique" % region)
		music_sigs[msig] = region
		print("  music %s: rms %.3f peak %.3f rough %.4f zc %.3f stereo %.4f  (%d ms for 3s)" % [region, music_rms, float(mres["peak"]), float(mres["rough"]), float(mres["zc"]), float(mres["stereo"]), mms])

		var amb := ProceduralAmbience.new(region)
		t0 = Time.get_ticks_msec()
		amb.set_weather(0.15, 0.0, 0.32)
		var dry := _render_ambience(amb, 16000.0, 2.5)
		var ams := Time.get_ticks_msec() - t0
		total_amb_ms += ams
		max_amb_ms = maxi(max_amb_ms, ams)
		var dry_list: Array[float] = dry["rms_list"]
		var dry_rms := _mean_tail(dry_list, 0.6)
		_check(not bool(dry["bad"]), "%s: ambience has no NaN/Inf" % region)
		_check(float(dry["peak"]) <= 0.9601, "%s: ambience stays below full scale (peak %.3f)" % [region, float(dry["peak"])])
		_check(dry_rms > 0.004, "%s: calm ambience is audible (rms %.4f)" % [region, dry_rms])
		var amb_sig := ""
		for v in dry_list:
			amb_sig += "%.4f," % v
		_check(not amb_sigs.has(amb_sig), "%s: ambience fingerprint is unique" % region)
		amb_sigs[amb_sig] = region

		# Rain must audibly thicken the soundscape, and indoor mode must hush it.
		# Two identically-seeded instances render the same wave/swell phase up to
		# the moment the storm hits, so the comparison is not skewed by surf.
		var amb_wet := ProceduralAmbience.new(region)
		amb_wet.set_weather(0.15, 0.0, 0.32)
		var pre := _render_ambience(amb_wet, 16000.0, 1.25)
		amb_wet.set_weather(0.95, 1.0, 0.8)
		var post := _render_ambience(amb_wet, 16000.0, 1.75)
		var wet_list: Array[float] = post["rms_list"]
		var wet_rms := 0.0
		for v in wet_list:
			wet_rms += v
		wet_rms /= maxf(1.0, float(wet_list.size()))
		var dry_match := 0.0
		var dry_count := 0
		for i in range(5, mini(dry_list.size(), 5 + wet_list.size())):
			dry_match += dry_list[i]
			dry_count += 1
		dry_match /= maxf(1.0, float(dry_count))
		_check(not bool(pre["bad"]) and not bool(post["bad"]), "%s: storm ambience has no NaN/Inf" % region)
		_check(wet_rms > dry_match * 1.06, "%s: storm rain thickens ambience (%.4f -> %.4f)" % [region, dry_match, wet_rms])
		amb.set_indoor(true)
		amb.set_weather(0.1, 0.0, 0.3)
		var indoor := _render_ambience(amb, 16000.0, 4.0)
		var indoor_list: Array[float] = indoor["rms_list"]
		var indoor_rms := _mean_tail(indoor_list, 0.4)
		_check(indoor_rms < dry_rms * 0.85, "%s: dungeon/indoor hush damps ambience (%.4f -> %.4f)" % [region, dry_rms, indoor_rms])
		print("  ambience %s: calm %.4f storm %.4f indoor %.4f  (%d ms for 2.5s)" % [region, dry_rms, wet_rms, indoor_rms, ams])

	_check(music_sigs.size() == ids.size(), "all active realm score fingerprints distinct (%d of %d)" % [music_sigs.size(), ids.size()])
	_check(amb_sigs.size() == ids.size(), "all active realm ambience fingerprints distinct (%d of %d)" % [amb_sigs.size(), ids.size()])
	_check(max_music_ms < 1500, "score renders faster than realtime on the slowest region (%d ms for 3 s)" % max_music_ms)
	_check(max_amb_ms < 700, "ambience renders faster than realtime on the slowest region (%d ms for 2.5 s)" % max_amb_ms)
	print("  totals: music %d ms, ambience %d ms (slowest music %d ms, slowest ambience %d ms)" % [total_music_ms, total_amb_ms, max_music_ms, max_amb_ms])

	print("AUDIO SMOKE %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	get_tree().quit(0 if _failures == 0 else 1)
