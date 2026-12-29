class_name WingLook
extends RefCounted
## Where a player who runs on the wing with the ball looks before he crosses (look only): at who waits in
## front of the goal, with a quick look down at the ball for each of his touches and just before the strike,
## then back at them. Numbers: data/config/animation.json (look_wing_*).

## Whom he watches in front of the goal, and seconds before he may choose another one.
var _mate: Player = null
var _left: float = 0.0


## The point he looks at in front of the goal, or Vector3.INF: he is not in a place to cross.
func target(delta: float, a: PlayerAnimator, place: Vector3) -> Vector3:
	if not is_instance_valid(a.team) or not a.has_ball or a.keeper or not wide(place, a.team.attack_sign):
		_mate = null
		_left = 0.0
		return Vector3.INF
	_left -= delta
	if _left <= 0.0 or not is_instance_valid(_mate):
		_mate = _in_front_of_goal(a, place)
		_left = _look_wing_keep_seconds
	if not is_instance_valid(_mate):
		return Vector3.INF
	return _mate.global_position + Vector3.UP * _look_far_height


## On the side of the court and near the opponents' goal.
static func wide(place: Vector3, attack_sign: float) -> bool:
	return absf(place.z) > _n("look_wing_side", 4.0) and place.x * attack_sign > _n("look_wing_from", 0.0)


## The teammate he could cross to: across the court from him, the nearest to the goal.
static func _in_front_of_goal(a: PlayerAnimator, place: Vector3) -> Player:
	var best: Player = null
	for mate: Player in a.team.players:
		var at := mate.global_position
		if mate.is_keeper or at.distance_to(place) < 2.0 or (at.z - place.z) * signf(place.z) > -2.0:
			continue
		if not is_instance_valid(best) or at.x * a.team.attack_sign > best.global_position.x * a.team.attack_sign:
			best = mate
	return best


## animation.json, asked for many times a picture.
static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return _numbers.get(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _look_far_height: float = _n("look_far_height", 1.3)
var _look_wing_keep_seconds: float = _n("look_wing_keep_seconds", 0.8)
