// Realistic (PBR) material used by the placeholder shapes: characters,
// droids, the ship and props. Optionally wraps a photo texture around the
// shape (projected from three sides), plus hit flashes and glowing parts.
shader_type spatial;

uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.8;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.5;
uniform bool use_texture = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_roughness_gray, filter_linear_mipmap, repeat_enable;
uniform float tex_scale = 1.0;
// Soft "sheen" for cloth and skin
uniform float sheen : hint_range(0.0, 1.0) = 0.0;
// Glow used for hit flashes and attack telegraphs (0 = off).
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 glow_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);

varying vec3 obj_pos;
varying vec3 obj_normal;

void vertex() {
	obj_pos = VERTEX;
	obj_normal = NORMAL;
}

vec3 tri_weights(vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	return w / (w.x + w.y + w.z);
}

// Each texture is projected from three sides (no UVs needed on the shapes).
#define TRIPLANAR(tex, p, w) (texture(tex, p.zy * tex_scale) * w.x + texture(tex, p.xz * tex_scale) * w.y + texture(tex, p.xy * tex_scale) * w.z)

void fragment() {
	vec3 col = albedo.rgb * COLOR.rgb;
	float rough = roughness;
	if (use_texture) {
		vec3 w = tri_weights(obj_normal);
		col *= TRIPLANAR(albedo_tex, obj_pos, w).rgb * 1.6;
		NORMAL_MAP = TRIPLANAR(normal_tex, obj_pos, w).rgb;
		rough = clamp(roughness * TRIPLANAR(rough_tex, obj_pos, w).r * 1.4, 0.05, 1.0);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metallic;
	SPECULAR = specular_amount;
	RIM = sheen;
	RIM_TINT = 0.6;
	EMISSION = flash_color.rgb * flash * 2.0 + glow_color.rgb;
}
