class_name RpgForms
extends RefCounted

## Shared procedural sculpting kit for Hearthmere's characters, creatures and
## spell effects. Everything is generated at runtime from SurfaceTool meshes, so
## the project stays texture-free and asset-free while escaping primitive
## spheres and cylinders. Winding follows Godot's clockwise-front convention.

const FRONT := Vector3(0.0, 0.0, -1.0)

## Vertex-coloured surface material for multi-part sculpts. All colours ride on
## the mesh, so an entire creature can share one material (and one outline pass)
## while the shader adds object-space grain, rim light and hit flashes.
static func sculpt_material(rim := 0.22, outline: ShaderMaterial = null, roughness := 0.88, metallic := 0.0, kind := 0, detail := 0.85) -> ShaderMaterial:
	var material := SurfaceKit.make(Color(1.0, 1.0, 1.0), roughness, metallic, kind, {
		"vertex_color": true,
		"local_space": true,
		"rim": rim,
		"rim_tint": 0.55,
		"pattern_scale": SurfaceKit.default_scale(kind) * 0.55,
		"detail": detail,
		"bump": 0.22,
	})
	if outline != null:
		material.next_pass = outline
	return material

static func glow_material(color: Color, energy := 1.6, alpha := 1.0, additive := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color.r, color.g, color.b, alpha)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if (additive or alpha < 0.999) else BaseMaterial3D.TRANSPARENCY_DISABLED
	if additive:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

## Builds a transform from a position, an XYZ euler rotation and a scale.
static func xf(origin := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot).scaled(scl), origin)

## Transform whose local +Y spindle points along `dir`, for hanging props.
static func aim_xf(origin: Vector3, dir: Vector3, scl := Vector3.ONE) -> Transform3D:
	var y_axis := dir.normalized()
	if y_axis.length_squared() < 0.001:
		y_axis = Vector3.UP
	var ref := Vector3.BACK if absf(y_axis.dot(Vector3.BACK)) < 0.95 else Vector3.RIGHT
	var x_axis := ref.cross(y_axis).normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	return Transform3D(Basis(x_axis * scl.x, y_axis * scl.y, z_axis * scl.z), origin)

# ---------------------------------------------------------------------------
# Sculpt: a small mesh-builder DSL with per-vertex colour and a transform stack
# ---------------------------------------------------------------------------

