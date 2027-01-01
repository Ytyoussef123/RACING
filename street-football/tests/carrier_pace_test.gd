extends "res://tests/team_ai_test.gd"
## Headless checks of the pace of the computer's man with the ball (CarrierPace), run by CI:
##   godot --headless --path street-football res://tests/carrier_pace_test.tscn
## Prints "TEST PASS" / "TEST FAIL" lines, then "CARRIER PACE TESTS DONE: N failure(s)".

var _man: Player


func _ready() -> void:
	_build()
	for team in _ctx.teams:
		team.keeper.is_keeper = true
	_man = _away.players[2]
	_test_walks()
	_test_just_given()
	_test_heels()
	_test_goal()
	_test_break()
	_test_speed()
	print("CARRIER PACE TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## The computer's man has the ball at `x`, three opponents far in front of him.
func _setup(x: float = 8.0) -> void:
	var s := _away.attack_sign
	_place([[-17, 0], [x + s * 8.0, -6], [x + s * 9.0, 0], [x + s * 8.0, 6], [-15, 10]], [[17, 0], [14, 9], [x, 0], [14, -9], [15, -10]], _man)
	_man.reset_to(Vector3(x, 0.0, 0.0), Vector3.RIGHT * s)
	_man.ai.reset()
	_man.handling.time_on_ball = 0.0


## The share of `seconds` he walks with it.
func _share(seconds: float, space: float = 8.0) -> float:
	var calm := 0
	var all := int(seconds / DT)
	for i in range(all):
		_man.handling.time_on_ball += DT
		var intent := PlayerIntent.new()
		intent.move = Vector3.RIGHT * _away.attack_sign
		intent.sprint = true
		CarrierPace.apply(_man, intent, space, DT, _ctx)
		calm += 1 if intent.calm else 0
		if intent.calm and intent.sprint:
			return -1.0
	return float(calm) / all


func _test_walks() -> void:
	_setup()
	var part := _share(120.0)
	_check("pace: with time he walks with it a part of the time, and runs the rest", part > 0.08 and part < 0.6, "%.2f" % part)


func _test_just_given() -> void:
	var walks := 0
	for i in range(20):
		_setup()
		walks += 1 if _share(0.15) > 0.99 else 0
	_check("pace: just given the ball, his first step is calm", walks == 20, str(walks))


func _test_heels() -> void:
	_setup()
	var behind := _home.players[1]
	behind.reset_to(_man.position - Vector3.RIGHT * _away.attack_sign * 1.5, Vector3.RIGHT * _away.attack_sign)
	behind.motion.velocity = Vector3.RIGHT * _away.attack_sign * 4.0
	_check("pace: a man on his heels: he runs", _share(3.0) == 0.0)


func _test_goal() -> void:
	_setup(_away.target_goal_x(_ctx.court) - _away.attack_sign * 10.0)
	_check("pace: near the goal he does not walk", _share(3.0) == 0.0)


func _test_break() -> void:
	_setup()
	for i in [1, 2, 3, 4]:
		_home.players[i].reset_to(_man.position - Vector3.RIGHT * _away.attack_sign * (5.0 + i), Vector3.RIGHT)
	_check("pace: the way is free: he runs", _share(3.0, 20.0) == 0.0)


## The calm pace is a walk a little quicker than walking; the speed of his run is as before.
func _test_speed() -> void:
	_check("pace: calm is slower than 3 m/s, his run is not", _man.motion.calm_speed() < 3.0 and _man.motion.top_speed(false, true) > 3.2, "%.1f, %.1f" % [_man.motion.calm_speed(), _man.motion.top_speed(false, true)])
