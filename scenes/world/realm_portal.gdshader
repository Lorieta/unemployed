shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// Procedural waygate membrane: a swirling disc of light that lives in the
// portal arch. Everything is generated from UVs and TIME so the project stays
// texture-free. One ShaderMaterial per realm, tinted by `accent`.

uniform vec4 accent : source_color = vec4(0.45, 0.82, 1.0, 1.0);
uniform vec4 accent_bright : source_color = vec4(0.92, 0.98, 1.0, 1.0);
uniform float intensity = 1.0;
uniform float spin_speed = 0.7;
uniform float twist = 2.8;
uniform float seed = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.55;
	for (int i = 0; i < 4; i++) {
		v += amp * vnoise(p);
		p = p * 2.03 + vec2(17.3, 9.1);
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float a = atan(p.y, p.x);
	float t = TIME * spin_speed + seed * 5.0;
	// Spiral coordinates: angle winds tighter toward the rim so the membrane
	// reads as a slow whirlpool rather than a flat disc of noise.
	float spiral = twist * (1.0 - r);
	vec2 sp = vec2((a + t) * 0.6366 + spiral, r * 2.5 - t * 0.45);
	float n = fbm(sp * 1.9 + vec2(seed * 3.1, seed * 1.7));
	float bands = 0.5 + 0.5 * sin((a + t) * 3.0 + spiral * 2.4 + n * 5.4 - r * 5.5);
	float veins = smoothstep(0.48, 0.84, n) * 0.72 + smoothstep(0.74, 0.97, bands) * 0.5;
	float core = smoothstep(0.95, 0.04, r);
	float rim = smoothstep(0.60, 0.90, r) * (1.0 - smoothstep(0.93, 1.0, r));
	float edge = 1.0 - smoothstep(0.90, 1.0, r);

	// Drifting star specks that twinkle in and out over time.
	vec2 cell = floor(p * 10.0 + vec2(seed * 7.0, seed * 3.0));
	float twinkle = floor(t * 0.8 + hash21(cell) * 5.0);
	float star = step(0.955, hash21(cell + twinkle));

	float pulse = 0.92 + 0.08 * sin(TIME * 2.3 + seed * 9.0);
	vec3 col = mix(accent.rgb, accent_bright.rgb, clamp(core * 0.55 + veins * 0.42, 0.0, 1.0));
	col += accent_bright.rgb * star * 1.1;
	col += accent.rgb * rim * 1.35;
	float alpha = edge * (0.22 + 0.32 * core + 0.36 * veins + 0.30 * rim);
	alpha = clamp(alpha + star * 0.55 * edge, 0.0, 1.0);

	ALBEDO = col * intensity * pulse * (0.85 + 0.55 * core);
	ALPHA = alpha;
}
