class_name JointLimits
extends RefCounted
## No joint of his does what a person's cannot (look only). After the movements, the ground and the joins have had their say:
##  - the knee folds in one plane, like a hinge: the thigh rolls until the shin is behind it, the shin stays where it is;
##  - a foot that points away from its knee is shared between the hip, the shin and the ankle, and what is still too much
##    turns the foot;
##  - the elbow does not fold backward: the upper arm rolls; the ankle, the wrist, the neck and the head stop softly;
##  - nothing turns half around in one picture.
## Places are kept (hips, knees except when the leg turns out, ankles, hands). Before JointHelpers.
## Numbers: data/config/animation.json (limit_*), degrees.

const RIGHT := Vector3.RIGHT
const AHEAD := Vector3.BACK

var _s: Skeleton3D
## Per leg (left, right): thigh, shin, foot, the bone above; per arm: upper arm, forearm, hand, the bone above.
var _legs: Array = []
var _arms: Array = []
## Neck, then head.
var _neck: Array[int] = []
## The axis of each knee, in its thigh's own space.
var _hinges: Array[Vector3] = []
var _rest: Dictionary = {}
var _trunk_rest: Quaternion = Quaternion.IDENTITY
var _above: Dictionary = {}
## How far each foot pointed away from its knee at the last picture (radians), how much its leg is turned out for it.
var _away: Array[float] = [0.0, 0.0]
var _swivel: Array[float] = [0.0, 0.0]
var _stands: Array[float] = [0.0, 0.0]
var _last: Dictionary = {}
var _known: bool = false


func setup(clips: ClipBlender) -> bool:
	_s = clips.skeleton
	var b := clips.bones
	for side: String in ["Left", "Right"]:
		_legs.append([b[side + "UpLeg"], b[side + "Leg"], b[side + "Foot"], b[side + "ToeBase"]])
		_hinges.append(_s.get_bone_global_rest(b[side + "UpLeg"]).basis.orthonormalized().inverse() * RIGHT)
		_arms.append([b[side + "Arm"], b[side + "ForeArm"], b.get(side + "Hand", -1)])
	for key: String in ["Neck", "Head"]:
		if b.has(key):
			_neck.append(b[key])
	for list: Array in [_legs[0], _legs[1], _arms[0], _arms[1], _neck]:
		for bone: int in list:
			if bone >= 0:
				_rest[bone] = clips.rest_global[bone].get_rotation_quaternion()
				_above[bone] = clips.rest_global[clips.parents[bone]].get_rotation_quaternion()
	_trunk_rest = clips.rest_global[_s.get_bone_parent(_s.get_bone_parent(_arms[0][0]))].get_rotation_quaternion().inverse()
	return true


func reset() -> void:
	_known = false


## `stands`: which feet are on the ground: they turn on their toes, that stay where they are.
func finish(delta: float, stands: Array[bool]) -> void:
	if delta <= 0.0:
		return
	for i in range(2):
		_leg(i, delta, stands[i])
		_arm(i)
	for bone in _neck:
		_put(bone, _held(_own(bone), _limit_neck_down, _limit_neck_turn, _limit_neck_side))
	var pictures := delta * 60.0
	for list: Array in [_legs[0], _legs[1], _arms[0], _arms[1], _neck]:
		for bone: int in list:
			if bone < 0:
				continue
			var turn := _s.get_bone_pose_rotation(bone)
			if _known:
				var was: Quaternion = _last[bone]
				var by := was.angle_to(turn)
				var most := _limit_turn_a_picture * maxf(1.0, pictures)
				if by > most:
					turn = was.slerp(turn, most / by).normalized()
					_s.set_bone_pose_rotation(bone, turn)
			_last[bone] = turn
	_known = true


