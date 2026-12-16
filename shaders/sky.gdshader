// Realistic sky: a real photographed sky (Poly Haven HDRI, CC0) with a huge
// ringed planet and a small moon added on top, softened by atmospheric haze.
shader_type sky;

uniform sampler2D panorama : source_color, filter_linear;
uniform float sky_energy = 1.0;
uniform float sky_rotation = 0.0; // radians, to turn the photo
uniform vec4 haze_color : source_color = vec4(0.78, 0.64, 0.50, 1.0);
uniform float haze_amount : hint_range(0.0, 1.0) = 0.45; // dusty, smoky air near the horizon
uniform float sun_size = 0.9994;
uniform float sun2_size = 0.99975;
uniform vec3 planet_dir = vec3(-0.55, 0.30, -0.78);
uniform float planet_size = 0.17;
uniform vec4 planet_color : source_color = vec4(0.96, 0.80, 0.68, 1.0);
uniform vec4 planet_band : source_color = vec4(0.88, 0.62, 0.55, 1.0);
uniform vec4 ring_color : source_color = vec4(0.98, 0.92, 0.85, 1.0);
uniform vec3 moon_dir = vec3(0.70, 0.42, -0.58);
uniform float moon_size = 0.045;
uniform vec4 moon_color : source_color = vec4(0.88, 0.86, 0.98, 1.0);

// Draws a planet (with optional ring) onto the sky color.
vec3 draw_planet(vec3 col, vec3 dir, vec3 pdir, float psize, vec3 c1, vec3 c2, float ring_amt, float haze) {
	vec3 pd = normalize(pdir);
	if (dot(dir, pd) <= 0.0) {
		return col;
	}
	vec3 right = normalize(cross(pd, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(right, pd);
	vec2 p = vec2(dot(dir, right), dot(dir, up)) / psize;
	float r = length(p);
	// tilted ring
	float a = 0.35;
	vec2 rp = vec2(cos(a) * p.x - sin(a) * p.y, sin(a) * p.x + cos(a) * p.y);
	float re = length(vec2(rp.x, rp.y * 4.5));
	float ring = ring_amt * step(1.35, re) * step(re, 2.1) * (0.65 + 0.35 * step(0.0, sin(re * 26.0)));
	// back half of the ring sits behind the planet
	col = mix(col, ring_color.rgb, ring * step(0.0, rp.y) * (1.0 - step(r, 1.0)) * haze);
	if (r < 1.0) {
		vec3 n = vec3(p, sqrt(1.0 - r * r));
		float lit = smoothstep(-0.2, 0.3, dot(n, normalize(vec3(0.6, 0.35, 0.7))));
		float band = smoothstep(-0.4, 0.4, sin(p.y * 9.0 + sin(p.x * 3.0) * 0.6));
		vec3 pc = mix(c1, c2, band * 0.8);
		pc = mix(pc * vec3(0.62, 0.66, 0.85), pc, lit);
		col = mix(col, pc, haze);
	}
	// front half of the ring passes in front of the planet
	col = mix(col, ring_color.rgb, ring * step(rp.y, 0.0) * haze);
	return col;
}

void sky() {
	vec3 dir = EYEDIR;
	float ang = atan(dir.x, -dir.z) + sky_rotation;
	vec2 uv = vec2(fract(ang / TAU + 0.5), acos(clamp(dir.y, -1.0, 1.0)) / PI);
	vec3 col = texture(panorama, uv).rgb * sky_energy;
	// Dust and smoke: desaturate and tint the sky, strongest near the horizon.
	float lum = dot(col, vec3(0.3, 0.59, 0.11));
	float hz = haze_amount * (1.0 - smoothstep(0.0, 0.6, abs(dir.y)));
	col = mix(col, mix(vec3(lum), col, 0.6) * 0.85, haze_amount * 0.6);
	col = mix(col, haze_color.rgb * max(lum, 0.6), hz);
	if (!AT_CUBEMAP_PASS) {
		// Planets fade into the haze near the horizon.
		float haze = smoothstep(-0.02, 0.35, dir.y);
		vec3 bg = col;
		col = draw_planet(col, dir, planet_dir, planet_size, planet_color.rgb, planet_band.rgb, 1.0, 0.55 * haze);
		// The two suns
		if (LIGHT0_ENABLED) {
			float d0 = dot(dir, LIGHT0_DIRECTION);
			col += LIGHT0_COLOR * (0.25 * pow(max(d0, 0.0), 40.0) + 6.0 * smoothstep(sun_size, sun_size + 0.0002, d0));
		}
		if (LIGHT1_ENABLED) {
			float d1 = dot(dir, LIGHT1_DIRECTION);
			col += LIGHT1_COLOR * (0.35 * pow(max(d1, 0.0), 60.0) + 8.0 * smoothstep(sun2_size, sun2_size + 0.0001, d1));
		}
		col = draw_planet(col, dir, moon_dir, moon_size, moon_color.rgb, moon_color.rgb * 0.9, 0.0, 0.7 * haze);
		// Keep the planet as bright as the sky behind it so it reads as far away.
		col = mix(bg, col * max(dot(bg, vec3(0.33)), 0.3) * 1.4, step(0.0001, distance(col, bg)));
	}
	COLOR = col;
}
