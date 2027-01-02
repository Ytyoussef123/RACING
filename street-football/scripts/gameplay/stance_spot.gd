class_name StanceSpot
extends RefCounted
## Where the standing foot is set down beside the ball he kicks (KickStance).

## animation.json, asked for many times a picture.
static var _numbers: Dictionary = {}


## Beside the ball where it will be at the contact, as far as his leg reaches from there.
func _choose_spot(k: KickStance, a: PlayerAnimator, place: Vector3, facing: Vector3, velocity: Vector3, after: float, own: bool) -> void:
	var way := a.plays.body(a.kick_way) if a.kick_way != Vector3.ZERO else facing
	var wait := maxf(0.0, -after)
	var body := place + velocity * wait
	var ball := a.ball_at + a.ball_speed * wait
	var turned := Basis.IDENTITY
	if ChipPass.is_one(a.action):
		# He slows down from his sprint while he takes that step.
		var runs := Vector3(velocity.x, 0.0, velocity.z) + velocity.normalized() * clampf(a.accel, -_chip_slows_most, 0.0) * 0.5 * wait
		var gap := Vector3(a.ball_at.x - place.x, 0.0, a.ball_at.z - place.z)
		var then := HardShot.ball_then(a.clip, gap, Vector3(a.ball_speed.x, 0.0, a.ball_speed.z), runs, wait)
		body = place + runs * wait
		ball = body + then
		k._short = ChipPass.short(a.clip, then, velocity)
		body -= velocity.normalized() * k._short
		# From his body it stands where it does in his file, turned with him: a ball sent further across does not pull it into the other leg's way.
		var extra := ChipPass.turn(a.clip, facing, way, a.side) * _chip_stand_turns
		way = way.rotated(Vector3.UP, -extra)
		turned = Basis(Vector3.UP, extra)
	var beside := Vector3(way.z, 0.0, -way.x) * a.side
	var hard := HardShot.is_one(a.action)
	var spot := Vector3(ball.x, 0.0, ball.z) - way * (float(HardShot.value(a.clip, "hard_stand_behind", 0.3)) if hard else _stance_behind) \
		+ beside * (float(HardShot.value(a.clip, "hard_stand_beside", 0.22)) if hard else _stance_beside)
	if a.clip == PassWays.OUTSIDE or a.clip == PassWays.DRIVEN:
		# There is room beside the ball for the leg that plays it.
		var from_ball := PassWays.stands(a.clip)
		spot = Vector3(ball.x, 0.0, ball.z) - way * from_ball.x + beside * from_ball.y
	if a.action == WingCross.ACTION:
		spot = Vector3(ball.x, 0.0, ball.z) + WingCross.beside(facing, a.side)
		body = place + velocity * maxf(0.0, wait - _wing_down_before)
	var step := KickStance._step(a.action)
	if not step.is_empty():
		# That foot is down before he strikes: as far as his leg reaches then, not at the ball.
		spot = Vector3(ball.x, 0.0, ball.z) - way * float(step["behind"]) + beside * float(step["beside"])
		body = place + velocity * maxf(0.0, wait - float(step["down_before"]))
	var from := Vector3(spot.x - body.x, 0.0, spot.z - body.z)
	k._spot = Vector3(body.x, 0.0, body.z) + turned * from.limit_length(float(step.get("reach", _stance_reach)))
	if own:
		# Standing, for a ball behind him, not farther than his leg reaches; going, all of him goes there (SidePassGround).
		var there := k.ground.stand(way, a.across, a.side, k.size)
		var near := _flat(body) + (there - _flat(body)).limit_length(_stance_reach)
		k._spot = near.lerp(there, SidePassGround.moves(_flat(velocity).length()))


static func _flat(at: Vector3) -> Vector3:
	return Vector3(at.x, 0.0, at.z)


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return _numbers.get(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _chip_slows_most: float = _n("chip_slows_most", 8.0)
var _chip_stand_turns: float = _n("chip_stand_turns", 1.0)
var _stance_behind: float = _n("stance_behind", 0.12)
var _stance_beside: float = _n("stance_beside", 0.26)
var _stance_reach: float = _n("stance_reach", 0.42)
var _wing_down_before: float = _n("wing_down_before", 0.06)
