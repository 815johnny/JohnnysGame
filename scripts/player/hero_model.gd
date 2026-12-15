class_name HeroModel
extends Node3D
## The hero's real 3D body: a realistic rigged human (made from CC0 MakeHuman
## parts), moved by motion-captured animations (Quaternius Universal Animation
## Library, CC0), with a katana held in the right hand.
##
## Both files are imported with Godot's humanoid retargeting (see the bone maps
## next to them), so any animation made for one humanoid plays on the other.
## player.gd asks for an animation with play() and never moves bones itself.
## To swap in another rigged human later, give it a bone map the same way and
## change MODEL_PATH.

const MODEL_PATH := "res://assets/characters/hero.glb"
const ANIMATIONS_PATH := "res://assets/characters/ual_mannequin.glb"
const HEIGHT_SCALE := 1.05 ## about 6 ft tall
const HAND_BONE := "RightHand"
const HEAD_BONE := "Head"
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
	if not ResourceLoader.exists(MODEL_PATH) or not ResourceLoader.exists(ANIMATIONS_PATH):
		return false
	var scene: Node3D = (load(MODEL_PATH) as PackedScene).instantiate()
	scene.rotation.y = PI # the file faces +Z; Godot's forward is -Z
	scene.scale = Vector3.ONE * HEIGHT_SCALE
	add_child(scene)
	skeleton = scene.get_node("%GeneralSkeleton")
	# Borrow the animation library from the animations file.
	var source: Node = (load(ANIMATIONS_PATH) as PackedScene).instantiate()
	var library: AnimationLibrary = source.get_node("AnimationPlayer").get_animation_library("").duplicate(true)
	source.free()
	anim = AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	scene.add_child(anim)
	anim.root_node = NodePath("..")
	anim.add_animation_library("", library)
	for anim_name in LOOPS:
		if anim.has_animation(anim_name):
			anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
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


func _bone_attachment(bone: String) -> BoneAttachment3D:
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	skeleton.add_child(att)
	return att


func _add_katana() -> void:
	# The grip sits in the right fist.
	var hand := _bone_attachment(HAND_BONE)
	katana = Node3D.new()
	katana.name = "Katana"
	katana.position = Vector3(0.0, 0.085, 0.0)
	# The sword is built along +Z. In this skeleton the fist's thumb side is +X,
	# so point it there, tipped a little toward the fingers so it rests lower.
	katana.basis = Basis.looking_at(-Vector3(1.0, 0.3, 0.0).normalized(), Vector3(0, 0, 1))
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
