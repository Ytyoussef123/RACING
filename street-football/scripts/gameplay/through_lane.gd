class_name ThroughLane
extends RefCounted
## The through pass on the ground: looks for the place in front of a running teammate where the ball
## can go between the defenders, and the speed that makes the ball and the runner meet there.
## For each place it compares three times: the ball's, the runner's, and each opponent's to every
## point of the ball's way (an opponent far away can still cut a slow, long pass out; one close to
## the line cannot if the ball is already past him).
## Used by the THROUGH button (a tap), by the computer's carrier and by the runs in behind.
## Numbers: data/config/player.json (through_lane_*).


## The best place for a through pass from `passer` to `runner`, or {} when there is none:
## "spot" (Vector3), "speed" (m/s), "margin" (s the best placed opponent is late), "beaten"
## (opponents it takes out), "score". `ahead`: seconds until the ball leaves (everybody keeps
## running meanwhile). `least`: the smallest margin accepted (through_lane_min_margin if not given).
static func best(passer: Player, runner: Player, ctx: MatchContext, ahead: float = 0.0, least: float = INF) -> Dictionary:
	if least == INF:
		least = _n("through_lane_min_margin", 0.2)
	var team := passer.team
	var from := Steering.flat(ctx.ball.position) + Steering.flat(passer.motion.velocity) * ahead
	var start := _later(runner, ahead)
	# He never hits it perfectly: the way has to be wider for a long pass or a poor passer.
	var stray := tan(deg_to_rad(passer.stat("through_error_degrees", 0.0))) * _n("through_lane_error_share", 0.4)
	var lead_mult := passer.stat("through_lead_mult", 1.0)
	var found := {}
	var foes := foes_of(team, ahead)
	for lead: float in Config.get_value("player", "through_lane_leads", [3.0, 5.0, 7.0, 9.0]):
		for side: float in Config.get_value("player", "through_lane_sides", [-4.0, -2.0, 0.0, 2.0, 4.0]):
			# Vision: better players see the place further into the run.
			var lane := at(from, start + Vector3(team.attack_sign * lead * lead_mult, 0.0, side), runner, ctx, ahead, stray, least, 0.0, foes)
			if not lane.is_empty() and float(lane["score"]) > float(found.get("score", -INF)):
				found = lane
	return found


## The pass from `from` to that place in front of him, as `best` gives it, or {}: off the pitch, too short or too long, not
## forward enough, or cut out. `foes`: foes_of, looked up once for many places.
static func at(from: Vector3, spot: Vector3, runner: Player, ctx: MatchContext, ahead: float, stray: float, least: float, first: float = 0.0, foes: Array = []) -> Dictionary:
	if absf(spot.x) > ctx.court.half_length - _n("through_lane_goal_line", 3.0) or absf(spot.z) > ctx.court.half_width - _n("through_wall_margin", 1.0):
		return {}
	var way := spot - from
	var distance := way.length()
	if distance < _n("through_lane_min_distance", 5.0) or distance > _n("through_lane_max_distance", 22.0) \
			or way.x * runner.team.attack_sign < distance * _n("through_lane_min_forward", 0.35):
		return {}
	return _judge(from, spot, runner, ctx, ahead, stray, least, first, foes)


## The seconds a player needs to be at `spot`, from his place and the way he already runs.
static func run_time(player: Player, spot: Vector3, reach: float, ahead: float = 0.0) -> float:
	var to := Steering.flat(spot) - _later(player, ahead)
	var distance := to.length()
	if distance <= reach:
		return 0.0
	var top := maxf(1.0, player.motion.top_speed(true))
	var already := Steering.flat(player.motion.velocity).dot(to / distance)
	return (distance - reach) / top + (top - clampf(already, -top, top)) * _n("through_lane_start_seconds", 0.1)


## Where he will be in `ahead` seconds if he keeps running.
static func _later(player: Player, ahead: float) -> Vector3:
	return Steering.flat(player.position) + Steering.flat(player.motion.velocity) * ahead


