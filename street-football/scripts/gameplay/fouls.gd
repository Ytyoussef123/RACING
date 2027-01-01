class_name Fouls
extends RefCounted
## Bad tackles: a slide that misses the ball and takes the man, a standing tackle that hits his leg
## (mostly from behind), or a charge on a keeper who holds the ball. The victim falls, the ball is lost,
## and the referee whistles (Match reads ctx.foul): a free kick where it happened. He may be hurt: he
## stays down longer, then limps and runs slower for a while. Nobody leaves the match.
## Numbers: data/config/player.json (foul_*, injury_*).


## Called every frame while `tackler` slides: true when he takes a man instead of the ball.
static func slide_contact(tackler: Player, ctx: MatchContext) -> bool:
	if tackler.slide_judged or tackler.slide_time <= 0.0 or tackler.motion.velocity.length() < _n("foul_slide_min_speed", 1.5):
		return false
	var way := tackler.motion.velocity.normalized()
	for opp in ctx.all_players:
		if opp.team == tackler.team or opp.is_down():
			continue
		var to := Steering.flat(opp.position - tackler.position)
		if to.length() > _n("foul_contact_distance", 0.95) or to.normalized().dot(way) < _n("foul_contact_ahead", 0.3):
			continue
		tackler.slide_judged = true
		# From the front or the side (also shoulder to shoulder) he often jumps over the leg; from behind
		# he does not see it.
		var behind := smoothstep(0.0, 0.7, minf(way.dot(opp.motion.facing), to.normalized().dot(opp.motion.facing)))
		var chance := lerpf(_n("foul_slide_chance", 0.35), _n("foul_slide_behind_chance", 0.85), behind)
		# They were already leaning on each other: he feels it coming.
		if tackler.footing.just_leaned() and opp.footing.just_leaned():
			chance *= _n("foul_duel_mult", 0.25)
		if ctx.rng.randf() >= chance:
			return false
		commit(tackler, opp, ctx)
		return true
	return false


## A standing tackle that missed the ball: his leg may hit the man, more often from behind.
static func leg_contact(tackler: Player, carrier: Player, ctx: MatchContext) -> bool:
	if tackler.flat_distance_to(carrier.position) > _n("foul_stand_distance", 1.05):
		return false
	var hidden := clampf(1.0 - TackleRules.way_in(tackler, carrier, ctx.ball), 0.0, 1.0)
	if ctx.rng.randf() >= _n("foul_stand_chance", 0.12) + hidden * _n("foul_stand_behind_chance", 0.5):
		return false
	commit(tackler, carrier, ctx)
	return true


## `by` brings `on` down: the match stops at the next check (Match._check_play).
static func commit(by: Player, on: Player, ctx: MatchContext) -> void:
	if not ctx.foul.is_empty():
		return
	var way := Steering.flat(on.position - by.position).normalized()
	var from_behind := way.dot(on.motion.facing) > -0.2
	var hurt := not on.is_keeper and ctx.rng.randf() < _n("injury_chance", 0.3) + (_n("injury_behind_chance", 0.15) if from_behind else 0.0)
	var right := Vector3(-on.motion.facing.z, 0.0, on.motion.facing.x)
	ctx.foul = {"by": by, "on": on, "spot": Steering.flat(on.position), "hurt": hurt, "keeper": on.is_keeper and KeeperHands.in_area(on, ctx)}
	# A keeper holding the ball stays on his feet and keeps it.
	if not on.ball_in_hands:
		if ctx.possession.holder == on:
			ctx.possession.release(ctx.ball)
			ctx.ball.velocity *= _n("foul_ball_keep", 0.5)
		on.falls.fall(from_behind, 1.0 if way.dot(right) >= 0.0 else -1.0, _n("fall_hurt_seconds", 1.3) if hurt else 0.0)
		if hurt:
			on.injury_left = _n("injury_seconds", 25.0)
	ctx.stats.fouls[by.team.index] += 1
	ctx.emit_event("foul", on.position)


## The free kick that follows (RestartPlacer.apply_restart). In the area of the side at fault it is taken
## at the edge of it; a charged keeper starts again with the ball in his hands.
static func restart_plan(ctx: MatchContext) -> Dictionary:
	var on: Player = ctx.foul["on"]
	var by: Player = ctx.foul["by"]
	var court := ctx.court
	var spot: Vector3 = ctx.foul["spot"]
	if bool(ctx.foul["keeper"]):
		return {"key": "MSG_FOUL", "team": on.team, "spot": Vector3(on.team.own_goal_x(court) + on.team.attack_sign * 1.2, 0.0, 0.0), "keeper": true}
	var goal_x := by.team.own_goal_x(court)
	var s := by.team.attack_sign
	var depth := court.number("goal_area_depth", 3.0) + _n("free_kick_area_gap", 3.0)
	if (spot.x - goal_x) * s < depth and absf(spot.z) < court.number("goal_area_width", 7.0) * 0.5 + 1.0:
		spot.x = goal_x + s * depth
	var inset := _n("free_kick_inset", 1.0)
	spot.x = clampf(spot.x, -court.half_length + inset, court.half_length - inset)
	spot.z = clampf(spot.z, -court.half_width + inset, court.half_width - inset)
	return {"key": "MSG_FOUL", "team": on.team, "spot": spot, "keeper": false, "aim_goal": true}


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
