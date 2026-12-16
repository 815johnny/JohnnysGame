class_name HeroModel
extends Node3D
## The hero's 3D body: a placeholder for now. An athletic, 6 ft male body
## (made from CC0 MakeHuman parts) shown in plain black until his real look is
## designed. He holds a katana in his right hand and carries two more sheathed
## swords on his left hip for later updates. He is moved by motion-captured
## animations (Quaternius Universal Animation Library, CC0).
##
## Both files are imported with Godot's humanoid retargeting (see the bone maps
## next to them), so any animation made for one humanoid plays on the other.
## player.gd asks for an animation with play() and never moves bones itself.
## To swap in his real model, give it a bone map the same way and change
## MODEL_PATH.

const MODEL_PATH := "res://assets/characters/hero.glb"
const ANIMATIONS_PATH := "res://assets/characters/ual_mannequin.glb"
const HEIGHT_SCALE := 1.05 ## about 6 ft tall
const PLACEHOLDER_BLACK := Color(0.06, 0.06, 0.065)
const HAND_BONE := "RightHand"
const HEAD_BONE := "Head"
## Animations that should repeat while they play.
const LOOPS := ["Idle", "Walk", "Jog_Fwd", "Sprint", "Jump", "Sword_Idle",
		"Swim_Fwd", "Swim_Idle", "Crouch_Idle", "Spell_Simple_Idle"]

## A determined look: brows set low, eyes narrowed a little, mouth pressed firm.
const DETERMINED := {
	"browDownLeft": 0.55, "browDownRight": 0.55,
	"eyeSquintLeft": 0.3, "eyeSquintRight": 0.3,
	"cheekSquintLeft": 0.1, "cheekSquintRight": 0.1,
	"mouthPressLeft": 0.45, "mouthPressRight": 0.45,
	"mouthFrownLeft": 0.12, "mouthFrownRight": 0.12,
}
## His usual look: intense low brows, sharp narrowed eyes and a confident
## half smirk.
const SMIRK := {
	"browDownLeft": 0.65, "browDownRight": 0.65,
	"eyeSquintLeft": 0.4, "eyeSquintRight": 0.4,
	"cheekSquintLeft": 0.25, "cheekSquintRight": 0.05,
	"mouthSmileLeft": 0.45, "mouthSmileRight": 0.12,
	"mouthPressLeft": 0.1, "mouthPressRight": 0.25,
}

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
	_make_placeholder_black(scene)
	_add_katana()
	_add_hip_swords()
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


## Sets the face's expression shapes (0 to 1 each). Shapes not listed go back to 0.
func set_expression(shapes: Dictionary) -> void:
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_blend_shape_count():
			mesh.set_blend_shape_value(i, shapes.get(String(mesh.mesh.get_blend_shape_name(i)), 0.0))


## Placeholder look: every part (skin, eyes, hair, clothes) in plain matte
## black, so only his shape and movement show until his real look is made.
func _make_placeholder_black(scene: Node) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = PLACEHOLDER_BLACK
	mat.roughness = 0.6
	mat.metallic_specular = 0.35
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var part := String(mesh.name)
		if part.contains("eyelash") or part.contains("eyebrow"):
			mesh.visible = false # flat cards that would show as black squares
			continue
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, mat)


## The Shadow Clan Armor item only adds protection for now (see player.gd);
## it has no look on the placeholder body.
func wear_armor(_on: bool) -> void:
	pass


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


## Two sheathed katanas through his belt on the left hip, grips forward and
## tips angled down toward the back. They are for later updates (more
## weapons); for now they are just carried.
func _add_hip_swords() -> void:
	var hips := _bone_attachment("Hips")
	var holder := Node3D.new()
	hips.add_child(holder)
	# Place them in the body's rest space (faces +Z, +X is his left side).
	holder.transform = skeleton.get_bone_global_rest(skeleton.find_bone("Hips")).affine_inverse()
	for k in 2:
		var sword := Node3D.new()
		sword.name = "HipSword%d" % (k + 1)
		holder.add_child(sword)
		sword.position = Vector3(0.17 + k * 0.03, 0.97 - k * 0.025, 0.03 - k * 0.04)
		sword.rotation_order = EULER_ORDER_YXZ
		sword.rotation = Vector3(-0.45 - k * 0.06, 0.1, 0.0)
		Toon.shape(sword, "box", Vector3(0.03, 0.034, 0.24), PLACEHOLDER_BLACK, Vector3(0, 0, 0.2), 0.0)
		var guard := Toon.shape(sword, "cylinder", Vector3(0.075, 0.012, 0.075), Color(0.12, 0.12, 0.12), Vector3(0, 0, 0.075), 0.0)
		guard.rotation.x = PI * 0.5
		Toon.shape(sword, "box", Vector3(0.03, 0.04, 0.74), PLACEHOLDER_BLACK, Vector3(0, 0, -0.3), 0.0)
