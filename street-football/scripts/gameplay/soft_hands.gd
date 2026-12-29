class_name SoftHands
extends RefCounted
## His hands hang from the wrists (look only): when a forearm swings, the hand comes a little after it and goes on a
## little when it stops. The recordings and the posed movements turn hand and forearm in one block, like a stick.
## Not while his hands hold the ball. Numbers: data/config/animation.json, hand_*.

var _skeleton: Skeleton3D
## Per hand: its bone, its forearm's bone, how it is turned in the world.
var _hands: Array[int] = []
var _arms: Array[int] = []
var _held: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _known: bool = false


func setup(clips: ClipBlender) -> bool:
	_skeleton = clips.skeleton
	for side: String in ["Left", "Right"]:
		if not clips.bones.has(side + "Hand") or not clips.bones.has(side + "ForeArm"):
			return false
		_hands.append(int(clips.bones[side + "Hand"]))
		_arms.append(int(clips.bones[side + "ForeArm"]))
	return true


func reset() -> void:
	_known = false


## After the pose is finished. `holds`: how much his hands are on the ball (0..1).
func finish(delta: float, holds: float) -> void:
	if delta <= 0.0:
		return
	var follows := 1.0 - exp(-_hand_follows * delta)
	var most := deg_to_rad(_hand_lag_most) * (1.0 - holds)
	var to_world := _skeleton.global_basis.orthonormalized().get_rotation_quaternion()
	for i in range(2):
		var arm := to_world * _skeleton.get_bone_global_pose(_arms[i]).basis.get_rotation_quaternion()
		var asked := arm * _skeleton.get_bone_pose_rotation(_hands[i])
		if not _known:
			_held[i] = asked
		_held[i] = _held[i].slerp(asked, follows)
		# Farther behind it is held back more and more: no stop at the end of what a wrist does.
		var behind := _held[i].angle_to(asked)
		var shown := asked
		if behind > 0.001 and most > 0.001:
			shown = asked.slerp(_held[i], minf(1.0, most * tanh(behind / most) / behind))
		_skeleton.set_bone_pose_rotation(_hands[i], (arm.inverse() * shown).normalized())
	_known = true


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _hand_follows: float = _n("hand_follows", 26.0)
var _hand_lag_most: float = _n("hand_lag_most", 18.0)
