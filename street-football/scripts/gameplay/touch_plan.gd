class_name TouchPlan
extends RefCounted
## Where to play the ball in a turn so that he meets it again: his way is run ahead in thought (a copy of his PlayerMotion, a
## few steps of the way he wants to go), and the ball is sent to the place in front of his foot at one of those moments. So a
## turn is a row of short touches, each one in reach of the last: the ball does not wait for him somewhere he runs past.
## It does not cross the place where he stands (through his legs). Used by Dribbling (_turn_touch).
## Numbers: data/config/player.json (plan_*, touch_modes "meets").

const STEP := 1.0 / 30.0

## The speed the ball gets (m/s, flat) and the seconds until he meets it.
var velocity: Vector3 = Vector3.ZERO
var seconds: float = 0.0

var _thought: PlayerMotion


## `to_ball`: the ball from him. `move`: the way he goes. `ahead`: how far in front of him he meets it. `meets`: the seconds
## it should take. `slows`: what the touch takes off the ball's roll besides the ground.
func make(player: Player, to_ball: Vector3, move: Vector3, mode: Dribbling.Mode, ahead: float, meets: float, slows: float) -> void:
	if _thought == null:
		_thought = PlayerMotion.new()
	_thought.copy_from(player.motion)
	var friction := float(Config.get_value("ball", "rolling_friction", 1.6)) + slows
	var drag := float(Config.get_value("ball", "rolling_drag", 0.25))
	var fastest := _n("dribble_turn_touch_max_speed", 9.0)
	var room := _n("plan_room", 0.36)
	var least := meets * _n("plan_soonest", 0.6)
	var best := INF
	var his := Vector3.ZERO
	var way: Array[Vector3] = []
	for i in range(1, ceili(meets * _n("plan_latest", 1.7) / STEP) + 1):
		_thought.step(STEP, move, mode == Dribbling.Mode.SPRINT, true, mode == Dribbling.Mode.WALK, mode == Dribbling.Mode.KNOCK_ON)
		his += _thought.velocity * STEP
		way.append(his)
		var time := i * STEP
		if time < least:
			continue
		var travel := his + _thought.facing * ahead - to_ball
		var distance := travel.length()
		if distance < 0.01:
			continue
		var goes := distance / time * (1.0 + drag * time * 0.5) + friction * time * 0.5
		var dies := friction * time * time * 0.5 > distance
		if dies:
			# A short way: it dies there and waits for him.
			goes = sqrt(2.0 * friction * distance)
		var line := travel / distance
		var cost := absf(time - meets) + maxf(0.0, goes - fastest) \
				+ _n("plan_crossing", 4.0) * maxf(0.0, room - _nearest(way, to_ball, line, goes, friction + drag * goes * 0.6))
		if cost < best:
			best = cost
			velocity = line * minf(goes, fastest)
			seconds = time


## How near his middle the ball comes on its way (m).
static func _nearest(way: Array[Vector3], from: Vector3, line: Vector3, goes: float, slows: float) -> float:
	var nearest := INF
	for i in range(way.size()):
		var time := minf((i + 1) * STEP, goes / maxf(0.1, slows))
		nearest = minf(nearest, (from + line * (goes * time - slows * time * time * 0.5) - way[i]).length())
	return nearest


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
