class_name SamuraiArmor
extends Node3D
## The Shadow Clan Armor: matte black lacquered samurai-style armor (no helmet),
## built from plates and attached to the hero's bones so it moves with him.
##
## Pieces are placed in the skeleton's rest pose (a T-pose, facing +Z, with
## +X on his left, sizes in meters) and then re-expressed relative to the
## bone each one follows.

const LACQUER := Color(0.035, 0.035, 0.04)
const CORD := Color(0.07, 0.065, 0.065)
const CLOTH := Color(0.045, 0.042, 0.045)

var _skeleton: Skeleton3D
var _attach := {} ## bone name -> BoneAttachment3D


static func build(skeleton: Skeleton3D) -> SamuraiArmor:
	var armor := SamuraiArmor.new()
	armor.name = "SamuraiArmor"
	armor._skeleton = skeleton
	skeleton.add_child(armor)
	armor._build()
	return armor


func _build() -> void:
	_cuirass()
	_sash()
	_skirt()
	for side in [1.0, -1.0]:
		_shoulder_plate(side)
		_forearm_guard(side)
		_shin_guard(side)


# ---------------------------------------------------------------- pieces

func _cuirass() -> void:
	# Rows of lacquered plates around the chest and belly, laced together.
	for i in 7:
		var y := 1.40 - i * 0.048
		var bone := "UpperChest" if y > 1.15 else "Spine"
		var rx := 0.2 - maxf(0.0, (y - 1.32)) * 0.35
		_ring(bone, Vector3(0, y, -0.01), rx, 0.152, 0.052, LACQUER)
		for k in 5: # lacing knots across the front
			var x := -0.1 + k * 0.05
			_piece(bone, "box", Vector3(0.012, 0.03, 0.01), CORD, Vector3(x, y, 0.145))
	# Shoulder straps and a collar band.
	for side in [1.0, -1.0]:
		_piece("UpperChest", "box", Vector3(0.07, 0.025, 0.25), LACQUER, Vector3(0.11 * side, 1.445, -0.02))
	_ring("UpperChest", Vector3(0, 1.455, -0.01), 0.085, 0.075, 0.03, LACQUER)


func _sash() -> void:
	# Cloth belt with a knot at the front and torn tails flowing behind.
	_ring("Hips", Vector3(0, 0.99, -0.01), 0.195, 0.152, 0.075, CLOTH)
	_piece("Hips", "sphere", Vector3(0.07, 0.06, 0), CLOTH, Vector3(0.07, 0.99, 0.13))
	for i in 3:
		var tail := _piece("Hips", "box", Vector3(0.05 + i * 0.012, 0.3 + i * 0.12, 0.008), CLOTH,
				Vector3(-0.05 + i * 0.06, 0.82 - i * 0.06, -0.17 - i * 0.012))
		tail.rotation = Vector3(-0.18 - i * 0.04, 0.1 * (i - 1), 0.05 * (i - 1))
	var front_tail := _piece("Hips", "box", Vector3(0.04, 0.2, 0.008), CLOTH, Vector3(0.09, 0.88, 0.145))
	front_tail.rotation = Vector3(0.12, 0, 0.1)


func _skirt() -> void:
	# Hanging plate panels around the hips. The front and side panels follow
	# the thighs so the legs don't push through them when running.
	var panels := [
		# [bone, angle around the body (0 = front), rows]
		["LeftUpperLeg", 0.45, 4], ["RightUpperLeg", -0.45, 4],
		["LeftUpperLeg", 1.45, 3], ["RightUpperLeg", -1.45, 3],
		["Hips", PI, 4],
	]
	for p in panels:
		var ang: float = p[1]
		var dir := Vector3(sin(ang), 0, cos(ang))
		for r in int(p[2]):
			var y := 0.95 - r * 0.068
			var radius := 0.19 + r * 0.018 # flares out as it goes down
			var plate := _piece(p[0], "box", Vector3(0.17, 0.07, 0.014), LACQUER,
					Vector3(0, y, -0.015) + dir * radius)
			plate.rotation_order = EULER_ORDER_YXZ
			plate.rotation = Vector3(0.22, ang, 0)
			_piece(p[0], "box", Vector3(0.15, 0.008, 0.004), CORD,
					Vector3(0, y + 0.02, -0.015) + dir * (radius + 0.009)).rotation = Vector3(0, ang, 0)


