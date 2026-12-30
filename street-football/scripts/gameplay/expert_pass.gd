class_name ExpertPass
extends RefCounted
## The short pass and the through pass of an expert (special skill "playmaker_pass", only the first man the user made: "improve the
## pass, for example, for my playmaker ... the three of them", 2026-12-30; the third one is BackHeel). Same buttons, same mate as for
## everybody; what he does better:
## - short pass: the ball meets the man in his run, a little in front of his foot, with the weight he can take in his stride; when an
##   opponent could reach it, he looks for the side, the moment and the speed that keep it away from him;
## - through pass: he sees more ways between the defenders, held too (the bar then says about how far in front), and hardly strays.
## Everybody else's passes are as before. Numbers: data/config/player.json (expert_*).

const SKILL := "playmaker_pass"


static func expert(player: Player) -> bool:
	return player != null and player.profile != null and not player.ball_in_hands and player.profile.special_skills.has(SKILL)


## Degrees his ground passes may stray.
static func error(player: Player) -> float:
	return _n("expert_error_degrees", 0.6) * KickAccuracy.pace_mult(player)


## The ground pass to `target` as he plays it now (flat, m/s). `speed`: the bar's (below 0: his own weight).
static func velocity(passer: Player, target: Player, ctx: MatchContext, speed: float = -1.0) -> Vector3:
	var plan := to_feet(target, ctx, speed)
	return Steering.flat(plan["spot"] - ctx.ball.position).normalized() * float(plan["speed"])


## His short pass: "spot" where the ball meets `target`, "speed" it leaves with, "margin" (s by which the best placed opponent
## comes too late).
## `heel`: played with the heel (BackHeel), not as hard.
static func to_feet(target: Player, ctx: MatchContext, speed: float = -1.0, heel: bool = false) -> Dictionary:
	var ball := ctx.ball
	var from := Steering.flat(ball.position)
	var run := Steering.flat(target.motion.velocity)
	var runs := run.length() > _n("expert_runs_from", 1.0)
	var way := Steering.flat(target.position - from).normalized()
	var ahead := run.normalized() if runs else Vector3(-way.z, 0.0, way.x)
	var foes := ThroughLane.foes_of(target.team, 0.0) if target.team.opponent != null else []
	var best := {"spot": Steering.flat(target.position), "speed": _n("pass_speed_min", 9.0), "margin": -9.0}
	var most := -INF
	for gap: float in Config.get_value("player", "expert_gaps_run" if runs else "expert_gaps_stand", [0.0]):
		for arrives: float in ([_n("expert_arrive", 7.5)] if speed >= 0.0 else Config.get_value("player", "heel_arrives" if heel else "expert_arrives", [8.0])):
			var spot := _meeting(from, target, run, ahead * gap, ctx, speed, arrives, heel)
			var to := spot - from
			var far := to.length()
			if far < 0.1:
				continue
			var leaves := speed if speed >= 0.0 else _to_arrive(ball, far, arrives, heel)
			var rolls := ThroughLane.clear(from, to / far, far, leaves, target.team, ball, 0.0, 0.0, -INF, _n("heel_first", 0.2) if heel else _n("expert_first", 0.8), foes) if target.team.opponent != null else [INF]
			# It would stop on the way: only if there is nothing else.
			var margin := -9.0 if rolls.is_empty() else float(rolls[0])
			var score := minf(margin, _n("expert_margin_cap", 0.3)) * _n("expert_margin_weight", 6.0) \
				- absf(gap - _n("expert_gap", 0.45) * float(runs)) * _n("expert_gap_cost", 0.5) \
				- maxf(0.0, arrives - _n("expert_arrive", 7.5)) * _n("expert_arrive_cost", 0.12)
			if score > most:
				most = score
				best = {"spot": spot, "speed": leaves, "margin": margin}
			if score >= _n("expert_margin_cap", 0.3) * _n("expert_margin_weight", 6.0) - 0.01:
				# The usual one, and nobody can reach it.
				return best
	return best


