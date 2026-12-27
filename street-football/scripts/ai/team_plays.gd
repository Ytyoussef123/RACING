class_name TeamPlays
extends RefCounted
## Tactics played together, on top of the usual jobs (AttackRoles). A play gives some teammates a
## part for a few seconds; the carrier (computer) looks for them, the human carrier sees them run:
## - COUNTER: the ball has just been won: two teammates sprint up the court, one on each side.
## - CUT_BACK: the carrier is deep on a side: one runs in front of the goal, one waits at the edge.
## - OVERLAP: the carrier faces a defender on a side: a teammate runs past him along the wall.
## - THIRD_MAN: a pass goes up to a teammate: another one is already running for the next pass.
## - Press back (`press_left`): the ball has just been lost: two press at once, the others tight on their man.
## How often: play_chance and press_back_chance by difficulty. Numbers: data/config/ai.json (play_*).

enum Play { NONE, COUNTER, CUT_BACK, OVERLAP, THIRD_MAN }
enum Part { NONE, LEFT, RIGHT, NEAR, EDGE, WIDE, THIRD }

var play: Play = Play.NONE
## Seconds left of the play, and before another one may start.
var left: float = 0.0
var rest: float = 0.0
## Who has the ball in this play (null: anybody of ours), and who has a part: Player -> Part.
var owner: Player = null
var parts: Dictionary = {}
var press_left: float = 0.0
## The last time a play was on: [its name, played or not (the draw), how many times so far]. For the
## measures: the refused ones show what happens without it.
var last_draw: Array = ["", false, 0]

## The last kick already looked at, and which side had the ball before.
var kick_seen: int = -1
var they_had: bool = false
var we_had: bool = false
## Only this tactic is played, when given (for the tactics lab).
var only: String = ""


func reset() -> void:
	stop()
	rest = 0.0
	press_left = 0.0
	we_had = false
	they_had = false


func part_of(player: Player) -> Part:
	return parts.get(player, Part.NONE)


func stop() -> void:
	if play != Play.NONE:
		rest = Steering.num("play_rest_seconds", 2.5)
	play = Play.NONE
	left = 0.0
	owner = null
	parts = {}


## Every frame: the clocks, the end of a play, and the plays that start on an event (ball won, ball
## lost, a pass played).
func tick(team: Team, delta: float, ctx: MatchContext, human: Player) -> void:
	left = maxf(0.0, left - delta)
	rest = maxf(0.0, rest - delta)
	press_left = maxf(0.0, press_left - delta)
	var ours := AttackRoles.in_possession(team, ctx)
	var theirs := AttackRoles.in_possession(team.opponent, ctx)
	var holder := ctx.possession.holder
	if play != Play.NONE and (left <= 0.0 or not ours or (owner != null and holder != null and holder != owner)):
		# The ball reached one of them: the next play may follow at once (overlap, then cut-back).
		var worked := holder != null and part_of(holder) != Part.NONE
		stop()
		if worked:
			rest = 0.0
	if ours:
		press_left = 0.0
		if they_had and holder != null:
			they_had = false
			_try_counter(team, ctx, human)
		we_had = true
	elif theirs and holder != null:
		if we_had:
			we_had = false
			_try_press_back(team, ctx)
		they_had = true
	if ctx.possession.kick_count != kick_seen:
		kick_seen = ctx.possession.kick_count
		if ours and ctx.possession.last_kick_kind == "pass" and ctx.possession.last_kicker.team == team:
			_try_third_man(team, ctx, human)


## Decision tick, our side has the ball: the plays that start from where the carrier is.
func look(team: Team, ctx: MatchContext, human: Player) -> void:
	var carrier := ctx.possession.holder
	if play != Play.NONE or rest > 0.0 or carrier == null or carrier.team != team or carrier.is_keeper:
		return
	var frac := team.to_frac(carrier.position.x, ctx.court)
	var wide := absf(carrier.position.z)
	if frac > _n("cut_back_min_frac", 0.68) and wide > ctx.court.half_width * _n("cut_back_min_wide", 0.35):
		_try_cut_back(team, carrier, ctx, human)
	elif frac > _n("overlap_min_frac", 0.3) and frac < _n("overlap_max_frac", 0.74) \
			and wide > ctx.court.half_width * _n("overlap_min_wide", 0.16) \
			and wide < ctx.court.half_width - _n("overlap_room", 4.0):
		_try_overlap(team, carrier, ctx, human)


