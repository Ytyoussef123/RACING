class_name Marking
extends RefCounted
## Marking a man: the defender stays near him, between him and our goal and a little on the ball's
## side, and goes with him when he runs, a moment late (mark_late of the difficulty): a sharp run
## leaves him behind for a second. He stands still only while his man does. How near: the player's
## marking stat, then mark_distance_mult of the difficulty. Numbers: data/config/ai.json (mark_*).


static func intent_for(player: Player, man: Player, ctx: MatchContext) -> PlayerIntent:
	var spot := SupportAI.goal_side(player, point(player, man, ctx), ctx)
	spot = SupportAI.keep_room(player, spot, ctx, "mark_press_room")
	spot = AttackShape.spaced(player, spot, ctx, _n("mark_spacing_min", 2.5), _n("defend_spacing_push", 1.0))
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
	intent.sprint = d > _n("mark_sprint_distance", 2.0)
	return intent


## Where he wants to stand.
static func point(player: Player, man: Player, ctx: MatchContext) -> Vector3:
	var tuning := player.team.tuning
	var his := Steering.flat(man.position) - Steering.flat(man.motion.velocity) * (tuning.mark_late if tuning != null else 0.0)
	var to_goal := Steering.flat(Vector3(player.team.own_goal_x(ctx.court), 0.0, 0.0) - his).normalized()
	var to_ball := Steering.flat(ctx.ball.position - his).normalized()
	var side := (to_goal + to_ball * _n("mark_ball_side", 0.35)).normalized()
	var mult := tuning.mark_distance_mult if tuning != null else 1.0
	var near := player.stat("mark_distance", _n("mark_distance", 1.5)) * mult
	if KeeperRestart.other_keeper_restarts(player.team, ctx):
		# Their keeper plays it out calmly: a short pass stays possible.
		near = maxf(near, _n("mark_keeper_distance", 3.0))
	return his + side * near


static func _n(key: String, fallback: float) -> float:
	return Steering.num(key, fallback)
