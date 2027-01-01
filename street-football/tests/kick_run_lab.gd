extends Node
## Running with the ball while a kick button is held: what the player and the ball do, step by step.
##   godot --headless --path street-football res://tests/kick_run_lab.tscn -- [trace] [phases]
## Prints one "KICK RUN" line per case (hold frames, button, sprinting before or not).

const DT := 1.0 / 60.0
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const PRESS := 90

var _trace := false
var _press := PRESS


func _ready() -> void:
	_trace = OS.get_cmdline_user_args().has("trace")
	for sprint: bool in [false, true]:
		for kind: String in ["none", "pass", "through", "lofted", "shoot"]:
			for hold: int in ([48] if kind == "none" else [6, 20, 30, 40, 50, 60]):
				_play(kind, hold, sprint)
	if OS.get_cmdline_user_args().has("phases"):
		_phases()
	get_tree().quit()


## A short tap at every moment between two sprint touches: how far the ball is when the foot plays it.
func _phases() -> void:
	for kind: String in ["pass", "through", "lofted", "shoot"]:
		var worst := 0.0
		var longest := 0
		var total := 0.0
		var never := 0
		var short := 0
		for offset in range(40):
			_press = PRESS + offset
			var played := _play(kind, 6, true, true)
			worst = maxf(worst, played.x)
			longest = maxi(longest, int(played.y))
			total += played.x
			never += int(played.y < 0.0)
			short += int(played.x > 0.85)
		print("KICK PHASES %s: ball at %.2f m on average, at most %.2f m, played at most %d frames after the finger, farther than 0.85 m %d of 40, never played %d" % [
			kind, total / 40.0, worst, longest, short, never])
	_press = PRESS


## Returns the distance of the ball when it is kicked and the frames since the finger lifted (-1: never).
func _play(kind: String, hold: int, sprint: bool, quiet: bool = false) -> Vector2:
	var team := Team.new()
	team.attack_sign = 1.0
	team.tuning = AiTuning.for_difficulty("normal")
	var other := Team.new()
	other.index = 1
	other.attack_sign = -1.0
	other.tuning = team.tuning
	team.opponent = other
	other.opponent = team
	var ctx := MatchContext.new()
	ctx.court = CourtData.load_court("cage_concrete")
	ctx.rng.seed = 5
	ctx.ball = BallPhysics.new()
	var me: Player = _spawn(team, Vector3(-16.0, 0.0, 0.0))
	var mate: Player = _spawn(team, Vector3(10.0, 0.0, 6.0))
	ctx.ball.place(me.position + Vector3(0.45, 0.11, 0.0))
	ctx.add_team(team)
	ctx.add_team(other)
	ctx.possession.take(me, ctx.ball)
	me.set_selected(true)
	var name := "%s hold=%d %s" % [kind, hold, "sprint" if sprint else "run"]
	var low := 99.0
	var far := 0.0
	var stops := 0
	var left := -1
	var after_low := 99.0
	var before := 0.0
	var touches := 0
	var jerk := 0.0
	var last := 0.0
	var contact := 0.0
	var gap := 0.0
	for i in range(_press + hold + 60):
		var intent := PlayerIntent.new()
		intent.move = Vector3.RIGHT
		intent.sprint = sprint and i < _press
		var held := i >= _press and i < _press + hold
		intent.pass_held = held and kind in ["pass", "lofted"]
		intent.through_held = held and kind == "through"
		intent.pass_lofted = kind == "lofted"
		intent.shoot_held = held and kind == "shoot"
		me.intent = intent
		mate.intent = PlayerIntent.new()
		var touch_was := me._animator.started
		if left < 0:
			contact = gap
		DribbleAssist.adjust(me, ctx)
		me.reception.guide(me, ctx, DT)
		me.move(DT, ctx.court, ctx.possession.holder == me)
		me.handling.update(DT, me, ctx)
		ctx.ball.step(DT)
		me.update_look(DT)
		var speed := me.motion.velocity.length()
		if i == _press:
			before = speed
		if i > _press:
			jerk = maxf(jerk, (last - speed) / DT)
		last = speed
		gap = me.flat_distance_to(ctx.ball.position)
		if i >= _press and left < 0:
			low = minf(low, speed)
			far = maxf(far, gap)
			touches += int(me._animator.started != touch_was)
		if me._animator.model.stride.stopping():
			stops += 1
		if left < 0 and ctx.possession.holder != me:
			left = i - _press - hold
		if left >= 0:
			after_low = minf(after_low, speed)
		if _trace and i >= _press - 4 and i % 2 == 0:
			print("  %3d v=%.2f gap=%.2f ball=%.2f act=%s stop=%s queued=%s bar=%s" % [i - _press, speed, gap, Vector2(ctx.ball.velocity.x, ctx.ball.velocity.z).length(),
				me._animator.action, me._animator.model.stride.stopping(), me.handling.has_queued_kick(), me.handling.bar_shown()])
	if not quiet:
		print("KICK RUN %s: speed %.2f -> lowest %.2f, hardest braking %.1f, ball at most %.2f m, %d touches, stop pose %d frames, left %d frames after the finger at %.2f m, lowest after %.2f" % [
			name, before, low, jerk, far, touches, stops, left, contact, after_low])
	me.free()
	mate.free()
	return Vector2(contact, left)


func _spawn(team: Team, at: Vector3) -> Player:
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.set_process(false)
	p.team = team
	p.use_model_body()
	team.players.append(p)
	p.reset_to(at, Vector3.RIGHT)
	return p
