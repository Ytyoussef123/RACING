class_name BallInHand
extends RefCounted
## Where the ball is while the keeper gives it back: with the hand that throws it all the way, from his chest to behind his
## shoulder and forward again; or let go of and falling in front of his foot before he kicks it out.
## The look comes after the game's step, so the hand is taken where it goes, not where it was seen last: a hand that throws
## goes 30 cm in one picture and the ball ran after it.
## Numbers: data/config/player.json (keeper_drop_*, keeper_ball_to_palm).

var _seen: Vector3 = Vector3.INF
var _speed: Vector3 = Vector3.ZERO
## From the palm to the ball when the throw began.
var _gap: Vector3 = Vector3.INF


## After each picture: where the palm is now.
func see(palm: Vector3, delta: float) -> void:
	if delta <= 0.0:
		return
	_speed = Vector3.ZERO if _seen == Vector3.INF else (palm - _seen) / delta
	_seen = palm


func active() -> bool:
	return _seen != Vector3.INF


func forget() -> void:
	_seen = Vector3.INF
	_gap = Vector3.INF


## Thrown for `time` seconds, held at `at` until then.
func thrown(at: Vector3, time: float, step: float) -> Vector3:
	if _seen == Vector3.INF:
		return at
	var palm := _seen + _speed * step
	if _gap == Vector3.INF:
		_gap = at - palm
	return palm + _left(time)


## Where to draw it, `time` seconds into the throw: exactly in the hand that is drawn (INF: not thrown yet).
func drawn(time: float) -> Vector3:
	return Vector3.INF if _gap == Vector3.INF else _seen + _left(time)


func _left(time: float) -> Vector3:
	return _gap * (1.0 - smoothstep(0.0, _n("keeper_ball_to_palm", 0.12), time))


## Seconds a ball let go of at `at` needs to come down to his foot.
static func falls(at: Vector3) -> float:
	return sqrt(maxf(0.01, 2.0 * (at.y - _n("keeper_drop_height", 0.35)) / float(Config.get_value("ball", "gravity", 9.81))))


## `left` seconds before the foot of a man at `place`, who kicks along `way`, meets it.
static func dropped(at: Vector3, place: Vector3, way: Vector3, left: float) -> Vector3:
	var foot := place + way * _n("keeper_drop_ahead", 0.55) + Vector3.UP * _n("keeper_drop_height", 0.35)
	var share := clampf(1.0 - left / falls(at), 0.0, 1.0)
	return Vector3(lerpf(at.x, foot.x, share), lerpf(at.y, foot.y, share * share), lerpf(at.z, foot.z, share))


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
