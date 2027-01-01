extends "res://tests/balance_lab.gd"
## The goal shown again after its celebration (GoalReplay), in a real match:
##  - what is shown again is what was drawn: every man where he was, the same joints, the ball;
##  - at the speed it was played, from before the pass or the shot until the ball is in the net, and the ball is in the picture;
##  - nobody jumps from one picture of it to the next more than when it was played;
##  - the match waits meanwhile, the pause menu too stops it; then the kick-off, with everybody as after any goal;
##  - a tap goes straight to the kick-off, during the celebration and during the replay; nothing for a goal just after a kick-off.
##   godot --headless --fixed-fps 60 --path . res://tests/replay_test.tscn
## Its match must have a goal soon that is not an own goal: when it has none any more, look for another one: -- seeds=5
## Prints one line per check and a last line "REPLAY TESTS DONE: N failure(s)".

const SEED := 12
const JOINTS: Array[String] = ["Hips", "Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot", "LeftLeg", "RightLeg"]

var _failures := 0
var _replay: GoalReplay = null
## The moment (ms of play) -> the joints of everybody and the ball, as they were drawn then.
var _live := {}
var _again := {}
var _before: PackedVector3Array = []
## The furthest a joint went in one picture: when it was played, when it was shown again.
var _step_live := 0.0
var _step_again := 0.0
## Goals seen, pictures of this replay, and the stage of the test: 0 a whole replay, 1 a tap in the replay, 2 a tap in the celebration.
var _round := 0
var _pictures := 0
var _out_of_picture := 0
var _goal_frame := -1
var _frame := 0
## The picture when the ball was sent into the goal.
var _sent := 0
var _clock_then := ""
var _paused := false


func _ready() -> void:
	if not Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("seeds=")):
		_seeds = [SEED]
	MatchSetup.test_replay = true
	process_priority = 200
	super()


func _start_next() -> void:
	super()
	FrameRate.stop_watching()
	if _match == null or _over:
		return
	_replay = _match._replay
	# As on the phone: the buttons are there, and hidden while a goal is celebrated.
	_match._touch.visible = true


func _process(_delta: float) -> void:
	if _match == null or _over or _replay == null:
		return
	_frame += 1
	if _round > 2:
		return
	var party: GoalCelebration = _match._celebration
	if _replay.playing:
		_look_again()
	elif party != null or _match.flow.state == MatchFlow.State.PLAYING and _goal_frame < 0:
		_look_live()
	if _goal_frame < 0 and party != null:
		_goal_frame = _frame
		if _round == 0:
			_check("the match of the test: a goal before the tape is full of other things", _frame > 60, "seed %d, picture %d" % [_seeds[0], _frame])
	if _goal_frame > 0 and _round == 2 and _frame == _goal_frame + 90:
		_tap()
	if _goal_frame > 0 and not _replay.playing and party == null and _match.flow.state == MatchFlow.State.PLAYING:
		_kicked_off()
	# The ball was stopped on its way into the goal: it is sent again.
	if _round > 0 and _goal_frame < 0 and _match.flow.state == MatchFlow.State.PLAYING and _frame > _sent + 60 * 10:
		_score()
	if _frame > 60 * 150:
		_check("the three goals of the test came in time", false, "round %d" % _round)
		_finish()


func _look_live() -> void:
	var seen := _joints()
	_step_live = maxf(_step_live, _furthest(_before, seen))
	_before = seen
	# The body of a man nobody sees is worked out at one picture of three: between two of them there is nothing to compare.
	var fresh: Array = _match.ctx.all_players.map(func(p: Player) -> bool: return p.look_is_new())
	_live[roundi(_replay.now() * 1000.0)] = [seen, fresh]


func _look_again() -> void:
	_pictures += 1
	var seen := _joints()
	if _pictures == 1:
		_clock_then = _match.flow.clock_text()
	else:
		_step_again = maxf(_step_again, _furthest(_before, seen))
	_before = seen
	_again[roundi(_replay._clock * 1000.0)] = seen
	var camera := get_viewport().get_camera_3d()
	var ball: Vector3 = _match._ball.position
	if not camera.is_position_in_frustum(ball):
		_out_of_picture += 1
	if _pictures == 30:
		_check("round %d: the replay has its own camera, inside the court" % _round, camera == _replay._camera and absf(camera.position.x) < _match.ctx.court.half_length \
			and absf(camera.position.z) < _match.ctx.court.half_width, str(camera.position))
		_check("round %d: no buttons, REPLAY at the top, the words to skip" % _round, not _match._touch.visible and _replay._badge.visible and _match._show._tap.visible, "")
	if _pictures == 40 and _round == 0:
		_pause()
	if _pictures == 60 and _round == 1:
		_tap()


## The pause menu during the replay: nothing goes on behind it.
func _pause() -> void:
	var then := _replay._clock
	get_tree().paused = true
	for i in range(10):
		await get_tree().process_frame
	_paused = _replay._clock == then
	get_tree().paused = false


