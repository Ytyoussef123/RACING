class_name GroundKeeper
extends RefCounted
## The court is hard (look only): no part of him goes into it. The recordings were cleaned for the feet that stand; in a
## fall his hands went 20 cm under the ground, his hips 13, and in a slide the leg folded under him went right through.
##  - he is lifted by what his trunk or a knee lacks;
##  - shins, feet and arms are laid on the ground: ankle, toes; elbow, hand;
##  - on his legs, a foot that goes through the ground is put back on it and the leg bends;
##  - a foot on its way does not drag its toes over the court: the faster it goes, the higher it stays (_clear).
## Numbers: data/config/animation.json (ground_*): how high the middle of each joint
## is when that part lies on the ground (m).

const TRUNK := {"Hips": "ground_hips", "Spine1": "ground_chest", "Spine2": "ground_chest", "Neck": "ground_neck", "Head": "ground_neck"}

var _s: Skeleton3D
var _hips: int = -1
var _trunk: Dictionary = {}
var arms: Array = []
## His left, in the space of his hips.
var _side: Vector3 = Vector3.RIGHT
var _floor: float = 0.0
## How much he is lifted now (m).
var _rise: float = 0.0
var _lift: Array[float] = [0.0, 0.0]
## Each foot: where it was over the court, and how high its way is held now (m).
var _was: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _way: Array[float] = [0.0, 0.0]
## He has fallen and stays there: his legs rest on the ground (how much, 0..1).
var fallen: bool = false
## He gets up over a knee: it holds him up until it leaves the ground, however high his hips are by then.
var kneels: bool = false
## He walks his feet under him as he gets up (GetUp): a foot leaves the ground as soon as it goes.
var steps: bool = false
## A hand that carries him (HandsDown): its forearm is not laid on the ground, it stays where it is.
var carried: Array[bool] = [false, false]
## The foot that comes to stand beside the ball he kicks (-1: none): it must be down in time, it stays low.
var comes: int = -1
var _rest: float = 0.0
## How much an arm across him is sent to its own side (1), or stays on the side where it is because he pushes himself up on it (0).
var _out: float = 1.0


func setup(clips: ClipBlender) -> void:
	_s = clips.skeleton
	var b := clips.bones
	_hips = b["Hips"]
	_side = clips.rest_global[_hips].orthonormalized().inverse() * Vector3.RIGHT
	for key: String in TRUNK:
		if b.has(key):
			_trunk[b[key]] = TRUNK[key]
	for side: String in ["Left", "Right"]:
		arms.append([b[side + "Arm"], b[side + "ForeArm"], b.get(side + "Hand", -1)])


## On his legs, before JointLimits. `ground`: the height of the court (world); `legs`, `hinges`: of LimbPlacer; `toe`: how
## high the ball of a foot is when it stands.
func stand(delta: float, ground: float, legs: Array, hinges: Array[Vector3], toe: float) -> void:
	_floor = ground
	for i in range(2):
		_clear(delta, i, legs[i])
	if _height(_hips) > _ground_from:
		for i in range(2):
			_stand_on(legs[i], hinges[i], toe + _way[i], 1.0)


## How high over the court a foot that travels stays: nothing for one that stands or comes to stand.
func _clear(delta: float, i: int, leg: Array) -> void:
	if delta <= 0.0:
		return
	var at := (_s.global_transform * _s.get_bone_global_pose(leg[2]).origin).slide(Vector3.UP)
	var speed := 0.0 if _was[i] == Vector3.INF else _was[i].distance_to(at) / delta
	_was[i] = at
	var from := _ground_step_from if steps else _ground_way_from
	var asked := _ground_way * clampf((speed - from) / ((_ground_way_comes if i == comes else _ground_step_full if steps else _ground_way_full) - from), 0.0, 1.0)
	_way[i] = move_toward(_way[i], asked, delta * (_ground_way_rate if asked > _way[i] else _ground_way_falls))


## After JointLimits: what turning the foot has put back in the ground, not more than a little at a picture; low or lying,
## everything.
func lie(delta: float, legs: Array, hinges: Array[Vector3], toe: float) -> void:
	if delta <= 0.0:
		return
	_out = move_toward(_out, 0.0 if steps else 1.0, delta / _ground_out_fades)
	if _height(_hips) > _ground_from:
		_raise(maxf(_knees(legs), _rise - _ground_down_speed * delta) if kneels else 0.0)
		_rest = 0.0
		for i in range(2):
			_lift[i] = _stand_on(legs[i], hinges[i], toe, _lift[i] + _ground_lift_speed * delta)
		return
	var rise := 0.0
	for bone: int in _trunk:
		rise = maxf(rise, _lacks(_height(bone), _n(_trunk[bone], 0.1)))
	_raise(maxf(maxf(rise, _knees(legs)), _rise - _ground_down_speed * delta))
	var lies := fallen and _height(_hips) < _ground_rest_hips
	_rest = move_toward(_rest, 1.0 if lies else 0.0, delta / _ground_rest_seconds)
	if _rest > 0.0:
		for leg: Array in legs:
			_let_down(leg, smoothstep(0.0, 1.0, _rest))
	var left := (_s.global_basis * _s.get_bone_global_pose(_hips).basis * _side).slide(Vector3.UP)
	for i in range(2):
		var leg: Array = legs[i]
		# The shin comes up until the toes are clear too, so that the ankle keeps its shape.
		_lay(leg[1], leg[2], clampf(_height(leg[2]) - _height(leg[3]) + toe, _ground_ankle, 0.22), Vector3.ZERO)
		_lay(leg[2], leg[3], toe, Vector3.ZERO)
		var arm: Array = arms[i]
		var out := (left if i == 0 else -left) * _out
		_lay(arm[0], arm[1], _ground_elbow, out)
		if int(arm[2]) >= 0 and not carried[i]:
			_lay(arm[1], arm[2], _ground_hand, out)