class Sculpt:
	extends RefCounted
	var st: SurfaceTool
	var _xf := Transform3D.IDENTITY
	var _stack: Array[Transform3D] = []
	var _vcount := 0

	func _init() -> void:
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func push(t: Transform3D) -> void:
		_stack.append(_xf)
		_xf = _xf * t

	func pop() -> void:
		_xf = _stack.pop_back()

	func v(p: Vector3, c: Color) -> int:
		st.set_color(c)
		st.add_vertex(_xf * p)
		var idx := _vcount
		_vcount += 1
		return idx

	func tri(a: int, b: int, c: int) -> void:
		st.add_index(a)
		st.add_index(b)
		st.add_index(c)

	## Adds a triangle and flips it if needed so its Godot normal points along
	## `outward` (local space, before the transform stack).
	func face(a: int, pa: Vector3, b: int, pb: Vector3, c: int, pc: Vector3, outward: Vector3) -> void:
		var normal := (pc - pa).cross(pb - pa)
		if normal.dot(outward) >= 0.0:
			tri(a, b, c)
		else:
			tri(a, c, b)

	## Elliptical loft stacked along +Y. Sections: [y, rx, rz, x_off?, z_off?].
	func loft(sections: Array, sides: int, color: Color, cap_bottom := true, cap_top := true, phase := 0.0, color_top: Variant = null) -> void:
		if sections.size() < 2:
			return
		var rings: Array = []
		var colors: Array = []
		for i in sections.size():
			var sec: Array = sections[i]
			var y: float = sec[0]
			var rx: float = maxf(float(sec[1]), 0.001)
			var rz: float = maxf(float(sec[2]), 0.001)
			var xoff: float = float(sec[3]) if sec.size() > 3 else 0.0
			var zoff: float = float(sec[4]) if sec.size() > 4 else 0.0
			var col := color if color_top == null else color.lerp(color_top, float(i) / float(maxi(1, sections.size() - 1)))
			colors.append(col)
			var ids: Array = []
			for s in sides:
				var a := phase + TAU * float(s) / float(sides)
				ids.append(v(Vector3(xoff + cos(a) * rx, y, zoff + sin(a) * rz), col))
			rings.append(ids)
		var n := sides
		for r in range(rings.size() - 1):
			var lo: Array = rings[r]
			var hi: Array = rings[r + 1]
			for s in n:
				var s2 := (s + 1) % n
				tri(lo[s], lo[s2], hi[s])
				tri(lo[s2], hi[s2], hi[s])
		if cap_bottom:
			var f: Array = sections[0]
			var ci := v(Vector3(float(f[3]) if f.size() > 3 else 0.0, float(f[0]), float(f[4]) if f.size() > 4 else 0.0), colors[0])
			var ring0: Array = rings[0]
			for s in n:
				var s2 := (s + 1) % n
				tri(ci, ring0[s2], ring0[s])
		if cap_top:
			var l: Array = sections[sections.size() - 1]
			var ci2 := v(Vector3(float(l[3]) if l.size() > 3 else 0.0, float(l[0]), float(l[4]) if l.size() > 4 else 0.0), colors[colors.size() - 1])
			var ring1: Array = rings[rings.size() - 1]
			for s in n:
				var s2 := (s + 1) % n
				tri(ci2, ring1[s], ring1[s2])

	## Generalised swept tube along a polyline. `radii` entries may be floats or
	## Vector2 (x = side radius, y = binormal radius).
	func tube(points: Array, radii: Array, sides: int, color: Color, cap_start := true, cap_end := true, color_end: Variant = null, ref := Vector3.UP) -> void:
		var count := mini(points.size(), radii.size())
		if count < 2:
			return
		var frames: Array = []
		var rings: Array = []
		var colors: Array = []
		for i in count:
			var p: Vector3 = points[i]
			var tangent: Vector3
			if i == 0:
				tangent = (points[1] as Vector3) - p
			elif i == count - 1:
				tangent = p - (points[count - 2] as Vector3)
			else:
				tangent = (points[i + 1] as Vector3) - (points[i - 1] as Vector3)
			if tangent.length_squared() < 0.0000001:
				tangent = Vector3.UP
			tangent = tangent.normalized()
			var use_ref := ref
			if absf(tangent.dot(use_ref)) > 0.96:
				use_ref = Vector3.RIGHT
			var side := tangent.cross(use_ref).normalized()
			var up2 := tangent.cross(side).normalized()
			var r: Variant = radii[i]
			var rx: float = float(r.x) if r is Vector2 else float(r)
			var rz: float = float(r.y) if r is Vector2 else float(r)
			rx = maxf(rx, 0.001)
			rz = maxf(rz, 0.001)
			var col := color if color_end == null else color.lerp(color_end, float(i) / float(maxi(1, count - 1)))
			colors.append(col)
			var ids: Array = []
			for s in sides:
				var a := TAU * float(s) / float(sides)
				ids.append(v(p + side * (cos(a) * rx) + up2 * (sin(a) * rz), col))
			rings.append(ids)
			frames.append({"p": p, "side": side, "up": up2, "t": tangent})
		for i in range(count - 1):
			var lo: Array = rings[i]
			var hi: Array = rings[i + 1]
			for s in sides:
				var s2 := (s + 1) % sides
				tri(lo[s], hi[s], lo[s2])
				tri(lo[s2], hi[s], hi[s2])
		if cap_start:
			var fr: Dictionary = frames[0]
			var ci := v(fr["p"], colors[0])
			var r0: Array = rings[0]
			for s in sides:
				var s2 := (s + 1) % sides
				tri(ci, r0[s], r0[s2])
		if cap_end:
			var fr2: Dictionary = frames[count - 1]
			var ci2 := v(fr2["p"], colors[colors.size() - 1])
			var r1: Array = rings[count - 1]
			for s in sides:
				var s2 := (s + 1) % sides
				tri(ci2, r1[s2], r1[s])

	## A tapered horn, claw, thorn or fang curving toward `bend`.
	func spike(base: Vector3, dir: Vector3, length: float, radius: float, sides: int, color: Color, bend := Vector3.ZERO, tip_color: Variant = null, flat := 1.0) -> void:
		var d := dir.normalized() if dir.length_squared() > 0.000001 else Vector3.UP
		var pts: Array = []
		var rad: Array = []
		var steps := 5
		for i in steps:
			var t := float(i) / float(steps - 1)
			pts.append(base + d * (length * t) + bend * (t * t))
			var taper := pow(1.0 - t, 0.82)
			var rr := radius * (0.06 + 0.94 * taper) if i < steps - 1 else 0.002
			rad.append(Vector2(rr, rr * flat))
		tube(pts, rad, sides, color, true, true, color if tip_color == null else tip_color)

	## Faceted gem / rhombus with a waist ring. ry is the tip distance.
	func gem(center: Vector3, rx: float, ry: float, rz: float, color: Color, sides := 4, tip_color: Variant = null, bottom_ry := -1.0) -> void:
		var top_c: Color = color if tip_color == null else (tip_color as Color)
		var brid := -ry * 0.5 if bottom_ry < 0.0 else bottom_ry
		var ring: Array = []
		for s in sides:
			var a := TAU * float(s) / float(sides)
			ring.append(v(center + Vector3(cos(a) * rx, 0.0, sin(a) * rz), color))
		var top := v(center + Vector3(0.0, ry, 0.0), top_c)
		var bot := v(center + Vector3(0.0, -brid, 0.0), color.darkened(0.18))
		for s in sides:
			var s2 := (s + 1) % sides
			tri(top, ring[s], ring[s2])
			tri(bot, ring[s2], ring[s])

	## Flat or ridged polygon slab in local XY facing -Z. Outline must be CCW.
	func slab(outline: PackedVector2Array, thickness: float, color: Color, ridge := 0.0, color_back: Variant = null) -> void:
		if outline.size() < 3:
			return
		var cx := 0.0
		var cy := 0.0
		for p in outline:
			cx += p.x
			cy += p.y
		cx /= float(outline.size())
		cy /= float(outline.size())
		var front := -thickness * 0.5
		var back := thickness * 0.5
		var f_ids: Array = []
		var b_ids: Array = []
		for p in outline:
			f_ids.append(v(Vector3(p.x, p.y, front), color))
			b_ids.append(v(Vector3(p.x, p.y, back), color if color_back == null else color_back))
		var fc := v(Vector3(cx, cy, front - ridge), color.lightened(0.06) if ridge > 0.0 else color)
		var bc := v(Vector3(cx, cy, back + ridge * 0.6), color if color_back == null else color_back)
		var n := outline.size()
		for i in n:
			var j := (i + 1) % n
			# front faces -Z, back faces +Z (double sided cloth / plate)
			tri(fc, f_ids[i], f_ids[j])
			tri(bc, b_ids[j], b_ids[i])
			var pi := outline[i]
			var pj := outline[j]
			var outw := Vector3(pj.y - pi.y, -(pj.x - pi.x), 0.0)
			face(f_ids[i], Vector3(pi.x, pi.y, front), f_ids[j], Vector3(pj.x, pj.y, front), b_ids[j], Vector3(pj.x, pj.y, back), outw)
			face(f_ids[i], Vector3(pi.x, pi.y, front), b_ids[j], Vector3(pj.x, pj.y, back), b_ids[i], Vector3(pi.x, pi.y, back), outw)

	func tatter_slab(width: float, length: float, color: Color, thickness := 0.024, jag := 0.22, ridge := 0.03, color_back: Variant = null) -> void:
		var w := width * 0.5
		var outline := PackedVector2Array([
			Vector2(-w, 0.0),
			Vector2(-w * 0.72, -length * 0.42),
			Vector2(-w * 0.58, -length * (0.86 - jag * 0.5)),
			Vector2(-w * 0.30, -length),
			Vector2(-w * 0.06, -length * (0.82 + jag * 0.35)),
			Vector2(w * 0.14, -length * 0.96),
			Vector2(w * 0.36, -length * (0.78 - jag * 0.1)),
			Vector2(w * 0.62, -length * (0.9 + jag * 0.12)),
			Vector2(w * 0.82, -length * 0.46),
			Vector2(w, 0.0),
		])
		slab(outline, thickness, color, ridge, color_back)

	func leaf(center: Vector3, length: float, width: float, color: Color, rot := Vector3.ZERO, thickness := 0.014) -> void:
		var outline := PackedVector2Array([
			Vector2(0.0, -length * 0.5),
			Vector2(width * 0.42, -length * 0.16),
			Vector2(width * 0.26, length * 0.24),
			Vector2(0.0, length * 0.5),
			Vector2(-width * 0.26, length * 0.24),
			Vector2(-width * 0.42, -length * 0.16),
		])
		push(Transform3D(Basis.from_euler(rot), center))
		slab(outline, thickness, color, 0.012, color.darkened(0.22))
		pop()

	## Stylised flame plume: a central curling tongue with side licks.
	func flame(origin: Vector3, height: float, width: float, color: Color, tip_color: Variant = null, tongues := 3, lean := Vector3.ZERO, sides := 6) -> void:
		var top_c: Color = color.lightened(0.35) if tip_color == null else (tip_color as Color)
		var specs: Array = [[0.0, 1.0, 0.0], [-0.55, 0.66, 0.7], [0.55, 0.72, -0.6], [0.0, 0.55, 0.25], [-0.2, 0.45, -0.5]]
		for i in mini(tongues + 1, specs.size()):
			var spec: Array = specs[i]
			var off := float(spec[0]) * width
			var h := height * float(spec[1])
			var curl := float(spec[2])
			var pts: Array = []
			var rad: Array = []
			var steps := 6
			for k in steps:
				var t := float(k) / float(steps - 1)
				var sway := sin(t * PI * 1.35) * width * 0.34 * curl
				pts.append(origin + lean * (t * t) + Vector3(off * t + sway, h * t, sway * 0.4 * curl))
				var taper := pow(1.0 - t, 0.72) * (0.55 + 0.45 * sin(minf(t * 3.6, PI * 0.5)))
				var rr := maxf(width * 0.5 * taper, 0.012)
				rad.append(Vector2(rr, rr * 0.72))
			tube(pts, rad, sides, color, true, true, top_c)

	## Faceted star / crystal burst.
	func star(center: Vector3, points: int, outer: float, inner: float, height: float, color: Color, tip_color: Variant = null, yaw := 0.0) -> void:
		var ring: Array = []
		for s in points * 2:
			var a := yaw + TAU * float(s) / float(points * 2)
			var rr := outer if s % 2 == 0 else inner
			ring.append(v(center + Vector3(cos(a) * rr, 0.0, sin(a) * rr), color))
		var top := v(center + Vector3(0.0, height, 0.0), color if tip_color == null else (tip_color as Color))
		var bot := v(center + Vector3(0.0, -height * 0.55, 0.0), color.darkened(0.2))
		for s in ring.size():
			var s2 := (s + 1) % ring.size()
			tri(top, ring[s], ring[s2])
			tri(bot, ring[s2], ring[s])

	## Flat inlaid rune strokes on the XZ plane (for circles and sigils).
	func glyph(origin: Vector3, right: Vector3, forward: Vector3, size: float, stroke: float, color: Color, index: int) -> void:
		var patterns := [
			[[Vector2(0.0, -0.5), Vector2(0.0, 0.5)], [Vector2(0.0, 0.1), Vector2(0.36, 0.5)], [Vector2(-0.3, -0.15), Vector2(0.3, -0.15)]],
			[[Vector2(0.0, -0.5), Vector2(0.36, 0.0)], [Vector2(0.36, 0.0), Vector2(0.0, 0.5)], [Vector2(0.0, 0.5), Vector2(-0.36, 0.0)], [Vector2(-0.36, 0.0), Vector2(0.0, -0.5)]],
			[[Vector2(-0.32, -0.46), Vector2(0.28, -0.46)], [Vector2(0.28, -0.46), Vector2(-0.28, 0.1)], [Vector2(-0.28, 0.1), Vector2(0.32, 0.5)]],
			[[Vector2(-0.34, 0.46), Vector2(0.0, 0.0)], [Vector2(0.34, 0.46), Vector2(0.0, 0.0)], [Vector2(0.0, 0.0), Vector2(0.0, -0.5)]],
			[[Vector2(0.0, -0.5), Vector2(0.0, 0.5)], [Vector2(0.0, 0.42), Vector2(0.32, 0.18)], [Vector2(0.0, 0.08), Vector2(0.26, -0.12)]],
			[[Vector2(0.0, -0.5), Vector2(0.0, 0.5)], [Vector2(0.0, 0.5), Vector2(-0.3, 0.22)], [Vector2(0.0, 0.5), Vector2(0.3, 0.22)], [Vector2(-0.24, -0.12), Vector2(0.24, -0.12)]],
			[[Vector2(-0.3, -0.5), Vector2(0.3, 0.5)], [Vector2(0.3, -0.5), Vector2(-0.3, 0.5)], [Vector2(-0.34, 0.0), Vector2(0.34, 0.0)]],
			[[Vector2(-0.28, 0.5), Vector2(-0.28, 0.05)], [Vector2(-0.28, 0.05), Vector2(0.3, 0.05)], [Vector2(0.3, 0.05), Vector2(0.3, -0.5)], [Vector2(-0.28, -0.22), Vector2(0.3, -0.22)]],
		]
		var strokes: Array = patterns[posmod(index, patterns.size())]
		for st_points in strokes:
			for k in range(st_points.size() - 1):
				var a: Vector2 = st_points[k] * size
				var b: Vector2 = st_points[k + 1] * size
				var dir := (b - a)
				var side := Vector2(-dir.y, dir.x).normalized() * stroke * 0.5
				var hw := stroke * 0.5
				var pts2 := [a + side + dir.normalized() * hw, b + side - dir.normalized() * hw, b - side - dir.normalized() * hw, a - side + dir.normalized() * hw]
				var lp: Array = []
				for p2 in pts2:
					lp.append(origin + right * p2.x + forward * p2.y)
				var ids: Array = []
				for p3 in lp:
					ids.append(v(p3, color))
				var nrm := forward.cross(right)
				face(ids[0], lp[0], ids[1], lp[1], ids[2], lp[2], nrm)
				face(ids[0], lp[0], ids[2], lp[2], ids[3], lp[3], nrm)

	func commit() -> ArrayMesh:
		st.generate_normals()
		return st.commit()


