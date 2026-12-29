class_name HandsDown
extends RefCounted
## He pushes himself up on his hands (GetUp, look only), at the end of the look:
##  - near the ground a hand opens onto it: palm down, bent at the wrist. In the recordings it goes on in line with the forearm,
##    10 cm into the ground;
##  - its wrist is as high as that hand needs, its arm bends for it, whatever the length of his arms;
##  - from the moment he pushes, a hand that has come down stays where it is until it leaves the ground again.
## Numbers: data/config/animation.json (hands_down).

## It has something to forget.
var used: bool = false
var held: Array[bool] = [false, false]
var _s: Skeleton3D
## Places of the palm that touch the ground: along the hand, out of the palm (m, in the space of the hand).
var _palm: Array[Vector3] = []
var _spot: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## The way across each hand when it was set down (world, flat).
var _across: Array[Vector3] = [Vector3.RIGHT, Vector3.RIGHT]
var _was: Array[Vector3] = [Vector3.INF, Vector3.INF]
## What was left when a hand left the ground, given back little by little (0..1).
var _off: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _back: Array[float] = [1.0, 1.0]


func setup(clips: ClipBlender, body: String) -> void:
	_s = clips.skeleton
	var palms: Dictionary = (Config.get_value("animation", "hands_down", {}) as Dictionary).get("palms", {})
	for place: Array in palms.get(body, palms.get("", [])):
		_palm.append(Vector3(0.0, place[0], place[1]))


func reset() -> void:
	used = false
	for i in range(2):
		held[i] = false
		_was[i] = Vector3.INF
		_back[i] = 1.0


## After GroundKeeper, which leaves a held forearm alone. `ground`: the height of the court (world); `arms`: upper arm, forearm and
## hand of each side; `pushes`: he is where he pushes himself up.
func finish(delta: float, ground: float, arms: Array, pushes: bool) -> void:
	if delta <= 0.0:
		return
	used = true
	for i in range(2):
		var arm: Array = arms[i]
		if int(arm[2]) < 0:
			continue
		var at := _at(arm[2])
		var high := at.y - ground
		var speed := INF if _was[i] == Vector3.INF else (at - _was[i]).slide(Vector3.UP).length() / delta
		_was[i] = at
		var shift := Vector3.ZERO
		if held[i]:
			shift = (_spot[i] - at).slide(Vector3.UP)
			if high > _leaves or shift.length() > _far:
				held[i] = false
				_back[i] = 0.0
				_off[i] = shift
		elif pushes and high < _lands and speed < _still and _back[i] >= 1.0:
			held[i] = true
			_spot[i] = at
			_across[i] = _flat_across(_turn(arm[2]))
		if not held[i] and _back[i] < 1.0:
			_back[i] = minf(1.0, _back[i] + delta / _gives_back)
			shift = _off[i] * (1.0 - smoothstep(0.0, 1.0, _back[i]))
		var hand := _open(i, arm, at, high)
		var least := ground
		for place in _palm:
			least = maxf(least, ground - (hand * place).y * _s.global_basis.get_scale().y)
		_reach(arm, Vector3(at.x, _over(at.y, least), at.z) + shift, hand)


## The turn of the hand (world), opened onto the ground as far as it is near it.
func _open(i: int, arm: Array, at: Vector3, high: float) -> Quaternion:
	var own := _turn(arm[2])
	var near := 1.0 - smoothstep(_opens_full, _opens_from, high)
	var across := own * Vector3.RIGHT
	var flat := _flat_across(own)
	if not held[i] and _back[i] >= 1.0:
		# A hand on its edge or on its back stays as it is.
		near *= smoothstep(0.35, 0.65, across.slide(Vector3.UP).length()) * (1.0 - smoothstep(0.3, 0.6, (own * Vector3.BACK).y))
	else:
		flat = flat.slerp(_across[i], 1.0 if held[i] else 1.0 - smoothstep(0.0, 1.0, _back[i])).slide(Vector3.UP).normalized()
	if near <= 0.0:
		return own
	# Palm down; no further from the forearm than a wrist bends.
	var along := Vector3.DOWN.cross(flat)
	var fore := (at - _at(arm[1])).normalized()
	var over := along.angle_to(fore) - deg_to_rad(_bends)
	if over > 0.0:
		along = along.slerp(fore, over / along.angle_to(fore)).slide(flat).normalized()
	return own.slerp(Basis(flat, along, flat.cross(along)).get_rotation_quaternion(), near)


static func _flat_across(turn: Quaternion) -> Vector3:
	var flat := (turn * Vector3.RIGHT).slide(Vector3.UP)
	return flat.normalized() if flat.length() > 0.01 else Vector3.RIGHT


## The higher of the two, one going over into the other within 2 cm.
static func _over(height: float, least: float) -> float:
	var part := clampf(0.5 + (height - least) / 0.04, 0.0, 1.0)
	return lerpf(least, height, part) + 0.01 * 4.0 * part * (1.0 - part) * 0.5


func _reach(arm: Array, goal: Vector3, hand: Quaternion) -> void:
	var to_world := _s.global_basis.get_rotation_quaternion()
	var here := _s.global_transform.affine_inverse() * goal
	var upper := _s.get_bone_global_pose(arm[0])
	var fore := _s.get_bone_global_pose(arm[1])
	var turns := LimbSolver.solve(upper.origin, fore.origin, _s.get_bone_global_pose(arm[2]).origin, here, 0.985)
	var above := _s.get_bone_global_pose(_s.get_bone_parent(arm[0])).basis.get_rotation_quaternion()
	var new_upper := (turns[0] as Basis).get_rotation_quaternion() * upper.basis.get_rotation_quaternion()
	var new_fore := (turns[1] as Basis).get_rotation_quaternion() * fore.basis.get_rotation_quaternion()
	_s.set_bone_pose_rotation(arm[0], (above.inverse() * new_upper).normalized())
	_s.set_bone_pose_rotation(arm[1], (new_upper.inverse() * new_fore).normalized())
	_s.set_bone_pose_rotation(arm[2], (new_fore.inverse() * to_world.inverse() * hand).normalized())


func _turn(bone: int) -> Quaternion:
	return (_s.global_basis.get_rotation_quaternion() * _s.get_bone_global_pose(bone).basis.get_rotation_quaternion()).normalized()


func _at(bone: int) -> Vector3:
	return _s.global_transform * _s.get_bone_global_pose(bone).origin


static func _n(key: String, fallback: float) -> float:
	return float((Config.get_value("animation", "hands_down", {}) as Dictionary).get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _bends: float = _n("bends", 78.0)
var _far: float = _n("far", 0.16)
var _gives_back: float = _n("gives_back", 0.2)
var _lands: float = _n("lands", 0.05)
var _leaves: float = _n("leaves", 0.065)
var _opens_from: float = _n("opens_from", 0.26)
var _opens_full: float = _n("opens_full", 0.1)
var _still: float = _n("still", 0.9)
