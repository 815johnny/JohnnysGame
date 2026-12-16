class_name KiBlast
extends Node3D
## A ball of Ki energy fired by the hero. Flies straight, hits the first
## droid it touches, and (with the Ki Burst upgrade) explodes for splash damage.

var direction := Vector3.FORWARD
var speed := 32.0
var damage := 12.0
var splash_radius := 0.0 ## 0 = no explosion
var size := 0.35
var color := Color(0.45, 0.9, 1.0)
var life := 1.4
var pierce := false ## Ki waves from the blade pass through enemies

var _hit: Array = []


func _ready() -> void:
	var core := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = size
	s.height = size * 2.0
	core.mesh = s
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 1, 1)
	core.material_override = mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core)
	var aura := MeshInstance3D.new()
	var a := SphereMesh.new()
	a.radius = size * 1.8
	a.height = size * 3.6
	aura.mesh = a
	var amat := StandardMaterial3D.new()
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amat.albedo_color = Color(color, 0.45)
	amat.emission_enabled = true
	amat.emission = color
	aura.material_override = amat
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(aura)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.5
	light.omni_range = 4.0
	add_child(light)


func _physics_process(delta: float) -> void:
	life -= delta
	var from := global_position
	var to := from + direction * speed * delta
	# Hit the ground, a tree or a rock?
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = hit["position"]
		_explode()
		return
	global_position = to
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.is_alive() or _hit.has(e):
			continue
		var center: Vector3 = e.global_position + Vector3.UP * e.lock_height * 0.5
		if center.distance_to(global_position) <= size + e.radius + 0.3:
			_hit.append(e)
			e.take_hit(damage, direction * 4.0, 15.0)
			if not pierce:
				_explode()
				return
	if life <= 0.0:
		_explode()


func _explode() -> void:
	if splash_radius > 0.0:
		for e in get_tree().get_nodes_in_group("enemies"):
			if not e.is_alive() or _hit.has(e):
				continue
			if e.global_position.distance_to(global_position) <= splash_radius + e.radius:
				var push: Vector3 = (e.global_position - global_position).normalized() * 6.0
				e.take_hit(damage * 0.7, push, 30.0)
	var r := maxf(splash_radius, size * 2.0)
	var fx := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	fx.mesh = s
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color, 0.6)
	fx.material_override = mat
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(fx)
	fx.global_position = global_position
	fx.scale = Vector3.ONE * 0.2
	var tw := fx.create_tween().set_parallel()
	tw.tween_property(fx, "scale", Vector3.ONE * r, 0.25)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.25)
	tw.chain().tween_callback(fx.queue_free)
	queue_free()