## Where a player with a part goes now.
func spot(player: Player, ctx: MatchContext) -> Vector3:
	var team := player.team
	var court := ctx.court
	var ball := ctx.ball.position
	var ball_frac := team.to_frac(ball.x, court)
	var frac := 0.0
	var z := 0.0
	match part_of(player):
		Part.LEFT, Part.RIGHT:
			frac = minf(ball_frac + _n("counter_ahead", 11.0) / court.length, _n("counter_max_spot_frac", 0.86))
			z = (-1.0 if part_of(player) == Part.LEFT else 1.0) * court.half_width * _n("counter_width", 0.5)
		Part.NEAR:
			frac = 1.0 - _n("cut_back_near_depth", 3.0) / court.length
			z = -signf(ball.z) * _n("cut_back_near_z", 0.8)
		Part.EDGE:
			frac = 1.0 - _n("cut_back_edge_depth", 8.5) / court.length
			z = signf(ball.z) * _n("cut_back_edge_z", 0.5)
		Part.WIDE:
			frac = minf(ball_frac + _n("overlap_ahead", 8.0) / court.length, _n("counter_max_spot_frac", 0.86))
			z = signf(ball.z) * (court.half_width - _n("overlap_wall", 1.7))
		Part.THIRD:
			var from := owner.position if owner != null else ball
			frac = minf(team.to_frac(from.x, court) + _n("third_man_ahead", 6.0) / court.length, _n("counter_max_spot_frac", 0.86))
			var side := signf(player.position.z - from.z)
			z = from.z + (side if side != 0.0 else 1.0) * _n("third_man_side", 3.0)
	return AttackShape.clamp_to_court(Vector3(team.frac_to_x(frac, court), 0.0, z), court)


## The teammate the computer's carrier should give the ball to now because of the play, or null.
func wanted(carrier: Player, ctx: MatchContext) -> Player:
	if play == Play.NONE or (owner != null and owner != carrier):
		return null
	var team := carrier.team
	var my_frac := team.to_frac(carrier.position.x, ctx.court)
	if play == Play.CUT_BACK and my_frac < _n("cut_back_pass_frac", 0.8):
		return null
	var best: Player = null
	var best_score := -INF
	for mate: Player in parts:
		if mate == carrier:
			continue
		var d := carrier.flat_distance_to(mate.position)
		var ahead := (team.to_frac(mate.position.x, ctx.court) - my_frac) * ctx.court.length
		var room := team.opponent.nearest_distance_to(mate.position)
		if d < _n("pass_min_distance", 3.0) or d > _n("pass_max_distance", 20.0) or room < _n("play_pass_room", 1.5):
			continue
		if play != Play.CUT_BACK and ahead < _least_ahead():
			continue
		if not CarrierAI.lane_clear(carrier.position, mate.position, team.opponent):
			continue
		var score := minf(room, _n("pass_open_cap", 5.0)) + ahead * _n("play_ahead_weight", 0.3) * (0.0 if play == Play.CUT_BACK else 1.0)
		if score > best_score:
			best_score = score
			best = mate
	return best


## Where the computer's carrier takes the ball: the goal, or the end of the side for a cut-back.
func way(carrier: Player, ctx: MatchContext, goal: Vector3) -> Vector3:
	if play != Play.CUT_BACK or owner != carrier:
		return goal
	var team := carrier.team
	if team.to_frac(carrier.position.x, ctx.court) > _n("cut_back_deep_frac", 0.88):
		return goal
	return Vector3(team.frac_to_x(_n("cut_back_deep_frac", 0.88) + 0.03, ctx.court), 0.0,
		signf(carrier.position.z) * maxf(absf(carrier.position.z), ctx.court.half_width * _n("cut_back_min_wide", 0.35)))


## How far up the runner must be to get the ball: the third man may take it level with the carrier.
func _least_ahead() -> float:
	return _n("third_man_pass_ahead", -1.0) if play == Play.THIRD_MAN else _n("play_pass_ahead", 1.5)


## Overlap, third man: the carrier keeps the ball while the teammate comes, unless a defender is on him.
func waits(carrier: Player) -> bool:
	if (play != Play.OVERLAP and play != Play.THIRD_MAN) or owner != carrier:
		return false
	for mate: Player in parts:
		if (mate.position.x - carrier.position.x) * carrier.team.attack_sign > _least_ahead():
			return false
	return carrier.team.opponent.nearest_distance_to(carrier.position) > _n("overlap_pressed", 1.6)


## Press back: tight on the opponent, on the ball's side of him, so that the pass does not reach him.
static func tight_mark(opponent: Player, ctx: MatchContext) -> Vector3:
	var to_ball := Steering.flat(ctx.ball.position - opponent.position)
	return Steering.flat(opponent.position) + to_ball.limit_length(_n("press_back_mark", 1.3))


func _start(what: Play, seconds: String, with: Dictionary, by: Player) -> void:
	play = what
	left = _n(seconds, 3.0)
	parts = with
	owner = by
	for p: Player in with:
		p.ai.go_left = 0.0
		p.ai.run_left = 0.0


## One draw for each chance; a refused one waits too, so that it is not drawn again at once.
func _agreed(what: Play, team: Team, ctx: MatchContext) -> bool:
	if _draw(Play.keys()[what], team.tuning.play_chance, ctx):
		return true
	rest = _n("play_rest_seconds", 2.5)
	return false


func _draw(what: String, chance: float, ctx: MatchContext) -> bool:
	var yes := ctx.rng.randf() < chance and (only.is_empty() or only == what)
	last_draw = [what, yes, int(last_draw[2]) + 1]
	return yes


