class_name Toon
## Helpers for making stylized (painterly) placeholder shapes.
##
## Everything you see in this prototype is built from simple shapes (boxes,
## spheres, capsules) using these functions. When you have real 3D models,
## swap the placeholder nodes for your imported models and give them a
## material made with Toon.material().

const TOON_SHADER := preload("res://shaders/toon.gdshader")
const OUTLINE_SHADER := preload("res://shaders/outline.gdshader")

## Turn on for a cartoon look with dark ink outlines around every shape.
const USE_OUTLINES := false


## A new toon material in the given color, with an ink outline when outline > 0.
static func material(color: Color, outline: float = 0.03) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = TOON_SHADER
	mat.set_shader_parameter("albedo", color)
	if USE_OUTLINES and outline > 0.0:
		var ol := ShaderMaterial.new()
		ol.shader = OUTLINE_SHADER
		ol.set_shader_parameter("thickness", outline)
		mat.next_pass = ol
	return mat


## Adds a toon-shaded shape as a child of `parent` and returns it.
## kind: "box", "sphere", "capsule", "cylinder", "cone" or "prism".
static func shape(parent: Node3D, kind: String, size: Vector3, color: Color,
		pos: Vector3 = Vector3.ZERO, outline: float = 0.03) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = make_mesh(kind, size)
	mi.material_override = material(color, outline)
	mi.position = pos
	parent.add_child(mi)
	return mi


static func make_mesh(kind: String, size: Vector3) -> Mesh:
	match kind:
		"box":
			var b := BoxMesh.new()
			b.size = size
			return b
		"sphere":
			var s := SphereMesh.new()
			s.radius = size.x * 0.5
			s.height = size.y
			s.radial_segments = 24
			s.rings = 12
			return s
		"capsule":
			var c := CapsuleMesh.new()
			c.radius = size.x * 0.5
			c.height = size.y
			return c
		"cylinder":
			var cy := CylinderMesh.new()
			cy.top_radius = size.x * 0.5
			cy.bottom_radius = size.z * 0.5
			cy.height = size.y
			cy.radial_segments = 12
			return cy
		"cone":
			var co := CylinderMesh.new()
			co.top_radius = 0.0
			co.bottom_radius = size.x * 0.5
			co.height = size.y
			co.radial_segments = 10
			return co
		"prism":
			var p := PrismMesh.new()
			p.size = size
			return p
	push_warning("Unknown shape kind: %s" % kind)
	return BoxMesh.new()


## Sets the hit-flash / glow amount on every toon mesh under `root`.
static func set_flash(root: Node, amount: float, color: Color = Color.WHITE) -> void:
	for child in root.get_children():
		if child is MeshInstance3D and child.material_override is ShaderMaterial:
			var mat: ShaderMaterial = child.material_override
			mat.set_shader_parameter("flash", amount)
			mat.set_shader_parameter("flash_color", color)
		set_flash(child, amount, color)
