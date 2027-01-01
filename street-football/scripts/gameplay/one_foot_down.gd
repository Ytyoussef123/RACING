class_name OneFootDown
extends RefCounted
## A man who runs or turns is carried by a foot (look only): both are off the ground for a moment only. In a hard turn, or joining two
## movements, both of his feet were on their way at once: he floated a few centimeters over the ground, and his feet went with him.
## After down_air seconds without a foot on the ground, the one that is nearest to it under him comes down, stays where it lands, and carries
## him until the other one is down or his body has passed it. FootWeight, after this, takes it there as fast as a foot goes.
## After JointLimits, before BallApart. Numbers: data/config/animation.json (down_*).

var _s: Skeleton3D
## How high the ankle and the ball of a foot that stands are (in the skeleton), how the foot is turned then.
var _ankle_rest: float = 0.0
var _toe_rest: float = 0.0
var _flat: Array[Basis] = []
## Seconds without a foot on the ground.
var air: float = 0.0
## The foot that carries him (-1: as the movement has them), where its ankle is (world), for how long already.
var who: int = -1
var _spot: Vector3 = Vector3.ZERO
var _since: float = 0.0
## The one that carried him before, and for how long it has been on its way back to the movement.
var _let_go: int = -1
var _gone: float = 0.0
var _turn: Basis = Basis()
## Each foot as it was drawn at the last picture: its ankle (world), how high its sole was, how fast it went, how it was turned.
var _at: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _high: Array[float] = [0.0, 0.0]
var _goes: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _turned: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]


func setup(clips: ClipBlender, legs: Array) -> void:
	_s = clips.skeleton
	_ankle_rest = _s.get_bone_global_rest(legs[0][2]).origin.y
	_toe_rest = _s.get_bone_global_rest(legs[0][3]).origin.y
	for leg: Array in legs:
		_flat.append(_s.get_bone_global_rest(leg[2]).basis.orthonormalized())


func reset() -> void:
	air = 0.0
	who = -1
	_at.fill(Vector3.INF)


## `free`: each foot that has something else to do (it plays the ball, it stands beside the one he kicks).
## `velocity`: how fast he goes (world). `may_fly`: a movement that leaves the ground.
## `planted`: each foot that the movement itself has on the ground (FootPlanter).
func finish(delta: float, legs: Array, hinges: Array[Vector3], free: Array[bool], velocity: Vector3, may_fly: bool, planted: Array[bool]) -> void:
	_since += delta
	_gone += delta
	if delta <= 0.0 or _at[0] == Vector3.INF:
		air = 0.0
		return
	var down: Array[bool] = [_high[0] < _down_low, _high[1] < _down_low]
	for i in range(2):
		if planted[i] and i != who and _height(legs[i]) < _down_low:
			# It lands now, by itself: taken somewhere else, it went along over the ground with him.
			down[i] = true
	air = 0.0 if down[0] or down[1] or may_fly else air + delta
	if who >= 0 and (may_fly or free[who] or down[1 - who] and _since > _down_least or not _holds(who, legs, velocity)):
		if _since > _down_least:
			# It has carried him: the next one may take as long again to come.
			air = 0.0
		_let_go = who
		_gone = 0.0
		who = -1
	if who < 0 and air > _down_air and (air > _down_air_most or not _comes_down(0) and not _comes_down(1)):
		_choose(legs, free, velocity)
	var body := _s.global_basis.orthonormalized()
	if _let_go >= 0 and _let_go != who and _gone < _down_back:
		# Back to how the movement turns it, as fast as a foot turns.
		var left := _s.get_bone_global_pose(legs[_let_go][2])
		left.basis = body.inverse() * _turns_to(_let_go, body * left.basis.orthonormalized(), delta)
		PoseCarry._stand(_s, legs[_let_go], left, hinges[_let_go])
	if who < 0:
		return
	var foot := _s.get_bone_global_pose(legs[who][2])
	foot.origin = _s.global_transform.affine_inverse() * _spot
	# It points where it pointed when it landed: his body turns over it.
	if _turn == Basis() or not lands() == who:
		_turn = body * LimbSolver.sole_flat(foot.basis.orthonormalized(), _flat[who], 1.0)
	foot.basis = body.inverse() * _turns_to(who, _turn, delta)
	PoseCarry._stand(_s, legs[who], foot, hinges[who])


## From how the foot was drawn to `wanted` (world): flat at once, its toes jumped.
func _turns_to(i: int, wanted: Basis, delta: float) -> Basis:
	var to := wanted.get_rotation_quaternion()
	var by := _turned[i].angle_to(to)
	return Basis(_turned[i].slerp(to, minf(1.0, _down_turns * delta / maxf(0.0001, by))))


## After everything: where his feet are drawn. `toes`: how high the ball of each is (FootSkims): while one of them is down, he needs nothing.
func watch(delta: float, legs: Array, toes: Array[float]) -> void:
	if delta <= 0.0:
		return
	if who < 0 and _gone > _down_back and (toes[0] < _down_low or toes[1] < _down_low):
		_at[0] = Vector3.INF
		_at[1] = Vector3.INF
		return
	var unit := _s.global_basis.get_scale().y
	var ground := _s.global_position.y
	for i in range(2):
		var foot := _s.get_bone_global_pose(legs[i][2])
		var ankle := _s.global_transform * foot.origin
		var toe := (_s.global_transform * _s.get_bone_global_pose(legs[i][3]).origin).y
		_goes[i] = Vector3.ZERO if _at[i] == Vector3.INF else (ankle - _at[i]) / delta
		_at[i] = ankle
		_turned[i] = (_s.global_basis.orthonormalized() * foot.basis.orthonormalized()).get_rotation_quaternion()
		_high[i] = minf(ankle.y - _ankle_rest * unit, toe - _toe_rest * unit) - ground


