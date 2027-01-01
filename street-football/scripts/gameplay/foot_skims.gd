class_name FootSkims
extends RefCounted
## A foot that goes somewhere passes over the ground, it does not scrape it (look only), the last word on his feet: joining two
## movements, playing the ball or making way for it, a sole went along the ground at 2 to 10 m/s. The ball of a foot that moves
## is kept skim_height (m) over the ground, wholly from skim_to on, not at all below skim_from (m/s); as soon as it stops it is down.
## Numbers: data/config/animation.json (skim_*).

var _s: Skeleton3D
## The way the front of each shoe points, in the toe bone's own space.
var _ahead: Array[Vector3] = [Vector3.BACK, Vector3.BACK]
## Under each heel, in the ankle bone's own space.
var _heel: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _was: Array[Vector3] = [Vector3.INF, Vector3.INF]
## What is added to the height of each foot (m).
var _up: Array[float] = [0.0, 0.0]
## How high the ball of each foot is over where it is when he stands, as drawn (m).
var high: Array[float] = [0.0, 0.0]


func setup(clips: ClipBlender, legs: Array) -> void:
	_s = clips.skeleton
	for i in range(2):
		_ahead[i] = _s.get_bone_global_rest(legs[i][3]).basis.orthonormalized().inverse() * Vector3.BACK
		var ankle := _s.get_bone_global_rest(legs[i][2])
		_heel[i] = ankle.affine_inverse() * Vector3(ankle.origin.x, 0.0, ankle.origin.z - _skim_heel / _s.global_basis.get_scale().y)


func reset() -> void:
	_was.fill(Vector3.INF)
	_up.fill(0.0)


## `ground`: the height of the balls of his feet when he stands (world). `stands`: the foot he sets down beside the ball he kicks (0, 1,
## or -1: none, or he has played it): it has its own step, and it must be down before the strike;
## or the one that lands to carry him (OneFootDown). `leaves`: the foot that leaves the ground now (-1: none), lifted at once.
## `bends`: how far his toes are bent (radians). `planted`: each foot that stands in the movement (FootPlanter): what the others
## still move it by does not lift it.
func finish(delta: float, ground: float, legs: Array, hinges: Array[Vector3], stands: int, leaves: int, bends: Array[float], planted: Array[bool]) -> void:
	if delta <= 0.0:
		return
	for i in range(2):
		var toes := _s.global_transform * _s.get_bone_global_pose(legs[i][3])
		var at := toes.origin
		var flat := at.slide(Vector3.UP)
		var speed := 0.0 if _was[i] == Vector3.INF else _was[i].distance_to(flat) / delta
		_was[i] = flat
		# A foot that points down has the tip of its shoe lower than the ball of it, as far as his toes do not bend (ToeBend), one that points up
		# its heel.
		at.y -= sin(maxf(0.0, asin(clampf(-(toes.basis.orthonormalized() * _ahead[i]).y, -1.0, 1.0)) - bends[i])) * _skim_tip
		at.y = minf(at.y, ground + (_s.global_transform * (_s.get_bone_global_pose(legs[i][2]) * _heel[i])).y - _s.global_position.y)
		var wanted := maxf(0.0, _skim_height - maxf(-0.03, at.y - ground)) * (1.0 if i == leaves else (smoothstep(_skim_stands_from, _skim_stands_to, speed) if planted[i] else smoothstep(_skim_from, _skim_to, speed))) if speed < _skim_lost and i != stands else 0.0
		_up[i] = wanted if wanted > _up[i] else maxf(wanted, _up[i] - _skim_falls * delta)
		# One that comes up by itself needs no help.
		_up[i] = minf(_up[i], maxf(0.0, _skim_height - maxf(-0.03, at.y - ground)))
		high[i] = at.y - ground + _up[i]
		if _up[i] > 0.0005:
			var foot := _s.get_bone_global_pose(legs[i][2])
			foot.origin += _s.global_basis.inverse() * (Vector3.UP * _up[i])
			PoseCarry._stand(_s, legs[i], foot, hinges[i])


static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return float(_numbers.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _skim_falls: float = _n("skim_falls", 1.8)
var _skim_from: float = _n("skim_from", 0.3)
var _skim_heel: float = _n("skim_heel", 0.05)
var _skim_height: float = _n("skim_height", 0.036)
var _skim_lost: float = _n("skim_lost", 30.0)
var _skim_stands_from: float = _n("skim_stands_from", 0.8)
var _skim_stands_to: float = _n("skim_stands_to", 2.0)
var _skim_tip: float = _n("skim_tip", 0.07)
var _skim_to: float = _n("skim_to", 1.0)