# ---------------------------------------------------------------------------
# Static effect-mesh recipes (single-colour, shaped for spell VFX)
# ---------------------------------------------------------------------------

## Faceted rune band used for wards, cast circles and ground sigils. It replaces
## a plain torus with a beveled double band, broken notches and outer teeth.
static func rune_band_mesh(inner_r: float, outer_r: float, segments := 40, notches := true) -> ArrayMesh:
	var s := Sculpt.new()
	var step := TAU / float(segments)
	for i in segments:
		if notches and i % 10 == 4:
			continue
		var a0 := step * float(i)
		var a1 := step * float(i + 1)
		var mid := (a0 + a1) * 0.5
		var width := outer_r - inner_r
		var bevel := width * 0.22
		var ridge := width * 0.10
		var radii := [inner_r, inner_r + bevel, outer_r - bevel, outer_r]
		var heights := [0.0, ridge, ridge, 0.0]
		for band in 3:
			var r0a: float = radii[band]
			var r1a: float = radii[band + 1]
			var ya: float = heights[band]
			var yb: float = heights[band + 1]
			var p0 := Vector3(cos(a0) * r0a, ya, sin(a0) * r0a)
			var p1 := Vector3(cos(a0) * r1a, yb, sin(a0) * r1a)
			var p2 := Vector3(cos(a1) * r1a, yb, sin(a1) * r1a)
			var p3 := Vector3(cos(a1) * r0a, ya, sin(a1) * r0a)
			var ids := [s.v(p0, Color.WHITE), s.v(p1, Color.WHITE), s.v(p2, Color.WHITE), s.v(p3, Color.WHITE)]
			var outward := Vector3(0.0, 1.0, 0.0)
			s.face(ids[0], p0, ids[1], p1, ids[2], p2, outward)
			s.face(ids[0], p0, ids[2], p2, ids[3], p3, outward)
	# Outer pointed teeth every 30 degrees, and inner ticks between them.
	for i in 12:
		var a := TAU * float(i) / 12.0
		var a_l := a - step * 1.5
		var a_r := a + step * 1.5
		var tip := Vector3(cos(a) * (outer_r * (1.10 if i % 3 == 0 else 1.05)), 0.0, sin(a) * (outer_r * (1.10 if i % 3 == 0 else 1.05)))
		var l := Vector3(cos(a_l) * outer_r, 0.0, sin(a_l) * outer_r)
		var r := Vector3(cos(a_r) * outer_r, 0.0, sin(a_r) * outer_r)
		var ids := [s.v(l, Color.WHITE), s.v(tip, Color.WHITE), s.v(r, Color.WHITE)]
		s.face(ids[0], l, ids[1], tip, ids[2], r, Vector3.UP)
	return s.commit()

