// Stylized water: deeper = darker, sky reflected at grazing angles,
// a soft foam line at the shore, and gentle waves.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 shallow_color : source_color = vec4(0.32, 0.46, 0.44, 0.55);
uniform vec4 deep_color : source_color = vec4(0.08, 0.17, 0.22, 0.94);
uniform vec4 foam_color : source_color = vec4(0.92, 0.92, 0.88, 0.6);
uniform float depth_fade = 4.0;
uniform float foam_width = 0.35;
uniform vec4 sky_tint : source_color = vec4(0.78, 0.76, 0.72, 1.0);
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
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	col.rgb = mix(col.rgb, sky_tint.rgb, fres * 0.7);
	col = mix(col, foam_color, foam * foam_color.a);
	ALBEDO = col.rgb;
	ALPHA = max(col.a, foam * foam_color.a);
}
