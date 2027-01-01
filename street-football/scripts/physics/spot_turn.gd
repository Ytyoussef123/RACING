class_name SpotTurn
extends RefCounted
## Turning on the spot, with the ball or without: standing, walking or slowly on his way, he comes round like somebody with weight. The
## turn gathers speed, goes at a person's pace and dies out softly, and he sets off as he comes round, not sideways or
## backward under a body that still looks the other way. At a jog his way bends as before, only his body comes round softer
## (pivot_run_*). At a sprint nothing changes.
## Without the ball (alone_*): the first quarter quickly on the planted foot, the rest in small steps, slower and slower.
## Pure simulation (PlayerMotion). Numbers: data/config/player.json (pivot_*).

## His body turns as said here now.
var on: bool = false
## 0..1: how much this counts now (1 standing or walking, 0 at a run).
var slow: float = 0.0
## Radians he still has to turn (+ to his left), 0 when he is not turning on the spot.
var left: float = 0.0
## How fast he turns now (radians per second, + to his left).
var spin: float = 0.0
## Which way he turns right round (+1 left, -1 right), when both are as short: his good foot rolls the ball back.
var good_side: float = -1.0

## 0..1: how much his body turns softly at a run too (1 at a jog, 0 at a sprint), as he began this turn.
var _soft: float = 1.0

## With the ball, or without it.
var _alone: bool = false
var _from: float
var _to: float
var _fastest: float
var _gathers: float
var _run_fastest: float
var _run_gathers: float
var _run_to: float
var _run_none: float
var _dies: float
var _free: float
var _shut: float
var _least: float
var _either: float


func _init() -> void:
	_take_numbers("pivot_")
	_either = deg_to_rad(_n("pivot_either_side_degrees", 160.0))


## The numbers for a turn with the ball ("pivot_") or without ("alone_").
func _take_numbers(kind: String) -> void:
	_from = _n(kind + "speed_from", 2.0)
	_to = _n(kind + "speed_to", 3.2)
	_fastest = deg_to_rad(_n(kind + "degrees", 330.0))
	_gathers = deg_to_rad(_n(kind + "gathers", 2400.0))
	_run_fastest = deg_to_rad(_n(kind + "run_degrees", 420.0))
	_run_gathers = deg_to_rad(_n(kind + "run_gathers", 4500.0))
	_run_to = _n(kind + "run_speed_to", 4.0)
	_run_none = _n(kind + "run_speed_none", 4.6)
	_dies = deg_to_rad(_n(kind + "dies", 1900.0))
	_free = deg_to_rad(_n(kind + "free_degrees", 12.0))
	_shut = deg_to_rad(_n(kind + "shut_degrees", 65.0))
	_least = _n(kind + "least_speed", 0.12)


func reset() -> void:
	on = false
	slow = 0.0
	left = 0.0
	spin = 0.0
	_soft = 1.0


func copy_from(other: SpotTurn) -> void:
	on = other.on
	slow = other.slow
	left = other.left
	spin = other.spin
	good_side = other.good_side
	_soft = other._soft
	if other._alone != _alone:
		_alone = other._alone
		_take_numbers("alone_" if _alone else "pivot_")


## 0..1: how much he is seen turning on the spot (his look only).
func shown() -> float:
	return slow * smoothstep(0.05, 0.6, absf(left))


## How much of his speed he may have the way he wants to go, `away` radians from the way he looks: little as long as he
## has his side or his back to it.
func goes(away: float) -> float:
	return lerpf(1.0, lerpf(1.0, _least, smoothstep(_free, _shut, absf(away))), slow)


## What is left to turn from `yaw` to `wanted` (radians): right round, the way he has begun, else his good side.
func way(yaw: float, wanted: float) -> float:
	var diff := wrapf(wanted - yaw, -PI, PI)
	if absf(diff) > _either:
		var side := signf(spin) if absf(spin) > 0.3 else good_side
		if side != 0.0 and signf(diff) != side:
			diff += TAU * side
	return diff


## One step of the turn: how far he turns now. `most`: what the game allows at this speed (radians per second), `mult`: his stats.
func step(diff: float, most: float, mult: float, delta: float) -> float:
	left = diff
	var hard := clampf(diff, -most * delta, most * delta)
	var weight := maxf(slow, _soft)
	if weight <= 0.0:
		spin = hard / delta
		return hard
	var fastest := lerpf(minf(most, _run_fastest * mult), _fastest * mult, slow)
	# As fast as he can still stop in time.
	var now := minf(fastest, sqrt(2.0 * _dies * mult * absf(diff)))
	spin = move_toward(spin, signf(diff) * now, lerpf(_run_gathers, _gathers, slow) * mult * delta)
	var turned := spin * delta
	if absf(turned) >= absf(diff) and signf(turned) == signf(diff):
		turned = diff
		spin = 0.0
	return lerpf(hard, turned, weight)


## `speed`: how fast he goes. `asked`: he turns like this now. `alone`: without the ball.
func update(speed: float, asked: bool, alone: bool = false) -> void:
	on = asked
	if alone != _alone:
		_alone = alone
		_take_numbers("alone_" if alone else "pivot_")
	slow = 1.0 - smoothstep(_from, _to, speed) if asked else 0.0
	if absf(left) < _free:
		# Between two turns: the next one is as soft as the speed he begins it with allows.
		_soft = 1.0 - smoothstep(_run_to, _run_none, speed)
	if not asked:
		left = 0.0
		spin = 0.0


## Seconds before he sets off the way he wants to go, `away` radians from the way he looks.
func waits(away: float) -> float:
	return seconds(maxf(0.0, absf(away) - _free)) * slow


## Seconds a turn of `angle` radians takes from standing still, for a player with these stats.
func seconds(angle: float, mult: float = 1.0) -> float:
	var up := _fastest * mult / (_gathers * mult)
	var down := _fastest * mult / (_dies * mult)
	var ramps := _fastest * mult * (up + down) * 0.5
	if absf(angle) < ramps:
		# He never gets to his fastest.
		var top := sqrt(2.0 * absf(angle) / (1.0 / (_gathers * mult) + 1.0 / (_dies * mult)))
		return top / (_gathers * mult) + top / (_dies * mult)
	return up + down + (absf(angle) - ramps) / (_fastest * mult)


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
