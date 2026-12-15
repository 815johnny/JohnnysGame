// Cel / toon shading for characters, props and trees.
// Light is split into a lit side and a shadow side with a soft edge,
// plus a thin bright rim around the silhouette.
shader_type spatial;

uniform vec4 albedo : source_color = vec4(1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 1.0, 0.95, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.25;
uniform float shadow_softness : hint_range(0.0, 0.5) = 0.04;
// Glow used for hit flashes and attack telegraphs (0 = off).
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 glow_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);

void fragment() {
	ALBEDO = albedo.rgb * COLOR.rgb; // COLOR lets trees each get their own shade
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = smoothstep(0.62, 0.66, fres);
	EMISSION = rim_color.rgb * rim * rim_strength + flash_color.rgb * flash + glow_color.rgb;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.0, shadow_softness, ndl);
	float shadow = smoothstep(0.35, 0.55, ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR * lit * shadow / PI;
}
