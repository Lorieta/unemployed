shader_type spatial;

// Inverted-hull outline used as a `next_pass` on character and boss
// materials. Back faces are expanded outward along their view-space normal,
// which keeps the ink line an even thickness regardless of mesh scale, then
// drawn flat so it reads as a crisp anime contour rather than a shaded shell.
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;

uniform vec4 outline_color : source_color = vec4(0.035, 0.025, 0.055, 1.0);
// Thickness as a fraction of the viewport height; ~2-4 px at 1080p.
uniform float outline_width : hint_range(0.0, 0.02) = 0.0045;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 normal_view = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	clip.xy += normal_view.xy * outline_width * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
