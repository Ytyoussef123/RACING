class_name ChestBall
extends RefCounted
## Which balls in the air come on his chest (ChestTouch), when, and where he must stand for it; and where the ball is on his
## chest while it goes down with it, as in the recording.
## Numbers: data/config/player.json (chest_*), the tables written by tools/players/chest_control.py.

const STEP := 1.0 / 60.0


## Nobody of the other side is close enough to take it before it is there.
static func alone(player: Player, ctx: MatchContext) -> bool:
	return player.team.opponent == null or player.team.opponent.nearest_distance_to(ctx.ball.position) >= number("air_touch_room", 1.6)


## Where he must stand for this ball to come on his chest: {"at": there (flat), "t": seconds, "way": from him to where it
## comes from}, or {} when it is a ball for his feet.
static func spot(player: Player, ctx: MatchContext) -> Dictionary:
	var possession := ctx.possession
	var ball := ctx.ball
	if player.is_keeper or player.in_a_slide() or possession.holder != null or not possession.last_kick_kind in ["pass", "clear"]:
		return {}
	if player.handling.has_queued_kick() or player.handling.bar_shown():
		return {}
	var legs := legs_at(Steering.flat(player.motion.velocity).length())
	var comes_at := flight(ball, height_for(player, 0.0, legs))
	if comes_at.is_empty():
		return {}
	var t := float(comes_at["t"])
	var velocity: Vector3 = comes_at["v"]
	var flat := Steering.flat(velocity)
	if t < number("chest_least", 0.2) or flat.length() < number("chest_speed_min", 4.5) or flat.length() > number("chest_speed_max", 14.0):
		return {}
	if -velocity.y > flat.length() * tan(deg_to_rad(number("chest_steepest_degrees", 65.0))):
		return {}
	var from := -flat.normalized()
	var at := (comes_at["at"] as Vector3) - from * ahead(player, 0.0, legs)
	if absf(at.x) > ctx.court.half_length - 0.5 or absf(at.z) > ctx.court.half_width - 0.5:
		return {}
	var run := Steering.flat(player.motion.velocity)
	var speed := run.length()
	if t < number("chest_claims", 0.6):
		# He is there or nearly: does it come from in front of him or from a side?
		if speed > number("chest_run_from", 2.2):
			if speed > number("chest_run_most", 4.4) or run.dot(from) < speed * cos(deg_to_rad(number("chest_run_degrees", 55.0))):
				return {}
		elif player.motion.facing.dot(from) < cos(deg_to_rad(number("chest_front_degrees", 110.0))):
			return {}
	if player.team.opponent != null and player.team.opponent.nearest_distance_to(at) < number("chest_room", 1.6):
		return {}
	# He goes on his way for a moment before he can go there.
	var turns := minf(t, number("chest_run_turns", 0.25))
	var fast := maxf(player.motion.top_speed(false), number("chest_run_most", 4.4)) * number("chest_run_share", 0.95)
	if (at - player.position - run * turns).length() > fast * (t - turns) + number("chest_run_near", 0.35):
		return {}
	return {"at": at, "t": t, "way": from}


## The stick already takes him near the place: he keeps running and takes it on his chest on the way, bending his run a little.
## His speed for it (m/s); ZERO when he has to go there on his own, or when it is not a ball for his chest.
static func in_stride(player: Player, ctx: MatchContext, stick: Vector3) -> Vector3:
	if stick.length() < 0.3 or ReceiveAssist.toward_own_goal(player, ctx, stick):
		return Vector3.ZERO
	var found := spot(player, ctx)
	if found.is_empty():
		return Vector3.ZERO
	var t := float(found["t"])
	var run := stick.normalized() * player.motion.top_speed(false) * minf(1.0, stick.length())
	var miss := (found["at"] as Vector3) - player.position - run * t
	if miss.length() > number("chest_stride_miss", 0.8) or run.normalized().dot(found["way"]) < cos(deg_to_rad(number("chest_run_degrees", 55.0))):
		return Vector3.ZERO
	return (run + miss / maxf(t, 0.25)).limit_length(maxf(run.length(), number("chest_run_most", 4.4)))


## When a ball in the air comes down through this height: {"t": seconds, "at": over the ground, "v": its speed then}, {}: not.
## The same steps as BallPhysics (a lofted ball does not spin).
static func flight(ball: BallPhysics, height: float) -> Dictionary:
	var gravity := float(Config.get_value("ball", "gravity", 9.81))
	var drag := maxf(0.0, 1.0 - float(Config.get_value("ball", "air_drag", 0.12)) * STEP)
	var at := ball.position
	var v := ball.velocity
	if at.y <= height and v.y <= 0.0:
		return {}
	var most := roundi(number("receive_prediction_seconds", 2.0) / STEP)
	for i in range(most):
		var before := at
		v.y -= gravity * STEP
		v *= drag
		at += v * STEP
		if at.y <= height and v.y < 0.0:
			var part := clampf((before.y - height) / maxf(0.0001, before.y - at.y), 0.0, 1.0)
			var here := before.lerp(at, part)
			return {"t": (i + part) * STEP, "at": Vector3(here.x, 0.0, here.z), "v": v}
		if at.y < ball.radius:
			return {}
	return {}


## How high the middle of the ball is on his chest, `since` seconds after it met it. `on_legs`: as ChestTouch.legs.
static func height_for(player: Player, since: float, on_legs: float) -> float:
	return lerpf(row("chest_run_path", since, 2), row("chest_path", since, 2), on_legs) * player.height


## How far in front of the player's place it is then, toward where it came from.
static func ahead(player: Player, since: float, on_legs: float) -> float:
	return lerpf(row("chest_run_path", since, 1), row("chest_path", since, 1) + hips_way(since).x, on_legs) * player.height


## How far his hips have gone since the start of the movement: toward the ball, and to the side he turns away from (share of
## his height). His feet stay on the ground: the picture moves him, the game does not.
static func hips_way(since: float) -> Vector2:
	return Vector2(row("chest_hips", since, 1), row("chest_hips", since, 2))


## How much his legs do what they do in the recording at this speed (m/s): 1 standing or walking, 0 on the run.
static func legs_at(speed: float) -> float:
	return 1.0 - smoothstep(number("chest_legs_from", 1.4), number("chest_legs_to", 2.3), speed)


## A row of numbers [seconds from the ball, value, value...] read between two moments.
static func row(key: String, seconds: float, column: int) -> float:
	var rows: Array = Config.get_value("player", key, [[0.0, 0.0, 0.0]])
	if seconds <= float(rows[0][0]):
		return float(rows[0][column])
	for i in range(1, rows.size()):
		if seconds < float(rows[i][0]):
			return remap(seconds, float(rows[i - 1][0]), float(rows[i][0]), float(rows[i - 1][column]), float(rows[i][column]))
	return float(rows[-1][column])


static func number(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
