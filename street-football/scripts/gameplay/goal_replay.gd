class_name GoalReplay
extends Node
## A goal is shown again after its celebration, at the speed it was played (look only): GoalTape has kept the last seconds,
## ReplayCamera sees them from low down near the goal. Meanwhile the match stands still (Match); a tap goes to the kick-off, as
## during the celebration (SkipTap). Added by Match. Numbers: data/config/replay.json.

## The goal is on the screen again: nothing else moves.
var playing: bool = false

var _ctx: MatchContext
var _flow: MatchFlow
var _ball: Ball
var _tape: GoalTape
## The camera of the match, and the one of the replay.
var _usual: Camera3D
var _camera := ReplayCamera.new()
var _badge := ReplayBadge.new()
var _dark := ColorRect.new()
## Steps of play since the match began: the clock of the tape. It stands still in the pause menu.
var _steps: int = 0
## [when, kind, strength, by the side of] of what was heard and kicked.
var _heard: Array[Array] = []
var _next_heard: int = 0
var _scorer: Player = null
var _goal_at: float = -1.0
var _from: float = 0.0
var _to: float = 0.0
var _clock: float = 0.0
## The goal is on the tape, and the camera looks for its place while they celebrate.
var _planned: bool = false
## The celebration ends: it goes dark.
var _leaves: bool = false
## How dark the picture is (0..1).
var _shade: float = 0.0


static func wanted() -> bool:
	return _n("on", 1.0) > 0.0 and (not MatchSetup.test_mode or MatchSetup.test_replay)


## `screen`: the match overlay (Hud).
func _init(ctx: MatchContext, flow: MatchFlow, ball: Ball, usual: Camera3D, screen: Control) -> void:
	_ctx = ctx
	_flow = flow
	_ball = ball
	_usual = usual
	_tape = GoalTape.new(ctx.all_players, ball, _n("tape_seconds", 7.0))
	# After every body and the ball: they are written as they are drawn.
	process_priority = 90
	add_child(_camera)
	_dark.color = Color(UiTheme.color("hud_dark"), 0.0)
	_dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.hide()
	screen.add_sibling(_dark)
	_dark.get_parent().move_child(_dark, screen.get_index())
	screen.add_child(_badge)


## After the match (its parent) has made its step.
func _physics_process(_delta: float) -> void:
	if not playing:
		_steps += 1


## Something was kicked or heard in this step (Match._play_events).
func hears(kind: String, strength: float) -> void:
	if playing:
		return
	var kicker := _ctx.possession.last_kicker
	_heard.append([_this_step(), kind, strength, kicker.team.index if kicker != null else -1])
	while _heard.size() > 200:
		_heard.pop_front()


## They have been put in new places: what was before is not shown any more.
func cut() -> void:
	_tape.cut()
	_heard.clear()
	_goal_at = -1.0
	_planned = false
	_leaves = false


func goal(scorer: Player) -> void:
	_scorer = scorer
	_goal_at = _this_step()


## The moment of the step the match is in now.
func _this_step() -> float:
	return float(_steps) / Engine.physics_ticks_per_second


## The moment this picture shows, in seconds of play.
func now() -> float:
	return (_steps - 1.0 + Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second


## They let go of each other after the celebration: the replay comes, if there is something to show.
func comes() -> void:
	if not _leaves and _planned:
		while not _camera.judge():
			pass
		_leaves = true


func over() -> bool:
	return playing and _clock >= _to


## The kick-off comes: back to the match.
func end() -> void:
	if playing:
		playing = false
		process_priority = 90
		_usual.make_current()
		_badge.hide()
		_rest(false)
		# Cut short by a tap, the match is there at once.
		_shade = 1.0 if _clock >= _to else 0.0
	cut()


func _process(delta: float) -> void:
	var speed := delta / maxf(0.01, _n("fade_seconds", 0.2))
	if playing:
		_play(delta, speed)
	else:
		_shade = move_toward(_shade, 1.0 if _leaves else 0.0, speed)
		if _flow.state == MatchFlow.State.PLAYING or _goal_at >= 0.0 and now() < _goal_at + _n("after_seconds", 1.1):
			_tape.write(now())
		elif _planned:
			_camera.judge()
		elif _goal_at >= 0.0:
			_planned = _choose_part()
			if not _planned:
				_goal_at = -1.0
		if _leaves and _shade >= 1.0:
			_start()
	_dark.visible = _shade > 0.0
	_dark.color.a = _shade


func _play(delta: float, speed: float) -> void:
	_clock = minf(_clock + delta, _to)
	_shade = move_toward(_shade, 1.0 if _clock > _to - _n("fade_seconds", 0.2) else 0.0, speed)
	_tape.show(_clock, delta)
	_camera.follow(_clock)
	while _next_heard < _heard.size() and float(_heard[_next_heard][0]) <= _clock:
		Sfx.play_event(_heard[_next_heard][1], float(_heard[_next_heard][2]) * _n("sound_strength", 1.0))
		_next_heard += 1


func _start() -> void:
	_leaves = false
	playing = true
	# Before everything that looks at the men, the ball or the camera.
	process_priority = -10
	_rest(true)
	_tape.rewind()
	_clock = _from
	_next_heard = 0
	while _next_heard < _heard.size() and float(_heard[_next_heard][0]) < _from:
		_next_heard += 1
	_camera.near = _usual.near
	_camera.far = _usual.far
	_camera.make_current()
	_badge.show()
	_play(0.0, 0.0)


## The men and the ball do nothing by themselves while they are shown again.
func _rest(on: bool) -> void:
	for p in _ctx.all_players:
		p.set_process(not on)
	_ball.set_process(not on)


## From where to where it is shown: from the pass that made the goal, if it was not too long ago. False: nothing worth it.
func _choose_part() -> bool:
	if not _tape.whole():
		return false
	var side := _scorer.team.index
	_from = _goal_at - _n("usual_seconds", 3.6)
	var shot := _goal_at
	for i in range(_heard.size() - 1, -1, -1):
		var at := float(_heard[i][0])
		if not _heard[i][1] in ["pass", "shot"] or int(_heard[i][3]) != side:
			continue
		if shot == _goal_at:
			shot = at
		elif _goal_at - at > _n("most_seconds", 4.6):
			break
		elif _heard[i][1] == "pass":
			_from = at - _n("lead_seconds", 0.5)
			break
	_from = maxf(minf(_from, _goal_at - _n("least_seconds", 3.2)), _tape.begins())
	_to = minf(_goal_at + _n("after_seconds", 1.1), _tape.ends())
	if _to - _from < _n("shortest_seconds", 1.6):
		return false
	_camera.plan(_tape, _ctx.court, _scorer, _scorer.team.attack_sign, _from, _to, shot, _goal_at)
	return true


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("replay", key, fallback))
