class_name HeroModel
extends Node3D
## The hero's real 3D body: a rigged human with motion-captured animations
## (Quaternius Universal Animation Library, CC0), black hair and a katana
## held in the right hand.
##
## player.gd asks for an animation with play() and never moves bones itself.
## To swap in another rigged model later, change MODEL_PATH (it must have the
## same skeleton) and the bone names below.

const MODEL_PATH := "res://assets/characters/ual_mannequin.glb"
const HAND_BONE := "DEF-hand.R"
const HEAD_BONE := "DEF-head"
## Animations that should repeat while they play.
const LOOPS := ["Idle", "Walk", "Jog_Fwd", "Sprint", "Jump", "Sword_Idle",
		"Swim_Fwd", "Swim_Idle", "Crouch_Idle", "Spell_Simple_Idle"]

var anim: AnimationPlayer
var skeleton: Skeleton3D
var katana: Node3D
var blade: MeshInstance3D
var current := ""


## Loads the model. Returns false when the model file is missing, so the
## player can fall back to the simple placeholder body.
func setup() -> bool:
	if not ResourceLoader.exists(MODEL_PATH):
		return false
	var scene: Node3D = (load(MODEL_PATH) as PackedScene).instantiate()
	scene.rotation.y = PI # the file faces +Z; Godot's forward is -Z
	add_child(scene)
	anim = scene.get_node("AnimationPlayer")
	skeleton = scene.get_node("Rig/Skeleton3D")
	for anim_name in LOOPS:
		if anim.has_animation(anim_name):
			anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	_dress(scene)
	_add_hair()
	_add_katana()
	play("Idle", 0.0)
	return true


## Plays an animation, cross-fading from the current one over `blend` seconds.
## `speed` scales its speed. If it is already playing it just carries on,
## unless `from` is given: then it starts again that many seconds in.
func play(anim_name: String, blend: float = 0.15, speed: float = 1.0, from: float = -1.0) -> void:
	anim.speed_scale = speed
	if anim_name == current and from < 0.0:
		return
	anim.play(anim_name, blend)
	if from > 0.0:
		anim.seek(from, true)
	current = anim_name


## Restarts an animation even if it is already playing (for combo hits).
func restart(anim_name: String, blend: float = 0.08, speed: float = 1.0, from: float = 0.0) -> void:
	current = ""
	play(anim_name, blend, speed, maxf(from, 0.001))


func _dress(scene: Node) -> void:
	# Dark, slightly worn fabric over the body; matte so it reads as cloth.
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var mat := Toon.material(Color(0.13, 0.135, 0.15), 0.0)
		mat.set_shader_parameter("roughness", 0.85)
		mat.set_shader_parameter("specular_amount", 0.25)
		mat.set_shader_parameter("sheen", 0.2)
		mesh.material_override = mat


func _bone_attachment(bone: String) -> BoneAttachment3D:
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	skeleton.add_child(att)
	return att


func _add_hair() -> void:
	# Black hair: a close cap, side-swept bangs and a small tied tail.
	var head := _bone_attachment(HEAD_BONE)
	var hair := Node3D.new()
	hair.name = "Hair"
	head.add_child(hair)
	var c := Color(0.03, 0.03, 0.035)
	var cap := Toon.shape(hair, "sphere", Vector3(0.215, 0.2, 0), c, Vector3(0, 0.165, -0.018), 0.0)
	cap.scale = Vector3(1.0, 0.8, 1.12)
	var crown := Toon.shape(hair, "sphere", Vector3(0.2, 0.2, 0), c, Vector3(0, 0.12, -0.05), 0.0)
	crown.scale = Vector3(1.0, 0.9, 0.95)
	# side-swept bangs falling over one brow
	var bang := Toon.shape(hair, "box", Vector3(0.13, 0.035, 0.022), c, Vector3(-0.015, 0.19, 0.088), 0.0)
	bang.rotation = Vector3(-0.35, 0, 0.42)
	var bang2 := Toon.shape(hair, "box", Vector3(0.06, 0.03, 0.02), c, Vector3(0.05, 0.205, 0.085), 0.0)
	bang2.rotation = Vector3(-0.4, 0, 0.2)
	# small tied tail at the back
	Toon.shape(hair, "cylinder", Vector3(0.035, 0.025, 0.035), Color(0.25, 0.17, 0.1), Vector3(0, 0.15, -0.125), 0.0).rotation.x = 1.2
	var tail := Toon.shape(hair, "capsule", Vector3(0.045, 0.17, 0), c, Vector3(0, 0.08, -0.14), 0.0)
	tail.rotation.x = 0.3
	Toon.set_param(hair, "roughness", 0.55)
	Toon.set_param(hair, "sheen", 0.3)


func _add_katana() -> void:
	# The grip sits in the right fist; the blade runs along the hand's Z axis.
	var hand := _bone_attachment(HAND_BONE)
	katana = Node3D.new()
	katana.name = "Katana"
	katana.position = Vector3(0.0, 0.085, 0.0)
	katana.rotation.x = -0.3 # tip tilted a little toward the fingers, so it rests lower
	hand.add_child(katana)
	Toon.shape(katana, "box", Vector3(0.032, 0.036, 0.25), Color(0.08, 0.07, 0.08), Vector3(0, 0, 0.04), 0.0)
	var guard := Toon.shape(katana, "cylinder", Vector3(0.09, 0.014, 0.09), Color(0.45, 0.38, 0.22), Vector3(0, 0, 0.17), 0.0)
	guard.rotation.x = PI * 0.5
	blade = Toon.shape(katana, "box", Vector3(0.007, 0.03, 0.72), Color(0.82, 0.85, 0.88), Vector3(0, 0.003, 0.53), 0.0)
	var tip := Toon.shape(katana, "prism", Vector3(0.03, 0.065, 0.007), Color(0.82, 0.85, 0.88), Vector3(0, 0.003, 0.92), 0.0)
	tip.rotation = Vector3(PI * 0.5, 0, PI * 0.5)
	var mat: ShaderMaterial = blade.material_override
	mat.set_shader_parameter("roughness", 0.18)
	mat.set_shader_parameter("metallic", 1.0)
	(tip.material_override as ShaderMaterial).set_shader_parameter("metallic", 1.0)
