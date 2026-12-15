// Realistic terrain: photo-scanned grass, forest floor, mossy rock and sand
// textures (from Poly Haven, CC0), blended by height and slope.
// Large-scale color variation hides texture repetition.
shader_type spatial;

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_rough : hint_roughness_gray, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

uniform float grass_scale = 0.22;
uniform float dirt_scale = 0.25;
uniform float rock_scale = 0.12;
uniform float sand_scale = 0.3;
uniform vec4 grass_tint : source_color = vec4(0.92, 0.95, 0.85, 1.0);
uniform float water_level = 0.0;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Rock is projected from three sides so steep cliffs don't look stretched.
vec3 tri_weights(vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	return w / (w.x + w.y + w.z);
}

#define TRIPLANAR(tex, p, w, scale) (texture(tex, p.zy * scale) * w.x + texture(tex, p.xz * scale) * w.y + texture(tex, p.xy * scale) * w.z)

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = world_pos.xz;
	float n = value_noise(uv * 0.03) * 0.6 + value_noise(uv * 0.11) * 0.4;
	float slope = 1.0 - world_normal.y;

	// Two scales of the grass texture mixed together to hide tiling.
	vec3 g = mix(texture(grass_albedo, uv * grass_scale).rgb, texture(grass_albedo, uv * grass_scale * 0.31).rgb, 0.35);
	g *= grass_tint.rgb;
	vec3 gn = texture(grass_normal, uv * grass_scale).rgb;
	float gr = texture(grass_rough, uv * grass_scale).r;

	vec3 d = texture(dirt_albedo, uv * dirt_scale).rgb;
	vec3 dn = texture(dirt_normal, uv * dirt_scale).rgb;
	vec3 tw = tri_weights(world_normal);
	vec3 r = TRIPLANAR(rock_albedo, world_pos, tw, rock_scale).rgb;
	vec3 rn = TRIPLANAR(rock_normal, world_pos, tw, rock_scale).rgb;
	vec3 s = texture(sand_albedo, uv * sand_scale).rgb;
	vec3 sn = texture(sand_normal, uv * sand_scale).rgb;

	// Patches of bare forest floor in the grass
	float dirt_mask = smoothstep(0.55, 0.7, n);
	vec3 col = mix(g, d, dirt_mask);
	vec3 nrm = mix(gn, dn, dirt_mask);
	float rough = mix(gr, 0.95, dirt_mask);
	// Sand by the water
	float beach = 1.0 - smoothstep(water_level + 0.5, water_level + 1.6, world_pos.y + n * 0.8);
	col = mix(col, s, beach);
	nrm = mix(nrm, sn, beach);
	rough = mix(rough, 0.9, beach);
	// Rock on steep slopes and high up
	float rock_mask = smoothstep(0.24, 0.4, slope + n * 0.08);
	rock_mask = max(rock_mask, smoothstep(34.0, 40.0, world_pos.y + n * 6.0));
	col = mix(col, r, rock_mask);
	nrm = mix(nrm, rn, rock_mask);
	rough = mix(rough, 0.85, rock_mask);

	// Dying, dried-out grass in places, and burn scars from old battles.
	float dry = smoothstep(0.4, 0.75, value_noise(uv * 0.02 + 7.0));
	col = mix(col, col * vec3(1.25, 1.05, 0.6), dry * (1.0 - rock_mask) * (1.0 - beach) * 0.8);
	float burn = smoothstep(0.72, 0.8, value_noise(uv * 0.035 + 31.0)) * (1.0 - beach);
	col = mix(col, col * 0.22 + vec3(0.02, 0.018, 0.015), burn);
	rough = mix(rough, 1.0, burn);

	// Gentle large-scale variation in brightness and hue
	col *= mix(vec3(0.82, 0.86, 0.80), vec3(1.08, 1.04, 0.96), value_noise(uv * 0.012));

	ALBEDO = col;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}
