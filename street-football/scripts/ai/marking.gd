class_name Marking
extends RefCounted
## Marking a man: the defender stays near him, between him and our goal and a little on the ball's
## side, and goes with him when he runs, a moment late (mark_late of the difficulty): a sharp run
## leaves him behind for a second. He stands still only while his man does. How near: the player's
## marking stat, then mark_distance_mult of the difficulty. Numbers: data/config/ai.json (mark_*).


static func intent_for(player: Player, man: Player, ctx: MatchContext) -> PlayerIntent:
	var spot := SupportAI.goal_side(player, point(player, man, ctx), ctx)
	spot = SupportAI.keep_room(player, spot, ctx, "mark_press_room")
	spot = AttackShape.spaced(player, spot, ctx, Steering.spread("mark_spacing_min", 2.5, ctx.court), _n("defend_spacing_push", 1.0))
	var state := player.ai
	state.spot = spot
	state.has_spot = true
	var d := player.flat_distance_to(spot)
	var his_run := Steering.flat(man.motion.velocity)
	if d < _n("mark_still_distance", 0.6) and his_run.length() < _n("mark_still_speed", 1.0):
		state.arrived = true
		var waiting := PlayerIntent.new()
		waiting.face = Steering.flat(ctx.ball.position - player.position)
		return waiting
	state.arrived = false
	var intent := Steering.seek(player, spot)
	# At his man's pace, and faster the further he is from his place: he does not dash to stand again.
	var pace := maxf(d / _n("mark_pace_distance", 3.0), his_run.length() / maxf(0.1, player.motion.top_speed(false)))
	intent.move = intent.move.limit_length(clampf(pace, _n("mark_pace_min", 0.4), 1.0))
	intent.sprint = d > (_n("mark_sprint_distance", 2.0) if is_urgent(player, man, ctx) else _n("mark_calm_sprint_distance", 7.0))
	return intent


## His man has got away from him toward our goal, is near it, or the ball is on its way to him or near him.
static func is_urgent(player: Player, man: Player, ctx: MatchContext) -> bool:
	var team := player.team
	if ctx.possession.pass_target == man or man.flat_distance_to(ctx.ball.position) < _n("mark_urgent_ball", 5.0):
		return true
	var his_way := man.flat_distance_to(Vector3(team.own_goal_x(ctx.court), 0.0, 0.0))
	if his_way < _n("mark_urgent_goal", 12.0):
		return true
	return his_way < player.flat_distance_to(Vector3(team.own_goal_x(ctx.court), 0.0, 0.0)) and his_way < _n("mark_urgent_past", 22.0)


## Where he wants to stand.
static func point(player: Player, man: Player, ctx: MatchContext) -> Vector3:
	var tuning := player.team.tuning
	var his := Steering.flat(man.position) - Steering.flat(man.motion.velocity) * (tuning.mark_late if tuning != null else 0.0)
	var to_goal := Steering.flat(Vector3(player.team.own_goal_x(ctx.court), 0.0, 0.0) - his).normalized()
	var to_ball := Steering.flat(ctx.ball.position - his).normalized()
	var side := (to_goal + to_ball * _n("mark_ball_side", 0.35)).normalized()
	var mult := tuning.mark_distance_mult if tuning != null else 1.0
	var near := player.stat("mark_distance", _n("mark_distance", 1.5)) * mult
	# The ball far from his man: there is time, he leaves him more room.
	near *= lerpf(1.0, _n("mark_far_mult", 1.8), smoothstep(_n("mark_far_from", 7.0), _n("mark_far_to", 16.0), man.flat_distance_to(ctx.ball.position)))
	if KeeperRestart.other_keeper_restarts(player.team, ctx):
		# Their keeper plays it out calmly: a short pass stays possible.
		near = maxf(near, _n("mark_keeper_distance", 3.0))
	return his + side * near


static func _n(key: String, fallback: float) -> float:
	return Steering.num(key, fallback)
