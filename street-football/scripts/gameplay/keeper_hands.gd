class_name KeeperHands
extends RefCounted
## The goalkeeper with the ball in his hands. He takes it in his hands when he catches a shot or
## picks up a loose ball inside his own goal area, but not a back-pass from a teammate (that one
## he plays with his feet), and at a goal kick. With the ball in his hands nobody can tackle him
## and he cannot leave his goal area; he throws it (PASS), kicks it long (THROUGH), clears it
## (SHOOT), or puts it down at his feet (joystick double tap) to play like any player. After
## keeper_hands_seconds he throws it to the best teammate (BallHandling).
## Numbers: data/config/player.json (keeper_hands_*, keeper_throw_*, keeper_long_kick_*).


const DROP_KICK := "kick_keeper"


## Inside his own goal area (court goal_area_depth from the goal line, goal_area_width wide).
static func in_area(player: Player, ctx: MatchContext) -> bool:
	var court := ctx.court
	var from_line := (player.position.x - player.team.own_goal_x(court)) * player.team.attack_sign
	return from_line <= court.number("goal_area_depth", 3.0) \
		and absf(player.position.z) <= court.number("goal_area_width", 7.0) * 0.5


## May this keeper take the ball in his hands now? In his area, and not a back-pass.
static func may_handle(keeper: Player, ctx: MatchContext) -> bool:
	return keeper.is_keeper and in_area(keeper, ctx) and not _back_pass(keeper, ctx)


## A pass back to him that nobody has touched since: his foot stops it however hard it comes (user, 2026-12-30). Behind him
## there is only the goal.
static func foot_stops(keeper: Player, ctx: MatchContext) -> bool:
	return keeper.is_keeper and ctx.possession.holder == null and _back_pass(keeper, ctx) \
		and ctx.possession.last_touch_team == keeper.team.index


## The last kick was a teammate's pass.
static func _back_pass(keeper: Player, ctx: MatchContext) -> bool:
	var kicker := ctx.possession.last_kicker
	return ctx.possession.last_kick_kind == "pass" and kicker != null and kicker != keeper and kicker.team == keeper.team


## Takes the ball in his hands (catch, pick-up, goal kick).
static func take(keeper: Player, ctx: MatchContext) -> void:
	if not keeper.is_diving():
		keeper.animate("scoop" if ctx.ball.position.y < _num("keeper_scoop_height", 0.5) else "catch")
	keeper.caught_at = ctx.ball.position - keeper.position
	keeper.ball_in_hands = true
	keeper.hands_time = 0.0
	keeper.place_time = -1.0
	hold(keeper, ctx)


## The ball goes from where he caught it to his chest, where it is held in front of him, never over his own goal line.
static func hold(keeper: Player, ctx: MatchContext) -> void:
	var ball := ctx.ball
	var s := keeper.team.attack_sign
	var goal_x := keeper.team.own_goal_x(ctx.court)
	var at := keeper.position + keeper.motion.facing * _num("keeper_hands_forward", 0.3)
	var margin := _num("keeper_hands_line_margin", 0.3)
	if (at.x - goal_x) * s < margin:
		at.x = goal_x + s * margin
	ball.controlled = true
	var chest := Vector3(at.x, _num("keeper_hands_height", 1.0), at.z)
	var caught := keeper.position + keeper.caught_at
	caught.y = maxf(caught.y, ball.radius)
	caught.x = goal_x + s * maxf(margin, (caught.x - goal_x) * s)
	var gather := _num("keeper_gather_seconds", 0.55)
	if keeper.is_diving():
		# On the ground: he keeps the ball low against him, and brings it up as he gets up.
		var way := Steering.flat(keeper.caught_at).normalized()
		var low := keeper.position + way * _num("keeper_dive_ball_side", 0.45) + Vector3.UP * _num("keeper_dive_ball_height", 0.3)
		caught = caught.lerp(low, smoothstep(0.0, gather, keeper.hands_time))
		ball.position = caught.lerp(chest, smoothstep(_num("keeper_dive_up_from", 0.85), _num("keeper_dive_up_to", 1.4), keeper.hands_time))
	else:
		ball.position = caught.lerp(chest, smoothstep(0.0, gather, keeper.hands_time))
	ball.position = keeper.look.thrown_ball(ball.position)
	# Diving toward his own goal, his hands stay on the right side of the line.
	ball.position.x = goal_x + s * maxf(margin, (ball.position.x - goal_x) * s)
	ball.velocity = Vector3(keeper.motion.velocity.x, 0.0, keeper.motion.velocity.z)


## Begins to put the ball down: he bends, and his hands take it to the ground (put_down).
static func drop(keeper: Player) -> void:
	keeper.animate("place")
	keeper.place_time = 0.0


## He is putting the ball down (it is still in his hands: nobody can take it).
static func placing(keeper: Player) -> bool:
	return keeper.ball_in_hands and keeper.place_time >= 0.0


