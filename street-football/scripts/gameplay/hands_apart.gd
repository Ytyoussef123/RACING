class_name HandsApart
extends RefCounted
## His hands do not go into his body (look only). The recordings come from other bodies and the joins cross them: after a
## cross his hand went 12 cm into his belly on its way forward. A hand that comes near his trunk or a thigh goes round it
## on its own side: the whole arm turns at the shoulder.
## In his guard and after a curled shot they also stay under his chin (`under`): there an arm hid his face.
## Numbers: data/config/animation.json (apart_*, under_*).

## Capsules a hand stays out of: from, to, radius.
const TRUNK := [["Hips", "Spine1", "apart_belly"], ["Spine1", "Neck", "apart_chest"],
	["LeftUpLeg", "LeftLeg", "apart_thigh"], ["RightUpLeg", "RightLeg", "apart_thigh"]]

## They go round further out and slower: from his hips, behind his back, into a run at once (the end of WarmUp).
var wide: bool = false
var _s: Skeleton3D
var _b: Dictionary = {}
var _hand_off: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## The height asked for, and how much his hands are free of it (0..1).
var _under: float = -1.0
var _free: float = 1.0


func setup(clips: ClipBlender) -> bool:
	_s = clips.skeleton
	_b = clips.bones
	for key: String in ["Spine1", "LeftHand", "RightHand"]:
		if not _b.has(key):
			return false
	return true


func reset() -> void:
	_hand_off = [Vector3.ZERO, Vector3.ZERO]


## `under`: how far under his shoulders his hands stay while they are in front of him (m; < 0: free).
func finish(delta: float, holds: float, under: float = -1.0) -> void:
	if delta <= 0.0:
		return
	var low := _at(_b["Hips"]).y - _s.global_position.y < _ground_from
	_under = under if _under < 0.0 or under < 0.0 and _free >= 1.0 else _under
	_free = clampf(_free + delta / _under_seconds * (1.0 if under < 0.0 else -1.0), 0.0, 1.0)
	var across := (_at(_b["LeftArm"]) - _at(_b["RightArm"])).slide(Vector3.UP).normalized()
	for i in range(2):
		var side := "Left" if i == 0 else "Right"
		var hand := _at(_b[side + "Hand"])
		var tip := hand + (hand - _at(_b[side + "ForeArm"])) * 0.45
		var wanted := Vector3.ZERO
		if not low and holds < 0.5:
			# Out of one it may go into the next: a few times, a little to the arm's own side, where there is room.
			var own := across if i == 0 else -across
			for again in range(4):
				var deepest := Vector3.ZERO
				for part: Array in TRUNK:
					var near := Geometry3D.get_closest_points_between_segments(hand + wanted, tip + wanted, _at(_b[part[0]]), _at(_b[part[1]]))
					var out := near[0] - near[1]
					var push := _soft(_n(part[2], 0.16) - out.length())
					if push > deepest.length():
						deepest = (out.slide(Vector3.UP).normalized() + own * (_apart_side_wide if wide else _apart_side)).normalized() * push
				if deepest.length() < 0.003:
					break
				wanted += deepest
		if _under >= 0.0 and _free < 1.0 and holds < 0.5:
			# In front of him, not out to the side: there it hides his face.
			var shoulder := _at(_b[side + "Arm"])
			var ahead := (hand - shoulder).dot(across.cross(Vector3.UP))
			var high := _soft(maxf(hand.y, tip.y) + wanted.y - shoulder.y + _under)
			wanted += Vector3.DOWN * high * _under_share * smoothstep(0.05, 0.25, ahead) * (1.0 - smoothstep(0.0, 1.0, _free))
		_hand_off[i] = _hand_off[i].lerp(wanted, 1.0 - exp(-(_apart_rate_wide if wide else _apart_rate) * delta))
		if _hand_off[i].length() < 0.002:
			continue
		var arm: int = _b[side + "Arm"]
		var at := _at(arm)
		var turn := Quaternion((hand - at).normalized(), (hand + _hand_off[i] - at).normalized())
		var world := _s.global_basis.orthonormalized().get_rotation_quaternion()
		var above := _s.get_bone_global_pose(_s.get_bone_parent(arm)).basis.get_rotation_quaternion()
		var now := _s.get_bone_global_pose(arm).basis.get_rotation_quaternion()
		_s.set_bone_pose_rotation(arm, (above.inverse() * world.inverse() * turn * world * now).normalized())


## How far to go for a `lack` (m): it begins a little before they touch, so that nothing starts at once.
func _soft(lack: float) -> float:
	var early := _apart_early
	if lack <= -early:
		return 0.0
	return lack if lack >= early else (lack + early) * (lack + early) / (4.0 * early)


func _at(bone: int) -> Vector3:
	return _s.global_transform * _s.get_bone_global_pose(bone).origin


static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return float(_numbers.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _apart_early: float = _n("apart_early", 0.04)
var _apart_rate: float = _n("apart_rate", 30.0)
var _apart_rate_wide: float = _n("apart_rate_wide", 30.0)
var _apart_side: float = _n("apart_side", 0.7)
var _apart_side_wide: float = _n("apart_side_wide", 0.7)
var _ground_from: float = _n("ground_from", 0.45)
var _under_seconds: float = _n("under_seconds", 0.25)
var _under_share: float = _n("under_share", 0.8)
