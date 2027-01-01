extends "res://tests/kick_film.gd"
## Films and measures slide tackles in the light of a real court, on the user's men:
##   xvfb-run -a -s "-screen 0 480x540x24" godot --path . --rendering-driver opengl3 --resolution 480x540 \
##     res://tests/slide_film.tscn -- out=/tmp/slide cases=alone,left view=right,front from=-0.2 to=1.4 every=2 man=man_0_real
## Headless with dump=<file.json>: every bone of the tackler (and of the carrier, "c_" before the name), the ball, his speed.
## cases: situations below. pace: how he runs (m/s; 0: he stands). reach: how far the ball is when TACKLE is pressed (m).
## want: won, missed, foul or none (any): the first seed that ends so. foot: his good foot. leg: the leg he stretches whatever the rule.
## old=1: the slide made before, for the same tackle. stick=1: he runs on after it, stick=-1: he turns back. press: another moment of his stride (frames). pace and press may be lists.
## Picture 500 is the press of TACKLE.

## Where the carrier runs, and where he is when TACKLE is pressed: from the tackler, who runs along +X (m: ahead, to his right).
const SLIDES := {
	"alone": {},
	"left": {"runs": Vector3(0.25, 0.0, 1.0), "side": -0.55},
	"right": {"runs": Vector3(0.25, 0.0, -1.0), "side": 0.55},
	"front": {"runs": Vector3(-1.0, 0.0, 0.0), "side": 0.1},
	"behind": {"runs": Vector3(1.0, 0.0, 0.0), "side": 0.05},
	"beside_left": {"runs": Vector3(1.0, 0.0, 0.0), "side": -0.6},
	"beside_right": {"runs": Vector3(1.0, 0.0, 0.0), "side": 0.6},
}

var _called := ""
var _slide := {"pace": 6.5, "reach": 1.9, "want": "won", "leg": "", "old": 0, "stick": 0, "tries": 40}


## kick_film opens the match and calls this for each of its kicks: all the slides are played at the first one.
func _film(name: String) -> void:
	if name != "run":
		return
	var names: PackedStringArray = ["alone"]
	_press = 45
	var presses: PackedStringArray = []
	var paces: PackedStringArray = []
	for arg in OS.get_cmdline_user_args():
		var key := arg.get_slice("=", 0)
		if key == "cases":
			names = arg.get_slice("=", 1).split(",")
		elif key == "press":
			presses = arg.get_slice("=", 1).split(",")
			_press = int(presses[0])
		elif key == "pace":
			paces = arg.get_slice("=", 1).split(",")
			_slide["pace"] = float(paces[0])
		elif _slide.has(key):
			_slide[key] = arg.get_slice("=", 1) if _slide[key] is String else float(arg.get_slice("=", 1))
	if presses.size() < 2 and paces.size() < 2:
		for one in names:
			await _slide_film(one)
		return
	# Several strides or speeds in a row: <situation>_<pace>_<press>.
	for pace: String in (paces if not paces.is_empty() else PackedStringArray([str(_slide["pace"])])):
		for press: String in (presses if not presses.is_empty() else PackedStringArray([str(_press)])):
			_slide["pace"] = float(pace)
			_press = int(press)
			for one in names:
				await _slide_film(one, "%s_%s_%s" % [one, pace, press])


## Returns the seed that ended as wanted.
func _slide_film(name: String, called: String = "") -> int:
	_called = called if not called.is_empty() else name
	var seed_found := 5
	if not SLIDES[name].is_empty() and _slide["want"] != "none":
		for number in range(1, int(_slide["tries"])):
			seed_found = number
			if await _run(name, number, false) == _slide["want"]:
				break
	print("SLIDE FILM %s: seed %d, %s" % [_called, seed_found, await _run(name, seed_found, true)])
	return seed_found


