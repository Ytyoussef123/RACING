extends Node
## Headless checks of SHOOT and CLEAR (HumanControl.clears, HumanInput, TouchControls, BallHandling), run by CI:
##   godot --headless --path street-football res://tests/own_half_buttons_test.tscn
## User, 2026-12-29: in his own half the button sends the ball away; past the halfway line the buttons of the attack
## come back by themselves. Prints "TEST PASS" / "TEST FAIL" lines, then "OWN HALF BUTTONS TESTS DONE: N failure(s)".

const DT := 1.0 / 60.0
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")

var _failures := 0
var _ctx: MatchContext
var _human: HumanControl
var _me: Player
var _mate: Player
var _foe: Player


func _ready() -> void:
	_setup()
	_test_which_button()
	_test_line()
	_test_labels()
	_test_press()
	_test_loose_ball(0.0, "clear: a loose ball in our half is sent away as he gets to it")
	_test_loose_ball(1.0, "the same with the stick held back to our goal")
	_test_opponent_first()
	print("OWN HALF BUTTONS TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", test_name)
	else:
		_failures += 1
		print("TEST FAIL ", test_name, " ", detail)


func _setup() -> void:
	var team := Team.new()
	team.index = 0
	team.attack_sign = 1.0
	team.tuning = AiTuning.for_difficulty("normal")
	var other := Team.new()
	other.index = 1
	other.attack_sign = -1.0
	other.tuning = team.tuning
	team.opponent = other
	other.opponent = team
	_me = _spawn(team)
	_mate = _spawn(team)
	_foe = _spawn(other)
	_ctx = MatchContext.new()
	_ctx.court = CourtData.load_court("cage_concrete")
	_ctx.rng.seed = 5
	_ctx.ball = BallPhysics.new()
	_ctx.add_team(team)
	_ctx.add_team(other)
	_human = HumanControl.new(team)
	_human.select(_me)


func _spawn(team: Team) -> Player:
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.team = team
	team.players.append(p)
	return p


## Everybody where the test wants him, nobody on the ball.
func _place(me: Vector3, ball: Vector3, foe: Vector3 = Vector3(18.0, 0.0, 8.0)) -> void:
	for p in _ctx.all_players:
		p.handling.reset()
		p.intent = PlayerIntent.new()
	_me.reset_to(me, Vector3.RIGHT)
	_mate.reset_to(Vector3(12.0, 0.0, -8.0), Vector3.RIGHT)
	_foe.reset_to(foe, Vector3.LEFT)
	_ctx.ball.place(ball + Vector3.UP * float(Config.get_value("ball", "radius", 0.11)))
	_ctx.possession.reset(_ctx.ball)


func _test_which_button() -> void:
	var half := -8.0
	_place(Vector3(half, 0.0, 0.0), Vector3(half + 0.5, 0.0, 0.0))
	_ctx.possession.take(_me, _ctx.ball)
	_check("our half, his ball: CLEAR", _human.clears(_ctx))
	_place(Vector3(8.0, 0.0, 0.0), Vector3(8.5, 0.0, 0.0))
	_ctx.possession.take(_me, _ctx.ball)
	_check("past the halfway line, his ball: SHOOT", not _human.clears(_ctx) and _human.is_attacking(_ctx))
	_place(Vector3(half, 0.0, 0.0), Vector3(half + 5.0, 0.0, 0.0))
	_check("our half, a ball nobody has: CLEAR", _human.clears(_ctx))
	_ctx.possession.take(_foe, _ctx.ball)
	_check("our half, an opponent has it: TACKLE", not _human.clears(_ctx))
	_place(Vector3(half, 0.0, 0.0), Vector3(half + 14.0, 0.0, 0.0))
	_ctx.possession.kicked(_foe, _foe, _ctx.ball, "pass")
	var far := _human.clears(_ctx)
	_ctx.ball.position.x = half + 5.0
	_check("an opponent's pass: CLEAR only when it comes near him", not far and _human.clears(_ctx), str(far))
	_place(Vector3(half, 0.0, 0.0), Vector3(12.0, 0.0, 0.0))
	_check("our half, a ball nobody has far in theirs: TACKLE", not _human.clears(_ctx))
	_place(Vector3(8.0, 0.0, 0.0), Vector3(10.0, 0.0, 0.0))
	_check("their half, a ball nobody has: TACKLE", not _human.clears(_ctx))