## The through pass of an expert to `runner`: as ThroughLane.best, but he looks at more places; with the bar (`power` 0 or more)
## about as far in front as it says. When every way in front of him is cut: to his feet, or the way that is cut the least.
static func lane(passer: Player, runner: Player, ctx: MatchContext, power: float) -> Dictionary:
	var from := Steering.flat(ctx.ball.position)
	var start := Steering.flat(runner.position)
	var leads: Array = Config.get_value("player", "expert_leads", [3.0, 5.0, 7.0, 9.0, 11.0])
	if power >= 0.0:
		leads = [Kicks.through_lead(power)]
	var found := {}
	var foes := ThroughLane.foes_of(passer.team, 0.0)
	var lead_at := 0.0
	var side_at := 0.0
	for lead: float in leads:
		for side: float in Config.get_value("player", "expert_sides", [-5.0, -2.5, 0.0, 2.5, 5.0]):
			var one := _judged(from, start + Vector3(passer.team.attack_sign * lead, 0.0, side), runner, ctx, foes)
			if not one.is_empty() and float(one["score"]) > float(found.get("score", -INF)):
				found = one
				lead_at = lead
				side_at = side
	# Around the best one, closer.
	var near: Array = Config.get_value("player", "expert_near", [[-1.0, 0.0], [1.0, 0.0], [0.0, -1.2], [0.0, 1.2]])
	for step: Array in (near if not found.is_empty() else []):
		var one := _judged(from, start + Vector3(passer.team.attack_sign * (lead_at + float(step[0])), 0.0, side_at + float(step[1])), runner, ctx, foes)
		if not one.is_empty() and float(one["score"]) > float(found["score"]):
			found = one
	if found.is_empty() or float(found["margin"]) < _n("expert_cut", 0.0):
		var feet := to_feet(runner, ctx)
		if found.is_empty() or float(feet["margin"]) > float(found["margin"]) + 0.1:
			return feet
	return found


static func _judged(from: Vector3, spot: Vector3, runner: Player, ctx: MatchContext, foes: Array) -> Dictionary:
	var one := ThroughLane.at(from, spot, runner, ctx, 0.0, 0.0, _n("expert_least", -1.2), _n("expert_first", 0.8), foes)
	if not one.is_empty():
		one["score"] = minf(float(one["margin"]), _n("expert_lane_cap", 0.8)) * _n("expert_lane_weight", 4.0) - float(one["wait"]) * _n("expert_wait_cost", 2.0) \
			- float(one["to_goal"]) * _n("expert_goal_cost", 0.12) - float(one["seconds"]) * _n("expert_time_cost", 0.8) + float(one["beaten"]) * _n("expert_beaten", 0.25)
	return one


## Where the ball meets him: in his run, `beside` that; on the pitch.
static func _meeting(from: Vector3, target: Player, run: Vector3, beside: Vector3, ctx: MatchContext, speed: float, arrives: float, heel: bool) -> Vector3:
	var spot := Steering.flat(target.position) + beside
	for i in range(3):
		var far := from.distance_to(spot)
		var leaves := speed if speed >= 0.0 else _to_arrive(ctx.ball, far, arrives, heel)
		var ends := maxf(1.0, ctx.ball.speed_after(leaves, far))
		spot = Steering.flat(target.position) + run * (2.0 * far / (leaves + ends)) + beside
	var long := ctx.court.half_length - _n("expert_wall_room", 0.6)
	var wide := ctx.court.half_width - _n("expert_wall_room", 0.6)
	return Vector3(clampf(spot.x, -long, long), 0.0, clampf(spot.z, -wide, wide))


## The speed that leaves a ball `arrives` m/s after `far` m on the ground, within what he can kick.
static func _to_arrive(ball: BallPhysics, far: float, arrives: float, heel: bool) -> float:
	if heel:
		return clampf(ball.speed_to_arrive(far, arrives), _n("heel_speed_min", 6.5), _n("heel_speed_max", 13.0))
	return clampf(ball.speed_to_arrive(far, arrives), _n("pass_speed_min", 9.0), _n("pass_speed_max", 24.0))


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
