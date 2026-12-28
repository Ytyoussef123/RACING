class_name AttackRoles
extends RefCounted
## Jobs of the players without the ball while their side has it, given by the team brain at each
## decision tick: SUPPORT (a short pass next to the carrier), FORWARD (high and wide; makes runs in
## behind the last defender) and COVER (stays behind the ball). The players nearest the job spots
## take the jobs; a player keeps his job unless another is clearly closer, and his formation role
## prefers its job (role_jobs: a defender covers, a striker goes forward). Also the timers of the
## runs and of the give-and-go (the passer runs forward after his pass).
## Spots: AttackShape. Numbers: data/config/ai.json (role_*, run_*, give_go_*).

## Every way to give the first n jobs to n players: PERMUTATIONS[n][k][i] = job of player i
## (0 support, 1 forward, 2 cover).
const PERMUTATIONS := [[], [[0]], [[0, 1], [1, 0]], [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]]


## True when our side has the ball, or our pass is on its way to a teammate.
static func in_possession(team: Team, ctx: MatchContext) -> bool:
	return carrier_of(team, ctx) != null


## The player the shape is built around: our holder, or the teammate our pass is going to.
static func carrier_of(team: Team, ctx: MatchContext) -> Player:
	var holder := ctx.possession.holder
	if holder != null:
		return holder if holder.team == team else null
	var target := ctx.possession.pass_target
	return target if target != null and target.team == team else null


## Every frame: counts the run and give-and-go timers down (a run also ends at its spot), and
## starts a give-and-go for the player of ours who just passed (not the last man back).
static func tick(brain: TeamBrain, delta: float, ctx: MatchContext) -> void:
	OfferRun.tick(brain.team, delta)
	var outfield := brain.team.outfield()
	for p in outfield:
		var s := p.ai
		s.go_left = maxf(0.0, s.go_left - delta)
		s.corner_left = maxf(0.0, s.corner_left - delta)
		s.run_cooldown = maxf(0.0, s.run_cooldown - delta)
		if s.run_left > 0.0:
			s.run_left -= delta
			if s.run_left <= 0.0 or p.flat_distance_to(AttackShape.run_spot(p, ctx)) < Steering.num("run_arrive_distance", 1.2):
				end_run(p)
	var possession := ctx.possession
	if possession.kick_count == brain.kick_seen:
		return
	brain.kick_seen = possession.kick_count
	var passer := possession.last_kicker
	if passer == null or passer.team != brain.team or passer.is_keeper or possession.last_kick_kind != "pass":
		return
	if _deepest(outfield, ctx) == passer or brain.is_anchor(passer) or ctx.rng.randf() >= brain.team.tuning.give_go_chance:
		return
	passer.ai.go_left = Steering.num("give_go_seconds", 1.6)
	passer.ai.go_target = AttackShape.give_go_spot(passer, ctx, possession.pass_target)


## Decision tick while our side has the ball: gives the players without the ball their jobs and
## maybe sends the forward on a run in behind.
static func assign(brain: TeamBrain, ctx: MatchContext, human_player: Player) -> void:
	var team := brain.team
	var carrier := carrier_of(team, ctx)
	var off: Array[Player] = []
	for p in team.outfield():
		if p == carrier or p == human_player:
			_stand_down(p)
		else:
			off.append(p)
	if carrier == null or carrier.is_keeper:
		# Our keeper has the ball: everyone takes his formation slot to offer an outlet.
		for p in off:
			p.ai.attack_role = AiPlayerState.AttackRole.NONE
		return
	if brain.sheet != null:
		_sheet_jobs(brain, ctx, off, carrier, human_player)
		_maybe_run(team, off, carrier, ctx)
		OfferRun.look(team, off, carrier, ctx)
		return
	var ball_z := ctx.ball.position.z
	if absf(ball_z) >= Steering.num("forward_side_switch_z", 2.5):
		brain.forward_side = -signf(ball_z)
	var forward_spot := AttackShape.forward_spot(team, ctx, brain.forward_side)
	var cover_spot := AttackShape.cover_spot(team, ctx, brain.forward_side)
	brain.support_angle = AttackShape.best_support_angle(carrier, ctx, brain.support_angle, [forward_spot, cover_spot])
	var spots := [AttackShape.support_spot(carrier, ctx, brain.support_angle), forward_spot, cover_spot]
	_give_jobs(off, spots)
	_maybe_run(team, off, carrier, ctx)
	OfferRun.look(team, off, carrier, ctx)