## Along the halfway line the button does not go back and forth.
func _test_line() -> void:
	_place(Vector3(-3.0, 0.0, 0.0), Vector3(-2.5, 0.0, 0.0))
	_ctx.possession.take(_me, _ctx.ball)
	_human.clears(_ctx)
	var changes := 0
	var was := true
	for i in range(240):
		_me.position.x = minf(-3.0 + i * 0.03, 0.0) + sin(i * 0.7) * 0.3
		var now := _human.clears(_ctx)
		changes += int(now != was)
		was = now
	_check("dancing on the halfway line: one change at most", changes <= 1, str(changes))


func _test_labels() -> void:
	var touch := TouchControls.new()
	touch.size = Vector2(1200.0, 540.0)
	add_child(touch)
	var seen := []
	for state: Array in [[false, true], [false, false], [true, true], [true, false]]:
		touch.set_defense_layout(state[0], state[1])
		seen.append(touch._buttons["shoot"].label_key + "+" + touch._buttons["pass"].label_key)
	_check("labels: CLEAR and PASS, SHOOT and PASS, CLEAR and SWITCH, TACKLE and SWITCH",
		seen == ["BTN_CLEAR+BTN_PASS", "BTN_SHOOT+BTN_PASS", "BTN_CLEAR+BTN_SWITCH", "BTN_TACKLE+BTN_SWITCH"], str(seen))
	touch.queue_free()


## One press on the button: no slide for a ball nobody has in our half, the slide as before elsewhere.
func _test_press() -> void:
	var touch := TouchControls.new()
	touch.size = Vector2(1200.0, 540.0)
	add_child(touch)
	var input := HumanInput.new(touch)
	var button: ActionButton = touch._buttons["shoot"]
	button.press(0, button.center)
	var loose := input.read(false, true)
	var then := input.read(false, false)
	button.release()
	input.read(false, false)
	button.press(0, button.center)
	var foe := input.read(false, false)
	_check("the press is a clearance, no slide", loose.clear_held and not loose.tackle_pressed, "%s %s" % [loose.clear_held, loose.tackle_pressed])
	_check("held, it stays a clearance when an opponent takes the ball", then.clear_held and not then.tackle_pressed)
	_check("with an opponent on the ball it is still the slide", foe.tackle_pressed and not foe.clear_held)
	touch.queue_free()


## A tap on CLEAR, the ball rolls 5 m from him: he runs to it and it goes far, never toward our goal.
func _test_loose_ball(back: float, name_: String) -> void:
	_place(Vector3(-14.0, 0.0, 0.0), Vector3(-9.5, 0.0, 2.5))
	_ctx.ball.velocity = Vector3(-1.5, 0.0, 0.0)
	_me.set_selected(true)
	var kicked_at := -1.0
	var speed := Vector3.ZERO
	for i in range(150):
		var intent := PlayerIntent.new()
		intent.clear_held = i < 6
		intent.move = Vector3(-back, 0.0, 0.0)
		_step(intent)
		if _ctx.possession.last_kick_kind == "clear" and kicked_at < 0.0:
			kicked_at = i * DT
			speed = _ctx.ball.velocity
			break
	_check(name_, kicked_at > 0.0 and kicked_at < 1.7 and speed.x > 8.0 and speed.y > 3.0 and not _me.in_a_slide(),
		"after %.2f s, %s" % [kicked_at, speed])


## An opponent gets there first: the clearance is forgotten, he does not kick later by himself.
func _test_opponent_first() -> void:
	_place(Vector3(-14.0, 0.0, 0.0), Vector3(-4.0, 0.0, 0.0), Vector3(-3.4, 0.0, 0.0))
	_me.set_selected(true)
	for i in range(150):
		var intent := PlayerIntent.new()
		intent.clear_held = i < 6
		if i == 20:
			_ctx.possession.take(_foe, _ctx.ball)
		_step(intent)
	_check("an opponent takes it first: no kick later", not _me.handling.has_queued_kick() and _ctx.possession.last_kick_kind != "clear")


func _step(intent: PlayerIntent) -> void:

	_me.intent = HumanAssists.apply(_me, intent, _human.is_attacking(_ctx), DT, _ctx, _human)
	DribbleAssist.adjust(_me, _ctx)
	_me.reception.guide(_me, _ctx, DT)
	_me.move(DT, _ctx.court, _ctx.possession.holder == _me)
	_me.handling.update(DT, _me, _ctx)
	_ctx.ball.step(DT)
