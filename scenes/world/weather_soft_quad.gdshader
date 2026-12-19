shader_type spatial;

// Soft procedural sprite for weather effects: radial haze for mist banks and
// an expanding ripple ring for rain splashes. Keeps the weather layer entirely
// texture-free while avoiding hard-edged quads.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float ring_mode = 0.0;

void fragment() {
	float d = length(UV - vec2(0.5, 0.5)) * 2.0;
	float soft = 1.0 - smoothstep(0.08, 1.0, d);
	float ring = smoothstep(0.34, 0.0, abs(d - 0.62)) * (1.0 - smoothstep(0.86, 1.0, d));
	ALBEDO = tint.rgb;
	ALPHA = mix(soft * soft, ring, ring_mode) * tint.a;
}
