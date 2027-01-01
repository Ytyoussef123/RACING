class_name BodyWay
extends RefCounted
## Which way his body is shown (ModelDriver): steady while he hesitates, a little late in a sudden turn, half way to a ball he goes to.

var _cfg: Dictionary = Config.get_section("animation")
## The way the body is shown (radians): see _steady.
var _shown_way: float = 0.0
var _steady_off: float = 0.0
## The way he faces, without turns of a full circle, and what his body still has to turn (_follow_way).
var _way: float = INF
var _behind: float = 0.0
var _turns: PoseCarryPlace = PoseCarryPlace.new()
## How far his body is turned from the ball he goes to (_chase_turn).
var _chase: float = 0.0


## How much his legs keep going the way he runs while his body turns to the ball's way: less in a curled shot, whose
## leg swings toward the goal (hard_travel_share).
func _legs_run(d: ModelDriver) -> float:
	if d._a.action != HardShot.CURL or d._a.lead <= 0.0:
		return 1.0
	return lerpf(1.0, float(HardShot.value(d._a.clip, "hard_travel_share", 0.3)), 1.0 - smoothstep(0.12, 0.4, d._a.action_time - d._a.lead))


## Waiting for a ball he hesitates by a few degrees, several times a second: the body does not show it.
## It stays within steady_degrees of where he faces, and comes back to it slowly.
func _steady(d: ModelDriver, delta: float, facing: Vector3) -> float:
	var way := atan2(facing.x, facing.z)
	var most := deg_to_rad(_steady_degrees)
	if not d._a.awaiting:
		# What is left of it goes away.
		most = minf(most, absf(_steady_off) * exp(-_steady_out_rate * delta))
	var off := clampf(wrapf(_shown_way - way, -PI, PI), -most, most) * exp(-_steady_rate * delta)
	_shown_way = way + off
	_steady_off = off
	return off


## A ball that has gone to one side: the game turns him to it for a few steps, then back. His body does not swing there
## and back: it stays between the ball and where he takes it (chase_share of the way), his feet go to it.
func _chase_turn(d: ModelDriver, delta: float, facing: Vector3) -> float:
	var goal := 0.0
	if d._a.carries != Vector3.ZERO and d._a.action.is_empty():
		var most := deg_to_rad(_chase_turn_max)
		goal = clampf(wrapf(atan2(d._a.carries.x, d._a.carries.z) - atan2(facing.x, facing.z), -PI, PI), -most, most) * _chase_share
	_chase += clampf(goal - _chase, -_chase_rate * delta, _chase_rate * delta)
	return _chase


## The game turns him at once, or begins to turn him at full speed (a tackle that missed, a step-over): a body has
## weight, it follows within way_seconds. What is still to turn (radians), nothing in an ordinary turn.
func _follow_way(d: ModelDriver, delta: float, facing: Vector3) -> float:
	var now := atan2(facing.x, facing.z)
	_way = now if _way == INF else _way + wrapf(now - _way, -PI, PI)
	if delta <= 0.0:
		return _turns.glide.value().y
	var seconds := _way_seconds
	if d._a.lead > 0.0 and d._a.action_time < d._a.lead:
		# He faces the ball when he plays it.
		seconds = clampf((d._a.lead - d._a.action_time) * 0.8, 0.05, seconds)
	# What KickStance has already taken away is not followed as well, or his body would swing the other way and back.
	var at := Vector3(0.0, _way - d._stance.kept, 0.0)
	return _turns.follow(delta, at, _turns.jumps(delta, at, _way_jump) and not d._a.action.begins_with("celebrate") and not GetUp.playing(d._a), seconds, INF).y


func _n(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _chase_rate: float = _n("chase_rate", 7.0)
var _chase_share: float = _n("chase_share", 0.65)
var _chase_turn_max: float = _n("chase_turn_max", 70.0)
var _steady_degrees: float = _n("steady_degrees", 7.0)
var _steady_out_rate: float = _n("steady_out_rate", 10.0)
var _steady_rate: float = _n("steady_rate", 3.0)
var _way_jump: float = _n("way_jump", 5.0)
var _way_seconds: float = _n("way_seconds", 0.18)
