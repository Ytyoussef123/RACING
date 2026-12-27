class_name TeamSheet
extends RefCounted
## A team sheet: the instructions the computer's players of one side follow in one style with one
## formation (data/sheets/<id>.json, chosen in data/config/ai.json -> team_sheets by formation).
## First sheet: wing play with 1-2-1 (the user's coaching course, 2026-12-26):
## - the last man (the formation's DEF, or the deepest computer player when the person plays him
##   or he is caught up the court) always stays behind: nearer our goal than their most advanced
##   player, never on a run, a give-and-go, a run to offer a pass or a part in a tactic, and he
##   presses only near our goal;
## - with the ball, one player per lane: the two walls and the middle;
## - the striker runs to the corner on the ball's side when the wide carrier is pressed, and the
##   far wide player attacks the far post when the ball is deep in a corner;
## - without the ball, the midfielder on the far side guards that side: the team does not all go
##   to the ball and leave the other side empty.
## The person's own player never follows a sheet.

const SHEETS_DIR := "res://data/sheets/"

## Tests: -1 = the sides named in ai.json (team_sheet_sides), 0 = none, 1 = home only, 2 = both.
static var sides_override: int = -1
static var _cache := {}

var id: String = ""
var values: Dictionary = {}


## The sheet a side plays with now, or null (the usual behaviour).
static func for_team(team: Team) -> TeamSheet:
	if team == null or team.formation == null:
		return null
	var sides := sides_override
	if sides < 0:
		sides = int(Config.get_value("ai", "team_sheet_sides", 1))
	if sides == 0 or (sides == 1 and team.index != 0):
		return null
	var by_formation: Dictionary = Config.get_value("ai", "team_sheets", {})
	var sheet_id := str(by_formation.get(team.formation.id, ""))
	if sheet_id.is_empty():
		return null
	if not _cache.has(sheet_id):
		_cache[sheet_id] = _load(sheet_id)
	return _cache[sheet_id]


static func _load(sheet_id: String) -> TeamSheet:
	var sheet := TeamSheet.new()
	sheet.id = sheet_id
	var path := SHEETS_DIR + sheet_id + ".json"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("TeamSheet: cannot read %s" % path)
		return null
	sheet.values = parsed
	return sheet


func num(key: String, fallback: float) -> float:
	return float(values.get(key, fallback))


## The last man of `team` now (null when there is no computer outfield player): the formation's
## anchor role, unless the person plays him or he is anchor_takeover m further up than the deepest
## other computer player; then that deepest one.
func anchor(team: Team, ctx: MatchContext, human: Player) -> Player:
	var role := str(values.get("anchor_role", "DEF"))
	var named: Player = null
	var deepest: Player = null
	var deepest_frac := INF
	for p in team.outfield():
		if p == human:
			continue
		if p.role == role and named == null:
			named = p
			continue
		var frac := team.to_frac(p.position.x, ctx.court)
		if frac < deepest_frac:
			deepest_frac = frac
			deepest = p
	if named == null:
		return deepest
	if deepest != null and team.to_frac(named.position.x, ctx.court) - deepest_frac > num("anchor_takeover", 3.0) / ctx.court.length:
		return deepest
	return named


## Their outfield player nearest our goal, as a share of the court from our goal line (1 if none).
static func most_advanced_frac(team: Team, ctx: MatchContext) -> float:
	var best := 1.0
	for opp in team.opponent.outfield():
		best = minf(best, team.to_frac(opp.position.x, ctx.court))
	return best


## How high the last man may stand: anchor_gap nearer our goal than their most advanced player.
func anchor_line(team: Team, ctx: MatchContext) -> float:
	return most_advanced_frac(team, ctx) - num("anchor_gap", 2.0) / ctx.court.length


## The last man's spot with the ball: anchor_depth behind the ball, never past his line, near the
## middle (anchor_z_follow of the ball's z).
func anchor_attack_spot(team: Team, ctx: MatchContext) -> Vector3:
	var court := ctx.court
	var frac := team.to_frac(ctx.ball.position.x, court) - num("anchor_depth", 10.0) / court.length
	frac = clampf(minf(frac, anchor_line(team, ctx)), num("anchor_min_frac", 0.1), 1.0)
	var z := ctx.ball.position.z * num("anchor_z_follow", 0.3)
	return AttackShape.clamp_to_court(Vector3(team.frac_to_x(frac, court), 0.0, z), court)


## The last man's spot without the ball: between their most advanced player and our goal,
## anchor_gap nearer our goal than him, a little toward the ball, and never further up than the
## usual cover point behind the ball.
func anchor_defend_spot(team: Team, ctx: MatchContext) -> Vector3:
	var court := ctx.court
	var man: Player = null
	var man_frac := INF
	for opp in team.opponent.outfield():
		var f := team.to_frac(opp.position.x, court)
		if f < man_frac:
			man_frac = f
			man = opp
	var cover := SupportAI.cover_point(team, ctx)
	var frac := minf(team.to_frac(cover.x, court), man_frac - num("anchor_gap", 2.0) / court.length)
	frac = maxf(frac, num("anchor_min_frac", 0.1))
	var z := cover.z
	if man != null:
		z = lerpf(man.position.z, ctx.ball.position.z, num("anchor_z_follow", 0.3))
	return AttackShape.clamp_to_court(Vector3(team.frac_to_x(frac, court), 0.0, z), court)