## A jagged blast crest: sharp alternating shock-petals with a broken inner
## rune ring. Used by ground shockwaves instead of smooth torus hoops.
static func shockwave_crest_mesh(inner_r := 0.52, outer_r := 1.0, petals := 12, seed := 7) -> ArrayMesh:
	var s := Sculpt.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var count := petals * 2
	var outer_pts: Array = []
	var inner_pts: Array = []
	for i in count:
		var a := TAU * float(i) / float(count)
		var even := i % 2 == 0
		var out_r := outer_r * (1.0 if even else rng.randf_range(0.62, 0.74))
		var in_r := inner_r * (1.0 if even else rng.randf_range(1.16, 1.34))
		outer_pts.append(Vector3(cos(a) * out_r, 0.0, sin(a) * out_r))
		inner_pts.append(Vector3(cos(a) * in_r, 0.0, sin(a) * in_r))
	# Build the crest as a ring of spear-shaped petals with a raised spine.
	for i in count:
		var j := (i + 1) % count
		var oi: Vector3 = outer_pts[i]
		var oj: Vector3 = outer_pts[j]
		var ii: Vector3 = inner_pts[i]
		var ij: Vector3 = inner_pts[j]
		var mid := (oi + oj + ii + ij) * 0.25 + Vector3(0.0, 0.055 if i % 2 == 0 else 0.02, 0.0)
		var ids := [s.v(oi, Color.WHITE), s.v(oj, Color.WHITE), s.v(mid, Color.WHITE), s.v(ii, Color.WHITE), s.v(ij, Color.WHITE)]
		var up := Vector3.UP
		s.face(ids[0], oi, ids[1], oj, ids[2], mid, up)
		s.face(ids[0], oi, ids[2], mid, ids[3], ii, up)
		s.face(ids[2], mid, ids[1], oj, ids[4], ij, up)
		s.face(ids[2], mid, ids[4], ij, ids[3], ii, up)
	# Inner broken rune ring.
	for i in petals:
		if i % 3 == 2:
			continue
		var a0 := TAU * float(i) / float(petals) + 0.08
		var a1 := TAU * float(i + 1) / float(petals) - 0.08
		var ri := inner_r * 0.52
		var ro := inner_r * 0.66
		var p := [Vector3(cos(a0) * ri, 0.01, sin(a0) * ri), Vector3(cos(a0) * ro, 0.03, sin(a0) * ro), Vector3(cos(a1) * ro, 0.03, sin(a1) * ro), Vector3(cos(a1) * ri, 0.01, sin(a1) * ri)]
		var ids2 := [s.v(p[0], Color.WHITE), s.v(p[1], Color.WHITE), s.v(p[2], Color.WHITE), s.v(p[3], Color.WHITE)]
		s.face(ids2[0], p[0], ids2[1], p[1], ids2[2], p[2], Vector3.UP)
		s.face(ids2[0], p[0], ids2[2], p[2], ids2[3], p[3], Vector3.UP)
	return s.commit()

