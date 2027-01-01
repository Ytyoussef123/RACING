extends "res://tests/team_ai_test.gd"
## Headless checks of MATCH-UP (MatchUpAssist), run by CI:
##   godot --headless --path street-football res://tests/match_up_test.tscn
## Prints "TEST PASS" / "TEST FAIL" lines, then "MATCH UP TESTS DONE: N failure(s)".

var _me: Player
var _man: Player


func _ready() -> void:
	_build()
	for team in _ctx.teams:
		team.keeper.is_keeper = true
	_me = _home.players[2]
	_man = _away.players[2]
	_test_waits()
	_test_he_comes()
	_test_turns()
	_test_again()
	_test_buttons()
	print("MATCH UP TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## The man with the ball stands at the middle; the person's player is `away` meters from him, nearer our goal, `aside` to the side.
func _setup(away: float, aside: float = 0.0) -> void:
	_place([[-17, 0], [-14, -9], [-away, aside], [-14, 9], [-15, 10]], [[17, 0], [14, 9], [0, 0], [14, -9], [15, -10]], _man)
	_man.reset_to(Vector3.ZERO, Vector3.LEFT)
	_me.reset_to(Vector3(-away, 0.0, aside), Vector3.RIGHT)
	_me.ai.reset()


## MATCH-UP held for `seconds`, the other one goes `way` (ZERO: he stands). The distance between the two and whether he is goal side, at each step.
func _hold(seconds: float, way: Vector3 = Vector3.ZERO, sprint: bool = false) -> Dictionary:
	var out := {"gap": [], "speed": [], "side": true, "faces": true}
	for i in range(int(seconds / DT)):
		for p in _ctx.all_players:
			p.intent = PlayerIntent.new()
		_man.intent.move = way
		_man.intent.sprint = sprint
		var held := PlayerIntent.new()
		held.match_up_held = true
		_me.intent = MatchUpAssist.apply(_me, held, _ctx, DT)
		for p in _ctx.all_players:
			p.move(DT, _ctx.court, _ctx.possession.holder == p)
		_ctx.ball.position = _man.position + _man.motion.facing * 0.5 + Vector3.UP * 0.11
		_ctx.ball.velocity = _man.motion.velocity
		out["gap"].append(_me.flat_distance_to(_man.position))
		out["speed"].append(Steering.flat(_me.motion.velocity).length())
		out["side"] = out["side"] and _me.position.x < _man.position.x + 0.3
	return out


func _test_waits() -> void:
	for away: float in [7.0, 4.5]:
		_setup(away)
		var r := _hold(4.5)
		var gap: Array = r["gap"]
		var there := 0
		while there < gap.size() and gap[there] > 3.3:
			there += 1
		var stands := gap.slice(there, there + int(0.5 / DT))
		_check("match-up from %.1f m: he stops about 3 m away and watches" % away, stands.min() > 2.6, "%.2f m" % stands.min())
		_check("match-up from %.1f m: then he comes to 1.5 m, not into him" % away, absf(gap[-1] - 1.5) < 0.3 and gap.min() > 1.2, "%.2f m, %.2f at the nearest" % [gap[-1], gap.min()])
		_check("match-up from %.1f m: he stands there" % away, r["speed"][-1] < 0.3, "%.2f m/s" % r["speed"][-1])


func _test_he_comes() -> void:
	_setup(5.0)
	var r := _hold(2.0, Vector3.LEFT)
	_check("match-up: a man who runs at him does not run into him", r["gap"].min() > 1.2, "%.2f m" % r["gap"].min())
	_check("match-up: he stays between him and our goal", r["side"])
	_setup(5.0)
	r = _hold(1.8, Vector3.LEFT, true)
	_check("match-up: nor one who sprints at him", r["gap"].min() > 0.75, "%.2f m" % r["gap"].min())


func _test_turns() -> void:
	_setup(3.2)
	_hold(2.5)
	var r := _hold(1.2, Vector3.BACK * 0.6)
	_check("match-up: he goes aside with him", r["gap"].max() < 2.3 and r["gap"].min() > 1.0, "%.2f to %.2f m" % [r["gap"].min(), r["gap"].max()])


func _test_again() -> void:
	_setup(3.2)
	_hold(2.5)
	var near := _me.flat_distance_to(_man.position)
	var up := PlayerIntent.new()
	var human := HumanControl.new(_home)
	HumanAssists.apply(_me, up, false, DT, _ctx, human)
	_check("match-up: the button up, he waits again the next time", near < 1.8 and _me.ai.match_up_stood == 0.0)


func _test_buttons() -> void:
	_setup(3.0)
	var held := PlayerIntent.new()
	held.match_up_held = true
	held.tackle_pressed = true
	var out := MatchUpAssist.apply(_me, held, _ctx, DT)
	_check("match-up: TACKLE still tackles", out.tackle_pressed)
	_check("match-up: he faces the ball", out.face.length() > 0.1)
