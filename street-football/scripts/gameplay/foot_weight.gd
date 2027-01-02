class_name FootWeight
extends RefCounted
## His feet weigh something (look only): a foot goes on its way, it does not change its speed at once. Another movement, a limit of a
## joint, the ball in the way or a place that changed moved a foot by up to 25 cm in one picture. Each foot follows the
## place asked for and gains or loses at most `most` (m/s in a second); what it is late it makes up within a few pictures.
## Nothing is changed in a movement that stays below that, as all recorded ones do. Its strike on the ground is free: the
## ground stops a foot at once. After JointLimits and BallApart, before FootSkims.
## Numbers: data/config/animation.json (weight_*).

## The most a foot changes its speed (m/s in a second): any foot, the one that plays the ball, the one that kicks.
var usual: float = _n("weight_usual", 230.0)
var ball: float = _n("weight_ball", 300.0)
var kick: float = _n("weight_kick", 1100.0)

## The feet that OneFootDown puts on the ground: they come down and stop like a foot that goes somewhere, not struck still by the ground.
var held: Array[bool] = [false, false]

var _s: Skeleton3D
## Where each ankle is shown, how fast it goes, and where it was asked at the last picture (world).
var _at: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _speed: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _asked: Array[Vector3] = [Vector3.INF, Vector3.INF]


func setup(clips: ClipBlender) -> void:
	_s = clips.skeleton


func reset() -> void:
	_at.fill(Vector3.INF)
	_speed.fill(Vector3.ZERO)
	_asked.fill(Vector3.INF)


## Its next movement begins from where it was drawn (PoseCarry.drawn): what it was late is in that already.
func begins(i: int) -> void:
	_asked[i] = _at[i]


## How far that foot is behind the place asked for (m).
func late(i: int) -> float:
	return 0.0 if _asked[i] == Vector3.INF else _at[i].distance_to(_asked[i])


## `ground`: the height of the balls of his feet when he stands (world). `most`: the most each foot may change its speed.
## `free`: he slides, falls or gets up, as recorded: what a foot was late goes away within weight_away seconds, and no more comes.
func finish(delta: float, ground: float, legs: Array, hinges: Array[Vector3], most: Array[float], free: bool) -> void:
	if delta <= 0.0:
		return
	for i in range(2):
		var foot := _s.get_bone_global_pose(legs[i][2])
		var asked := _s.global_transform * foot.origin
		if _asked[i] == Vector3.INF or asked.distance_to(_asked[i]) > _weight_lost:
			_at[i] = asked
			_speed[i] = Vector3.ZERO
			_asked[i] = asked
			continue
		var goes := (asked - _asked[i]) / delta
		if free:
			_at[i] = asked + (_at[i] - _asked[i]) * exp(-3.0 * delta / _weight_away)
			_speed[i] = goes
			_asked[i] = asked
			_put(legs[i], hinges[i], foot, _at[i] - asked)
			continue
		var late := _asked[i] - _at[i]
		var far := late.length()
		var toe := (_s.global_transform * _s.get_bone_global_pose(legs[i][3]).origin).y - ground
		var change := most[i]
		if not held[i] and toe < _weight_ground and far < _weight_near and Vector2(goes.x, goes.z).length() < _weight_stands:
			change = _weight_lands
		# As fast as it can still stop where it must be.
		var wanted := goes
		if far > 0.0001:
			wanted += late / far * minf(sqrt(change * far), far / delta)
		if change < kick and wanted.length() > maxf(_weight_fastest, goes.length()):
			wanted = wanted.limit_length(maxf(_weight_fastest, goes.length()))
		_speed[i] += (wanted - _speed[i]).limit_length(change * delta)
		_at[i] += _speed[i] * delta
		_asked[i] = asked
		var by := _at[i] - asked
		# Not into the ground for it.
		by.y = maxf(by.y, minf(0.0, -toe))
		_at[i] = asked + by
		_put(legs[i], hinges[i], foot, by)


func _put(leg: Array, hinge: Vector3, foot: Transform3D, by: Vector3) -> void:
	if by.length() > 0.0005:
		foot.origin += _s.global_basis.inverse() * by
		PoseCarry._stand(_s, leg, foot, hinge)


static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return float(_numbers.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _weight_away: float = _n("weight_away", 0.15)
var _weight_fastest: float = _n("weight_fastest", 17.0)
var _weight_ground: float = _n("weight_ground", 0.02)
var _weight_lands: float = _n("weight_lands", 900.0)
var _weight_lost: float = _n("weight_lost", 1.0)
var _weight_near: float = _n("weight_near", 0.03)
var _weight_stands: float = _n("weight_stands", 0.6)
