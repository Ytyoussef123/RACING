class_name BallForecast
extends RefCounted
## Where the ball will be if nobody touches it, walls included, one small step after the other. In a step of the game the
## one who chases it, the receiver, PRESS and the other side all look at the same way: it is worked out once for all of them,
## as far as somebody looks.

var _sim: BallPhysics = null
var _places: Array[Vector3] = []
## The ball this was worked out for.
var _position: Vector3 = Vector3.INF
var _velocity: Vector3 = Vector3.INF
var _spin: float = 0.0
var _court: CourtData = null
var _step: float = 0.0


## The way of this ball as it goes now, looked at every `step` seconds.
func of(ball: BallPhysics, court: CourtData, step: float) -> BallForecast:
	if ball.position != _position or ball.velocity != _velocity or ball.spin != _spin or court != _court or step != _step:
		_position = ball.position
		_velocity = ball.velocity
		_spin = ball.spin
		_court = court
		_step = step
		_sim = ball.copy()
		_places.clear()
	return self


## Its middle after `count` steps (1: the first).
func place(count: int) -> Vector3:
	while _places.size() < count:
		_sim.step(_step)
		CourtBounds.resolve(_sim, _court)
		_places.append(_sim.position)
	return _places[count - 1]
