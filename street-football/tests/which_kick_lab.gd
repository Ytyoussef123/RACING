extends "res://tests/kick_film.gd"
## Which movement plays for each way of asking for a kick, and the ball it sends: one "WHICH" line a case. A tool for joining
## branches, not in CI: run it on each branch and on the joined one, the lines must be the same (`diff`).
##   godot --headless --fixed-fps 60 --path . res://tests/which_kick_lab.tscn -- what=pass
## what=pass (PASS and THROUGH, on the ground and in the air, 2,160 cases) or shot (every slide on SHOOT, 2,250); shard=0 of=4: a
## quarter of them, to run four side by side. Three places on the court, five speeds, short to long presses, all around him.

const PLACES: Array[Vector3] = [Vector3(-2.0, 0.0, 0.0), Vector3(6.0, 0.0, -9.5), Vector3(6.0, 0.0, 9.5)]
## How much of the stick; 1.5: with SPRINT.
const SPEEDS: Array[float] = [0.0, 0.4, 0.75, 1.0, 1.5]

var _shard := 0
var _of := 1
var _count := -1


func _ready() -> void:
	var what := "pass"
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"what":
				what = parts[1]
			"shard":
				_shard = int(parts[1])
			"of":
				_of = int(parts[1])
	await _open()
	for place in PLACES:
		for run in SPEEDS:
			if what == "shot":
				_shots(place + Vector3(5.0, 0.0, 0.0), run)
			else:
				_passes(place, run)
	print("WHICH DONE")
	get_tree().quit()


func _passes(place: Vector3, run: float) -> void:
	for kind: String in ["pass", "through"]:
		for lofted: bool in [false, true]:
			for hold: int in [2, 10, 15, 34]:
				for angle: int in [0, 20, -20, 50, -50, 80, -80, 120, 170]:
					_ask({"kind": kind, "lofted": lofted, "hold": hold, "angle": angle, "run": run, "at": place})


## curl: no side asked; curl_left, curl_right: the side of the slide.
func _shots(place: Vector3, run: float) -> void:
	for type: String in ["", "low", "chip", "curl", "curl_left", "curl_right"]:
		for hold: int in [3, 14, 26, 34, 48]:
			for angle: int in [0, 45, -45, 90, -90]:
				_ask({"kind": "shot", "type": type, "hold": hold, "angle": angle, "run": run, "at": place})


func _ask(c: Dictionary) -> void:
	_count += 1
	if _count % _of != _shard:
		return
	var ctx: MatchContext = _game.ctx
	var shot: bool = c["kind"] == "shot"
	var way := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(float(c["angle"])))
	var ahead := way if shot else Vector3.RIGHT
	var a := _stage(ctx, c, way, ahead)
	var kicks := ctx.possession.kick_count
	# Another stride and another man from case to case, the same ones on every branch; one pass in five by the computer.
	var press := 40 + (_count * 7) % 37
	var hold: int = c["hold"]
	var kicked := -1
	for i in range(press + hold + 70):
		a.intent = PlayerIntent.new()
		a.intent.move = ahead * minf(1.0, c["run"])
		a.intent.sprint = float(c["run"]) > 1.0
		a.intent.aim = way
		_press_button(a, c, i - press)
		for p: Player in [a, _mate(ctx)]:
			DribbleAssist.adjust(p, ctx)
			p.move(DT, ctx.court, ctx.possession.holder == p)
		for p: Player in [a, _mate(ctx)]:
			p.handling.update(DT, p, ctx)
		_game._ball.simulate(DT, ctx.court)
		ctx.events.clear()
		a.update_look(DT)
		if ctx.possession.kick_count > kicks:
			kicked = i
			break
	var v := ctx.ball.velocity
	print("WHICH %d %s | %s %s, %d pictures after the finger | ball %.4f %.4f %.4f from %.4f %.4f, he is at %.4f %.4f" % [_count, c,
		a.movement_shown() if kicked >= 0 else "none", "right" if a._animator.side > 0.0 else "left", kicked - press - hold,
		v.x, v.y, v.z, ctx.ball.position.x, ctx.ball.position.z, a.position.x, a.position.z])


static func _mate(ctx: MatchContext) -> Player:
	return ctx.teams[0].outfield()[3]


## Puts the man who kicks, his ball and a teammate in place, everybody else away.
func _stage(ctx: MatchContext, c: Dictionary, way: Vector3, ahead: Vector3) -> Player:
	var run := minf(1.0, c["run"])
	var shot: bool = c["kind"] == "shot"
	ctx.rng.seed = 5
	for team in ctx.teams:
		team.hard_shots.clear()
	for p in ctx.all_players:
		p.reset_to(Vector3(-18.0 + p.slot_index, 0.0, 11.0 if p.team.index == 0 else -11.0), Vector3.RIGHT)
		p.set_selected(false)
	var a: Player = ctx.teams[0].outfield()[_count % 3]
	a.reset_to((c["at"] as Vector3) - ahead * 3.5 * run, ahead)
	_mate(ctx).reset_to(Vector3(-12.0, 0.0, 0.0) if shot else a.position + ahead * 4.5 * run + way * 9.0, Vector3.LEFT)
	a.set_selected(shot or _count % 5 != 0)
	# The same stride and the same standing pose every time.
	a._animator.model.stride._phase = 0.0
	a._animator.model._clock = 1.0
	a._animator.model._idle = "idle"
	a._animator._clock = 1.0
	ctx.ball.place(a.position + a.motion.facing * 0.48 + Vector3.UP * ctx.ball.radius)
	ctx.possession.take(a, ctx.ball)
	return a


## `at`: pictures since the press.
func _press_button(a: Player, c: Dictionary, at: int) -> void:
	var hold: int = c["hold"]
	var held := at >= 0 and at < hold
	var kind: String = c["kind"]
	if kind == "shot":
		a.intent.shoot_held = held
		a.intent.shot_type = str(c["type"]).get_slice("_", 0) if held else ""
		if held and str(c["type"]).contains("_"):
			a.intent.curl_to = -1.0 if str(c["type"]).ends_with("left") else 1.0
	elif a.selected:
		a.intent.pass_held = held and kind == "pass"
		a.intent.through_held = held and kind == "through"
		a.intent.pass_lofted = c["lofted"]
		a.intent.through_lofted = c["lofted"]
	elif at == hold - 1:
		a.intent.kick_power = hold / 60.0
		a.intent.pass_pressed = kind == "pass"
		a.intent.through_pressed = kind == "through"
		a.intent.pass_lofted = c["lofted"]
		a.intent.through_lofted = c["lofted"]
