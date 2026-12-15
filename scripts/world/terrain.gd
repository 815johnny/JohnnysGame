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
@export var tree_count := 170
@export var rock_count := 90
@export var grass_blades := 90000
@export var grass_radius := 85.0

## Where the tall hill you can glide from is (x, z).
const PEAK := Vector2(55, -55)
const PEAK_RADIUS := 70.0
const PEAK_HEIGHT := 32.0

const TERRAIN_SHADER := preload("res://shaders/terrain.gdshader")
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
	_build_ruins()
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
	for layer in [["grass", "leafy_grass"], ["dirt", "forest_ground_04"], ["rock", "mossy_rock"], ["sand", "coast_sand_01"]]:
		var base := "res://assets/textures/%s/%s" % [layer[1], layer[1]]
		mat.set_shader_parameter(layer[0] + "_albedo", load(base + "_diff.jpg"))
		mat.set_shader_parameter(layer[0] + "_normal", load(base + "_nor.jpg"))
	mat.set_shader_parameter("grass_rough", load("res://assets/textures/leafy_grass/leafy_grass_rough.jpg"))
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


## The hero's wrecked ship: a sleek black fighter, nose dug into the meadow,
## one wing torn off, engines still sparking, and a scorched furrow behind it.
func _build_crash_site() -> void:
	var ship := StaticBody3D.new()
	ship.name = "CrashedShip"
	add_child(ship)
	var base := ground_point(-7.0, -2.0)
	ship.position = base
	ship.rotation = Vector3(0.05, 0.5, 0.14) # nose (toward -X) dug into the ground

	var black := Color(0.045, 0.045, 0.05)
	var graphite := Color(0.11, 0.11, 0.12)
	var glow_cyan := Color(0.2, 0.85, 1.0)
	var glow_red := Color(1.0, 0.15, 0.1)

	# Long, flattened fuselage
	var body := Toon.shape(ship, "sphere", Vector3(2.0, 2.0, 0), black, Vector3(0, 1.2, 0), 0.0)
	body.scale = Vector3(7.2, 0.75, 1.35)
	var spine := Toon.shape(ship, "box", Vector3(9.0, 0.25, 0.5), graphite, Vector3(0.8, 1.9, 0), 0.0)
	spine.rotation.z = 0.02
	# Sharp nose blade
	var nose := Toon.shape(ship, "prism", Vector3(0.8, 3.2, 0.25), graphite, Vector3(-7.4, 1.15, 0), 0.0)
	nose.rotation = Vector3(PI * 0.5, 0, PI * 0.5)
	# Dark glass canopy with a faint glow
	var canopy := Toon.shape(ship, "sphere", Vector3(2.0, 2.0, 0), Color(0.02, 0.03, 0.04), Vector3(-3.4, 1.75, 0), 0.0)
	canopy.scale = Vector3(1.9, 0.45, 0.72)
	var cmat: ShaderMaterial = canopy.material_override
	cmat.set_shader_parameter("roughness", 0.05)
	cmat.set_shader_parameter("specular_amount", 1.0)
	cmat.set_shader_parameter("glow_color", Color(0.0, 0.06, 0.09))

	# Swept wings: right one intact, left one snapped short.
	var wing_r := Toon.shape(ship, "box", Vector3(4.2, 0.14, 6.0), black, Vector3(2.0, 1.0, 3.4), 0.0)
	wing_r.rotation = Vector3(-0.08, 0.62, 0)
	var tip_r := Toon.shape(ship, "box", Vector3(1.6, 0.16, 0.1), glow_red, Vector3(4.6, 1.0, 6.2), 0.0)
	tip_r.rotation.y = 0.62
	var wing_l := Toon.shape(ship, "box", Vector3(3.6, 0.14, 2.6), black, Vector3(1.6, 1.0, -2.2), 0.0)
	wing_l.rotation = Vector3(0.08, -0.62, 0.05)
	# Twin tail fins, canted outward and swept back
	for side in [-1.0, 1.0]:
		var fin := Toon.shape(ship, "box", Vector3(2.4, 1.9, 0.1), graphite, Vector3(5.4, 2.3, side * 0.95), 0.0)
		fin.rotation = Vector3(side * 0.3, 0, -0.55)
		var stripe := Toon.shape(ship, "box", Vector3(2.0, 0.06, 0.12), glow_cyan, Vector3(5.5, 2.6, side * 1.05), 0.0)
		stripe.rotation = Vector3(side * 0.3, 0, -0.55)
	# Engines with dim, flickering thrusters
	var thrusters: Array[ShaderMaterial] = []
	for side in [-1.0, 1.0]:
		var eng := Toon.shape(ship, "cylinder", Vector3(1.1, 2.8, 1.25), graphite, Vector3(5.9, 1.15, side * 1.05), 0.0)
		eng.rotation.z = PI * 0.5
		var ring := Toon.shape(ship, "cylinder", Vector3(1.2, 0.2, 1.2), black, Vector3(7.3, 1.15, side * 1.05), 0.0)
		ring.rotation.z = PI * 0.5
		var core := Toon.shape(ship, "cylinder", Vector3(0.85, 0.05, 0.85), glow_cyan, Vector3(7.42, 1.15, side * 1.05), 0.0)
		core.rotation.z = PI * 0.5
		thrusters.append(core.material_override)
	# Light strips along the hull (some dead)
	for side in [-1.0, 1.0]:
		var strip := Toon.shape(ship, "box", Vector3(7.0, 0.05, 0.05), glow_cyan, Vector3(-0.5, 1.15, side * 1.33), 0.0)
		strip.rotation.y = side * -0.04
		thrusters.append(strip.material_override)
	# Torn hull and scorch marks
	var hole := Toon.shape(ship, "sphere", Vector3(1.4, 1.0, 0), Color(0.01, 0.01, 0.01), Vector3(2.0, 1.4, -1.15), 0.0)
	hole.scale = Vector3(1.0, 1.0, 0.35)
	Toon.apply_surface(ship, "metal_plate", 0.85, 0.4, 0.4)
	# Glowing parts keep their glow, set after the texture pass:
	for m in thrusters:
		m.set_shader_parameter("glow_color", glow_cyan * 1.5)
	(tip_r.material_override as ShaderMaterial).set_shader_parameter("glow_color", glow_red * 2.0)
	# Thrusters and light strips flicker like failing power.
	var flicker := ship.create_tween().set_loops()
	for k in 6:
		flicker.tween_method(_set_glows.bind(thrusters, glow_cyan), randf_range(0.2, 1.6),
				randf_range(0.2, 1.6), randf_range(0.05, 0.6))

	# The torn-off wing, lying nearby
	var broken := Toon.shape(self, "box", Vector3(3.4, 0.14, 3.2), black, ground_point(-1.0, 8.0, 0.5), 0.0)
	broken.rotation = Vector3(0.35, 1.1, 0.25)
	broken.material_override = Toon.textured(black, "metal_plate", 0.85, 0.4, 0.4)

	# Sparks spitting from the damaged engine
	var sparks := CPUParticles3D.new()
	sparks.position = Vector3(2.0, 1.4, -1.3)
	sparks.amount = 24
	sparks.lifetime = 0.7
	sparks.explosiveness = 0.85
	var sm := BoxMesh.new()
	sm.size = Vector3(0.025, 0.025, 0.1)
	sparks.mesh = sm
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.albedo_color = Color(1.0, 0.75, 0.35)
	sparks.material_override = spark_mat
	sparks.direction = Vector3(0, 0.3, -1)
	sparks.spread = 40.0
	sparks.initial_velocity_min = 2.0
	sparks.initial_velocity_max = 5.0
	sparks.gravity = Vector3(0, -9.8, 0)
	sparks.particle_flag_align_y = true
	ship.add_child(sparks)
	var spark_light := OmniLight3D.new()
	spark_light.position = sparks.position
	spark_light.light_color = Color(1.0, 0.6, 0.3)
	spark_light.light_energy = 1.2
	spark_light.omni_range = 4.0
	ship.add_child(spark_light)

	# Smoke rising from the engines
	var smoke := CPUParticles3D.new()
	smoke.position = Vector3(6.8, 2.0, 0)
	smoke.lifetime = 6.0
	var puff := QuadMesh.new()
	puff.size = Vector2(2.4, 2.4)
	smoke.mesh = puff
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.55))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	soft.gradient = grad
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.albedo_texture = soft
	smoke_mat.albedo_color = Color(0.22, 0.21, 0.21)
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smoke_mat.vertex_color_use_as_albedo = true
	smoke.material_override = smoke_mat
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.add_point(0.15, Color(1, 1, 1, 1.0))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	smoke.color_ramp = fade
	smoke.amount = 40
	smoke.direction = Vector3.UP
	smoke.spread = 12.0
	smoke.gravity = Vector3(0.4, 0.6, 0.0)
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 1.8
	smoke.scale_amount_min = 0.8
	smoke.scale_amount_max = 1.8
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.3))
	curve.add_point(Vector2(1, 1.6))
	smoke.scale_amount_curve = curve
	ship.add_child(smoke)

	# Collision
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(15.0, 2.0, 2.8)
	cs.shape = box
	cs.position = Vector3(0.0, 1.2, 0)
	ship.add_child(cs)
	var wcs := CollisionShape3D.new()
	var wbox := BoxShape3D.new()
	wbox.size = Vector3(4.2, 0.4, 6.0)
	wcs.shape = wbox
	wcs.position = wing_r.position
	wcs.rotation = wing_r.rotation
	ship.add_child(wcs)

	# Scorched furrow and black debris along the crash path
	var trail_dir := Vector3(cos(-0.5), 0, sin(-0.5)) # back along the ship's +X axis
	var furrow_mat := Toon.material(Color(0.04, 0.035, 0.03), 0.0)
	furrow_mat.set_shader_parameter("roughness", 1.0)
	for k in 22:
		var d := 8.0 + k * 1.6
		var p := base + trail_dir * d
		var scar := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 1.0
		sph.height = 2.0
		scar.mesh = sph
		scar.material_override = furrow_mat
		add_child(scar)
		scar.global_position = ground_point(p.x, p.z, -0.25)
		var w := lerpf(1.6, 0.7, k / 22.0)
		scar.scale = Vector3(1.8, 0.3, w)
		scar.rotation.y = 0.5
		if k % 3 == 0:
			var debris := Toon.shape(self, "box", Vector3(randf_range(0.3, 1.2), 0.08, randf_range(0.3, 0.9)),
					black, ground_point(p.x + randf_range(-3, 3), p.z + randf_range(-3, 3), 0.1), 0.0)
			debris.rotation = Vector3(randf_range(-0.5, 0.5), randf() * TAU, randf_range(-0.5, 0.5))
			debris.material_override = Toon.textured(black, "metal_plate", 0.85, 0.45, 0.5)


