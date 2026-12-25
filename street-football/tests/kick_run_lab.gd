extends Node
## Running with the ball while a kick button is held: what the player and the ball do, step by step.
##   godot --headless --path street-football res://tests/kick_run_lab.tscn -- [trace]
## Prints one "KICK RUN" line per case (hold frames, button, sprinting before or not).

const DT := 1.0 / 60.0
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const PRESS := 90

var _trace := false


func _ready() -> void:
	_trace = OS.get_cmdline_user_args().has("trace")
	for sprint: bool in [false, true]:
		for kind: String in ["none", "pass", "through", "lofted", "shoot"]:
			for hold: int in ([48] if kind == "none" else [6, 20, 30, 40, 50, 60]):
				_play(kind, hold, sprint)
	get_tree().quit()


func _play(kind: String, hold: int, sprint: bool) -> void:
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
	for i in range(PRESS + hold + 60):
		var intent := PlayerIntent.new()
		intent.move = Vector3.RIGHT
		intent.sprint = sprint and i < PRESS
		var held := i >= PRESS and i < PRESS + hold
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
		if i == PRESS:
			before = speed
		if i > PRESS:
			jerk = maxf(jerk, (last - speed) / DT)
		last = speed
		gap = me.flat_distance_to(ctx.ball.position)
		if i >= PRESS and left < 0:
			low = minf(low, speed)
			far = maxf(far, gap)
			touches += int(me._animator.started != touch_was)
		if me._animator.model.stopping():
			stops += 1
		if left < 0 and ctx.possession.holder != me:
			left = i - PRESS - hold
		if left >= 0:
			after_low = minf(after_low, speed)
		if _trace and i >= PRESS - 4 and i % 2 == 0:
			print("  %3d v=%.2f gap=%.2f ball=%.2f act=%s stop=%s queued=%s bar=%s" % [i - PRESS, speed, gap, Vector2(ctx.ball.velocity.x, ctx.ball.velocity.z).length(),
				me._animator.action, me._animator.model.stopping(), me.handling.has_queued_kick(), me.handling.bar_shown()])
	print("KICK RUN %s: speed %.2f -> lowest %.2f, hardest braking %.1f, ball at most %.2f m, %d touches, stop pose %d frames, left %d frames after the finger at %.2f m, lowest after %.2f" % [
		name, before, low, jerk, far, touches, stops, left, contact, after_low])
	me.free()
	mate.free()


func _spawn(team: Team, at: Vector3) -> Player:
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.set_process(false)
	p.team = team
	p.use_model_body()
	team.players.append(p)
	p.reset_to(at, Vector3.RIGHT)
	return p
