shader_type sky;

// Per-realm living sky: vertical gradient, sun disc and halo, tinted cloud
// decks (two parallax layers), stars, a cratered moon and aurora curtains.
// Every colour and strength is driven from the regional palette so each of
// the twelve realms owns a recognisable time of day and mood.

uniform vec3 sky_top : source_color = vec3(0.16, 0.38, 0.74);
uniform vec3 sky_horizon : source_color = vec3(0.78, 0.84, 0.80);
uniform vec3 ground_color : source_color = vec3(0.18, 0.22, 0.18);
uniform vec3 horizon_glow : source_color = vec3(1.0, 0.82, 0.6);

uniform vec3 sun_dir = vec3(0.2, 0.16, -0.96);
uniform vec3 sun_color : source_color = vec3(1.0, 0.9, 0.7);
uniform float sun_size = 0.036;
uniform float sun_glow = 0.85;
uniform float sun_disc = 1.0;

uniform vec3 moon_dir = vec3(-0.36, 0.36, -0.86);
uniform vec3 moon_color : source_color = vec3(0.82, 0.88, 1.0);
uniform float moon_size = 0.052;
uniform float moon_strength = 0.0;
uniform sampler2D moon_tex : source_color, filter_linear_mipmap, repeat_disable;

uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 cloud_color : source_color = vec3(0.98, 0.97, 0.95);
uniform vec3 cloud_shadow : source_color = vec3(0.56, 0.62, 0.72);
uniform float cloud_cover = 0.45;
uniform float cloud_scale = 0.16;
uniform float cloud_speed = 1.0;

uniform sampler2D stars_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float star_strength = 0.0;

uniform vec3 aurora_color : source_color = vec3(0.3, 0.95, 0.7);
uniform float aurora_strength = 0.0;

