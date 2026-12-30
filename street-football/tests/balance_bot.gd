class_name BalanceBot
extends HumanInput
## A stand-in for a person on the touch controls, for the balance lab: it drives the human's player
## through the same intents as the buttons. It sees the pitch late (SEES_LATE), decides now and
## then (THINKS), aims roughly and does not check whether a pass is blocked.

const SEES_LATE := 0.25
const THINKS := 0.4
const AIM_ERROR := 18.0
const TAP := 0.1

var ctx: MatchContext
var human: HumanControl
var rng := RandomNumberGenerator.new()

var _time := 0.0
var _seen: Array[Dictionary] = []
var _think := 0.0
var _stick := Vector3.ZERO
var _sprint := false
var _press := true
## Button on its way: "", "pass", "through" or "shot", and the seconds it stays down.
var _button := ""
var _down := 0.0
var _tackle_wait := 0.0
var _had_ball := 0.0


func read(attacking: bool, _clearing: bool = false) -> PlayerIntent:
	var delta := 1.0 / 60.0
	_time += delta
	_remember()
	var intent := PlayerIntent.new()
	_think -= delta
	var me := human.controlled
	var mine := ctx.possession.holder == me
	_had_ball = _had_ball + delta if mine else 0.0
	if attacking:
		if _think <= 0.0:
			_think = THINKS * rng.randf_range(0.7, 1.3)
			_decide(me, mine)
		intent.move = _stick
		intent.sprint = _sprint
		# The stick alone: he goes calmly with the ball.
		intent.calm = not _sprint and intent.move.length() > 0.0
		_down -= delta
		if _down > 0.0:
			intent.pass_held = _button == "pass"
			intent.through_held = _button == "through"
			intent.shoot_held = _button == "shot"
		else:
			_button = ""
		return intent
	_button = ""
	_tackle_wait -= delta
	if _think <= 0.0:
		_think = THINKS
		_press = rng.randf() < 0.8
	intent.press_held = _press
	intent.match_up_held = not _press
	var carrier := ctx.possession.holder
	if carrier != null and _tackle_wait <= 0.0 and _spot(carrier).distance_to(me.position) < 1.5:
		_tackle_wait = 1.0
		# He slides less when the man hides the ball: that is a foul.
		intent.tackle_pressed = rng.randf() < (0.5 if TackleRules.way_in(me, carrier, ctx.ball) > 0.8 else 0.15)
		intent.tackle_slide = true
	return intent


func _decide(me: Player, mine: bool) -> void:
	var goal := Vector3(me.team.target_goal_x(ctx.court), 0.0, 0.0)
	var way := (goal - me.position).normalized()
	var near := INF
	for opp in me.team.opponent.outfield():
		var to := _spot(opp) - me.position
		if to.length() < near:
			near = to.length()
		if to.length() < 3.0 and way.dot(to.normalized()) > 0.3:
			var side := Vector3(-way.z, 0.0, way.x)
			way = (way - side * signf(side.dot(to)) * 0.6).normalized()
	_stick = way.rotated(Vector3.UP, deg_to_rad(rng.randfn(0.0, AIM_ERROR * 0.5)))
	_sprint = near > 3.0 or rng.randf() < 0.5
	if not mine or not _button.is_empty():
		return
	if me.flat_distance_to(goal) < 10.0:
		if rng.randf() < 0.6:
			_button = "shot"
			_down = rng.randf_range(0.2, 0.7)
		return
	if rng.randf() < (0.55 if near < 2.8 else 0.2):
		var mate := _pick_mate(me)
		if mate != null:
			_stick = Steering.flat(_spot(mate) - me.position).normalized().rotated(Vector3.UP, deg_to_rad(rng.randfn(0.0, AIM_ERROR)))
			_button = "through" if rng.randf() < 0.15 else "pass"
			_down = TAP
			_think = 0.3


## A teammate who looks free and is not behind; the way of the ball is not checked.
func _pick_mate(me: Player) -> Player:
	var best: Player = null
	var best_score := -INF
	for mate in me.team.outfield():
		if mate == me:
			continue
		var at := _spot(mate)
		var room := INF
		for opp in me.team.opponent.outfield():
			room = minf(room, _spot(opp).distance_to(at))
		var score := minf(room, 4.0) + (at.x - me.position.x) * me.team.attack_sign * 0.15 + rng.randf() * 2.0
		if score > best_score:
			best_score = score
			best = mate
	return best


func _remember() -> void:
	var now := {}
	for p in ctx.all_players:
		now[p] = p.position
	_seen.append(now)
	while _seen.size() > int(SEES_LATE * 60.0):
		_seen.pop_front()


## Where the bot sees a player: where he was SEES_LATE ago.
func _spot(p: Player) -> Vector3:
	return _seen[0].get(p, p.position)
