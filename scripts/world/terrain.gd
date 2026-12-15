class_name Terrain
extends Node3D
## Builds the open world of the droid dump planet: rolling hills, lakes, a tall
## lookout peak, mountains around the edges, trees, rocks, grass, heaps of
## dumped scrap, and the hero's crashed ship.
##
## Everything is generated from numbers when the game starts, so you can
## change the look of the whole map by tweaking the settings below
## (select the "Terrain" node in the main scene and edit them in the Inspector).

@export var map_seed := 7
## Width of the map in meters. The map goes from -size/2 to +size/2.
@export var size := 320
@export var water_level := 0.0
@export var hill_height := 14.0
@export var tree_count := 260
@export var rock_count := 90
@export var grass_blades := 90000
@export var grass_radius := 85.0

## Where the tall hill you can glide from is (x, z).
const PEAK := Vector2(55, -55)
const PEAK_RADIUS := 70.0
const PEAK_HEIGHT := 32.0

const TERRAIN_SHADER := preload("res://shaders/terrain_toon.gdshader")
const WATER_SHADER := preload("res://shaders/water.gdshader")
const GRASS_SHADER := preload("res://shaders/grass.gdshader")

var _n := 0 # vertices per side
var _half := 0
var _heights := PackedFloat32Array()
var _noise := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	generate()


func generate() -> void:
	_rng.seed = map_seed
	_noise.seed = map_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise.fractal_octaves = 4
	_noise.frequency = 0.006
	_detail.seed = map_seed + 1
	_detail.frequency = 0.05

	_half = size / 2
	_n = size + 1
	_heights.resize(_n * _n)
	for j in _n:
		for i in _n:
			_heights[j * _n + i] = _height_formula(float(i - _half), float(j - _half))

	_build_ground()
	_build_water()
	_build_crash_site()
	_build_scrap_heaps()
	_scatter_trees_and_rocks()
	_build_grass()