## Ruins of the old world: toppled pylons, broken walls, collapsed arches and
## the husks of giant droids, half-buried and rusting.
func _build_ruins() -> void:
	var ruins := StaticBody3D.new()
	ruins.name = "Ruins"
	add_child(ruins)
	var concrete := Color(0.55, 0.53, 0.5)
	var rust := Color(0.5, 0.34, 0.24)
	var placed := 0
	var tries := 0
	while placed < 18 and tries < 400:
		tries += 1
		var x := _rng.randf_range(-_half * 0.75, _half * 0.75)
		var z := _rng.randf_range(-_half * 0.75, _half * 0.75)
		if Vector2(x, z).length() < 28.0 or get_normal(x, z).y < 0.9 or get_height(x, z) < water_level + 1.0:
			continue
		var root := Node3D.new()
		root.position = ground_point(x, z)
		root.rotation.y = _rng.randf() * TAU
		ruins.add_child(root)
		var kind := placed % 4
		match kind:
			0: # leaning steel pylon
				var h := _rng.randf_range(10.0, 18.0)
				var pylon := Toon.shape(root, "box", Vector3(1.0, h, 1.0), rust, Vector3(0, h * 0.45, 0), 0.0)
				pylon.rotation.z = _rng.randf_range(0.15, 0.4)
				for k in 4:
					var strut := Toon.shape(root, "box", Vector3(2.6, 0.18, 0.18), rust, Vector3(0, h * (0.2 + k * 0.18), 0), 0.0)
					strut.rotation.z = pylon.rotation.z + (0.6 if k % 2 == 0 else -0.6)
				_add_box_collider(ruins, root, Vector3(1.0, h, 1.0), Vector3(0, h * 0.45, 0), pylon.rotation)
			1: # broken wall
				var segs := _rng.randi_range(3, 5)
				for k in segs:
					var hh := _rng.randf_range(1.2, 5.0)
					var wall := Toon.shape(root, "box", Vector3(2.2, hh, 0.7), concrete, Vector3(k * 2.25 - segs, hh * 0.5 - 0.2, 0), 0.0)
					wall.rotation.z = _rng.randf_range(-0.05, 0.05)
					_add_box_collider(ruins, root, Vector3(2.2, hh, 0.7), wall.position, wall.rotation)
			2: # collapsed arch
				for side in [-1.0, 1.0]:
					var col := Toon.shape(root, "box", Vector3(1.4, 6.0, 1.4), concrete, Vector3(side * 3.0, 2.8, 0), 0.0)
					_add_box_collider(ruins, root, Vector3(1.4, 6.0, 1.4), col.position, col.rotation)
				var lintel := Toon.shape(root, "box", Vector3(8.0, 1.2, 1.5), concrete, Vector3(1.0, 0.5, 2.2), 0.0)
				lintel.rotation = Vector3(0.1, 0.3, 0.15)
				_add_box_collider(ruins, root, Vector3(8.0, 1.2, 1.5), lintel.position, lintel.rotation)
			3: # husk of a giant droid, half-buried
				var torso := Toon.shape(root, "box", Vector3(4.5, 3.5, 3.2), rust, Vector3(0, 1.0, 0), 0.0)
				torso.rotation = Vector3(0.35, 0, 0.25)
				var head := Toon.shape(root, "box", Vector3(2.0, 1.6, 1.8), rust.darkened(0.2), Vector3(2.6, 0.4, -1.5), 0.0)
				head.rotation = Vector3(0.6, 0.4, 0.9)
				Toon.shape(root, "box", Vector3(1.4, 0.2, 0.08), Color(0.08, 0.02, 0.02), Vector3(2.7, 0.75, -2.35), 0.0).rotation = head.rotation
				var arm := Toon.shape(root, "box", Vector3(1.0, 1.0, 5.0), rust.darkened(0.1), Vector3(-2.8, 0.2, 1.5), 0.0)
				arm.rotation = Vector3(0.1, 0.5, 0.2)
				_add_box_collider(ruins, root, Vector3(4.5, 3.5, 3.2), torso.position, torso.rotation)
		Toon.apply_surface(root, "rusty_metal" if kind != 1 and kind != 2 else "rock", 0.4 if kind == 0 or kind == 3 else 0.0, 0.85, 0.4)
		placed += 1


