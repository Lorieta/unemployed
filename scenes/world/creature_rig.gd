class_name CreatureRig
extends RefCounted

## Parametric creature sculptors. Every creature in the Bestiary is assembled
## here from its archetype, palette and rig flags, so all sixty monsters own a
## silhouette, limbs and glow points of their own. Builders return the animated
## pivots (legs, arms, wings, head, tail, orbs) for the creature AI to pose.

static func build(parent: Node3D, spec: Dictionary, mats: Dictionary) -> Dictionary:
	var rig: Dictionary = spec.get("rig", {})
	var arch := String(spec.get("archetype", "moth"))
	var style := String(spec.get("style", rig.get("style", "")))
	var ctx := {
		"parent": parent, "m": mats, "r": rig, "style": style, "spec": spec,
		"legs": [], "arms": [], "wings": [], "head": null, "tail": null, "orbs": [],
		"c": rig.get("body", Color(0.4, 0.32, 0.24)),
		"c2": rig.get("body2", Color(0.6, 0.5, 0.38)),
		"a": rig.get("accent", Color(0.9, 0.7, 0.3)),
		"d": rig.get("dark", Color(0.1, 0.08, 0.06)),
		"mt": rig.get("metal", Color(0.5, 0.52, 0.58)),
	}
	match arch:
		"moth": _build_moth(ctx)
		"hedgehog": _build_hedgehog(ctx)
		"scarecrow", "effigy": _build_scarecrow(ctx)
		"revenant": _build_revenant(ctx)
		"treant": _build_treant(ctx)
		"bird", "raven": _build_bird(ctx)
		"elemental": _build_gale(ctx)
		"rodent": _build_rodent(ctx)
		"reaper": _build_reaper(ctx)
		"king": _build_king(ctx)
		"crab": _build_crab(ctx)
		"jelly": _build_jelly(ctx)
		"siren": _build_siren(ctx)
		"gale": _build_gale(ctx)
		"wraith": _build_wraith(ctx)
		"fae": _build_fae(ctx)
		"tortoise": _build_tortoise(ctx)
		"knight", "sentry": _build_knight(ctx)
		"golem": _build_golem(ctx)
		"acolyte": _build_acolyte(ctx)
		"crawler": _build_crawler(ctx)
		"wight": _build_wight(ctx)
		"hound", "wolf": _build_hound(ctx)
		"imp": _build_imp(ctx)
		"beetle": _build_beetle(ctx)
		"banner": _build_banner(ctx)
		"yeti": _build_yeti(ctx)
		"wisp": _build_wisp(ctx)
		"leviathan": _build_leviathan(ctx)
		"scarab": _build_scarab(ctx)
		"asp", "serpent": _build_serpent(ctx)
		"djinn": _build_djinn(ctx)
		"scorpion": _build_scorpion(ctx)
		"harpy": _build_harpy(ctx)
		"sprite": _build_sprite(ctx)
		"colossus": _build_colossus(ctx)
		_: _build_moth(ctx)
	return {
		"legs": ctx["legs"], "arms": ctx["arms"], "wings": ctx["wings"],
		"head": ctx["head"], "tail": ctx["tail"], "orbs": ctx["orbs"],
	}

# ---------------------------------------------------------------------------
# Shared sculpt helpers
# ---------------------------------------------------------------------------

static func _commit(parent: Node3D, s: RpgForms.Sculpt, mat: Material, shadow := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = s.commit()
	node.material_override = mat
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

static func _part(ctx: Dictionary, s: RpgForms.Sculpt, shadow := true) -> MeshInstance3D:
	return _commit(ctx["parent"], s, ctx["m"]["body"], shadow)

static func _glow(ctx: Dictionary, s: RpgForms.Sculpt, dynamic := false, shadow := false) -> MeshInstance3D:
	var node := _commit(ctx["parent"], s, ctx["m"]["glow"], shadow)
	if dynamic:
		(ctx["orbs"] as Array).append(node)
	return node

static func _eyes(ctx: Dictionary, parent: Node3D, pos: Vector3, sep: float, w := 0.06, h := 0.04, tilt := 0.0, round := false) -> void:
	var s := RpgForms.Sculpt.new()
	for side in [-1.0, 1.0]:
		s.push(RpgForms.xf(pos + Vector3(sep * side, 0.0, 0.0), Vector3(PI * 0.5, 0.0, -tilt * side)))
		if round:
			s.gem(Vector3.ZERO, w, 0.04, h, Color.WHITE, 8, Color.WHITE, 0.03)
		else:
			s.gem(Vector3.ZERO, w, 0.03, h, Color.WHITE, 4, Color.WHITE, 0.02)
		s.pop()
	_commit(parent, s, ctx["m"]["eye"], false)

static func _pivot(parent: Node3D, pos: Vector3, label := "Pivot") -> Node3D:
	var n := Node3D.new()
	n.name = label
	n.position = pos
	parent.add_child(n)
	return n

## A hanging leg with a paw, claw, hoof or boot. Returns the hip pivot.
static func _leg(ctx: Dictionary, parent: Node3D, hip: Vector3, length: float, thick: float, col: Color, foot_col: Color, side: float, phase: float, rest := 0.0, claw := false) -> Node3D:
	var leg := _pivot(parent, hip, "Leg")
	leg.set_meta("rest", rest)
	leg.set_meta("side", side)
	leg.set_meta("phase", phase)
	var s := RpgForms.Sculpt.new()
	s.tube([Vector3.ZERO, Vector3(0.0, -length * 0.55, -0.03 * length), Vector3(0.0, -length, 0.0)], [thick, thick * 0.82, thick * 0.62], 6, col, true, true, col.darkened(0.1))
	s.loft([[-length - 0.05, thick * 0.95, thick * 1.25, 0.0, -thick * 0.35], [-length, thick * 1.0, thick * 1.3, 0.0, -thick * 0.3], [-length + 0.09, thick * 0.8, thick * 0.9, 0.0, 0.0]], 6, foot_col)
	if claw:
		for k in [-1.0, 0.0, 1.0]:
			s.spike(Vector3(k * thick * 0.55, -length - 0.02, -thick * 1.3), Vector3(k * 0.2, -0.15, -1.0), thick * 1.25, thick * 0.26, 5, foot_col.lightened(0.2), Vector3(0.0, -0.05, 0.0), ctx["a"])
	_commit(leg, s, ctx["m"]["body"])
	(ctx["legs"] as Array).append(leg)
	return leg

## A folding arm hanging from a shoulder pivot. Returns the pivot.
static func _arm(ctx: Dictionary, parent: Node3D, shoulder: Vector3, length: float, thick: float, col: Color, hand_col: Color, side: float, rest_z := 0.22, hand_r := -1.0) -> Node3D:
	var arm := _pivot(parent, shoulder, "Arm")
	arm.set_meta("rest_x", 0.0)
	arm.set_meta("rest_z", side * rest_z)
	arm.set_meta("side", side)
	arm.rotation.z = side * rest_z
	var s := RpgForms.Sculpt.new()
	var hr := thick * 1.1 if hand_r < 0.0 else hand_r
	s.tube([Vector3.ZERO, Vector3(side * length * 0.08, -length * 0.5, 0.0), Vector3(0.0, -length, 0.0)], [thick * 1.15, thick, thick * 0.82], 6, col, true, true, col.darkened(0.08))
	s.gem(Vector3(0.0, -length - hr * 0.5, 0.0), hr, hr * 0.9, hr, hand_col, 6)
	_commit(arm, s, ctx["m"]["body"])
	(ctx["arms"] as Array).append(arm)
	return arm

static func _wing(ctx: Dictionary, parent: Node3D, pos: Vector3, span: float, chord: float, col: Color, col2: Color, side: float, down := 0.25, layers := 1, glow_eye := false) -> Node3D:
	var wing := _pivot(parent, pos, "Wing")
	wing.set_meta("side", side)
	var s := RpgForms.Sculpt.new()
	for l in layers:
		var k := 1.0 - float(l) * 0.26
		var off := float(l) * 0.04 * side
		# membrane leaf swept outward with a ragged trailing edge
		var pts := PackedVector2Array([
			Vector2(0.0, 0.08), Vector2(span * 0.38 * k, 0.16 * k), Vector2(span * 0.78 * k, 0.05 * k),
			Vector2(span * k, -chord * 0.28 * (1.0 - float(l) * 0.3)), Vector2(span * 0.8 * k, -chord * 0.55 * (1.0 - float(l) * 0.2)),
			Vector2(span * 0.62 * k, -chord * 1.02), Vector2(span * 0.44 * k, -chord * 0.62),
			Vector2(span * 0.28 * k, -chord * 0.86), Vector2(span * 0.12 * k, -chord * 0.5), Vector2(0.0, -chord * 0.24),
		])
		if side < 0.0:
			for i in pts.size():
				pts[i] = Vector2(-pts[i].x, pts[i].y)
			pts.reverse()
		# slab faces -Z in local XY: rotate so the wing spreads along X and trails toward +Z/back
		s.push(RpgForms.xf(Vector3(0.0, off, float(l) * 0.05), Vector3(0.0, PI * 0.5, -down * side)))
		s.slab(pts, 0.03, col if l == 0 else col2, 0.035, (col2 if l == 0 else col).darkened(0.2))
		s.pop()
		# wing fingers
		for f in 3:
			var t := 0.34 + 0.24 * float(f)
			s.spike(Vector3(span * t * k * side, 0.04, 0.02), Vector3(side * 0.35, 0.05, -1.0), chord * (0.95 - float(f) * 0.12), 0.05 * (1.0 - float(l) * 0.2), 5, ctx["c2"], Vector3(0.0, -0.04, 0.0), ctx["a"])
	if glow_eye:
		s.gem(Vector3(span * 0.5 * side, 0.06, -chord * 0.2), chord * 0.16, 0.05, chord * 0.16, ctx["a"], 8, ctx["a"], 0.05)
	_commit(wing, s, ctx["m"]["body"])
	wing.rotation.z = side * 0.12
	(ctx["wings"] as Array).append(wing)
	return wing

static func _crown(ctx: Dictionary, parent: Node3D, pos: Vector3, radius: float, height: float, col: Color, points := 5, antlers := false, orb := true) -> void:
	var s := RpgForms.Sculpt.new()
	s.loft([[0.0, radius, radius], [height * 0.22, radius * 0.96, radius * 0.96], [height * 0.26, radius * 0.7, radius * 0.7]], 10, col, true, true, 0.0, col.lightened(0.15))
	for i in points:
		var a := TAU * float(i) / float(points)
		var dir := Vector3(cos(a), 0.0, sin(a))
		s.spike(dir * radius * 0.85 + Vector3(0.0, height * 0.2, 0.0), Vector3(cos(a) * 0.24, 1.0, sin(a) * 0.24), height * (1.0 if i % 2 == 0 else 0.72), radius * 0.2, 5, col, Vector3.ZERO, ctx["a"])
	if antlers:
		for side in [-1.0, 1.0]:
			var base := Vector3(side * radius * 0.72, height * 0.2, 0.05)
			s.spike(base, Vector3(side * 0.55, 1.0, -0.12), height * 2.1, radius * 0.17, 5, ctx["d"], Vector3(side * 0.35, 0.0, 0.1), ctx["a"])
			s.spike(base + Vector3(side * 0.16, height * 0.66, 0.0), Vector3(side * 0.9, 0.55, -0.25), height * 1.15, radius * 0.11, 5, ctx["d"], Vector3.ZERO, ctx["a"])
			s.spike(base + Vector3(side * 0.26, height * 0.95, 0.0), Vector3(side * 0.2, 0.9, 0.3), height * 0.9, radius * 0.09, 5, ctx["d"], Vector3.ZERO, ctx["a"])
	_commit(parent, s, ctx["m"]["body"])
	if orb:
		var g := RpgForms.Sculpt.new()
		g.gem(pos + Vector3(0.0, height * 0.52, -radius * 0.92), radius * 0.22, radius * 0.34, radius * 0.16, Color.WHITE, 6)
		_glow(ctx, g, true)

static func _weapon_back(ctx: Dictionary, arm: Node3D, kind: String, length: float, side: float, col: Color) -> void:
	if kind == "":
		return
	var hand := Vector3(0.0, -length, 0.0)
	var s := RpgForms.Sculpt.new()
	match kind:
		"scythe":
			s.tube([hand + Vector3(0.0, 0.5, 0.1), hand + Vector3(0.0, -0.25, 0.1), hand + Vector3(0.0, -0.55, 0.1)], [0.045, 0.05, 0.04], 6, ctx["d"])
			var blade := PackedVector2Array([
				Vector2(0.06, 0.02), Vector2(0.52, 0.18), Vector2(0.95, 0.06), Vector2(1.22, -0.34),
				Vector2(0.86, -0.12), Vector2(0.5, -0.04), Vector2(0.08, -0.12),
			])
			s.push(RpgForms.xf(hand + Vector3(0.0, 0.5, 0.1), Vector3(0.0, 0.0, 0.0)))
			s.slab(blade, 0.035, col, 0.04, col.darkened(0.25))
			s.pop()
			s.gem(hand + Vector3(0.16, 0.44, 0.05), 0.06, 0.08, 0.04, col.lightened(0.3), 5)
		"halberd", "pitchfork":
			var tall := 1.2
			s.tube([hand + Vector3(0.0, -tall * 0.6, 0.08), hand + Vector3(0.0, tall * 0.5, 0.08), hand + Vector3(0.0, tall * 1.05, 0.08)], [0.04, 0.042, 0.036], 6, ctx["d"])
			if kind == "halberd":
				s.spike(hand + Vector3(0.0, tall * 1.02, 0.08), Vector3(0.0, 1.0, 0.0), 0.52, 0.07, 4, col, Vector3.ZERO, ctx["a"])
				s.push(RpgForms.xf(hand + Vector3(0.0, tall * 0.86, 0.08), Vector3(0.0, 0.0, 0.0)))
				s.slab(PackedVector2Array([Vector2(0.0, 0.28), Vector2(0.36, 0.1), Vector2(0.42, -0.22), Vector2(0.0, -0.2)]), 0.035, col, 0.03, col.darkened(0.2))
				s.pop()
			else:
				for k in [-1.0, 0.0, 1.0]:
					s.spike(hand + Vector3(k * 0.13, tall * 0.95, 0.08), Vector3(k * 0.16, 1.0, 0.0), 0.52, 0.04, 5, col, Vector3.ZERO, col.lightened(0.3))
		"scepter":
			s.tube([hand + Vector3(0.0, 0.55, 0.06), hand + Vector3(0.0, -0.2, 0.06), hand + Vector3(0.0, -0.5, 0.06)], [0.04, 0.045, 0.035], 6, ctx["d"])
			s.tube([hand + Vector3(0.0, 0.55, 0.06), Vector3(0.0, 0.16, 0.06), Vector3(0.0, 0.06, 0.06)], [0.085, 0.075, 0.04], 6, col)
			s.gem(hand + Vector3(0.0, 0.74, 0.06), 0.13, 0.2, 0.13, col.lightened(0.2), 6, ctx["a"])
		"sword":
			s.tube([hand + Vector3(0.0, 0.2, 0.06), hand + Vector3(0.0, -0.05, 0.06)], [0.05, 0.055], 6, ctx["d"])
			s.tube([hand + Vector3(-0.24, 0.04, 0.06), hand + Vector3(0.24, 0.04, 0.06)], [0.045, 0.045], 6, col)
			s.tube([hand + Vector3(0.0, 0.04, 0.06), hand + Vector3(0.0, -0.55, 0.06), hand + Vector3(0.0, -1.25, 0.06)], [Vector2(0.09, 0.03), Vector2(0.08, 0.028), Vector2(0.012, 0.01)], 4, col, true, true, col.lightened(0.4))
			s.gem(hand + Vector3(0.0, 0.16, 0.06), 0.07, 0.09, 0.07, ctx["a"], 6)
		_:
			s.tube([hand + Vector3(0.0, 0.25, 0.04), hand + Vector3(0.0, -0.3, 0.04)], [0.045, 0.04], 6, ctx["d"])
	_commit(arm, s, ctx["m"]["body"])

static func _shield(ctx: Dictionary, arm: Node3D, length: float, side: float) -> void:
	var s := RpgForms.Sculpt.new()
	var center := Vector3(side * 0.12, -length * 0.62, -0.2)
	var outline := PackedVector2Array([
		Vector2(0.0, 0.42), Vector2(0.3, 0.3), Vector2(0.34, -0.08), Vector2(0.2, -0.36),
		Vector2(0.0, -0.5), Vector2(-0.2, -0.36), Vector2(-0.34, -0.08), Vector2(-0.3, 0.3),
	])
	s.push(RpgForms.xf(center, Vector3(0.0, side * -0.25, 0.0)))
	s.slab(outline, 0.07, ctx["mt"], 0.05, ctx["d"])
	s.slab(PackedVector2Array([Vector2(0.0, 0.22), Vector2(0.16, 0.14), Vector2(0.16, -0.08), Vector2(0.0, -0.26), Vector2(-0.16, -0.08), Vector2(-0.16, 0.14)]), 0.09, ctx["a"].darkened(0.25), 0.035, ctx["d"])
	s.pop()
	_commit(arm, s, ctx["m"]["body"])

static func _skull_head(ctx: Dictionary, parent: Node3D, y: float, sc: float) -> void:
	var s := RpgForms.Sculpt.new()
	var bone := Color(0.82, 0.8, 0.72)
	var dark: Color = ctx["d"]
	s.loft([
		[y, 0.105 * sc, 0.1 * sc, 0.0, -0.015 * sc], [y + 0.06 * sc, 0.15 * sc, 0.15 * sc, 0.0, -0.025 * sc],
		[y + 0.15 * sc, 0.16 * sc, 0.15 * sc, 0.0, -0.012 * sc], [y + 0.23 * sc, 0.1 * sc, 0.1 * sc, 0.0, 0.01 * sc],
	], 8, bone, true, true, 0.0, bone.lightened(0.08))
	s.loft([[y - 0.09 * sc, 0.07 * sc, 0.065 * sc, 0.0, -0.07 * sc], [y - 0.03 * sc, 0.095 * sc, 0.085 * sc, 0.0, -0.05 * sc], [y + 0.01 * sc, 0.1 * sc, 0.09 * sc, 0.0, -0.03 * sc]], 6, bone.darkened(0.14))
	s.push(RpgForms.xf(Vector3(0.0, y + 0.085 * sc, -0.168 * sc)))
	s.gem(Vector3(-0.062 * sc, 0.0, 0.0), 0.05 * sc, 0.03, 0.04 * sc, dark, 4)
	s.gem(Vector3(0.062 * sc, 0.0, 0.0), 0.05 * sc, 0.03, 0.04 * sc, dark, 4)
	s.pop()
	_commit(parent, s, ctx["m"]["body"])

# ---------------------------------------------------------------------------
# Hearthmere
# ---------------------------------------------------------------------------

static func _build_moth(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var d: Color = ctx["d"]
	var a: Color = ctx["a"]
	var grave: bool = ctx["style"] == "grave"
	var body := _pivot(parent, Vector3(0.0, 1.0, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# plump furry thorax and tapered abdomen
	s.loft([[-0.34, 0.13, 0.14, 0.0, 0.16], [-0.18, 0.26, 0.27, 0.0, 0.12], [0.0, 0.3, 0.3], [0.16, 0.26, 0.26, 0.0, -0.04], [0.3, 0.2, 0.21, 0.0, -0.1], [0.4, 0.12, 0.13, 0.0, -0.15]], 10, c, true, true, 0.0, c2)
	for i in 3:
		s.loft([[0.02 + float(i) * -0.11, 0.3 - float(i) * 0.035, 0.03, 0.0, 0.2 + float(i) * 0.05], [0.06 + float(i) * -0.11, 0.29 - float(i) * 0.035, 0.03, 0.0, 0.24 + float(i) * 0.05]], 8, a.darkened(0.1 + float(i) * 0.12))
	# fuzzy ruff around the neck
	for i in 7:
		var ang := -PI * 0.5 + (float(i) - 3.0) * 0.42
		s.spike(Vector3(cos(ang) * 0.22, 0.3, sin(ang) * 0.22 - 0.02), Vector3(cos(ang) * 0.5, 0.9, sin(ang) * 0.5 - 0.3), 0.24, 0.07, 5, c2, Vector3.ZERO, a)
	# feathered antennae
	for side in [-1.0, 1.0]:
		s.tube([Vector3(side * 0.09, 0.36, -0.18), Vector3(side * 0.2, 0.56, -0.34), Vector3(side * 0.36, 0.7, -0.42)], [0.03, 0.025, 0.012], 5, d)
		for k in 3:
			s.leaf(Vector3(side * (0.16 + float(k) * 0.07), 0.53 + float(k) * 0.07, -0.34 - float(k) * 0.03), 0.17, 0.07, c2, Vector3(-0.5, side * 0.6, side * 0.5))
	# proboscis
	s.spike(Vector3(0.0, 0.2, -0.28), Vector3(0.0, -0.35, -1.0), 0.3, 0.035, 5, d, Vector3(0.0, -0.08, 0.0), a)
	# lantern abdomen tip
	s.gem(Vector3(0.0, -0.38, 0.22), 0.1, 0.13, 0.1, a, 6, a.lightened(0.4), 0.12)
	_commit(body, s, ctx["m"]["body"])
	_eyes(ctx, body, Vector3(0.0, 0.23, -0.27), 0.11, 0.075, 0.06, 0.25, true)
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, -0.42, 0.24), 0.085, 0.13, 0.085, Color.WHITE, 8)
	g.gem(Vector3(0.0, 0.05, 0.33), 0.05, 0.06, 0.04, Color.WHITE, 6)
	_glow(ctx, g, true)
	# four wings: broad forewings with eye-spots, smaller hindwings
	for side in [-1.0, 1.0]:
		for pair in 2:
			var wing := _wing(ctx, body, Vector3(side * 0.18, 0.16 - float(pair) * 0.1, 0.02 + float(pair) * 0.06), 0.92 - float(pair) * 0.3, 0.72 - float(pair) * 0.2, c if pair == 0 else c2, c2 if pair == 0 else a, side, 0.1, 2, true)
			if grave:
				wing.scale = Vector3(1.12, 0.92, 1.15)
	# ghostly shroud tails for the grave moth
	if grave:
		for i in 3:
			var t := RpgForms.Sculpt.new()
			t.push(RpgForms.xf(Vector3((float(i) - 1.0) * 0.16, -0.3, 0.26 + absf(float(i) - 1.0) * 0.05), Vector3(0.35, (float(i) - 1.0) * 0.25, 0.0)))
			t.tatter_slab(0.2, 0.62, Color(a.r, a.g, a.b, 1.0).darkened(0.35), 0.03, 0.3, 0.03, c2.darkened(0.2))
			t.pop()
			var tail := _commit(body, t, ctx["m"]["body"], false)
			tail.set_meta("shroud", true)
			(ctx["wings"] as Array).append(tail)

static func _build_hedgehog(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var body := _pivot(parent, Vector3(0.0, 0.56, 0.04), "Body")
	var s := RpgForms.Sculpt.new()
	s.loft([[-0.36, 0.26, 0.36, 0.0, 0.06], [-0.16, 0.44, 0.5, 0.0, 0.04], [0.08, 0.5, 0.54, 0.0, 0.02], [0.28, 0.42, 0.46, 0.0, 0.02], [0.42, 0.24, 0.3, 0.0, 0.04]], 12, c, true, true, 0.0, c2)
	# pale belly and muzzle
	s.loft([[-0.3, 0.2, 0.24, 0.0, -0.2], [-0.05, 0.3, 0.28, 0.0, -0.26], [0.18, 0.24, 0.22, 0.0, -0.24]], 10, c2.darkened(0.05))
	s.loft([[0.06, 0.16, 0.2, 0.0, -0.48], [0.14, 0.12, 0.16, 0.0, -0.6], [0.16, 0.07, 0.08, 0.0, -0.68]], 8, c.darkened(0.15))
	s.gem(Vector3(0.0, 0.17, -0.74), 0.06, 0.055, 0.06, d, 6)
	# bramble quills across the back
	for i in 26:
		var u := float(i) / 25.0
		var ang := -PI * 0.5 + (u - 0.5) * PI * 1.5
		var row := float(i % 3) - 1.0
		var base := Vector3(cos(ang) * 0.42, 0.24 + row * 0.1 + sin(u * 7.0) * 0.03, 0.12 + sin(ang) * 0.4 + row * 0.12)
		var dir := Vector3(ang * 0.55 + row * 0.15, 0.9, sin(ang) * 0.5 + 0.35)
		var col := c2.lerp(a, 0.25 + 0.5 * absf(sin(float(i) * 1.7)))
		s.spike(base, dir, 0.3 + 0.12 * sin(float(i) * 2.1), 0.055, 5, col.darkened(0.2), Vector3(0.0, -0.08, 0.06), col.lightened(0.15))
	# leafy sprigs tucked into the quills
	for k in 4:
		s.leaf(Vector3(-0.28 + float(k) * 0.18, 0.5 + 0.05 * sin(float(k) * 2.0), -0.05 + float(k % 2) * 0.2), 0.28, 0.15, a.darkened(0.1), Vector3(-0.9, float(k) * 1.2, 0.3 + float(k) * 0.2))
	# little ears
	for side in [-1.0, 1.0]:
		s.loft([[0.0, 0.09, 0.05], [0.1, 0.06, 0.035]], 6, c.darkened(0.1))
		s.push(RpgForms.xf(Vector3(side * 0.22, 0.4, -0.3), Vector3(-0.3, 0.0, side * -0.4)))
		s.loft([[0.0, 0.09, 0.05], [0.12, 0.05, 0.03]], 6, c)
		s.pop()
	_commit(body, s, ctx["m"]["body"])
	_eyes(ctx, body, Vector3(0.0, 0.3, -0.52), 0.13, 0.055, 0.05, 0.2, true)
	for side in [-1.0, 1.0]:
		for f in [-1.0, 1.0]:
			_leg(ctx, body, Vector3(side * 0.3, 0.0, -0.22 if f < 0.0 else 0.26), 0.26, 0.085, c.darkened(0.08), d.lightened(0.08), side, 0.0 if f < 0.0 else PI, 0.0, true)

static func _build_scarecrow(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var effigy: bool = ctx["style"] == "effigy"
	var body := _pivot(parent, Vector3(0.0, 1.0, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# crosspost spine and coat
	s.tube([Vector3(0.0, -0.95, 0.04), Vector3(0.0, 0.5, 0.02), Vector3(0.0, 0.72, 0.0)], [0.055, 0.06, 0.045], 6, d.darkened(0.1))
	s.loft([[-0.62, 0.34, 0.24, 0.0, 0.03], [-0.3, 0.3, 0.23, 0.0, 0.02], [0.12, 0.32, 0.22, 0.0, 0.0], [0.42, 0.36, 0.2, 0.0, 0.0], [0.56, 0.16, 0.13, 0.0, 0.0]], 9, c, true, true, 0.0, c2)
	# ragged hems
	for i in 8:
		var ang := TAU * float(i) / 8.0
		s.push(RpgForms.xf(Vector3(cos(ang) * 0.26, -0.46, sin(ang) * 0.19 + 0.02), Vector3(0.12 * sin(float(i) * 2.0), -ang, 0.1 * cos(float(i) * 1.3))))
		s.tatter_slab(0.24, 0.44 + 0.1 * sin(float(i) * 1.9), c.lerp(c2, 0.35 + 0.2 * sin(float(i) * 2.4)), 0.03, 0.3, 0.03, d)
		s.pop()
	# rope belt and straw tufts poking from collar and sleeves
	s.loft([[-0.14, 0.33, 0.25], [-0.08, 0.33, 0.25]], 10, a.darkened(0.25))
	for i in 5:
		s.spike(Vector3((float(i) - 2.0) * 0.08, 0.5, -0.06), Vector3((float(i) - 2.0) * 0.35, 0.5, -0.6), 0.26, 0.04, 5, a, Vector3.ZERO, a.lightened(0.3))
		s.spike(Vector3((float(i) - 2.0) * 0.1, 0.52, 0.12), Vector3((float(i) - 2.0) * 0.4, 0.8, 0.4), 0.24, 0.04, 5, a.darkened(0.1), Vector3.ZERO, a)
	# patchwork
	s.push(RpgForms.xf(Vector3(-0.12, -0.2, -0.235), Vector3(0.0, 0.0, 0.3)))
	s.slab(PackedVector2Array([Vector2(-0.11, -0.11), Vector2(0.11, -0.11), Vector2(0.11, 0.11), Vector2(-0.11, 0.11)]), 0.03, c2.darkened(0.2), 0.02)
	s.pop()
	_commit(body, s, ctx["m"]["body"])
	var head := _pivot(body, Vector3(0.0, 0.62, 0.0), "Head")
	var hs := RpgForms.Sculpt.new()
	if effigy:
		# carved pumpkin head with a jagged grin
		hs.loft([[-0.06, 0.16, 0.17], [0.04, 0.3, 0.32], [0.2, 0.36, 0.36], [0.36, 0.33, 0.33], [0.46, 0.22, 0.22], [0.51, 0.08, 0.08]], 12, a, true, true, 0.0, a.lightened(0.18))
		for k in 5:
			hs.tube([Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.3, 0.0)], [0.02, 0.02], 4, a.darkened(0.25))
		hs.tube([Vector3(0.0, 0.48, 0.0), Vector3(0.04, 0.62, 0.02), Vector3(0.1, 0.7, 0.04)], [0.055, 0.045, 0.05], 6, ctx["c2"].darkened(0.2))
	else:
		# burlap sack head with stitched face and a floppy hat
		hs.loft([[-0.08, 0.15, 0.15], [0.02, 0.25, 0.24], [0.2, 0.28, 0.26], [0.38, 0.26, 0.24], [0.48, 0.2, 0.18, 0.02, 0.03], [0.56, 0.08, 0.07, 0.08, 0.08]], 10, a.darkened(0.2), true, true, 0.0, a)
		hs.loft([[0.4, 0.52, 0.5], [0.42, 0.54, 0.52], [0.48, 0.36, 0.34], [0.6, 0.2, 0.19, 0.03, 0.03], [0.7, 0.09, 0.09, 0.1, 0.08]], 12, c2.darkened(0.35), true, true, 0.0, c2.darkened(0.15))
		for k in 3:
			hs.tube([Vector3(-0.1 + float(k) * 0.02, 0.06, -0.235), Vector3(0.1 - float(k) * 0.02, 0.06, -0.235)], [0.016, 0.016], 4, d)
		for k in 5:
			hs.tube([Vector3(-0.1 + float(k) * 0.05, -0.03, -0.232), Vector3(-0.08 + float(k) * 0.05, 0.0, -0.232)], [0.012, 0.012], 4, d)
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.2 if not effigy else 0.24, -0.24), 0.105, 0.075, 0.06, 0.3, true)
	# glowing carved grin for the effigy
	if effigy:
		var g := RpgForms.Sculpt.new()
		g.push(RpgForms.xf(Vector3(0.0, 0.09, -0.345), Vector3(-0.12, 0.0, 0.0)))
		for k in 5:
			g.gem(Vector3(-0.14 + float(k) * 0.07, -0.03 * absf(float(k) - 2.0) + 0.03, 0.0), 0.032, 0.022, 0.07, Color.WHITE, 4)
		g.pop()
		_glow(ctx, g)
	else:
		var g2 := RpgForms.Sculpt.new()
		g2.gem(Vector3(0.0, 0.12, -0.36), 0.07, 0.06, 0.07, Color.WHITE, 6)
		_glow(ctx, g2)
	# arms: crossbar with dangling straw hands
	for side in [-1.0, 1.0]:
		var arm := _pivot(body, Vector3(side * 0.3, 0.36, 0.0), "Arm")
		arm.set_meta("rest_x", 0.0)
		arm.set_meta("rest_z", side * 0.12)
		arm.set_meta("side", side)
		arm.rotation.z = side * 0.12
		var as_ := RpgForms.Sculpt.new()
		as_.tube([Vector3.ZERO, Vector3(side * 0.42, 0.04, 0.0), Vector3(side * 0.78, -0.02, 0.0)], [0.09, 0.085, 0.07], 6, c2.darkened(0.1), true, true, c)
		for k in 4:
			as_.spike(Vector3(side * 0.76, -0.03, (float(k) - 1.5) * 0.035), Vector3(side * 0.4, -1.0, (float(k) - 1.5) * 0.25), 0.22, 0.03, 5, a, Vector3(0.0, 0.02, 0.0), a.lightened(0.2))
		as_.loft([[0.03, 0.06, 0.06], [0.16, 0.085, 0.085]], 6, ctx["c"].darkened(0.1))
		_commit(arm, as_, ctx["m"]["body"])
		(ctx["arms"] as Array).append(arm)
		if side > 0.0:
			_weapon_back(ctx, arm, "pitchfork" if effigy else "scythe", 0.0, -1.0, ctx["mt"])
		else:
			# sickle on the left arm for the effigy / lantern for the scarecrow
			if effigy:
				var sk := RpgForms.Sculpt.new()
				sk.tube([Vector3(side * 0.8, -0.02, 0.0), Vector3(side * 0.8, 0.3, 0.0)], [0.04, 0.04], 6, d)
				sk.push(RpgForms.xf(Vector3(side * 0.8, 0.3, 0.0), Vector3(0.0, PI, 0.0)))
				sk.slab(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.3, 0.08), Vector2(0.48, -0.1), Vector2(0.36, -0.3), Vector2(0.2, -0.12), Vector2(0.0, -0.1)]), 0.03, ctx["mt"], 0.03, d)
				sk.pop()
				_commit(arm, sk, ctx["m"]["body"])
			else:
				var ln := RpgForms.Sculpt.new()
				ln.tube([Vector3(side * 0.8, -0.02, 0.0), Vector3(side * 0.8, -0.4, 0.0)], [0.02, 0.02], 4, d)
				ln.gem(Vector3(side * 0.8, -0.56, 0.0), 0.11, 0.14, 0.11, Color.WHITE, 6)
				_commit(arm, ln, ctx["m"]["glow"], false)
	var base := _pivot(parent, Vector3(0.0, 0.0, 0.0), "Stake")
	var bs := RpgForms.Sculpt.new()
	bs.spike(Vector3(0.0, 0.25, 0.04), Vector3(0.0, 1.0, 0.0), 0.5, 0.07, 6, d.darkened(0.15))
	bs.spike(Vector3(-0.22, 0.02, 0.04), Vector3(-0.7, 0.7, 0.0), 0.35, 0.05, 5, d.darkened(0.15), Vector3.ZERO, d)
	bs.spike(Vector3(0.22, 0.02, 0.04), Vector3(0.7, 0.7, 0.0), 0.35, 0.05, 5, d.darkened(0.15), Vector3.ZERO, d)
	_commit(base, bs, ctx["m"]["body"])

