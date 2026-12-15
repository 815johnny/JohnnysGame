// Painterly terrain: picks grass / sand / rock / snow colors from height and
// slope, with soft color patches and fine variation so the ground isn't flat.
shader_type spatial;

uniform vec4 grass_light : source_color = vec4(0.40, 0.52, 0.24, 1.0);
uniform vec4 grass_dark : source_color = vec4(0.27, 0.40, 0.19, 1.0);
uniform vec4 sand : source_color = vec4(0.72, 0.66, 0.52, 1.0);
uniform vec4 rock : source_color = vec4(0.50, 0.47, 0.44, 1.0);
uniform vec4 rock_dark : source_color = vec4(0.34, 0.32, 0.31, 1.0);
uniform vec4 snow : source_color = vec4(0.88, 0.89, 0.92, 1.0);
uniform float water_level = 0.0;
uniform float snow_height = 38.0;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n = value_noise(world_pos.xz * 0.04) * 0.7 + value_noise(world_pos.xz * 0.15) * 0.3;
	float slope = 1.0 - world_normal.y;
	vec3 col = mix(grass_dark.rgb, grass_light.rgb, smoothstep(0.3, 0.7, n));
	float beach = 1.0 - smoothstep(water_level + 0.6, water_level + 1.3, world_pos.y + n * 0.6);
	col = mix(col, sand.rgb, beach);
	vec3 r = mix(rock_dark.rgb, rock.rgb, smoothstep(0.3, 0.7, value_noise(world_pos.xz * 0.3 + world_pos.y * 0.2)));
	col = mix(col, r, smoothstep(0.27, 0.36, slope + n * 0.06));
	float snow_mask = smoothstep(snow_height - 0.5, snow_height + 0.5, world_pos.y + n * 6.0) * (1.0 - smoothstep(0.5, 0.55, slope));
	col = mix(col, snow.rgb, snow_mask);
	col *= 0.9 + 0.2 * value_noise(world_pos.xz * 1.7); // fine variation
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(-0.15, 0.5, ndl);
	float shadow = smoothstep(0.05, 0.9, ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR * lit * shadow / PI;
}