static func _judge(from: Vector3, spot: Vector3, runner: Player, ctx: MatchContext, ahead: float, stray: float,
		least: float, first: float, foes: Array) -> Dictionary:
	var distance := from.distance_to(spot)
	var runner_time := run_time(runner, spot, 0.0, ahead)
	var speed := clampf(ctx.ball.speed_to_roll(distance, maxf(0.2, runner_time + _n("through_lane_slack_seconds", 0.1))),
		_n("through_speed_min", 9.0), _n("through_speed_max", 20.0))
	var rolls := clear(from, (spot - from) / distance, distance, speed, runner.team, ctx.ball, ahead, stray, least, first, foes)
	if rolls.is_empty():
		return {}
	var margin: float = rolls[0]
	var ball_time: float = rolls[1]
	var ball_speed: float = rolls[2]
	# Too fast to be taken in his run: it would go past him and out.
	if ball_speed > _n("through_lane_arrive_speed", 13.0):
		return {}
	var team := runner.team
	var goal := Vector3(team.target_goal_x(ctx.court), 0.0, 0.0)
	var wait := absf(ball_time - runner_time)
	var score := minf(margin, _n("through_lane_margin_cap", 0.6)) * _n("through_lane_margin_weight", 4.0)
	score -= wait * _n("through_lane_wait_weight", 2.0)
	score -= spot.distance_to(goal) * _n("through_lane_goal_weight", 0.12)
	return {"spot": spot, "speed": speed, "margin": margin, "score": score,
		"beaten": _beaten(from, spot, team), "wait": wait, "seconds": ball_time, "to_goal": spot.distance_to(goal)}


## The opponents of `team` as `clear` looks at them: where they are in `ahead` seconds, how they run, from how near they take a ball, how near is
## in its way, how fast they can run.
static func foes_of(team: Team, ahead: float) -> Array:
	var places := PackedVector3Array()
	var runs := PackedVector3Array()
	var reaches := PackedFloat64Array()
	var bodies := PackedFloat64Array()
	var tops := PackedFloat64Array()
	var body := _n("through_lane_body", 1.0)
	var usual := _n("control_radius", 0.9)
	for opp in team.opponent.players:
		places.append(_later(opp, ahead))
		runs.append(Steering.flat(opp.motion.velocity))
		var reach := opp.stat("intercept_radius", usual)
		reaches.append(reach)
		bodies.append(maxf(body, reach))
		tops.append(maxf(1.0, opp.motion.top_speed(true)))
	return [places, runs, reaches, bodies, tops]


## A ball of `team` rolling from there along `way` for `distance` m: [the seconds by which the best placed opponent comes too late to
## a point of its way, its time, its speed at the end], or []: it stops before, or somebody is there sooner than `least`.
## `first`: who stands beside the ball before it has rolled that far (m) does not count.
static func clear(from: Vector3, way: Vector3, distance: float, speed: float, team: Team, ball: BallPhysics, ahead: float, stray: float, least: float,
		first: float = 0.0, foes: Array = []) -> Array:
	var them := foes if not foes.is_empty() else foes_of(team, ahead)
	var places: PackedVector3Array = them[0]
	var runs: PackedVector3Array = them[1]
	var reaches: PackedFloat64Array = them[2]
	var bodies: PackedFloat64Array = them[3]
	var tops: PackedFloat64Array = them[4]
	var starts := _n("through_lane_start_seconds", 0.1)
	var react := _n("through_lane_react_seconds", 0.12)
	var step := _n("through_lane_step", 1.0)
	var margin := INF
	var rolled := 0.0
	var ball_time := 0.0
	var ball_speed := speed
	while true:
		# How late (s) the best placed opponent comes to this point of the ball's way.
		var here := from + way * rolled
		for i in range(places.size() if rolled >= first else 0):
			var far := places[i].distance_to(here)
			var gap := far - stray * rolled
			var top := tops[i]
			if gap < bodies[i]:
				# In the way: the more, the worse.
				margin = minf(margin, gap - bodies[i] - 0.5)
			elif react + (gap - reaches[i]) / top - ball_time < margin:
				# As run_time says it.
				var reach := reaches[i] + stray * rolled
				var runs_for := 0.0
				if far > reach:
					runs_for = (far - reach) / top + (top - clampf(runs[i].dot((here - places[i]) / far), -top, top)) * starts
				margin = minf(margin, react + runs_for - ball_time)
		if margin < least:
			return []
		if rolled >= distance:
			return [margin, ball_time, ball_speed]
		var next := ball.speed_after(ball_speed, minf(step, distance - rolled))
		if next <= 0.0:
			return []
		ball_time += 2.0 * minf(step, distance - rolled) / (ball_speed + next)
		ball_speed = next
		rolled = minf(distance, rolled + step)
	return []


## How many opponents (not the keeper) the pass takes out: they were between the ball and the goal,
## and no longer are where the runner takes it.
static func _beaten(from: Vector3, spot: Vector3, team: Team) -> int:
	var count := 0
	for opp in team.opponent.outfield():
		var x := opp.position.x * team.attack_sign
		if x > from.x * team.attack_sign and x < spot.x * team.attack_sign:
			count += 1
	return count


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
