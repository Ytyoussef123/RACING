class_name ZoneDefence
extends RefCounted
## A side without the ball, while an outfield player of the other one has it (or a pass is on its way to him): ONE man goes to
## him, the others run back to close a zone (user, 2026-12-29: "un joueur, il me suit, mais l'autre, il court, mais pas vers moi,
## il revient pour fermer une zone ou devant le goal").
## - The presser (Containment): the nearest man who stands between him and our goal; he keeps the job until another one is
##   clearly nearer. Beaten, he leaves it to the cover, who comes across, and runs back to the place that is free.
## - COVER: behind the presser, on the way to our goal. GOAL: the last man, in front of it. FAR: the side away from the ball. With
##   the ball in the middle, one on each side instead (LEFT, RIGHT).
## - Each one leans toward the opponent in his zone, the more the nearer our goal, but none of them comes near the ball.
## The person's player takes the place he is nearest to: the others fill the rest, and nobody presses beside him.
## One per TeamBrain. Numbers: data/config/ai.json (zone_*).

enum Job { NONE, COVER, GOAL, FAR, LEFT, RIGHT }

## Tests: -1 = zone_sides of ai.json, 0 = no side, 1 = home only, 2 = both.
static var sides_override: int = -1

## A man of the other side has the ball, or is about to: the zones are closed now.
var on: bool = false
## Him (null: the ball has just run away from him), and where he is or will meet the ball.
var man: Player = null
var at: Vector3 = Vector3.ZERO
## Who goes to him: a computer player or the person's.
var presser: Player = null
## Player -> Job, and Player -> the opponent in his zone.
var jobs: Dictionary = {}
var guarded: Dictionary = {}

var team: Team
var goal_x: float = 0.0
var _human: Player = null
## The last presser who was beaten, and the seconds before he may press again.
var _beaten: Player = null
var _rest: float = 0.0


func _init(own: Team) -> void:
	team = own


func reset() -> void:
	on = false
	man = null
	presser = null
	jobs = {}
	guarded = {}
	_beaten = null
	_rest = 0.0


static func wanted(own: Team) -> bool:
	var sides := sides_override if sides_override >= 0 else int(_n("zone_sides", 2.0))
	return sides == 2 or sides == 1 and own.index == 0


## Every frame. True when the jobs must be given again at once: another man has the ball, the presser is beaten or on the ground,
## or the person has taken another player (the one he leaves goes back to a zone).
func watch(delta: float, ctx: MatchContext, human: Player) -> bool:
	_rest = maxf(0.0, _rest - delta)
	var before := man
	var was_on := on
	goal_x = team.own_goal_x(ctx.court)
	_see(ctx)
	if not on:
		# The usual jobs again.
		return was_on
	var changed := not was_on or man != before or human != _human
	_human = human
	if presser == null or presser.is_down():
		return true
	if man != null and presser != human and _is_beaten(presser) and _relief(human) != null:
		_beaten = presser
		_rest = _n("zone_relief_rest", 1.6)
		return true
	return changed


func _see(ctx: MatchContext) -> void:
	on = false
	if not wanted(team) or AttackRoles.in_possession(team, ctx) or KeeperRestart.other_keeper_restarts(team, ctx):
		man = null
		return
	var now := AttackRoles.carrier_of(team.opponent, ctx)
	if now != null and now.is_keeper:
		man = null
		return
	if now != null:
		on = true
		man = now
		at = Steering.flat(now.position if ctx.possession.holder == now else ReceiveAssist.meeting_point(now, ctx))
	elif ctx.possession.last_touch_team == team.opponent.index and presser != null:
		# Nobody has it: the nearest one goes for it, the others stay in their zones.
		on = true
		man = null
		at = Steering.flat(ctx.ball.position)
	else:
		man = null


## Who presses, and a zone for each of the others.
func assign(ctx: MatchContext, human: Player, anchor: Player, anchor_presses: bool) -> void:
	_human = human
	presser = _pick(human, anchor if not anchor_presses else null)
	var others: Array[Player] = []
	for p in team.outfield():
		if p != presser:
			others.append(p)
	_give(others, ctx, anchor if anchor != presser else null)
	_look_at_men(ctx)


