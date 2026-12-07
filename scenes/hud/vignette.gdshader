shader_type canvas_item;

// A whisper of shadow at the screen edges. Keeps the hand-framed HUD from
// feeling pasted on top of the world. `damage_flash` blooms a red rim when a
// blow lands, then the HUD tweens it back to zero.

uniform float damage_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float distance_from_center = length(uv * vec2(1.0, 1.14));
	float edge = smoothstep(0.62, 1.32, distance_from_center);
	float alpha = edge * 0.34;

	// The hurt wash sits a little closer to the centre than the idle vignette
	// so a heavy hit reads immediately even on a bright screen.
	vec3 shade = vec3(0.018, 0.014, 0.009);
	vec3 hurt = vec3(0.46, 0.035, 0.025);
	float hurt_edge = smoothstep(0.18, 0.95, distance_from_center);
	float hurt_alpha = damage_flash * hurt_edge * 0.62;

	vec3 color = mix(shade, hurt, clamp(damage_flash * hurt_edge * 1.6, 0.0, 1.0));
	COLOR = vec4(color, max(alpha, hurt_alpha));
}
