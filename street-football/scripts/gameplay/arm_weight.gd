class_name ArmWeight
extends RefCounted
## His arms weigh something (look only), as his feet do (FootWeight): an upper arm or a forearm goes on turning as it did and gains
## or loses at most arm_change (degrees a second, in a second), and never turns faster than arm_fastest. At the end of a cut given up
## half way a hand jumped 25 cm in one picture. While his hands have something to do (the ball, a shoulder, the ground) they have to
## be there: what an arm was late then goes away within arm_away seconds.
## After HandsApart: a hand that passes near his trunk was pushed out of its way by 25 cm in one picture.
## Numbers: data/config/animation.json (arm_*).

var _s: Skeleton3D
var _bones: Array[int] = []
## Each bone in its parent: as shown, how fast it turns (rad/s), and as asked at the last picture.
var _shown: Array[Quaternion] = []
var _speed: Array[Vector3] = []
var _asked: Array[Quaternion] = []
var _seen: bool = false
## Where each was when the movements were last read, how fast they take it on (rad/s), and for how long (s).
var _read: Array[Quaternion] = []
var _goes: Array[Vector3] = []
var _since: float = 0.0


func setup(clips: ClipBlender, arms: Array) -> void:
	_s = clips.skeleton
	_bones.clear()
	for arm: Array in arms:
		for bone: int in [arm[1], arm[2]]:
			if bone >= 0:
				_bones.append(bone)
	_shown.resize(_bones.size())
	_speed.resize(_bones.size())
	_asked.resize(_bones.size())
	_read.resize(_bones.size())
	_goes.resize(_bones.size())
	_seen = false


func reset() -> void:
	_seen = false


## `busy`: his hands are on something, or he falls. `read`: the movements were read for this picture; on a slow phone they are at
## every other one, in between his arms go on as they went.
func finish(delta: float, busy: bool, read: bool) -> void:
	if delta <= 0.0:
		return
	var most := deg_to_rad(_arm_change)
	var fastest := deg_to_rad(_arm_fastest)
	_since += delta
	for k in range(_bones.size()):
		var asked := _s.get_bone_pose_rotation(_bones[k]) if read or not _seen else (PoseCarry._turn(_goes[k] * delta) * _asked[k]).normalized()
		if not _seen:
			_shown[k] = asked
			_speed[k] = Vector3.ZERO
			_asked[k] = asked
			_read[k] = asked
			_goes[k] = Vector3.ZERO
			continue
		if read:
			_goes[k] = PoseCarry._vector(asked * _read[k].inverse()) / _since
			_read[k] = asked
		var goes := _goes[k]
		if busy:
			_shown[k] = (Quaternion.IDENTITY.slerp(_shown[k] * _asked[k].inverse(), exp(-3.0 * delta / _arm_away)) * asked).normalized()
			_speed[k] = goes.limit_length(fastest)
			_asked[k] = asked
			_s.set_bone_pose_rotation(_bones[k], _shown[k])
			continue
		# As fast as it can still stop where it must be.
		var late := PoseCarry._vector(_asked[k] * _shown[k].inverse())
		var far := late.length()
		var wanted := goes
		if far > 0.0001:
			wanted += late / far * minf(sqrt(most * far), far / delta)
		_speed[k] += (wanted.limit_length(fastest) - _speed[k]).limit_length(most * delta)
		_shown[k] = (PoseCarry._turn(_speed[k] * delta) * _shown[k]).normalized()
		_asked[k] = asked
		_s.set_bone_pose_rotation(_bones[k], _shown[k])
	_seen = true
	if read:
		_since = 0.0


static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return float(_numbers.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _arm_away: float = _n("arm_away", 0.15)
var _arm_change: float = _n("arm_change", 12000.0)
var _arm_fastest: float = _n("arm_fastest", 1100.0)
