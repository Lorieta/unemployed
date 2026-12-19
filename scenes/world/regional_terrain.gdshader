shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Textured regional heightfield: a per-realm tiled ground albedo texture with
// macro colour variation, blended into a tiled rock texture on steep slopes
// and ridges, plus a subtle earth path tint and luminance bump for relief.

uniform sampler2D ground_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 grass_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 earth_color : source_color = vec4(0.35, 0.27, 0.18, 1.0);
uniform vec4 stone_color : source_color = vec4(0.43, 0.43, 0.40, 1.0);
uniform float detail_scale = 0.11;
uniform float rock_amount = 0.65;
uniform float earth_amount = 0.22;
uniform float roughness = 0.94;
uniform float brightness = 1.0;
uniform float bump_strength = 0.22;
uniform float glow_boost = 0.0;

varying vec3 world_position;
varying vec3 world_normal;

float hash31(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash31(i);
	float b = hash31(i + vec3(1.0, 0.0, 0.0));
	float c = hash31(i + vec3(0.0, 1.0, 0.0));
	float d = hash31(i + vec3(1.0, 1.0, 0.0));
	float e = hash31(i + vec3(0.0, 0.0, 1.0));
	float g = hash31(i + vec3(1.0, 0.0, 1.0));
	float h = hash31(i + vec3(0.0, 1.0, 1.0));
	float j = hash31(i + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(a, b, f.x), mix(c, d, f.x), f.y), mix(mix(e, g, f.x), mix(h, j, f.x), f.y), f.z);
}

void vertex() {
	vec4 world = MODEL_MATRIX * vec4(VERTEX, 1.0);
	world_position = world.xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 uv = world_position.xz * detail_scale;
	float broad = noise3(world_position * detail_scale * 0.40);
	float fine = noise3(world_position * detail_scale * 3.1);

	// Ground albedo: close tiling plus a large-scale rotated copy for macro
	// patchiness (sun-bleached rises, darker hollows, flower drifts).
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	vec3 g_near = texture(ground_tex, uv).rgb;
	vec3 g_mid = texture(ground_tex, uv * 0.29 + vec2(0.17, 0.43)).rgb;
	vec3 g_far = texture(ground_tex, rot * uv * 0.085 + vec2(0.61, 0.22)).rgb;
	vec3 g = g_near * 0.56 + g_mid * 0.28 + g_far * 0.16;
	// Gentle patch variation without destroying the authored biome colours.
	g *= 0.86 + 0.28 * broad + 0.10 * fine;

	// Earth blending on low rolling patches (worn soil / sand drifts).
	float earth_mask = smoothstep(0.42, 0.78, fine * 0.55 + broad * 0.45) * earth_amount;
	if (earth_mask > 0.001) {
		vec3 e_tex = texture(rock_tex, uv * 1.9 + vec2(0.3, 0.7)).rgb;
		vec3 e_col = mix(g, e_tex * earth_color.rgb * 1.75, 0.72);
		g = mix(g, e_col, earth_mask);
	}

	// Rock on steep faces and stony ridges.
	float steep = 1.0 - clamp(world_normal.y, 0.0, 1.0);
	float stone_mask = smoothstep(0.55, 0.86, broad * 0.72 + fine * 0.18 + steep * 4.2);
	stone_mask = clamp(stone_mask * rock_amount, 0.0, 1.0);
	vec2 ruv = vec2(uv.x * 1.35 + world_position.y * 0.11, uv.y * 1.35 - world_position.y * 0.09);
	vec3 r_tex = texture(rock_tex, ruv).rgb;
	vec3 r_mid = texture(rock_tex, ruv * 0.4 + vec2(0.5, 0.1)).rgb;
	vec3 rock_col = (r_tex * 0.65 + r_mid * 0.35) * stone_color.rgb * 1.85;
	vec3 col = mix(g * grass_color.rgb, rock_col, stone_mask);

	// Luminance bump from the near ground texture for grazing light relief.
	vec3 tx = dFdx(g_near);
	vec3 ty = dFdy(g_near);
	if (bump_strength > 0.001) {
		float lum_x = (tx.r + tx.g + tx.b) * 0.333;
		float lum_y = (ty.r + ty.g + ty.b) * 0.333;
		NORMAL = normalize(NORMAL + vec3(-lum_x, -lum_y, 0.0) * bump_strength * 14.0);
	}

	// Dry-brush variation so large fields never band.
	col *= 0.94 + 0.12 * noise3(world_position * detail_scale * 0.9);
	ALBEDO = col * brightness;
	ROUGHNESS = mix(roughness, 0.82, stone_mask);
	METALLIC = 0.0;
	SPECULAR = 0.32;
	// Faint hot veining in ember / void realms.
	if (glow_boost > 0.001) {
		float veins = smoothstep(0.55, 0.74, g_near.r - max(g_near.g, g_near.b) + 0.22) * glow_boost;
		EMISSION = g_near * veins * 0.8;
	}
}
