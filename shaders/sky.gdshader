// Painterly sky: color gradient, a soft sun and drifting toon clouds.
shader_type sky;

uniform vec4 top_color : source_color = vec4(0.25, 0.52, 0.90, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.72, 0.88, 0.98, 1.0);
uniform vec4 ground_color : source_color = vec4(0.55, 0.70, 0.80, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.95, 0.80, 1.0);
uniform vec4 cloud_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 cloud_shadow : source_color = vec4(0.78, 0.84, 0.95, 1.0);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.5;
uniform float cloud_speed = 0.006;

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
	vec3 col = mix(horizon_color.rgb, top_color.rgb, smoothstep(0.0, 0.6, y));
	col = mix(col, ground_color.rgb, smoothstep(0.0, -0.15, y));

	if (!AT_CUBEMAP_PASS) {
		float d = dot(dir, LIGHT0_DIRECTION);
		col += sun_color.rgb * 0.25 * pow(max(d, 0.0), 32.0);
		col = mix(col, sun_color.rgb * 1.6, smoothstep(0.9993, 0.9995, d));
	}

	if (y > 0.0) {
		vec2 uv = dir.xz / (y + 0.15) * 0.6 + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.3);
		float n = fbm(uv);
		float threshold = 1.0 - cloud_cover;
		float cloud = smoothstep(threshold, threshold + 0.02, n);
		float shade = smoothstep(threshold + 0.06, threshold + 0.08, fbm(uv + vec2(0.04, 0.03)));
		vec3 c = mix(cloud_shadow.rgb, cloud_color.rgb, shade);
		col = mix(col, c, cloud * smoothstep(0.0, 0.12, y));
	}
	COLOR = col;
}
