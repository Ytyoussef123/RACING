class_name BallRoom
extends RefCounted
## The ball is never drawn inside a player (look only): what is left of it in a body after the feet have gone round it
## (BallApart) moves the drawn ball out by those few centimeters, along the ground when it rolls, and it comes back softly to
## the ball of the game. The game's own ball does not move. In the keeper's hands it goes out of his body the same way, and
## his hands go with it (Player.look._hold_under_chin).
## Numbers: data/config/animation.json (ball_out_*).

const TRIES := 6

## What is added to the ball as it is drawn (world).
var off: Vector3 = Vector3.ZERO

var _back: float = _n("ball_out_back_rate", 10.0)
var _most: float = _n("ball_out_most", 0.3)
var _touch: float = _n("ball_out_touch", 0.008)
var _far: float = _n("ball_out_far", 1.5)
var _slips: float = _n("ball_out_slips", 5.0)


## Call when it is somewhere else at once.
func reset() -> void:
	off = Vector3.ZERO


## `ball`: the middle of the ball as it would be drawn (world), `round`: its radius, `rolls`: it is on the ground.
func step(delta: float, ctx: MatchContext, ball: Vector3, round: float, rolls: bool) -> Vector3:
	var parts: Array = []
	for team: Team in ctx.teams:
		for man: Player in team.players:
			if man.flat_distance_to(ball) < _far:
				var shape := man.shape()
				if shape != null:
					parts.append_array(shape.leg(0))
					parts.append_array(shape.leg(1))
					parts.append_array(shape.trunk(true))
	return out_of(delta, parts, ball, round, rolls)


## The same for these pieces of bodies (BodyShape).
func out_of(delta: float, parts: Array, ball: Vector3, round: float, rolls: bool) -> Vector3:
	off *= exp(-_back * delta)
	if off.length() < 0.001:
		off = Vector3.ZERO
	if parts.is_empty():
		return off
	var was := off
	var free := false
	for again in range(TRIES):
		var most := _deepest(parts, ball + off, round)
		if most == Vector3.ZERO:
			free = true
			break
		if rolls:
			# It stays on the ground: as far along it as gets it out.
			var flat := most.slide(Vector3.UP)
			most = flat.normalized() * minf(most.length_squared() / maxf(0.01, flat.length()), most.length() * 2.0) if flat.length() > 0.001 else Vector3.ZERO
		off += most
		off.y = maxf(off.y, round - ball.y)
	off = off.limit_length(_most)
	if rolls and not free:
		# Between the legs of a man on the ground, one sends it into the other: it goes the shortest way out to one side.
		off = was.move_toward(_way_out(parts, ball, round, was), _slips * delta)
	return off


## The piece of a body it is the deepest in: the way out of it (ZERO: in none).
func _deepest(parts: Array, at: Vector3, round: float) -> Vector3:
	var most := Vector3.ZERO
	for part: Array in parts:
		var out := BodyShape.out(part, at, round - _touch)
		if out.length() > most.length():
			most = out
	return most


## The nearest place along the ground where it is in nobody, the side where it is already first.
func _way_out(parts: Array, ball: Vector3, round: float, now: Vector3) -> Vector3:
	var best := now
	var least := INF
	for i in range(16):
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16.0)
		var far := 0.0
		while far <= _most + 0.1:
			var costs := far + (way * far).distance_to(now) * 0.5
			if costs >= least:
				break
			if _deepest(parts, ball + way * far, round).length() < 0.01:
				best = way * far
				least = costs
				break
			far += 0.04
	return best


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
