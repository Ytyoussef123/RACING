class_name FirstControl
extends RefCounted
## How a man takes a pass along the ground and turns with it, by who he is (user, 2026-12-29):
## - DIRECTED (special skill "directed_touch": the winger and the first man he made): he waits for it half turned, and his first
##   touch already takes it where he goes. At his running speed, never faster: a sprint only comes a moment later.
## - HEAVY (every defender): he faces the ball, it bounces a little off his foot, he goes after it, then turns, slowly.
## - USUAL: everybody else, as before.
## Look and pace: Reception; the ball: Dribbling. Numbers: data/config/player.json (directed_*, heavy_*).

enum Kind { USUAL, DIRECTED, HEAVY }

const SKILL := "directed_touch"


static func of(player: Player) -> Kind:
	if player.profile == null or player.is_keeper:
		return Kind.USUAL
	if player.profile.special_skills.has(SKILL):
		return Kind.DIRECTED
	return Kind.HEAVY if not player.profile.positions.is_empty() and str(player.profile.positions[0]) == "DEF" else Kind.USUAL


## While he waits for it: [share of the angle between the ball and his next way, at most these degrees].
static func opens(kind: Kind) -> Array[float]:
	match kind:
		Kind.DIRECTED:
			return [_n("directed_open_share", 0.6), _n("directed_open_degrees", 85.0)]
		Kind.HEAVY:
			return [_n("heavy_open_share", 0.15), _n("heavy_open_degrees", 20.0)]
	return [_n("reception_open_share", 0.4), _n("reception_open_degrees", 50.0)]


## How fast he turns with it, against his usual turn.
static func turn(kind: Kind) -> float:
	match kind:
		Kind.DIRECTED:
			return _n("directed_turn_factor", 0.7)
		Kind.HEAVY:
			return _n("heavy_turn_factor", 0.55)
	return _n("reception_turn_factor", 0.85)


## Seconds his turn may take.
static func turn_seconds(kind: Kind) -> float:
	return _n("heavy_turn_seconds", 1.2) if kind == Kind.HEAVY else _n("reception_turn_seconds", 0.7)


## `since` seconds after the ball is his: his pace.
static func paces(kind: Kind, player: Player, ball: BallPhysics, since: float) -> void:
	var intent := player.intent
	if kind == Kind.DIRECTED:
		if since < _n("directed_calm_seconds", 0.7):
			intent.sprint = false
			intent.knock_on = false
		return
	if kind != Kind.HEAVY or since > _n("heavy_calm_seconds", 1.0):
		return
	intent.sprint = false
	intent.knock_on = false
	var hold := _n("heavy_hold_seconds", 0.3)
	if since >= hold:
		intent.move = intent.move.limit_length(lerpf(_n("heavy_move_from", 0.5), 1.0, (since - hold) / maxf(0.01, _n("heavy_calm_seconds", 1.0) - hold)))
		return
	if Steering.flat(intent.move).length() > 0.2 and Steering.flat(intent.aim).length() < 0.3:
		# A kick asked now still goes where the stick says.
		intent.aim = Steering.flat(intent.move).normalized()
	var to_ball := Steering.flat(ball.position - player.position)
	intent.move = to_ball.normalized() * _n("heavy_move_hold", 0.35) if to_ball.length() > _n("heavy_near", 0.6) else Vector3.ZERO


## The ball has reached a heavy foot: how it leaves it. `came`: how it came; `next`: where he wants to go.
static func bounce(came: Vector3, next: Vector3) -> Vector3:
	var back := -Steering.flat(came).normalized()
	var way := back + Steering.flat(next).limit_length(1.0) * _n("heavy_bounce_next", 0.5)
	return (way.normalized() if way.length() > 0.1 else back) * _n("heavy_bounce_speed", 2.0)


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
