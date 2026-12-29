class_name TeamBrain
extends RefCounted
## Team-level AI: every decision tick it picks, when defending, who chases the ball, who covers
## behind him and who marks whom (the most advanced opponents first), or, when attacking, the
## jobs of the players without the ball (AttackRoles); then it writes an intent for every player
## it drives (all except the human's player).

var team: Team
## Outfield player sent to the ball (null when the human's player is the closest).
var chaser: Player = null
## Outfield player covering behind the chaser, between the ball and our goal (or null).
var cover: Player = null
## The opponent nobody marks who is nearest the cover (or null): the cover leans toward him.
var cover_man: Player = null
## Attack shape kept between decisions: the support player's angle from straight toward goal
## (degrees), the forward's side (+1 / -1 in z), and the last kick already seen (give-and-go).
var support_angle: float = 90.0
var forward_side: float = 1.0
var kick_seen: int = -1
## Tactics played together (counter-attack, cut-back, overlap, third man, press back).
var plays := TeamPlays.new()
## Team sheet (TeamSheet) the side plays with now, or null; its last man, who stays behind; and,
## with a sheet, the second player at the carrier during a press back (the last man never is).
var sheet: TeamSheet = null
var anchor: Player = null
var presser2: Player = null
## With a sheet and the ball on one side: the player guarding the other side (or null).
var far_guard: Player = null
## One man at the ball, the others closing zones.
var zone: ZoneDefence

var _think_timer: float = 0.0
## Seconds left before the side reacts to a pass of the other one, and the last kick seen.
var _surprise: float = 0.0
var _pass_seen: int = -1
## What the players have already been told of (_see_changes): the last kick, and the side with the ball.
var _kick_noted: int = -1
var _side_seen: int = -1
## Our side had the ball last frame: winning it gives the jobs at once (the shape forms sooner).
var _had_ball: bool = false


func _init(owner_team: Team) -> void:
	team = owner_team
	zone = ZoneDefence.new(team)


func reset() -> void:
	_think_timer = 0.0
	_surprise = 0.0
	_had_ball = false
	chaser = null
	cover = null
	cover_man = null
	anchor = null
	presser2 = null
	far_guard = null
	plays.reset()
	zone.reset()


func update(delta: float, ctx: MatchContext, human_player: Player) -> void:
	AttackRoles.tick(self, delta, ctx)
	plays.tick(team, delta, ctx, human_player)
	var has_ball := AttackRoles.in_possession(team, ctx)
	if has_ball and not _had_ball:
		_read_sheet(ctx, human_player)
		AttackRoles.assign(self, ctx, human_player)
	_had_ball = has_ball
	var surprised := _is_surprised(delta, ctx)
	_see_changes(ctx)
	var now := zone.watch(delta, ctx, human_player)
	_think_timer -= delta
	if _think_timer <= 0.0 or now:
		_think_timer = team.tuning.decision_interval
		_assign_roles(ctx, human_player)
	for p in team.players:
		if p == human_player:
			continue
		p.ai.react_left -= delta
		var late := surprised or (p.ai.react_left > 0.0 and ctx.possession.holder != p)
		p.intent = _keep_running(p) if late and not p.is_keeper else _intent_for(p, delta, ctx)
		if not p.is_keeper:
			AfterPass.adjust(p, p.intent, delta, ctx)
			if not p.ai.watch.active:
				SteadyRun.apply(p, p.intent, delta)


## True for pass_reaction seconds after a pass of the other side, until somebody has the ball.
func _is_surprised(delta: float, ctx: MatchContext) -> bool:
	var possession := ctx.possession
	if possession.kick_count != _pass_seen:
		_pass_seen = possession.kick_count
		var theirs := possession.last_kick_kind == "pass" and possession.last_kicker != null \
			and possession.last_kicker.team != team
		_surprise = team.tuning.pass_reaction if theirs else 0.0
	_surprise = maxf(0.0, _surprise - delta)
	return _surprise > 0.0 and possession.holder == null


## A pass, or the ball won by the other side: each player sees it at his own moment (react_spread of the
## difficulty), so that they do not all turn in the same picture. The one the ball goes to sees it at once,
## and the one sent to the ball too.
func _see_changes(ctx: MatchContext) -> void:
	var possession := ctx.possession
	var side := possession.holder.team.index if possession.holder != null else _side_seen
	if possession.kick_count == _kick_noted and side == _side_seen:
		return
	_kick_noted = possession.kick_count
	_side_seen = side
	for p in team.outfield():
		p.ai.react_left = 0.0 if p == possession.pass_target or p == chaser else ctx.rng.randf_range(0.0, team.tuning.react_spread)


## He has not seen the pass yet: he goes on as he was.
static func _keep_running(p: Player) -> PlayerIntent:
	var same := PlayerIntent.new()
	same.move = p.intent.move
	same.sprint = p.intent.sprint
	same.face = p.intent.face
	return same


func _intent_for(p: Player, delta: float, ctx: MatchContext) -> PlayerIntent:
	if p.is_keeper:
		return KeeperAI.intent_for(p, delta, ctx)
	if ctx.possession.holder == p:
		return CarrierAI.intent_for(p, delta, ctx)
	return SupportAI.intent_for(p, delta, ctx, self)


## The sheet of the side now (the formation can change during the match) and its last man.
func _read_sheet(ctx: MatchContext, human_player: Player) -> void:
	sheet = TeamSheet.for_team(team)
	anchor = sheet.anchor(team, ctx, human_player) if sheet != null else null