## Ground height at any (x, z) point in the world.
func get_height(x: float, z: float) -> float:
	var fx := clampf(x + _half, 0.0, _n - 1.001)
	var fz := clampf(z + _half, 0.0, _n - 1.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var h00 := _heights[j * _n + i]
	var h10 := _heights[j * _n + i + 1]
	var h01 := _heights[(j + 1) * _n + i]
	var h11 := _heights[(j + 1) * _n + i + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


## A point on the ground, lifted by `lift` meters.
func ground_point(x: float, z: float, lift: float = 0.0) -> Vector3:
	return Vector3(x, get_height(x, z) + lift, z)


func get_normal(x: float, z: float) -> Vector3:
	var dx := get_height(x - 1.0, z) - get_height(x + 1.0, z)
	var dz := get_height(x, z - 1.0) - get_height(x, z + 1.0)
	return Vector3(dx, 2.0, dz).normalized()


func _height_formula(x: float, z: float) -> float:
	var h := _noise.get_noise_2d(x, z) * hill_height + 3.0
	h += _detail.get_noise_2d(x, z) * 0.8
	# A calm meadow where the hero starts.
	var d := Vector2(x, z).length()
	h = lerpf(4.0, h, smoothstep(14.0, 45.0, d))
	# The lookout peak.
	var r := Vector2(x, z).distance_to(PEAK) / PEAK_RADIUS
	if r < 1.0:
		h += PEAK_HEIGHT * (0.5 + 0.5 * cos(PI * r))
	# Mountains around the edge keep the hero inside the map.
	var edge := maxf(absf(x), absf(z))
	h += pow(smoothstep(_half * 0.7, float(_half), edge), 2.0) * 50.0
	return h


func _build_ground() -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	verts.resize(_n * _n)
	normals.resize(_n * _n)
	for j in _n:
		for i in _n:
			var x := float(i - _half)
			var z := float(j - _half)
			var h := _heights[j * _n + i]
			verts[j * _n + i] = Vector3(x, h, z)
			var hl := _heights[j * _n + maxi(i - 1, 0)]
			var hr := _heights[j * _n + mini(i + 1, _n - 1)]
			var hd := _heights[maxi(j - 1, 0) * _n + i]
			var hu := _heights[mini(j + 1, _n - 1) * _n + i]
			normals[j * _n + i] = Vector3(hl - hr, 2.0, hd - hu).normalized()
	for j in _n - 1:
		for i in _n - 1:
			var a := j * _n + i
			var b := a + 1
			var c := a + _n
			var d := c + 1
			indices.append_array([a, b, c, b, d, c])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mat := ShaderMaterial.new()
	mat.shader = TERRAIN_SHADER
	mat.set_shader_parameter("water_level", water_level)
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = mesh
	mi.material_override = mat
	add_child(mi)

	var body := StaticBody3D.new()
	body.name = "GroundCollision"
	body.collision_layer = 1
	var shape := HeightMapShape3D.new()
	shape.map_width = _n
	shape.map_depth = _n
	shape.map_data = _heights
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


func _build_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size)
	plane.subdivide_width = 64
	plane.subdivide_depth = 64
	var mat := ShaderMaterial.new()
	mat.shader = WATER_SHADER
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	mi.mesh = plane
	mi.material_override = mat
	mi.position.y = water_level
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## The hero's wrecked ship, nose-first in the meadow where the game starts.
func _build_crash_site() -> void:
	var ship := StaticBody3D.new()
	ship.name = "CrashedShip"
	add_child(ship)
	var base := ground_point(-7.0, -2.0)
	ship.position = base
	ship.rotation = Vector3(0.0, 0.5, -0.22) # tilted, nose dug into the ground

	var hull := Color(0.66, 0.67, 0.68)
	var trim := Color(0.62, 0.30, 0.14)
	var dark := Color(0.22, 0.23, 0.28)
	var body := Toon.shape(ship, "capsule", Vector3(3.0, 12.0, 0), hull, Vector3(0, 1.4, 0), 0.05)
	body.rotation.z = PI * 0.5
	Toon.shape(ship, "box", Vector3(9.0, 0.25, 3.2), trim, Vector3(-0.6, 1.4, 0), 0.04).rotation.z = 0.02
	var cockpit := Toon.shape(ship, "sphere", Vector3(1.8, 1.2, 0), Color(0.40, 0.80, 0.95), Vector3(-4.2, 2.4, 0), 0.04)
	cockpit.scale = Vector3(1.6, 1.0, 1.0)
	# One wing intact, one snapped off and lying nearby
	var wing := Toon.shape(ship, "box", Vector3(3.5, 0.25, 6.0), hull, Vector3(1.2, 1.0, -3.6), 0.05)
	wing.rotation.y = 0.35
	var broken := Toon.shape(self, "box", Vector3(3.2, 0.25, 4.5), hull.darkened(0.1),
			ground_point(-2.0, 7.0, 0.6), 0.05)
	broken.rotation = Vector3(0.4, 1.2, 0.25)
	# Engines with a faint glow
	for z in [-0.8, 0.8]:
		var eng := Toon.shape(ship, "cylinder", Vector3(1.0, 1.8, 1.2), dark, Vector3(6.4, 1.4, z), 0.04)
		eng.rotation.z = PI * 0.5
		var glow := Toon.shape(ship, "cylinder", Vector3(0.8, 0.1, 0.8), Color(1.0, 0.6, 0.3), Vector3(7.35, 1.4, z), 0.0)
		glow.rotation.z = PI * 0.5
		(glow.material_override as ShaderMaterial).set_shader_parameter("glow_color", Color(1.0, 0.45, 0.15))

	# Smoke rising from the engines
	var smoke := CPUParticles3D.new()
	smoke.position = Vector3(6.8, 2.4, 0)
	smoke.amount = 16
	smoke.lifetime = 5.0
	var puff := SphereMesh.new()
	puff.radius = 0.6
	puff.height = 1.2
	puff.radial_segments = 8
	puff.rings = 4
	smoke.mesh = puff
	smoke.material_override = Toon.material(Color(0.82, 0.82, 0.86), 0.0)
	smoke.direction = Vector3.UP
	smoke.spread = 12.0
	smoke.gravity = Vector3(0.4, 0.6, 0.0)
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 1.8
	smoke.scale_amount_min = 0.6
	smoke.scale_amount_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.3))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1, 0.0))
	smoke.scale_amount_curve = curve
	ship.add_child(smoke)

	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(14.0, 3.0, 3.0)
	cs.shape = box
	cs.position = Vector3(0.5, 1.4, 0)
	ship.add_child(cs)
	var wcs := CollisionShape3D.new()
	var wbox := BoxShape3D.new()
	wbox.size = Vector3(3.5, 0.4, 6.0)
	wcs.shape = wbox
	wcs.position = wing.position
	wcs.rotation = wing.rotation
	ship.add_child(wcs)


