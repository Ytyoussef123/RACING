class_name FootSupport
extends RefCounted
## Somebody carries his weight on a foot (look only): running, both feet are off the ground only for a
## moment. The recordings respect it, but a foot sent to the ball, a joined movement or a change of
## direction can take both away. Then the foot that is nearest to the ground under him comes down and
## carries him until the body has passed over it or the other foot has landed.
## Numbers: data/config/animation.json (support_*).

## How far each foot is brought down (0: as recorded, 1: on the ground), left first.
var weight: Array[float] = [0.0, 0.0]
## 1: a foot is on the ground; it goes to 0 when none is.
var grounded: float = 1.0
## Seconds with both feet in the air, and the most before one comes down.
var air: float = 0.0
var air_most: float = 0.16

var _who: int = -1


func reset() -> void:
	weight = [0.0, 0.0]
	grounded = 1.0
	air = 0.0
	_who = -1


## `down`: which feet are planted. `at`: where the feet are. `soles`: how high they are over the ground.
## `busy`: the feet that have something else to do. `hips`: where his hips are, `way`: where he goes. `allowed`: this
## movement needs its feet on the ground.
func update(delta: float, down: Array[bool], at: Array[Vector3], soles: Array[float], busy: Array[bool], hips: Vector3, way: Vector3, allowed: bool) -> void:
	if delta <= 0.0:
		return
	var any := down[0] or down[1]
	air = 0.0 if any else air + delta
	grounded = move_toward(grounded, 1.0 if any else 0.0, delta / _support_sink_seconds)
	if not allowed:
		_who = -1
	elif _who < 0:
		if air > air_most:
			_who = _nearest(at, soles, busy, hips, way)
	elif busy[_who] or down[1 - _who] or weight[_who] >= 1.0 and not down[_who]:
		# The other one carries him, or the body has left this one behind.
		_who = -1
	for i in range(2):
		weight[i] = move_toward(weight[i], 1.0 if i == _who else 0.0,
			delta / (_support_down_seconds if i == _who else _support_up_seconds))


## The foot that has the shortest way to the ground under him (-1: none can).
func _nearest(at: Array[Vector3], soles: Array[float], busy: Array[bool], hips: Vector3, goes: Vector3) -> int:
	var best := -1
	var least := INF
	for i in range(2):
		# Behind him it could not carry him for long: the one that comes in front does.
		if busy[i] or (at[i] - hips).dot(goes) < -_support_behind:
			continue
		var out := Vector2(at[i].x - hips.x, at[i].z - hips.z).length()
		var way := soles[i] + maxf(0.0, out - _support_reach)
		if way < least and way < _support_way_most:
			least = way
			best = i
	return best


## animation.json, asked for many times a picture.
static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return _numbers.get(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _support_behind: float = _n("support_behind", 0.05)
var _support_down_seconds: float = _n("support_down_seconds", 0.07)
var _support_reach: float = _n("support_reach", 0.4)
var _support_sink_seconds: float = _n("support_sink_seconds", 0.12)
var _support_up_seconds: float = _n("support_up_seconds", 0.12)
var _support_way_most: float = _n("support_way_most", 0.4)
