// Stylized painterly shading for characters, props and trees.
// Soft "wrapped" light (no hard cartoon edge), a gentle highlight and a faint
// rim of light around the silhouette. Ambient light from the sky fills the
// shadow side, which keeps shadows soft and colorful instead of black.
shader_type spatial;

uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.8;
uniform float specular_strength : hint_range(0.0, 1.0) = 0.12;
// How far light wraps around into the shadow side (bigger = softer).
uniform float wrap : hint_range(0.0, 1.0) = 0.3;
uniform float softness : hint_range(0.01, 1.0) = 0.45;
uniform vec4 rim_color : source_color = vec4(1.0, 0.92, 0.80, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.08;
// Glow used for hit flashes and attack telegraphs (0 = off).
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 glow_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);

void fragment() {
	ALBEDO = albedo.rgb * COLOR.rgb; // COLOR lets trees each get their own shade
	ROUGHNESS = roughness;
	SPECULAR = 0.25;
	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(fres, 4.0);
	EMISSION = rim_color.rgb * rim * rim_strength + flash_color.rgb * flash + glow_color.rgb;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float diff = smoothstep(-wrap, softness, ndl);
	float shadow = smoothstep(0.05, 0.9, ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR * diff * shadow / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float gloss = mix(64.0, 8.0, roughness);
	float spec = pow(max(dot(NORMAL, h), 0.0), gloss) * specular_strength;
	SPECULAR_LIGHT += LIGHT_COLOR * spec * shadow;
}
