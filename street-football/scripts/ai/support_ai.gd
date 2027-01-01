class_name SupportAI
extends RefCounted
## AI for players without the ball: receive a pass; with the ball on our side, take the job
## given by the team brain (AttackShape); without it, chase, cover behind the chaser, mark, or
## hold the formation slot. Numbers: data/config/ai.json.


static func intent_for(player: Player, delta: float, ctx: MatchContext, brain: TeamBrain) -> PlayerIntent:
	var possession := ctx.possession
	if KickOffWait.holds(player.team, ctx):
		return KickOffWait.intent_for(player, ctx)
	if possession.holder == null and possession.pass_target == player:
		if possession.last_through:
			return ReceiveAssist.run_onto(player, ctx)
		return ReceiveAssist.ai_intent(player, ctx)
	if AttackRoles.in_possession(player.team, ctx):
		return AttackShape.intent_for(player, delta, ctx, brain)
	if KeeperRestart.other_keeper_restarts(player.team, ctx):
		brain.plays.press_left = 0.0
		if player == brain.chaser:
			return KeeperRestart.give_way(player, delta, ctx)
	if player == brain.chaser:
		var chase := _chase(player, delta, ctx)
		if brain.plays.press_left > 0.0 and player.flat_distance_to(ctx.ball.position) > Steering.num("press_back_sprint_distance", 1.5):
			chase.sprint = true
		return chase
	if brain.zone.on:
		return ZoneRun.intent_for(brain.zone, player, delta, ctx)
	if player == brain.presser2 and brain.plays.press_left > 0.0:
		return _double(player, delta, ctx)
	if player == brain.far_guard:
		# A sheet's far-side guard: he marks the man on the far side, or holds that side.
		var man := brain.sheet.far_man(player.team, ctx)
		if man != null:
			return Marking.intent_for(player, man, ctx)
		var at := brain.sheet.far_guard_spot(player.team, ctx, brain.anchor)
		# Caught up the court (on the wrong side of his spot): he runs back at once, not at a walk.
		if (player.position.x - at.x) * player.team.attack_sign > brain.sheet.num("far_guard_recover", 1.5):
			var back := SteadyRun.seek(player, SteadyRun.spot(player, at, delta))
			back.move = Steering.flat(at - player.position).normalized()
			back.sprint = true
			return back
		return _hold(player, at, delta)
	if brain.is_anchor(player):
		# A sheet's last man: behind their most advanced player, between him and our goal.
		return _hold(player, brain.sheet.anchor_defend_spot(player.team, ctx), delta)
	if player == brain.cover and brain.plays.press_left > 0.0:
		return _double(player, delta, ctx)
	if player == brain.cover:
		return _hold(player, _apart(player, _cover_spot(player, brain.cover_man, ctx), ctx), delta)
	if player.ai.mark != null and brain.plays.press_left > 0.0:
		return _hold(player, AttackShape.clamp_to_court(TeamPlays.tight_mark(player.ai.mark, ctx), ctx.court), delta)
	if player.ai.mark != null:
		return Marking.intent_for(player, player.ai.mark, ctx)
	return _hold(player, _apart(player, keep_room(player, goal_side(player, FormationPositions.slot_target(player, ctx, false), ctx), ctx), ctx), delta)


## Goes to a defending spot and stays there (SteadyRun).
static func _hold(player: Player, target: Vector3, delta: float) -> PlayerIntent:
	return SteadyRun.seek(player, SteadyRun.spot(player, target, delta))


## Keeps a defending spot between the ball and our goal: at least goal_side_gap (m) nearer our goal
## line than the ball, unless the ball is itself deeper than goal_side_min_frac of the court.
static func goal_side(player: Player, spot: Vector3, ctx: MatchContext) -> Vector3:
	var team := player.team
	var gap := Steering.num("goal_side_gap", 2.0) / ctx.court.length
	var line := maxf(team.to_frac(ctx.ball.position.x, ctx.court) - gap, Steering.num("goal_side_min_frac", 0.15))
	if team.to_frac(spot.x, ctx.court) <= line:
		return spot
	return Vector3(team.frac_to_x(line, ctx.court), 0.0, spot.z)


## A defending spot kept defend_spacing_min from teammates: two defenders never stand on top of
## each other (the one pressing the ball is not moved).
static func _apart(player: Player, target: Vector3, ctx: MatchContext) -> Vector3:
	return AttackShape.spaced(player, target, ctx, Steering.spread("defend_spacing_min", 3.0, ctx.court),
		Steering.num("defend_spacing_push", 1.0))


## While a teammate is nearer the ball (he presses it), a marker or zone player stays press_room
## (a marker: mark_press_room) from the ball, on the same line out from it: never more than two of
## us around the ball.
static func keep_room(player: Player, spot: Vector3, ctx: MatchContext, key: String = "press_room") -> Vector3:
	var ball := Steering.flat(ctx.ball.position)
	var room := Steering.spread(key, 4.5, ctx.court)
	if KeeperRestart.other_keeper_restarts(player.team, ctx):
		room = Steering.num("keeper_give_way_distance", 7.0)
	var away := Steering.flat(spot) - ball
	var d := away.length()
	if d >= room or player.team.closest_outfield_to(ctx.ball.position) == player:
		return spot
	var dir := away / d if d > 0.01 else \
		Steering.flat(Vector3(player.team.own_goal_x(ctx.court), 0.0, 0.0) - ball).normalized()
	return ball + dir * room