func _add_box_collider(body: StaticBody3D, root: Node3D, size: Vector3, pos: Vector3, rot: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	body.add_child(cs)
	cs.global_transform = root.global_transform * Transform3D(Basis.from_euler(rot), pos)


func _set_glows(level: float, mats: Array[ShaderMaterial], color: Color) -> void:
	for m in mats:
		m.set_shader_parameter("glow_color", color * level)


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
		# (materials get the rusty metal texture below)
		cs.shape = sph
		cs.position = center
		heaps.add_child(cs)
		placed += 1
	Toon.apply_surface(heaps, "rusty_metal", 0.5, 0.8, 0.8)


## Real scanned trees, rocks and shrubs (Poly Haven, CC0), scattered over the map.
func _scatter_trees_and_rocks() -> void:
	var colliders := StaticBody3D.new()
	colliders.name = "TreeAndRockCollision"
	add_child(colliders)

	var tree_parts := _load_model_parts("res://assets/models/jacaranda_tree.glb")
	var dead_parts := _load_model_parts("res://assets/models/dead_tree_trunk_02.glb")
	var shrub_parts := _load_model_parts("res://assets/models/shrub_04.glb")
	var stump_parts := _load_model_parts("res://assets/models/tree_stump_01.glb")
	var rock_parts := _load_model_parts("res://assets/models/rock_07.glb")
	rock_parts.append_array(_load_model_parts("res://assets/models/rock_moss_set_01.glb"))

	var trees: Array[Transform3D] = []
	var dead: Array[Transform3D] = []
	var shrubs: Array[Transform3D] = []
	var stumps: Array[Transform3D] = []
	var tries := 0
	while trees.size() + dead.size() < tree_count and tries < tree_count * 20:
		tries += 1
		var x := _rng.randf_range(-_half * 0.85, _half * 0.85)
		var z := _rng.randf_range(-_half * 0.85, _half * 0.85)
		var h := get_height(x, z)
		if h < water_level + 1.2 or get_normal(x, z).y < 0.88 or Vector2(x, z).length() < 18.0:
			continue
		# Trees grow in loose forests.
		if _noise.get_noise_2d(x * 3.0 + 500.0, z * 3.0) < -0.05:
			continue
		var s := _rng.randf_range(0.8, 1.25)
		var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(x, h - 0.1, z))
		if _rng.randf() < 0.5:
			dead.append(xf)
		else:
			trees.append(xf)
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.35 * s
		cyl.height = 4.0 * s
		cs.shape = cyl
		cs.position = Vector3(x, h + 2.0 * s, z)
		colliders.add_child(cs)
		# Shrubs and stumps around the trees
		for k in _rng.randi_range(0, 2):
			var sx := x + _rng.randf_range(-4.0, 4.0)
			var sz := z + _rng.randf_range(-4.0, 4.0)
			var ss := _rng.randf_range(0.7, 1.3)
			var sxf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(ss, ss, ss)),
					Vector3(sx, get_height(sx, sz) - 0.05, sz))
			if _rng.randf() < 0.85:
				shrubs.append(sxf)
			else:
				stumps.append(sxf)

	var rocks: Array[Transform3D] = []
	for k in rock_count:
		var x := _rng.randf_range(-_half * 0.85, _half * 0.85)
		var z := _rng.randf_range(-_half * 0.85, _half * 0.85)
		if Vector2(x, z).length() < 16.0:
			continue
		var h := get_height(x, z)
		var s := _rng.randf_range(0.6, 2.5)
		var basis := Basis.from_euler(Vector3(_rng.randf() * 0.3, _rng.randf() * TAU, _rng.randf() * 0.3))
		rocks.append(Transform3D(basis.scaled(Vector3(s, s, s)), Vector3(x, h - 0.15 * s, z)))
		if s > 1.4:
			var cs := CollisionShape3D.new()
			var sph := SphereShape3D.new()
			sph.radius = s * 0.6
			cs.shape = sph
			cs.position = Vector3(x, h + 0.1 * s, z)
			colliders.add_child(cs)

	_add_model_instances("Trees", tree_parts, trees, 260.0)
	_add_model_instances("DeadTrees", dead_parts, dead, 260.0)
	_add_model_instances("Shrubs", shrub_parts, shrubs, 90.0)
	_add_model_instances("Stumps", stump_parts, stumps, 90.0)
	# Rocks: spread the instances over the different rock shapes.
	for i in rock_parts.size():
		var mine: Array[Transform3D] = []
		for k in range(i, rocks.size(), rock_parts.size()):
			mine.append(rocks[k])
		_add_model_instances("Rocks%d" % i, [rock_parts[i]], mine, 200.0)


