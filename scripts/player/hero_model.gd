class_name HeroModel
extends Node3D
## The hero's real 3D body: Jonathan's own design (long blonde hair, black
## samurai armor, baggy black pants, swords at the hip), generated as a
## textured 3D model with TRELLIS and rigged for this game. It is moved by
## motion-captured animations (Quaternius Universal Animation Library, CC0),
## with a katana held in the right hand.
##
## Both files are imported with Godot's humanoid retargeting (see the bone maps
## next to them), so any animation made for one humanoid plays on the other.
## player.gd asks for an animation with play() and never moves bones itself.
## To swap in another rigged human later, give it a bone map the same way and
## change MODEL_PATH.

const MODEL_PATH := "res://assets/characters/hero_samurai.glb"
## The older MakeHuman body, kept as a fallback. It has a face rig, separate
## hair and clothes, so it gets the spiky hair, scar and armor pieces.
const MAKEHUMAN_PATH := "res://assets/characters/hero.glb"
const ANIMATIONS_PATH := "res://assets/characters/ual_mannequin.glb"
const HEIGHT_SCALE := 1.0 ## the model is already about 6 ft tall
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
var armor: SamuraiArmor
var _clothes: Array[StandardMaterial3D] = []
var _own_outfit := true ## his armor, hair and hip swords are part of the model


## Loads the model. Returns false when the model file is missing, so the
## player can fall back to the simple placeholder body.
func setup() -> bool:
	var path := MODEL_PATH
	if not ResourceLoader.exists(path):
		path = MAKEHUMAN_PATH
		_own_outfit = false
	if not ResourceLoader.exists(path) or not ResourceLoader.exists(ANIMATIONS_PATH):
		return false
	var scene: Node3D = (load(path) as PackedScene).instantiate()
	scene.rotation.y = PI # the file faces +Z; Godot's forward is -Z
	scene.scale = Vector3.ONE * (HEIGHT_SCALE if _own_outfit else 1.05)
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
	_polish_materials(scene)
	if not _own_outfit:
		set_expression(SMIRK)
		_add_hair_and_scar()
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


## Sets the face's expression shapes (0 to 1 each). Shapes not listed go back to 0.
func set_expression(shapes: Dictionary) -> void:
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_blend_shape_count():
			mesh.set_blend_shape_value(i, shapes.get(String(mesh.mesh.get_blend_shape_name(i)), 0.0))


## Lifelike shading: light glows softly through the skin (subsurface
## scattering), a natural soft sheen on the face, wet-looking eyes, matte
## cloth, and hair that renders from both sides.
func _polish_materials(scene: Node) -> void:
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var src := mesh.mesh.surface_get_material(0) as StandardMaterial3D
		if src == null:
			continue
		var mat: StandardMaterial3D = src.duplicate()
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var part := String(mesh.name)
		if _own_outfit:
			# One textured mesh: skin, blonde hair, lacquered armor and cloth.
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED # thin hair strands show from both sides
			mat.roughness = 0.62
			mat.metallic = 0.0
			mat.metallic_specular = 0.4
			mat.rim_enabled = true
			mat.rim = 0.15
			mat.rim_tint = 0.6
		elif part == "body":
			mat.subsurf_scatter_enabled = true
			mat.subsurf_scatter_skin_mode = true
			mat.subsurf_scatter_strength = 0.35
			mat.roughness = 0.58
			mat.albedo_color = Color(0.92, 0.82, 0.76) # warmer, less washed out in bright sun
			mat.metallic_specular = 0.35
		elif part == "eyes":
			mat.roughness = 0.08
			mat.albedo_color = Color(0.85, 0.85, 0.85)
			mat.clearcoat_enabled = true
			mat.clearcoat = 0.6
		elif part.contains("hair"):
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.roughness = 0.72
			mat.metallic_specular = 0.22
			mat.albedo_color = Color(0.8, 0.8, 0.8)
			mat.alpha_scissor_threshold = 0.4
		elif part in ["eyelashes01", "eyebrow002", "teeth_front", "tongue01"]:
			pass
		else:
			mat.roughness = 0.88 # clothes and boots
			_clothes.append(mat)
		mesh.set_surface_override_material(0, mat)


## Puts the Shadow Clan Armor on (or takes it off). His clothes underneath
## turn black to match.
func wear_armor(on: bool) -> void:
	if _own_outfit:
		return # he already wears his black samurai armor; the item adds protection only
	if on and armor == null:
		armor = SamuraiArmor.build(skeleton)
	if armor:
		armor.set_shown(on)
	for mat in _clothes:
		mat.albedo_color = Color(0.22, 0.22, 0.24) if on else Color.WHITE


func _bone_attachment(bone: String) -> BoneAttachment3D:
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	skeleton.add_child(att)
	return att


func _add_hair_and_scar() -> void:
	# The model's own short hair stays underneath as a base.
	var head := _bone_attachment(HEAD_BONE)
	SpikyHair.build(head)
	# A small crossed scar on his left cheek.
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for t in 48:
		for w in 3:
			var a := 8 + t
			img.set_pixel(a, 10 + int(t * 0.9) + w - 1, Color(0.5, 0.13, 0.11, 1.0))
			if t > 14 and t < 40:
				img.set_pixel(a, 52 - int(t * 0.8) + w - 1, Color(0.5, 0.13, 0.11, 0.9))
	var scar := Decal.new()
	scar.name = "Scar"
	scar.texture_albedo = ImageTexture.create_from_image(img)
	scar.size = Vector3(0.04, 0.12, 0.04) # projected straight back onto the cheek
	scar.position = Vector3(0.058, 0.005, 0.1)
	scar.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	scar.upper_fade = 0.0
	scar.lower_fade = 0.0
	head.add_child(scar)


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
