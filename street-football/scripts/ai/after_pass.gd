class_name AfterPass
extends RefCounted
## What a player does after his pass or cross (AI players, and the human's player once the control has gone to the
## receiver): as long as the ball travels he walks or jogs, turned to where he sent it (PassWatch). Once a teammate has
## it he runs where he likes, without sprinting until the calm moment after his pass is over (after_pass_* seconds since
## the kick). The other side winning the ball ends it at once.
## Numbers: data/config/ai.json (after_pass_*, watch_pass_*).


## Called when `player` has just passed the ball.
static func start(player: Player, ctx: MatchContext) -> void:
	player.ai.after_pass = Steering.num("after_pass_settle_seconds", 0.25) + Steering.num("after_pass_jog_seconds", 1.2)
	player.ai.watch.begin(player, ctx)


static func adjust(player: Player, intent: PlayerIntent, delta: float, ctx: MatchContext) -> void:
	var state := player.ai
	state.after_pass = maxf(0.0, state.after_pass - delta)
	if state.watch.active:
		if state.watch.goes_on(player, ctx):
			state.watch.adjust(player, intent, delta, ctx)
			# A give-and-go or a run in behind waits for the ball to arrive.
			state.go_left += delta if state.go_left > 0.0 else 0.0
			state.run_left += delta if state.run_left > 0.0 else 0.0
			return
		_free(player, ctx)
	var holder := ctx.possession.holder
	if holder == player or (holder != null and holder.team != player.team) or ctx.possession.pass_target == player:
		state.after_pass = 0.0
		state.watch.stop()
	if state.after_pass > 0.0:
		intent.sprint = false
	if state.watch.leaving > 0.0:
		state.watch.come_round(intent, delta)


## The ball has arrived: at a walk he may go any way at once, at a run he bends it (SteadyRun).
static func _free(player: Player, ctx: MatchContext) -> void:
	var holder := ctx.possession.holder
	if holder != null and holder != player and holder.team == player.team:
		player.ai.watch.leave()
	else:
		player.ai.watch.stop()
	var run := Steering.flat(player.motion.velocity)
	player.ai.heading = run.normalized() if run.length() > Steering.num("watch_pass_free_speed", 2.2) else Vector3.ZERO
	player.ai.sprinting = false
