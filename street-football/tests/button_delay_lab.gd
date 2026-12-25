extends Node
## How fast the touch buttons answer: a stand-in finger plays matches on the real TouchControls
## (a tap lasts TAP_FRAMES) and the time from the finger down to the ball leaving is measured.
##   godot --headless --fixed-fps 60 --path street-football res://tests/button_delay_lab.tscn -- 11
## The number is the seed (one match each; run a few side by side). Prints one "BUTTON DELAY" line per case: taps, median, slowest tenth, and taps that did nothing.

const TAP_FRAMES := 6
const FRAMES := 9000
const GIVE_UP := 90

var _m: Node
var _touch: TouchControls
var _rng := RandomNumberGenerator.new()
## case -> [seconds, ...] (-1 = nothing happened)
var _delays: Dictionary = {}
var _case := ""
var _button := ""
var _since := 0
var _wait := 30
var _kicks := 0
var _turn := 0
var _frames := 0


func _ready() -> void:
	Screens.test_mode = true
	SaveGame.in_memory = true
	SaveGame.start_new()
	process_physics_priority = -10
	var args := OS.get_cmdline_user_args()
	var match_seed := int(args[0]) if args.size() > 0 else 11
	_rng.seed = match_seed
	seed(match_seed)
	_m = load("res://scenes/match/match.tscn").instantiate()
	add_child(_m)
	_m.ctx.rng.seed = match_seed
	_m.flow.time_left = 10000.0
	_touch = _m._touch


func _physics_process(_delta: float) -> void:
	_frames += 1
	if _frames >= FRAMES:
		_report()
		return
	var ctx: MatchContext = _m.ctx
	var me: Player = _m._human.controlled
	if _frames % 40 == 1:
		var goal := Vector2(me.team.target_goal_x(ctx.court) - me.position.x, -me.position.z).normalized()
		_stick(goal.rotated(_rng.randf_range(-0.9, 0.9)))
	if not _case.is_empty():
		_follow(ctx)
		return
	_wait -= 1
	if _wait > 0 or _m.flow.state != MatchFlow.State.PLAYING:
		return
	var coming: bool = ctx.possession.holder == null and ctx.possession.pass_target == me
	if ctx.possession.holder == me and me.handling.time_on_ball > 0.1 and not me.ball_in_hands:
		_turn += 1
		_button = ["pass", "through", "pass", "shoot"][_turn % 4]
		_begin(_button + " on the ball", ctx)
	elif coming and _rng.randf() < 0.2:
		_button = "pass"
		_begin("pass asked before the ball comes", ctx)


func _begin(what: String, ctx: MatchContext) -> void:
	_case = what
	_since = 0
	_kicks = ctx.possession.kick_count
	var button: ActionButton = _touch._buttons[_button]
	_touch._finger_down(1, button.center)


func _follow(ctx: MatchContext) -> void:
	_since += 1
	if _since == TAP_FRAMES:
		_touch._finger_up(1)
	var by_me: bool = ctx.possession.last_kicker != null and ctx.possession.last_kicker.team.index == 0
	var kicked := ctx.possession.kick_count > _kicks and by_me
	if kicked or _since > GIVE_UP or _m.flow.state != MatchFlow.State.PLAYING:
		if _since < TAP_FRAMES:
			_touch._finger_up(1)
		# The ball lost to an opponent on the way is not the button's fault.
		var lost: bool = not kicked and (_m.flow.state != MatchFlow.State.PLAYING \
			or (ctx.possession.last_touch_team == 1))
		if not lost:
			if not _delays.has(_case):
				_delays[_case] = []
			_delays[_case].append(_since / 60.0 if kicked else -1.0)
		_case = ""
		_wait = _rng.randi_range(10, 40)


func _stick(way: Vector2) -> void:
	var stick := _touch._joystick
	stick.finger = 0
	stick._base = Vector2(300.0, 700.0)
	stick._knob = stick._base + way * stick.radius


func _report() -> void:
	for what: String in _delays:
		var good: Array = (_delays[what] as Array).filter(func(s: float) -> bool: return s >= 0.0)
		good.sort()
		var n := good.size()
		print("BUTTON DELAY %-34s taps %3d  median %.2f s  slowest tenth %.2f s  nothing happened %d" % [what,
			(_delays[what] as Array).size(), good[n / 2] if n > 0 else -1.0, good[int(n * 0.9)] if n > 0 else -1.0,
			(_delays[what] as Array).size() - n])
		print("BUTTON DELAY RAW %s|%s" % [what, ",".join((_delays[what] as Array).map(func(s: float) -> String: return "%.3f" % s))])
	print("BUTTON DELAY DONE")
	get_tree().quit()
