class_name HumanControl
extends RefCounted
## Which player the human controls, and switching: on request (SWITCH when not having the ball,
## or Q), when a pass leaves for a teammate, when a teammate gets the ball, and automatically
## when defending.
## Numbers: data/config/match.json (auto_switch*, switch_cooldown).

var team: Team
var controlled: Player = null

var _switch_timer: float = 0.0
## The stick the thumb held for the player before a switch (ZERO: none). Until the thumb lets go or
## moves it, it still means what it meant for that player (see stick_carried).
var _carried: Vector3 = Vector3.ZERO
## His player is in our own half (see in_own_half).
var _own_half: bool = false


func _init(human_team: Team) -> void:
	team = human_team


func select(player: Player) -> void:
	if player == null or player == controlled:
		return
	if controlled != null:
		controlled.set_selected(false)
	controlled = player
	controlled.set_selected(true)
	_switch_timer = float(Config.get_value("match", "switch_cooldown", 0.8))


func update(delta: float, intent: PlayerIntent, ctx: MatchContext) -> void:
	var before := controlled
	_update(delta, intent, ctx)
	var stick := Steering.flat(intent.move)
	if controlled != before and before != null:
		_carried = stick if stick.length() > 0.3 else Vector3.ZERO
	elif _carried != Vector3.ZERO and (stick.length() < 0.2 or stick.normalized().dot(_carried.normalized()) \
			< cos(deg_to_rad(float(Config.get_value("match", "carried_stick_degrees", 30.0))))):
		_carried = Vector3.ZERO


## True while the stick still holds, unmoved, what the thumb was doing for the player before the
## last switch (the passer's run): it is not yet an order for the new player.
func stick_carried(intent: PlayerIntent) -> bool:
	return _carried != Vector3.ZERO and Steering.flat(intent.move).length() > 0.2


func _update(delta: float, intent: PlayerIntent, ctx: MatchContext) -> void:
	_switch_timer = maxf(0.0, _switch_timer - delta)
	var possession := ctx.possession
	var holder := possession.holder
	var ball_pos := ctx.ball.position
	# Our keeper too: with the ball he is ours to play (throw, kick, or with his feet).
	if holder != null and holder.team == team:
		select(holder)
		return
	var target := possession.pass_target
	if holder == null and target != null and target.team == team:
		select(target)
		return
	if intent.switch_pressed:
		select(team.closest_outfield_to(ball_pos, controlled))
		return
	var defending := holder == null or holder.team != team
	# On the ground he is no use: the nearest one takes over.
	if defending and controlled.is_down():
		select(team.closest_outfield_to(ball_pos))
		return
	if defending and _switch_timer <= 0.0 and bool(Config.get_value("match", "auto_switch", true)):
		var nearest := team.closest_outfield_to(ball_pos)
		var margin := float(Config.get_value("match", "auto_switch_margin", 2.5))
		if nearest != null and nearest != controlled \
				and controlled.flat_distance_to(ball_pos) - nearest.flat_distance_to(ball_pos) > margin:
			select(nearest)


## True when the human's side has the ball, or its own pass is travelling to a teammate: the
## buttons show the attack layout. Otherwise the defense layout: a loose ball is there to be won
## whoever touched it last (PRESS sends the player to it).
func is_attacking(ctx: MatchContext) -> bool:
	var holder := ctx.possession.holder
	if holder != null:
		return holder.team == team
	var target := ctx.possession.pass_target
	return target != null and target.team == team


## SHOOT is CLEAR: his player is in our own half, and our side has the ball or nobody has it (a ball that rolls or bounces
## in our half, an opponent's pass or cross that comes near him; not one far away in their half). TACKLE stays while an opponent has it. Past the halfway line the
## buttons of the attack come back by themselves (user, 2026-12-29).
func clears(ctx: MatchContext) -> bool:
	if not in_own_half(ctx.court):
		return false
	if is_attacking(ctx):
		return true
	if ctx.possession.holder != null:
		return false
	if controlled.flat_distance_to(ctx.ball.position) < float(Config.get_value("player", "clear_near", 8.0)):
		return true
	return ctx.possession.pass_target == null and team.to_frac(ctx.ball.position.x, ctx.court) < float(Config.get_value("player", "clear_zone_frac", 0.5))


## Our own half (clear_zone_frac of the court). Walking along the line the button does not flicker: once past it he has to
## come back clear_zone_back (share of the court) to be in our half again.
func in_own_half(court: CourtData) -> bool:
	var line := float(Config.get_value("player", "clear_zone_frac", 0.5))
	if not _own_half:
		line -= float(Config.get_value("player", "clear_zone_back", 0.02))
	_own_half = team.to_frac(controlled.position.x, court) < line
	return _own_half


## True while a pass is travelling to the human's player (receive assist runs him to the ball).
func is_receiving(ctx: MatchContext) -> bool:
	return controlled != null and ctx.possession.holder == null and ctx.possession.pass_target == controlled
