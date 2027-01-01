extends "res://tests/ball_skin_lab.gd"
## Headless check of the three speeds with the ball and of its touches, with his thumb on the real stick and SPRINT button:
## calm, sprint, the push after a second pull of the stick, turns at both speeds, then a match.
##  - each speed is its own, and the ball runs ahead and comes back to his foot at every one;
##  - only a foot makes it go faster or another way: between two touches the ground slows it;
##  - it is never drawn deep inside a body.
## Prints "THREE SPEEDS TESTS DONE: N failure(s)". Measured on the skins themselves: tools/motion_lab/ball_skin.py.

## In a whole match, so many of 100 touches may have no foot near: a ball that is being taken slows down with him. It goes from 0 to 35 of 100 with
## the match, before 2027 too.
const MATCH_SHARE := 0.25
const RUNS: Array[String] = ["calm", "sprint", "push", "turns_calm", "turns_sprint", "match", "match", "match"]
const MATCH_SECONDS := 60.0
## His speed (m/s) and the farthest the ball runs from his middle (m), at least and at most.
const SPEED := {"calm": [2.0, 2.7], "sprint": [5.2, 6.0], "push": [6.1, 6.8]}
const FARTHEST := {"calm": [0.62, 0.95], "sprint": [0.95, 1.3], "push": [1.35, 1.8]}
## A change of the ball's speed in one step (m/s) that somebody must have made, and how near a shoe is then (m from skin to skin).
const PLAYED := 0.35
const NEAR_FOOT := 0.07
## Deep in a body (m), and the share of the pictures with the ball near a man where it may be (a hand that lets go, a man who falls on it).
const DEEP := 0.03
const DEEP_MOST := 0.03
## How far the last step of a pass may take the ball from its own way (m, mean; 0.9.24: 0.14, stage 1: 0.16).
const EASED_MOST := 0.35

var _run := ""
var _failures := 0
var _speeds: Array[float] = []
var _aheads: Array[float] = []
var _was := Vector3.INF
var _kicks := 0
var _foot_was := 1.0
var _touched := 0
var _alone_touches := 0
var _worst := 0.0
var _wait_foot := false
## The ball rolling to the place of his foot in the last step of a pass (PassStep): who plays it, where and how fast it was when he
## began, for how long, where it is now, and how far from its own way each of them took it (m).
var _passer: Player = null
var _passed_from := Vector3.ZERO
var _rolled := Vector3.ZERO
var _pictures := 0
var _last := Vector3.ZERO
var _eased: Array[float] = []
var _near_men := 0
var _deep := 0


func _ready() -> void:
	Engine.max_fps = 0
	SaveGame.in_memory = true
	MatchSetup.test_mode = true
	MatchSetup.home_team_id = SaveGame.MY_CREW_ID
	_seeds = [4, 4, 4, 4, 4, 4, 1, 2]
	_seconds = MATCH_SECONDS
	var last := After.new()
	last.lab = self
	last.process_priority = 1000
	add_child(last)
	process_priority = -1000
	_next.call_deferred()


func _next() -> void:
	var next: String = RUNS[_index + 1] if _index + 1 < RUNS.size() else ""
	# The matches are counted together: one alone says little (5 to 35 touches of 100 with no foot, by the match).
	if next != "" and next == _run:
		_was = Vector3.INF
		_passer = null
		_wait_foot = false
		super()
		return
	if _run != "":
		_report()
	if next != "":
		_run = next
		_case = "" if _run == "match" else _run
		_seconds = MATCH_SECONDS
		_speeds.clear()
		_aheads.clear()
		_was = Vector3.INF
		_touched = 0
		_alone_touches = 0
		_worst = 0.0
		_near_men = 0
		_deep = 0
		_passer = null
		_eased.clear()
	super()