static func _build_revenant(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var body := _pivot(parent, Vector3(0.0, 1.05, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# ragged spectral robe, no legs: it tapers into a smoke tail
	s.loft([[-0.9, 0.1, 0.09, 0.0, 0.14], [-0.55, 0.24, 0.2, 0.0, 0.08], [-0.1, 0.36, 0.3, 0.0, 0.02], [0.28, 0.4, 0.3], [0.52, 0.3, 0.24], [0.66, 0.16, 0.14]], 10, c, true, true, 0.0, c2)
	for i in 9:
		var ang := TAU * float(i) / 9.0
		s.push(RpgForms.xf(Vector3(cos(ang) * 0.3, -0.22, sin(ang) * 0.25), Vector3(0.2 * sin(float(i) * 1.7), -ang, 0.16)))
		s.tatter_slab(0.22, 0.55 + 0.16 * sin(float(i) * 2.2), c2.lerp(d, 0.4 + 0.2 * cos(float(i))), 0.026, 0.34, 0.03, d)
		s.pop()
	# rusted chains across the chest
	for k in 4:
		s.gem(Vector3(-0.18 + float(k) * 0.12, 0.36 - float(k) * 0.04 - 0.05 * sin(float(k) * 1.3), -0.29), 0.05, 0.04, 0.035, ctx["mt"], 6)
	# high collar
	s.loft([[0.52, 0.28, 0.22], [0.68, 0.34, 0.25, 0.0, 0.04], [0.82, 0.3, 0.2, 0.0, 0.08]], 10, c2.darkened(0.15), true, false)
	_commit(body, s, ctx["m"]["body"])
	var head := _pivot(body, Vector3(0.0, 0.8, 0.0), "Head")
	var hs := RpgForms.Sculpt.new()
	# deep hood with a hollow
	hs.loft([[0.0, 0.2, 0.2], [0.16, 0.27, 0.26], [0.34, 0.25, 0.24], [0.46, 0.16, 0.16, 0.0, 0.05], [0.52, 0.05, 0.05, 0.0, 0.12]], 10, c2.darkened(0.1), true, true, 0.0, c2)
	hs.loft([[0.02, 0.15, 0.12, 0.0, -0.12], [0.12, 0.19, 0.14, 0.0, -0.15], [0.28, 0.18, 0.13, 0.0, -0.14], [0.38, 0.12, 0.08, 0.0, -0.1]], 10, d)
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.2, -0.26), 0.085, 0.06, 0.045, 0.35, true)
	for side in [-1.0, 1.0]:
		var arm := _arm(ctx, body, Vector3(side * 0.4, 0.42, 0.0), 0.62, 0.085, c2.darkened(0.08), d.lightened(0.12), side, 0.3)
		if side > 0.0:
			# lantern staff
			var ls := RpgForms.Sculpt.new()
			var hand := Vector3(0.0, -0.62, 0.0)
			ls.tube([hand + Vector3(0.0, 0.95, 0.06), hand + Vector3(0.0, 0.0, 0.06), hand + Vector3(0.0, -0.85, 0.06)], [0.04, 0.048, 0.04], 6, d)
			ls.tube([hand + Vector3(0.0, 0.95, 0.06), Vector3(0.0, 0.72, -0.24), Vector3(0.0, 0.5, -0.28)], [0.035, 0.035, 0.03], 6, ctx["mt"])
			ls.loft([[-0.32, 0.16, 0.16], [-0.26, 0.2, 0.2], [-0.04, 0.2, 0.2], [0.0, 0.14, 0.14]], 6, ctx["mt"].darkened(0.2))
			_commit(arm, ls, ctx["m"]["body"])
			var lg := RpgForms.Sculpt.new()
			lg.loft([[-0.27, 0.12, 0.12], [-0.06, 0.14, 0.14]], 6, Color.WHITE)
			lg.gem(Vector3(0.0, 0.0, -0.28), 0.08, 0.12, 0.08, a, 6)
			_commit(arm, lg, ctx["m"]["glow"], false)
			var light := OmniLight3D.new()
			light.light_color = a
			light.light_energy = 1.4
			light.omni_range = 5.5
			light.position = Vector3(0.0, -0.16, -0.3)
			arm.add_child(light)
		else:
			# skeletal free hand with long fingers
			var fs := RpgForms.Sculpt.new()
			for k in 3:
				fs.spike(Vector3(0.0, -0.66, (float(k) - 1.0) * 0.05), Vector3(-0.3, -1.0, (float(k) - 1.0) * 0.35), 0.3, 0.03, 5, Color(0.72, 0.68, 0.6), Vector3(0.0, -0.08, 0.0))
			_commit(arm, fs, ctx["m"]["body"])
	# floating embers around the hem
	var g := RpgForms.Sculpt.new()
	for k in 3:
		g.gem(Vector3((float(k) - 1.0) * 0.3, -0.72 - 0.1 * cos(float(k) * 2.0), 0.1 + 0.12 * sin(float(k) * 2.4)), 0.06, 0.1, 0.06, Color.WHITE, 6)
	_glow(ctx, g, true)

static func _build_treant(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var elder: bool = ctx["style"] == "elder"
	var body := _pivot(parent, Vector3(0.0, 1.1, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# gnarled trunk
	s.loft([[-0.15, 0.62, 0.5, 0.02, 0.04], [0.2, 0.5, 0.42, 0.0, 0.02], [0.6, 0.46, 0.4, -0.03, 0.0], [1.0, 0.52, 0.44, 0.02, 0.0], [1.3, 0.64, 0.5, 0.0, 0.0], [1.52, 0.44, 0.36, 0.0, 0.02], [1.66, 0.24, 0.22, 0.0, 0.0]], 12, c, true, true, 0.0, c2)
	# twisting bark ridges
	for i in 6:
		var ang := float(i) * 1.15
		var pts: Array = []
		var rad: Array = []
		for k in 6:
			var y := -0.05 + float(k) * 0.3
			var rr := 0.48 + 0.1 * sin(float(k) * 0.8 + 0.6) + (0.12 if k == 4 else 0.0)
			pts.append(Vector3(cos(ang + float(k) * 0.22) * rr, y, sin(ang + float(k) * 0.22) * rr * 0.86))
			rad.append(0.07 + 0.02 * sin(float(k) * 1.7 + float(i)))
		s.tube(pts, rad, 5, c2.darkened(0.18), true, true, c2)
	# knot hollow with a glowing heart
	s.loft([[0.58, 0.16, 0.05, 0.0, -0.37], [0.76, 0.21, 0.06, 0.0, -0.4], [0.94, 0.15, 0.05, 0.0, -0.37]], 8, d)
	# moss draped over shoulders and flanks
	for i in 7:
		var side := -1.0 if i % 2 == 0 else 1.0
		var mx := side * (0.34 + 0.12 * float(i % 3))
		var my := 1.26 + 0.1 * sin(float(i) * 2.1)
		s.loft([[my - 0.1, 0.2, 0.18], [my, 0.26, 0.22], [my + 0.08, 0.16, 0.15]], 8, a if i % 3 != 0 else a.lightened(0.16), true, true, 0.0, a.darkened(0.15))
		for k in 2:
			s.spike(Vector3(mx + (float(k) - 0.5) * 0.16, my - 0.04, -0.16), Vector3((float(k) - 0.5) * 0.2, -1.0, -0.1), 0.26 + 0.1 * sin(float(i) + float(k)), 0.05, 5, a.darkened(0.12), Vector3.ZERO, a.lightened(0.2))
	_commit(body, s, ctx["m"]["body"])
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, 0.76, -0.36), 0.11, 0.15, 0.1, Color.WHITE, 6)
	g.gem(Vector3(0.0, 1.08, -0.46), 0.07, 0.08, 0.05, Color.WHITE, 6)
	_glow(ctx, g, true)
	var head := _pivot(body, Vector3(0.0, 1.58, 0.0), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([[-0.06, 0.24, 0.24], [0.06, 0.34, 0.32], [0.24, 0.36, 0.34], [0.42, 0.3, 0.29], [0.52, 0.16, 0.16]], 10, c2, true, true, 0.0, c.lightened(0.05))
	# brow ledge and jagged jaw
	hs.push(RpgForms.xf(Vector3(0.0, 0.32, -0.32), Vector3(-0.12, 0.0, 0.0)))
	hs.slab(PackedVector2Array([Vector2(-0.3, 0.06), Vector2(-0.16, 0.12), Vector2(0.16, 0.12), Vector2(0.3, 0.06), Vector2(0.26, -0.04), Vector2(-0.26, -0.04)]), 0.2, c.darkened(0.1), 0.05, c2.darkened(0.2))
	hs.pop()
	hs.loft([[-0.14, 0.2, 0.16, 0.0, -0.16], [-0.02, 0.26, 0.2, 0.0, -0.14], [0.1, 0.24, 0.16, 0.0, -0.12]], 8, c2.darkened(0.2))
	for side in [-1.0, 1.0]:
		hs.spike(Vector3(side * 0.16, 0.02, -0.28), Vector3(side * 0.25, -0.3, -1.0), 0.3, 0.07, 5, a.darkened(0.3), Vector3(0.0, -0.1, 0.0), a)
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.24, -0.3), 0.14, 0.085, 0.05, 0.25, true)
	# crown of boughs and leaves
	if ctx["r"].get("crown", false) or elder:
		var cs := RpgForms.Sculpt.new()
		for i in 7:
			var ang := PI + (float(i) - 3.0) * 0.36
			var base := Vector3(cos(ang) * 0.26, 0.46, sin(ang) * 0.24)
			var dir := Vector3(cos(ang) * 0.5, 1.0, sin(ang) * 0.4 - 0.15)
			cs.spike(base, dir, 0.62 + 0.22 * sin(float(i) * 2.3), 0.07, 5, c, Vector3(cos(ang) * 0.18, 0.0, 0.0), a.lightened(0.05))
			for k in 2:
				cs.leaf(base + dir.normalized() * (0.28 + float(k) * 0.2) + Vector3(cos(ang) * 0.08, 0.03, sin(ang) * 0.06), 0.28, 0.16, a.lerp(a.lightened(0.25), 0.5), Vector3(-0.7, ang, side_yaw(ang) * 0.6))
		_commit(head, cs, ctx["m"]["body"])
	if elder or ctx["r"].get("lantern", false):
		var cs2 := RpgForms.Sculpt.new()
		cs2.gem(Vector3(0.0, 0.72, 0.12), 0.16, 0.26, 0.16, Color.WHITE, 6)
		_commit(body, cs2, ctx["m"]["glow"], false)
	# arms: thick boughs ending in twig claws
	for side in [-1.0, 1.0]:
		var arm := _pivot(body, Vector3(side * 0.6, 1.24, 0.0), "Arm")
		arm.set_meta("rest_x", 0.0)
		arm.set_meta("rest_z", side * 0.34)
		arm.set_meta("side", side)
		arm.rotation.z = side * 0.34
		var as_ := RpgForms.Sculpt.new()
		var l := 1.34 if elder else 1.12
		as_.tube([Vector3.ZERO, Vector3(side * 0.22, -l * 0.36, -0.05), Vector3(side * 0.16, -l * 0.72, -0.12), Vector3(side * 0.04, -l, -0.1)], [0.22, 0.19, 0.16, 0.13], 7, c, true, true, c2)
		as_.gem(Vector3(side * 0.04, -l - 0.1, -0.1), 0.2, 0.2, 0.19, c2, 7)
		for k in 3:
			as_.spike(Vector3(side * 0.04 + (float(k) - 1.0) * 0.1, -l - 0.16, -0.12), Vector3((float(k) - 1.0) * 0.45, -1.0, -0.3), 0.42, 0.075, 5, c2.darkened(0.1), Vector3(0.0, -0.12, 0.0), a)
		# thorns along the bough
		for k in 3:
			as_.spike(Vector3(side * (0.2 - float(k) * 0.03), -0.3 - float(k) * 0.26, -0.06), Vector3(side * 0.9, 0.25, -0.3), 0.26, 0.06, 5, c2.darkened(0.2), Vector3.ZERO, a.darkened(0.15))
		# hanging moss / leaves
		for k in 3:
			as_.push(RpgForms.xf(Vector3(side * (0.2 + float(k) * 0.04), -0.42 - float(k) * 0.2, 0.06), Vector3(0.1, 0.0, side * 0.22)))
			as_.tatter_slab(0.18, 0.36 + 0.12 * sin(float(k) * 2.0 + side), a.darkened(0.1 + float(k) * 0.08), 0.03, 0.3, 0.03, a.darkened(0.3))
			as_.pop()
		_commit(arm, as_, ctx["m"]["body"])
		(ctx["arms"] as Array).append(arm)
	for side in [-1.0, 1.0]:
		_leg(ctx, body, Vector3(side * 0.32, 0.3, 0.02), 1.1, 0.27, c.darkened(0.06), d.lightened(0.06), side, 0.0 if side < 0.0 else PI, 0.0, true)
		_leg(ctx, body, Vector3(side * 0.42, 0.18, 0.26), 0.86, 0.19, c.darkened(0.12), d.lightened(0.05), side, PI, 0.0, true)

static func side_yaw(a: float) -> float:
	return sin(a) * 0.5

static func _build_bird(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var style: String = ctx["style"]
	var owl := style == "owl"
	var raven := style == "raven"
	var body := _pivot(parent, Vector3(0.0, 0.56, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	var bw := 0.3 if not raven else 0.26
	s.loft([[-0.32, 0.1, 0.12, 0.0, 0.16], [-0.16, 0.24, 0.26, 0.0, 0.08], [0.04, bw, 0.32, 0.0, 0.0], [0.24, bw * 0.9, 0.28, 0.0, -0.04], [0.4, 0.16, 0.16, 0.0, -0.1]], 10, c, true, true, 0.0, c2)
	# breast plumage
	s.loft([[-0.18, 0.18, 0.12, 0.0, -0.2], [0.04, 0.23, 0.14, 0.0, -0.22], [0.26, 0.19, 0.1, 0.0, -0.18]], 8, c2, true, true)
	for k in 4:
		s.leaf(Vector3((float(k % 2) - 0.5) * 0.18, -0.18 - float(k) * 0.11, 0.14 + float(k) * 0.04), 0.26, 0.12, c.darkened(0.08 + float(k) * 0.04), Vector3(2.5 + float(k) * 0.15, 0.0, 0.0))
	_commit(body, s, ctx["m"]["body"])
	var head := _pivot(body, Vector3(0.0, 0.4 if not owl else 0.44, -0.14), "Head")
	var hs := RpgForms.Sculpt.new()
	if owl:
		hs.loft([[-0.06, 0.2, 0.18], [0.08, 0.3, 0.27], [0.26, 0.3, 0.27], [0.38, 0.22, 0.2], [0.42, 0.08, 0.08]], 12, c, true, true, 0.0, c2)
		# facial disc
		hs.loft([[-0.02, 0.2, 0.05, 0.0, -0.22], [0.14, 0.25, 0.06, 0.0, -0.24], [0.28, 0.2, 0.05, 0.0, -0.22]], 10, c2.lightened(0.08))
		for side in [-1.0, 1.0]:
			hs.spike(Vector3(side * 0.2, 0.3, 0.0), Vector3(side * 0.5, 1.0, 0.1), 0.3, 0.085, 5, c, Vector3(side * 0.08, 0.0, 0.0), c2)
		hs.spike(Vector3(0.0, 0.13, -0.28), Vector3(0.0, -0.35, -1.0), 0.16, 0.055, 5, a, Vector3(0.0, -0.04, 0.0))
	else:
		hs.loft([[-0.04, 0.15, 0.15], [0.06, 0.21, 0.2], [0.22, 0.21, 0.19], [0.32, 0.14, 0.13, 0.0, 0.02], [0.36, 0.05, 0.05, 0.0, 0.06]], 10, c, true, true, 0.0, c2)
		# beak
		hs.spike(Vector3(0.0, 0.15, -0.2), Vector3(0.0, -0.1, -1.0), 0.34 if raven else 0.26, 0.075, 5, d.lightened(0.15) if not raven else ctx["mt"].darkened(0.3), Vector3(0.0, -0.1, 0.0), a)
		if raven:
			# shaggy ruff
			for k in 5:
				var ang := PI * 0.5 + (float(k) - 2.0) * 0.45
				hs.spike(Vector3(cos(ang) * 0.16, 0.0, sin(ang) * 0.14 + 0.04), Vector3(cos(ang) * 0.4, -0.8, sin(ang) * 0.5 + 0.3), 0.24, 0.06, 5, c2.darkened(0.15), Vector3.ZERO, c)
		elif not owl:
			# shrike bandit mask
			hs.push(RpgForms.xf(Vector3(0.0, 0.17, -0.19), Vector3(-0.12, 0.0, 0.0)))
			hs.slab(PackedVector2Array([Vector2(-0.2, 0.045), Vector2(0.2, 0.045), Vector2(0.17, -0.045), Vector2(-0.17, -0.045)]), 0.05, d, 0.0)
			hs.pop()
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.17, -0.2 if not owl else -0.27), 0.095 if not owl else 0.12, 0.06 if not owl else 0.11, 0.045 if not owl else 0.11, 0.3, owl)
	# tail fan
	var tail := _pivot(body, Vector3(0.0, -0.08, 0.24), "Tail")
	var ts := RpgForms.Sculpt.new()
	var tl := 0.62 if not owl else 0.34
	for k in 5:
		var ang := (float(k) - 2.0) * 0.2
		ts.push(RpgForms.xf(Vector3(sin(ang) * 0.06, 0.0, 0.0), Vector3(-1.15 - absf(ang) * 0.3, ang, 0.0)))
		ts.tatter_slab(0.16, tl * (1.0 - absf(ang) * 0.5), c if k % 2 == 0 else c2, 0.03, 0.1, 0.03, d.lightened(0.08))
		ts.pop()
	_commit(tail, ts, ctx["m"]["body"])
	ctx["tail"] = tail
	# wings built from layered feather slabs
	for side in [-1.0, 1.0]:
		var wing := _pivot(body, Vector3(side * 0.2, 0.16, 0.0), "Wing")
		wing.set_meta("side", side)
		var ws := RpgForms.Sculpt.new()
		var span := 0.95 if not owl else 0.82
		for l in 3:
			var k := 1.0 - float(l) * 0.18
			for f in 4:
				var t := float(f) / 3.0
				var len := span * (0.62 + 0.42 * sin(t * PI * 0.8)) * k
				var ang: float = side * (0.12 + t * 0.9)
				ws.push(RpgForms.xf(Vector3(side * 0.1, 0.02 - float(l) * 0.02, 0.02 + float(l) * 0.05 + t * 0.12), Vector3(0.0, -ang, -0.1 + float(l) * 0.04)))
				ws.slab(PackedVector2Array([Vector2(0.0, 0.1), Vector2(len * 0.52, 0.11), Vector2(len, 0.02), Vector2(len * 0.94, -0.07), Vector2(len * 0.5, -0.1), Vector2(0.0, -0.08)]), 0.03, c if l == 0 else (c2 if l == 1 else c), 0.035, (c2 if l == 0 else c).darkened(0.2))
				ws.pop()
		# primary feather tips
		for f in 4:
			var t := 0.3 + 0.23 * float(f)
			ws.spike(Vector3(side * span * t, 0.02, 0.08 + t * 0.14), Vector3(side * (0.75 - t * 0.4), 0.06, 0.65), span * 0.38, 0.055, 5, a if f % 2 == 0 else c2, Vector3(0.0, 0.03, 0.05), a.lightened(0.25))
		_commit(wing, ws, ctx["m"]["body"])
		(ctx["wings"] as Array).append(wing)
	if style == "lantern":
		var g := RpgForms.Sculpt.new()
		g.gem(Vector3(0.0, -0.02, -0.28), 0.11, 0.16, 0.1, Color.WHITE, 6, Color.WHITE, 0.14)
		g.gem(Vector3(0.0, 0.18, -0.3), 0.06, 0.07, 0.05, Color.WHITE, 6)
		_glow(ctx, g, true)
	for side in [-1.0, 1.0]:
		_leg(ctx, body, Vector3(side * 0.12, -0.14, 0.02), 0.2, 0.045, d.lightened(0.12), a.darkened(0.1), side, 0.0 if side < 0.0 else PI, 0.0, true)

static func _build_rodent(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var body := _pivot(parent, Vector3(0.0, 0.44, 0.04), "Body")
	var s := RpgForms.Sculpt.new()
	s.loft([[-0.34, 0.22, 0.26, 0.0, 0.12], [-0.14, 0.38, 0.42, 0.0, 0.06], [0.08, 0.42, 0.46, 0.0, 0.0], [0.26, 0.34, 0.36, 0.0, -0.04], [0.38, 0.18, 0.2, 0.0, -0.08]], 12, c, true, true, 0.0, c2)
	s.loft([[-0.26, 0.18, 0.2, 0.0, -0.18], [-0.04, 0.28, 0.24, 0.0, -0.24], [0.14, 0.22, 0.18, 0.0, -0.22]], 10, c2.lightened(0.05))
	for k in 3:
		s.leaf(Vector3(-0.16 + float(k) * 0.14, -0.06 - 0.04 * float(k % 2), 0.36), 0.34, 0.12, a.darkened(0.05), Vector3(1.9, float(k) * 0.4, 0.0))
	_commit(body, s, ctx["m"]["body"])
	var head := _pivot(body, Vector3(0.0, 0.26, -0.34), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([[-0.08, 0.16, 0.16], [0.04, 0.24, 0.24], [0.2, 0.22, 0.22], [0.3, 0.14, 0.16, 0.0, -0.08], [0.34, 0.08, 0.1, 0.0, -0.18]], 10, c, true, true, 0.0, c2)
	# big round ears
	for side in [-1.0, 1.0]:
		hs.push(RpgForms.xf(Vector3(side * 0.18, 0.26, 0.02), Vector3(-0.2, side * 0.3, side * -0.25)))
		hs.loft([[0.0, 0.12, 0.04], [0.06, 0.15, 0.045], [0.16, 0.1, 0.03]], 8, c, true, true, 0.0, a)
		hs.pop()
		# prominent incisors
		hs.push(RpgForms.xf(Vector3(side * 0.035, -0.02, -0.3), Vector3(0.08, 0.0, 0.0)))
		hs.slab(PackedVector2Array([Vector2(-0.03, 0.08), Vector2(0.03, 0.08), Vector2(0.022, -0.07), Vector2(-0.022, -0.07)]), 0.03, Color(0.96, 0.92, 0.78), 0.02, a.darkened(0.2))
		hs.pop()
		# whiskers
		for k in 3:
			hs.tube([Vector3(side * 0.07, 0.06, -0.26), Vector3(side * 0.26, 0.08 + float(k) * 0.04, -0.34 - float(k) * 0.03)], [0.012, 0.004], 4, Color(0.9, 0.86, 0.76))
	hs.gem(Vector3(0.0, 0.1, -0.31), 0.045, 0.035, 0.04, d.darkened(0.4), 6)
	for k in 5:
		hs.spike(Vector3(0.0, 0.3 + float(k % 2) * 0.03, 0.04 - float(k) * 0.03), Vector3((float(k) - 2.0) * 0.2, 0.9, 0.5), 0.14, 0.035, 5, c.darkened(0.15), Vector3.ZERO, c2)
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.13, -0.195), 0.105, 0.05, 0.05, 0.2, true)
	# long naked tail
	var tail := _pivot(body, Vector3(0.0, -0.06, 0.38), "Tail")
	var ts := RpgForms.Sculpt.new()
	ts.tube([Vector3.ZERO, Vector3(0.08, 0.12, 0.26), Vector3(0.2, 0.34, 0.42), Vector3(0.28, 0.62, 0.46), Vector3(0.22, 0.8, 0.34)], [0.075, 0.065, 0.05, 0.038, 0.02], 6, a.darkened(0.2), true, true, a.lightened(0.15))
	_commit(tail, ts, ctx["m"]["body"])
	ctx["tail"] = tail
	for side in [-1.0, 1.0]:
		_leg(ctx, body, Vector3(side * 0.26, -0.06, -0.16), 0.26, 0.075, c.darkened(0.08), a.darkened(0.16), side, 0.0 if side < 0.0 else PI, 0.0, true)
		_leg(ctx, body, Vector3(side * 0.3, -0.02, 0.22), 0.3, 0.095, c.darkened(0.08), a.darkened(0.16), side, PI, 0.0, true)

static func _build_reaper(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var body := _pivot(parent, Vector3(0.0, 1.12, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# layered harvest robe with a straw mantle
	s.loft([[-1.05, 0.16, 0.14, 0.0, 0.16], [-0.6, 0.4, 0.34, 0.0, 0.1], [-0.15, 0.52, 0.44, 0.0, 0.04], [0.24, 0.5, 0.38], [0.5, 0.34, 0.26], [0.62, 0.18, 0.16]], 12, c, true, true, 0.0, c2)
	for i in 11:
		var ang := TAU * float(i) / 11.0
		var col := (a if i % 2 == 0 else c2).darkened(0.15 + 0.08 * sin(float(i) * 2.0))
		s.push(RpgForms.xf(Vector3(cos(ang) * 0.42, -0.22, sin(ang) * 0.36 + 0.03), Vector3(0.26, -ang, 0.2 * sin(float(i) * 1.7))))
		s.tatter_slab(0.3, 0.72 + 0.18 * sin(float(i) * 2.3), col, 0.03, 0.36, 0.035, col.darkened(0.25))
		s.pop()
	# straw cloak over the shoulders
	for i in 12:
		var ang2 := TAU * float(i) / 12.0
		s.spike(Vector3(cos(ang2) * 0.38, 0.42, sin(ang2) * 0.3), Vector3(cos(ang2) * 0.6, -0.35, sin(ang2) * 0.5 + 0.15), 0.42 + 0.12 * sin(float(i) * 1.9), 0.06, 5, a.darkened(0.05 + 0.1 * (i % 2)), Vector3(0.0, -0.08, 0.0), a.lightened(0.2))
	s.tube([Vector3(-0.42, 0.36, -0.1), Vector3(0.42, 0.36, -0.1)], [0.04, 0.04], 5, d.lightened(0.1))
	_commit(body, s, ctx["m"]["body"])
	var head := _pivot(body, Vector3(0.0, 0.72, 0.0), "Head")
	_skull_head(ctx, head, 0.0, 1.15)
	# wide-brimmed reaper hat with a crown dent
	var hs := RpgForms.Sculpt.new()
	hs.loft([[0.3, 0.62, 0.6, 0.0, 0.03], [0.33, 0.66, 0.64, 0.0, 0.03], [0.36, 0.44, 0.42, 0.0, 0.03], [0.38, 0.3, 0.29, 0.0, 0.03]], 14, c2.darkened(0.3), true, false)
	hs.loft([[0.37, 0.3, 0.29, 0.0, 0.04], [0.52, 0.27, 0.26, 0.0, 0.05], [0.66, 0.2, 0.2, 0.03, 0.08], [0.72, 0.08, 0.08, 0.09, 0.1]], 12, c.darkened(0.15), false, true, 0.0, c2)
	hs.loft([[0.4, 0.315, 0.305, 0.0, 0.04], [0.47, 0.3, 0.29, 0.0, 0.045]], 12, a.darkened(0.1))
	hs.leaf(Vector3(0.24, 0.46, -0.1), 0.4, 0.16, a, Vector3(-0.2, 0.3, -0.9))
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.13, -0.19), 0.07, 0.06, 0.04, 0.35, true)
	for side in [-1.0, 1.0]:
		var arm := _arm(ctx, body, Vector3(side * 0.5, 0.44, 0.0), 0.72, 0.1, c2.darkened(0.08), a.darkened(0.2), side, 0.34)
		if side > 0.0:
			_weapon_back(ctx, arm, "scythe", 0.72, -1.0, a.lightened(0.22))
		else:
			var fs := RpgForms.Sculpt.new()
			for k in 3:
				fs.spike(Vector3(0.0, -0.78, (float(k) - 1.0) * 0.05), Vector3(-0.2, -1.0, (float(k) - 1.0) * 0.3), 0.3, 0.035, 5, Color(0.8, 0.76, 0.66), Vector3(0.0, -0.08, 0.0))
			_commit(arm, fs, ctx["m"]["body"])

static func _build_king(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var mt: Color = ctx["mt"]
	var style: String = ctx["style"]
	var div := _pivot(parent, Vector3(0.0, 1.52, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# regal robe / cuirass
	s.loft([[-1.42, 0.78, 0.66, 0.0, 0.06], [-1.0, 0.66, 0.56, 0.0, 0.04], [-0.4, 0.56, 0.48, 0.0, 0.02], [0.12, 0.64, 0.5, 0.0, 0.0], [0.46, 0.84, 0.5, 0.0, 0.0], [0.66, 0.5, 0.32, 0.0, 0.0]], 12, c, true, true, 0.0, c2)
	# breastplate and belt
	s.loft([[-0.12, 0.62, 0.5, 0.0, 0.0], [-0.04, 0.65, 0.52, 0.0, 0.0], [0.05, 0.62, 0.5, 0.0, 0.0]], 12, mt.darkened(0.1))
	s.gem(Vector3(0.0, 0.28, -0.5), 0.16, 0.2, 0.08, a, 6, a.lightened(0.3))
	s.gem(Vector3(0.0, 0.12, -0.58), 0.09, 0.11, 0.06, a.lightened(0.2), 6)
	# robe panels at the front and ragged hems
	for k in 3:
		var x := (float(k) - 1.0) * 0.36
		s.push(RpgForms.xf(Vector3(x, -0.28, -0.46 + absf(x) * 0.22), Vector3(-0.12, 0.0, x * 0.15)))
		s.tatter_slab(0.42, 1.28, (a if k == 1 else c2).darkened(0.15 + 0.1 * float(k % 2)), 0.035, 0.3, 0.04, d)
		s.pop()
	for i in 9:
		var ang := TAU * float(i) / 9.0
		if absf(angle_difference(ang, -PI * 0.5)) < 0.7:
			continue
		s.push(RpgForms.xf(Vector3(cos(ang) * 0.66, -1.2, sin(ang) * 0.56 + 0.06), Vector3(0.14, -ang, 0.1 * sin(float(i) * 1.9))))
		s.tatter_slab(0.36, 0.5 + 0.14 * sin(float(i) * 2.2), c2.darkened(0.15), 0.03, 0.3, 0.03, d)
		s.pop()
	# pauldrons with spikes
	for side in [-1.0, 1.0]:
		s.loft([[0.36, 0.3, 0.32, side * 0.78, 0.0], [0.5, 0.36, 0.38, side * 0.74, 0.0], [0.64, 0.26, 0.28, side * 0.66, 0.0], [0.72, 0.1, 0.12, side * 0.62, 0.0]], 10, mt, true, true, 0.0, mt.lightened(0.12))
		s.spike(Vector3(side * 0.86, 0.54, 0.0), Vector3(side * 0.9, 0.7, 0.0), 0.42, 0.1, 5, a.darkened(0.1), Vector3.ZERO, a.lightened(0.3))
		s.gem(Vector3(side * 0.86, 0.5, -0.24), 0.09, 0.11, 0.06, a, 6)
	# cape
	for k in 3:
		s.push(RpgForms.xf(Vector3((float(k) - 1.0) * 0.42, 0.52, 0.44), Vector3(0.2, (float(k) - 1.0) * 0.16, (float(k) - 1.0) * -0.08)))
		s.tatter_slab(0.56, 2.0 + 0.2 * absf(float(k) - 1.0), c2.darkened(0.28), 0.035, 0.3, 0.04, d)
		s.pop()
	# style-specific regalia
	if style == "harvest":
		# wheat sheaves rising behind the shoulders and a straw mantle
		for k in 7:
			var ang := PI * 0.5 + (float(k) - 3.0) * 0.3
			s.spike(Vector3(cos(ang) * 0.5, 0.42, sin(ang) * 0.36 + 0.2), Vector3(cos(ang) * 0.55, 1.0, sin(ang) * 0.45 + 0.2), 1.25 + 0.2 * sin(float(k) * 2.0), 0.07, 5, a, Vector3(cos(ang) * 0.25, 0.0, 0.0), a.lightened(0.3))
		for k in 10:
			var ang2 := TAU * float(k) / 10.0
			s.spike(Vector3(cos(ang2) * 0.6, 0.5, sin(ang2) * 0.44), Vector3(cos(ang2) * 0.6, -0.4, sin(ang2) * 0.5 + 0.12), 0.44, 0.07, 5, a.darkened(0.08 + 0.1 * (k % 2)), Vector3.ZERO, a.lightened(0.2))
	elif style == "ember":
		# molten cracks glowing through the armor
		for k in 5:
			var x := (float(k) - 2.0) * 0.2
			s.gem(Vector3(x, 0.2 - absf(x) * 0.5, -0.53 + absf(x) * 0.12), 0.06, 0.16, 0.05, a, 4)
		for i in 6:
			s.flame(Vector3((float(i) - 2.5) * 0.26, 0.58, 0.24 + 0.1 * sin(float(i) * 2.0)), 0.5 + 0.18 * sin(float(i) * 1.7), 0.2, a.lightened(0.15), a.lightened(0.5), 2)
	elif style == "sovereign":
		for k in 4:
			var ang := (float(k) - 1.5) * 0.75
			s.tube([Vector3(cos(ang) * 0.62, 0.6, sin(ang) * 0.46 + 0.16), Vector3(cos(ang) * 0.86, 1.1, sin(ang) * 0.6 + 0.3), Vector3(cos(ang) * 0.7, 1.55, sin(ang) * 0.5 + 0.32)], [0.11, 0.085, 0.04], 6, d.lightened(0.06), true, true, a.darkened(0.2))
	elif style == "barrow":
		# floating grave stones orbiting the shoulders (orbs)
		pass
	_commit(div, s, ctx["m"]["body"])
	var head := _pivot(div, Vector3(0.0, 0.74, 0.0), "Head")
	var hs := RpgForms.Sculpt.new()
	if style == "barrow" or style == "dead":
		_skull_head(ctx, head, 0.0, 1.62)
	else:
		hs.loft([[0.0, 0.22, 0.22], [0.08, 0.32, 0.3], [0.26, 0.34, 0.32], [0.44, 0.3, 0.28], [0.54, 0.16, 0.16]], 12, c2.darkened(0.08), true, true, 0.0, c.lightened(0.06))
		if style == "pharaoh":
			# nemes headdress: striped lappets and brow band
			for side in [-1.0, 1.0]:
				hs.push(RpgForms.xf(Vector3(side * 0.3, 0.26, 0.0), Vector3(0.0, side * 0.15, side * 0.12)))
				hs.slab(PackedVector2Array([Vector2(-0.12, 0.3), Vector2(0.12, 0.3), Vector2(0.2, -0.62), Vector2(0.02, -0.72), Vector2(-0.12, -0.5)]), 0.12, a.darkened(0.1), 0.06, mt.darkened(0.15))
				hs.pop()
				for k in 4:
					hs.tube([Vector3(side * (0.22 + float(k) * 0.02), 0.46 - float(k) * 0.04, -0.3), Vector3(side * (0.42 - float(k) * 0.02), -0.2, -0.1)], [0.025, 0.025], 4, mt if k % 2 == 0 else a.lightened(0.2))
			hs.loft([[0.42, 0.34, 0.32], [0.48, 0.36, 0.34], [0.54, 0.32, 0.3]], 12, mt, true, false)
			hs.spike(Vector3(0.0, 0.5, -0.3), Vector3(0.0, 0.6, -1.0), 0.3, 0.07, 5, a, Vector3(0.0, 0.12, 0.0), a.lightened(0.4))
		elif style == "harvest":
			hs.loft([[0.36, 0.72, 0.68, 0.0, 0.04], [0.4, 0.74, 0.7, 0.0, 0.04], [0.44, 0.48, 0.46, 0.0, 0.04], [0.46, 0.34, 0.33, 0.0, 0.04]], 14, a.darkened(0.1), true, false)
			hs.loft([[0.44, 0.36, 0.35, 0.0, 0.05], [0.62, 0.3, 0.29, 0.0, 0.06], [0.8, 0.16, 0.16, 0.05, 0.1], [0.86, 0.06, 0.06, 0.12, 0.12]], 12, c.darkened(0.1), false, true, 0.0, c2)
		elif style == "sovereign":
			# ashen faceplate with burning eyes
			hs.loft([[0.05, 0.24, 0.1, 0.0, -0.24], [0.2, 0.3, 0.12, 0.0, -0.27], [0.38, 0.28, 0.1, 0.0, -0.24], [0.46, 0.18, 0.06, 0.0, -0.2]], 10, mt.darkened(0.25))
			for k in 3:
				hs.tube([Vector3(-0.14 + float(k) * 0.14, 0.44, -0.32), Vector3(-0.12 + float(k) * 0.12, 0.54, -0.32)], [0.018, 0.018], 4, d)
		else:
			hs.loft([[0.06, 0.2, 0.08, 0.0, -0.26], [0.2, 0.26, 0.1, 0.0, -0.28], [0.38, 0.24, 0.09, 0.0, -0.26]], 10, mt.darkened(0.2))
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.24 if style != "harvest" else 0.22, -0.29 if style not in ["barrow", "dead"] else -0.27), 0.125, 0.085, 0.055, 0.28, true)
	# crown
	match style:
		"pharaoh":
			pass
		"harvest":
			var cs := RpgForms.Sculpt.new()
			for k in 9:
				var ang := TAU * float(k) / 9.0
				cs.spike(Vector3(cos(ang) * 0.3, 0.5, sin(ang) * 0.29 + 0.04), Vector3(cos(ang) * 0.6, 1.0, sin(ang) * 0.5), 0.34 + 0.1 * sin(float(k) * 2.1), 0.075, 5, a.darkened(0.1 + 0.1 * (k % 2)), Vector3(cos(ang) * 0.1, 0.0, 0.0), a.lightened(0.3))
			_commit(head, cs, ctx["m"]["body"])
		"ember":
			_crown(ctx, head, Vector3(0.0, 0.46, 0.0), 0.3, 0.34, ctx["mt"], 5, true)
		"sovereign":
			_crown(ctx, head, Vector3(0.0, 0.44, 0.0), 0.32, 0.42, mt, 7, true)
		"ember_tyrant":
			_crown(ctx, head, Vector3(0.0, 0.46, 0.0), 0.3, 0.36, mt, 5, true)
		_:
			_crown(ctx, head, Vector3(0.0, 0.46, 0.0), 0.3, 0.38, mt if style != "barrow" else Color(0.5, 0.56, 0.52), 5, style == "barrow" or style == "dead")
	# arms with regal weapons
	for side in [-1.0, 1.0]:
		var arm := _arm(ctx, div, Vector3(side * 0.8, 0.4, 0.0), 1.05, 0.17, c2.darkened(0.05), mt, side, 0.3, 0.19)
		var bs := RpgForms.Sculpt.new()
		bs.loft([[-0.62, 0.22, 0.22, 0.0, 0.0], [-0.48, 0.26, 0.25, 0.0, 0.0], [-0.36, 0.22, 0.22, 0.0, 0.0]], 8, mt, true, true, 0.0, mt.lightened(0.12))
		bs.gem(Vector3(0.0, -0.46, -0.24), 0.07, 0.09, 0.05, a, 6)
		_commit(arm, bs, ctx["m"]["body"])
		var wk := String(ctx["r"].get("weapon", "scepter"))
		if style == "harvest":
			wk = "scythe"
		if style == "pharaoh":
			wk = "scepter"
		if side > 0.0:
			if style == "dead":
				wk = "sword"
			elif style == "sovereign":
				wk = "sword"
			_weapon_back(ctx, arm, wk, 1.05, -1.0, mt if style != "harvest" else a.lightened(0.2))
		else:
			if style == "harvest":
				# grain flail
				var fl := RpgForms.Sculpt.new()
				var hand := Vector3(0.0, -1.05, 0.0)
				fl.tube([hand + Vector3(0.0, 0.7, 0.06), hand + Vector3(0.0, -0.3, 0.06)], [0.05, 0.055], 6, d)
				fl.tube([hand + Vector3(0.0, -0.3, 0.06), hand + Vector3(-0.2, -0.64, -0.1), hand + Vector3(-0.3, -0.9, -0.2)], [0.035, 0.035, 0.03], 4, ctx["mt"].darkened(0.2))
				fl.gem(hand + Vector3(-0.3, -1.0, -0.24), 0.16, 0.24, 0.16, a.darkened(0.1), 6, a.lightened(0.25))
				_commit(arm, fl, ctx["m"]["body"])
			elif ctx["r"].get("shield", false):
				_shield(ctx, arm, 1.05, side)
	# legs / boots
	for side in [-1.0, 1.0]:
		_leg(ctx, div, Vector3(side * 0.32, -0.55, 0.0), 0.94, 0.24, c.darkened(0.12), mt.darkened(0.2), side, 0.0 if side < 0.0 else PI, 0.0)
	# boss ornaments: floating crown shards / grave stones / sun disc
	match style:
		"barrow":
			var g := RpgForms.Sculpt.new()
			for k in 5:
				var ang := TAU * float(k) / 5.0
				g.gem(Vector3(cos(ang) * 1.35, 1.0 + 0.22 * sin(float(k) * 2.2), sin(ang) * 1.2), 0.13, 0.3, 0.13, Color.WHITE, 5)
			g.gem(Vector3(0.0, 2.75, 0.0), 0.2, 0.34, 0.2, Color.WHITE, 6)
			_glow(ctx, g, true)
		"pharaoh":
			var g2 := RpgForms.Sculpt.new()
			g2.star(Vector3(0.0, 2.9, 0.18), 8, 0.74, 0.4, 0.14, Color.WHITE, Color.WHITE, 0.2)
			for k in 3:
				g2.gem(Vector3((float(k) - 1.0) * 0.9, 0.6, 0.3), 0.12, 0.2, 0.12, Color.WHITE, 6)
			_glow(ctx, g2, true)
		"sovereign", "ember":
			var g3 := RpgForms.Sculpt.new()
			for k in 6:
				var ang := TAU * float(k) / 6.0
				g3.gem(Vector3(cos(ang) * 1.05, 2.2 + 0.25 * sin(float(k) * 1.7), sin(ang) * 0.9 + 0.1), 0.1, 0.24, 0.1, Color.WHITE, 5)
			g3.gem(Vector3(0.0, 1.2, -0.55), 0.14, 0.2, 0.1, Color.WHITE, 6)
			_glow(ctx, g3, true)
		"dead":
			var g4 := RpgForms.Sculpt.new()
			for k in 4:
				g4.gem(Vector3((float(k) - 1.5) * 0.36, 2.5 + 0.2 * sin(float(k) * 2.0), 0.2), 0.08, 0.2, 0.08, Color.WHITE, 5)
			_glow(ctx, g4, true)
		"harvest":
			var g5 := RpgForms.Sculpt.new()
			g5.gem(Vector3(0.0, 0.28, -0.6), 0.13, 0.17, 0.08, Color.WHITE, 6)
			g5.gem(Vector3(0.0, 2.3, -0.2), 0.16, 0.2, 0.16, Color.WHITE, 6)
			_glow(ctx, g5, true)

# ---------------------------------------------------------------------------
# Tideglass, Whisperwood and the Greyspire causeway
# ---------------------------------------------------------------------------

static func _build_crab(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var body := _pivot(parent, Vector3(0.0, 0.52, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# domed salt-glass carapace
	s.loft([[-0.2, 0.62, 0.5, 0.0, 0.02], [0.0, 0.72, 0.58, 0.0, 0.02], [0.2, 0.62, 0.5, 0.0, 0.04], [0.36, 0.4, 0.34, 0.0, 0.06], [0.42, 0.12, 0.1, 0.0, 0.08]], 12, c, true, true, 0.0, c2)
	# pearl warts and glassy crystal growths on the shell
	for i in 9:
		var ang := -PI * 0.5 + (float(i % 5) - 2.0) * 0.52
		var row := float(i / 5)
		var rr := 0.5 - row * 0.2
		s.gem(Vector3(sin(ang) * rr, 0.22 + row * 0.14, cos(ang) * rr * 0.8 + 0.06), 0.075, 0.11 + 0.04 * sin(float(i) * 2.0), 0.075, a if i % 3 == 0 else c2.lightened(0.2), 6, a.lightened(0.4))
	# face plate and stalk eyes
	s.loft([[-0.06, 0.34, 0.12, 0.0, -0.46], [0.08, 0.4, 0.14, 0.0, -0.48], [0.2, 0.3, 0.1, 0.0, -0.44]], 10, c2.darkened(0.1))
	for side in [-1.0, 1.0]:
		s.tube([Vector3(side * 0.16, 0.28, -0.42), Vector3(side * 0.2, 0.44, -0.5), Vector3(side * 0.24, 0.54, -0.52)], [0.04, 0.035, 0.03], 5, c.darkened(0.1))
		s.gem(Vector3(side * 0.24, 0.56, -0.52), 0.07, 0.08, 0.07, a, 8)
		s.spike(Vector3(side * 0.12, 0.02, -0.5), Vector3(side * 0.5, -0.2, -1.0), 0.18, 0.045, 5, c2, Vector3.ZERO, a)
	_commit(body, s, ctx["m"]["body"])
	var g := RpgForms.Sculpt.new()
	for side in [-1.0, 1.0]:
		g.gem(Vector3(side * 0.24, 0.57, -0.55), 0.05, 0.06, 0.05, Color.WHITE, 8)
	g.gem(Vector3(0.0, 0.42, 0.12), 0.13, 0.16, 0.13, Color.WHITE, 6)
	_glow(ctx, g, true)
	# pincer arms (custom pivots with claws)
	for side in [-1.0, 1.0]:
		var arm := _pivot(body, Vector3(side * 0.56, 0.04, -0.24), "Arm")
		arm.set_meta("rest_x", 0.0)
		arm.set_meta("rest_z", side * 0.3)
		arm.set_meta("side", side)
		arm.rotation.z = side * 0.3
		var as_ := RpgForms.Sculpt.new()
		as_.tube([Vector3.ZERO, Vector3(side * 0.34, 0.08, -0.24), Vector3(side * 0.46, 0.04, -0.6)], [0.13, 0.14, 0.13], 6, c, true, true, c2.darkened(0.1))
		var cpos := Vector3(side * 0.46, 0.04, -0.72)
		as_.loft([[-0.1, 0.16, 0.1, cpos.x, cpos.z], [0.0, 0.24, 0.15, cpos.x, cpos.z], [0.12, 0.2, 0.12, cpos.x, cpos.z]], 8, c2, true, true, 0.0, a)
		# upper and lower pincer jaws
		as_.spike(cpos + Vector3(side * 0.1, 0.08, -0.1), Vector3(side * -0.25, 0.08, -1.0), 0.44, 0.11, 6, a.darkened(0.08), Vector3(side * 0.1, 0.1, 0.0), a.lightened(0.35), 0.6)
		as_.spike(cpos + Vector3(-side * 0.06, -0.08, -0.1), Vector3(side * 0.2, 0.04, -1.0), 0.36, 0.09, 6, c2, Vector3(side * -0.08, -0.06, 0.0), a, 0.6)
		_commit(arm, as_, ctx["m"]["body"])
		(ctx["arms"] as Array).append(arm)
	for side in [-1.0, 1.0]:
		for k in 3:
			_leg(ctx, body, Vector3(side * (0.56 - float(k) * 0.04), -0.06, -0.3 + float(k) * 0.3), 0.4, 0.065, c.darkened(0.08), d.lightened(0.08), side, -0.5 + float(k) * 0.5, 0.35, true)

static func _build_jelly(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var body := _pivot(parent, Vector3(0.0, 0.62, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# translucent-looking bell with scalloped skirt
	s.loft([[-0.1, 0.5, 0.5], [-0.02, 0.58, 0.58], [0.16, 0.56, 0.56], [0.36, 0.44, 0.44], [0.54, 0.28, 0.28], [0.64, 0.1, 0.1]], 14, c, true, true, 0.0, c2)
	for i in 8:
		var ang := TAU * float(i) / 8.0
		s.loft([[-0.24, 0.03, 0.03, cos(ang) * 0.5, sin(ang) * 0.5], [-0.12, 0.11, 0.1, cos(ang) * 0.48, sin(ang) * 0.48], [-0.04, 0.16, 0.13, cos(ang) * 0.44, sin(ang) * 0.44]], 6, c2.lerp(a, 0.25 + 0.2 * sin(float(i) * 1.9)), true, true)
	# inner organs
	s.gem(Vector3(0.0, 0.28, 0.0), 0.2, 0.3, 0.2, a, 6)
	for k in 3:
		s.loft([[0.12 - float(k) * 0.1, 0.26 - float(k) * 0.04, 0.26 - float(k) * 0.04], [0.16 - float(k) * 0.1, 0.25 - float(k) * 0.04, 0.25 - float(k) * 0.04]], 10, a.darkened(0.1 + float(k) * 0.1))
	_commit(body, s, ctx["m"]["body"])
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, 0.3, -0.02), 0.15, 0.22, 0.15, Color.WHITE, 8)
	g.gem(Vector3(0.0, -0.08, 0.0), 0.08, 0.12, 0.08, Color.WHITE, 6)
	_glow(ctx, g, true)
	_eyes(ctx, body, Vector3(0.0, 0.32, -0.47), 0.2, 0.06, 0.045, 0.3, true)
	# trailing tentacles as swishing appendages
	for i in 7:
		var ang := TAU * float(i) / 7.0
		var t := _pivot(body, Vector3(cos(ang) * 0.26, -0.06, sin(ang) * 0.26), "Leg")
		t.set_meta("rest", 0.0)
		t.set_meta("side", 1.0 if cos(ang) >= 0.0 else -1.0)
		t.set_meta("phase", float(i) * 0.9)
		t.set_meta("tentacle", true)
		var ts := RpgForms.Sculpt.new()
		var pts: Array = []
		var rad: Array = []
		for k in 6:
			var u := float(k) / 5.0
			pts.append(Vector3(cos(ang) * 0.14 * u + sin(u * 4.0 + float(i)) * 0.08, -u * (1.15 + 0.3 * sin(float(i) * 1.7)), sin(ang) * 0.14 * u + cos(u * 4.0 + float(i)) * 0.08))
			rad.append(0.075 * (1.0 - u * 0.72))
		ts.tube(pts, rad, 6, c2 if i % 2 == 0 else c, true, true, a)
		ts.gem(Vector3(pts[5]) + Vector3(0.0, -0.04, 0.0), 0.05, 0.08, 0.05, a.lightened(0.25), 6)
		_commit(t, ts, ctx["m"]["body"], false)
		(ctx["legs"] as Array).append(t)

static func _build_siren(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var body := _pivot(parent, Vector3(0.0, 1.05, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# slender torso and shell bodice
	s.loft([[-0.1, 0.2, 0.15], [0.16, 0.23, 0.17], [0.42, 0.3, 0.2], [0.58, 0.26, 0.17], [0.66, 0.12, 0.1]], 10, c2.lerp(c, 0.35), true, true, 0.0, a)
	s.loft([[0.26, 0.33, 0.24], [0.4, 0.34, 0.23], [0.5, 0.27, 0.19]], 10, a.darkened(0.25), true, true, 0.0, c)
	s.gem(Vector3(0.0, 0.4, -0.23), 0.075, 0.09, 0.05, a.lightened(0.2), 6)
	# webbed collar fins behind the shoulders
	for side in [-1.0, 1.0]:
		s.push(RpgForms.xf(Vector3(side * 0.2, 0.5, 0.12), Vector3(0.2, side * -0.5, side * 0.7)))
		s.slab(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.3, 0.34), Vector2(0.52, 0.2), Vector2(0.4, -0.06), Vector2(0.14, -0.16)]), 0.03, a.darkened(0.15), 0.04, c)
		s.pop()
	_commit(body, s, ctx["m"]["body"])
	var head := _pivot(body, Vector3(0.0, 0.74, 0.0), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([[-0.04, 0.14, 0.14, 0.0, -0.02], [0.06, 0.21, 0.2, 0.0, 0.0], [0.24, 0.22, 0.21, 0.0, 0.01], [0.4, 0.16, 0.16, 0.0, 0.04], [0.46, 0.06, 0.06, 0.0, 0.06]], 10, c2, true, true, 0.0, c.lightened(0.1))
	# fin ears
	for side in [-1.0, 1.0]:
		hs.push(RpgForms.xf(Vector3(side * 0.2, 0.18, 0.02), Vector3(0.0, side * 0.5, side * 1.0)))
		hs.slab(PackedVector2Array([Vector2(0.0, 0.06), Vector2(0.24, 0.17), Vector2(0.34, 0.04), Vector2(0.24, -0.1)]), 0.03, a, 0.035, c)
		hs.pop()
		# streaming hair strands
		for k in 3:
			hs.push(RpgForms.xf(Vector3(side * (0.14 + float(k) * 0.05), 0.24 - float(k) * 0.06, 0.1 + float(k) * 0.05), Vector3(0.5, side * 0.2, side * (0.3 - float(k) * 0.2))))
			hs.tatter_slab(0.18, 0.92 + 0.2 * sin(float(k) * 2.0), c.darkened(0.2 + 0.12 * float(k)), 0.035, 0.26, 0.04, c.darkened(0.4))
			hs.pop()
	hs.loft([[0.26, 0.23, 0.22, 0.0, 0.04], [0.4, 0.24, 0.22, 0.0, 0.05], [0.44, 0.2, 0.18, 0.0, 0.08]], 10, c.darkened(0.25), false, true)
	hs.gem(Vector3(0.0, 0.42, 0.1), 0.13, 0.17, 0.13, a, 6, a.lightened(0.3))
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.2, -0.195), 0.085, 0.07, 0.045, 0.32, true)
	# fish tail: a pivoting coiled tail with a broad fin
	var tail := _pivot(body, Vector3(0.0, -0.06, 0.04), "Tail")
	var ts := RpgForms.Sculpt.new()
	var pts: Array = []
	var rad: Array = []
	for k in 8:
		var u := float(k) / 7.0
		pts.append(Vector3(sin(u * 3.6) * 0.34, -u * 1.1, 0.16 + cos(u * 3.6) * 0.34 - 0.3 * u))
		rad.append(Vector2(0.2 * (1.0 - u * 0.74), 0.17 * (1.0 - u * 0.74)))
	ts.tube(pts, rad, 10, c, true, true, a.darkened(0.1))
	var tip: Vector3 = pts[7]
	for k in 5:
		var ang := (float(k) - 2.0) * 0.32
		ts.push(RpgForms.xf(tip, Vector3(-0.7, ang, 0.0)))
		ts.slab(PackedVector2Array([Vector2(-0.02, 0.05), Vector2(0.18, 0.05), Vector2(0.16, -0.42), Vector2(0.0, -0.58), Vector2(-0.16, -0.42), Vector2(-0.18, 0.05)]), 0.03, a.lerp(c2, float(k % 2) * 0.4), 0.04, c.darkened(0.2))
		ts.pop()
	# side fins along the coil
	for k in 2:
		for side in [-1.0, 1.0]:
			var p: Vector3 = pts[2 + k * 2] + Vector3(side * 0.14, 0.0, 0.0)
			ts.push(RpgForms.xf(p, Vector3(0.0, side * 0.4, side * 1.2)))
			ts.slab(PackedVector2Array([Vector2(0.0, 0.1), Vector2(0.3, 0.26), Vector2(0.46, 0.04), Vector2(0.3, -0.16)]), 0.03, a, 0.035, c)
			ts.pop()
	_commit(tail, ts, ctx["m"]["body"])
	ctx["tail"] = tail
	for side in [-1.0, 1.0]:
		var arm := _arm(ctx, body, Vector3(side * 0.3, 0.52, 0.0), 0.62, 0.07, c2.lerp(c, 0.3), c2.lightened(0.15), side, 0.5, 0.075)
		var gs := RpgForms.Sculpt.new()
		gs.gem(Vector3(side * 0.05, -0.7, -0.05), 0.09, 0.11, 0.09, a, 6)
		_commit(arm, gs, ctx["m"]["body"])
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, 1.96, 0.1), 0.1, 0.14, 0.1, Color.WHITE, 6)
	g.gem(Vector3(0.0, 1.28, -0.24), 0.06, 0.08, 0.05, Color.WHITE, 6)
	_glow(ctx, g, true)

static func _build_gale(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var body := _pivot(parent, Vector3(0.0, 1.1, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# coiled wind ribbon forming a tornado torso
	for i in 7:
		var t := float(i) / 6.0
		var r := 0.6 - 0.36 * t
		var y := -0.9 + t * 1.9
		var seg := 10
		var pts: Array = []
		var rad: Array = []
		for k in seg + 1:
			var ang := float(k) * 0.52 + float(i) * 0.7
			pts.append(Vector3(cos(ang) * r, y + sin(float(k) * 0.6) * 0.05, sin(ang) * r))
			rad.append(Vector2(0.05, 0.15 + 0.05 * sin(float(k) * 0.9 + float(i))))
		s.tube(pts, rad, 6, c.lerp(c2, t), true, true, a.lightened(0.2))
		if i % 2 == 0:
			s.gem(Vector3(cos(0.52 * seg + float(i) * 0.7) * r, y, sin(0.52 * seg + float(i) * 0.7) * r), 0.07, 0.1, 0.07, a.lightened(0.2), 5)
	# shoulders as curled gale horns
	for side in [-1.0, 1.0]:
		s.tube([Vector3(side * 0.3, 0.52, 0.0), Vector3(side * 0.62, 0.74, -0.06), Vector3(side * 0.72, 0.96, 0.1), Vector3(side * 0.5, 1.08, 0.2)], [0.15, 0.14, 0.1, 0.035], 6, c2, true, true, a)
	_commit(body, s, ctx["m"]["body"])
	var head := _pivot(body, Vector3(0.0, 0.95, 0.0), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([[-0.06, 0.14, 0.13], [0.06, 0.24, 0.22], [0.24, 0.24, 0.22], [0.36, 0.15, 0.14], [0.44, 0.05, 0.05, 0.06, 0.03]], 10, c, true, true, 0.0, c2)
	# streaming crest
	for k in 4:
		hs.spike(Vector3((float(k) - 1.5) * 0.08, 0.32, 0.08), Vector3((float(k) - 1.5) * 0.32, 0.7, 1.0), 0.52 + 0.14 * sin(float(k) * 1.9), 0.06, 5, c2, Vector3(0.0, -0.16, 0.1), a)
	hs.loft([[0.02, 0.14, 0.1, 0.0, -0.14], [0.16, 0.16, 0.1, 0.0, -0.18], [0.3, 0.12, 0.07, 0.0, -0.14]], 8, d.lightened(0.15))
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.2, -0.235), 0.09, 0.075, 0.04, 0.4, true)
	# wind-blade wings
	for side in [-1.0, 1.0]:
		_wing(ctx, body, Vector3(side * 0.3, 0.46, 0.12), 0.95, 0.62, c2, a, side, 0.3, 2, false)
	for side in [-1.0, 1.0]:
		var arm := _pivot(body, Vector3(side * 0.46, 0.42, -0.05), "Arm")
		arm.set_meta("rest_x", 0.0)
		arm.set_meta("rest_z", side * 0.4)
		arm.set_meta("side", side)
		arm.rotation.z = side * 0.4
		var as_ := RpgForms.Sculpt.new()
		as_.tube([Vector3.ZERO, Vector3(side * 0.2, -0.3, -0.14), Vector3(side * 0.14, -0.62, -0.34)], [0.13, 0.11, 0.08], 6, c, true, true, c2)
		as_.gem(Vector3(side * 0.14, -0.68, -0.38), 0.16, 0.18, 0.16, a, 6, a.lightened(0.4))
		_commit(arm, as_, ctx["m"]["body"])
		(ctx["arms"] as Array).append(arm)
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, 0.3, -0.34), 0.2, 0.3, 0.14, Color.WHITE, 8)
	g.gem(Vector3(0.0, 1.05, -0.34), 0.2, 0.28, 0.14, Color.WHITE, 8)
	g.gem(Vector3(0.0, -0.82, 0.0), 0.16, 0.2, 0.16, Color.WHITE, 6)
	_glow(ctx, g, true)
	var light := OmniLight3D.new()
	light.light_color = a
	light.light_energy = 1.6
	light.omni_range = 6.5
	light.position = Vector3(0.0, 0.3, -0.1)
	body.add_child(light)

static func _build_wraith(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var body := _pivot(parent, Vector3(0.0, 1.2, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# hollow mantle that narrows to a drifting tail
	s.loft([[-0.5, 0.3, 0.26, 0.0, 0.12], [-0.1, 0.5, 0.4, 0.0, 0.04], [0.3, 0.52, 0.38], [0.58, 0.36, 0.28, 0.0, 0.02], [0.74, 0.2, 0.18]], 12, c, true, true, 0.0, c2)
	for i in 9:
		var ang := TAU * float(i) / 9.0
		s.push(RpgForms.xf(Vector3(cos(ang) * 0.44, -0.32, sin(ang) * 0.34), Vector3(0.24, -ang, 0.16 * sin(float(i) * 2.0))))
		s.tatter_slab(0.26, 0.7 + 0.22 * sin(float(i) * 2.3), c2.lerp(d, 0.35 + 0.2 * cos(float(i) * 1.4)), 0.03, 0.34, 0.035, d)
		s.pop()
	# jagged ice-glass ribs across the chest
	for k in 4:
		var side := -1.0 if k % 2 == 0 else 1.0
		s.spike(Vector3(side * 0.1, 0.0 + float(k) * 0.1, -0.34), Vector3(side * 0.7, 0.3, -1.0), 0.34, 0.06, 5, a.darkened(0.2), Vector3.ZERO, a.lightened(0.3))
	_commit(body, s, ctx["m"]["body"])
	var head := _pivot(body, Vector3(0.0, 0.78, 0.0), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([[-0.02, 0.2, 0.2], [0.14, 0.28, 0.27], [0.34, 0.26, 0.25], [0.46, 0.2, 0.2, 0.0, 0.04], [0.58, 0.08, 0.1, 0.0, 0.12]], 10, c2.darkened(0.05), true, true, 0.0, c2)
	hs.loft([[0.02, 0.15, 0.13, 0.0, -0.12], [0.14, 0.19, 0.15, 0.0, -0.16], [0.3, 0.17, 0.13, 0.0, -0.14], [0.4, 0.1, 0.08, 0.0, -0.08]], 10, d)
	# crown of icicles
	for k in 5:
		var ang := PI + (float(k) - 2.0) * 0.5
		hs.spike(Vector3(cos(ang) * 0.24, 0.36, sin(ang) * 0.2), Vector3(cos(ang) * 0.4, 1.0, sin(ang) * 0.35), 0.34 + 0.12 * sin(float(k) * 2.2), 0.065, 5, a, Vector3.ZERO, a.lightened(0.4))
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.2, -0.27), 0.085, 0.065, 0.045, 0.35, true)
	for side in [-1.0, 1.0]:
		var arm := _arm(ctx, body, Vector3(side * 0.46, 0.44, 0.0), 0.78, 0.1, c2.darkened(0.06), a.darkened(0.1), side, 0.38, 0.12)
		if side > 0.0:
			_weapon_back(ctx, arm, "scythe", 0.78, -1.0, a.lightened(0.25))
		else:
			var fs := RpgForms.Sculpt.new()
			for k in 4:
				fs.spike(Vector3((float(k) - 1.5) * 0.04, -0.82, 0.0), Vector3((float(k) - 1.5) * 0.3, -1.0, -0.2), 0.32, 0.04, 5, a, Vector3(0.0, -0.06, 0.0), a.lightened(0.4))
			_commit(arm, fs, ctx["m"]["body"])
	# drifting tail wisp
	var tail := _pivot(body, Vector3(0.0, -0.5, 0.12), "Tail")
	var ts := RpgForms.Sculpt.new()
	ts.tube([Vector3.ZERO, Vector3(0.12, -0.3, -0.08), Vector3(-0.1, -0.6, 0.06), Vector3(0.06, -0.86, 0.12)], [0.24, 0.19, 0.12, 0.03], 8, c2, true, true, a)
	_commit(tail, ts, ctx["m"]["body"], false)
	ctx["tail"] = tail
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, 0.26, -0.38), 0.14, 0.2, 0.1, Color.WHITE, 6)
	g.gem(Vector3(0.0, -1.36, 0.12), 0.08, 0.12, 0.08, Color.WHITE, 6)
	for k in 3:
		g.gem(Vector3((float(k) - 1.0) * 0.42, -0.42 + 0.12 * sin(float(k) * 2.0), -0.1 + 0.18 * cos(float(k) * 2.0)), 0.055, 0.1, 0.055, Color.WHITE, 5)
	_glow(ctx, g, true)
	var light := OmniLight3D.new()
	light.light_color = a
	light.light_energy = 1.2
	light.omni_range = 5.0
	light.position = Vector3(0.0, 0.3, -0.3)
	body.add_child(light)

static func _build_fae(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var body := _pivot(parent, Vector3(0.0, 0.62, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	s.loft([[-0.28, 0.16, 0.15, 0.0, 0.06], [-0.08, 0.27, 0.24, 0.0, 0.02], [0.14, 0.26, 0.22], [0.3, 0.17, 0.15, 0.0, -0.02], [0.38, 0.08, 0.08]], 10, c2.lerp(c, 0.3), true, true, 0.0, a)
	# petal skirt
	for i in 7:
		var ang := TAU * float(i) / 7.0
		s.leaf(Vector3(cos(ang) * 0.2, -0.26, sin(ang) * 0.18 + 0.03), 0.42, 0.2, a.lerp(c2, 0.25 + 0.2 * sin(float(i) * 1.9)), Vector3(PI - 0.35 + 0.2 * cos(float(i)), -ang + PI * 0.5, 0.0))
	# petal collar
	for i in 6:
		var ang2 := TAU * float(i) / 6.0
		s.leaf(Vector3(cos(ang2) * 0.18, 0.32, sin(ang2) * 0.15 - 0.02), 0.28, 0.15, a, Vector3(2.4 + 0.3 * sin(float(i)), -ang2 + PI * 0.5, 0.0))
	_commit(body, s, ctx["m"]["body"])
	var head := _pivot(body, Vector3(0.0, 0.42, -0.02), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([[-0.04, 0.14, 0.14], [0.06, 0.21, 0.2], [0.22, 0.213, 0.205], [0.34, 0.15, 0.14], [0.38, 0.05, 0.05]], 10, c, true, true, 0.0, c2)
	# tall fox ears with bright inner fur
	for side in [-1.0, 1.0]:
		hs.push(RpgForms.xf(Vector3(side * 0.14, 0.32, 0.0), Vector3(-0.1, 0.0, side * -0.28)))
		hs.loft([[0.0, 0.09, 0.06], [0.14, 0.075, 0.045], [0.3, 0.02, 0.02]], 6, c, true, true, 0.0, d)
		hs.loft([[0.02, 0.05, 0.03, 0.0, -0.045], [0.14, 0.04, 0.02, 0.0, -0.035], [0.24, 0.012, 0.012, 0.0, -0.02]], 5, a)
		hs.pop()
		# cheek fluff
		hs.spike(Vector3(side * 0.17, 0.1, -0.06), Vector3(side * 0.8, -0.2, -0.5), 0.18, 0.055, 5, c2, Vector3.ZERO, a)
	# fox mask markings
	hs.loft([[0.06, 0.1, 0.06, 0.0, -0.17], [0.14, 0.12, 0.05, 0.0, -0.2], [0.2, 0.08, 0.04, 0.0, -0.18]], 8, a.lightened(0.15))
	hs.gem(Vector3(0.0, 0.08, -0.225), 0.035, 0.03, 0.03, d, 6)
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.18, -0.185), 0.085, 0.06, 0.04, 0.4, true)
	# butterfly wings from petal leaves
	for side in [-1.0, 1.0]:
		for pair in 2:
			var wing := _pivot(body, Vector3(side * 0.16, 0.18 - float(pair) * 0.1, 0.12), "Wing")
			wing.set_meta("side", side)
			var ws := RpgForms.Sculpt.new()
			var sz := 0.62 if pair == 0 else 0.44
			for k in 3:
				var ang: float = side * (0.2 + float(k) * 0.36)
				ws.push(RpgForms.xf(Vector3(side * 0.06, 0.02, 0.0), Vector3(0.0, 0.0, ang + (0.5 if pair == 1 else 0.0))))
				ws.slab(PackedVector2Array([Vector2(0.0, 0.04), Vector2(sz * 0.55, sz * 0.34 * (1.0 - float(k) * 0.18)), Vector2(sz, sz * 0.2), Vector2(sz * 0.9, -sz * 0.14), Vector2(sz * 0.45, -sz * 0.26), Vector2(0.0, -0.1)]), 0.028, a.lerp(c, 0.25 + 0.28 * float(k)), 0.04, c2.darkened(0.15))
				ws.pop()
				ws.gem(Vector3(side * sz * 0.66, 0.03, -0.02 - float(k) * 0.03), 0.06, 0.07, 0.05, a.lightened(0.35), 6)
			_commit(wing, ws, ctx["m"]["body"])
			(ctx["wings"] as Array).append(wing)
	# big bushy tail
	var tail := _pivot(body, Vector3(0.0, -0.16, 0.2), "Tail")
	var ts := RpgForms.Sculpt.new()
	ts.tube([Vector3.ZERO, Vector3(0.1, 0.1, 0.26), Vector3(0.22, 0.34, 0.4), Vector3(0.3, 0.62, 0.36)], [0.1, 0.2, 0.24, 0.06], 8, c, true, true, c2)
	ts.gem(Vector3(0.3, 0.66, 0.35), 0.13, 0.2, 0.13, a.lightened(0.2), 6, a.lightened(0.45))
	_commit(tail, ts, ctx["m"]["body"])
	ctx["tail"] = tail
	for side in [-1.0, 1.0]:
		var arm := _arm(ctx, body, Vector3(side * 0.27, 0.28, 0.0), 0.36, 0.06, c2.lerp(c, 0.2), c2.lightened(0.2), side, 0.42, 0.07)
		if side > 0.0:
			var st := RpgForms.Sculpt.new()
			var hand := Vector3(0.0, -0.36, 0.0)
			st.tube([hand + Vector3(0.0, 0.5, 0.04), hand + Vector3(0.0, -0.28, 0.04)], [0.03, 0.034], 6, d.lightened(0.12))
			st.leaf(hand + Vector3(0.0, 0.64, 0.04), 0.36, 0.24, a, Vector3(0.0, 0.0, 0.3))
			st.leaf(hand + Vector3(0.1, 0.58, 0.04), 0.26, 0.18, a.lightened(0.2), Vector3(0.0, 0.0, 1.1))
			st.leaf(hand + Vector3(-0.1, 0.58, 0.04), 0.26, 0.18, a.lightened(0.2), Vector3(0.0, 0.0, -0.5))
			st.gem(hand + Vector3(0.0, 0.56, 0.04), 0.1, 0.13, 0.1, a.lightened(0.4), 6)
			_commit(arm, st, ctx["m"]["body"])
		_leg(ctx, body, Vector3(side * 0.12, -0.24, 0.0), 0.36, 0.065, c.darkened(0.1), d.lightened(0.12), side, 0.0 if side < 0.0 else PI, 0.0)
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, 0.12, -0.22), 0.07, 0.1, 0.05, Color.WHITE, 6)
	g.gem(Vector3(0.0, 0.86, 0.08), 0.08, 0.11, 0.08, Color.WHITE, 6)
	_glow(ctx, g, true)

static func _build_tortoise(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var body := _pivot(parent, Vector3(0.0, 0.5, 0.06), "Body")
	var s := RpgForms.Sculpt.new()
	# high domed moss-backed shell
	s.loft([[-0.1, 0.58, 0.72], [0.1, 0.66, 0.8], [0.32, 0.58, 0.7], [0.5, 0.42, 0.5], [0.6, 0.22, 0.26], [0.64, 0.06, 0.08]], 14, c, true, true, 0.0, c2)
	# scute plates down the spine
	for k in 5:
		var z := 0.5 - float(k) * 0.25
		var y := 0.6 - absf(z) * 0.32
		s.gem(Vector3(0.0, y, z), 0.2, 0.13, 0.2, c2.lightened(0.1), 6, a.darkened(0.1))
		for side in [-1.0, 1.0]:
			s.gem(Vector3(side * 0.3, y - 0.1, z), 0.15, 0.1, 0.17, c.darkened(0.08), 6, a.darkened(0.15))
	# plated belly and tail
	s.loft([[-0.18, 0.5, 0.62], [-0.08, 0.56, 0.68], [0.0, 0.54, 0.66]], 12, c2.darkened(0.15))
	s.spike(Vector3(0.0, 0.04, 0.74), Vector3(0.0, -0.1, 1.0), 0.34, 0.1, 6, c2.darkened(0.1), Vector3(0.0, -0.08, 0.0), c)
	# lush moss and little mushrooms on the shell
	for i in 8:
		var ang := float(i) * 1.9
		var rr := 0.26 + 0.1 * sin(float(i) * 2.3)
		var my := 0.58 - rr * 0.3
		s.loft([[my, 0.15, 0.13, cos(ang) * rr, sin(ang) * rr * 1.1], [my + 0.08, 0.18, 0.15, cos(ang) * rr, sin(ang) * rr * 1.1], [my + 0.13, 0.1, 0.09, cos(ang) * rr, sin(ang) * rr * 1.1]], 7, a.darkened(0.06 * (i % 3)), true, true, 0.0, a.lightened(0.2))
	for k in 3:
		var mp := Vector3(-0.24 + float(k) * 0.2, 0.6 - 0.04 * float(k % 2), -0.3 + float(k) * 0.26)
		s.tube([mp, mp + Vector3(0.0, 0.14, 0.0)], [0.035, 0.028], 5, Color(0.9, 0.86, 0.76))
		s.push(RpgForms.xf(mp + Vector3(0.0, 0.14, 0.0)))
		s.loft([[0.0, 0.06, 0.06], [0.04, 0.13, 0.13], [0.09, 0.06, 0.06]], 8, Color(0.84, 0.46, 0.34), true, true, 0.0, Color(0.96, 0.7, 0.52))
		s.pop()
	_commit(body, s, ctx["m"]["body"])
	var head := _pivot(body, Vector3(0.0, 0.0, -0.58), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([[-0.04, 0.16, 0.16, 0.0, 0.06], [0.06, 0.21, 0.22, 0.0, 0.0], [0.2, 0.2, 0.22, 0.0, -0.04], [0.3, 0.14, 0.16, 0.0, -0.06], [0.34, 0.07, 0.08, 0.0, -0.06]], 10, c2.lerp(a, 0.25), true, true, 0.0, c2)
	hs.loft([[0.0, 0.14, 0.1, 0.0, -0.16], [0.1, 0.18, 0.1, 0.0, -0.2], [0.24, 0.14, 0.08, 0.0, -0.2]], 8, c2.lightened(0.1))
	# beak lip
	hs.spike(Vector3(0.0, 0.12, -0.28), Vector3(0.0, -0.25, -1.0), 0.13, 0.06, 5, d.lightened(0.2), Vector3(0.0, -0.03, 0.0))
	# leafy brow
	for side in [-1.0, 1.0]:
		hs.leaf(Vector3(side * 0.14, 0.34, 0.0), 0.26, 0.14, a, Vector3(-0.5, side * 0.5, side * 0.8))
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.2, -0.155), 0.11, 0.055, 0.045, 0.25, true)
	for side in [-1.0, 1.0]:
		_leg(ctx, body, Vector3(side * 0.42, -0.1, -0.34), 0.36, 0.15, c2.darkened(0.05), c.darkened(0.1), side, 0.0 if side < 0.0 else PI, 0.0, true)
		_leg(ctx, body, Vector3(side * 0.42, -0.1, 0.4), 0.34, 0.17, c2.darkened(0.05), c.darkened(0.1), side, PI, 0.0, true)
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, 0.46, 0.3), 0.07, 0.1, 0.07, Color.WHITE, 6)
	_glow(ctx, g, true)

static func _build_knight(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var mt: Color = ctx["mt"]
	var style: String = ctx["style"]
	var h := float((ctx["spec"] as Dictionary).get("height", 2.3))
	var div := _pivot(parent, Vector3(0.0, h * 0.56, 0.0), "Body")
	var top := h * 0.42
	var s := RpgForms.Sculpt.new()
	# cuirass, faulds and gorget
	s.loft([[-0.12, 0.28, 0.22], [0.04, 0.3, 0.24], [0.2, 0.36, 0.27, 0.0, -0.02], [top * 0.84, 0.46, 0.3], [top, 0.3, 0.22], [top + 0.08, 0.16, 0.15]], 10, mt.darkened(0.12), true, true, 0.0, c)
	s.loft([[-0.3, 0.36, 0.28], [-0.2, 0.34, 0.26], [-0.12, 0.3, 0.22]], 10, c2.darkened(0.1), true, true)
	s.gem(Vector3(0.0, top * 0.62, -0.3), 0.11, 0.14, 0.06, a, 6, a.lightened(0.3))
	# tabard
	if style == "rootbound" or style == "sentry" or style == "captain":
		var tc: Color = a.darkened(0.25) if style == "rootbound" else (a.darkened(0.15) if style == "captain" else c2.darkened(0.05))
		s.push(RpgForms.xf(Vector3(0.0, -0.04, -0.3), Vector3(-0.06, 0.0, 0.0)))
		s.tatter_slab(0.4, h * 0.46, tc, 0.035, 0.26, 0.04, d)
		s.pop()
		s.push(RpgForms.xf(Vector3(0.0, top * 0.7, 0.3), Vector3(0.14, 0.0, 0.0)))
		s.tatter_slab(0.5, h * 0.72, tc.darkened(0.15), 0.035, 0.3, 0.04, d)
		s.pop()
	if style == "rootbound":
		# living roots and moss creeping over the plate
		for k in 5:
			var side := -1.0 if k % 2 == 0 else 1.0
			s.tube([Vector3(side * 0.3, top * (0.2 + 0.16 * float(k / 2)), -0.2), Vector3(side * 0.1, top * (0.5 + 0.12 * float(k / 2)), -0.3), Vector3(-side * 0.18, top * (0.3 + 0.16 * float(k / 2)), -0.27)], [0.065, 0.055, 0.035], 5, c.darkened(0.05), true, true, c2)
		for k in 4:
			s.loft([[top * 0.72, 0.2, 0.16, (float(k) - 1.5) * 0.18, 0.06], [top * 0.82, 0.24, 0.19, (float(k) - 1.5) * 0.18, 0.06], [top * 0.88, 0.13, 0.1, (float(k) - 1.5) * 0.18, 0.06]], 7, a.darkened(0.15 + 0.06 * float(k % 2)), true, true, 0.0, a.lightened(0.2))
	elif style == "obsidian":
		# sharp glass shards erupting from the shoulders and back
		for k in 4:
			var ang := (float(k) - 1.5) * 0.5
			s.spike(Vector3(sin(ang) * 0.46, top * 0.8, 0.16 + cos(ang) * 0.08), Vector3(sin(ang) * 0.6, 0.8, 0.6), 0.62 + 0.2 * sin(float(k) * 2.0), 0.1, 5, d.lightened(0.1), Vector3.ZERO, a)
		for k in 3:
			s.gem(Vector3((float(k) - 1.0) * 0.15, top * (0.4 + 0.14 * float(k % 2)), -0.3), 0.055, 0.13, 0.05, a, 4)
	# pauldrons
	for side in [-1.0, 1.0]:
		s.loft([[top - 0.16, 0.2, 0.22, side * 0.46, 0.0], [top - 0.04, 0.27, 0.28, side * 0.44, 0.0], [top + 0.1, 0.19, 0.2, side * 0.39, 0.0], [top + 0.16, 0.07, 0.08, side * 0.36, 0.0]], 8, mt.lightened(0.06) if style != "rootbound" else c, true, true, 0.0, mt)
		if style == "sentry" or style == "captain" or style == "obsidian":
			s.spike(Vector3(side * 0.5, top + 0.04, 0.0), Vector3(side * 0.6, 0.8, 0.1), 0.34 if style == "sentry" else 0.46, 0.075, 5, a, Vector3.ZERO, a.lightened(0.3))
	_commit(div, s, ctx["m"]["body"])
	var head := _pivot(div, Vector3(0.0, top + 0.1, -0.02), "Head")
	var hs := RpgForms.Sculpt.new()
	var hc := 0.34 / 0.34
	hs.loft([[-0.02, 0.16, 0.16], [0.08, 0.215, 0.21], [0.24, 0.22, 0.21], [0.36, 0.17, 0.17], [0.42, 0.08, 0.09]], 10, mt if style != "rootbound" else c2, true, true, 0.0, mt.lightened(0.1))
	# visor slit and faceplate
	var fc: Color = c2.darkened(0.2) if style != "rootbound" else c.darkened(0.2)
	hs.loft([[0.04, 0.14, 0.06, 0.0, -0.16], [0.16, 0.19, 0.07, 0.0, -0.19], [0.28, 0.15, 0.06, 0.0, -0.17]], 8, fc)
	hs.loft([[0.18, 0.17, 0.07, 0.0, -0.165], [0.23, 0.18, 0.08, 0.0, -0.17], [0.28, 0.16, 0.07, 0.0, -0.165]], 8, d)
	# crest / horns by style
	match style:
		"captain":
			hs.loft([[0.3, 0.04, 0.24, 0.0, 0.04], [0.46, 0.05, 0.3, 0.0, 0.08], [0.6, 0.03, 0.26, 0.0, 0.18], [0.64, 0.02, 0.12, 0.0, 0.28]], 6, a.lightened(0.1), true, true, 0.0, a.darkened(0.15))
			for side in [-1.0, 1.0]:
				hs.spike(Vector3(side * 0.2, 0.26, 0.0), Vector3(side * 0.7, 0.7, 0.1), 0.34, 0.065, 5, a, Vector3(0.0, 0.1, 0.0), a.lightened(0.4))
		"sentry":
			hs.loft([[0.34, 0.04, 0.2, 0.0, 0.04], [0.48, 0.04, 0.24, 0.0, 0.08], [0.58, 0.03, 0.16, 0.0, 0.16]], 6, a.darkened(0.1), true, true, 0.0, a.lightened(0.2))
		"rootbound":
			_crown(ctx, head, Vector3(0.0, 0.34, 0.0), 0.24, 0.3, c, 4, true, false)
			for k in 4:
				hs.leaf(Vector3((float(k) - 1.5) * 0.14, 0.4, 0.08), 0.26, 0.14, a, Vector3(0.4, float(k) * 0.7, 0.8))
		"obsidian":
			_crown(ctx, head, Vector3(0.0, 0.34, 0.0), 0.24, 0.34, d.lightened(0.08), 6, false, true)
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.21, -0.2), 0.085, 0.07, 0.032, 0.25, false)
	# arms and wargear
	var arm_len := h * 0.38
	for side in [-1.0, 1.0]:
		var arm := _arm(ctx, div, Vector3(side * 0.5, top - 0.1, 0.0), arm_len, 0.105, c2.darkened(0.05), mt, side, 0.3, 0.125)
		var bs := RpgForms.Sculpt.new()
		bs.loft([[-arm_len * 0.82, 0.14, 0.14, 0.0, 0.0], [-arm_len * 0.64, 0.16, 0.16, 0.0, 0.0], [-arm_len * 0.5, 0.13, 0.13, 0.0, 0.0]], 8, mt.lightened(0.05), true, true)
		_commit(arm, bs, ctx["m"]["body"])
		var wk := String(ctx["r"].get("weapon", "sword"))
		if style == "rootbound":
			wk = "sword"
		if side > 0.0:
			_weapon_back(ctx, arm, wk, arm_len, -1.0, a.lightened(0.22) if style == "rootbound" else mt.lightened(0.12))
		elif ctx["r"].get("shield", false):
			_shield(ctx, arm, arm_len, side)
		elif style == "rootbound":
			# thorned round shield
			var sh := RpgForms.Sculpt.new()
			sh.push(RpgForms.xf(Vector3(-0.1, -arm_len * 0.62, -0.18), Vector3(0.0, 0.25, 0.0)))
			sh.loft([[0.0, 0.36, 0.36], [0.04, 0.38, 0.38], [0.1, 0.3, 0.3], [0.14, 0.12, 0.12]], 10, c, true, true, 0.0, a.darkened(0.1))
			sh.pop()
			_commit(arm, sh, ctx["m"]["body"])
	for side in [-1.0, 1.0]:
		_leg(ctx, div, Vector3(side * 0.2, -0.08, 0.0), h * 0.56 - 0.12, 0.14, mt.darkened(0.15), mt.darkened(0.28), side, 0.0 if side < 0.0 else PI, 0.0)
	# glowing accent by style
	var g := RpgForms.Sculpt.new()
	match style:
		"rootbound":
			g.gem(Vector3(0.0, 0.2, -0.42), 0.08, 0.11, 0.05, Color.WHITE, 6)
			g.gem(Vector3(0.0, top + 0.52, 0.0), 0.07, 0.1, 0.07, Color.WHITE, 6)
		"obsidian":
			g.gem(Vector3(0.0, 0.2, -0.42), 0.08, 0.11, 0.05, Color.WHITE, 6)
			for k in 3:
				g.gem(Vector3((float(k) - 1.0) * 0.4, top + 0.56 + 0.1 * sin(float(k) * 2.0), 0.2), 0.07, 0.16, 0.07, Color.WHITE, 5)
		_:
			g.gem(Vector3(0.0, top * 0.62, -0.37), 0.075, 0.1, 0.05, Color.WHITE, 6)
			g.gem(Vector3(0.0, top + 0.62, 0.02), 0.06, 0.09, 0.06, Color.WHITE, 6)
	_glow(ctx, g, true)

static func _build_golem(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var mt: Color = ctx["mt"]
	var style: String = ctx["style"]
	var h := float((ctx["spec"] as Dictionary).get("height", 3.0))
	var div := _pivot(parent, Vector3(0.0, h * 0.5, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# massive boulder torso, narrower hips
	s.loft([[-h * 0.14, 0.34, 0.28, 0.0, 0.02], [-h * 0.04, 0.44, 0.36, 0.0, 0.02], [h * 0.14, 0.56, 0.44], [h * 0.3, 0.64, 0.46, 0.0, 0.02], [h * 0.38, 0.5, 0.38, 0.0, 0.04], [h * 0.42, 0.3, 0.26, 0.0, 0.06]], 10, c, true, true, 0.0, c2)
	# chunked stone plates
	for i in 8:
		var ang := TAU * float(i) / 8.0
		var y := h * (0.08 + 0.06 * float(i % 3))
		s.loft([[y - 0.1, 0.16, 0.14, cos(ang) * 0.44, sin(ang) * 0.34], [y + 0.02, 0.2, 0.17, cos(ang) * 0.48, sin(ang) * 0.38], [y + 0.12, 0.12, 0.1, cos(ang) * 0.44, sin(ang) * 0.34]], 6, c2.lerp(c, 0.4 + 0.3 * sin(float(i) * 1.7)))
	# shoulder boulders
	for side in [-1.0, 1.0]:
		s.gem(Vector3(side * 0.62, h * 0.36, 0.0), 0.3, 0.32, 0.36, (mt if (style == "stormward" or style == "reliquary") else c2), 7, c)
	# hollow chest socket
	s.loft([[h * 0.12, 0.2, 0.07, 0.0, -0.4], [h * 0.22, 0.26, 0.08, 0.0, -0.44], [h * 0.32, 0.18, 0.06, 0.0, -0.4]], 10, d)
	# style-specific masonry
	match style:
		"cinder":
			for k in 5:
				s.gem(Vector3((float(k) - 2.0) * 0.16, h * 0.2 + 0.1 * sin(float(k) * 2.0), -0.46 + absf(float(k) - 2.0) * 0.04), 0.045, 0.12, 0.05, a, 4)
			for k in 3:
				s.tube([Vector3((float(k) - 1.0) * 0.3, h * 0.4, 0.2), Vector3((float(k) - 1.0) * 0.34, h * 0.54, 0.24), Vector3((float(k) - 1.0) * 0.3, h * 0.6, 0.3)], [0.12, 0.1, 0.13], 6, d.lightened(0.08))
				s.flame(Vector3((float(k) - 1.0) * 0.3, h * 0.6, 0.3), 0.5 + 0.16 * sin(float(k) * 2.0), 0.24, a.lightened(0.2), a.lightened(0.6), 3)
		"reliquary":
			for k in 3:
				s.push(RpgForms.xf(Vector3(0.0, h * 0.2, -0.47), Vector3(-0.1, 0.0, 0.0)))
				s.glyph(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, 0.5, 0.07, a, k)
				s.pop()
			s.loft([[h * 0.36, 0.5, 0.46], [h * 0.42, 0.52, 0.48], [h * 0.46, 0.44, 0.4]], 10, mt, true, false)
		"rime":
			for k in 6:
				var ang := PI + (float(k) - 2.5) * 0.44
				s.spike(Vector3(cos(ang) * 0.34, h * 0.38, 0.1 + sin(ang) * 0.1), Vector3(cos(ang) * 0.5, 1.0, 0.25), 0.66 + 0.24 * sin(float(k) * 2.1), 0.13, 5, a.darkened(0.3), Vector3.ZERO, a.lightened(0.4))
			for k in 3:
				s.gem(Vector3((float(k) - 1.0) * 0.28, h * 0.22, -0.47), 0.08, 0.16, 0.07, a, 5)
		"stormward":
			for side in [-1.0, 1.0]:
				s.tube([Vector3(side * 0.58, h * 0.44, 0.04), Vector3(side * 0.66, h * 0.58, 0.08), Vector3(side * 0.6, h * 0.72, 0.06)], [0.075, 0.06, 0.03], 6, mt.lightened(0.1), true, true, a)
				s.loft([[h * 0.72, 0.09, 0.09, side * 0.6, 0.06], [h * 0.75, 0.15, 0.15, side * 0.6, 0.06], [h * 0.78, 0.06, 0.06, side * 0.6, 0.06]], 8, mt, true, true)
			for k in 4:
				s.gem(Vector3((float(k) - 1.5) * 0.2, h * 0.28 - absf(float(k) - 1.5) * 0.03, -0.46), 0.06, 0.14, 0.06, a, 4)
	_commit(div, s, ctx["m"]["body"])
	var head := _pivot(div, Vector3(0.0, h * 0.44, -0.02), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([[0.0, 0.2, 0.2], [0.06, 0.27, 0.26], [0.22, 0.26, 0.25], [0.32, 0.18, 0.18], [0.36, 0.08, 0.08]], 8, c2 if style == "rime" or style == "reliquary" else c, true, true, 0.0, c2.lightened(0.06))
	hs.loft([[0.06, 0.18, 0.06, 0.0, -0.2], [0.16, 0.22, 0.07, 0.0, -0.22], [0.26, 0.16, 0.05, 0.0, -0.2]], 8, d)
	if style == "cinder" or style == "stormward":
		_crown(ctx, head, Vector3(0.0, 0.3, 0.0), 0.26, 0.32, c2.darkened(0.1) if style == "cinder" else mt, 5, style == "cinder", false)
	elif style == "rime":
		for k in 5:
			var ang2 := PI + (float(k) - 2.0) * 0.45
			hs.spike(Vector3(cos(ang2) * 0.22, 0.28, sin(ang2) * 0.2), Vector3(cos(ang2) * 0.5, 1.0, sin(ang2) * 0.4), 0.38 + 0.14 * sin(float(k) * 2.0), 0.075, 5, a.darkened(0.2), Vector3.ZERO, a.lightened(0.4))
	elif style == "reliquary":
		hs.loft([[0.32, 0.24, 0.23], [0.38, 0.28, 0.26], [0.44, 0.2, 0.2]], 8, mt, true, true)
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.16, -0.23), 0.11, 0.075, 0.04, 0.25, false)
	# boulder arms on heavy pivots
	for side in [-1.0, 1.0]:
		var arm := _arm(ctx, div, Vector3(side * 0.68, h * 0.34, 0.0), h * 0.3, 0.2, c2.darkened(0.05), (mt if (style == "reliquary" or style == "stormward") else c), side, 0.38, 0.27)
		var fs := RpgForms.Sculpt.new()
		for k in 3:
			fs.gem(Vector3((float(k) - 1.0) * 0.16, -h * 0.3 - 0.34, -0.12), 0.11, 0.17, 0.12, (a.darkened(0.15) if style == "cinder" else c.darkened(0.08)), 6, (a.lightened(0.3) if style == "rime" else c.lightened(0.06)))
		if style == "rime":
			fs.spike(Vector3(0.0, -h * 0.3 - 0.1, 0.1), Vector3(0.0, -0.5, 0.9), 0.4, 0.09, 5, a.darkened(0.2), Vector3.ZERO, a.lightened(0.4))
		if style == "cinder":
			fs.gem(Vector3(0.0, -h * 0.22, -0.2), 0.07, 0.16, 0.06, a, 4)
		_commit(arm, fs, ctx["m"]["body"])
		_leg(ctx, div, Vector3(side * 0.28, -h * 0.08, 0.02), h * 0.44, 0.22, c.darkened(0.08), c2.darkened(0.2), side, 0.0 if side < 0.0 else PI, 0.0)
	# core and orbiting stones
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, h * 0.22, -0.36), 0.17, 0.24, 0.14, Color.WHITE, 8)
	g.gem(Vector3(0.0, h * 0.44 + 0.44, 0.0), 0.08, 0.12, 0.08, Color.WHITE, 6)
	var orbit := {"cinder": 3, "reliquary": 4, "rime": 4, "stormward": 3}
	for k in int(orbit.get(style, 3)):
		var ang := TAU * float(k) / float(int(orbit.get(style, 3)))
		g.gem(Vector3(cos(ang) * (0.9 + 0.1 * jitter(k)), h * (0.36 + 0.1 * sin(float(k) * 2.1)), sin(ang) * 0.8), 0.12, 0.22, 0.12, Color.WHITE, 5)
	_glow(ctx, g, true)
	var light := OmniLight3D.new()
	light.light_color = a
	light.light_energy = 1.8
	light.omni_range = 7.5
	light.position = Vector3(0.0, h * 0.24, -0.5)
	div.add_child(light)

static func jitter(k: int) -> float:
	return sin(float(k) * 2.3)

static func _build_acolyte(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var mt: Color = ctx["mt"]
	var style: String = ctx["style"]
	var h := float((ctx["spec"] as Dictionary).get("height", 2.0))
	var div := _pivot(parent, Vector3(0.0, h * 0.5, 0.0), "Body")
	var top := h * 0.36
	var s := RpgForms.Sculpt.new()
	# long flowing vestment that hovers above the ground
	s.loft([[-h * 0.5, 0.2, 0.16, 0.0, 0.16], [-h * 0.36, 0.36, 0.3, 0.0, 0.08], [-h * 0.08, 0.46, 0.36], [top * 0.5, 0.38, 0.3], [top * 0.89, 0.44, 0.3], [top, 0.26, 0.2], [top + 0.08, 0.14, 0.13]], 12, c, true, true, 0.0, c2)
	for i in 9:
		var ang := TAU * float(i) / 9.0
		s.push(RpgForms.xf(Vector3(cos(ang) * 0.38, -h * 0.2, sin(ang) * 0.3 + 0.03), Vector3(0.16, -ang, 0.14 * sin(float(i) * 2.1))))
		s.tatter_slab(0.26, h * 0.36 + 0.16 * sin(float(i) * 2.0), c2.darkened(0.12 + 0.1 * float(i % 2)), 0.03, 0.32, 0.03, d)
		s.pop()
	# sash and stole
	s.push(RpgForms.xf(Vector3(0.0, top * 0.8, -0.3), Vector3(-0.06, 0.0, 0.0)))
	s.tatter_slab(0.22, h * 0.52, a.darkened(0.2), 0.035, 0.18, 0.035, a.darkened(0.45))
	s.pop()
	for k in 3:
		s.glyph(Vector3(-0.1, top * 0.16 + float(k) * h * 0.14, -0.34 - 0.02 * float(k % 2)), Vector3.RIGHT, Vector3.UP, 0.2, 0.04, a.lightened(0.15), k + (1 if style == "storm" else 0))
	_commit(div, s, ctx["m"]["body"])
	# shoulder mantle by style
	if style == "storm":
		for side in [-1.0, 1.0]:
			_wing(ctx, div, Vector3(side * 0.34, top * 0.86, 0.16), 0.86, 0.62, c2, a, side, 0.3, 2, false)
	elif style == "herald" or style == "hollow":
		for k in 5:
			var ang := PI * 0.5 + (float(k) - 2.0) * 0.4
			s = RpgForms.Sculpt.new()
			s.push(RpgForms.xf(Vector3(cos(ang) * 0.42, top * 0.9, sin(ang) * 0.3 + 0.06), Vector3(0.3, -ang, 0.0)))
			s.tatter_slab(0.3, h * 0.62 + 0.2 * sin(float(k) * 2.0), c2.lerp(a, 0.15 + 0.1 * float(k % 2)), 0.035, 0.34, 0.04, d)
			s.pop()
			_commit(div, s, ctx["m"]["body"])
	elif style == "rootbound":
		for k in 4:
			s = RpgForms.Sculpt.new()
			s.loft([[top * 0.8, 0.2, 0.16, (float(k) - 1.5) * 0.14, 0.04], [top * 0.88, 0.25, 0.19, (float(k) - 1.5) * 0.14, 0.04], [top * 0.95, 0.13, 0.1, (float(k) - 1.5) * 0.14, 0.04]], 7, a.darkened(0.12 + 0.07 * float(k % 2)), true, true, 0.0, a.lightened(0.22))
			_commit(div, s, ctx["m"]["body"])
	elif style == "drowned":
		for side in [-1.0, 1.0]:
			s = RpgForms.Sculpt.new()
			for k in 3:
				s.spike(Vector3(side * 0.38, top * 0.86, 0.06 + float(k) * 0.06), Vector3(side * (0.5 - float(k) * 0.12), 0.8 + float(k) * 0.2, 0.3), 0.34 + 0.12 * sin(float(k) * 2.0 + side), 0.07, 5, a.darkened(0.2), Vector3(side * 0.1, 0.0, 0.0), a.lightened(0.3))
			_commit(div, s, ctx["m"]["body"])
	var head := _pivot(div, Vector3(0.0, top + 0.1, -0.01), "Head")
	var hs := RpgForms.Sculpt.new()
	if style == "hollow" or style == "herald":
		# porcelain mask with a vertical crack
		hs.loft([[-0.02, 0.15, 0.15], [0.08, 0.2, 0.2], [0.24, 0.21, 0.2], [0.38, 0.17, 0.16], [0.46, 0.12, 0.12, 0.0, 0.04], [0.58, 0.06, 0.08, 0.0, 0.12]], 10, c2, true, true, 0.0, c)
		hs.loft([[0.04, 0.15, 0.06, 0.0, -0.14], [0.18, 0.19, 0.07, 0.0, -0.18], [0.32, 0.14, 0.05, 0.0, -0.15]], 10, Color(0.9, 0.88, 0.84))
		hs.tube([Vector3(0.03, 0.06, -0.21), Vector3(-0.02, 0.16, -0.23), Vector3(0.03, 0.24, -0.24), Vector3(-0.01, 0.32, -0.21)], [0.012, 0.014, 0.014, 0.008], 4, d)
	else:
		hs.loft([[0.0, 0.2, 0.2], [0.14, 0.27, 0.26], [0.32, 0.25, 0.24], [0.44, 0.17, 0.17, 0.0, 0.04], [0.5, 0.06, 0.06, 0.0, 0.1]], 10, c2.darkened(0.06), true, true, 0.0, c2)
		hs.loft([[0.02, 0.15, 0.12, 0.0, -0.12], [0.14, 0.19, 0.14, 0.0, -0.16], [0.3, 0.17, 0.12, 0.0, -0.14], [0.4, 0.1, 0.07, 0.0, -0.08]], 10, d)
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.2, -0.215 if style in ["hollow", "herald"] else -0.27), 0.085, 0.065, 0.04, 0.3, true)
	# headgear by style
	match style:
		"rootbound", "storm":
			_crown(ctx, head, Vector3(0.0, 0.36, 0.0), 0.23, 0.28, d.lightened(0.08), 4, true, false)
		"herald":
			_crown(ctx, head, Vector3(0.0, 0.4, 0.02), 0.24, 0.34, mt, 5, true, true)
		"hollow":
			for k in 3:
				var ang := (float(k) - 1.0) * 0.6
				hs.spike(Vector3(sin(ang) * 0.2, 0.4, 0.02), Vector3(sin(ang) * 0.5, 1.0, 0.2), 0.38 + 0.12 * sin(float(k) * 2.0), 0.06, 5, d.lightened(0.1), Vector3.ZERO, a)
		"drowned":
			for k in 4:
				hs.spike(Vector3((float(k) - 1.5) * 0.1, 0.36, 0.0), Vector3((float(k) - 1.5) * 0.35, 1.0, 0.1), 0.3 + 0.1 * sin(float(k) * 2.0), 0.06, 5, a.darkened(0.25), Vector3.ZERO, a.lightened(0.35))
	# arms: one holds a staff/scepter, the other is free with long fingers
	var arm_len := h * 0.34
	for side in [-1.0, 1.0]:
		var arm := _arm(ctx, div, Vector3(side * 0.44, top * 0.84, 0.0), arm_len, 0.09, c2.darkened(0.06), c2.lightened(0.1), side, 0.42, 0.1)
		if side > 0.0:
			var st := RpgForms.Sculpt.new()
			var hand := Vector3(0.0, -arm_len, 0.0)
			var sl := h * 0.5
			st.tube([hand + Vector3(0.0, sl, 0.04), hand + Vector3(0.0, -sl * 0.7, 0.04)], [0.04, 0.045], 6, d.lightened(0.14), true, true, mt)
			match style:
				"storm":
					st.spike(hand + Vector3(0.0, sl, 0.04), Vector3(0.0, 1.0, 0.0), 0.44, 0.09, 4, a, Vector3.ZERO, a.lightened(0.45))
					for k in 2:
						st.spike(hand + Vector3(0.0, sl * 0.96, 0.04), Vector3(0.0, -0.4, -1.0 if k == 0 else 1.0), 0.3, 0.05, 4, mt, Vector3.ZERO, a.lightened(0.3))
				"drowned":
					st.loft([[-0.14, 0.14, 0.14], [-0.06, 0.2, 0.2], [0.06, 0.18, 0.18], [0.14, 0.08, 0.08]], 8, mt.darkened(0.15))
					st.spike(hand + Vector3(0.0, sl * 0.98, 0.04), Vector3(0.0, 1.0, 0.0), 0.3, 0.07, 5, a, Vector3.ZERO, a.lightened(0.4))
				"rootbound":
					st.leaf(hand + Vector3(0.0, sl, 0.04), 0.44, 0.26, a, Vector3(0.0, 0.0, 0.3))
					st.leaf(hand + Vector3(0.12, sl * 0.92, 0.04), 0.34, 0.2, a.lightened(0.15), Vector3(0.0, 0.0, 1.0))
					st.leaf(hand + Vector3(-0.12, sl * 0.92, 0.04), 0.34, 0.2, a.lightened(0.15), Vector3(0.0, 0.0, -0.4))
				"hollow":
					st.loft([[-0.16, 0.04, 0.04], [-0.06, 0.16, 0.16], [0.06, 0.14, 0.14], [0.14, 0.06, 0.1]], 8, mt.darkened(0.1))
					st.gem(hand + Vector3(0.0, sl * 1.02, 0.04), 0.1, 0.14, 0.1, a, 6)
				_:
					st.gem(hand + Vector3(0.0, sl * 1.02, 0.04), 0.12, 0.2, 0.12, a, 6, a.lightened(0.4))
					for k in 2:
						st.tube([hand + Vector3(0.0, sl * 1.0, 0.04), Vector3(0.0, sl * 0.9, -0.1), Vector3(0.0, sl * 1.06, -0.18)], [0.03, 0.03, 0.025], 5, mt)
			_commit(arm, st, ctx["m"]["body"])
		else:
			var fs := RpgForms.Sculpt.new()
			for k in 3:
				fs.spike(Vector3(0.0, -arm_len - 0.08, (float(k) - 1.0) * 0.05), Vector3(side * 0.3, -1.0, (float(k) - 1.0) * 0.3), 0.3, 0.032, 5, c2.lightened(0.2), Vector3(0.0, -0.08, 0.0), a)
			_commit(arm, fs, ctx["m"]["body"])
	# glowing focus (orbs + light)
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, top * 0.58, -0.36), 0.12, 0.17, 0.08, Color.WHITE, 6)
	var orb_y := top + arm_len + 0.5
	g.gem(Vector3(0.62, orb_y, -0.36), 0.13, 0.18, 0.13, Color.WHITE, 6)
	match style:
		"hollow", "herald":
			for k in 4:
				var ang := TAU * float(k) / 4.0 + 0.4
				g.gem(Vector3(cos(ang) * 0.95, top * 0.2 + sin(ang) * 0.95, 0.1), 0.07, 0.18, 0.07, Color.WHITE, 5)
			g.loft([[top * 0.4 - 0.02, 0.56, 0.56], [top * 0.4 + 0.02, 0.56, 0.56]], 12, Color.WHITE)
		"storm":
			for k in 3:
				g.gem(Vector3((float(k) - 1.0) * 0.36, top * 0.2 + float(k % 2) * 0.2, 0.2), 0.055, 0.16, 0.055, Color.WHITE, 5)
		"drowned":
			for k in 3:
				g.gem(Vector3((float(k) - 1.0) * 0.3, -h * 0.42 + float(k % 2) * 0.14, -0.2 + float(k) * 0.1), 0.055, 0.1, 0.055, Color.WHITE, 6)
		"rootbound":
			for k in 4:
				g.gem(Vector3(cos(float(k) * 1.57) * 0.5, top * 0.1 + 0.2 * sin(float(k) * 2.0), sin(float(k) * 1.57) * 0.4), 0.06, 0.12, 0.06, Color.WHITE, 5)
	_glow(ctx, g, true)
	var light := OmniLight3D.new()
	light.light_color = a
	light.light_energy = 1.5
	light.omni_range = 6.5
	light.position = Vector3(0.0, top * 0.6, -0.2)
	div.add_child(light)