func _leg(i: int, delta: float, stands: bool) -> void:
	var leg: Array = _legs[i]
	var side := 1.0 if i == 0 else -1.0
	var hips := _turn(_s.get_bone_parent(leg[0])) * (_above[leg[0]] as Quaternion).inverse()
	var hip := _s.get_bone_global_pose(leg[0]).origin
	var knee := _s.get_bone_global_pose(leg[1]).origin
	var ankle := _s.get_bone_global_pose(leg[2]).origin
	# Turns from the standing body, in the skeleton's space.
	var thigh := _turn(leg[0]) * (_rest[leg[0]] as Quaternion).inverse()
	var shin := _turn(leg[1]) * (_rest[leg[1]] as Quaternion).inverse()
	var foot := _turn(leg[2]) * (_rest[leg[2]] as Quaternion).inverse()
	var toes := foot * AHEAD
	var was := _turn(leg[2])
	var down := (ankle - knee).normalized()
	var axis := _knee_axis(thigh, (knee - hip).normalized(), down)
	# How far the toes point away from the way the knee folds, around the shin: + to his left.
	var ahead := axis.cross(-down)
	var flat := toes - down * toes.dot(down)
	var away := ahead.signed_angle_to(flat.normalized(), -down) * smoothstep(0.15, 0.5, flat.length()) if flat.length() > 0.01 else 0.0
	if _known:
		# Behind him it is the same place to his left and to his right: it stays on the side where it was.
		# Not further round than he can be held there: wound up past it, the foot stayed turned away from him for the rest of his run.
		var behind := away + TAU * signf(_away[i])
		if absf(behind) <= PI * 1.2 and absf(behind - _away[i]) < absf(away - _away[i]):
			away = behind
	_away[i] = clampf(away, -PI * 1.2, PI * 1.2)
	away = _away[i]
	var ankle_most := _limit_ankle_turn
	var knee_most := _limit_knee_turn
	# What the ankle and the knee cannot give, the hip gives: the whole leg turns around the line from hip to ankle.
	var over := away - clampf(away, -(ankle_most + knee_most) * 0.8, (ankle_most + knee_most) * 0.8)
	var line := (ankle - hip).normalized()
	var kneecap := (hips.inverse() * axis.cross(-line)).slide(Vector3.UP)
	var now := atan2(kneecap.x, kneecap.z) * side if kneecap.length() > 0.2 else 0.0
	# + out, on both sides.
	var out := clampf(now + over * side, -_limit_hip_in, _limit_hip_out) - now
	if signf(out) != signf(over * side):
		out = 0.0
	_swivel[i] = move_toward(_swivel[i], out * side, _limit_hip_rate * delta) if _known else out * side
	if absf(_swivel[i]) > 0.001:
		var by := Quaternion(-line, _swivel[i])
		knee = hip + by * (knee - hip)
		thigh = by * thigh
		shin = by * shin
		axis = by * axis
		down = (ankle - knee).normalized()
		away -= _swivel[i]
	# The thigh rolls so that the knee folds in its plane.
	thigh = _rolled(thigh, (knee - hip).normalized(), thigh * RIGHT, axis)
	var in_shin := _soft(away * 0.35, knee_most)
	shin = _rolled(shin, down, shin * RIGHT, Quaternion(-down, in_shin) * axis)
	var rest := away - in_shin
	var kept := _soft(rest, ankle_most)
	if absf(rest - kept) > 0.0001:
		foot = Quaternion(-down, kept - rest) * foot
	# The sole does not roll over its edge, the toes do not come up or go down more than an ankle lets them.
	var own := shin.inverse() * foot
	var point := own * AHEAD
	var pitch := -asin(clampf(point.y, -1.0, 1.0))
	var pitched := clampf(pitch, -_limit_ankle_up, _limit_ankle_down)
	var yaw := atan2(point.x, point.z) if Vector2(point.x, point.z).length() > 0.3 else 0.0
	var upright := Quaternion(Vector3.UP, yaw) * Quaternion(RIGHT, pitch)
	var roll := _angle(upright.inverse() * own)
	var rolled := _soft(roll.z, _limit_ankle_roll)
	var yawed := _soft(yaw, _limit_ankle_turn * 1.3)
	if absf(pitched - pitch) > 0.0001 or absf(rolled - roll.z) > 0.0001 or absf(yawed - yaw) > 0.0001:
		own = Quaternion(Vector3.UP, yawed) * Quaternion(RIGHT, pitched) * Quaternion(AHEAD, rolled)
		foot = shin * own
	_give(leg[0], thigh * (_rest[leg[0]] as Quaternion), _turn(_s.get_bone_parent(leg[0])))
	_give(leg[1], shin * (_rest[leg[1]] as Quaternion), thigh * (_rest[leg[0]] as Quaternion))
	_give(leg[2], foot * (_rest[leg[2]] as Quaternion), shin * (_rest[leg[1]] as Quaternion))
	_stands[i] = move_toward(_stands[i], 1.0 if stands else 0.0, delta / 0.1) if _known else (1.0 if stands else 0.0)
	if _stands[i] > 0.0:
		var now_turned := foot * (_rest[leg[2]] as Quaternion)
		var toe := _s.get_bone_rest(leg[3]).origin
		var moved := (was * toe - now_turned * toe) * smoothstep(0.0, 1.0, _stands[i])
		if moved.length_squared() > 0.000001 / _s.global_basis.get_scale().length_squared():
			PoseCarry._stand(_s, leg, Transform3D(Basis(now_turned), ankle + moved), _hinges[i])