## How high the sole of this leg's foot is now (m).
func _height(leg: Array) -> float:
	var unit := _s.global_basis.get_scale().y
	var ankle := (_s.global_transform * _s.get_bone_global_pose(leg[2]).origin).y
	var toe := (_s.global_transform * _s.get_bone_global_pose(leg[3]).origin).y
	return minf(ankle - _ankle_rest * unit, toe - _toe_rest * unit) - _s.global_position.y


## It lands by itself in a moment.
func _comes_down(i: int) -> bool:
	return _high[i] > _down_hovers and _high[i] + _goes[i].y * _down_soon < _down_low


## The foot that leaves the ground now (-1: none): it is lifted first, then it goes (FootSkims).
func leaves() -> int:
	return _let_go if _gone < _down_lifts else -1


## It carries him, or it has just been let go: no kick hurries it (FootWeight).
func has(i: int) -> bool:
	return who == i or _let_go == i and _gone < _down_back


## It is at its place, or as good as: it lands, it does not pass over the ground any more (FootSkims).
func lands() -> int:
	return who if who >= 0 and Vector2(_at[who].x - _spot.x, _at[who].z - _spot.z).length() < _down_near else -1


## The foot with the shortest way to the ground under him, and where it lands: a little ahead of him, he goes over it.
func _choose(legs: Array, free: Array[bool], velocity: Vector3) -> void:
	var best := INF
	for i in range(2):
		if free[i] or _high[i] > _down_high:
			continue
		var spot := _lands(i, legs, velocity)
		if spot == Vector3.INF:
			continue
		var way := spot.distance_to(_at[i])
		if way < best and way < _down_way:
			best = way
			who = i
			_spot = spot
	_since = 0.0
	_turn = Basis()


## Where that foot can stand, nearest to where it is going: as far from his hip as his leg reaches when it lands (INF: nowhere).
func _lands(i: int, legs: Array, velocity: Vector3) -> Vector3:
	var hip := _s.global_transform * _s.get_bone_global_pose(legs[i][0]).origin + velocity * _down_ahead
	var unit := _s.global_basis.get_scale().y
	var floor_at := _s.global_position.y + _ankle_rest * unit
	var leg := (_s.get_bone_rest(legs[i][1]).origin.length() + _s.get_bone_rest(legs[i][2]).origin.length()) * unit * _down_stretch
	var out := leg * leg - (hip.y - floor_at) * (hip.y - floor_at)
	if out <= 0.0:
		return Vector3.INF
	var at := _at[i] + Vector3(_goes[i].x, 0.0, _goes[i].z).limit_length(_down_fastest) * _down_seconds
	var from := Vector3(at.x - hip.x, 0.0, at.z - hip.z).limit_length(minf(_down_reach, sqrt(out)))
	return Vector3(hip.x + from.x, floor_at, hip.z + from.z)


## His leg still reaches it, and it is not too far behind him.
func _holds(i: int, legs: Array, velocity: Vector3) -> bool:
	var hips := _s.global_transform * _s.get_bone_global_pose(_s.get_bone_parent(legs[i][0])).origin
	var to := Vector3(_spot.x - hips.x, 0.0, _spot.z - hips.z)
	if velocity.length() > 0.5 and to.dot(velocity.normalized()) < -_down_behind:
		return false
	# Turned over it as far as a leg turns.
	if _turn != Basis():
		var ahead := _turn * _flat[i].inverse() * Vector3.BACK
		var body := _s.global_basis.z
		if absf(wrapf(atan2(ahead.x, ahead.z) - atan2(body.x, body.z), -PI, PI)) > _down_turned:
			return false
	# It lands where he will be in a moment.
	if _since < _down_ahead:
		return true
	var hip := _s.get_bone_global_pose(legs[i][0]).origin
	var leg := _s.get_bone_rest(legs[i][1]).origin.length() + _s.get_bone_rest(legs[i][2]).origin.length()
	return hip.distance_to(_s.global_transform.affine_inverse() * _spot) < leg


func _n(key: String, fallback: float) -> float:
	return LimbPlacer._n(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _down_ahead: float = _n("down_ahead", 0.05)
var _down_air: float = _n("down_air", 0.22)
var _down_air_most: float = _n("down_air_most", 0.26)
var _down_back: float = _n("down_back", 0.15)
var _down_behind: float = _n("down_behind", 0.32)
var _down_fastest: float = _n("down_fastest", 3.0)
var _down_high: float = _n("down_high", 0.14)
var _down_hovers: float = _n("down_hovers", 0.042)
var _down_least: float = _n("down_least", 0.05)
var _down_lifts: float = _n("down_lifts", 0.05)
var _down_low: float = _n("down_low", 0.03)
var _down_near: float = _n("down_near", 0.05)
var _down_reach: float = _n("down_reach", 0.35)
var _down_seconds: float = _n("down_seconds", 0.04)
var _down_soon: float = _n("down_soon", 0.06)
var _down_stretch: float = _n("down_stretch", 0.985)
var _down_turned: float = deg_to_rad(_n("down_turned_degrees", 70.0))
var _down_turns: float = deg_to_rad(_n("down_turns_degrees", 900.0))
var _down_way: float = _n("down_way", 0.25)
