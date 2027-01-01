class_name DribbleFeet
extends RefCounted
## Which foot can play the ball, and when it is in its reach (Dribbling, DribblePace).


## Seconds until a foot can be on the ball for a turn, as they both go now (dribble_turn_windup at least: the foot has to get
## there; -1: not within dribble_turn_foresees). The foot sets off at once, so that it comes in a stride, not in a jump.
func _soon_in_reach(d: Dribbling, player: Player, to_ball: Vector3, ball_vel: Vector3) -> float:
	var closing := ball_vel - Steering.flat(player.motion.velocity)
	var slowing := ball_vel.normalized() * (d._slows + float(Config.get_value("ball", "rolling_friction", 1.6)) + float(Config.get_value("ball", "rolling_drag", 0.25)) * ball_vel.length())
	var wait := _cfg("dribble_turn_windup", 0.1)
	# Both feet far behind the ball in his stride: nobody throws a leg there at once.
	var foot := minf(player.acts.foot_from_ball(1.0), player.acts.foot_from_ball(-1.0))
	if foot != INF:
		wait = clampf(foot / _cfg("dribble_turn_foot_speed", 6.5), wait, _cfg("dribble_turn_windup_most", 0.18))
	while wait <= _cfg("dribble_turn_foresees", 0.25) + 0.001:
		if DribblePace.in_reach(to_ball + closing * wait - slowing * wait * wait * 0.5, player.motion.facing, _low(d, player)):
			return wait
		wait += 1.0 / 60.0
	return -1.0


## Out of a sprint he goes down on his legs to play a ball farther away.
func _low(d: Dribbling, player: Player) -> bool:
	return d.sprint_touch and Steering.flat(player.motion.velocity).length() > _cfg("reach_low_speed", 3.6)


## Degrees between the way he runs and `dir` (0 when he hardly moves).
static func _bend(player: Player, dir: Vector3) -> float:
	var speed := Steering.flat(player.motion.velocity)
	return rad_to_deg(speed.angle_to(dir)) if speed.length() > 0.1 else 0.0


## The foot that pushes it that way with its inside: the right one to his left, the left one to his right.
static func _foot_to_push(player: Player, to_ball: Vector3, push: Vector3) -> float:
	var facing := player.motion.facing
	var aside := push.dot(Vector3(-facing.z, 0.0, facing.x))
	return foot_for(player, to_ball) if absf(aside) < 0.5 else -signf(aside)


## Foot for a touch: +1 right / -1 left, the one on the ball's side, else the preferred foot.
static func foot_for(player: Player, to_ball: Vector3) -> float:
	var facing := player.motion.facing
	var side := to_ball.dot(Vector3(-facing.z, 0.0, facing.x))
	if absf(side) > _cfg("dribble_foot_side_offset", 0.12):
		return signf(side)
	return -1.0 if player.preferred_foot == "left" else 1.0


static func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))


## True when `player` (an opponent of the dribbler) is closer to a ball knocked ahead of him, once
## the dribbler has had it for steal_wait seconds (AiTuning of the player's side).
static func can_steal(player: Player, ctx: MatchContext) -> bool:
	var holder := ctx.possession.holder
	# Caught in a dive, the ball is far from his feet: it is his all the same.
	if holder == null or holder.team == player.team or holder.ball_in_hands:
		return false
	if player.team.tuning != null and holder.handling.time_on_ball < player.team.tuning.steal_wait:
		return false
	# Leaning on him, he has to win the duel first: the carrier must stagger.
	if player.footing.just_leaned() and holder.footing.just_leaned() and holder.footing.stagger_left <= 0.0:
		return false
	var holder_dist := holder.flat_distance_to(ctx.ball.position)
	var exposed := holder.stat("dribble_exposed_distance", _cfg("dribble_exposed_distance", 0.8))
	return holder_dist > exposed and player.flat_distance_to(ctx.ball.position) < holder_dist