## Plays it once; what became of it.
func _run(name: String, number: int, shows: bool) -> String:
	var setup: Dictionary = SLIDES[name]
	var ctx: MatchContext = _game.ctx
	ctx.rng.seed = number
	ctx.foul = {}
	for p in ctx.all_players:
		p.reset_to(Vector3(-18.0 + p.slot_index, 0.0, 11.0 if p.team.index == 0 else -11.0), Vector3.RIGHT)
		p.set_selected(false)
		p.injury_left = 0.0
	var a: Player = ctx.teams[0].outfield()[0]
	for p in ctx.teams[0].outfield():
		if BodyDress.is_photo(p.wears.model_scene().get_file().get_basename()):
			a = p
			break
	DumpBones.dress(a)
	if not _good.is_empty():
		a.preferred_foot = _good
	var c: Player = ctx.teams[1].outfield()[0]
	var pace: float = _slide["pace"]
	a.reset_to(Vector3(-6.0, 0.0, 0.0), Vector3.RIGHT)
	a.set_selected(true)
	a._ring.visible = _ring
	(_game._ball.get_node("Trail") as Node3D).visible = false
	for p: Player in [a, c]:
		p._animator.model.stride._phase = 0.0
		p._animator.model._clock = 1.0
		p._animator.model._idle = "idle"
		p._animator._clock = 1.0
	var alone := setup.is_empty()
	var runs := (setup.get("runs", Vector3.RIGHT) as Vector3).normalized()
	var fast := 3.6
	# Both run for a while; the carrier starts from where he meets the tackler's reach when TACKLE is pressed.
	var before := _press * DT
	var meets := Vector3(-6.0 + pace * maxf(0.0, before - 0.25), 0.0, float(setup.get("side", 0.0))) + Vector3(float(_slide["reach"]), 0.0, 0.0)
	var start := meets - runs * (fast * maxf(0.0, before - 0.2) + 0.45)
	if alone:
		ctx.possession.release(ctx.ball)
		ctx.ball.place(Vector3(-14.0, ctx.ball.radius, 9.0))
	else:
		c.reset_to(start, runs)
		ctx.ball.place(c.position + runs * 0.45 + Vector3.UP * ctx.ball.radius)
		ctx.possession.take(c, ctx.ball)
	var won: int = ctx.stats.balls_won[0]
	var result := "missed"
	var look := a.position
	var pressed := -1
	for i in range(_press + 130):
		for p: Player in [a, c]:
			p.intent = PlayerIntent.new()
		a.intent.move = Vector3.RIGHT * clampf(pace / 4.0, 0.0, 1.0)
		a.intent.sprint = pace > 4.5
		a.intent.walk = pace < 2.0
		if pressed >= 0 and _slide["stick"] < 0.5:
			a.intent.move = Vector3.LEFT * -float(_slide["stick"])
		if not alone:
			c.intent.move = runs * (fast / 4.0)
		# TACKLE as soon as the ball is that near (alone: at the frame of press).
		var near := a.flat_distance_to(ctx.ball.position) <= float(_slide["reach"])
		if pressed < 0 and (i >= _press if alone else near and i > 20):
			pressed = i
			a.intent.tackle_pressed = true
			a.intent.tackle_slide = true
		for p: Player in [a, c]:
			DribbleAssist.adjust(p, ctx)
			p.move(DT, ctx.court, ctx.possession.holder == p)
		PlayerCollisions.resolve(ctx)
		for p: Player in [a, c]:
			p.handling.update(DT, p, ctx)
		if pressed == i:
			if _slide["old"] > 0.5:
				a._animator.use_clip("tackle_run")
				a._animator.side = 1.0
			elif _slide["leg"] != "":
				a._animator.side = -1.0 if _slide["leg"] == "left" else 1.0
		_game._ball.simulate(DT, ctx.court)
		_game._ball._show()
		ctx.events.clear()
		for p in ctx.all_players:
			p.update_look(DT)
		if ctx.stats.balls_won[0] > won:
			result = "won"
		elif not ctx.foul.is_empty():
			result = "foul"
		look = look.lerp(a.position, 0.3)
		if _view == "game":
			_game._camera.follow(DT, a.position, a.motion.velocity, ctx.court)
		if not shows or pressed < 0 and not alone and i < 20:
			if pressed >= 0 and i > pressed + 70:
				break
			continue
		var off := i - (pressed if pressed >= 0 else 99999)
		if alone and pressed < 0:
			off = i - _press
		if not _dump.is_empty() and off > -30:
			var row := _joints(_called, a, off)
			row["speed"] = a.motion.velocity.length()
			row["took"] = a.slide_took
			row["clip"] = a._animator.clip if not a._animator.action.is_empty() else ""
			row["moment"] = a._animator._driver._slide.moment if row["clip"] == SlideTackle.CLIP else -1.0
			row["foot_weight"] = a._animator.model.limbs.foot_weight
			if not alone:
				var other := {}
				DumpBones.write(other, c)
				for bone: String in other:
					row["c_" + bone] = other[bone]
			_rows.append(row)
		if not _out.is_empty() and off > -9999 and off * DT >= _from and off * DT <= _to and off % _every == 0:
			for view in _views:
				await _picture(view, look, "%s_%03d.jpg" % [_called, 500 + off])
	return result