## True for the last man of a sheet.
func is_anchor(p: Player) -> bool:
	return anchor != null and p == anchor


func _assign_roles(ctx: MatchContext, human_player: Player) -> void:
	_read_sheet(ctx, human_player)
	chaser = null
	cover = null
	cover_man = null
	presser2 = null
	far_guard = null
	var before := {}
	for p in team.players:
		before[p] = p.ai.mark
		p.ai.mark = null
	if AttackRoles.in_possession(team, ctx):
		AttackRoles.assign(self, ctx, human_player)
		plays.look(team, ctx, human_player)
		return
	AttackRoles.clear(team)
	if zone.on:
		_assign_zones(ctx, human_player)
		return
	var ball_pos := ctx.ball.position
	var closest := team.closest_outfield_to(ball_pos)
	# A sheet's last man presses only near our goal: the next nearest goes instead.
	if anchor != null and closest == anchor and not sheet.anchor_may_press(team, ctx):
		closest = team.closest_outfield_to(ball_pos, anchor)
	if closest != null and closest != human_player:
		chaser = closest
	cover = _pick_cover(ctx, human_player, closest)
	if anchor != null and anchor != chaser:
		cover = anchor
		if plays.press_left > 0.0:
			presser2 = _second_presser(ctx, human_player)
	if sheet != null and AttackRoles.in_possession(team.opponent, ctx):
		far_guard = sheet.far_guard(team, ctx, human_player, [chaser, anchor, presser2])
	_assign_marks(ctx, human_player, before)


## One man at the ball, the others in their zones (ZoneDefence).
func _assign_zones(ctx: MatchContext, human_player: Player) -> void:
	zone.assign(ctx, human_player, anchor, sheet != null and sheet.anchor_may_press(team, ctx))
	chaser = zone.presser if zone.presser != human_player else null
	cover = zone.player_of(ZoneDefence.Job.COVER)
	far_guard = zone.player_of(ZoneDefence.Job.FAR)


## While the other side has the ball (or its pass is on the way) and the ball is far enough from
## our goal (cover_min_goal_distance): the outfield player nearest the cover point behind the ball
## (not the one pressing, never the human's player). A loose ball gets no cover: one player goes.
func _pick_cover(ctx: MatchContext, human_player: Player, presser: Player) -> Player:
	if not AttackRoles.in_possession(team.opponent, ctx):
		return null
	var ball_pos := ctx.ball.position
	var to_goal := Vector2(ball_pos.x - team.own_goal_x(ctx.court), ball_pos.z)
	if to_goal.length() < Steering.num("cover_min_goal_distance", 12.0):
		return null
	var spot := SupportAI.cover_point(team, ctx)
	var best: Player = null
	var best_d := INF
	for p in team.outfield():
		if p == presser or p == human_player:
			continue
		var d := p.flat_distance_to(spot)
		if d < best_d:
			best_d = d
			best = p
	return best


## Press back with a sheet: the outfield player nearest the ball after the chaser, never the last man.
func _second_presser(ctx: MatchContext, human_player: Player) -> Player:
	var best: Player = null
	var best_d := INF
	for p in team.outfield():
		if p == chaser or p == anchor or p == human_player:
			continue
		var d := p.flat_distance_to(ctx.ball.position)
		if d < best_d:
			best_d = d
			best = p
	return best


## Marking: of the free opponents in our part of the court (mark_zone_frac), the most advanced
## ones (as many as we have markers: outfield players not chasing or covering) are marked; the
## closest marker-opponent pair is matched first, again and again, so markers do not cross. `before`: the
## man each one had, whom he keeps unless another is clearly nearer (mark_keep_bonus).
func _assign_marks(ctx: MatchContext, human_player: Player, before: Dictionary) -> void:
	var court := ctx.court
	var up_to := Steering.num("mark_zone_frac", 0.62) if plays.press_left <= 0.0 else 1.0
	var free_opponents: Array[Player] = []
	for opp in team.opponent.outfield():
		if opp != ctx.possession.holder and team.to_frac(opp.position.x, court) < up_to:
			free_opponents.append(opp)
	free_opponents.sort_custom(func(a: Player, b: Player) -> bool:
		if plays.press_left > 0.0:
			return a.flat_distance_to(ctx.ball.position) < b.flat_distance_to(ctx.ball.position)
		return team.to_frac(a.position.x, court) < team.to_frac(b.position.x, court))
	var markers: Array[Player] = []
	for p in team.outfield():
		if p != chaser and p != cover and p != human_player and p != presser2 and p != far_guard:
			markers.append(p)
	if free_opponents.size() > markers.size():
		for opp in free_opponents.slice(markers.size()):
			if cover != null and (cover_man == null or cover.flat_distance_to(opp.position) < cover.flat_distance_to(cover_man.position)):
				cover_man = opp
		free_opponents.resize(markers.size())
	while not markers.is_empty() and not free_opponents.is_empty():
		var best_i := 0
		var best_j := 0
		var best_d := INF
		for i in range(markers.size()):
			for j in range(free_opponents.size()):
				var d := markers[i].flat_distance_to(free_opponents[j].position)
				if before.get(markers[i]) == free_opponents[j]:
					d -= Steering.num("mark_keep_bonus", 2.0)
				if d < best_d:
					best_d = d
					best_i = i
					best_j = j
		markers[best_i].ai.mark = free_opponents[best_j]
		markers.remove_at(best_i)
		free_opponents.remove_at(best_j)
