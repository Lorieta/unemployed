shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Shared surface shader for Hearthmere and its people. Authored tileable
// detail textures (assets/textures/world/detail_*.png) are sampled triplanar
// and blended over procedural grain, so every wall, plank, shingle, fur pelt,
// cloth bolt, tree trunk and rune-etched blade reads as real material. Static
// world meshes use world space; characters and sculpted monsters use object
// space so the grain travels with the body.

uniform vec3 albedo_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 secondary_color : source_color = vec3(0.5, 0.5, 0.5);
uniform vec3 emission_color : source_color = vec3(0.0, 0.0, 0.0);
uniform vec3 rim_color : source_color = vec3(1.0, 0.94, 0.84);
uniform vec3 flash_color : source_color = vec3(1.0, 1.0, 1.0);

uniform float roughness = 0.88;
uniform float metallic = 0.0;
uniform float specular = 0.5;
uniform float emission_energy = 0.0;
uniform float pattern_scale = 1.0;
uniform float detail_strength = 1.0;
uniform float bump_strength = 0.35;
uniform float rim_amount = 0.0;
uniform float rim_tint = 0.6;
uniform float flash_amount = 0.0;
uniform float wetness = 0.0;
uniform float noise_offset = 0.0;
uniform float patina = 0.5;
// Authored tiled detail texture; sampled triplanar and blended over the
// procedural grain so surfaces read as real material close up.
uniform sampler2D detail_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_strength = 1.0;
uniform float tex_scale = 1.0;

// 0 plain, 1 masonry, 2 planks, 3 shingles, 4 cloth, 5 fur, 6 forged metal,
// 7 rock, 8 earth/soil, 9 foliage/moss, 10 leather, 11 skin, 12 crystal/obsidian,
// 13 hide/scales, 14 brick, 15 hay/straw, 16 water/ice, 17 rune stone.
uniform int surface_kind = 0;
uniform bool use_vertex_color = false;
uniform bool local_space = false;

varying vec3 v_world;
varying vec3 v_local;
varying vec3 v_normal_w;
varying vec3 v_normal_l;
varying vec3 v_color;