## The ball goes down with his hands in keeper_place_seconds. On the ground it is at his feet: from
## now on he plays it like any player; the computer's players come at it after
## keeper_placed_room_seconds (KeeperRestart).
static func put_down(keeper: Player, ctx: MatchContext, delta: float) -> void:
	hold(keeper, ctx)
	keeper.place_time += delta
	var ball := ctx.ball
	var feet := keeper.position + keeper.motion.facing * _num("dribble_distance", 0.48)
	var down := smoothstep(_num("keeper_place_from", 0.1), _num("keeper_place_seconds", 0.5), keeper.place_time)
	ball.position = ball.position.lerp(Vector3(feet.x, ball.radius, feet.z), down)
	if down < 1.0:
		return
	keeper.ball_in_hands = false
	keeper.place_time = -1.0
	keeper.placed_left = _num("keeper_placed_room_seconds", 2.0)
	ball.place(Vector3(feet.x, ball.radius, feet.z))
	ball.velocity = Vector3(keeper.motion.velocity.x, 0.0, keeper.motion.velocity.z)
	ball.controlled = true


## With the ball in his hands he stays inside his goal area.
static func clamp_to_area(keeper: Player, court: CourtData) -> void:
	var s := keeper.team.attack_sign
	var goal_x := keeper.team.own_goal_x(court)
	var depth := court.number("goal_area_depth", 3.0)
	var half_w := court.number("goal_area_width", 7.0) * 0.5
	if (keeper.position.x - goal_x) * s > depth:
		keeper.position.x = goal_x + s * depth
		if keeper.motion.velocity.x * s > 0.0:
			keeper.motion.velocity.x = 0.0
	if absf(keeper.position.z) > half_w:
		var side := signf(keeper.position.z)
		keeper.position.z = side * half_w
		if keeper.motion.velocity.z * side > 0.0:
			keeper.motion.velocity.z = 0.0


## How the ball leaves his hands: thrown (PASS), else dropped and kicked long.
static func movement(kind: String) -> String:
	return "throw" if kind == "pass" else DROP_KICK


## Begins to throw it along `way` (over the shoulder from keeper_far_throw_from meters, else low) or to kick it out.
## Seconds until the ball leaves.
static func release(keeper: Player, ctx: MatchContext, how: String, way: Vector3) -> float:
	var seconds := _num("keeper_drop_kick_seconds", 0.46)
	if how == "throw":
		seconds = _num("keeper_throw_seconds", 0.34)
		var target := PassTargeting.choose(keeper, way, ctx)
		if target == null or keeper.flat_distance_to(target.position) > _num("keeper_far_throw_from", 7.0):
			how = "throw_far"
	keeper.acts.animate_kick(how, 0.0, seconds, way)
	return seconds


## Throw: a short, low, accurate ball from the hands, to a teammate or along the aim; `power` from
## the bar (Kicks.AUTO for a tap) sets its speed (keeper_throw_power_speed_*).
static func throw_velocity(keeper: Player, target: Player, aim: Vector3, power: float = -1.0) -> Vector3:
	var speed := Kicks.by_power(power, Kicks.AUTO, _num("keeper_throw_power_speed_min", 6.0),
		_num("keeper_throw_power_speed_max", 16.0))
	var flat: Vector3
	if target != null:
		flat = PassTargeting.pass_velocity(keeper, target, speed)
		flat.y = 0.0
	else:
		flat = aim * (speed if speed >= 0.0 else _num("pass_speed", 11.0))
	return flat + Vector3.UP * _num("keeper_throw_lift", 1.5)


## Long kick from the hands: high, landing near the teammate (or far along the aim); with `power`
## from the bar it lands keeper_long_kick_power_distance_* away, toward him (or along the aim).
static func long_kick_velocity(keeper: Player, target: Player, aim: Vector3, power: float = -1.0) -> Vector3:
	var lift := _num("keeper_long_kick_lift", 7.0)
	var flight := 2.0 * lift / maxf(1.0, float(Config.get_value("ball", "gravity", 9.81)))
	if power >= 0.0:
		var dir := Steering.flat(target.position - keeper.position) if target != null else Steering.flat(aim)
		var land := lerpf(_num("keeper_long_kick_power_distance_min", 10.0),
			_num("keeper_long_kick_power_distance_max", 32.0), clampf(power, 0.0, 1.0))
		return dir.normalized() * (land / flight) + Vector3.UP * lift
	if target == null:
		return aim * _num("keeper_long_kick_space_speed", 16.0) + Vector3.UP * lift
	var to := Steering.flat(target.position - keeper.position)
	var speed := clampf(to.length() * _num("keeper_long_kick_landing", 0.9) / flight,
		_num("keeper_long_kick_speed_min", 8.0), _num("keeper_long_kick_speed_max", 20.0))
	return to.normalized() * speed + Vector3.UP * lift


static func _num(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
