// Stylized water: deeper = darker, a white foam line where it meets the shore,
// and gentle waves.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 shallow_color : source_color = vec4(0.35, 0.80, 0.85, 0.75);
uniform vec4 deep_color : source_color = vec4(0.12, 0.38, 0.62, 0.92);
uniform vec4 foam_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float depth_fade = 4.0;
uniform float foam_width = 0.6;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 0.8 + wp.x * 0.15) * 0.06 + cos(TIME * 0.6 + wp.z * 0.12) * 0.06;
}

void fragment() {
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view.xyz /= view.w;
	float water_depth = max(0.0, VERTEX.z - view.z);
	float t = clamp(water_depth / depth_fade, 0.0, 1.0);
	vec4 col = mix(shallow_color, deep_color, smoothstep(0.0, 1.0, t));
	float wobble = sin(TIME * 2.0 + VERTEX.x * 0.5) * 0.15;
	float foam = 1.0 - smoothstep(foam_width * 0.8 + wobble, foam_width + wobble, water_depth);
	col = mix(col, foam_color, foam);
	ALBEDO = col.rgb;
	ALPHA = max(col.a, foam);
}