## The axis the knee folds around, to his left: the one its bones show when it is bent, the thigh's own when it is straight.
func _knee_axis(thigh: Quaternion, upper: Vector3, lower: Vector3) -> Vector3:
	var own := (thigh * RIGHT).slide(upper).normalized()
	var shown := upper.cross(lower)
	var bent := smoothstep(0.12, 0.42, shown.length())
	if shown.dot(own) < 0.0:
		# Straighter than straight: it is not a fold.
		bent *= smoothstep(0.0, -0.5, shown.normalized().dot(own)) * smoothstep(0.35, 0.6, shown.length())
	if bent <= 0.0:
		return own
	return own.slerp(shown.normalized(), bent).slide(upper).normalized() if own.dot(shown.normalized()) > -0.98 else own


func _arm(i: int) -> void:
	var arm: Array = _arms[i]
	# An arm goes behind the plane of his shoulders only so far.
	var hangs := _own(arm[0]) * (RIGHT if i == 0 else -RIGHT)
	var chest := _turn(_s.get_bone_parent(arm[0])) * (_above[arm[0]] as Quaternion).inverse()
	var trunk := _turn(_s.get_bone_parent(_s.get_bone_parent(arm[0]))) * _trunk_rest
	var points := trunk.inverse() * (chest * hangs)
	var behind := asin(clampf(-points.z, -1.0, 1.0))
	var may := _soft(behind, _limit_arm_behind)
	if behind > 0.0 and absf(behind - may) > 0.001:
		var side_way := Vector3(points.x, points.y, 0.0).normalized()
		var to := trunk * (side_way * cos(may) + Vector3.FORWARD * sin(may))
		_give(arm[0], Quaternion((chest * hangs).normalized(), to.normalized()) * _turn(arm[0]), _turn(_s.get_bone_parent(arm[0])))
	# Nor across his chest: further, the shoulder of the shirt stands up in a corner.
	var out := RIGHT if i == 0 else -RIGHT
	points = trunk.inverse() * (_turn(arm[0]) * (_rest[arm[0]] as Quaternion).inverse() * out)
	var across := asin(clampf(-points.dot(out), -1.0, 1.0))
	may = _soft(across, _limit_arm_across)
	if across > 0.0 and absf(across - may) > 0.001:
		var ahead_way := points.slide(RIGHT).normalized()
		var to := trunk * (ahead_way * cos(may) - out * sin(may))
		_give(arm[0], Quaternion((trunk * points).normalized(), to.normalized()) * _turn(arm[0]), _turn(_s.get_bone_parent(arm[0])))
	var at := _s.get_bone_global_pose(arm[0]).origin
	var elbow := _s.get_bone_global_pose(arm[1]).origin
	var upper := _turn(arm[0]) * (_rest[arm[0]] as Quaternion).inverse()
	var fore := _turn(arm[1])
	var long := (elbow - at).normalized()
	var lower := fore * (_rest[arm[1]] as Quaternion).inverse() * (RIGHT if i == 0 else -RIGHT)
	var fold := lower.slide(long)
	var ahead := (upper * AHEAD).slide(long).normalized()
	if fold.length() > 0.1:
		# Bent the wrong way: the upper arm rolls until the elbow is behind the fold.
		var off := ahead.signed_angle_to(fold.normalized(), long)
		var most := _limit_elbow_side
		var by := (off - clampf(off, -most, most)) * smoothstep(0.1, 0.35, fold.length())
		if absf(by) > 0.0001:
			var above := _turn(_s.get_bone_parent(arm[0]))
			var turned := Quaternion(long, by) * upper * (_rest[arm[0]] as Quaternion)
			_give(arm[0], turned, above)
			_give(arm[1], fore, turned)
	# Folded until the forearm meets the upper arm, no further: the sleeve came through it.
	var folds := long.angle_to(lower)
	var free := _limit_elbow_free
	var over := maxf(0.0, folds - free)
	if over > 0.001:
		var room := _limit_elbow_fold - free
		var back := over - room * (1.0 - exp(-over / room))
		var axis := lower.cross(long).normalized()
		_give(arm[1], Quaternion(axis, back) * _turn(arm[1]), _turn(arm[0]))
	if int(arm[2]) >= 0:
		# A palm turns with the whole forearm, not at the wrist: the forearm rolls with it for its share.
		var around := _twist(_own(arm[2]), RIGHT)
		var shared := around - _soft(around * _limit_wrist_share, _limit_wrist_own)
		if absf(shared) > 0.001:
			var by := Quaternion(RIGHT, shared)
			var own_fore := _own(arm[1])
			var own_hand := _own(arm[2])
			_put(arm[1], own_fore * by)
			_put(arm[2], by.inverse() * own_hand)
		var hand := _angle(_own(arm[2]))
		var bend := Vector3(0.0, hand.y, hand.z)
		var most := _limit_wrist
		var twist := _soft(hand.x, _limit_wrist_turn)
		if bend.length() > most * 0.7 or absf(twist - hand.x) > 0.0001:
			if bend.length() > 0.001:
				bend *= _soft(bend.length(), most) / bend.length()
			_put(arm[2], _quat(Vector3(twist, bend.y, bend.z)))


