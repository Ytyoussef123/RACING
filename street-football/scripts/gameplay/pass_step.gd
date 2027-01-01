class_name PassStep
extends RefCounted
## The last step of a ground pass, always for an expert (ExpertPass), at a sprint for anybody: played with the user's own movement (SidePass),
## upright over the foot beside the ball. Running, that foot is not always free: this looks for the soonest moment at which it
## can be there, with one leg or the other, and the ball rolls to the place where the kicking foot meets it.
## Numbers: data/config/player.json (expert_step_*).


## The step for the pass `asked` (SidePass.asked): "foot" (+1 right), "across" (degrees), "lead" (s until the ball leaves) and
## "meets" (where the ball is from him then, flat). {} when he cannot stand for it: today's pass plays.
## `anyhow`: he has waited long enough for a back-heel, he plays it as well as he can.
static func choose(player: Player, asked: Dictionary, ctx: MatchContext, anyhow: bool = false) -> Dictionary:
	if asked.is_empty() or not player.acts.has_movement(SidePass.CLIP):
		return {}
	var way: Vector3 = asked["way"]
	var heel := asked.has("heel")
	var goes := Steering.flat(player.motion.velocity)
	var gap := Steering.flat(ctx.ball.position - player.position)
	var rolls := Steering.flat(ctx.ball.velocity)
	var usual := player.acts.pass_foot(way) if not heel else BackHeel.foot(player, way)
	var size := player.acts.pass_size()
	# The person's men answer the finger: at a sprint they take a step only if it is there soon (sprint_step_leads).
	var leads := "sprint_step_leads" if player.selected and not ExpertPass.expert(player) else "expert_step_leads"
	var best := {}
	var most := INF
	var either := goes.length() > SidePass._n("goes_all", 1.0) and player.handling.kick_foot == 0.0 and not (heel and BackHeel.aside(player, way) != 0.0)
	for foot: float in ([usual, -usual] if either else [usual]):
		var across := BackHeel.across(player.motion.facing, way, foot) if heel else SidePass.across(player.motion.facing, way, foot)
		var faces := SidePass.yaw(way, across, foot)
		# What his leg does not do his body has to turn: with the other foot no more than a little.
		if foot != usual and not heel and absf(angle_difference(faces, atan2(player.motion.facing.x, player.motion.facing.z))) > deg_to_rad(_n("expert_step_other_turns", 12.0)):
			continue
		# There his hips are over the foot that stands, as in the user's file. Standing he steps to the ball, it stays where it is.
		var wanted := gap.lerp(SidePass.place("ball", across, foot, faces, size) - SidePass.hips(across, 0.0, foot, faces, size), SidePassGround.moves(goes.length()))
		for lead: float in Config.get_value("player", "heel_leads" if heel else leads, [0.12]):
			var costs := lead + (_n("expert_step_other_foot", 0.05) if foot != usual else 0.0)
			if costs >= most:
				break
			if not heel and not SidePass.plays(player, way, asked["pace"], lead) or heel and player.in_a_slide():
				continue
			var meets := reached(wanted, gap, rolls - goes, lead)
			if not anyhow and (heel and meets.distance_to(wanted) > _n("heel_ball_misses", 0.12) or not player.acts.stands_for(way, across, foot, lead, meets)):
				continue
			# A leg that has just come forward needs time to go back first: from there it would jump to the ball, or go through it.
			var back := player.acts.swings_back(foot, lead)
			if heel and not anyhow and (back > _n("heel_leg_most", 3.0) or goes.length() > 1.0 and player.acts.foot_from_ball(-foot) < _n("heel_stand_free", 0.13)):
				continue
			costs += maxf(0.0, back - _n("expert_step_leg_free", 3.0)) * _n("expert_step_leg_cost", 0.012)
			if costs < most:
				most = costs
				best = {"foot": foot, "across": across, "lead": lead, "meets": meets}
	return best


## Seconds he goes on until his feet and the ball are right for a back-heel.
static func heel_waits() -> float:
	return _n("heel_waits", 0.35)


## Where the ball can be from him in `lead` seconds, as near as possible to `wanted`: slowed or taken along, never kicked there.
static func reached(wanted: Vector3, gap: Vector3, speed: Vector3, lead: float) -> Vector3:
	var free := gap + speed * lead
	return free + (wanted - free).limit_length(0.5 * _n("expert_step_ball", 12.0) * lead * lead)


## The ball's speed (flat) that brings it to `meets` from him in `left` seconds.
static func ball_speed(meets: Vector3, gap: Vector3, ball: Vector3, him: Vector3, left: float, delta: float) -> Vector3:
	if left < delta:
		return ball
	return ball + (him + (meets - gap) / left - ball).limit_length(_n("expert_step_ball", 12.0) * 1.5 * delta)


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