## The one with the shortest way to the man with the ball, a man already behind him counting as much further.
func _pick(human: Player, not_him: Player) -> Player:
	if man == null:
		return team.closest_outfield_to(at, not_him)
	var best: Player = null
	var least := INF
	# Where he will be in a moment: the one he runs to, not the one he runs away from.
	var soon := at + Steering.flat(man.motion.velocity) * _n("zone_lead_seconds", 0.5)
	for p in team.outfield():
		if p == not_him or p.is_down():
			continue
		var cost := p.flat_distance_to(soon)
		cost += _n("zone_behind_cost", 5.0) * (1.0 - smoothstep(_n("zone_beaten_ahead", -0.4), _n("zone_in_front", 3.0), _ahead(p)))
		if p == presser:
			cost -= _n("zone_keep_bonus", 2.0)
		if p == _beaten and _rest > 0.0:
			cost += _n("zone_beaten_cost", 4.0)
		if p == human:
			# He runs at him by himself, or is about as near: nobody goes with him.
			var goes: bool = human.intent.press_held or human.intent.match_up_held
			cost -= _n("zone_person_presses", 3.0) if goes else _n("zone_person_near", 1.0)
		if cost < least:
			least = cost
			best = p
	return best


## The carrier has got past him and runs at our goal.
func _is_beaten(p: Player) -> bool:
	return _ahead(p) < _n("zone_beaten_ahead", -0.4) and Steering.flat(man.motion.velocity).dot(to_goal(at)) > _n("zone_beaten_speed", 1.5)


## A teammate who can take over: between him and our goal, near enough.
func _relief(human: Player) -> Player:
	var best: Player = null
	var least := _n("zone_relief_reach", 11.0)
	for p in team.outfield():
		if p == presser or p == human or p.is_down() or _ahead(p) < _n("zone_relief_ahead", 1.0):
			continue
		var d := p.flat_distance_to(at)
		if d < least:
			least = d
			best = p
	return best


## How far he stands between the man with the ball and our goal (negative: behind his back).
func _ahead(p: Player) -> float:
	return Steering.flat(p.position - at).dot(to_goal(at))


func to_goal(from: Vector3) -> Vector3:
	return Steering.flat(Vector3(goal_x, 0.0, 0.0) - from).normalized()


## The cheapest way to give the zones: the sum of the ways to run, a zone he has already counting as nearer.
func _give(others: Array[Player], ctx: MatchContext, anchor: Player) -> void:
	var wide := absf(at.z) > _n("zone_wide_z", 0.3) * ctx.court.half_width
	var names: Array = [Job.COVER, Job.GOAL, Job.FAR] if wide else [Job.GOAL, Job.LEFT, Job.RIGHT]
	var spots := {}
	for job: Job in names:
		spots[job] = ZoneRun.spot(self, job, ctx, anchor)
	var best: Array = []
	var least := INF
	for order: Array in AttackRoles.PERMUTATIONS[3]:
		var cost := 0.0
		for i in range(others.size()):
			var job: Job = names[order[i]] if i < 3 else Job.NONE
			if job == Job.NONE:
				continue
			var way := others[i].flat_distance_to(spots[job])
			cost += way + way * way * _n("zone_way_square", 0.05)
			if jobs.get(others[i], Job.NONE) == job:
				cost -= _n("zone_job_bonus", 3.0)
			if others[i] == anchor and job != Job.GOAL:
				cost += 100.0
		if cost < least:
			least = cost
			best = order
	jobs = {}
	for i in range(mini(others.size(), 3)):
		jobs[others[i]] = names[best[i]]


func player_of(job: Job) -> Player:
	for p: Player in jobs:
		if jobs[p] == job:
			return p
	return null


## Whom each one has in his zone: the nearest pair first. The most advanced ones count as nearer.
func _look_at_men(ctx: MatchContext) -> void:
	guarded = {}
	var free: Array[Player] = []
	for p: Player in jobs:
		if p != _human:
			free.append(p)
	var men: Array[Player] = []
	for opp in team.opponent.outfield():
		if opp != man:
			men.append(opp)
	var spots := {}
	for p in free:
		spots[p] = ZoneRun.spot(self, jobs[p], ctx, null)
	while not free.is_empty() and not men.is_empty():
		var who: Player = null
		var whom: Player = null
		var least := _n("zone_man_reach", 9.0)
		for p in free:
			for opp in men:
				var d := opp.flat_distance_to(spots[p]) + p.flat_distance_to(opp.position) * _n("zone_man_way", 0.3)
				if d < least:
					least = d
					who = p
					whom = opp
		if who == null:
			return
		guarded[who] = whom
		free.erase(who)
		men.erase(whom)


static func _n(key: String, fallback: float) -> float:
	return Steering.num(key, fallback)