## A tapered curved blade-wave: sharp outer edge, feathered inner trailing edge
## and a raised central spine. In XZ plane centered on +Z forward.
static func crescent_mesh(radius: float, half_angle: float, width: float, spike_count := 5) -> ArrayMesh:
	var s := Sculpt.new()
	var samples := 28
	var rows: Array = []
	for i in samples + 1:
		var u := float(i) / float(samples)
		var a := lerpf(-half_angle, half_angle, u)
		var taper := 0.10 + 0.90 * pow(sin(PI * u), 0.7)
		var w := width * taper
		var dir_o := Vector3(sin(a), 0.0, -cos(a))
		var outward := Vector3(sin(a), 0.0, -cos(a))
		var tangent := Vector3(cos(a), 0.0, sin(a))
		var edge := dir_o * radius + outward * (w * 0.15)
		var back := dir_o * (radius - w)
		var mid := (edge + back) * 0.5 + Vector3(0.0, 0.10 * taper, 0.0)
		var rear := Vector3(sin(a) * (radius - w), 0.0, -cos(a) * (radius - w))
		rows.append([edge + Vector3(0.0, 0.02, 0.0), mid, rear, tangent, taper, u])
	for i in samples:
		var r0: Array = rows[i]
		var r1: Array = rows[i + 1]
		var quad := [
			[r0[0], r1[0], r1[1], r0[1]],
			[r0[1], r1[1], r1[2], r0[2]],
		]
		for q in quad:
			var p0: Vector3 = q[0]
			var p1: Vector3 = q[1]
			var p2: Vector3 = q[2]
			var p3: Vector3 = q[3]
			var ids := [s.v(p0, Color.WHITE), s.v(p1, Color.WHITE), s.v(p2, Color.WHITE), s.v(p3, Color.WHITE)]
			var up := (p1 - p0).cross(p3 - p0)
			if up.y < 0.0:
				up = -up
			if up.length_squared() < 0.000001:
				up = Vector3.UP
			s.face(ids[0], p0, ids[1], p1, ids[2], p2, up)
			s.face(ids[0], p0, ids[2], p2, ids[3], p3, up)
	# Trailing jagged sparks along the back edge.
	for i in spike_count:
		var u := (float(i) + 0.5) / float(spike_count)
		var a := lerpf(-half_angle, half_angle, u) * 0.86
		var taper := sin(PI * u)
		var base := Vector3(sin(a), 0.0, -cos(a)) * (radius - width * 0.55 * taper)
		var tip := Vector3(sin(a), 0.0, -cos(a)) * (radius - width * (1.55 + 0.35 * float(i % 2)))
		var side := Vector3(cos(a), 0.0, sin(a)) * (width * 0.13)
		var p := [base + side, tip, base - side]
		var ids := [s.v(p[0], Color.WHITE), s.v(p[1], Color.WHITE), s.v(p[2], Color.WHITE)]
		s.face(ids[0], p[0], ids[1], p[1], ids[2], p[2], Vector3.UP)
	return s.commit()

