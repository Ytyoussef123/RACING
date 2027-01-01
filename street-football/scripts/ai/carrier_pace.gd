class_name CarrierPace
extends RefCounted
## The computer's man with the ball does not run all the time: he walks with it while nobody hurries him, looks, and runs when
## there is a reason: a man on his heels, a free way to the goal, the goal near, or a team play that waits for him to run.
## He has just been given the ball: a calm step first. He walks more often the further the nearest man in front of him is. He decides again every pace_least to pace_most seconds.
## Used by CarrierAI. Numbers: data/config/ai.json (pace_*).


## Says in `intent` at which pace he goes on with the ball. `space`: meters to the nearest opponent in front of him.
static func apply(player: Player, intent: PlayerIntent, space: float, delta: float, ctx: MatchContext) -> void:
	var s := player.ai
	s.pace_left -= delta
	var fresh := s.pace_had <= 0.0 or player.handling.time_on_ball < s.pace_had
	if fresh or s.pace_left <= 0.0:
		# The further the nearest man in front of him, the more often.
		var quiet := smoothstep(_n("pace_near", 3.5), _n("pace_quiet", 7.0), space)
		s.pace_walks = fresh or ctx.rng.randf() < lerpf(_n("pace_walk_near", 0.03), _n("pace_walk_chance", 0.4), quiet)
		s.pace_left = _n("pace_first_seconds", 0.2) if fresh else ctx.rng.randf_range(_n("pace_least", 0.7), _n("pace_most", 1.6))
	s.pace_had = maxf(0.001, player.handling.time_on_ball)
	if s.pace_walks and not _hurries(player, space, ctx):
		intent.calm = true
		intent.sprint = false


## A reason to run.
static func _hurries(player: Player, space: float, ctx: MatchContext) -> bool:
	var team := player.team
	var goal := Vector3(team.target_goal_x(ctx.court), 0.0, 0.0)
	if player.flat_distance_to(goal) < _n("pace_goal_distance", 13.0):
		return true
	var in_front := 0
	for opp in team.opponent.outfield():
		var to := Steering.flat(opp.position - player.position)
		if (opp.position.x - player.position.x) * team.attack_sign > 0.0:
			in_front += 1
		if to.length() < _n("pace_heels", 2.0) and to.dot(player.motion.facing) < 0.0 \
				and (Steering.flat(opp.motion.velocity) - Steering.flat(player.motion.velocity)).dot(-to) > 0.0:
			# Somebody comes from behind.
			return true
	return in_front <= int(_n("pace_break_men", 1.0)) and space > _n("pace_break_space", 6.0)


static func _n(key: String, fallback: float) -> float:
	return Steering.num(key, fallback)