vec3 sky_gradient(float up, vec3 horizon, vec3 top) {
	// Fast transition through the horizon band then a deep, saturated zenith.
	float t = pow(clamp(up, 0.0, 1.0), 0.34);
	return mix(horizon, top, t);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = dir.y;
	vec3 sun_d = normalize(sun_dir);
	float sd = max(dot(dir, sun_d), 0.0);

	// Base gradient with a warm horizon lift and a broad sun-warmed halo.
	vec3 col = sky_gradient(up, sky_horizon, sky_top);
	float band = pow(1.0 - clamp(abs(up), 0.0, 1.0), 5.0);
	col = mix(col, col + horizon_glow * 0.55, band * 0.85);
	col += horizon_glow * band * 0.16 * (0.35 + 0.65 * sd);
	float halo_wide = pow(sd, 5.0);
	col += sun_color * halo_wide * 0.22 * sun_glow * smoothstep(-0.18, 0.10, up);

	// Star field and aurora (only above the horizon).
	float cloud_mask = 0.0;
	if (up > -0.02) {
		if (star_strength > 0.001) {
			vec2 suv = vec2(atan(dir.x, dir.z) / 6.2831853 + 0.5, asin(clamp(dir.y, -1.0, 1.0)) / 1.5707963);
			vec2 suv2 = vec2(atan(dir.z, dir.x) / 6.2831853 + 0.5, asin(clamp(dir.y, -1.0, 1.0)) / 1.5707963);
			vec3 s1 = texture(stars_tex, suv * vec2(2.0, 1.0)).rgb;
			vec3 s2 = texture(stars_tex, suv2 * vec2(3.0, 1.6) + vec2(0.31, 0.17)).rgb;
			float fade = smoothstep(0.0, 0.18, up);
			float twinkle = 0.82 + 0.18 * sin(TIME * 2.3 + suv.x * 90.0);
			col += (s1 + s2 * 0.55) * star_strength * fade * twinkle * 1.7;
		}
		if (aurora_strength > 0.001) {
			// Curtain of light across the northern sky (-Z).
			float north = smoothstep(0.02, 0.55, -dir.z) * smoothstep(-0.01, 0.20, up);
			float band_n = texture(cloud_tex, vec2(dir.x * 0.9 + TIME * 0.004, dir.y * 0.45 + TIME * 0.002)).r;
			float ribbon = sin(dir.x * 8.5 + band_n * 5.5 + TIME * 0.18) * 0.5 + 0.5;
			ribbon = pow(ribbon, 2.4);
			float rays = texture(cloud_tex, vec2(dir.x * 4.0 + band_n, dir.y * 0.6 - TIME * 0.01)).r;
			float curtain = ribbon * (0.45 + 0.85 * rays) * smoothstep(0.66, 0.14, up);
			col += aurora_color * north * curtain * aurora_strength * 1.15;
		}

		// Two parallax cloud layers on a virtual dome plane.
		float yy = max(up, 0.01) + 0.22;
		vec2 cuv = dir.xz / yy * cloud_scale;
		float c1 = texture(cloud_tex, cuv + vec2(TIME * 0.0035 * cloud_speed, 0.0)).r;
		float c2 = texture(cloud_tex, cuv * 2.15 - vec2(TIME * 0.006 * cloud_speed, 0.04) + vec2(0.37, 0.61)).r;
		// Remap the fractal mask onto its actual 0..0.85 range so it holds open
		// blue gaps instead of collapsing into a solid deck.
		float raw = c1 * 0.70 + c2 * 0.30;
		float d = clamp((raw - 0.18) / 0.42, 0.0, 1.0);
		float cover_edge = clamp(1.0 - cloud_cover * 1.22, 0.0, 0.92);
		cloud_mask = smoothstep(cover_edge, cover_edge + 0.28, d);
		// Fade the deck only in the last breath above the horizon.
		cloud_mask *= smoothstep(0.0, 0.025, up);
		// Pseudo-volume lighting: thick cores are bright on top, thin edges pick up
		// sun warmth, and undersides keep the cool shadow tint.
		float density = smoothstep(cover_edge, min(1.0, cover_edge + 0.52), d);
		float sun_warm = pow(sd, 3.0) * 0.55 + pow(sd, 24.0) * 0.35;
		float lit = clamp(0.18 + 0.78 * density + 0.24 * up + sun_warm, 0.0, 1.0);
		vec3 cloud_col = mix(cloud_shadow, cloud_color, lit);
		cloud_col += sun_color * pow(sd, 8.0) * 0.55 * sun_glow;
		// Crisp bright rims where the cloud thins out.
		float rim = smoothstep(cover_edge, cover_edge + 0.08, d) * (1.0 - smoothstep(cover_edge + 0.08, cover_edge + 0.34, d));
		cloud_col += cloud_color * rim * 0.24;
		// Thick cores read darker underneath so billows have body.
		cloud_col *= mix(1.05, 0.74, density * (1.0 - 0.45 * up));
		col = mix(col, cloud_col, cloud_mask * 0.95);
	}

	// Sun disc and tight halo.
	float ang = acos(clamp(dot(dir, sun_d), -1.0, 1.0));
	float disc = smoothstep(sun_size, sun_size * 0.72, ang) * sun_disc;
	float halo = pow(sd, 48.0) * 0.45 + pow(sd, 320.0) * 1.1;
	col += sun_color * (halo * sun_glow + disc * sun_glow * 4.5);

	// Moon with crater texture and soft glow.
	if (moon_strength > 0.001) {
		vec3 md = normalize(moon_dir);
		float mdot = dot(dir, md);
		if (mdot > 0.0) {
			float mang = acos(clamp(mdot, -1.0, 1.0));
			vec3 mr = normalize(cross(vec3(0.0, 1.0, 0.0), md) + vec3(0.0001, 0.0, 0.0));
			vec3 mu = cross(md, mr);
			vec2 muv = vec2(dot(dir, mr), dot(dir, mu)) / (moon_size * 1.25) * 0.5 + 0.5;
			float mdisc = smoothstep(moon_size, moon_size * 0.86, mang);
			vec4 mt = texture(moon_tex, muv);
			float visible = mix(1.0, 0.35, cloud_mask);
			col += mt.rgb * moon_color * mdisc * mt.a * moon_strength * 1.25 * visible;
			col += moon_color * (pow(max(mdot, 0.0), 140.0) * 0.35 + pow(max(mdot, 0.0), 18.0) * 0.08) * moon_strength * visible;
		}
	}

	// Below the horizon blend into distant ground tones.
	if (up < 0.0) {
		vec3 below = mix(sky_horizon * 0.86, ground_color, smoothstep(0.0, -0.28, up));
		col = mix(col, below, smoothstep(0.0, -0.03, up));
	}

	COLOR = col;
}