float hash21(vec2 p) {
	p = fract(p * vec2(127.31, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm2(vec2 p) {
	float total = 0.0;
	float amp = 0.55;
	for (int i = 0; i < 4; i++) {
		total += vnoise(p) * amp;
		p = p * 2.03 + vec2(13.7, 7.1);
		amp *= 0.5;
	}
	return total;
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i);
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	return mix(
		mix(mix(n000, n100, u.x), mix(n010, n110, u.x), u.y),
		mix(mix(n001, n101, u.x), mix(n011, n111, u.x), u.y),
		u.z
	);
}

// Returns a tint multiplier in rgb, a height field in a, and a roughness delta
// in b. `joint` marks mortar/seams so they can be darkened and held matte.
vec4 pattern2(vec2 uv, int kind, float seed, out float rough_delta) {
	rough_delta = 0.0;
	vec3 tint = vec3(1.0);
	float height = 0.5;
	float joint = 0.0;
	if (kind == 1 || kind == 14) {
		// Masonry courses / brickwork.
		vec2 b = uv * vec2(kind == 14 ? 2.4 : 1.15, kind == 14 ? 5.6 : 2.15);
		b.x += 0.5 * mod(floor(b.y), 2.0);
		vec2 f = fract(b);
		vec2 e = smoothstep(vec2(0.0), vec2(0.07), f) * (1.0 - smoothstep(vec2(0.93), vec2(1.0), f));
		joint = 1.0 - e.x * e.y;
		float cell = hash21(floor(b) + seed);
		float grain = fbm2(uv * 6.5 + cell * 11.0);
		float chip = smoothstep(0.75, 0.95, fbm2(uv * 17.0 + seed));
		tint = mix(vec3(0.84, 0.81, 0.77), vec3(1.08, 1.04, 0.98), cell * 0.7 + grain * 0.3);
		tint = mix(tint, secondary_color * 1.8, joint * 0.55);
		tint *= 1.0 - chip * 0.10;
		height = (e.x * e.y) * (0.65 + 0.25 * grain) - joint * 0.15;
		rough_delta = joint * 0.14;
	} else if (kind == 2) {
		// Timber planks with seams and long grain.
		float px = uv.x * 3.2 + seed;
		float id = floor(px);
		float fx = fract(px);
		float seam = smoothstep(0.0, 0.045, fx) * smoothstep(1.0, 0.955, fx);
		float grain = fbm2(vec2(uv.x * 26.0 + id * 9.1, uv.y * 2.2 + id * 3.7));
		float knot = smoothstep(0.82, 0.96, vnoise(vec2(uv.x * 7.0 + id, uv.y * 1.5)));
		float plank_shade = 0.88 + 0.22 * hash21(vec2(id, seed));
		float line = 0.90 + 0.18 * grain;
		tint = vec3(plank_shade) * mix(vec3(1.0), vec3(1.07, 0.97, 0.86), grain);
		tint *= line;
		tint = mix(tint, secondary_color * 1.6, (1.0 - seam) * 0.62);
		height = seam * (0.7 + 0.2 * grain) - knot * 0.12;
		rough_delta = (1.0 - seam) * 0.10;
	} else if (kind == 3) {
		// Shingles / slate / thatch courses.
		float row = uv.y * 2.6 + seed;
		float yy = fract(row);
		float xx = uv.x * 2.4 + 0.5 * mod(floor(row), 2.0);
		float fx = fract(xx);
		float id = hash21(vec2(floor(xx), floor(row)) + seed);
		float seam_x = smoothstep(0.0, 0.06, fx) * smoothstep(1.0, 0.94, fx);
		float seam_y = smoothstep(0.0, 0.10, yy) * smoothstep(1.0, 0.86, yy);
		float lower_rag = 1.0 - smoothstep(0.02, 0.16, yy) * 0.5;
		float chip = fbm2(vec2(xx * 3.0, row * 1.4) + seed);
		tint = mix(vec3(0.82, 0.84, 0.86), vec3(1.12, 1.08, 1.02), id * 0.65 + chip * 0.35);
		tint = mix(tint, secondary_color * 1.4, (1.0 - seam_x * seam_y) * 0.55 * lower_rag);
		height = seam_x * seam_y * (0.55 + 0.25 * chip);
		rough_delta = (1.0 - seam_x * seam_y) * 0.08;
	} else if (kind == 4) {
		// Woven cloth / wool: warp and weft, plus worn patches.
		float warp = sin(uv.x * 128.0 + sin(uv.y * 21.0) * 1.4);
		float weft = sin(uv.y * 110.0 + sin(uv.x * 17.0) * 1.2);
		float weave = warp * weft * 0.5 + 0.5;
		float wear = fbm2(uv * 4.0 + seed);
		tint = vec3(0.92 + weave * 0.11) * mix(vec3(1.0), vec3(1.07, 1.0, 0.92), wear);
		tint = mix(tint, vec3(0.72), smoothstep(0.72, 0.95, wear) * 0.15);
		height = 0.5 + weave * 0.12 + wear * 0.12;
		rough_delta = (0.5 - wear) * 0.12;
	} else if (kind == 5) {
		// Fur: directional strands with clumps.
		vec2 fuv = vec2(uv.x * 20.0 + sin(uv.y * 7.0) * 0.8, uv.y * 5.0 + seed);
		float strand = fbm2(fuv);
		float clump = fbm2(uv * 6.0 + seed * 3.0);
		float shine = pow(strand, 3.0);
		tint = mix(vec3(0.86, 0.82, 0.78), vec3(1.10, 1.05, 0.98), strand * 0.65 + clump * 0.35);
		tint += vec3(0.05, 0.045, 0.035) * shine;
		height = 0.35 + strand * 0.45 + clump * 0.2;
		rough_delta = (0.5 - strand) * 0.18;
	} else if (kind == 6) {
		// Forged metal: brushed scratches, hammer mottling and patina in lows.
		float brush = fbm2(vec2(uv.x * 46.0 + seed, uv.y * 4.0));
		float hammer = fbm2(uv * vec2(9.0, 9.0) + seed * 2.0);
		float pat = smoothstep(0.58, 0.82, fbm2(uv * 5.5 + seed * 5.0)) * patina;
		tint = vec3(0.90 + hammer * 0.22) * (0.94 + brush * 0.12);
		tint = mix(tint, mix(tint, secondary_color * 1.6, 0.55), pat);
		height = 0.5 + hammer * 0.24 + brush * 0.14;
		rough_delta = (0.5 - hammer) * 0.22 + pat * 0.22;
	} else if (kind == 7) {
		// Rock: strata, cracks and mineral flecks.
		float strata = fbm2(vec2(uv.x * 2.4 + seed, uv.y * 5.2));
		float crack = abs(vnoise(uv * 7.5 + seed) - 0.5);
		crack = 1.0 - smoothstep(0.0, 0.055, crack);
		float fleck = smoothstep(0.83, 0.96, vnoise(uv * 34.0 + seed));
		tint = mix(vec3(0.80), vec3(1.14), strata);
		tint *= 1.0 - crack * 0.24;
		tint += vec3(0.07) * fleck;
		height = 0.4 + strata * 0.4 - crack * 0.25 + fleck * 0.05;
		rough_delta = (0.5 - strata) * 0.16;
	} else if (kind == 8) {
		// Earth / tilled soil / gravel.
		float clod = fbm2(uv * 7.0 + seed);
		float pebble = smoothstep(0.82, 0.95, vnoise(uv * 28.0 + seed));
		float damp = smoothstep(0.62, 0.9, fbm2(uv * 2.2 + seed * 3.0));
		tint = mix(vec3(0.82, 0.78, 0.72), vec3(1.12, 1.05, 0.95), clod);
		tint = mix(tint, secondary_color * 1.8, pebble * 0.3);
		tint *= 1.0 - damp * 0.15;
		height = 0.35 + clod * 0.45 + pebble * 0.15;
		rough_delta = -damp * 0.12;
	} else if (kind == 9) {
		// Foliage, moss and grain crops: leaf clumps and bright tips.
		float leaf = fbm2(uv * 16.0 + seed);
		float clump = fbm2(uv * 4.5 + seed * 2.0);
		float tip = smoothstep(0.68, 0.9, fbm2(vec2(uv.x * 30.0, uv.y * 11.0) + seed));
		tint = mix(vec3(0.76, 0.86, 0.72), vec3(1.12, 1.12, 0.92), leaf * 0.6 + clump * 0.4);
		tint = mix(tint, vec3(1.28, 1.24, 0.95), tip * 0.3);
		height = 0.3 + leaf * 0.45 + clump * 0.25;
		rough_delta = (0.5 - leaf) * 0.14;
	} else if (kind == 10) {
		// Leather: pores, creases and scuffs.
		float pore = vnoise(uv * 42.0 + seed);
		float wear = fbm2(uv * 6.0 + seed);
		float crease = 1.0 - smoothstep(0.0, 0.06, abs(vnoise(uv * 13.0 + seed) - 0.5));
		tint = mix(vec3(0.88), vec3(1.10), wear);
		tint *= 0.95 + pore * 0.10;
		tint *= 1.0 - crease * 0.18;
		height = 0.45 + wear * 0.25 - crease * 0.25 + pore * 0.08;
		rough_delta = (0.5 - wear) * 0.16;
	} else if (kind == 11) {
		// Skin: gentle mottling only, so faces stay clean.
		float mott = fbm2(uv * 8.0 + seed);
		float flush = fbm2(uv * 2.4 + seed * 4.0);
		tint = mix(vec3(0.96, 0.95, 0.94), vec3(1.03, 1.0, 0.98), mott);
		tint = mix(tint, vec3(1.04, 0.97, 0.94), flush * 0.25);
		height = 0.5 + mott * 0.1;
		rough_delta = (0.5 - mott) * 0.06;
	} else if (kind == 12) {
		// Crystal, obsidian and void glass: sharp facets and glowing veins.
		float facet = floor(vnoise(uv * 5.5 + seed) * 5.0) / 5.0;
		float vein = 1.0 - smoothstep(0.0, 0.045, abs(fbm2(uv * 4.0 + seed * 2.0) - 0.5));
		float glass = fbm2(uv * 13.0 + seed);
		tint = mix(vec3(0.72, 0.72, 0.80), vec3(1.16, 1.08, 1.2), facet * 0.55 + glass * 0.45);
		tint += secondary_color * vein * 0.45;
		height = 0.3 + facet * 0.45 + glass * 0.15 - vein * 0.2;
		rough_delta = -facet * 0.18;
	} else if (kind == 13) {
		// Hide, scales and carapace.
		vec2 suv = uv * vec2(8.0, 9.0);
		suv.x += 0.5 * mod(floor(suv.y), 2.0);
		vec2 f = fract(suv);
		float scale = 1.0 - smoothstep(0.35, 0.5, length(f - vec2(0.5)));
		float cell = hash21(floor(suv) + seed);
		float grain = fbm2(uv * 11.0 + seed);
		tint = mix(vec3(0.84), vec3(1.12), cell * 0.5 + grain * 0.5);
		tint *= 1.0 - scale * 0.10;
		height = 0.35 + scale * 0.4 + grain * 0.2;
		rough_delta = -scale * 0.1;
	} else if (kind == 15) {
		// Hay, straw and thatch bundles.
		float straw = fbm2(vec2(uv.x * 34.0 + sin(uv.y * 9.0), uv.y * 4.0) + seed);
		float band = 0.88 + 0.18 * sin(uv.y * 42.0 + straw * 9.0);
		tint = mix(vec3(0.84, 0.78, 0.62), vec3(1.13, 1.08, 0.82), straw) * band;
		height = 0.35 + straw * 0.5;
		rough_delta = (0.5 - straw) * 0.1;
	} else if (kind == 16) {
		// Water and ice: slow ripples and caustic glints.
		float ripple = fbm2(uv * 2.6 + vec2(seed, TIME * 0.06));
		float ripple2 = fbm2(uv * 5.0 - vec2(TIME * 0.04, seed));
		float glint = smoothstep(0.72, 0.9, ripple * ripple2 * 2.0);
		tint = mix(vec3(0.82, 0.9, 0.98), vec3(1.12, 1.18, 1.2), ripple);
		tint += vec3(0.25, 0.3, 0.32) * glint;
		height = 0.5 + ripple * 0.3;
		rough_delta = -0.35 - ripple * 0.1;
	} else if (kind == 17) {
		// Runed capstone: carved bands and faint glowing sigils.
		float band = smoothstep(0.42, 0.5, abs(fract(uv.y * 5.0 + seed) - 0.5));
		float glyph = step(0.72, hash21(floor(uv * vec2(9.0, 5.0)) + seed));
		float carve = band * glyph;
		float noise = fbm2(uv * 7.0 + seed);
		tint = vec3(0.82 + noise * 0.28) * (1.0 - carve * 0.28);
		height = 0.5 + noise * 0.2 - carve * 0.3;
		rough_delta = carve * 0.15;
	} else {
		// Plain: a barely-there grain so no surface is perfectly flat.
		float grain = fbm2(uv * 9.0 + seed);
		tint = vec3(0.95 + grain * 0.1);
		height = 0.5 + grain * 0.12;
	}
	return vec4(tint, height);
}

float pattern3(vec3 p, vec3 w, int kind, out vec3 tint, out float rough_delta, out float junction) {
	float rd_x = 0.0;
	float rd_y = 0.0;
	float rd_z = 0.0;
	vec4 px = pattern2(p.zy, kind, 3.1, rd_x);
	vec4 py = pattern2(p.xz, kind, 11.7, rd_y);
	vec4 pz = pattern2(p.xy, kind, 27.3, rd_z);
	vec4 blended = px * w.x + py * w.y + pz * w.z;
	tint = blended.rgb;
	rough_delta = rd_x * w.x + rd_y * w.y + rd_z * w.z;
	// Height field is carried in alpha; recompute after blending.
	return px.a * w.x + py.a * w.y + pz.a * w.z;
}

void vertex() {
	v_local = VERTEX;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal_l = NORMAL;
	v_normal_w = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_color = COLOR.rgb;
	// Foliage crowns and hay bundles breathe gently in the wind.
	if (surface_kind == 9 || surface_kind == 15) {
		float sway = sin(TIME * 1.6 + v_world.x * 0.37 + v_world.z * 0.29) * 0.045
			+ sin(TIME * 2.7 + v_world.z * 0.61 + v_world.x * 0.2) * 0.018;
		VERTEX.x += sway;
		VERTEX.z += sway * 0.55;
	}
}

void fragment() {
	vec3 p = (local_space ? v_local : v_world) * max(pattern_scale, 0.05) + vec3(noise_offset);
	vec3 n = normalize(local_space ? v_normal_l : v_normal_w);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= max(w.x + w.y + w.z, 0.0001);

	vec3 base = albedo_color;
	if (use_vertex_color) {
		base *= v_color;
	}

	vec3 tint = vec3(1.0);
	float rough_delta = 0.0;
	float junction = 0.0;
	float height = 0.5;
	float proc_height = 0.5;
	if (surface_kind > 0) {
		proc_height = pattern3(p, w, surface_kind, tint, rough_delta, junction);
		tint = mix(vec3(1.0), tint, clamp(detail_strength, 0.0, 2.0) * 0.68);
	}

	// Triplanar authored texture, drifting slowly on water/ice surfaces.
	vec3 tex_p = p;
	if (surface_kind == 16) {
		tex_p.xz += vec2(TIME * 0.05, TIME * 0.03);
		tex_p.xy += vec2(TIME * 0.02, -TIME * 0.03);
	}
	float ts = max(tex_scale, 0.01) * 0.55;
	vec3 tc_x = texture(detail_tex, tex_p.zy * ts).rgb;
	vec3 tc_y = texture(detail_tex, tex_p.xz * ts).rgb;
	vec3 tc_z = texture(detail_tex, tex_p.xy * ts).rgb;
	vec3 tex_col = tc_x * w.x + tc_y * w.y + tc_z * w.z;
	float tex_lum = dot(tex_col, vec3(0.3333));
	float ts_w = clamp(tex_strength, 0.0, 2.0) * (surface_kind > 0 ? 0.85 : 0.45);
	// Centre the texture around mid-grey so it modulates rather than darkens.
	tint *= mix(vec3(1.0), tex_col * 1.52, ts_w);
	height = mix(proc_height, clamp(tex_lum * 1.55, 0.0, 1.0), 0.44 * clamp(ts_w, 0.0, 1.0));

	vec3 col = base * tint;
	// Broad weathering variation across large surfaces.
	float macro = fbm2(v_world.xz * 0.37 + vec2(v_world.y * 0.21) + vec2(noise_offset));
	col *= 0.88 + 0.24 * macro;
	// Mossy / weathered rim in crevices when detail is strong.
	float low = 1.0 - smoothstep(0.28, 0.52, height);
	col *= 1.0 - low * 0.12 * clamp(detail_strength, 0.0, 1.0);
	// Wet surfaces darken and gloss up.
	col *= 1.0 - wetness * 0.18;

	float rough = clamp(roughness + rough_delta * clamp(detail_strength, 0.0, 1.5) - wetness * 0.35, 0.04, 1.0);

	// Cheap screen-space bump from the height field keeps patterns tactile.
	if (surface_kind > 0 && bump_strength > 0.001) {
		float hx = dFdx(height);
		float hy = dFdy(height);
		NORMAL = normalize(NORMAL + vec3(-hx, -hy, 0.0) * bump_strength * 2.4);
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metallic;
	SPECULAR = specular;
	// Glow surfaces keep a trace of their procedural grain so caps, embers and
	// rune seams read as carved / veined material instead of flat colour discs.
	vec3 glow_grain = tint * (0.7 + 0.3 * smoothstep(0.2, 0.8, height));
	EMISSION = emission_color * emission_energy * glow_grain + flash_color * flash_amount;
	RIM = rim_amount;
	RIM_TINT = rim_tint;
	AO = mix(1.0, 0.72 + height * 0.28, clamp(detail_strength, 0.0, 1.0));
}