## Our side lost the ball: no more jobs, runs or give-and-go.
static func clear(team: Team) -> void:
	for p in team.players:
		_stand_down(p)


static func end_run(p: Player) -> void:
	p.ai.run_left = 0.0
	p.ai.run_cooldown = Steering.num("run_cooldown", 2.5)


static func _stand_down(p: Player) -> void:
	p.ai.attack_role = AiPlayerState.AttackRole.NONE
	p.ai.corner_left = 0.0
	p.ai.go_left = 0.0
	p.ai.offer_left = 0.0
	if p.ai.run_left > 0.0:
		end_run(p)


## The cheapest way to give the jobs: the sum of the distances to the job spots, minus
## role_keep_bonus for each player keeping his job and role_job_bonus when the job suits his
## formation role. A player running in behind stays the forward.
static func _give_jobs(off: Array[Player], spots: Array) -> void:
	var n := mini(off.size(), spots.size())
	if n == 0:
		return
	var keep := Steering.num("role_keep_bonus", 3.0)
	var suits := Steering.num("role_job_bonus", 2.0)
	var role_jobs: Dictionary = Config.get_value("ai", "role_jobs", {})
	var best: Array = PERMUTATIONS[n][0]
	var best_cost := INF
	for perm: Array in PERMUTATIONS[n]:
		var cost := 0.0
		var allowed := true
		for i in range(n):
			var job: int = perm[i]
			var p := off[i]
			var role := _job(job)
			if p.ai.run_left > 0.0 and role != AiPlayerState.AttackRole.FORWARD:
				allowed = false
				break
			var spot: Vector3 = spots[job]
			cost += p.flat_distance_to(spot)
			if p.ai.attack_role == role:
				cost -= keep
			if str(role_jobs.get(p.role, "")) == _job_name(job):
				cost -= suits
		if allowed and cost < best_cost:
			best_cost = cost
			best = perm
	for i in range(off.size()):
		if i < n:
			var job: int = best[i]
			off[i].ai.attack_role = _job(job)
		else:
			off[i].ai.attack_role = AiPlayerState.AttackRole.NONE


## The forward starts a run in behind the last defender now and then (run_rate per second, by
## difficulty) while the carrier faces forward and the run stays within passing range.
static func _maybe_run(team: Team, off: Array[Player], carrier: Player, ctx: MatchContext) -> void:
	if ctx.possession.holder != carrier:
		return
	for p in off:
		var s := p.ai
		if team.brain.plays.part_of(p) != TeamPlays.Part.NONE or s.attack_role != AiPlayerState.AttackRole.FORWARD or s.run_left > 0.0 or s.run_cooldown > 0.0:
			continue
		s.run_z = AttackShape.run_lane(p, ctx)
		if not AttackShape.may_run(p, carrier, ctx):
			continue
		# A way for a through pass is open right now: he goes for it, and much sooner.
		var rate := team.tuning.run_rate
		var lane := ThroughLane.best(carrier, p, ctx)
		if not lane.is_empty() and int(lane["beaten"]) > 0:
			s.run_z = (lane["spot"] as Vector3).z
			rate *= Steering.num("run_open_lane_mult", 5.0)
		if ctx.rng.randf() < rate * team.tuning.decision_interval:
			s.run_left = Steering.num("run_seconds", 2.4)
			s.offer_left = 0.0


static func _job(index: int) -> AiPlayerState.AttackRole:
	if index == 0:
		return AiPlayerState.AttackRole.SUPPORT
	if index == 1:
		return AiPlayerState.AttackRole.FORWARD
	return AiPlayerState.AttackRole.COVER


static func _job_name(index: int) -> String:
	if index == 0:
		return "support"
	if index == 1:
		return "forward"
	return "cover"


## The outfield player nearest our own goal.
static func _deepest(players: Array[Player], ctx: MatchContext) -> Player:
	var best: Player = null
	var best_frac := INF
	for p in players:
		var frac := p.team.to_frac(p.position.x, ctx.court)
		if frac < best_frac:
			best_frac = frac
			best = p
	return best


