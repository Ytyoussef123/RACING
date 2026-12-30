class_name ShoulderJoints
extends RefCounted
## Makes the shoulders move like shoulders when he lifts or opens his arms (look only). With the skin tied to the chest and
## the arm alone, the whole shoulder folded in one point and the sleeve turned round it like the arm of a doll. Three helper
## bones a side ("mixamorig_LeftShoulderTopHalf", "...FrontHalf", "...BackHalf", tools/players/shoulders.py) carry the top,
## the front and the back of the shoulder. How they move comes from what the arm and the collarbone do, with the numbers of
## data/config/shoulders.json, one entry a man. No bone of the movements is touched. Last of all (ModelBody).

const PARTS: Array[String] = ["ShoulderTopHalf", "ShoulderFrontHalf", "ShoulderBackHalf"]
## The arm out to the side and ahead (left side): the middle of all an arm does (shoulders.py MIDDLE).
const MIDDLE := Vector3(0.718779, -0.249576, 0.648898)
## Mirrors a turn, and a place, left to right.
const TURN := Vector3(1.0, -1.0, -1.0)
const PLACE := Vector3(-1.0, 1.0, 1.0)

var _skeleton: Skeleton3D
var _back: BackJoints
## From the axes of the standing body to those of the hips' bone.
var _hips: Quaternion
var _sides: Array[OneShoulder] = []


## One shoulder. All of it is seen from the standing chest; the right one in a mirror.
class OneShoulder:
	var right: bool
	var collar: int
	var arm: int
	## The chest's turn, and those of the collarbone and the arm turned back, standing.
	var above: Quaternion
	var collar_back: Quaternion
	var arm_back: Quaternion
	## How the arm hangs in his file, its squares, and its turn to the middle.
	var hangs: Vector3
	var squares: Vector3
	var mixed: Vector3
	var to_middle: Quaternion
	var bones: PackedInt32Array = []
	## The joint of the arm from the bone of the chest, standing, seen from the hips' bone as the chest of BackJoints.
	var home: Vector3
	## Per helper bone, four for its turn, then four for its shift.
	var rows: Array[Basis] = []


## False for a body without these helper bones. `worn`: the name of the body, `skin`: its skin, which knows how he stands in
## his file (the bones themselves rest with level arms), `back`: his five joints, which know where his chest is.
func setup(clips: ClipBlender, worn: String, skin: Skin, back: BackJoints) -> bool:
	_skeleton = clips.skeleton
	_back = back
	var all: Dictionary = Config.get_section("shoulders")
	var numbers: Dictionary = all.get(worn, all.get(worn.trim_suffix("_real"), {}))
	if numbers.is_empty() or skin == null or back == null or not clips.bones.has("Spine2"):
		return false
	var file: Dictionary = {}
	for i in range(skin.get_bind_count()):
		var bone := skin.get_bind_bone(i) if skin.get_bind_bone(i) >= 0 else _skeleton.find_bone(skin.get_bind_name(i))
		file[bone] = skin.get_bind_pose(i).affine_inverse()
	_hips = _way(file.get(clips.bones["Hips"], Transform3D.IDENTITY)).inverse()
	for name: String in ["Left", "Right"]:
		var s := OneShoulder.new()
		s.right = name == "Right"
		s.collar = clips.bones.get(name + "Shoulder", -1)
		s.arm = clips.bones[name + "Arm"]
		var elbow: int = clips.bones[name + "ForeArm"]
		if not file.has_all([clips.bones["Spine2"], s.collar, s.arm, elbow]):
			return false
		s.above = _way(file[clips.bones["Spine2"]])
		s.collar_back = _way(file[s.collar]).inverse()
		s.arm_back = _way(file[s.arm]).inverse()
		s.hangs = ((file[elbow] as Transform3D).origin - (file[s.arm] as Transform3D).origin).normalized()
		if s.right:
			s.hangs *= PLACE
		s.squares = Vector3(0.0, s.hangs.x * s.hangs.x, s.hangs.y * s.hangs.y)
		s.mixed = Vector3(s.hangs.x * s.hangs.y, s.hangs.y * s.hangs.z, s.hangs.x * s.hangs.z)
		s.to_middle = Quaternion(s.hangs, MIDDLE)
		for part in PARTS:
			var bone := _skeleton.find_bone("mixamorig_%s%s" % [name, part])
			if bone < 0 or not numbers.has(part):
				return false
			s.bones.append(bone)
			s.home = _hips * ((file[bone] as Transform3D).origin - (file[clips.bones["Spine2"]] as Transform3D).origin)
			for kind: String in ["turn", "shift"]:
				var rows: Array = numbers[part][kind]
				for k in range(0, 12, 3):
					s.rows.append(Basis(Vector3(rows[0][k], rows[1][k], rows[2][k]), Vector3(rows[0][k + 1], rows[1][k + 1], rows[2][k + 1]),
						Vector3(rows[0][k + 2], rows[1][k + 2], rows[2][k + 2])))
		_sides.append(s)
	return true


## After BackJoints.
func finish() -> void:
	var chest := _back.chest_turn
	var under := chest * _hips
	for s in _sides:
		var collar := s.above * _skeleton.get_bone_pose_rotation(s.collar)
		var arm := collar * _skeleton.get_bone_pose_rotation(s.arm) * s.arm_back
		collar = collar * s.collar_back
		if s.right:
			arm = Quaternion(arm.x, -arm.y, -arm.z, arm.w)
			collar = Quaternion(collar.x, -collar.y, -collar.z, collar.w)
		# What the arm does: the way it points, how it is turned around itself, their squares, and the collarbone's turn.
		var way := arm * s.hangs
		var own := (Quaternion(MIDDLE, way) * s.to_middle).inverse() * arm
		var along := own.x * s.hangs.x + own.y * s.hangs.y + own.z * s.hangs.z
		var a := way - s.hangs
		var b := Vector3(2.0 * (atan2(along, own.w) if own.w >= 0.0 else atan2(-along, -own.w)), way.x * way.x, way.y * way.y) - s.squares
		var c := Vector3(way.x * way.y, way.y * way.z, way.x * way.z) - s.mixed
		var d := _turned(collar)
		var r := s.rows
		for k in range(3):
			var i := k * 8
			var turn := r[i] * a + r[i + 1] * b + r[i + 2] * c + r[i + 3] * d
			var shift := r[i + 4] * a + r[i + 5] * b + r[i + 6] * c + r[i + 7] * d
			if s.right:
				turn *= TURN
				shift.x = -shift.x
			var angle := turn.length()
			_skeleton.set_bone_pose_rotation(s.bones[k], under * Quaternion(turn / angle, angle) if angle > 0.00001 else under)
			_skeleton.set_bone_pose_position(s.bones[k], _back.chest_place + chest * s.home + under * shift)


static func _way(at: Transform3D) -> Quaternion:
	return at.basis.get_rotation_quaternion()


## A turn as its axis times its angle.
static func _turned(q: Quaternion) -> Vector3:
	var by := Vector3(q.x, q.y, q.z)
	var long := by.length()
	if long < 0.00001:
		return Vector3.ZERO
	return by * (2.0 * (atan2(long, q.w) if q.w >= 0.0 else -atan2(long, -q.w)) / long)