## A knee that comes under him on its way (the last step before a slide) holds him up as long as it is there: by how much.
func _knees(legs: Array) -> float:
	var rise := 0.0
	for leg: Array in legs:
		rise = maxf(rise, _lacks(_height(leg[1]), _ground_knee))
	return rise


## All of him, by `rise` (m).
func _raise(rise: float) -> void:
	_rise = rise
	if rise > 0.0:
		_s.set_bone_pose_position(_hips, _s.get_bone_pose_position(_hips) + _s.global_basis.inverse() * Vector3.UP * rise)


## A foot he stands or lands on: put back on the ground, the leg bends.
func _stand_on(leg: Array, hinge: Vector3, toe: float, most: float) -> float:
	var foot := _s.get_bone_global_pose(leg[2])
	var ball := _height(leg[3])
	var lift := clampf(maxf(toe - ball, _ground_ankle - _height(leg[2])), 0.0, most)
	if lift > 0.0005:
		foot.origin += _s.global_basis.inverse() * Vector3.UP * lift
		PoseCarry._stand(_s, leg, foot, hinge)
	return lift


## A leg that hangs over the ground comes down on it with its weight: the whole leg from the hip, then the shin if the knee
## is down first.
func _let_down(leg: Array, share: float) -> void:
	for bone: int in [leg[0], leg[1]]:
		var high := _height(leg[2]) - _ground_rest_ankle
		if high <= 0.0:
			return
		var room := high if bone == int(leg[1]) else minf(high, maxf(0.0, _height(leg[1]) - _ground_rest_knee) * 2.0)
		_lay(bone, leg[2], _height(leg[2]) - room * share, Vector3.ZERO, true)


## Turns `bone`, with all that hangs from it, until `end` is no longer in the ground.
func _lay(bone: int, end: int, least: float, out: Vector3, down: bool = false) -> void:
	var lack := least - _height(end) if down else _lacks(_height(end), least)
	if lack <= 0.0 and not down:
		return
	var a := _s.global_transform * _s.get_bone_global_pose(bone).origin
	var way := _s.global_transform * _s.get_bone_global_pose(end).origin - a
	var long := way.length()
	var flat := way.slide(Vector3.UP)
	# An arm under him or across him has no way: to its own side.
	flat += out * long * maxf(0.0, _ground_out - flat.dot(out) / long) * clampf(lack / 0.05, 0.0, 1.0)
	if flat.length() < 0.001:
		return
	var up := clampf((way.y + lack) / long, -1.0, 1.0)
	var goal := flat.normalized() * sqrt(1.0 - up * up) + Vector3.UP * up
	var back := _s.global_basis.inverse()
	var turn := LimbSolver.arc(back * way, back * goal).get_rotation_quaternion()
	var above := _s.get_bone_global_pose(_s.get_bone_parent(bone)).basis.get_rotation_quaternion()
	var own := _s.get_bone_global_pose(bone).basis.get_rotation_quaternion()
	_s.set_bone_pose_rotation(bone, (above.inverse() * turn * own).normalized())


## What is missing to `least`, coming in little by little over the last centimeter.
static func _lacks(height: float, least: float) -> float:
	var lack := least - height
	if lack <= -0.01:
		return 0.0
	return lack if lack >= 0.01 else (lack + 0.01) * (lack + 0.01) / 0.04


func _height(bone: int) -> float:
	return (_s.global_transform * _s.get_bone_global_pose(bone).origin).y - _floor


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _ground_ankle: float = _n("ground_ankle", 0.05)
var _ground_down_speed: float = _n("ground_down_speed", 2.5)
var _ground_elbow: float = _n("ground_elbow", 0.045)
var _ground_from: float = _n("ground_from", 0.45)
var _ground_hand: float = _n("ground_hand", 0.03)
var _ground_knee: float = _n("ground_knee", 0.055)
var _ground_lift_speed: float = _n("ground_lift_speed", 1.2)
var _ground_out: float = _n("ground_out", 0.35)
var _ground_out_fades: float = _n("ground_out_fades", 0.08)
var _ground_rest_ankle: float = _n("ground_rest_ankle", 0.075)
var _ground_rest_hips: float = _n("ground_rest_hips", 0.24)
var _ground_rest_knee: float = _n("ground_rest_knee", 0.085)
var _ground_rest_seconds: float = _n("ground_rest_seconds", 0.3)
var _ground_step_from: float = _n("ground_step_from", 2.0)
var _ground_step_full: float = _n("ground_step_full", 8.0)
var _ground_way: float = _n("ground_way", 0.05)
var _ground_way_comes: float = _n("ground_way_comes", 8.0)
var _ground_way_falls: float = _n("ground_way_falls", 4.0)
var _ground_way_from: float = _n("ground_way_from", 2.0)
var _ground_way_full: float = _n("ground_way_full", 8.0)
var _ground_way_rate: float = _n("ground_way_rate", 1.5)
