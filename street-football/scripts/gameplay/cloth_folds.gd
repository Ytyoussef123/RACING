class_name ClothFolds
extends RefCounted
## What a player's body does to his clothes (look only): an arm that goes up pulls the shirt, a waist that bends presses it
## together, a thigh that comes up folds the shorts, and loose cloth hangs down from a body that leans. Read from his bones
## once a picture; the shader (cloth.gdshaderinc) makes the folds. Numbers: data/config/body.json (cloth_*).

## See cloth_arms and cloth_legs in cloth.gdshaderinc.
var arms: Vector4 = Vector4.ZERO
var legs: Vector4 = Vector4.ZERO
## Where the shirt, and the shorts on each thigh, hang away from the body (meters, body axes).
var shirt: Vector3 = Vector3.ZERO
var left: Vector3 = Vector3.ZERO
var right: Vector3 = Vector3.ZERO
## How his hips and his thighs are turned (x to his left, for a thigh outside; y up along it; z ahead).
var trunk: Basis = Basis.IDENTITY
var thigh_left: Basis = Basis.IDENTITY
var thigh_right: Basis = Basis.IDENTITY

var _skeleton: Skeleton3D
var _bones: Array[int] = []


## False for a body without the usual bones.
func setup(skeleton: Skeleton3D) -> bool:
	_skeleton = skeleton
	for part: String in ["Hips", "Spine", "Neck", "LeftArm", "LeftForeArm", "RightArm", "RightForeArm", "LeftUpLeg", "LeftLeg", "RightUpLeg", "RightLeg"]:
		var bone := skeleton.find_bone("mixamorig_" + part)
		if bone < 0:
			return false
		_bones.append(bone)
	return true


## `speed`: m/s.
func update(delta: float, speed: float) -> void:
	var at: Array[Vector3] = []
	for bone in _bones:
		at.append(_skeleton.get_bone_global_pose(bone).origin)
	var up := (at[2] - at[1]).normalized()
	var hips := (at[7] - at[9]).normalized()
	var chest := (at[3] - at[5]).normalized()
	var ahead := hips.cross(Vector3.UP).normalized()
	# -1 hanging down, 1 straight up.
	var left_arm := smoothstep(-0.55, 0.75, (at[4] - at[3]).normalized().dot(up))
	var right_arm := smoothstep(-0.55, 0.75, (at[6] - at[5]).normalized().dot(up))
	var thigh_l := (at[8] - at[7]).normalized()
	var thigh_r := (at[10] - at[9]).normalized()
	var new_arms := Vector4(left_arm, right_arm, clampf(up.dot(hips) * 2.2, -1.0, 1.0), clampf(up.dot(ahead) * 1.6, -1.0, 1.0))
	var twist := clampf(hips.cross(chest).dot(up) * 1.6, -1.0, 1.0)
	var new_legs := Vector4(twist, clampf(thigh_l.dot(ahead) * 1.2, -1.0, 1.0), clampf(thigh_r.dot(ahead) * 1.2, -1.0, 1.0), clampf(speed / _cloth_run, 0.0, 1.0))
	trunk = Basis(hips, ahead.cross(hips), ahead)
	thigh_left = _thigh(thigh_l, hips, 1.0)
	thigh_right = _thigh(thigh_r, hips, -1.0)
	# Cloth is a little late.
	var share := 1.0 - exp(-_cloth_late * delta)
	arms = arms.lerp(new_arms, share)
	legs = legs.lerp(new_legs, share)
	shirt = shirt.lerp((up - Vector3.UP) * _cloth_hang, share)
	left = left.lerp((Vector3.DOWN - thigh_l) * _cloth_hang_shorts, share)
	right = right.lerp((Vector3.DOWN - thigh_r) * _cloth_hang_shorts, share)


static func _thigh(down: Vector3, hips: Vector3, side: float) -> Basis:
	var front := down.cross(hips).normalized()
	return Basis(front.cross(down) * side, -down, front)


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("body", key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _cloth_hang: float = _n("cloth_hang", 0.12)
var _cloth_hang_shorts: float = _n("cloth_hang_shorts", 0.05)
var _cloth_late: float = _n("cloth_late", 14.0)
var _cloth_run: float = _n("cloth_run", 6.0)
