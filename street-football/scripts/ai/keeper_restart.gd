class_name KeeperRestart
extends RefCounted
## The keeper's calm restart: he keeps the ball in his hands a moment, puts it down when nobody is
## near, looks up, then passes it with his feet; an opponent who comes near makes him play at once.
## Until then the other side's computer players walk back and leave him room.
## Used by KeeperAI and SupportAI. Numbers: data/config/ai.json (_keeper_restart).


## Nobody near enough to trouble him: he may put the ball down.
static func may_place(keeper: Player) -> bool:
	return keeper.team.opponent.nearest_distance_to(keeper.position) >= Steering.num("keeper_place_room", 4.5)


## An opponent is coming at the ball at his feet: no more waiting.
static func pressed(keeper: Player) -> bool:
	return keeper.team.opponent.nearest_distance_to(keeper.position) < Steering.num("keeper_pressed_distance", 3.5)


## Has he waited long enough to play it? In his hands: always the whole time. At his feet: until
## somebody comes.
static func has_waited(keeper: Player) -> bool:
	if keeper.ball_in_hands:
		return keeper.ai.hold_timer >= Steering.num("keeper_hold_seconds", 2.0)
	return keeper.ai.hold_timer >= Steering.num("keeper_hold_feet_seconds", 1.2) or pressed(keeper)


## Nobody is free: may he still wait before he clears it?
static func may_wait(keeper: Player) -> bool:
	if keeper.ball_in_hands:
		return keeper.ai.hold_timer < Steering.num("keeper_patience_seconds", 4.0)
	return keeper.ai.hold_timer < Steering.num("keeper_patience_feet_seconds", 3.0) and not pressed(keeper)


## The ball is in the hands of the other side's keeper (nobody can take it from him), or he has
## just put it down.
static func other_keeper_restarts(team: Team, ctx: MatchContext) -> bool:
	var holder := ctx.possession.holder
	return holder != null and holder.team != team and (holder.ball_in_hands or holder.placed_left > 0.0)


## The nearest opponent walks back to keeper_give_way_distance in front of him, facing the ball.
static func give_way(player: Player, delta: float, ctx: MatchContext) -> PlayerIntent:
	var keeper := ctx.possession.holder
	var from := Steering.flat(player.position - keeper.position)
	var ahead := Vector3(keeper.team.attack_sign, 0.0, 0.0)
	# Straight away from him, but always up the court, never toward the goal line.
	var way := (from.normalized() + ahead).normalized() if from.dot(ahead) > 0.0 else ahead
	var spot := AttackShape.clamp_to_court(Steering.flat(keeper.position) + way * Steering.num("keeper_give_way_distance", 7.0), ctx.court)
	var intent := SteadyRun.seek(player, SteadyRun.spot(player, spot, delta))
	intent.sprint = false
	intent.face = Steering.flat(ctx.ball.position - player.position)
	return intent
