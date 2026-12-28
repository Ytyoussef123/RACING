class_name KickOffWait
extends RefCounted
## The kick-off without a rush: the side that does not kick off waits at its places, facing the ball,
## until the first pass, until the ball has gone kick_off_free_distance (m), or kick_off_wait_seconds.
## The match starts it (RestartPlacer.kickoff) and counts it down (tick); SupportAI asks `holds`.
## Numbers: data/config/ai.json (kick_off_*).


static func start(ctx: MatchContext, kicking: Team) -> void:
	ctx.kick_off_by = kicking
	ctx.kick_off_left = Steering.num("kick_off_wait_seconds", 6.0)
	ctx.kick_off_kicks = ctx.possession.kick_count


static func tick(ctx: MatchContext, delta: float) -> void:
	if ctx.kick_off_by == null:
		return
	ctx.kick_off_left -= delta
	if ctx.kick_off_left <= 0.0 or ctx.possession.kick_count != ctx.kick_off_kicks \
			or Steering.flat(ctx.ball.position).length() > Steering.num("kick_off_free_distance", 3.0):
		ctx.kick_off_by = null


## Is this side waiting for the other one's first pass?
static func holds(team: Team, ctx: MatchContext) -> bool:
	return ctx.kick_off_by != null and ctx.kick_off_by != team


## He walks to his kick-off place if he is not there, and watches the ball.
static func intent_for(player: Player, ctx: MatchContext) -> PlayerIntent:
	var to := Steering.flat(FormationPositions.kickoff_position(player, ctx.court, false) - player.position)
	var intent := PlayerIntent.new()
	if to.length() > 0.4:
		intent.move = to.normalized() * Steering.num("kick_off_pace", 0.4)
	intent.face = Steering.flat(ctx.ball.position - player.position)
	return intent