static func _build_crawler(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var body := _pivot(parent, Vector3(0.0, 0.36, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# three armoured root segments
	for k in 3:
		var z := 0.26 - float(k) * 0.34
		var r := 0.34 - float(k) * 0.05
		s.loft([[-0.14, r * 0.86, r * 0.9, 0.0, z], [0.02, r, r * 1.1, 0.0, z], [0.16, r * 0.8, r * 0.92, 0.0, z], [0.24, r * 0.36, r * 0.5, 0.0, z]], 9, c.lerp(c2, float(k) * 0.22), true, true, 0.0, c2)
		for side in [-1.0, 1.0]:
			s.spike(Vector3(side * r * 0.7, 0.14, z), Vector3(side * 0.9, 0.5, 0.2), 0.3, 0.07, 5, c2.darkened(0.1), Vector3.ZERO, c)
	# bark ridges and leaves sprouting from its back
	for k in 5:
		s.leaf(Vector3((float(k % 3) - 1.0) * 0.2, 0.26 + 0.04 * float(k % 2), 0.3 - float(k) * 0.16), 0.34, 0.18, a.darkened(0.05 + 0.08 * float(k % 2)), Vector3(-0.7 + 0.3 * sin(float(k)), float(k) * 1.1, 0.2))
	_commit(body, s, ctx["m"]["body"])
	var head := _pivot(body, Vector3(0.0, 0.06, -0.44), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([[-0.12, 0.22, 0.2, 0.0, 0.06], [0.0, 0.3, 0.28, 0.0, 0.0], [0.14, 0.26, 0.24, 0.0, -0.06], [0.22, 0.14, 0.14, 0.0, -0.1]], 9, c2.darkened(0.12), true, true, 0.0, c)
	# mandibles and feelers
	for side in [-1.0, 1.0]:
		hs.spike(Vector3(side * 0.13, -0.02, -0.18), Vector3(side * 0.4, -0.2, -1.0), 0.36, 0.085, 6, d.lightened(0.1), Vector3(side * -0.14, -0.1, 0.0), a)
		hs.spike(Vector3(side * 0.07, 0.02, -0.16), Vector3(side * -0.1, -0.1, -1.0), 0.24, 0.06, 5, a.darkened(0.15), Vector3.ZERO, a.lightened(0.3))
		hs.tube([Vector3(side * 0.12, 0.14, -0.14), Vector3(side * 0.3, 0.34, -0.3), Vector3(side * 0.42, 0.36, -0.46)], [0.03, 0.022, 0.01], 5, c, true, true, a)
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.14, -0.19), 0.13, 0.055, 0.03, 0.3, false)
	for side in [-1.0, 1.0]:
		for k in 3:
			_leg(ctx, body, Vector3(side * (0.34 - float(k) * 0.03), -0.06, 0.24 - float(k) * 0.3), 0.3, 0.06, c.darkened(0.06), d.lightened(0.08), side, -0.4 + float(k) * 0.4, 0.32, true)
	var tail := _pivot(body, Vector3(0.0, 0.08, 0.5), "Tail")
	var ts := RpgForms.Sculpt.new()
	ts.tube([Vector3.ZERO, Vector3(0.1, 0.1, 0.3), Vector3(-0.08, 0.26, 0.6), Vector3(0.06, 0.5, 0.8)], [0.17, 0.13, 0.09, 0.03], 6, c, true, true, c2)
	ts.gem(Vector3(0.06, 0.52, 0.82), 0.06, 0.1, 0.06, a.lightened(0.2), 5)
	_commit(tail, ts, ctx["m"]["body"])
	ctx["tail"] = tail
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, 0.22, 0.1), 0.08, 0.1, 0.14, Color.WHITE, 6)
	for k in 3:
		g.gem(Vector3(0.16 - float(k) * 0.16, 0.24, -0.2 - float(k) * 0.02), 0.05, 0.07, 0.07, Color.WHITE, 5)
	_glow(ctx, g, true)

