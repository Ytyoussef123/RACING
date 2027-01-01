class_name PlayStarts
extends RefCounted
## When a play of the team begins, and who is in it (TeamPlays).


func _try_counter(t: TeamPlays, team: Team, ctx: MatchContext, human: Player) -> void:
	if ctx.possession.holder.is_keeper or team.to_frac(ctx.ball.position.x, ctx.court) > _n("counter_max_frac", 0.62):
		return
	var behind := 0
	for opp in team.opponent.outfield():
		behind += int(opp.position.x * team.attack_sign > ctx.ball.position.x * team.attack_sign)
	# Somebody is on him at once: he needs help near him, not two teammates far away.
	if team.opponent.nearest_distance_to(ctx.possession.holder.position) < _n("counter_room", 1.8):
		return
	var free := TeamPlays._free(team, ctx, human)
	if behind > int(_n("counter_max_defenders", 3.0)) or free.size() < 2 or not t._agreed(TeamPlays.Play.COUNTER, team, ctx):
		return
	var low := free[0] if free[0].position.z < free[1].position.z else free[1]
	var high := free[1] if low == free[0] else free[0]
	t._start(TeamPlays.Play.COUNTER, "counter_seconds", {low: TeamPlays.Part.LEFT, high: TeamPlays.Part.RIGHT}, null)


func _try_cut_back(t: TeamPlays, team: Team, carrier: Player, ctx: MatchContext, human: Player) -> void:
	var free := TeamPlays._free(team, ctx, human)
	if free.size() < 2 or not t._agreed(TeamPlays.Play.CUT_BACK, team, ctx):
		return
	t._start(TeamPlays.Play.CUT_BACK, "cut_back_seconds", {free[0]: TeamPlays.Part.NEAR, free[1]: TeamPlays.Part.EDGE}, carrier)


func _try_overlap(t: TeamPlays, team: Team, carrier: Player, ctx: MatchContext, human: Player) -> void:
	# A defender in front of the carrier, and a teammate level with him or behind, not the last one.
	var faced := false
	for opp in team.opponent.outfield():
		var ahead := (opp.position.x - carrier.position.x) * team.attack_sign
		faced = faced or (ahead > 0.0 and opp.flat_distance_to(carrier.position) < _n("overlap_defender", 6.0))
	if not faced:
		return
	var runner: Player = null
	var free := TeamPlays._free(team, ctx, human)
	for i in range(free.size() - 1):
		var ahead := (free[i].position.x - carrier.position.x) * team.attack_sign
		if ahead < _n("overlap_start_ahead", 2.0) and free[i].flat_distance_to(carrier.position) < _n("overlap_start_distance", 11.0):
			runner = free[i]
			break
	if runner != null and t._agreed(TeamPlays.Play.OVERLAP, team, ctx):
		t._start(TeamPlays.Play.OVERLAP, "overlap_seconds", {runner: TeamPlays.Part.WIDE}, carrier)


func _try_third_man(t: TeamPlays, team: Team, ctx: MatchContext, human: Player) -> void:
	var passer := ctx.possession.last_kicker
	var target := ctx.possession.pass_target
	if t.play != TeamPlays.Play.NONE or t.rest > 0.0 or target == null or passer.is_keeper or ctx.possession.last_through \
			or (target.position.x - passer.position.x) * team.attack_sign < _n("third_man_min_pass", 3.0) \
			or team.to_frac(target.position.x, ctx.court) > _n("third_man_max_frac", 0.8):
		return
	var free := TeamPlays._free(team, ctx, human)
	for i in range(free.size()):
		var p := free[i]
		var behind := (target.position.x - p.position.x) * team.attack_sign
		var d := p.flat_distance_to(target.position)
		if p == passer or behind < 0.0 or d < _n("third_man_near", 4.0) or d > _n("third_man_far", 14.0):
			continue
		# Not across the pass: he would take it himself.
		var way := Geometry2D.get_closest_point_to_segment(TeamPlays._flat(p.position), TeamPlays._flat(passer.position), TeamPlays._flat(target.position))
		if way.distance_to(TeamPlays._flat(p.position)) < _n("third_man_off_pass", 2.5):
			continue
		if t._agreed(TeamPlays.Play.THIRD_MAN, team, ctx):
			t._start(TeamPlays.Play.THIRD_MAN, "third_man_seconds", {p: TeamPlays.Part.THIRD}, target)
			# The passer stays behind the ball: somebody has to.
			passer.ai.go_left = 0.0
		return


func _try_press_back(t: TeamPlays, team: Team, ctx: MatchContext) -> void:
	if team.to_frac(ctx.ball.position.x, ctx.court) > _n("press_back_min_frac", 0.35) and not ctx.possession.holder.is_keeper \
			and t._draw("PRESS_BACK", team.tuning.press_back_chance, ctx):
		t.press_left = _n("press_back_seconds", 3.0)


static func _n(key: String, fallback: float) -> float:
	return Steering.num(key, fallback)