func _kicked_off() -> void:
	var name := "round %d" % _round
	var party_only := _round == 2
	if party_only:
		_check("a tap in the celebration goes straight to the kick-off, without the replay", _pictures == 0 and _frame - _goal_frame < 95, "%d pictures" % _pictures)
	else:
		_same(name)
		var long := _replay_long()
		_check(name + ": shown at the speed it was played", _round == 1 or absf(_pictures / 60.0 - long) < 0.05, "%.2f s for %.2f s of play" % [_pictures / 60.0, long])
		_check(name + ": the match waited", _clock_then == _match.flow.clock_text(), "%s, %s" % [_clock_then, _match.flow.clock_text()])
	if _round == 0:
		_check("the pause menu stops it", _paused, "")
		_check("long enough to see how the goal was made, not longer than 7 s", _pictures > 60 * 3 and _pictures < 60 * 7, "%.1f s" % (_pictures / 60.0))
		_check("the ball is in the picture", _out_of_picture <= _pictures / 20, "%d pictures of %d without it" % [_out_of_picture, _pictures])
		_check("nobody jumps more than when it was played", _step_again < _step_live * 1.15 + 0.02, "%.0f cm in a picture, %.0f then" % [_step_again * 100.0, _step_live * 100.0])
	if _round == 1:
		_check("a tap in the replay goes straight to the kick-off", _pictures <= 62, "%d pictures" % _pictures)
	var ctx: MatchContext = _match.ctx
	_check(name + ": the camera of the match is back", get_viewport().get_camera_3d() == _match._camera and _match._camera.party == null, "")
	_check(name + ": the buttons are back, REPLAY is gone", _match._touch.visible and not _replay._badge.visible, "")
	_check(name + ": everybody plays again", ctx.all_players.all(func(p: Player) -> bool: return p.is_processing()) and _match._ball.is_processing(), "")
	_check(name + ": the ball is in the middle", ctx.ball.position.length() < 1.5, str(ctx.ball.position))
	var upright := 0
	for p in ctx.all_players:
		if not p.look_is_new():
			upright += 1
			continue
		var s := p.body_shown()._skeleton
		var head := (s.global_transform * s.get_bone_global_pose(int(p.body_shown()._bones["Head"]))).origin
		# A keeper who is ready crouches: his head is at two thirds of his height. On the ground or on his knees it is lower.
		upright += 1 if head.y > p.height * (0.6 if p.is_keeper else 0.7) and Vector2(head.x - p.position.x, head.z - p.position.z).length() < 0.7 else 0
	_check(name + ": nobody keeps a pose of the replay", upright == ctx.all_players.size(), "%d of %d stand" % [upright, ctx.all_players.size()])
	_round += 1
	_goal_frame = -1
	_pictures = 0
	_live.clear()
	_again.clear()
	_before.clear()
	if _round > 2:
		_soon_after_a_kick_off()
		_finish()
		return
	_score.call_deferred()


## The next goals are not waited for: the ball is sent into the goal by the man of the person's side who is nearest to it.
func _score() -> void:
	_sent = _frame
	for i in range(100):
		await get_tree().physics_frame
	var ctx: MatchContext = _match.ctx
	var team: Team = ctx.teams[0]
	var p := team.closest_outfield_to(ctx.ball.position)
	ctx.possession.release(ctx.ball)
	ctx.possession.last_kicker = p
	ctx.possession.last_touch_team = 0
	ctx.ball.place(Vector3(team.target_goal_x(ctx.court) - team.attack_sign * 6.0, 0.3, 0.6))
	ctx.ball.kick(Vector3(team.attack_sign * 22.0, 0.0, -0.8), 0.0)


## A goal when nothing is on the tape yet: straight to the kick-off after the celebration.
func _soon_after_a_kick_off() -> void:
	_replay.cut()
	_replay.goal(_match.ctx.teams[0].players[1])
	_check("a goal just after a kick-off is not shown again", not _replay._choose_part(), "")
	_replay.cut()


## What was shown again beside what was drawn at the same moment of play.
func _same(name: String) -> void:
	var worst := 0.0
	var worst_ball := 0.0
	var both := 0
	for moment: int in _again:
		for near: int in [moment, moment - 1, moment + 1]:
			if _live.has(near):
				both += 1
				var then: PackedVector3Array = _live[near][0]
				var now: PackedVector3Array = _again[moment]
				for i in range(now.size() - 1):
					if _live[near][1][i / JOINTS.size()]:
						worst = maxf(worst, then[i].distance_to(now[i]))
				worst_ball = maxf(worst_ball, then[-1].distance_to(now[-1]))
				break
	_check(name + ": the same bodies as when it was played", both > _again.size() * 0.8 and worst < 0.03, "%.1f cm at the most, %d pictures of %d" % [worst * 100.0, both, _again.size()])
	_check(name + ": the ball where it was", worst_ball < 0.03, "%.1f cm at the most" % (worst_ball * 100.0))


func _replay_long() -> float:
	return _replay._to - _replay._from


## Where these joints of everybody are drawn (world), and the ball last.
func _joints() -> PackedVector3Array:
	var all: PackedVector3Array = []
	for p: Player in _match.ctx.all_players:
		var body := p.body_shown()
		for joint in JOINTS:
			all.append((body._skeleton.global_transform * body._skeleton.get_bone_global_pose(int(body._bones[joint]))).origin)
	all.append(_match._ball.position)
	return all


static func _furthest(from: PackedVector3Array, to: PackedVector3Array) -> float:
	var most := 0.0
	if from.size() == to.size():
		for i in range(to.size() - 1):
			most = maxf(most, from[i].distance_to(to[i]))
	return most


func _tap() -> void:
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.pressed = down
		event.position = Vector2(500, 300)
		_match._show._tap._input(event)


func _finish() -> void:
	_round = 3
	print("REPLAY TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(what: String, ok: bool, seen: String) -> void:
	if not ok:
		_failures += 1
	print("TEST %s: %s (%s)" % ["PASS" if ok else "FAIL", what, seen])