static func _build_wight(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var mt: Color = ctx["mt"]
	var champ: bool = ctx["style"] == "champion"
	var h := float((ctx["spec"] as Dictionary).get("height", 2.05))
	var div := _pivot(parent, Vector3(0.0, h * 0.52, 0.0), "Body")
	var top := h * 0.4
	var s := RpgForms.Sculpt.new()
	# gaunt torso wrapped in grave cloth
	s.loft([[-0.3, 0.24, 0.2], [-0.06, 0.28, 0.22, 0.0, 0.02], [top * 0.5, 0.34, 0.24, 0.0, -0.02], [top * 0.86, 0.44, 0.26], [top, 0.3, 0.2], [top + 0.08, 0.14, 0.12]], 10, c2 if champ else c, true, true, 0.0, c)
	# exposed ribs
	for k in 4:
		s.loft([[top * 0.2 + float(k) * top * 0.16, 0.17, 0.03, 0.0, -0.24], [top * 0.2 + float(k) * top * 0.16 + 0.05, 0.19, 0.035, 0.0, -0.25]], 6, Color(0.74, 0.72, 0.64))
	if champ:
		# rusted cuirass and spiked pauldrons
		s.loft([[top * 0.36, 0.36, 0.28, 0.0, -0.01], [top * 0.56, 0.42, 0.3, 0.0, -0.02], [top * 0.84, 0.46, 0.3], [top * 0.94, 0.32, 0.23]], 10, mt.darkened(0.15), true, true, 0.0, mt)
		for side in [-1.0, 1.0]:
			s.loft([[top * 0.84, 0.2, 0.22, side * 0.46, 0.0], [top * 0.94, 0.27, 0.27, side * 0.44, 0.0], [top + 0.1, 0.16, 0.17, side * 0.38, 0.0]], 8, mt, true, true, 0.0, mt.lightened(0.1))
			s.spike(Vector3(side * 0.5, top * 0.98, 0.0), Vector3(side * 0.7, 0.7, 0.1), 0.36, 0.08, 5, a.darkened(0.2), Vector3.ZERO, a.lightened(0.3))
	else:
		# burial shawl draped over the shoulders
		for k in 8:
			var ang := PI * 0.5 + (float(k) - 3.5) * 0.36
			s.push(RpgForms.xf(Vector3(cos(ang) * 0.3, top * 0.9, sin(ang) * 0.2 + 0.04), Vector3(0.2, -ang, 0.0)))
			s.tatter_slab(0.24, 0.56 + 0.2 * sin(float(k) * 2.0), c2.darkened(0.12 + 0.08 * float(k % 2)), 0.03, 0.34, 0.03, d)
			s.pop()
	# tattered cloak behind
	for k in 3:
		s.push(RpgForms.xf(Vector3((float(k) - 1.0) * 0.26, top * 0.9, 0.26), Vector3(0.16, (float(k) - 1.0) * 0.2, (float(k) - 1.0) * -0.08)))
		s.tatter_slab(0.4, h * 0.86 + 0.16 * absf(float(k) - 1.0), c2.darkened(0.25) if champ else c.darkened(0.15), 0.03, 0.34, 0.035, d)
		s.pop()
	_commit(div, s, ctx["m"]["body"])
	var head := _pivot(div, Vector3(0.0, top + 0.08, -0.02), "Head")
	_skull_head(ctx, head, 0.0, 1.36 if champ else 1.25)
	# jaw guard / crown
	var hs := RpgForms.Sculpt.new()
	if champ:
		for side in [-1.0, 1.0]:
			hs.spike(Vector3(side * 0.16, 0.3, 0.02), Vector3(side * 0.5, 0.8, 0.1), 0.34, 0.06, 5, mt.darkened(0.15), Vector3(side * 0.1, 0.1, 0.0), a.lightened(0.3))
	else:
		hs.push(RpgForms.xf(Vector3(0.0, 0.1, -0.15), Vector3(-0.15, 0.0, 0.0)))
		hs.slab(PackedVector2Array([Vector2(-0.16, 0.05), Vector2(0.16, 0.05), Vector2(0.12, -0.06), Vector2(-0.12, -0.06)]), 0.04, d.lightened(0.12), 0.02)
		hs.pop()
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.13, -0.2), 0.068, 0.058, 0.038, 0.35, true)
	if ctx["r"].get("crown", false):
		_crown(ctx, head, Vector3(0.0, 0.26, 0.01), 0.22, 0.3, mt if champ else d.lightened(0.1), 5, not champ, champ)
	for side in [-1.0, 1.0]:
		var arm := _arm(ctx, div, Vector3(side * 0.46, top - 0.06, 0.0), h * 0.38, 0.09 if not champ else 0.11, c2.darkened(0.04) if champ else c, Color(0.8, 0.76, 0.68), side, 0.34, 0.105)
		if side > 0.0:
			_weapon_back(ctx, arm, String(ctx["r"].get("weapon", "scythe")), h * 0.38, -1.0, a if not champ else mt.lightened(0.15))
		else:
			var fs := RpgForms.Sculpt.new()
			for k in 3:
				fs.spike(Vector3(0.0, -h * 0.38 - 0.08, (float(k) - 1.0) * 0.05), Vector3(-0.2, -1.0, (float(k) - 1.0) * 0.3), 0.3, 0.035, 5, Color(0.8, 0.76, 0.68), Vector3(0.0, -0.08, 0.0))
			if champ:
				fs.push(RpgForms.xf(Vector3(-0.1, -h * 0.38 * 0.62, -0.18), Vector3(0.0, 0.25, 0.0)))
				fs.push(RpgForms.xf(Vector3.ZERO, Vector3(PI * 0.5, 0.0, 0.0)))
				fs.loft([[0.0, 0.36, 0.36], [0.04, 0.38, 0.38], [0.1, 0.3, 0.3], [0.14, 0.12, 0.12]], 8, mt.darkened(0.1), true, true, 0.0, c2)
				fs.pop()
				fs.pop()
			_commit(arm, fs, ctx["m"]["body"])
	for side in [-1.0, 1.0]:
		_leg(ctx, div, Vector3(side * 0.2, -0.24, 0.0), h * 0.52 - 0.26, 0.13, c2.darkened(0.18), mt.darkened(0.2) if champ else d.lightened(0.15), side, 0.0 if side < 0.0 else PI, 0.0)
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, top * 0.56, -0.3), 0.11, 0.16, 0.07, Color.WHITE, 6)
	if champ:
		for k in 3:
			g.gem(Vector3((float(k) - 1.0) * 0.34, top + 0.5 + 0.1 * sin(float(k) * 2.0), 0.14), 0.07, 0.15, 0.07, Color.WHITE, 5)
	else:
		g.gem(Vector3(0.0, top + 0.46, 0.02), 0.06, 0.1, 0.06, Color.WHITE, 6)
	_glow(ctx, g, true)