## May the last man press the carrier? Only near our goal.
func anchor_may_press(team: Team, ctx: MatchContext) -> bool:
	var goal := Vector3(team.own_goal_x(ctx.court), 0.0, 0.0)
	return Steering.flat(ctx.ball.position - goal).length() < num("anchor_press_distance", 11.0)


## The lane of a z: -1 (one wall), 0 (middle), +1 (other wall).
func lane_of(z: float, court: CourtData) -> int:
	if absf(z) < num("lane_middle_z", 0.35) * court.half_width:
		return 0
	return 1 if z > 0.0 else -1


## A wide player's spot by wall `side` (+1 / -1): against the wall, wide_ahead in front of the ball,
## at most wide_behind_line in front of their last defender. When the ball is deep in the other
## corner, the far post.
func wide_spot(team: Team, ctx: MatchContext, side: float) -> Vector3:
	var court := ctx.court
	var ball := ctx.ball.position
	var ball_frac := team.to_frac(ball.x, court)
	if ball_frac > num("far_post_frac", 0.72) and signf(ball.z) == -side and absf(ball.z) > num("lane_middle_z", 0.35) * court.half_width:
		var post_x := team.target_goal_x(court) - team.attack_sign * num("far_post_depth", 3.5)
		return AttackShape.clamp_to_court(Vector3(post_x, 0.0, side * num("far_post_z", 1.6)), court)
	var frac := ball_frac + num("wide_ahead", 2.0) / court.length
	frac = minf(frac, AttackShape.last_defender_frac(team, ctx) - num("wide_behind_line", 1.0) / court.length)
	frac = minf(frac, Steering.num("slot_frac_max", 0.9))
	var z := side * num("wide_width", 0.93) * (court.half_width - 1.0)
	return AttackShape.clamp_to_court(Vector3(team.frac_to_x(frac, court), 0.0, z), court)


## The striker in the corner on wall `side` (faux attaquant): level with their last defender or a
## little past him, corner_wall from the wall.
func corner_spot(team: Team, ctx: MatchContext, side: float) -> Vector3:
	var court := ctx.court
	var frac := minf(AttackShape.last_defender_frac(team, ctx) + Steering.num("forward_gap", 1.0) / court.length,
		num("corner_max_frac", 0.9))
	frac = maxf(frac, team.to_frac(ctx.ball.position.x, court) + Steering.num("forward_min_ahead", 3.0) / court.length)
	var z := side * (court.half_width - num("corner_wall", 1.7))
	return AttackShape.clamp_to_court(Vector3(team.frac_to_x(minf(frac, num("corner_max_frac", 0.9)), court), 0.0, z), court)


## The middle lane's spot (the striker): level with their last defender, near the middle.
func middle_spot(team: Team, ctx: MatchContext) -> Vector3:
	var court := ctx.court
	var frac := AttackShape.last_defender_frac(team, ctx) - Steering.num("forward_gap", 1.0) / court.length
	frac = maxf(frac, team.to_frac(ctx.ball.position.x, court) + Steering.num("forward_min_ahead", 3.0) / court.length)
	frac = minf(frac, Steering.num("slot_frac_max", 0.9))
	return AttackShape.clamp_to_court(Vector3(team.frac_to_x(frac, court), 0.0, ctx.ball.position.z * 0.2), court)


## Without the ball and with the ball on one side: the computer player who guards the other side
## (the furthest out there, not the chaser, the last man, the second presser or the person's player),
## or null when the ball is in the middle.
func far_guard(team: Team, ctx: MatchContext, human: Player, busy: Array) -> Player:
	var bz := ctx.ball.position.z
	if absf(bz) < num("lane_middle_z", 0.35) * ctx.court.half_width:
		return null
	var best: Player = null
	var best_z := INF
	for p in team.outfield():
		if p == human or busy.has(p):
			continue
		var z := p.position.z * signf(bz)
		if z < best_z:
			best_z = z
			best = p
	return best


## The opponent he marks: the one furthest on the far side (past far_guard_man_z), in our part of the
## court, not the carrier; or null.
func far_man(team: Team, ctx: MatchContext) -> Player:
	var bz := ctx.ball.position.z
	var best: Player = null
	var best_z := -num("far_guard_man_z", 0.2) * ctx.court.half_width
	for opp in team.opponent.outfield():
		if opp == ctx.possession.holder:
			continue
		if team.to_frac(opp.position.x, ctx.court) > Steering.num("mark_zone_frac", 0.72):
			continue
		var z := opp.position.z * signf(bz)
		if z < best_z:
			best_z = z
			best = opp
	return best


## His spot when nobody is on the far side: far_guard_z out on that side, a little nearer our goal
## than the ball, never deeper than the last man's line plus far_guard_above_anchor.
func far_guard_spot(team: Team, ctx: MatchContext, anchor_player: Player) -> Vector3:
	var court := ctx.court
	var ball := ctx.ball.position
	var frac := team.to_frac(ball.x, court) - num("far_guard_behind", 2.0) / court.length
	if anchor_player != null:
		frac = maxf(frac, team.to_frac(anchor_player.position.x, court) + num("far_guard_above_anchor", 2.0) / court.length)
	frac = clampf(frac, num("anchor_min_frac", 0.1), Steering.num("slot_frac_max", 0.9))
	var z := -signf(ball.z) * num("far_guard_z", 0.45) * (court.half_width - 1.0)
	return AttackShape.clamp_to_court(Vector3(team.frac_to_x(frac, court), 0.0, z), court)
