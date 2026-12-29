class_name ZoneRun
extends Object
## Where the zones of ZoneDefence are, and how a computer player runs back to his: never at the man with the ball, never
## through him, each one far from the next. Numbers: data/config/ai.json (zone_*).


## The middle of a zone, for the ball where it is now.
static func spot(zone: ZoneDefence, job: ZoneDefence.Job, ctx: MatchContext, anchor: Player) -> Vector3:
	var court := ctx.court
	var at := zone.at
	var up := zone.team.attack_sign
	# Meters from our goal line.
	var ball_far := (at.x - zone.goal_x) * up
	var least := _n("zone_goal_depth", 4.5)
	var far := 0.0
	var z := 0.0
	match job:
		ZoneDefence.Job.COVER:
			var way := Vector3(zone.goal_x, 0.0, 0.0) - at
			var behind := at + way.limit_length(minf(Steering.spread("zone_cover_depth", 7.0, court), way.length() * 0.5))
			far = (behind.x - zone.goal_x) * up
			z = behind.z * _n("zone_cover_inside", 0.85)
			least = _n("zone_cover_least", 2.5)
		ZoneDefence.Job.GOAL:
			if anchor != null and zone.team.brain.sheet != null:
				return zone.team.brain.sheet.anchor_defend_spot(zone.team, ctx)
			# Behind their most advanced man, near the middle; the nearer the ball, the more in the way of the shot.
			var first := INF
			var first_z := 0.0
			for opp in zone.team.opponent.outfield():
				var his := (opp.position.x - zone.goal_x) * up
				if opp != zone.man and his < first:
					first = his
					first_z = opp.position.z
			far = minf(ball_far - Steering.spread("zone_goal_behind", 12.0, court), first - _n("zone_goal_gap", 1.5))
			var most := _n("zone_goal_wide", 0.35) * court.half_width
			z = clampf(first_z * _n("zone_goal_man", 0.4) + at.z * _n("zone_goal_ball", 0.2), -most, most)
			var in_way := at.z * clampf(maxf(least, far) / maxf(1.0, ball_far), 0.0, 1.0)
			z = lerpf(in_way, z, _away(ball_far))
		ZoneDefence.Job.FAR:
			far = ball_far - _n("zone_far_behind", 4.0)
			z = -signf(at.z) * _n("zone_far_z", 0.42) * court.half_width
		ZoneDefence.Job.LEFT, ZoneDefence.Job.RIGHT:
			far = ball_far - _n("zone_side_behind", 4.5)
			z = (-1.0 if job == ZoneDefence.Job.LEFT else 1.0) * _n("zone_side_z", 0.5) * court.half_width \
				+ at.z * _n("zone_side_ball", 0.3)
	return AttackShape.clamp_to_court(Vector3(zone.goal_x + up * maxf(least, far), 0.0, z), court)


## What a computer player with a zone does now.
static func intent_for(zone: ZoneDefence, p: Player, delta: float, ctx: MatchContext) -> PlayerIntent:
	var to := spot(zone, zone.jobs.get(p, ZoneDefence.Job.NONE), ctx, p if zone.team.brain.is_anchor(p) else null)
	var opp: Player = zone.guarded.get(p)
	if opp != null:
		var near := 1.0 - _away(opp.flat_distance_to(Vector3(zone.goal_x, 0.0, 0.0)))
		var lean := Marking.point(p, opp, ctx) - to
		to += lean.limit_length(lerpf(_n("zone_lean", 3.0), _n("zone_lean_near", 7.0), near))
	to = _off_the_ball(zone, to, ctx)
	to = AttackShape.spaced(p, to, ctx, _gap(zone, ctx), _n("defend_spacing_push", 1.0))
	to = SteadyRun.spot(p, to, delta)
	var d := Steering.flat(to - p.position).length()
	var round_him := _way_round(zone, p, to, ctx)
	var intent := SteadyRun.seek(p, round_him)
	var back := _runs_back(zone, p, to, d)
	if back or d > _n("zone_sprint", 9.0):
		intent.move = Steering.flat(round_him - p.position).normalized()
		intent.sprint = not back or d > _n("zone_back_sprint", 5.0)
	if intent.move.length() < 0.05 or d < _n("zone_face", 2.0):
		intent.face = Steering.flat(ctx.ball.position - p.position)
	return intent


## On the wrong side of the ball, or too far up while the other one runs at our goal.
static func _runs_back(zone: ZoneDefence, p: Player, to: Vector3, d: float) -> bool:
	if d <= _n("zone_back_from", 2.5):
		return false
	var sign_ := zone.team.attack_sign
	if (p.position.x - zone.at.x) * sign_ > -_n("zone_behind_ball", 1.0):
		return true
	var comes := zone.man != null \
		and Steering.flat(zone.man.motion.velocity).dot(zone.to_goal(zone.at)) > _n("zone_comes_speed", 2.5)
	return (p.position.x - to.x) * sign_ > (_n("zone_back_from", 2.5) if comes else _n("zone_back_sprint", 5.0))


## The way to his spot, never through the man with the ball: somebody behind him runs past at zone_round m, on the side he is on.
static func _way_round(zone: ZoneDefence, p: Player, to: Vector3, ctx: MatchContext) -> Vector3:
	if zone.man == null:
		return to
	var room := _n("zone_round", 4.5)
	var goal := zone.to_goal(zone.at)
	var off := Steering.flat(p.position - zone.at)
	var along := off.dot(goal)
	var past := Steering.flat(to - zone.at)
	if along > 0.5 or off.length() > _n("zone_round_from", 9.0) or past.dot(goal) < along:
		return AttackShape.around_carrier(p, to, zone.man, room)
	var side := Vector3(-goal.z, 0.0, goal.x)
	var out := off.dot(side)
	if absf(out) < 1.0:
		# Right behind him: on the side where he has to go.
		out = past.dot(side)
	var beside := zone.at + side * (-1.0 if out < 0.0 else 1.0) * maxf(room, absf(off.dot(side))) \
		+ goal * (maxf(0.0, along) + _n("zone_round_ahead", 3.0)) \
		+ Steering.flat(zone.man.motion.velocity) * _n("zone_round_seconds", 0.4)
	return AttackShape.clamp_to_court(beside, ctx.court)


## None of them comes near the ball: zone_room m from it, less when it is near our goal (there everybody is near).
static func _off_the_ball(zone: ZoneDefence, to: Vector3, ctx: MatchContext) -> Vector3:
	var room := lerpf(_n("zone_room_near", 4.0), Steering.spread("zone_room", 7.5, ctx.court), _away(_ball_far(zone)))
	var off := to - zone.at
	if off.length() >= room:
		return to
	return zone.at + (off.normalized() if off.length() > 0.1 else zone.to_goal(zone.at)) * room


static func _gap(zone: ZoneDefence, ctx: MatchContext) -> float:
	return lerpf(_n("zone_gap_near", 3.0), Steering.spread("zone_gap", 6.5, ctx.court), _away(_ball_far(zone)))


static func _ball_far(zone: ZoneDefence) -> float:
	return zone.at.distance_to(Vector3(zone.goal_x, 0.0, 0.0))


## 0 near our goal (zone_near_goal m), 1 far from it (zone_far_goal m).
static func _away(meters: float) -> float:
	return smoothstep(_n("zone_near_goal", 10.0), _n("zone_far_goal", 26.0), meters)


static func _n(key: String, fallback: float) -> float:
	return Steering.num(key, fallback)