static func _build_hound(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var style: String = ctx["style"]
	var body := _pivot(parent, Vector3(0.0, 0.62, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# barrel chest and tucked waist, laid along Z
	s.push(RpgForms.xf(Vector3(0.0, 0.08, 0.04), Vector3(PI * 0.5, 0.0, 0.0)))
	s.loft([[-0.58, 0.2, 0.22, 0.0, 0.02], [-0.34, 0.31, 0.34, 0.0, 0.04], [0.0, 0.33, 0.36, 0.0, 0.02], [0.36, 0.27, 0.32, 0.0, 0.0], [0.62, 0.19, 0.23, 0.0, 0.02], [0.74, 0.08, 0.1, 0.0, 0.04]], 10, c, true, true, 0.0, c2)
	# pale chest fur
	s.loft([[-0.44, 0.2, 0.14, 0.0, -0.16], [-0.12, 0.26, 0.15, 0.0, -0.2], [0.2, 0.21, 0.12, 0.0, -0.18]], 8, c2.lightened(0.06), true, true)
	s.pop()
	# hackles / spines along the back
	for k in 7:
		var z := 0.5 - float(k) * 0.16
		var col := c2.darkened(0.05 + 0.06 * float(k % 2))
		if style == "cinder":
			s.flame(Vector3(0.0, 0.36 + 0.03 * sin(float(k)), z), 0.34 + 0.14 * sin(float(k) * 1.9), 0.18, a, a.lightened(0.45), 2, Vector3(0.0, 0.0, 0.12))
		elif style == "glacier":
			s.spike(Vector3((float(k % 2) - 0.5) * 0.08, 0.36, z), Vector3(0.0, 1.0, 0.35), 0.4 + 0.14 * sin(float(k) * 2.1), 0.085, 5, a.darkened(0.25), Vector3.ZERO, a.lightened(0.4))
		elif style == "null":
			if k % 2 == 0:
				s.spike(Vector3(0.0, 0.36, z), Vector3(0.0, 1.0, 0.5), 0.42, 0.07, 5, d.darkened(0.1), Vector3(0.0, 0.0, 0.12), a.lightened(0.3))
		else:
			s.spike(Vector3(0.0, 0.36, z), Vector3(0.0, 1.0, 0.6), 0.26, 0.075, 5, col, Vector3(0.0, 0.0, 0.1), a.darkened(0.2))
	# glowing rib slashes for the moor hound
	if style == "moor":
		for k in 4:
			s.gem(Vector3(0.0, 0.14, -0.28 + float(k) * 0.15), 0.04, 0.03, 0.14, a.darkened(0.15), 4)
	_commit(body, s, ctx["m"]["body"])
	var head := _pivot(body, Vector3(0.0, 0.24, -0.56), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([[-0.06, 0.17, 0.17, 0.0, 0.06], [0.06, 0.24, 0.23, 0.0, 0.02], [0.22, 0.23, 0.21, 0.0, -0.02], [0.32, 0.18, 0.17, 0.0, -0.1], [0.38, 0.11, 0.11, 0.0, -0.22], [0.4, 0.07, 0.07, 0.0, -0.3]], 10, c, true, true, 0.0, c2)
	# lower jaw with fangs
	hs.loft([[-0.14, 0.07, 0.07, 0.0, -0.22], [-0.06, 0.1, 0.08, 0.0, -0.16], [0.02, 0.13, 0.09, 0.0, -0.08]], 8, c2.darkened(0.18))
	for side in [-1.0, 1.0]:
		hs.spike(Vector3(side * 0.07, -0.02, -0.3), Vector3(0.0, -1.0, -0.1), 0.13, 0.035, 5, Color(0.94, 0.9, 0.8), Vector3.ZERO, a)
		hs.spike(Vector3(side * 0.085, 0.06, -0.28), Vector3(0.0, -1.0, -0.05), 0.1, 0.03, 5, Color(0.94, 0.9, 0.8))
		# ears
		hs.push(RpgForms.xf(Vector3(side * 0.17, 0.24, 0.08), Vector3(-0.15, 0.0, side * -0.3)))
		hs.loft([[0.0, 0.1, 0.07], [0.14, 0.085, 0.05], [0.3, 0.025, 0.025]], 6, c.darkened(0.12), true, true, 0.0, d)
		hs.pop()
		if style == "glacier":
			hs.spike(Vector3(side * 0.16, 0.3, 0.1), Vector3(side * 0.3, 1.0, 0.3), 0.3, 0.055, 5, a.darkened(0.2), Vector3.ZERO, a.lightened(0.4))
	hs.gem(Vector3(0.0, 0.08, -0.37), 0.05, 0.045, 0.05, d.darkened(0.3), 6)
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.16, -0.17), 0.11, 0.06, 0.04, 0.3, false)
	# tail
	var tail := _pivot(body, Vector3(0.0, 0.16, 0.66), "Tail")
	var ts := RpgForms.Sculpt.new()
	ts.tube([Vector3.ZERO, Vector3(0.0, 0.2, 0.26), Vector3(0.06, 0.34, 0.5), Vector3(0.16, 0.3, 0.66)], [0.11, 0.095, 0.075, 0.03], 6, c, true, true, c2)
	if style == "cinder":
		ts.flame(Vector3(0.16, 0.3, 0.68), 0.3, 0.16, a, a.lightened(0.5), 2, Vector3(0.0, 0.1, 0.1))
	elif style == "null":
		ts.gem(Vector3(0.16, 0.32, 0.68), 0.07, 0.13, 0.07, a, 5)
	elif style == "glacier":
		ts.gem(Vector3(0.16, 0.36, 0.68), 0.075, 0.18, 0.06, a.lightened(0.3), 5)
	else:
		ts.gem(Vector3(0.16, 0.32, 0.68), 0.06, 0.12, 0.06, a.darkened(0.2), 5)
	_commit(tail, ts, ctx["m"]["body"])
	ctx["tail"] = tail
	for side in [-1.0, 1.0]:
		_leg(ctx, body, Vector3(side * 0.24, -0.06, -0.38), 0.5, 0.1, c.darkened(0.06), c2.darkened(0.12), side, 0.0, 0.0, true)
		_leg(ctx, body, Vector3(side * 0.24, -0.02, 0.42), 0.56, 0.12, c.darkened(0.06), c2.darkened(0.12), side, PI, 0.0, true)
		# knee/hock bulge
	var g := RpgForms.Sculpt.new()
	if style == "cinder":
		g.gem(Vector3(0.0, 0.08, -0.5), 0.14, 0.12, 0.1, Color.WHITE, 6)
		g.gem(Vector3(0.0, 0.18, 0.24), 0.12, 0.1, 0.12, Color.WHITE, 6)
	elif style == "moor":
		g.gem(Vector3(0.0, 0.06, -0.5), 0.13, 0.11, 0.1, Color.WHITE, 6)
		for k in 3:
			g.gem(Vector3((float(k) - 1.0) * 0.12, 0.44, -0.24 + float(k) * 0.1), 0.05, 0.1, 0.05, Color.WHITE, 5)
	elif style == "null":
		g.gem(Vector3(0.0, 0.08, -0.5), 0.14, 0.12, 0.1, Color.WHITE, 6)
		g.gem(Vector3(0.0, 0.3, 0.1), 0.08, 0.16, 0.14, Color.WHITE, 5)
	elif style == "glacier":
		g.gem(Vector3(0.0, 0.08, -0.5), 0.13, 0.12, 0.1, Color.WHITE, 6)
	_glow(ctx, g, true)

static func _build_imp(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var body := _pivot(parent, Vector3(0.0, 0.58, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	s.loft([[-0.3, 0.15, 0.14], [-0.12, 0.26, 0.23], [0.1, 0.28, 0.24], [0.3, 0.24, 0.2], [0.4, 0.12, 0.11]], 10, c, true, true, 0.0, c2)
	# glowing cinder belly cracks
	for k in 4:
		s.gem(Vector3((float(k) - 1.5) * 0.09, 0.02 + 0.1 * float(k % 2), -0.23 + absf(float(k) - 1.5) * 0.03), 0.035, 0.07, 0.04, a, 4)
	# spiked shoulder growths
	for side in [-1.0, 1.0]:
		for k in 2:
			s.spike(Vector3(side * 0.2, 0.3 - float(k) * 0.12, 0.04), Vector3(side * 0.9, 0.6 - float(k) * 0.3, 0.2), 0.3, 0.07, 5, d.lightened(0.08), Vector3.ZERO, a.darkened(0.1))
	_commit(body, s, ctx["m"]["body"])
	var head := _pivot(body, Vector3(0.0, 0.42, -0.04), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([[-0.06, 0.18, 0.17], [0.06, 0.31, 0.27], [0.26, 0.3, 0.26], [0.4, 0.2, 0.18], [0.46, 0.08, 0.08]], 10, c, true, true, 0.0, c2)
	# long pointed ears
	for side in [-1.0, 1.0]:
		hs.spike(Vector3(side * 0.26, 0.2, 0.02), Vector3(side * 1.0, 0.45, 0.2), 0.36, 0.085, 5, c2, Vector3(0.0, 0.08, 0.0), a.darkened(0.2), 0.6)
		# curved ram horns
		hs.tube([Vector3(side * 0.16, 0.36, 0.04), Vector3(side * 0.3, 0.6, 0.02), Vector3(side * 0.34, 0.74, 0.18), Vector3(side * 0.24, 0.72, 0.34)], [0.1, 0.09, 0.065, 0.025], 6, d.lightened(0.1), true, true, a.darkened(0.2))
	hs.loft([[0.02, 0.15, 0.08, 0.0, -0.22], [0.16, 0.2, 0.09, 0.0, -0.26], [0.3, 0.15, 0.07, 0.0, -0.22]], 8, c2.darkened(0.15))
	# toothy grin
	for k in 5:
		hs.spike(Vector3(-0.11 + float(k) * 0.055, 0.04, -0.29), Vector3(0.0, 1.0, -0.15), 0.08 if k % 2 == 0 else 0.055, 0.024, 4, Color(0.96, 0.92, 0.8))
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.22, -0.24), 0.12, 0.085, 0.05, 0.42, false)
	for side in [-1.0, 1.0]:
		var wing := _wing(ctx, body, Vector3(side * 0.14, 0.24, 0.14), 0.86, 0.58, c2.darkened(0.1), a.darkened(0.2), side, 0.2, 2, false)
		var arm := _arm(ctx, body, Vector3(side * 0.28, 0.22, 0.0), 0.38, 0.06, c2.darkened(0.05), c, side, 0.4, 0.08)
		var cl := RpgForms.Sculpt.new()
		for k in 3:
			cl.spike(Vector3((float(k) - 1.0) * 0.04, -0.44, 0.0), Vector3((float(k) - 1.0) * 0.4, -1.0, -0.3), 0.16, 0.03, 5, d.lightened(0.2), Vector3.ZERO, a)
		_commit(arm, cl, ctx["m"]["body"])
		_leg(ctx, body, Vector3(side * 0.14, -0.24, 0.0), 0.34, 0.065, c.darkened(0.08), d.lightened(0.1), side, 0.0 if side < 0.0 else PI, 0.0, true)
	# whip tail ending in a cinder spade
	var tail := _pivot(body, Vector3(0.0, -0.2, 0.2), "Tail")
	var ts := RpgForms.Sculpt.new()
	ts.tube([Vector3.ZERO, Vector3(0.14, 0.04, 0.3), Vector3(0.3, 0.22, 0.46), Vector3(0.34, 0.44, 0.42)], [0.07, 0.055, 0.04, 0.025], 6, c2.darkened(0.08), true, true, a.darkened(0.1))
	ts.gem(Vector3(0.34, 0.52, 0.4), 0.1, 0.17, 0.07, a.darkened(0.1), 4, a.lightened(0.4))
	_commit(tail, ts, ctx["m"]["body"])
	ctx["tail"] = tail
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, 0.14, -0.27), 0.06, 0.1, 0.05, Color.WHITE, 6)
	g.gem(Vector3(0.0, 0.92, 0.16), 0.07, 0.12, 0.07, Color.WHITE, 6)
	_glow(ctx, g, true)

static func _build_beetle(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var body := _pivot(parent, Vector3(0.0, 0.46, 0.04), "Body")
	var s := RpgForms.Sculpt.new()
	# fused elytra with molten seams
	s.loft([[-0.5, 0.34, 0.26, 0.0, 0.04], [-0.24, 0.56, 0.38, 0.0, 0.03], [0.06, 0.62, 0.42, 0.0, 0.02], [0.34, 0.52, 0.34, 0.0, 0.04], [0.52, 0.32, 0.2, 0.0, 0.08]], 12, c, true, true, 0.0, c2)
	s.loft([[-0.42, 0.16, 0.06, -0.24, -0.12], [-0.16, 0.2, 0.08, -0.3, -0.16], [0.12, 0.18, 0.07, -0.28, -0.14]], 8, c2.darkened(0.15))
	for k in 4:
		s.gem(Vector3(-0.02, 0.42 - float(k) * 0.04, -0.2 + float(k) * 0.16), 0.045, 0.06, 0.09, a, 4)
	for k in 3:
		s.spike(Vector3((float(k) - 1.0) * 0.2, 0.38, 0.2), Vector3((float(k) - 1.0) * 0.3, 1.0, 0.6), 0.24, 0.07, 5, d.lightened(0.1), Vector3.ZERO, a.darkened(0.1))
	_commit(body, s, ctx["m"]["body"])
	var head := _pivot(body, Vector3(0.0, -0.04, -0.46), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([[-0.04, 0.26, 0.16], [0.08, 0.3, 0.2], [0.2, 0.24, 0.16], [0.28, 0.14, 0.1, 0.0, -0.06]], 9, c2.darkened(0.1), true, true, 0.0, c)
	# great rhino horn and smaller tusk
	hs.spike(Vector3(0.0, 0.2, -0.18), Vector3(0.0, 0.5, -1.0), 0.72, 0.13, 7, d.lightened(0.12), Vector3(0.0, 0.3, -0.1), a.lightened(0.1))
	hs.spike(Vector3(0.0, 0.1, -0.24), Vector3(0.0, 0.2, -1.0), 0.3, 0.075, 6, d.lightened(0.15), Vector3.ZERO, a)
	for side in [-1.0, 1.0]:
		hs.spike(Vector3(side * 0.16, 0.0, -0.2), Vector3(side * 0.35, -0.15, -1.0), 0.24, 0.06, 5, a.darkened(0.2), Vector3(side * -0.1, 0.0, 0.0), a.lightened(0.25))
		hs.tube([Vector3(side * 0.16, 0.22, -0.14), Vector3(side * 0.3, 0.36, -0.28), Vector3(side * 0.36, 0.34, -0.42)], [0.03, 0.022, 0.01], 5, c.darkened(0.1), true, true, a)
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.12, -0.2), 0.15, 0.055, 0.045, 0.3, true)
	for side in [-1.0, 1.0]:
		for k in 3:
			_leg(ctx, body, Vector3(side * (0.48 - float(k) * 0.04), -0.1, 0.34 - float(k) * 0.34), 0.36, 0.085, c.darkened(0.1), d.lightened(0.08), side, -0.45 + float(k) * 0.45, 0.36, true)
	var g := RpgForms.Sculpt.new()
	for k in 3:
		g.gem(Vector3(-0.02, 0.46 + 0.04 * float(k % 2), -0.14 + float(k) * 0.16), 0.05, 0.1, 0.1, Color.WHITE, 5)
	_glow(ctx, g, true)

static func _build_banner(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var mt: Color = ctx["mt"]
	var body := _pivot(parent, Vector3(0.0, 0.0, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# leaning banner pole with a crossbar and spear finial
	s.tube([Vector3(0.06, 0.0, 0.1), Vector3(0.02, 1.1, 0.04), Vector3(-0.04, 2.2, -0.02)], [0.07, 0.06, 0.055], 6, d.lightened(0.12), true, true, mt)
	s.tube([Vector3(-0.56, 1.9, -0.01), Vector3(0.5, 1.9, -0.03)], [0.05, 0.05], 6, mt)
	s.spike(Vector3(-0.04, 2.2, -0.02), Vector3(0.0, 1.0, 0.0), 0.5, 0.1, 6, mt, Vector3.ZERO, a)
	s.gem(Vector3(-0.04, 2.24, -0.02), 0.11, 0.16, 0.11, a, 6, a.lightened(0.4))
	# ghostly helm hanging beneath the crossbar, bound by ropes
	s.loft([[1.32, 0.1, 0.1, 0.0, 0.0], [1.44, 0.22, 0.2, 0.0, 0.0], [1.66, 0.24, 0.22, 0.0, 0.0], [1.8, 0.15, 0.15, 0.0, 0.02], [1.86, 0.05, 0.06, 0.0, 0.04]], 10, c2, true, true, 0.0, mt)
	s.loft([[1.42, 0.17, 0.07, 0.0, -0.16], [1.56, 0.2, 0.08, 0.0, -0.18], [1.7, 0.14, 0.06, 0.0, -0.14]], 8, d)
	for k in 3:
		s.tube([Vector3(-0.2 + float(k) * 0.05, 1.84, 0.02), Vector3(-0.24 + float(k) * 0.05, 1.92, 0.02)], [0.028, 0.028], 4, a.darkened(0.1))
	for side in [-1.0, 1.0]:
		s.gem(Vector3(side * 0.42, 1.84, 0.0), 0.13, 0.13, 0.1, c2.darkened(0.06), 6, mt)
	# tattered ghost cloak trailing from the pole
	for k in 3:
		s.push(RpgForms.xf(Vector3((float(k) - 1.0) * 0.2, 1.42, 0.1), Vector3(0.18, (float(k) - 1.0) * 0.2, (float(k) - 1.0) * -0.12)))
		s.tatter_slab(0.34, 0.82 + 0.16 * sin(float(k) * 2.0 + 1.0), c2.darkened(0.12 + 0.08 * float(k % 2)), 0.028, 0.36, 0.03, d)
		s.pop()
	# drifting spectral hand
	for k in 3:
		s.spike(Vector3(0.34, 1.34, -0.16), Vector3(0.3, -0.8, -0.6), 0.36, 0.05, 5, c2.lightened(0.2), Vector3(0.0, -0.1, 0.0), a)
	_commit(body, s, ctx["m"]["body"])
	# cloth: the tail pivot sways the whole hanging banner
	var tail := _pivot(body, Vector3(0.0, 1.88, 0.06), "Tail")
	var ts := RpgForms.Sculpt.new()
	for k in 3:
		ts.push(RpgForms.xf(Vector3((float(k) - 1.0) * 0.26, 0.0, 0.0), Vector3(0.0, (float(k) - 1.0) * 0.06, 0.0)))
		ts.tatter_slab(0.42, 1.1 + 0.2 * sin(float(k) * 1.8 + 0.6), c2.lerp(a, 0.25 + 0.2 * float(k % 2)), 0.032, 0.28, 0.035, c2.darkened(0.3))
		ts.pop()
	# heraldic sun sigil on the cloth
	ts.push(RpgForms.xf(Vector3(0.0, -0.42, -0.045)))
	ts.star(Vector3.ZERO, 8, 0.24, 0.11, 0.03, a, a.lightened(0.4))
	ts.pop()
	_commit(tail, ts, ctx["m"]["body"], false)
	ctx["tail"] = tail
	for side in [-1.0, 1.0]:
		var arm := _arm(ctx, body, Vector3(side * 0.34, 1.44, -0.06), 0.5, 0.07, c2.darkened(0.1), c2.lightened(0.14), side, 0.5, 0.08)
		if side > 0.0:
			var hand := Vector3(0.0, -0.5, 0.0)
			var sw := RpgForms.Sculpt.new()
			sw.tube([hand + Vector3(0.0, 0.12, 0.02), hand + Vector3(0.0, -0.1, 0.02)], [0.045, 0.05], 6, mt.darkened(0.2))
			sw.tube([hand + Vector3(-0.2, 0.06, 0.02), hand + Vector3(0.2, 0.06, 0.02)], [0.04, 0.04], 6, mt)
			sw.tube([hand + Vector3(0.0, 0.04, 0.02), hand + Vector3(0.0, -0.6, 0.02), hand + Vector3(0.0, -1.05, 0.02)], [Vector2(0.085, 0.03), Vector2(0.075, 0.028), Vector2(0.012, 0.01)], 4, mt.lightened(0.2), true, true, a.lightened(0.3))
			_commit(arm, sw, ctx["m"]["body"])
	_eyes(ctx, body, Vector3(0.0, 1.56, -0.21), 0.085, 0.065, 0.035, 0.3, false)
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, 1.56, -0.25), 0.05, 0.06, 0.03, Color.WHITE, 6)
	g.gem(Vector3(0.0, 2.36, -0.02), 0.075, 0.12, 0.075, Color.WHITE, 6)
	g.gem(Vector3(0.0, 1.46, 0.22), 0.1, 0.16, 0.06, Color.WHITE, 6)
	_glow(ctx, g, true)

static func _build_yeti(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var h := float((ctx["spec"] as Dictionary).get("height", 2.4))
	var div := _pivot(parent, Vector3(0.0, h * 0.5, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# hulking shaggy torso
	s.loft([[-h * 0.12, 0.36, 0.3, 0.0, 0.04], [0.0, 0.52, 0.44, 0.0, 0.02], [h * 0.16, 0.62, 0.5, 0.0, 0.0], [h * 0.3, 0.56, 0.44, 0.0, -0.02], [h * 0.4, 0.38, 0.32, 0.0, -0.02], [h * 0.44, 0.2, 0.2, 0.0, 0.0]], 12, c, true, true, 0.0, c2)
	# blue-grey belly and shaggy fur tufts
	s.loft([[-h * 0.06, 0.28, 0.16, 0.0, -0.32], [h * 0.1, 0.4, 0.2, 0.0, -0.38], [h * 0.28, 0.34, 0.18, 0.0, -0.34]], 10, c2, true, true)
	for i in 14:
		var ang := TAU * float(i) / 14.0
		var y := -h * 0.06 + float(i % 3) * h * 0.13
		s.spike(Vector3(cos(ang) * 0.5, y, sin(ang) * 0.42 + 0.02), Vector3(cos(ang) * 0.7, -0.5, sin(ang) * 0.6 + 0.2), 0.3 + 0.1 * sin(float(i) * 1.7), 0.11, 5, c2.darkened(0.05 + 0.08 * float(i % 2)), Vector3(0.0, -0.08, 0.0), c)
	# ice crystal growths on the back and shoulders
	for k in 5:
		var ang2 := PI * 0.5 + (float(k) - 2.0) * 0.42
		var base := Vector3(cos(ang2) * 0.34, h * 0.34, 0.16 + sin(ang2) * 0.14)
		s.spike(base, Vector3(cos(ang2) * 0.5, 1.0, 0.45), 0.5 + 0.22 * sin(float(k) * 2.2), 0.12, 6, a.darkened(0.3), Vector3.ZERO, a.lightened(0.45))
	_commit(div, s, ctx["m"]["body"])
	var head := _pivot(div, Vector3(0.0, h * 0.44 + 0.06, -0.06), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([[-0.04, 0.22, 0.2], [0.08, 0.31, 0.28], [0.28, 0.32, 0.28], [0.42, 0.25, 0.23, 0.0, 0.03], [0.48, 0.12, 0.12, 0.0, 0.08]], 12, c, true, true, 0.0, c2)
	# heavy brow, flat nose and underbite with tusks
	hs.loft([[0.14, 0.24, 0.12, 0.0, -0.2], [0.22, 0.3, 0.13, 0.0, -0.22], [0.3, 0.24, 0.1, 0.0, -0.2]], 10, a.darkened(0.35))
	hs.loft([[0.0, 0.18, 0.14, 0.0, -0.18], [0.1, 0.26, 0.18, 0.0, -0.22], [0.18, 0.22, 0.12, 0.0, -0.2]], 10, c2.darkened(0.08))
	for side in [-1.0, 1.0]:
		hs.spike(Vector3(side * 0.17, 0.08, -0.28), Vector3(side * 0.2, 0.5, -0.7), 0.3, 0.065, 6, Color(0.94, 0.92, 0.84), Vector3(0.0, 0.08, 0.0), a.lightened(0.2))
		hs.spike(Vector3(side * 0.16, 0.34, 0.04), Vector3(side * 0.5, 0.7, 0.3), 0.3, 0.08, 5, a.darkened(0.3), Vector3.ZERO, a.lightened(0.35))
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.24, -0.24), 0.12, 0.075, 0.045, 0.3, false)
	var arm_len := h * 0.42
	for side in [-1.0, 1.0]:
		var arm := _arm(ctx, div, Vector3(side * 0.58, h * 0.3, 0.0), arm_len, 0.2, c2.lerp(c, 0.5), c.darkened(0.06), side, 0.36, 0.28)
		var fs := RpgForms.Sculpt.new()
		for k in 3:
			fs.spike(Vector3((float(k) - 1.0) * 0.16, -arm_len - 0.5, -0.18), Vector3((float(k) - 1.0) * 0.25, -0.5, -0.8), 0.2, 0.045, 5, Color(0.94, 0.92, 0.84), Vector3.ZERO, a.lightened(0.2))
		fs.spike(Vector3(side * 0.14, -arm_len * 0.5, 0.12), Vector3(side * 0.5, -0.3, 0.8), 0.32, 0.09, 5, a.darkened(0.25), Vector3.ZERO, a.lightened(0.4))
		_commit(arm, fs, ctx["m"]["body"])
		_leg(ctx, div, Vector3(side * 0.24, -h * 0.06, 0.02), h * 0.44, 0.22, c.darkened(0.08), d.lightened(0.18), side, 0.0 if side < 0.0 else PI, 0.0)
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, h * 0.14, -0.38), 0.12, 0.16, 0.09, Color.WHITE, 6)
	g.gem(Vector3(0.0, h * 0.44 + 0.6, 0.0), 0.08, 0.14, 0.08, Color.WHITE, 5)
	_glow(ctx, g, true)

static func _build_wisp(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var body := _pivot(parent, Vector3(0.0, 0.0, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# faceted rime heart
	s.gem(Vector3(0.0, 0.0, 0.0), 0.3, 0.5, 0.3, c, 6, c2.lightened(0.2), 0.4)
	s.gem(Vector3(0.0, -0.02, 0.0), 0.18, 0.32, 0.18, c2, 6, a.lightened(0.2), 0.26)
	# crown of orbiting frost shards fused to the core
	for k in 6:
		var ang := TAU * float(k) / 6.0 + 0.3
		var up := 0.3 + 0.22 * sin(float(k) * 2.1)
		var base := Vector3(cos(ang) * 0.24, 0.16, sin(ang) * 0.24)
		s.spike(base, Vector3(cos(ang) * 0.7, 0.9, sin(ang) * 0.7), 0.46 + 0.2 * cos(float(k) * 1.7), 0.08, 5, a.darkened(0.2), Vector3(cos(ang) * 0.2, 0.1, sin(ang) * 0.2), a.lightened(0.45))
		s.spike(Vector3(cos(ang + 0.5) * 0.2, -0.16, sin(ang + 0.5) * 0.2), Vector3(cos(ang + 0.5) * 0.5, -0.8, sin(ang + 0.5) * 0.5), 0.3 + 0.12 * up, 0.06, 5, a.darkened(0.1), Vector3.ZERO, a.lightened(0.4))
	_commit(body, s, ctx["m"]["body"])
	# trailing frost motes below (sway with the tail)
	var tail := _pivot(body, Vector3(0.0, -0.42, 0.0), "Tail")
	var ts := RpgForms.Sculpt.new()
	ts.tube([Vector3.ZERO, Vector3(0.1, -0.24, 0.08), Vector3(-0.08, -0.5, -0.04), Vector3(0.04, -0.74, 0.06)], [0.13, 0.1, 0.065, 0.02], 6, c, true, true, a.darkened(0.05))
	ts.gem(Vector3(0.04, -0.82, 0.06), 0.06, 0.1, 0.06, a.lightened(0.3), 5)
	_commit(tail, ts, ctx["m"]["body"], false)
	ctx["tail"] = tail
	_eyes(ctx, body, Vector3(0.0, 0.06, -0.29), 0.1, 0.065, 0.04, 0.35, true)
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, 0.0, -0.14), 0.17, 0.26, 0.14, Color.WHITE, 8)
	for k in 3:
		var ang2 := TAU * float(k) / 3.0
		g.gem(Vector3(cos(ang2) * 0.52, 0.14 + 0.2 * sin(float(k) * 2.0), sin(ang2) * 0.52), 0.08, 0.18, 0.08, Color.WHITE, 5)
	_glow(ctx, g, true)
	var light := OmniLight3D.new()
	light.light_color = a
	light.light_energy = 1.5
	light.omni_range = 6.0
	body.add_child(light)

static func _build_leviathan(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var h := float((ctx["spec"] as Dictionary).get("height", 3.4))
	var div := _pivot(parent, Vector3(0.0, h * 0.36, 0.2), "Body")
	var s := RpgForms.Sculpt.new()
	# whale-like ice-armoured hull
	s.push(RpgForms.xf(Vector3.ZERO, Vector3(PI * 0.5, 0.0, 0.0)))
	s.loft([[-1.3, 0.24, 0.24, 0.0, 0.1], [-0.8, 0.54, 0.52, 0.0, 0.05], [-0.1, 0.74, 0.68, 0.0, 0.0], [0.6, 0.68, 0.62, 0.0, 0.02], [1.1, 0.46, 0.42, 0.0, 0.08], [1.5, 0.22, 0.2, 0.0, 0.16]], 12, c, true, true, 0.0, c2)
	s.loft([[-1.05, 0.3, 0.18, 0.0, -0.38], [-0.5, 0.5, 0.24, 0.0, -0.46], [0.3, 0.52, 0.24, 0.0, -0.46], [0.9, 0.3, 0.16, 0.0, -0.34]], 10, c2.lightened(0.08), true, true)
	s.pop()
	# blue glass plates along the flank
	for k in 6:
		var z := -0.9 + float(k) * 0.4
		var rr := 0.76 - absf(z + 0.1) * 0.26
		for side in [-1.0, 1.0]:
			s.gem(Vector3(side * rr * 0.72, 0.02, z), 0.16, 0.2, 0.26, a.lerp(c2, 0.35 + 0.15 * sin(float(k) * 1.7 + side)), 6, a.lightened(0.4))
		s.spike(Vector3(0.0, rr * 0.9, z), Vector3(0.0, 1.0, 0.3), 0.44 + 0.18 * sin(float(k) * 2.1), 0.11, 5, a.darkened(0.28), Vector3.ZERO, a.lightened(0.45))
	# curling neck rising to the head
	s.tube([Vector3(0.0, 0.2, -1.1), Vector3(0.0, 0.86, -1.46), Vector3(0.0, 1.46, -1.52), Vector3(0.0, 1.86, -1.86)], [0.5, 0.42, 0.34, 0.27], 10, c, true, true, c2)
	for k in 4:
		s.spike(Vector3(0.0, 0.5 + float(k) * 0.36, -1.3 - float(k) * 0.12), Vector3(0.0, 0.6, -0.8), 0.34, 0.085, 5, a.darkened(0.3), Vector3.ZERO, a.lightened(0.4))
	_commit(div, s, ctx["m"]["body"])
	var head := _pivot(div, Vector3(0.0, 1.92, -1.9), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([[-0.2, 0.25, 0.24, 0.0, 0.16], [-0.06, 0.36, 0.34, 0.0, 0.06], [0.14, 0.38, 0.36], [0.3, 0.3, 0.3, 0.0, -0.12], [0.36, 0.17, 0.18, 0.0, -0.3]], 12, c, true, true, 0.0, c2)
	hs.loft([[-0.08, 0.22, 0.1, 0.0, -0.2], [0.04, 0.28, 0.12, 0.0, -0.32], [0.16, 0.2, 0.1, 0.0, -0.42]], 10, c2.lightened(0.05))
	# crystalline antler-horns
	for side in [-1.0, 1.0]:
		hs.tube([Vector3(side * 0.22, 0.24, 0.02), Vector3(side * 0.5, 0.62, 0.12), Vector3(side * 0.66, 0.96, 0.0), Vector3(side * 0.56, 1.2, -0.14)], [0.11, 0.095, 0.07, 0.025], 6, a.darkened(0.25), true, true, a.lightened(0.4))
		hs.spike(Vector3(side * 0.46, 0.6, 0.1), Vector3(side * 0.6, 0.7, -0.3), 0.4, 0.06, 5, a.darkened(0.2), Vector3.ZERO, a.lightened(0.45))
		# jaw fangs
		for k in 3:
			hs.spike(Vector3(side * (0.16 - float(k) * 0.04), -0.08, -0.26 - float(k) * 0.1), Vector3(0.0, -1.0, -0.2), 0.2 + 0.06 * float(k % 2), 0.05, 5, Color(0.92, 0.96, 1.0), Vector3.ZERO, a.lightened(0.3))
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.16, -0.28), 0.24, 0.09, 0.055, 0.35, true)
	# tail fluke
	var tail := _pivot(div, Vector3(0.0, 0.0, 1.7), "Tail")
	var ts := RpgForms.Sculpt.new()
	ts.tube([Vector3.ZERO, Vector3(0.0, 0.14, 0.5), Vector3(0.0, 0.08, 0.9)], [0.24, 0.16, 0.06], 8, c, true, true, c2)
	for side in [-1.0, 1.0]:
		ts.push(RpgForms.xf(Vector3(0.0, 0.1, 0.9), Vector3(0.0, side * 0.5 - 0.3, side * 0.7)))
		ts.slab(PackedVector2Array([Vector2(0.0, 0.16), Vector2(0.34, 0.2), Vector2(0.94, 0.1), Vector2(0.7, -0.06), Vector2(0.9, -0.32), Vector2(0.36, -0.24), Vector2(0.0, -0.14)]), 0.04, a.lerp(c2, 0.4), 0.05, c.darkened(0.2))
		ts.pop()
	_commit(tail, ts, ctx["m"]["body"])
	ctx["tail"] = tail
	# flippers
	for side in [-1.0, 1.0]:
		var arm := _pivot(div, Vector3(side * 0.62, -0.1, -0.5), "Arm")
		arm.set_meta("rest_x", 0.0)
		arm.set_meta("rest_z", side * 0.5)
		arm.set_meta("side", side)
		arm.rotation.z = side * 0.5
		var fs := RpgForms.Sculpt.new()
		fs.push(RpgForms.xf(Vector3(side * 0.1, -0.1, 0.0), Vector3(0.0, side * 0.3, side * 0.9)))
		fs.slab(PackedVector2Array([Vector2(0.0, 0.2), Vector2(0.5, 0.26), Vector2(0.96, 0.06), Vector2(0.72, -0.12), Vector2(0.84, -0.36), Vector2(0.46, -0.2), Vector2(0.0, -0.2)]), 0.06, a.lerp(c, 0.35), 0.06, c.darkened(0.2))
		fs.pop()
		_commit(arm, fs, ctx["m"]["body"])
		(ctx["arms"] as Array).append(arm)
		_leg(ctx, div, Vector3(side * 0.4, -h * 0.12, 0.52), h * 0.3, 0.24, c.darkened(0.08), c2.darkened(0.18), side, PI, 0.0)
		_leg(ctx, div, Vector3(side * 0.44, -h * 0.12, -0.4), h * 0.3, 0.24, c.darkened(0.08), c2.darkened(0.18), side, 0.0, 0.0)
	# glowing heart and bubbles
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, 0.14, -0.68), 0.2, 0.28, 0.14, Color.WHITE, 8)
	g.gem(Vector3(0.0, 2.2, -2.1), 0.1, 0.16, 0.1, Color.WHITE, 6)
	for k in 4:
		g.gem(Vector3((float(k) - 1.5) * 0.36, 0.9 + 0.3 * sin(float(k) * 2.0), -0.2 + 0.3 * cos(float(k) * 2.0)), 0.08, 0.14, 0.08, Color.WHITE, 5)
	_glow(ctx, g, true)
	var light := OmniLight3D.new()
	light.light_color = a
	light.light_energy = 1.7
	light.omni_range = 8.0
	light.position = Vector3(0.0, 0.4, -0.8)
	div.add_child(light)

static func _build_scarab(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var body := _pivot(parent, Vector3(0.0, 0.46, 0.04), "Body")
	var s := RpgForms.Sculpt.new()
	# sun-glass carapace split into two wing cases
	s.loft([[-0.44, 0.32, 0.26, 0.0, 0.04], [-0.2, 0.5, 0.36, 0.0, 0.02], [0.08, 0.52, 0.38, 0.0, 0.02], [0.34, 0.4, 0.3, 0.0, 0.05], [0.5, 0.2, 0.16, 0.0, 0.08]], 12, c, true, true, 0.0, a)
	s.loft([[-0.4, 0.05, 0.02, 0.0, 0.36], [0.0, 0.06, 0.02, 0.0, 0.42], [0.4, 0.04, 0.02, 0.0, 0.36]], 4, d, true, true)
	for side in [-1.0, 1.0]:
		s.loft([[-0.3, 0.16, 0.1, side * 0.24, -0.14], [0.0, 0.22, 0.12, side * 0.3, -0.16], [0.3, 0.16, 0.09, side * 0.24, -0.12]], 8, c2.darkened(0.1), true, true, 0.0, c2)
		s.spike(Vector3(side * 0.3, 0.2, -0.05), Vector3(side * 0.7, 0.6, -0.3), 0.36, 0.075, 5, c2, Vector3.ZERO, a.lightened(0.3))
	_commit(body, s, ctx["m"]["body"])
	var head := _pivot(body, Vector3(0.0, -0.06, -0.4), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([[-0.04, 0.24, 0.16], [0.08, 0.28, 0.2], [0.2, 0.22, 0.15, 0.0, -0.04], [0.26, 0.12, 0.1, 0.0, -0.1]], 10, c2, true, true, 0.0, c)
	# clypeus horn (scarab shovel)
	hs.push(RpgForms.xf(Vector3(0.0, 0.12, -0.2), Vector3(0.5, 0.0, 0.0)))
	hs.loft([[0.0, 0.14, 0.05], [0.24, 0.18, 0.06], [0.46, 0.1, 0.03]], 6, a.darkened(0.3), true, true, 0.0, a)
	hs.pop()
	for side in [-1.0, 1.0]:
		hs.spike(Vector3(side * 0.14, 0.04, -0.2), Vector3(side * 0.3, -0.1, -1.0), 0.2, 0.055, 5, d.lightened(0.15), Vector3(side * -0.08, 0.0, 0.0), a)
		hs.tube([Vector3(side * 0.14, 0.2, -0.1), Vector3(side * 0.28, 0.34, -0.24), Vector3(side * 0.34, 0.3, -0.38)], [0.03, 0.022, 0.01], 5, c.darkened(0.1), true, true, a)
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.14, -0.17), 0.14, 0.055, 0.04, 0.35, true)
	for side in [-1.0, 1.0]:
		for k in 3:
			_leg(ctx, body, Vector3(side * (0.44 - float(k) * 0.03), -0.08, 0.32 - float(k) * 0.3), 0.36, 0.075, c2.darkened(0.15), d.lightened(0.08), side, -0.4 + float(k) * 0.4, 0.36, true)
	var g := RpgForms.Sculpt.new()
	for k in 3:
		g.gem(Vector3(0.0, 0.34 - float(k) * 0.05, -0.16 + float(k) * 0.2), 0.06, 0.1, 0.1, Color.WHITE, 5)
	g.gem(Vector3(0.0, 0.64, -0.02), 0.12, 0.18, 0.12, Color.WHITE, 6)
	_glow(ctx, g, true)

static func _build_serpent(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var style: String = ctx["style"]
	var aether := style == "aether"
	var body := _pivot(parent, Vector3(0.0, 0.5, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# stacked coils resting on the ground, narrowing as they climb
	s.loft([[-0.3, 0.46, 0.42, 0.0, 0.1], [-0.12, 0.5, 0.46, 0.0, 0.06], [0.04, 0.44, 0.4, 0.0, 0.02], [0.16, 0.3, 0.28, 0.0, -0.04], [0.26, 0.26, 0.25, 0.0, -0.08]], 12, c, true, true, 0.0, c2)
	for k in 3:
		var ang := float(k) * 2.1
		s.gem(Vector3(cos(ang) * 0.46, -0.12 + float(k) * 0.05, sin(ang) * 0.38 + 0.06), 0.12, 0.2, 0.14, a.darkened(0.1 + float(k) * 0.08), 6, a.lightened(0.15))
	# rearing neck
	s.tube([Vector3(0.0, 0.18, -0.1), Vector3(0.04, 0.52, -0.24), Vector3(-0.03, 0.86, -0.28), Vector3(0.0, 1.02, -0.42)], [0.27, 0.25, 0.22, 0.2], 10, c, true, true, c2)
	for k in 4:
		s.spike(Vector3(0.0, 0.36 + float(k) * 0.16, -0.18 - float(k) * 0.04), Vector3(0.0, 0.2, 0.9), 0.26, 0.07, 5, (a if aether else c2), Vector3.ZERO, a.lightened(0.3))
	_commit(body, s, ctx["m"]["body"])
	# cobra hood / aether fins
	if aether:
		for side in [-1.0, 1.0]:
			_wing(ctx, body, Vector3(side * 0.16, 0.86, -0.08), 0.72, 0.54, c2, a, side, 0.1, 2, false)
	else:
		var hd := RpgForms.Sculpt.new()
		hd.push(RpgForms.xf(Vector3(0.0, 0.94, -0.12), Vector3(-0.15, 0.0, 0.0)))
		hd.slab(PackedVector2Array([Vector2(0.0, 0.32), Vector2(0.36, 0.38), Vector2(0.54, 0.16), Vector2(0.46, -0.24), Vector2(0.2, -0.34), Vector2(0.0, -0.26), Vector2(-0.2, -0.34), Vector2(-0.46, -0.24), Vector2(-0.54, 0.16), Vector2(-0.36, 0.38)]), 0.07, c, 0.06, c2.darkened(0.2))
		hd.gem(Vector3(0.0, 0.06, -0.06), 0.15, 0.2, 0.05, a.darkened(0.15), 6, a.lightened(0.3))
		hd.pop()
		_commit(body, hd, ctx["m"]["body"])
	var head := _pivot(body, Vector3(0.0, 1.04, -0.44), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([[-0.06, 0.24, 0.2, 0.0, 0.1], [0.04, 0.3, 0.26, 0.0, 0.02], [0.16, 0.24, 0.22, 0.0, -0.1], [0.22, 0.14, 0.14, 0.0, -0.26], [0.24, 0.08, 0.08, 0.0, -0.36]], 10, c, true, true, 0.0, c2)
	hs.loft([[0.02, 0.2, 0.1, 0.0, -0.18], [0.1, 0.18, 0.075, 0.0, -0.3]], 8, c2.darkened(0.15))
	for side in [-1.0, 1.0]:
		if aether:
			hs.tube([Vector3(side * 0.16, 0.18, 0.04), Vector3(side * 0.34, 0.46, 0.16), Vector3(side * 0.3, 0.64, 0.04)], [0.065, 0.05, 0.02], 6, d.lightened(0.15), true, true, a)
		else:
			hs.spike(Vector3(side * 0.13, 0.06, -0.3), Vector3(side * 0.1, -1.0, -0.1), 0.22, 0.045, 5, Color(0.94, 0.92, 0.82), Vector3.ZERO, a.lightened(0.2))
		hs.spike(Vector3(side * 0.1, 0.2, 0.02), Vector3(side * 0.5, 0.8, 0.4), 0.26, 0.06, 5, a.darkened(0.25), Vector3.ZERO, a.lightened(0.3))
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.16, -0.16), 0.13, 0.065, 0.04, 0.35, true)
	# tail: a rattle / long aether plume
	var tail := _pivot(body, Vector3(0.0, -0.14, 0.46), "Tail")
	var ts := RpgForms.Sculpt.new()
	if aether:
		ts.tube([Vector3.ZERO, Vector3(0.2, 0.2, 0.4), Vector3(0.46, 0.56, 0.62), Vector3(0.54, 0.94, 0.6)], [0.2, 0.16, 0.11, 0.04], 8, c, true, true, c2)
		for k in 4:
			ts.gem(Vector3(0.2 + float(k) * 0.08, 0.24 + float(k) * 0.15, 0.42 + float(k) * 0.05), 0.07, 0.14, 0.07, a, 5)
	else:
		ts.tube([Vector3.ZERO, Vector3(0.16, 0.14, 0.32), Vector3(0.32, 0.2, 0.5)], [0.16, 0.11, 0.07], 6, c, true, true, c2)
		for k in 3:
			ts.loft([[-0.05, 0.07, 0.07, 0.3 + float(k) * 0.1, 0.5 + float(k) * 0.04], [0.05, 0.09, 0.09, 0.3 + float(k) * 0.1, 0.5 + float(k) * 0.04]], 6, a.darkened(0.15 + float(k) * 0.1), true, true)
		ts.gem(Vector3(0.56, 0.2, 0.62), 0.07, 0.14, 0.07, a.darkened(0.2), 5, a)
	_commit(tail, ts, ctx["m"]["body"])
	ctx["tail"] = tail
	# aether coils: two rotating star rings
	if aether:
		for k in 2:
			var g := RpgForms.Sculpt.new()
			for j in 8:
				var ang := TAU * float(j) / 8.0
				g.gem(Vector3(cos(ang) * (0.62 + float(k) * 0.2), 0.74 + float(k) * 0.34 + sin(ang) * 0.1 * (1.0 - 2.0 * float(k)), sin(ang) * (0.62 + float(k) * 0.2)), 0.055, 0.12, 0.055, Color.WHITE, 5)
			_glow(ctx, g, true)
	else:
		var g2 := RpgForms.Sculpt.new()
		g2.gem(Vector3(0.0, 0.14, -0.2), 0.09, 0.13, 0.06, Color.WHITE, 6)
		g2.gem(Vector3(0.0, 1.18, -0.34), 0.06, 0.09, 0.06, Color.WHITE, 6)
		_glow(ctx, g2, true)

static func _build_djinn(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var mt: Color = ctx["mt"]
	var body := _pivot(parent, Vector3(0.0, 0.9, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# smoke-wrapped torso melting into a swirl
	s.loft([[-0.34, 0.16, 0.14, 0.0, 0.1], [-0.12, 0.3, 0.24, 0.0, 0.04], [0.16, 0.38, 0.26], [0.44, 0.34, 0.22], [0.58, 0.2, 0.16], [0.66, 0.1, 0.1]], 12, c, true, true, 0.0, c2)
	# sash, vest and gem trims
	s.loft([[0.0, 0.33, 0.26], [0.1, 0.36, 0.27], [0.18, 0.33, 0.25]], 12, a.darkened(0.2))
	s.gem(Vector3(0.0, 0.34, -0.25), 0.09, 0.12, 0.06, a.lightened(0.2), 6)
	for k in 3:
		s.glyph(Vector3(-0.1, 0.22 + float(k) * 0.1, -0.27), Vector3.RIGHT, Vector3.UP, 0.18, 0.035, a.lightened(0.15), k + 3)
	_commit(body, s, ctx["m"]["body"])
	var head := _pivot(body, Vector3(0.0, 0.76, 0.0), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([[-0.02, 0.16, 0.15], [0.08, 0.22, 0.21], [0.26, 0.22, 0.2], [0.36, 0.13, 0.13, 0.0, 0.02]], 10, c2.lightened(0.12), true, true, 0.0, c2)
	# great turban with a jewel and a sweeping feather
	hs.loft([[-0.02, 0.26, 0.25, 0.0, 0.02], [0.12, 0.34, 0.32, 0.0, 0.03], [0.28, 0.3, 0.28, 0.02, 0.06], [0.38, 0.16, 0.15, 0.05, 0.1]], 12, a.darkened(0.15), true, true, 0.0, a.lightened(0.2))
	hs.gem(Vector3(0.0, 0.14, -0.3), 0.09, 0.12, 0.06, a.lightened(0.4), 6, a.lightened(0.7))
	hs.leaf(Vector3(0.16, 0.48, 0.04), 0.56, 0.16, a.lightened(0.1), Vector3(-0.15, 0.0, -0.75))
	# curling beard and moustache
	for k in 3:
		hs.tube([Vector3((float(k) - 1.0) * 0.07, 0.02, -0.2), Vector3((float(k) - 1.0) * 0.12, -0.18, -0.26), Vector3((float(k) - 1.0) * 0.2, -0.34, -0.22)], [0.04, 0.035, 0.015], 5, d.lightened(0.15), true, true, d)
	hs.loft([[0.04, 0.2, 0.12, 0.0, -0.13], [0.12, 0.17, 0.09, 0.0, -0.2]], 8, c2.darkened(0.1))
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.18, -0.185), 0.085, 0.07, 0.04, 0.35, true)
	for side in [-1.0, 1.0]:
		var arm := _arm(ctx, body, Vector3(side * 0.38, 0.46, 0.0), 0.62, 0.085, c2.lerp(c, 0.4), c2.lightened(0.15), side, 0.42, 0.09)
		if side > 0.0:
			# curved scimitar
			var sc := RpgForms.Sculpt.new()
			var hand := Vector3(0.0, -0.62, 0.0)
			sc.tube([hand + Vector3(0.0, 0.14, 0.04), hand + Vector3(0.0, 0.0, 0.04)], [0.05, 0.05], 6, mt.darkened(0.2))
			sc.tube([hand + Vector3(-0.16, 0.04, 0.04), hand + Vector3(0.16, 0.04, 0.04)], [0.04, 0.04], 6, a)
			sc.tube([hand + Vector3(0.0, 0.02, 0.04), hand + Vector3(0.16, -0.5, 0.04), hand + Vector3(0.34, -0.92, 0.04), hand + Vector3(0.66, -1.2, 0.04)], [Vector2(0.09, 0.026), Vector2(0.085, 0.026), Vector2(0.07, 0.022), Vector2(0.012, 0.008)], 4, mt.lightened(0.14), true, true, a.lightened(0.45))
			_commit(arm, sc, ctx["m"]["body"])
	# swirling smoke tail instead of legs
	var tail := _pivot(body, Vector3(0.0, -0.3, 0.08), "Tail")
	var ts := RpgForms.Sculpt.new()
	var pts: Array = []
	var rad: Array = []
	for k in 8:
		var u := float(k) / 7.0
		var ang := u * 5.6
		var rr := 0.42 * (1.0 - u * 0.86)
		pts.append(Vector3(cos(ang) * rr, -u * 0.86, sin(ang) * rr * 0.8))
		rad.append(0.24 * (1.0 - u * 0.9))
	ts.tube(pts, rad, 8, c, true, true, c2)
	_commit(tail, ts, ctx["m"]["body"], false)
	ctx["tail"] = tail
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, 0.34, -0.32), 0.09, 0.13, 0.07, Color.WHITE, 6)
	g.star(Vector3(0.0, 1.86, 0.0), 6, 0.3, 0.14, 0.06, Color.WHITE, Color.WHITE, 0.4)
	for k in 3:
		var ang2 := TAU * float(k) / 3.0 + 0.5
		g.gem(Vector3(cos(ang2) * 0.94, 0.8 + 0.3 * sin(float(k) * 2.0), sin(ang2) * 0.8), 0.08, 0.16, 0.08, Color.WHITE, 5)
	_glow(ctx, g, true)

static func _build_scorpion(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var body := _pivot(parent, Vector3(0.0, 0.86, 0.1), "Body")
	var s := RpgForms.Sculpt.new()
	# segmented armoured abdomen
	s.loft([[-0.46, 0.42, 0.36, 0.0, 0.08], [-0.24, 0.62, 0.46, 0.0, 0.04], [0.04, 0.68, 0.48, 0.0, 0.02], [0.3, 0.56, 0.4, 0.0, 0.04], [0.46, 0.36, 0.28, 0.0, 0.06]], 12, c, true, true, 0.0, c2)
	for k in 4:
		s.loft([[0.22 - float(k) * 0.16, 0.2, 0.06, 0.0, -0.42 + float(k) * 0.02], [0.28 - float(k) * 0.16, 0.24, 0.07, 0.0, -0.44 + float(k) * 0.02]], 8, c2 if k % 2 == 0 else a.darkened(0.25))
		s.gem(Vector3(0.0, 0.5, 0.2 - float(k) * 0.16), 0.1, 0.14, 0.12, a.darkened(0.1 + 0.08 * float(k % 2)), 6, a.lightened(0.25))
	# carapace spikes
	for k in 3:
		s.spike(Vector3((float(k) - 1.0) * 0.26, 0.4, -0.1), Vector3((float(k) - 1.0) * 0.4, 0.8, -0.4), 0.34, 0.08, 5, c2.darkened(0.1), Vector3.ZERO, a.lightened(0.2))
	_commit(body, s, ctx["m"]["body"])
	var head := _pivot(body, Vector3(0.0, -0.1, -0.44), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([[-0.04, 0.3, 0.2], [0.08, 0.36, 0.24], [0.2, 0.3, 0.2, 0.0, -0.04], [0.28, 0.16, 0.12, 0.0, -0.08]], 10, c2.darkened(0.12), true, true, 0.0, c)
	# chelicerae and small eyes
	for side in [-1.0, 1.0]:
		hs.spike(Vector3(side * 0.12, 0.0, -0.24), Vector3(side * 0.3, -0.3, -1.0), 0.3, 0.075, 5, d.lightened(0.15), Vector3(side * -0.1, -0.06, 0.0), a)
		hs.spike(Vector3(side * 0.08, 0.16, -0.2), Vector3(side * 0.2, 0.3, -1.0), 0.18, 0.05, 5, a.darkened(0.2), Vector3.ZERO, a.lightened(0.3))
	_commit(head, hs, ctx["m"]["body"])
	var eg := RpgForms.Sculpt.new()
	for k in 4:
		eg.gem(Vector3((float(k % 2) - 0.5) * 0.22 + (0.04 if k < 2 else -0.04), 0.18 if k < 2 else 0.13, -0.245), 0.045, 0.05, 0.035, Color.WHITE, 6)
	_glow(ctx, eg)
	# great pincers
	for side in [-1.0, 1.0]:
		var arm := _pivot(body, Vector3(side * 0.5, 0.0, -0.3), "Arm")
		arm.set_meta("rest_x", 0.0)
		arm.set_meta("rest_z", side * 0.3)
		arm.set_meta("side", side)
		arm.rotation.z = side * 0.3
		var as_ := RpgForms.Sculpt.new()
		as_.tube([Vector3.ZERO, Vector3(side * 0.36, 0.06, -0.36), Vector3(side * 0.5, 0.02, -0.86)], [0.15, 0.16, 0.14], 6, c, true, true, c2.darkened(0.1))
		var cpos := Vector3(side * 0.5, 0.02, -1.04)
		as_.loft([[-0.12, 0.2, 0.12, cpos.x, cpos.z], [0.02, 0.3, 0.18, cpos.x, cpos.z], [0.18, 0.24, 0.14, cpos.x, cpos.z]], 8, c2, true, true, 0.0, a.darkened(0.15))
		as_.spike(cpos + Vector3(side * 0.14, 0.1, -0.14), Vector3(side * -0.3, 0.1, -1.0), 0.66, 0.14, 6, a.darkened(0.2), Vector3(side * 0.14, 0.16, 0.0), a.lightened(0.35), 0.6)
		as_.spike(cpos + Vector3(-side * 0.08, -0.12, -0.14), Vector3(side * 0.24, 0.04, -1.0), 0.52, 0.11, 6, c2.darkened(0.08), Vector3(side * -0.1, -0.08, 0.0), a, 0.6)
		_commit(arm, as_, ctx["m"]["body"])
		(ctx["arms"] as Array).append(arm)
	# four walking legs per side
	for side in [-1.0, 1.0]:
		for k in 4:
			_leg(ctx, body, Vector3(side * (0.56 - float(k) * 0.03), -0.12, -0.34 + float(k) * 0.24), 0.62, 0.1, c.darkened(0.08), d.lightened(0.08), side, -0.7 + float(k) * 0.46, 0.42, true)
	# tail: armoured segments arching over the back with a glass stinger
	var tail := _pivot(body, Vector3(0.0, 0.1, 0.46), "Tail")
	var ts := RpgForms.Sculpt.new()
	var pts: Array = [Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.6, 0.44), Vector3(0.0, 1.3, 0.56), Vector3(0.0, 1.9, 0.3), Vector3(0.0, 2.16, -0.16)]
	var rad: Array = [0.24, 0.22, 0.2, 0.17, 0.14]
	ts.tube(pts, rad, 8, c, true, true, c2)
	for k in 4:
		ts.spike(pts[k] + Vector3(0.0, 0.0, 0.1), Vector3(0.0, 0.3, 0.9), 0.2, 0.06, 5, c2.darkened(0.1), Vector3.ZERO, a)
	ts.gem(pts[4] + Vector3(0.0, -0.06, -0.16), 0.15, 0.44, 0.13, a.darkened(0.15), 6, a.lightened(0.4), 0.1)
	_commit(tail, ts, ctx["m"]["body"])
	ctx["tail"] = tail
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, 0.0, 2.6), 0.13, 0.22, 0.13, Color.WHITE, 6)
	for k in 3:
		g.gem(Vector3((float(k) - 1.0) * 0.15, 0.36, -0.2), 0.06, 0.12, 0.06, Color.WHITE, 5)
	_glow(ctx, g, true)

static func _build_harpy(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var body := _pivot(parent, Vector3(0.0, 0.98, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# feathered torso and layered breast
	s.loft([[-0.14, 0.2, 0.17], [0.08, 0.26, 0.2], [0.32, 0.34, 0.24], [0.5, 0.3, 0.21], [0.6, 0.14, 0.12]], 10, c, true, true, 0.0, c2)
	for k in 4:
		s.leaf(Vector3((float(k % 2) - 0.5) * 0.16, 0.16 - float(k) * 0.07, -0.19), 0.3, 0.18, c2 if k % 2 == 0 else a.darkened(0.25), Vector3(2.9 + float(k) * 0.1, 0.0, 0.0))
	s.loft([[0.02, 0.28, 0.23], [0.12, 0.3, 0.24], [0.2, 0.26, 0.21]], 10, a.darkened(0.28))
	s.gem(Vector3(0.0, 0.14, -0.24), 0.075, 0.1, 0.05, a.lightened(0.2), 6)
	# feathered shoulders
	for side in [-1.0, 1.0]:
		s.loft([[0.4, 0.2, 0.22, side * 0.38, 0.0], [0.52, 0.26, 0.26, side * 0.36, 0.0], [0.6, 0.14, 0.15, side * 0.3, 0.0]], 8, c2, true, true, 0.0, c)
		for k in 2:
			s.leaf(Vector3(side * 0.42, 0.4 - float(k) * 0.08, 0.08 + float(k) * 0.08), 0.36, 0.16, a if k == 0 else c.darkened(0.1), Vector3(0.7, side * 0.5, side * 0.8))
	_commit(body, s, ctx["m"]["body"])
	var head := _pivot(body, Vector3(0.0, 0.64, -0.02), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([[-0.04, 0.16, 0.15], [0.08, 0.22, 0.2], [0.24, 0.22, 0.2], [0.36, 0.15, 0.14], [0.42, 0.06, 0.06]], 10, c2.lerp(c, 0.3), true, true, 0.0, c2)
	# hooked beak
	hs.spike(Vector3(0.0, 0.16, -0.18), Vector3(0.0, -0.1, -1.0), 0.26, 0.085, 5, a, Vector3(0.0, -0.1, 0.0), d.lightened(0.15))
	hs.loft([[0.02, 0.12, 0.08, 0.0, -0.14], [0.1, 0.14, 0.08, 0.0, -0.2], [0.16, 0.08, 0.05, 0.0, -0.2]], 8, c2.darkened(0.1))
	# long swept-back crest feathers
	for k in 5:
		hs.push(RpgForms.xf(Vector3((float(k) - 2.0) * 0.06, 0.36, 0.04), Vector3(0.9 + 0.1 * float(k), 0.0, (float(k) - 2.0) * 0.2)))
		hs.slab(PackedVector2Array([Vector2(-0.07, 0.02), Vector2(0.07, 0.02), Vector2(0.06, -0.5), Vector2(0.0, -0.66), Vector2(-0.06, -0.5)]), 0.03, a if k % 2 == 0 else c, 0.04, c2.darkened(0.2))
		hs.pop()
	# feather ruff
	for k in 6:
		var ang := PI * 0.5 + (float(k) - 2.5) * 0.42
		hs.spike(Vector3(cos(ang) * 0.16, 0.0, sin(ang) * 0.12 + 0.05), Vector3(cos(ang) * 0.5, -0.8, sin(ang) * 0.6 + 0.4), 0.26, 0.06, 5, c, Vector3.ZERO, a.darkened(0.2))
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, 0.19, -0.185), 0.09, 0.06, 0.04, 0.4, false)
	# wings: huge feathered arms
	for side in [-1.0, 1.0]:
		_wing(ctx, body, Vector3(side * 0.3, 0.44, 0.1), 1.3, 0.98, c, c2, side, 0.18, 3, false)
		var arm := _pivot(body, Vector3(side * 0.42, 0.34, -0.06), "Arm")
		arm.set_meta("rest_x", 0.0)
		arm.set_meta("rest_z", side * 0.4)
		arm.set_meta("side", side)
		arm.rotation.z = side * 0.4
		var as_ := RpgForms.Sculpt.new()
		as_.tube([Vector3.ZERO, Vector3(side * 0.12, -0.3, -0.1), Vector3(side * 0.06, -0.56, -0.24)], [0.1, 0.085, 0.07], 6, c2, true, true, c)
		for k in 3:
			as_.spike(Vector3(side * 0.06 + (float(k) - 1.0) * 0.05, -0.58, -0.26), Vector3((float(k) - 1.0) * 0.3, -0.7, -0.7), 0.26, 0.045, 5, d.lightened(0.2), Vector3(0.0, -0.1, -0.05), a.lightened(0.25))
		_commit(arm, as_, ctx["m"]["body"])
		(ctx["arms"] as Array).append(arm)
		# taloned legs tucked under
		_leg(ctx, body, Vector3(side * 0.16, -0.1, 0.0), 0.76, 0.11, c2.darkened(0.08), a.darkened(0.25), side, 0.0 if side < 0.0 else PI, 0.25, true)
	# tail fan
	var tail := _pivot(body, Vector3(0.0, -0.06, 0.22), "Tail")
	var ts := RpgForms.Sculpt.new()
	for k in 5:
		var ang := (float(k) - 2.0) * 0.24
		ts.push(RpgForms.xf(Vector3(sin(ang) * 0.06, 0.0, 0.0), Vector3(-1.25 - absf(ang) * 0.2, ang, 0.0)))
		ts.tatter_slab(0.2, 0.78 - absf(ang) * 0.3, c if k % 2 == 0 else c2, 0.03, 0.12, 0.035, a.darkened(0.2))
		ts.pop()
	_commit(tail, ts, ctx["m"]["body"])
	ctx["tail"] = tail
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, 1.16, -0.24), 0.075, 0.11, 0.05, Color.WHITE, 6)
	g.gem(Vector3(0.0, 1.86, -0.08), 0.07, 0.12, 0.07, Color.WHITE, 5)
	_glow(ctx, g, true)

static func _build_sprite(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var body := _pivot(parent, Vector3(0.0, 0.0, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# billowing cloud puff cluster
	var puffs := [[0.0, 0.05, 0.0, 0.42], [0.34, -0.02, 0.06, 0.28], [-0.34, -0.04, 0.04, 0.3], [0.16, 0.26, 0.04, 0.26], [-0.2, 0.22, -0.02, 0.24], [0.0, -0.14, 0.16, 0.3], [0.1, -0.1, -0.2, 0.25]]
	for i in puffs.size():
		var p: Array = puffs[i]
		s.loft([[float(p[1]) - float(p[3]) * 0.8, float(p[3]) * 0.7, float(p[3]) * 0.7, float(p[0]), float(p[2])], [float(p[1]) - float(p[3]) * 0.2, float(p[3]), float(p[3]) * 0.92, float(p[0]), float(p[2])], [float(p[1]) + float(p[3]) * 0.5, float(p[3]) * 0.76, float(p[3]) * 0.72, float(p[0]), float(p[2])], [float(p[1]) + float(p[3]) * 0.86, float(p[3]) * 0.3, float(p[3]) * 0.3, float(p[0]), float(p[2])]], 10, c.lerp(c2, 0.2 + 0.2 * sin(float(i) * 1.9)), true, true, 0.0, Color(0.98, 0.99, 1.0))
	# tiny storm spark inside the cloud
	for k in 3:
		s.star(Vector3((float(k) - 1.0) * 0.2, 0.04 + 0.1 * float(k % 2), -0.36), 4, 0.12, 0.04, 0.04, a.darkened(0.05), a.lightened(0.4), float(k) * 0.6)
	_commit(body, s, ctx["m"]["body"])
	_eyes(ctx, body, Vector3(0.0, 0.06, -0.42), 0.17, 0.09, 0.12, 0.15, true)
	# rosy cheek swirls
	var ch := RpgForms.Sculpt.new()
	ch.gem(Vector3(-0.28, -0.04, -0.3), 0.08, 0.06, 0.04, c2, 8)
	ch.gem(Vector3(0.28, -0.04, -0.3), 0.08, 0.06, 0.04, c2, 8)
	_commit(body, ch, ctx["m"]["body"])
	# little wispy arms
	for side in [-1.0, 1.0]:
		var arm := _pivot(body, Vector3(side * 0.42, 0.0, -0.04), "Arm")
		arm.set_meta("rest_x", 0.0)
		arm.set_meta("rest_z", side * 0.5)
		arm.set_meta("side", side)
		arm.rotation.z = side * 0.5
		var as_ := RpgForms.Sculpt.new()
		as_.tube([Vector3.ZERO, Vector3(side * 0.24, -0.1, -0.06), Vector3(side * 0.4, 0.02, -0.14)], [0.11, 0.085, 0.04], 6, c2, true, true, c)
		as_.gem(Vector3(side * 0.44, 0.04, -0.16), 0.07, 0.09, 0.07, a.lightened(0.25), 6)
		_commit(arm, as_, ctx["m"]["body"])
		(ctx["arms"] as Array).append(arm)
	# swirling tail
	var tail := _pivot(body, Vector3(0.0, -0.24, 0.14), "Tail")
	var ts := RpgForms.Sculpt.new()
	ts.tube([Vector3.ZERO, Vector3(0.1, -0.2, 0.14), Vector3(-0.08, -0.42, 0.04), Vector3(0.06, -0.62, 0.16)], [0.2, 0.14, 0.085, 0.025], 8, c, true, true, c2)
	_commit(tail, ts, ctx["m"]["body"], false)
	ctx["tail"] = tail
	var g := RpgForms.Sculpt.new()
	for k in 4:
		var ang := TAU * float(k) / 4.0 + 0.3
		g.gem(Vector3(cos(ang) * 0.66, 0.08 + 0.3 * sin(float(k) * 2.0), sin(ang) * 0.66), 0.07, 0.15, 0.07, Color.WHITE, 5)
	g.gem(Vector3(0.0, 0.3, -0.24), 0.06, 0.1, 0.06, Color.WHITE, 5)
	_glow(ctx, g, true)
	var light := OmniLight3D.new()
	light.light_color = a
	light.light_energy = 1.3
	light.omni_range = 5.5
	body.add_child(light)


# ---------------------------------------------------------------------------
# Sigil Sanctuary colossal guardians: a winged, horned titan-dragon built to
# tower over every other creature in the world. Palette and style come from the
# realm's colossal bestiary spec; proportions scale with the spec height.
# ---------------------------------------------------------------------------
static func _build_colossus(ctx: Dictionary) -> void:
	var parent: Node3D = ctx["parent"]
	var c: Color = ctx["c"]
	var c2: Color = ctx["c2"]
	var a: Color = ctx["a"]
	var d: Color = ctx["d"]
	var mt: Color = ctx["mt"]
	var style: String = ctx["style"]
	var h := float((ctx["spec"] as Dictionary).get("height", 6.8))
	var w := h * 0.17
	var div := _pivot(parent, Vector3(0.0, h * 0.5, 0.0), "Body")
	var s := RpgForms.Sculpt.new()
	# Massive barrel torso, narrow waist and high shoulder ridge.
	s.loft([
		[-h * 0.12, w * 0.62, w * 0.56, 0.0, 0.03],
		[-h * 0.02, w * 0.88, w * 0.72, 0.0, 0.01],
		[h * 0.1, w * 1.06, w * 0.82, 0.0, 0.0],
		[h * 0.24, w * 1.12, w * 0.84, 0.0, -0.01],
		[h * 0.34, w * 0.84, w * 0.66, 0.0, 0.0],
		[h * 0.4, w * 0.44, w * 0.4, 0.0, 0.02],
	], 14, c, true, true, 0.0, c2)
	# Pale plated chest with a ribcage of glowing cracks.
	s.loft([
		[h * 0.02, w * 0.44, w * 0.2, 0.0, -w * 0.68],
		[h * 0.16, w * 0.56, w * 0.22, 0.0, -w * 0.78],
		[h * 0.3, w * 0.44, w * 0.18, 0.0, -w * 0.66],
	], 12, c2.darkened(0.06), true, true)
	for k in 4:
		var ry := h * 0.04 + float(k) * h * 0.07
		for side in [-1.0, 1.0]:
			s.gem(Vector3(side * w * (0.16 + 0.05 * float(k)), ry, -w * (0.88 - 0.02 * float(k))), w * 0.09, w * 0.035, w * 0.05, a.darkened(0.05 * float(k)), 4, a.lightened(0.3))
	# Shoulder pauldrons with great forward spikes.
	for side in [-1.0, 1.0]:
		s.loft([
			[h * 0.24, w * 0.34, w * 0.36, side * w * 0.78, 0.0],
			[h * 0.32, w * 0.44, w * 0.44, side * w * 0.86, -w * 0.02],
			[h * 0.38, w * 0.3, w * 0.3, side * w * 0.82, -w * 0.02],
		], 10, c2.darkened(0.14), true, true, 0.0, a.darkened(0.25))
		s.spike(Vector3(side * w * 1.0, h * 0.34, 0.0), Vector3(side * 0.9, 0.6, -0.1), h * 0.2, w * 0.14, 5, d.lightened(0.14), Vector3.ZERO, a.lightened(0.2))
		s.spike(Vector3(side * w * 0.98, h * 0.3, 0.02), Vector3(side * 0.8, 0.2, 0.5), h * 0.16, w * 0.1, 5, d.lightened(0.1), Vector3.ZERO, a)
	# Spine ridge running down the back.
	for k in 6:
		var sz := h * 0.07 * (float(k) - 1.5)
		var sy := h * 0.34 - absf(float(k) - 2.5) * h * 0.035
		s.spike(Vector3(0.0, sy, w * 0.66 + sz * 0.2), Vector3(0.0, 0.75, 0.66), h * (0.1 + 0.035 * float(k % 3)), w * 0.11, 5, a.darkened(0.3), Vector3(0.0, 0.0, 0.06), a.lightened(0.35))
	# A realm-flavoured core in the sternum.
	s.gem(Vector3(0.0, h * 0.17, -w * 0.92), w * 0.22, w * 0.3, w * 0.16, a, 8, a.lightened(0.55), 0.06)
	# Extra infernal vents for the Cinder Wastes and freezing plates for frost.
	if style == "inferno" or style == "cinder":
		for k in 3:
			s.flame(Vector3(0.0, h * (0.27 + 0.05 * float(k)), w * 0.7), w * 0.36, w * 0.22, a, a.lightened(0.5), 2, Vector3(0.0, 0.0, w * 0.1))
	elif style == "frost" or style == "tide":
		for k in 4:
			s.spike(Vector3((float(k) - 1.5) * w * 0.34, h * 0.36, w * 0.2), Vector3((float(k) - 1.5) * 0.2, 1.0, 0.25), h * 0.14, w * 0.08, 6, a.darkened(0.25), Vector3.ZERO, a.lightened(0.45))
	_commit(div, s, ctx["m"]["body"])

	# Head: broad horned dragon-titan skull with a heavy underbite.
	var head := _pivot(div, Vector3(0.0, h * 0.46, -w * 0.1), "Head")
	var hs := RpgForms.Sculpt.new()
	hs.loft([
		[-w * 0.12, w * 0.44, w * 0.4, 0.0, w * 0.16],
		[0.0, w * 0.56, w * 0.52, 0.0, w * 0.06],
		[w * 0.16, w * 0.58, w * 0.5, 0.0, 0.0],
		[w * 0.32, w * 0.44, w * 0.42, 0.0, w * 0.06],
		[w * 0.4, w * 0.24, w * 0.22, 0.0, w * 0.12],
	], 14, c, true, true, 0.0, c2)
	# Jutting snout and lower jaw.
	hs.loft([
		[w * 0.14, w * 0.4, w * 0.22, 0.0, -w * 0.4],
		[w * 0.2, w * 0.36, w * 0.2, 0.0, -w * 0.64],
		[w * 0.16, w * 0.24, w * 0.14, 0.0, -w * 0.84],
	], 12, c2.darkened(0.08), true, true)
	hs.loft([
		[w * 0.0, w * 0.34, w * 0.16, 0.0, -w * 0.36],
		[w * 0.06, w * 0.3, w * 0.14, 0.0, -w * 0.62],
		[w * 0.12, w * 0.18, w * 0.09, 0.0, -w * 0.78],
	], 10, c.darkened(0.12), true, true)
	# Rows of fangs.
	for k in 5:
		var fz := -w * (0.34 + 0.1 * float(k))
		for side in [-1.0, 1.0]:
			hs.spike(Vector3(side * w * (0.2 - 0.025 * float(k)), w * 0.12, fz), Vector3(0.0, -1.0, -0.12), w * (0.24 - 0.025 * float(k % 2)), w * 0.045, 5, Color(0.95, 0.93, 0.86), Vector3.ZERO, a.lightened(0.2))
			hs.spike(Vector3(side * w * (0.18 - 0.022 * float(k)), w * 0.0, fz), Vector3(0.0, 1.0, -0.1), w * 0.18, w * 0.038, 5, Color(0.92, 0.9, 0.84))
	# Swept-back crown horns and side mandibles.
	for side in [-1.0, 1.0]:
		hs.tube([
			Vector3(side * w * 0.42, w * 0.34, w * 0.06),
			Vector3(side * w * 0.8, w * 0.62, w * 0.34),
			Vector3(side * w * 1.02, w * 0.86, w * 0.72),
			Vector3(side * w * 0.9, w * 0.92, w * 1.12),
		], [w * 0.17, w * 0.14, w * 0.1, w * 0.035], 7, d.lightened(0.14), true, true, a.lightened(0.35))
		hs.spike(Vector3(side * w * 0.56, w * 0.26, w * 0.0), Vector3(side * 0.8, 0.5, -0.35), w * 0.6, w * 0.09, 6, d.lightened(0.18), Vector3(side * 0.1, -0.3, 0.0), a.lightened(0.25))
		hs.spike(Vector3(side * w * 0.34, w * 0.05, -w * 0.28), Vector3(side * 0.6, -0.35, -0.8), w * 0.42, w * 0.08, 5, d.lightened(0.12), Vector3(0.0, -0.1, 0.0), a)
		# Cheek fins
		hs.spike(Vector3(side * w * 0.5, w * 0.16, w * 0.2), Vector3(side * 0.85, 0.2, 0.6), w * 0.5, w * 0.08, 5, c2.darkened(0.12), Vector3.ZERO, a.darkened(0.1))
	_commit(head, hs, ctx["m"]["body"])
	_eyes(ctx, head, Vector3(0.0, w * 0.3, -w * 0.38), w * 0.36, w * 0.14, w * 0.085, 0.32, false)
	# A third burning eye on the brow.
	var hr := RpgForms.Sculpt.new()
	hr.gem(Vector3(0.0, w * 0.44, -w * 0.42), w * 0.11, w * 0.16, w * 0.07, Color.WHITE, 6)
	_glow(ctx, hr, true)
	_crown(ctx, head, Vector3(0.0, w * 0.42, w * 0.12), w * 0.5, w * 0.78, mt.darkened(0.1), 5, true, false)

	# Arms: long, clawed and ready to sweep.
	for side in [-1.0, 1.0]:
		var arm := _arm(ctx, div, Vector3(side * w * 1.04, h * 0.25, 0.0), h * 0.3, w * 0.15, c2.lerp(c, 0.3), c2.darkened(0.06), side, 0.3, w * 0.2)
		var as_ := RpgForms.Sculpt.new()
		for k in 3:
			as_.spike(Vector3((float(k) - 1.0) * w * 0.18, -h * 0.3 - w * 0.16, -w * 0.14), Vector3((float(k) - 1.0) * 0.3, -0.75, -0.6), w * 0.54, w * 0.075, 5, Color(0.93, 0.9, 0.82), Vector3.ZERO, a.lightened(0.25))
		as_.gem(Vector3(0.0, -h * 0.16, -w * 0.15), w * 0.12, w * 0.18, w * 0.08, a.darkened(0.1), 6, a.lightened(0.3))
		_commit(arm, as_, ctx["m"]["body"])
		# Huge torn wings, two ragged layers.
		_wing(ctx, div, Vector3(side * w * 0.9, h * 0.3, w * 0.32), h * 0.92, h * 0.62, c, c2, side, 0.16, 2, false)
		# Thick clawed legs.
		_leg(ctx, div, Vector3(side * w * 0.56, -h * 0.04, 0.02 * w), h * 0.46, w * 0.17, c.darkened(0.06), c2.darkened(0.14), side, 0.0 if side < 0.0 else PI, 0.0, true)
		# Hip spikes
		var hip := RpgForms.Sculpt.new()
		hip.spike(Vector3(side * w * 0.72, -h * 0.06, w * 0.2), Vector3(side * 0.7, -0.1, 0.7), w * 0.5, w * 0.1, 5, c.darkened(0.14), Vector3.ZERO, a.darkened(0.15))
		_commit(div, hip, ctx["m"]["body"])

	# Tail: a heavy, spiked whip ending in a glowing barbed head.
	var tail := _pivot(div, Vector3(0.0, -h * 0.08, w * 0.78), "Tail")
	var ts := RpgForms.Sculpt.new()
	ts.tube([
		Vector3.ZERO,
		Vector3(w * 0.24, -h * 0.06, w * 0.5),
		Vector3(-w * 0.2, -h * 0.11, w * 1.02),
		Vector3(w * 0.3, -h * 0.09, w * 1.5),
		Vector3(w * 0.06, h * 0.06, w * 1.9),
	], [w * 0.26, w * 0.22, w * 0.17, w * 0.12, w * 0.07], 8, c, true, true, c2)
	for k in 4:
		var u := float(k) / 3.0
		ts.spike(Vector3(w * (0.2 - 0.3 * u), -h * (0.05 + 0.06 * u), w * (0.4 + 0.45 * float(k))), Vector3(0.0, 0.8, 0.4), w * 0.42, w * 0.085, 5, a.darkened(0.25), Vector3.ZERO, a.lightened(0.35))
	ts.gem(Vector3(w * 0.06, h * 0.08, w * 1.94), w * 0.2, w * 0.34, w * 0.2, a.darkened(0.1), 6, a.lightened(0.45), 0.06)
	_commit(tail, ts, ctx["m"]["body"])
	ctx["tail"] = tail

	# Glow: heart, eyes reflection, orbiting shards and a big light.
	var g := RpgForms.Sculpt.new()
	g.gem(Vector3(0.0, h * 0.17, -w * 0.98), w * 0.14, w * 0.22, w * 0.1, Color.WHITE, 8)
	g.gem(Vector3(0.0, h * 0.46, -w * 0.34), w * 0.08, w * 0.12, w * 0.08, Color.WHITE, 6)
	for k in 5:
		var ang := TAU * float(k) / 5.0
		g.gem(Vector3(cos(ang) * w * 1.6, h * 0.36 + 0.2 * sin(float(k) * 2.1), 0.4 * sin(ang) + w * 0.2), w * 0.1, w * 0.18, w * 0.1, Color.WHITE, 5)
	_glow(ctx, g, true)
	var light := OmniLight3D.new()
	light.light_color = a
	light.light_energy = 2.2
	light.omni_range = 14.0
	light.position = Vector3(0.0, h * 0.2, -w * 0.6)
	div.add_child(light)
