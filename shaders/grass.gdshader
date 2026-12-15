// Swaying grass blades with light shining through them. Uses the ground normal (straight up) for lighting
// so the grass blends into the terrain.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 base_color : source_color = vec4(0.16, 0.22, 0.08, 1.0);
uniform vec4 tip_color : source_color = vec4(0.42, 0.48, 0.20, 1.0);
uniform float sway = 0.25;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = UV.y;
	float wave = sin(TIME * 1.7 + wp.x * 0.25 + wp.z * 0.2) + 0.5 * sin(TIME * 3.1 + wp.x * 0.7);
	VERTEX.x += wave * sway * h;
	VERTEX.z += wave * sway * 0.5 * h;
	NORMAL = (inverse(MODEL_MATRIX) * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	// Light both sides of a blade like the ground beneath it.
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = mix(base_color.rgb, tip_color.rgb, UV.y);
	ROUGHNESS = 0.85;
	BACKLIGHT = vec3(0.35, 0.4, 0.15) * UV.y;
	SPECULAR = 0.0;
}