## Second defender: between the ball and our goal, cover_defend_depth behind the ball (at most
## half way to the goal), so a carrier who beats the chaser meets him next.
static func cover_point(team: Team, ctx: MatchContext) -> Vector3:
	var own_goal := Vector3(team.own_goal_x(ctx.court), 0.0, 0.0)
	var ball := Steering.flat(ctx.ball.position)
	var to_goal := own_goal - ball
	var d := to_goal.length()
	if d < 0.01:
		return own_goal
	return ball + to_goal / d * minf(Steering.num("cover_defend_depth", 6.0), d * 0.5)


## The cover point, leaning toward `man`, whom nobody marks.
static func _cover_spot(player: Player, man: Player, ctx: MatchContext) -> Vector3:
	var spot := cover_point(player.team, ctx)
	if man == null:
		return spot
	var lean := Marking.point(player, man, ctx) - spot
	return spot + (lean * Steering.num("cover_man_share", 0.5)).limit_length(Steering.num("cover_man_reach", 4.0))


static func _chase(player: Player, delta: float, ctx: MatchContext) -> PlayerIntent:
	var possession := ctx.possession
	var carrier := possession.holder
	if carrier == null:
		var waits := Containment.waiting_for(player, ctx)
		return waits if waits != null else Steering.seek(player, ReceiveAssist.intercept_point(player, ctx))
	# Stay goal-side of the ball carrier and try a tackle when close enough.
	var own_goal := Vector3(player.team.own_goal_x(ctx.court), 0.0, 0.0)
	var goal_side := Steering.flat(own_goal - carrier.position).normalized()
	var from_him := Steering.flat(player.position - carrier.position)
	# In front of him he keeps chase_room, facing the ball, instead of running into him.
	var in_front := smoothstep(0.2, 0.8, from_him.normalized().dot(goal_side))
	var kept := Containment.intent_for(player, carrier, delta, ctx)
	var intent := kept
	if intent == null:
		intent = Steering.seek(player, carrier.position + goal_side * lerpf(0.6, Steering.num("chase_room", 1.0), in_front))
		if in_front > 0.5 and from_him.length() < Steering.num("chase_face_distance", 2.2):
			intent.face = Steering.flat(ctx.ball.position - player.position)
	var shoulder := BodyDuel.beside(player, carrier) if kept == null or Containment.is_passed(player, carrier, ctx) else Vector3.ZERO
	if shoulder != Vector3.ZERO:
		# The carrier runs past him: he runs at his shoulder and leans on him.
		intent = Steering.seek(player, shoulder)
		intent.sprint = Steering.flat(carrier.motion.velocity).length() > float(Config.get_value("player", "duel_sprint_speed", 4.7))
	var state := player.ai
	state.tackle_timer -= delta
	if player.footing.free_of == carrier and player.footing.free_left > 0.0:
		# He has just lost such a duel: he gets his feet under him again first.
		state.tackle_timer = maxf(state.tackle_timer, 0.1)
		state.body_first = false
	var gap := from_him.length()
	if player.footing.held_by == carrier or kept == null and state.body_first and gap < Steering.num("hold_go_distance", 1.9) and player.footing.free_of != carrier:
		# Body against body: he comes up against him, stays on him step for step and leans. No foot goes in before one of them gives way (HoldOff).
		var run := Steering.flat(carrier.motion.velocity) - from_him.normalized() * (gap - player.radius - carrier.radius) * 3.5
		intent = PlayerIntent.new()
		intent.move = (run / maxf(0.5, player.motion.top_speed(false))).limit_length(1.0)
		intent.face = -from_him
		if player.footing.held_by == carrier:
			state.contain_go = maxf(state.contain_go, 0.3)
		return intent
	var reach := float(Config.get_value("player", "tackle_reach", 1.3)) * Steering.num("tackle_reach_factor", 0.9)
	if player.flat_distance_to(ctx.ball.position) <= reach and state.tackle_timer <= 0.0 \
			and carrier.handling.time_on_ball >= player.team.tuning.steal_wait:
		state.tackle_timer = Steering.num("tackle_check_interval", 0.4)
		# With the carrier's body in the way he mostly waits, and goes round him.
		var way_in := minf(1.0, TackleRules.way_in(player, carrier, ctx.ball))
		if ctx.rng.randf() < player.team.tuning.tackle_attempt_chance * player.stat("tackle_attempt_mult", 1.0) * way_in:
			intent.tackle_pressed = true
			intent.tackle_slide = ctx.rng.randf() < Steering.num("slide_tackle_chance", 0.15)
	return intent


## Press back: the second one comes at the carrier too, from the side of our goal.
static func _double(player: Player, delta: float, ctx: MatchContext) -> PlayerIntent:
	var ball := Steering.flat(ctx.ball.position)
	var own_goal := Vector3(player.team.own_goal_x(ctx.court), 0.0, 0.0)
	var spot := ball + (own_goal - ball).limit_length(Steering.num("press_back_double", 1.8))
	if player.flat_distance_to(spot) < 1.0 and ctx.possession.holder != null:
		return _chase(player, delta, ctx)
	var intent := Steering.seek(player, spot)
	intent.sprint = true
	return intent