func _shoulder_plate(side: float) -> void:
	# Big layered plates hanging over each upper arm (on top in the T-pose,
	# which is the outside of the arm when it hangs down).
	var bone := "LeftUpperArm" if side > 0 else "RightUpperArm"
	for r in 6:
		var x := (0.17 + r * 0.045) * side
		var plate := _piece(bone, "box", Vector3(0.05, 0.014, 0.23 + r * 0.006), LACQUER,
				Vector3(x, 1.455 + r * 0.004, 0.02))
		plate.rotation = Vector3(0, 0, -0.25 * side)
		_piece(bone, "box", Vector3(0.008, 0.006, 0.2), CORD, Vector3(x - 0.018 * side, 1.465 + r * 0.004, 0.02))


func _forearm_guard(side: float) -> void:
	# Black sleeve with small plates on the back of the forearm.
	var bone := "LeftLowerArm" if side > 0 else "RightLowerArm"
	var sleeve := _piece(bone, "cylinder", Vector3(0.1, 0.22, 0.085), CLOTH, Vector3(0.55 * side, 1.38, 0.02))
	sleeve.rotation.z = PI * 0.5
	for k in 4:
		var plate := _piece(bone, "box", Vector3(0.045, 0.01, 0.06), LACQUER,
				Vector3((0.47 + k * 0.05) * side, 1.425, 0.02))
		plate.rotation.z = 0.08 * side


func _shin_guard(side: float) -> void:
	# Splinted shin guards tied on at the top and bottom.
	var bone := "LeftLowerLeg" if side > 0 else "RightLowerLeg"
	var cx := 0.155 * side
	for k in 5:
		var a := (k - 2) * 0.42
		var plate := _piece(bone, "box", Vector3(0.028, 0.3, 0.012), LACQUER,
				Vector3(cx + sin(a) * 0.065, 0.29, 0.03 + cos(a) * 0.065))
		plate.rotation.y = a
	for y in [0.42, 0.16]:
		_ring(bone, Vector3(cx, y, 0.025), 0.07, 0.07, 0.022, CORD)
	_ring(bone, Vector3(cx, 0.47, 0.025), 0.075, 0.08, 0.05, LACQUER) # knee guard band


# ---------------------------------------------------------------- helpers

## Adds a shape placed in skeleton rest space, attached to `bone`.
func _piece(bone: String, kind: String, size: Vector3, color: Color, pos: Vector3) -> MeshInstance3D:
	var holder := Node3D.new()
	_bone_node(bone).add_child(holder)
	var rest := _skeleton.get_bone_global_rest(_skeleton.find_bone(bone))
	holder.transform = rest.affine_inverse()
	var mi := Toon.shape(holder, kind, size, color, pos, 0.0)
	var mat: ShaderMaterial = mi.material_override
	if color == LACQUER:
		mat.set_shader_parameter("roughness", 0.55)
		mat.set_shader_parameter("specular_amount", 0.3)
	else:
		mat.set_shader_parameter("roughness", 0.9)
		mat.set_shader_parameter("specular_amount", 0.2)
	return mi


## A flattened ring band (an elliptical cylinder) around a body part.
func _ring(bone: String, pos: Vector3, rx: float, rz: float, height: float, color: Color) -> MeshInstance3D:
	var mi := _piece(bone, "cylinder", Vector3(rx * 2.0, height, rx * 2.0 * 1.04), color, pos)
	mi.scale = Vector3(1.0, 1.0, rz / rx)
	(mi.mesh as CylinderMesh).radial_segments = 20
	return mi


func _bone_node(bone: String) -> BoneAttachment3D:
	if not _attach.has(bone):
		var att := BoneAttachment3D.new()
		att.bone_name = bone
		_skeleton.add_child(att)
		_attach[bone] = att
	return _attach[bone]


func set_shown(shown: bool) -> void:
	visible = shown
	for att: BoneAttachment3D in _attach.values():
		att.visible = shown
