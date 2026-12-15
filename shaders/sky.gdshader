// Painterly alien sky at golden hour: color gradient, a soft sun, a huge ringed planet,
// a small moon and drifting toon clouds.
shader_type sky;

uniform vec4 top_color : source_color = vec4(0.30, 0.44, 0.64, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.88, 0.80, 0.68, 1.0);
uniform vec4 ground_color : source_color = vec4(0.52, 0.50, 0.48, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.86, 0.62, 1.0);
uniform vec4 cloud_color : source_color = vec4(1.0, 0.92, 0.80, 1.0);
uniform vec4 cloud_shadow : source_color = vec4(0.55, 0.56, 0.64, 1.0);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.48;
uniform float cloud_speed = 0.006;
uniform vec3 planet_dir = vec3(-0.55, 0.30, -0.78);
uniform float planet_size = 0.17;
uniform vec4 planet_color : source_color = vec4(0.96, 0.80, 0.68, 1.0);
uniform vec4 planet_band : source_color = vec4(0.88, 0.62, 0.55, 1.0);
uniform vec4 ring_color : source_color = vec4(0.98, 0.92, 0.85, 1.0);
uniform vec3 moon_dir = vec3(0.70, 0.42, -0.58);
uniform float moon_size = 0.045;
uniform vec4 moon_color : source_color = vec4(0.88, 0.86, 0.98, 1.0);

// Draws a toon planet (with optional ring) onto the sky color.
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

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = EYEDIR;
	float y = dir.y;
	vec3 col = mix(horizon_color.rgb, top_color.rgb, smoothstep(-0.02, 0.55, y));
	col = mix(col, ground_color.rgb, smoothstep(0.0, -0.15, y));

	if (!AT_CUBEMAP_PASS) {
		float d = dot(dir, LIGHT0_DIRECTION);
		col += sun_color.rgb * 0.35 * pow(max(d, 0.0), 12.0);
		col += sun_color.rgb * 0.5 * pow(max(d, 0.0), 300.0);
		col = mix(col, sun_color.rgb * 1.6, smoothstep(0.9993, 0.9995, d));
	}

	col = draw_planet(col, dir, planet_dir, planet_size, planet_color.rgb, planet_band.rgb, 1.0, 0.5);
	col = draw_planet(col, dir, moon_dir, moon_size, moon_color.rgb, moon_color.rgb * 0.9, 0.0, 0.6);

	if (y > 0.0) {
		vec2 uv = dir.xz / (y + 0.15) * 0.6 + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.3);
		float n = fbm(uv);
		float threshold = 1.0 - cloud_cover;
		float cloud = smoothstep(threshold - 0.05, threshold + 0.15, n);
		float shade = smoothstep(threshold, threshold + 0.25, fbm(uv + LIGHT0_DIRECTION.xz * 0.06));
		vec3 c = mix(cloud_shadow.rgb, cloud_color.rgb, shade);
		c = mix(c, sun_color.rgb * 1.2, 0.35 * pow(max(dot(dir, LIGHT0_DIRECTION), 0.0), 6.0));
		col = mix(col, c, cloud * smoothstep(0.0, 0.12, y));
	}
	COLOR = col;
}