func done() -> void:
	if _match == null or _match.flow.state != MatchFlow.State.PLAYING:
		_was = Vector3.INF
		return
	var ctx: MatchContext = _match.ctx
	var ball: Vector3 = ((_match._ball as Node3D).get_node("Visual") as Node3D).global_position
	var round := ctx.ball.radius * float(Config.get_value("animation", "ball_visual_scale", 1.0))
	var holder: Player = ctx.possession.holder
	for p: Player in ctx.all_players:
		if p.flat_distance_to(ball) < 1.0 and p.shape() != null and ball.y < 2.2:
			_near_men += 1
			var deep := 0.0
			for part: Array in p.shape().leg(0) + p.shape().leg(1) + p.shape().trunk(true):
				deep = maxf(deep, BodyShape.out(part, ball, round).length())
			_deep += 1 if deep > DEEP else 0
	if _last_step(holder, ctx):
		# Not a touch: the ball comes to the foot that is on its way to it.
		_was = Vector3.INF
		_wait_foot = false
		return
	if holder == null or holder.ball_in_hands or not holder.handling.dribbling.active or holder.shape() == null:
		_was = Vector3.INF
		return
	var foot := 1.0
	# His, or the one of an opponent who plays it away from him.
	for p: Player in ctx.all_players:
		if p.shape() == null or p.flat_distance_to(ball) > 2.0:
			continue
		for part: Array in p.shape().leg(0) + p.shape().leg(1):
			foot = minf(foot, 1.0 - BodyShape.out(part, ball, 1.0).length() - round)
	var now := Steering.flat(ctx.ball.velocity)
	if _case != "" and holder.intent.move.length() > 0.5 and _thumb != null and _thumb.time > 1.6:
		_speeds.append(Steering.flat(holder.motion.velocity).length())
		_aheads.append(holder.flat_distance_to(ctx.ball.position))
	if _wait_foot:
		_note(minf(foot, _foot_was))
		_wait_foot = false
	if _was != Vector3.INF and _kicks == ctx.possession.kick_count and not ctx.ball.controlled and now.distance_to(_was) > PLAYED:
		# The picture shows the step before: the foot is there at this one or at the next.
		_foot_was = minf(foot, _foot_was)
		_wait_foot = true
	else:
		_foot_was = foot
	_was = now
	_kicks = ctx.possession.kick_count


## Whether he is in the last step of a pass now; once it is over, how far the ball was taken from its own way.
func _last_step(holder: Player, ctx: MatchContext) -> bool:
	var at := Steering.flat(ctx.ball.position)
	if holder != null and not holder.handling._swing._step.is_empty() and holder.handling._swing._left > 0.0:
		if _passer != holder:
			_passer = holder
			_passed_from = at
			_rolled = Steering.flat(ctx.ball.velocity)
			_pictures = 0
		_last = _passed_from + _rolled * (_pictures / 60.0)
		_pictures += 1
		_last -= at
		return true
	if _passer != null:
		_eased.append(_last.length())
		_passer = null
	return false


func _note(foot: float) -> void:
	_touched += 1
	_alone_touches += 1 if foot > NEAR_FOOT else 0
	_worst = maxf(_worst, foot)


func _report() -> void:
	var share := float(_deep) / maxf(1.0, _near_men)
	print("THREE SPEEDS %s: %d touches, %d with no foot (%.0f cm at worst), the ball in a body in %.1f of 100 pictures" % [_run, _touched, _alone_touches, _worst * 100.0, share * 100.0])
	_check(_run + ": a foot plays it each time", _touched >= 4 and _alone_touches <= int(_touched * (MATCH_SHARE if _run == "match" else 0.1)))
	_check(_run + ": it does not go into a body", share <= DEEP_MOST)
	if not _eased.is_empty():
		var mean: float = _eased.reduce(func(sum: float, far: float) -> float: return sum + far, 0.0) / _eased.size()
		print("THREE SPEEDS %s: %d passes with a last step, the ball %.0f cm from its own way at the foot (mean)" % [_run, _eased.size(), mean * 100.0])
		_check(_run + ": before a pass the ball comes to his foot by a little only", mean < EASED_MOST)
	if not SPEED.has(_run):
		return
	_speeds.sort()
	_aheads.sort()
	var speed := _speeds[_speeds.size() / 2]
	var far := _aheads[-1]
	print("THREE SPEEDS %s: %.2f m/s, the ball %.2f to %.2f m from his middle" % [_run, speed, _aheads[0], far])
	_check(_run + ": its own speed", speed >= SPEED[_run][0] and speed <= SPEED[_run][1])
	_check(_run + ": the ball runs ahead", far >= FARTHEST[_run][0] and far <= FARTHEST[_run][1])
	_check(_run + ": and comes back to his foot", _aheads[0] < far - 0.15)


func _check(what: String, ok: bool) -> void:
	print("TEST %s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failures += 1


func _finish() -> void:
	print("THREE SPEEDS TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