## Piles of dumped junk: crates, pipes, tires and droid parts.
func _build_scrap_heaps() -> void:
	var heaps := StaticBody3D.new()
	heaps.name = "ScrapHeaps"
	add_child(heaps)
	var colors := [Color(0.62, 0.42, 0.30), Color(0.50, 0.52, 0.58), Color(0.35, 0.36, 0.42),
			Color(0.75, 0.60, 0.35), Color(0.45, 0.55, 0.50)]
	var placed := 0
	var tries := 0
	while placed < 45 and tries < 600:
		tries += 1
		var x := _rng.randf_range(-_half * 0.8, _half * 0.8)
		var z := _rng.randf_range(-_half * 0.8, _half * 0.8)
		var h := get_height(x, z)
		if h < water_level + 1.0 or get_normal(x, z).y < 0.85 or Vector2(x, z).length() < 22.0:
			continue
		var center := Vector3(x, h, z)
		var size_mult := _rng.randf_range(0.7, 1.8)
		for k in _rng.randi_range(4, 8):
			var off := Vector3(_rng.randf_range(-1.6, 1.6), 0, _rng.randf_range(-1.6, 1.6)) * size_mult
			var pos := center + off
			pos.y = get_height(pos.x, pos.z) + _rng.randf_range(0.0, 0.8) * size_mult
			var col: Color = colors[_rng.randi() % colors.size()]
			var dims := Vector3(_rng.randf_range(0.6, 1.8), _rng.randf_range(0.4, 1.4), _rng.randf_range(0.6, 1.8)) * size_mult
			var kinds := ["box", "box", "cylinder", "sphere"]
			var piece := Toon.shape(heaps, kinds[_rng.randi() % kinds.size()], dims, col, pos, 0.04)
			piece.rotation = Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf() * TAU, _rng.randf_range(-0.6, 0.6))
		var cs := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 1.6 * size_mult
		cs.shape = sph
		cs.position = center
		heaps.add_child(cs)
		placed += 1


func _scatter_trees_and_rocks() -> void:
	var colliders := StaticBody3D.new()
	colliders.name = "TreeAndRockCollision"
	add_child(colliders)

	var trunk_xf: Array[Transform3D] = []
	var round_xf: Array[Transform3D] = []
	var round_col: Array[Color] = []
	var pine_xf: Array[Transform3D] = []
	var pine_col: Array[Color] = []
	var rock_xf: Array[Transform3D] = []

	var placed := 0
	var tries := 0
	while placed < tree_count and tries < tree_count * 20:
		tries += 1
		var x := _rng.randf_range(-_half * 0.85, _half * 0.85)
		var z := _rng.randf_range(-_half * 0.85, _half * 0.85)
		var h := get_height(x, z)
		if h < water_level + 1.2 or get_normal(x, z).y < 0.88 or Vector2(x, z).length() < 18.0:
			continue
		# Trees grow in loose forests.
		if _noise.get_noise_2d(x * 3.0 + 500.0, z * 3.0) < -0.05:
			continue
		var s := _rng.randf_range(0.8, 1.5)
		var base := Vector3(x, h, z)
		var rot := Basis(Vector3.UP, _rng.randf() * TAU)
		trunk_xf.append(Transform3D(rot.scaled(Vector3(s, s, s)), base + Vector3(0, 1.2 * s, 0)))
		var green := Color(0.18, 0.28, 0.13).lerp(Color(0.32, 0.40, 0.16), _rng.randf())
		if h > 18.0 or _rng.randf() < 0.35:
			pine_xf.append(Transform3D(rot.scaled(Vector3(s, s, s)), base + Vector3(0, 3.6 * s, 0)))
			pine_col.append(green.darkened(0.15))
		else:
			round_xf.append(Transform3D(rot.scaled(Vector3(s, s * 0.9, s)), base + Vector3(0, 3.4 * s, 0)))
			round_col.append(green)
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.35 * s
		cyl.height = 3.0 * s
		cs.shape = cyl
		cs.position = base + Vector3(0, 1.5 * s, 0)
		colliders.add_child(cs)
		placed += 1

	for k in rock_count:
		var x := _rng.randf_range(-_half * 0.85, _half * 0.85)
		var z := _rng.randf_range(-_half * 0.85, _half * 0.85)
		if Vector2(x, z).length() < 16.0:
			continue
		var h := get_height(x, z)
		var s := _rng.randf_range(0.6, 2.2)
		var basis := Basis.from_euler(Vector3(_rng.randf() * 0.4, _rng.randf() * TAU, _rng.randf() * 0.4))
		rock_xf.append(Transform3D(basis.scaled(Vector3(s * 1.3, s * 0.8, s)), Vector3(x, h + 0.2 * s, z)))
		if s > 1.2:
			var cs := CollisionShape3D.new()
			var sph := SphereShape3D.new()
			sph.radius = s * 0.8
			cs.shape = sph
			cs.position = Vector3(x, h + 0.1 * s, z)
			colliders.add_child(cs)

	_add_multimesh("Trunks", Toon.make_mesh("cylinder", Vector3(0.45, 2.4, 0.65)),
			Color(0.33, 0.25, 0.19), trunk_xf, [])
	_add_multimesh("RoundTreeTops", _leafy_canopy(), Color.WHITE, round_xf, round_col)
	_add_multimesh("PineTreeTops", _pine_canopy(), Color.WHITE, pine_xf, pine_col)
	_add_multimesh("Rocks", _low_poly_rock(), Color(0.46, 0.44, 0.42), rock_xf, [])


