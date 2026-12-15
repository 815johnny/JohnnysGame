class_name SpikyHair
extends Node3D
## Thick, spiky, swept hair made of curved tapering clumps (an original
## stylized cut: messy spikes on top and sides, long bangs falling across the
## forehead). Built in the head bone's space: +Y up, +Z forward, +X to his left.

const HAIR_COLOR := Color(0.012, 0.012, 0.015)

## The head is treated as an ellipsoid around this center, with these radii.
@export var center := Vector3(0.0, 0.07, -0.012)
@export var radii := Vector3(0.084, 0.094, 0.1)
@export var seed := 10333

var _rng := RandomNumberGenerator.new()
var _st := SurfaceTool.new()


static func build(parent: Node3D) -> SpikyHair:
	var hair := SpikyHair.new()
	hair.name = "SpikyHair"
	parent.add_child(hair)
	hair.rebuild()
	return hair


func rebuild() -> void:
	for c in get_children():
		c.queue_free()
	_rng.seed = seed
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A close inner layer so no scalp shows between the spikes.
	_cap()
	# Crown and sides: clumps flowing back and out, flicking up at the tips.
	for ring in 6:
		var elev := lerpf(1.4, 0.2, ring / 5.0) # from the top of the head down to the ears
		var count := 8 + ring * 4
		for k in count:
			var az := lerpf(-2.6, 2.6, (k + 0.5) / count) + _rng.randf_range(-0.12, 0.12)
			if absf(az) < 0.7 and elev < 1.0:
				continue # the face: bangs go here instead
			var root := _on_head(az, elev)
			var normal := (root - center).normalized()
			var flow := Vector3(signf(az) * 0.6 * absf(sin(az)), -0.35 - ring * 0.12, -0.8).normalized()
			var dir := (normal * 0.4 + flow * 1.0).normalized()
			var length := _rng.randf_range(0.055, 0.085) + (0.015 if ring < 2 else 0.0)
			var curl := normal * 0.5 if ring < 3 else normal * 0.25
			_spike(root, dir, length, _rng.randf_range(0.032, 0.048), curl)
	# Long bangs falling over the forehead, swept to both sides from a loose part.
	for k in 9:
		var t := (k + 0.5) / 9.0
		var az := lerpf(-0.8, 0.8, t)
		var root := _on_head(az, 1.0 + _rng.randf_range(-0.04, 0.06))
		root += (root - center).normalized() * 0.022 # sit on top of the forehead, not inside it
		var side := -1.0 if az < 0.0 else 1.0
		var dir := Vector3(side * 0.3 + az * 0.35, -0.8, 0.5).normalized()
		var length := 0.1 + (1.0 - absf(az)) * 0.035 + _rng.randf_range(-0.01, 0.015)
		_spike(root, dir, length, _rng.randf_range(0.034, 0.048), Vector3(side * 0.1, -0.1, -0.3))
	_st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "HairMesh"
	mi.mesh = _st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = HAIR_COLOR
	mat.roughness = 0.55
	mat.metallic_specular = 0.25
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.rim_enabled = true
	mat.rim = 0.12
	mat.rim_tint = 0.3
	mi.material_override = mat
	add_child(mi)


## A point on the head ellipsoid. az = angle around (0 = front, + = his left),
## elev = angle up from the ears (PI/2 = top of the head).
func _on_head(az: float, elev: float) -> Vector3:
	var d := Vector3(sin(az) * cos(elev), sin(elev), cos(az) * cos(elev))
	return center + d * radii * 0.97


func _cap() -> void:
	# Upper half of the ellipsoid, a little bigger than the skull.
	var rows := 8
	var cols := 24
	for r in rows:
		for c in cols:
			var quad: Array[Vector3] = []
			for corner in [[r, c], [r + 1, c], [r + 1, c + 1], [r, c + 1]]:
				var elev := lerpf(PI * 0.5, -0.05, float(corner[0]) / rows)
				var az := TAU * float(corner[1]) / cols
				var p := Vector3(sin(az) * cos(elev), sin(elev), cos(az) * cos(elev))
				quad.append(center + p * radii * 1.02)
			# Leave the face open: skip the low front of the cap.
			var mid := (quad[0] + quad[2]) * 0.5 - center
			if mid.z > radii.z * 0.55 and mid.y < radii.y * 0.55:
				continue
			_tri(quad[0], quad[1], quad[2])
			_tri(quad[0], quad[2], quad[3])


## One clump: a flattened, tapering tube along a curve from `root`.
func _spike(root: Vector3, dir: Vector3, length: float, width: float, curl: Vector3) -> void:
	var segs := 6
	var side := dir.cross(Vector3.UP)
	if side.length() < 0.1:
		side = dir.cross(Vector3.FORWARD)
	side = side.normalized()
	var flat := side.cross(dir).normalized()
	var prev: Array[Vector3] = []
	for i in segs + 1:
		var t := float(i) / segs
		var p := root + dir * length * t + curl * length * t * t * 0.6
		var w := width * (1.0 - t) * (1.0 if t > 0.15 else 0.7 + t * 2.0)
		var th := w * 0.45
		var ring: Array[Vector3] = [p + side * w, p + flat * th, p - side * w, p - flat * th]
		if not prev.is_empty():
			for k in 4:
				var a := prev[k]
				var b := prev[(k + 1) % 4]
				var c := ring[(k + 1) % 4]
				var d := ring[k]
				_tri(a, b, c)
				_tri(a, c, d)
		prev = ring


func _tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	_st.add_vertex(a)
	_st.add_vertex(b)
	_st.add_vertex(c)
