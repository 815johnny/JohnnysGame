// Ink outline: draws the back faces of the mesh pushed slightly outward.
// Used as the "next pass" of a toon material.
shader_type spatial;
render_mode unshaded, cull_front;

uniform vec4 outline_color : source_color = vec4(0.12, 0.1, 0.16, 1.0);
uniform float thickness = 0.025;

void vertex() {
	VERTEX += NORMAL * thickness;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
