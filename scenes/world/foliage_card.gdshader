shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// Alpha-cut foliage card: grass tufts, wheat stalks, wildflowers and ferns.
// Cards are built as crossed quads with up-facing normals so they blend into
// the terrain light, sway in the regional wind and never go flat-black when
// seen from behind.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float alpha_cutoff = 0.42;
uniform float wind_strength = 0.09;
uniform float wind_speed = 1.35;
uniform float brightness = 1.05;
uniform float roughness = 0.9;
uniform float specular = 0.26;
uniform float backlight = 0.16;

varying vec3 v_world;
varying float v_top;

void vertex() {
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float phase = w.x * 0.27 + w.z * 0.21;
	float gust = sin(TIME * wind_speed + phase) * 0.62 + sin(TIME * wind_speed * 2.37 + phase * 1.7) * 0.38;
	float weight = 1.0 - UV.y;
	VERTEX.x += gust * wind_strength * weight;
	VERTEX.z += cos(TIME * wind_speed * 0.83 + phase * 1.3) * wind_strength * 0.42 * weight;
	v_world = w.xyz;
	v_top = weight;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (tex.a < alpha_cutoff) {
		discard;
	}
	vec3 col = tex.rgb * tint.rgb * brightness;
	// Root shadowing so tufts sit in the ground instead of floating.
	col *= mix(0.66, 1.05, smoothstep(0.0, 0.55, v_top));
	// Per-cluster brightness variation breaks up repetition.
	float cluster = fract(sin(dot(floor(v_world.xz * 0.8), vec2(12.9898, 78.233))) * 43758.5453);
	col *= 0.88 + 0.24 * cluster;
	// World-up normal gives soft, even grass lighting from every angle.
	vec3 up_view = normalize(transpose(mat3(INV_VIEW_MATRIX)) * vec3(0.0, 1.0, 0.0));
	NORMAL = normalize(up_view + normalize(NORMAL) * 0.18);
	ALBEDO = col;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	METALLIC = 0.0;
	BACKLIGHT = tint.rgb * backlight * (0.5 + 0.5 * v_top);
	AO = mix(0.62, 1.0, smoothstep(0.0, 0.5, v_top));
}