## Faceted foxfire / flame spell mesh. Used for orbs, motes and cast cores.
static func flame_mesh(height: float, width: float, tongues := 3, lean := Vector3(0.0, 0.0, 0.2)) -> ArrayMesh:
	var s := Sculpt.new()
	s.flame(Vector3.ZERO, height, width, Color.WHITE, Color.WHITE, tongues, lean)
	return s.commit()

## Faceted crystal star used by bursts, impact pops and starfall cores.
static func star_mesh(points: int, outer: float, inner: float, height: float, yaw := 0.0) -> ArrayMesh:
	var s := Sculpt.new()
	s.star(Vector3.ZERO, points, outer, inner, height, Color.WHITE, Color.WHITE, yaw)
	return s.commit()

## Angular rune glyph mesh lying on the XZ plane.
static func glyph_mesh(index: int, size: float, stroke: float) -> ArrayMesh:
	var s := Sculpt.new()
	s.glyph(Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, size, stroke, Color.WHITE, index)
	return s.commit()

## Stylised leaf / petal mesh for ambient foliage.
static func leaf_mesh(length: float, width: float) -> ArrayMesh:
	var s := Sculpt.new()
	s.leaf(Vector3.ZERO, length, width, Color.WHITE, Vector3.ZERO, 0.012)
	return s.commit()

## A curved, tapered spark shard for impact particles and dash streaks.
static func shard_mesh(length := 0.12, width := 0.03) -> ArrayMesh:
	var s := Sculpt.new()
	s.spike(Vector3(0.0, 0.0, -length * 0.5), Vector3(0.0, 0.0, 1.0), length, width, 4, Color.WHITE, Vector3.ZERO, Color.WHITE, 0.6)
	return s.commit()
