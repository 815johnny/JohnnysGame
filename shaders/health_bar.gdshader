// Small health bar that always faces the camera (used above enemies).
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled;

uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform vec4 fill_color : source_color = vec4(0.95, 0.30, 0.30, 1.0);
uniform vec4 back_color : source_color = vec4(0.10, 0.08, 0.12, 0.8);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 uv = UV;
	bool border = uv.x < 0.02 || uv.x > 0.98 || uv.y < 0.12 || uv.y > 0.88;
	vec4 c = (uv.x < fill && !border) ? fill_color : back_color;
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