## A turn from the standing body held within what a neck does (radians each way: down and up, left and right, to a shoulder).
func _held(turn: Quaternion, down: float, left: float, side: float) -> Quaternion:
	var v := _angle(turn)
	return _quat(Vector3(_soft(v.x, down), _soft(v.y, left), _soft(v.z, side)))


## `turn` rolled around `along` until its `from` is on `to`.
func _rolled(turn: Quaternion, along: Vector3, from: Vector3, to: Vector3) -> Quaternion:
	var a := from.slide(along)
	var b := to.slide(along)
	if a.length() < 0.01 or b.length() < 0.01:
		return turn
	return Quaternion(along, a.normalized().signed_angle_to(b.normalized(), along)) * turn


## How much `turn` turns around `axis` (radians).
static func _twist(turn: Quaternion, axis: Vector3) -> float:
	var q := turn if turn.w >= 0.0 else -turn
	return 2.0 * atan2(Vector3(q.x, q.y, q.z).dot(axis), q.w)


## Free up to seven tenths of `most`, then it gives less and less and never passes it.
static func _soft(value: float, most: float) -> float:
	var free := most * 0.7
	var size := absf(value)
	return value if size <= free else signf(value) * (free + (most - free) * (1.0 - exp(-(size - free) / (most - free))))


func _turn(bone: int) -> Quaternion:
	return _s.get_bone_global_pose(bone).basis.get_rotation_quaternion()


## The turn of a joint from the standing body, in the body's axes (X his left, Y up, Z ahead).
func _own(bone: int) -> Quaternion:
	return (_above[bone] as Quaternion) * _s.get_bone_pose_rotation(bone) * (_rest[bone] as Quaternion).inverse()


func _put(bone: int, own: Quaternion) -> void:
	_s.set_bone_pose_rotation(bone, ((_above[bone] as Quaternion).inverse() * own * (_rest[bone] as Quaternion)).normalized())


func _give(bone: int, turn: Quaternion, above: Quaternion) -> void:
	_s.set_bone_pose_rotation(bone, (above.inverse() * turn).normalized())


static func _angle(turn: Quaternion) -> Vector3:
	return PoseCarry._vector(turn)


static func _quat(vector: Vector3) -> Quaternion:
	return PoseCarry._turn(vector)


static var _numbers: Dictionary = {}


static func _r(key: String, fallback: float) -> float:
	return deg_to_rad(_n(key, fallback))


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return float(_numbers.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _limit_ankle_down: float = _r("limit_ankle_down", 55.0)
var _limit_ankle_roll: float = _r("limit_ankle_roll", 24.0)
var _limit_ankle_turn: float = _r("limit_ankle_turn", 26.0)
var _limit_ankle_up: float = _r("limit_ankle_up", 28.0)
var _limit_arm_across: float = _r("limit_arm_across", 27.0)
var _limit_arm_behind: float = _r("limit_arm_behind", 58.0)
var _limit_elbow_fold: float = _r("limit_elbow_fold", 141.0)
var _limit_elbow_free: float = _r("limit_elbow_free", 126.0)
var _limit_elbow_side: float = _r("limit_elbow_side", 75.0)
var _limit_hip_in: float = _r("limit_hip_in", 25.0)
var _limit_hip_out: float = _r("limit_hip_out", 48.0)
var _limit_hip_rate: float = _r("limit_hip_rate", 900.0)
var _limit_knee_turn: float = _r("limit_knee_turn", 12.0)
var _limit_neck_down: float = _r("limit_neck_down", 38.0)
var _limit_neck_side: float = _r("limit_neck_side", 28.0)
var _limit_neck_turn: float = _r("limit_neck_turn", 45.0)
var _limit_turn_a_picture: float = _r("limit_turn_a_picture", 34.0)
var _limit_wrist: float = _r("limit_wrist", 62.0)
var _limit_wrist_own: float = _r("limit_wrist_own", 24.0)
var _limit_wrist_share: float = _n("limit_wrist_share", 0.35)
var _limit_wrist_turn: float = _r("limit_wrist_turn", 85.0)