## Our players free for a part: not the carrier, not the human's.
static func _free(team: Team, ctx: MatchContext, human: Player) -> Array[Player]:
	var carrier := AttackRoles.carrier_of(team, ctx)
	var free: Array[Player] = []
	for p in team.outfield():
		# A team sheet's last man never takes a part in a tactic.
		if p != carrier and p != human and not (team.brain != null and team.brain.is_anchor(p)):
			free.append(p)
	free.sort_custom(func(a: Player, b: Player) -> bool:
		return a.position.x * team.attack_sign > b.position.x * team.attack_sign)
	return free


func _try_counter(team: Team, ctx: MatchContext, human: Player) -> void:
	if ctx.possession.holder.is_keeper or team.to_frac(ctx.ball.position.x, ctx.court) > _n("counter_max_frac", 0.62):
		return
	var behind := 0
	for opp in team.opponent.outfield():
		behind += int(opp.position.x * team.attack_sign > ctx.ball.position.x * team.attack_sign)
	# Somebody is on him at once: he needs help near him, not two teammates far away.
	if team.opponent.nearest_distance_to(ctx.possession.holder.position) < _n("counter_room", 1.8):
		return
	var free := _free(team, ctx, human)
	if behind > int(_n("counter_max_defenders", 3.0)) or free.size() < 2 or not _agreed(Play.COUNTER, team, ctx):
		return
	var low := free[0] if free[0].position.z < free[1].position.z else free[1]
	var high := free[1] if low == free[0] else free[0]
	_start(Play.COUNTER, "counter_seconds", {low: Part.LEFT, high: Part.RIGHT}, null)


func _try_cut_back(team: Team, carrier: Player, ctx: MatchContext, human: Player) -> void:
	var free := _free(team, ctx, human)
	if free.size() < 2 or not _agreed(Play.CUT_BACK, team, ctx):
		return
	_start(Play.CUT_BACK, "cut_back_seconds", {free[0]: Part.NEAR, free[1]: Part.EDGE}, carrier)


func _try_overlap(team: Team, carrier: Player, ctx: MatchContext, human: Player) -> void:
	# A defender in front of the carrier, and a teammate level with him or behind, not the last one.
	var faced := false
	for opp in team.opponent.outfield():
		var ahead := (opp.position.x - carrier.position.x) * team.attack_sign
		faced = faced or (ahead > 0.0 and opp.flat_distance_to(carrier.position) < _n("overlap_defender", 6.0))
	if not faced:
		return
	var runner: Player = null
	var free := _free(team, ctx, human)
	for i in range(free.size() - 1):
		var ahead := (free[i].position.x - carrier.position.x) * team.attack_sign
		if ahead < _n("overlap_start_ahead", 2.0) and free[i].flat_distance_to(carrier.position) < _n("overlap_start_distance", 11.0):
			runner = free[i]
			break
	if runner != null and _agreed(Play.OVERLAP, team, ctx):
		_start(Play.OVERLAP, "overlap_seconds", {runner: Part.WIDE}, carrier)


func _try_third_man(team: Team, ctx: MatchContext, human: Player) -> void:
	var passer := ctx.possession.last_kicker
	var target := ctx.possession.pass_target
	if play != Play.NONE or rest > 0.0 or target == null or passer.is_keeper or ctx.possession.last_through \
			or (target.position.x - passer.position.x) * team.attack_sign < _n("third_man_min_pass", 3.0) \
			or team.to_frac(target.position.x, ctx.court) > _n("third_man_max_frac", 0.8):
		return
	var free := _free(team, ctx, human)
	for i in range(free.size()):
		var p := free[i]
		var behind := (target.position.x - p.position.x) * team.attack_sign
		var d := p.flat_distance_to(target.position)
		if p == passer or behind < 0.0 or d < _n("third_man_near", 4.0) or d > _n("third_man_far", 14.0):
			continue
		# Not across the pass: he would take it himself.
		var way := Geometry2D.get_closest_point_to_segment(_flat(p.position), _flat(passer.position), _flat(target.position))
		if way.distance_to(_flat(p.position)) < _n("third_man_off_pass", 2.5):
			continue
		if _agreed(Play.THIRD_MAN, team, ctx):
			_start(Play.THIRD_MAN, "third_man_seconds", {p: Part.THIRD}, target)
			# The passer stays behind the ball: somebody has to.
			passer.ai.go_left = 0.0
		return


func _try_press_back(team: Team, ctx: MatchContext) -> void:
	if team.to_frac(ctx.ball.position.x, ctx.court) > _n("press_back_min_frac", 0.35) and not ctx.possession.holder.is_keeper \
			and _draw("PRESS_BACK", team.tuning.press_back_chance, ctx):
		press_left = _n("press_back_seconds", 3.0)


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


static func _n(key: String, fallback: float) -> float:
	return Steering.num(key, fallback)