## Jobs with a team sheet (TeamSheet): the last man covers behind; the others fill the lanes the
## carrier (and the person's player, when he is up with the ball) leave free: a wall is WIDE, the
## middle is FORWARD. The striker runs to the corner when the wide carrier is pressed.
static func _sheet_jobs(brain: TeamBrain, ctx: MatchContext, off: Array[Player], carrier: Player, human: Player) -> void:
	var team := brain.team
	var sheet := brain.sheet
	var court := ctx.court
	var rest: Array[Player] = []
	for p in off:
		if brain.is_anchor(p):
			p.ai.attack_role = AiPlayerState.AttackRole.COVER
			p.ai.corner_left = 0.0
		else:
			rest.append(p)
	var lanes := [-1, 0, 1]
	var middle := sheet.middle_spot(team, ctx)
	var carrier_lane := sheet.lane_of(carrier.position.z, court)
	# A carrier deep in the middle leaves the middle lane up the court free.
	if carrier_lane != 0 or carrier.flat_distance_to(middle) < Steering.spread("support_distance", 7.5, court):
		lanes.erase(carrier_lane)
	if human != null and human != carrier and not brain.is_anchor(human) \
			and team.to_frac(human.position.x, court) >= team.to_frac(ctx.ball.position.x, court) - 3.0 / court.length:
		lanes.erase(sheet.lane_of(human.position.z, court))
	_give_lanes(rest, lanes, sheet, team, ctx, middle)
	if carrier_lane == 0 or ctx.possession.holder != carrier:
		return
	if team.opponent.nearest_distance_to(carrier.position) > sheet.num("corner_pressed", 3.0):
		return
	for p in rest:
		if p.ai.attack_role == AiPlayerState.AttackRole.FORWARD and p.ai.run_left <= 0.0 and p.ai.corner_left <= 0.0 \
				and team.brain.plays.part_of(p) == TeamPlays.Part.NONE:
			p.ai.corner_left = sheet.num("corner_seconds", 2.5)
			p.ai.corner_side = float(carrier_lane)


## The cheapest way to put `players` in `lanes` (sum of distances to the lane spots; a striker
## prefers the middle and a midfielder a wall, role_job_bonus; keeping one's lane, role_keep_bonus).
## Players left over support the carrier.
static func _give_lanes(players: Array[Player], lanes: Array, sheet: TeamSheet, team: Team, ctx: MatchContext, middle: Vector3) -> void:
	var keep := Steering.num("role_keep_bonus", 3.0)
	var suits := Steering.num("role_job_bonus", 2.0)
	var spots := {}
	for lane in lanes:
		spots[lane] = middle if lane == 0 else sheet.wide_spot(team, ctx, float(lane))
	var best: Array = []
	var best_cost := INF
	for order in _orders(lanes, players.size()):
		var cost := 0.0
		for i in range(order.size()):
			var lane: int = order[i]
			var p := players[i]
			if lane == 99:
				cost += 100.0
				continue
			cost += p.flat_distance_to(spots[lane])
			if _lane_of_role(p) == lane:
				cost -= keep
			if (lane == 0) == (p.role == "ATT"):
				cost -= suits
		if cost < best_cost:
			best_cost = cost
			best = order
	for i in range(players.size()):
		var lane: int = best[i] if i < best.size() else 99
		var s := players[i].ai
		if lane == 99:
			s.attack_role = AiPlayerState.AttackRole.SUPPORT
		elif lane == 0:
			s.attack_role = AiPlayerState.AttackRole.FORWARD
		else:
			s.attack_role = AiPlayerState.AttackRole.WIDE
			s.wide_side = float(lane)
			s.corner_left = 0.0


## Every way to give `count` players a lane each (99 = no lane left: he supports).
static func _orders(lanes: Array, count: int) -> Array:
	if count == 0:
		return [[]]
	var result: Array = []
	for rest_order in _orders(lanes, count - 1):
		for lane in lanes + [99]:
			if lane != 99 and rest_order.has(lane):
				continue
			result.append(rest_order + [lane])
	return result


## The lane a player had at the last decision (-1, 0, +1), or 98 for none.
static func _lane_of_role(p: Player) -> int:
	if p.ai.attack_role == AiPlayerState.AttackRole.FORWARD:
		return 0
	if p.ai.attack_role == AiPlayerState.AttackRole.WIDE:
		return int(p.ai.wide_side)
	return 98