func _add_multimesh(node_name: String, mesh: Mesh, color: Color,
		transforms: Array[Transform3D], colors: Array[Color]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for k in transforms.size():
		mm.set_instance_transform(k, transforms[k])
		if mm.use_colors:
			mm.set_instance_color(k, colors[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = Toon.material(color, 0.05)
	add_child(mmi)


## Several overlapping leaf clumps merged into one mesh.
func _leafy_canopy() -> Mesh:
	var st := SurfaceTool.new()
	var clumps := [
		[Vector3(0, 0, 0), 1.9], [Vector3(0.9, -0.3, 0.4), 1.3], [Vector3(-0.8, -0.2, 0.6), 1.25],
		[Vector3(0.2, 0.7, -0.6), 1.2], [Vector3(-0.5, 0.5, -0.4), 1.1], [Vector3(0.6, 0.2, -0.9), 1.0],
	]
	for c in clumps:
		var m := SphereMesh.new()
		m.radius = c[1]
		m.height = c[1] * 1.7
		m.radial_segments = 14
		m.rings = 8
		st.append_from(m, 0, Transform3D(Basis(), c[0]))
	return st.commit()


## Three stacked cones for a pine tree.
func _pine_canopy() -> Mesh:
	var st := SurfaceTool.new()
	var tiers := [[0.0, 3.2, 2.6], [1.3, 2.6, 2.2], [2.5, 1.9, 1.8]]
	for t in tiers:
		var m := CylinderMesh.new()
		m.top_radius = 0.0
		m.bottom_radius = t[1] * 0.5
		m.height = t[2]
		m.radial_segments = 12
		st.append_from(m, 0, Transform3D(Basis(), Vector3(0, t[0] - 1.2, 0)))
	return st.commit()


func _low_poly_rock() -> Mesh:
	var s := SphereMesh.new()
	s.radial_segments = 7
	s.rings = 4
	s.radius = 1.0
	s.height = 1.6
	return s


func _build_grass() -> void:
	var blade := _blade_mesh()
	var mat := ShaderMaterial.new()
	mat.shader = GRASS_SHADER
	var chunk := 24.0
	var cells := {}
	var placed := 0
	var tries := 0
	while placed < grass_blades and tries < grass_blades * 3:
		tries += 1
		var ang := _rng.randf() * TAU
		var dist := sqrt(_rng.randf()) * grass_radius
		var x := cos(ang) * dist
		var z := sin(ang) * dist
		var h := get_height(x, z)
		if h < water_level + 1.0 or get_normal(x, z).y < 0.9:
			continue
		if _noise.get_noise_2d(x * 4.0, z * 4.0 + 900.0) < -0.25:
			continue # leave some bare patches
		var key := Vector2i(floori(x / chunk), floori(z / chunk))
		if not cells.has(key):
			cells[key] = []
		var s := _rng.randf_range(0.6, 1.3)
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.8, 1.4), s))
		cells[key].append(Transform3D(basis, Vector3(x, h - 0.05, z)))
		placed += 1

	var grass_root := Node3D.new()
	grass_root.name = "Grass"
	add_child(grass_root)
	for key in cells:
		var list: Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = blade
		mm.instance_count = list.size()
		for k in list.size():
			mm.set_instance_transform(k, list[k])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 70.0
		mmi.visibility_range_end_margin = 10.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		grass_root.add_child(mmi)


## Two crossed triangles: a cheap grass blade.
func _blade_mesh() -> ArrayMesh:
	var w := 0.035
	var hgt := 0.38
	var verts := PackedVector3Array([
		Vector3(-w, 0, 0), Vector3(w, 0, 0), Vector3(0, hgt, 0),
		Vector3(0, 0, -w), Vector3(0, 0, w), Vector3(0, hgt, 0),
	])
	var uvs := PackedVector2Array([
		Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1),
		Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1),
	])
	var normals := PackedVector3Array()
	for k in 6:
		normals.append(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
