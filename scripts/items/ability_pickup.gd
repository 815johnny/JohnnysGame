class_name AbilityPickup
extends Area3D
## A glowing item lying in the world. Touch it to learn a new move.
## Set `ability_id` to one of the ids listed in GameState.ABILITIES.
## A tall beam of light marks it so you can spot it from far away.

@export var ability_id := "glide"

var _visual: Node3D
var _time := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2 # only the player
	monitoring = true
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.2
	cs.shape = sph
	cs.position.y = 1.0
	add_child(cs)
	body_entered.connect(_on_body_entered)

	var info: Dictionary = GameState.ABILITIES.get(ability_id, {})
	var color: Color = info.get("color", Color.WHITE)

	_visual = Node3D.new()
	_visual.position.y = 1.1
	add_child(_visual)
	if ability_id == "glide":
		var f := Toon.shape(_visual, "prism", Vector3(0.9, 0.3, 0.5), color, Vector3.ZERO, 0.02)
		f.rotation.x = -0.4
	elif ability_id == "shadow_armor":
		# A small black cuirass with shoulder plates, resting on a stone plinth.
		for i in 5:
			var ring := Toon.shape(_visual, "cylinder", Vector3(0.5 - i * 0.02, 0.09, 0.52 - i * 0.02),
					Color(0.04, 0.04, 0.045), Vector3(0, 0.18 - i * 0.085, 0), 0.0)
			ring.scale.z = 0.72
		for side in [-1.0, 1.0]:
			var sode := Toon.shape(_visual, "box", Vector3(0.24, 0.03, 0.3), Color(0.04, 0.04, 0.045),
					Vector3(0.33 * side, 0.2, 0), 0.0)
			sode.rotation.z = -0.5 * side
		Toon.shape(self, "box", Vector3(1.0, 0.45, 0.8), Color(0.35, 0.33, 0.3), Vector3(0, 0.22, 0), 0.0)
	else:
		var gem := Toon.shape(_visual, "sphere", Vector3(0.55, 0.55, 0), color, Vector3.ZERO, 0.02)
		var low := SphereMesh.new() # chunky, gem-like
		low.radius = 0.3
		low.height = 0.7
		low.radial_segments = 6
		low.rings = 3
		gem.mesh = low
	Toon.set_flash(_visual, 0.35, color)

	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 2.0
	light.omni_range = 5.0
	light.position.y = 1.2
	add_child(light)

	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.25
	cyl.bottom_radius = 0.25
	cyl.height = 40.0
	cyl.cap_top = false
	cyl.cap_bottom = false
	beam.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color, 0.25)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = mat
	beam.position.y = 20.0
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)


func _process(delta: float) -> void:
	_time += delta
	_visual.rotation.y += 1.5 * delta
	_visual.position.y = 1.1 + sin(_time * 2.0) * 0.15


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		GameState.unlock(ability_id)
		queue_free()
