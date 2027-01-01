class_name ToeBend
extends RefCounted
## His toes bend as he pushes off (look only): when the heel leaves the ground the front of the shoe stays flat on it, and it goes
## straight again in the air. The recordings have stiff shoes: in the walk, the run and the sprint the tip went into the ground.
## Only what is missing is added to a recording that bends them itself. The last word on his feet, after FootSkims.
## Numbers: data/config/animation.json (toe_*).

var _s: Skeleton3D
## The way the front of each shoe points, in the toe bone's own space.
var _ahead: Array[Vector3] = [Vector3.BACK, Vector3.BACK]
## How far each is bent (radians); how it was turned in the movement, and as shown, at the last picture.
var bend: Array[float] = [0.0, 0.0]
var _asked: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _shown: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]


func setup(clips: ClipBlender, legs: Array) -> void:
	_s = clips.skeleton
	for i in range(2):
		_ahead[i] = _s.get_bone_global_rest(legs[i][3]).basis.orthonormalized().inverse() * Vector3.BACK
		_asked[i] = _s.get_bone_pose_rotation(legs[i][3])
		_shown[i] = _asked[i]


func reset() -> void:
	bend.fill(0.0)


## `ground`: the height of the balls of his feet when he stands (world).
func finish(delta: float, ground: float, legs: Array) -> void:
	if delta <= 0.0:
		return
	for i in range(2):
		var bone: int = legs[i][3]
		var now := _s.get_bone_pose_rotation(bone)
		# A movement that says nothing about his toes leaves them as they were shown.
		if absf(now.dot(_shown[i])) < 0.999999:
			_asked[i] = now
		var foot := _s.get_bone_global_pose(legs[i][2]).basis.orthonormalized()
		var toes := foot * Basis(_asked[i])
		var ahead := (_s.global_basis * (toes * _ahead[i])).normalized()
		var at := _s.global_transform * _s.get_bone_global_pose(bone).origin
		var wanted := clampf(asin(clampf(-ahead.y, -1.0, 1.0)), 0.0, deg_to_rad(_toe_most_degrees)) * (1.0 - smoothstep(_toe_down, _toe_free, at.y - ground))
		bend[i] = move_toward(bend[i], wanted, deg_to_rad(_toe_rate) * delta)
		var side := (_s.global_basis.inverse() * ahead.cross(Vector3.UP)).normalized()
		_shown[i] = _asked[i]
		if bend[i] > 0.002 and side.is_normalized():
			_shown[i] = (foot.inverse() * (Basis(side, bend[i]) * toes)).get_rotation_quaternion()
		_s.set_bone_pose_rotation(bone, _shown[i])


static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return float(_numbers.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _toe_down: float = _n("toe_down", 0.03)
var _toe_free: float = _n("toe_free", 0.09)
var _toe_most_degrees: float = _n("toe_most_degrees", 42.0)
var _toe_rate: float = _n("toe_rate", 900.0)