## Loads a .glb model and returns its meshes, each as [mesh, transform],
## moved so the mesh sits centered on its origin with its base at y = 0.
func _load_model_parts(path: String) -> Array:
	var parts := []
	var scene: PackedScene = load(path)
	if scene == null:
		push_warning("Missing model: " + path)
		return parts
	var root := scene.instantiate()
	_collect_meshes(root, Transform3D.IDENTITY, parts)
	root.free()
	return parts


func _collect_meshes(node: Node, parent_xf: Transform3D, out: Array) -> void:
	var xf := parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh:
		var mesh: Mesh = (node as MeshInstance3D).mesh
		var aabb := xf * mesh.get_aabb()
		var center := aabb.get_center()
		var fix := Transform3D(Basis(), Vector3(-center.x, -aabb.position.y, -center.z))
		out.append([mesh, fix * xf])
	for c in node.get_children():
		_collect_meshes(c, xf, out)


func _add_model_instances(node_name: String, parts: Array, transforms: Array[Transform3D], view_dist: float) -> void:
	if transforms.is_empty():
		return
	for part in parts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part[0]
		mm.instance_count = transforms.size()
		for k in transforms.size():
			mm.set_instance_transform(k, transforms[k] * part[1])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = node_name
		mmi.multimesh = mm
		mmi.visibility_range_end = view_dist
		add_child(mmi)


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
