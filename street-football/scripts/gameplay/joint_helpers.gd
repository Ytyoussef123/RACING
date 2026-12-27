class_name JointHelpers
extends RefCounted
## Makes hips, knees and elbows bend like flesh (look only). With the skin tied to the two bones of a
## joint alone, the joint turns like two parts screwed together. The bodies have a helper bone there ("...Half",
## tools/players/flesh.py) that turns about half as much and shifts a little, as the flesh around a joint does:
## its turn and its shift come from the joint's turn (data/config/flesh.json, measured by the tool).
## Last of all, once the pose is finished (ModelBody).

const PARTS: Array[String] = ["UpLeg", "Leg", "ForeArm"]
## Mirrors a turn left to right.
const MIRROR := Vector3(1.0, -1.0, -1.0)

var _skeleton: Skeleton3D
## Per helper: [bone, the joint's bone, turn of its parent at rest, of itself at rest, mirrored?, and the measures].
var _list: Array = []


## False for a body without helper bones.
func setup(clips: ClipBlender) -> bool:
	_skeleton = clips.skeleton
	var all: Dictionary = Config.get_section("flesh")
	for side: String in ["Right", "Left"]:
		for part in PARTS:
			var bone := _skeleton.find_bone("mixamorig_%s%sHalf" % [side, part])
			if bone < 0 or not all.has(part):
				continue
			var source: int = clips.bones[side + part]
			var m: Dictionary = all[part]
			var above := clips.rest_global[clips.parents[source]].get_rotation_quaternion()
			_list.append([bone, source, above, above.inverse(), (above * clips.rest_local[source].get_rotation_quaternion()).inverse(),
				_skeleton.get_bone_rest(source).origin, side == "Left", _basis(m["turn"]), _vector(m["turn_square"]), _basis(m["shift"]), _vector(m["shift_square"])])
	return not _list.is_empty()


func finish() -> void:
	for h: Array in _list:
		var above: Quaternion = h[2]
		# The turn of the joint from its place at rest, in the axes of the standing body.
		var own := above * _skeleton.get_bone_pose_rotation(h[1]) * (h[4] as Quaternion)
		if own.w < 0.0:
			own = -own
		var by := Vector3(own.x, own.y, own.z)
		var long := by.length()
		var v := by * (2.0 * atan2(long, own.w) / long) if long > 0.00001 else by * 2.0
		if h[6]:
			v *= MIRROR
		var square := v.length_squared()
		var turn: Vector3 = (h[7] as Basis) * v + (h[8] as Vector3) * square
		var shift: Vector3 = (h[9] as Basis) * v + (h[10] as Vector3) * square
		if h[6]:
			turn *= MIRROR
			shift.x = -shift.x
		var angle := turn.length()
		var half := Quaternion(turn / angle, angle) if angle > 0.00001 else Quaternion.IDENTITY
		var under: Quaternion = h[3]
		_skeleton.set_bone_pose_rotation(h[0], under * half * (h[4] as Quaternion).inverse())
		_skeleton.set_bone_pose_position(h[0], (h[5] as Vector3) + under * shift)


## Three rows of numbers.
static func _basis(rows: Array) -> Basis:
	return Basis(_vector(rows[0]), _vector(rows[1]), _vector(rows[2])).transposed()


static func _vector(row: Array) -> Vector3:
	return Vector3(row[0], row[1], row[2])
