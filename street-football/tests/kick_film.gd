extends Node
## Films the run with the ball and the kicks of the person's player in the light of a real court, and
## measures them (how far the arms open, how far the foot goes back, how high it goes after the ball):
##   xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-driver opengl3 --resolution 960x540 \
##     res://tests/kick_film.tscn -- out=/tmp/kicks only=shot,pass_run view=side every=2
## Headless, without out=: the numbers only ("KICK FILM" lines). from, to: seconds around the contact.
## view: "side", "close" (his side, near), "back" (behind him) or "game" (the camera of a match). dump=<file>: where
## his joints are at every frame, for tools/motion_lab/smooth.py. Pictures: <case>_<number>.jpg, the contact is number 500.
## trail=1: the way of the ball drawn behind it. style=a, b or c: only that hard shot. foot=left or right: the leg he kicks with; without it, his choice (good=left or right: his good foot). series=shot:66,shot_sprint:74: cases in a row, each with its own press, as in one match
## (the hard shots vary); pictures <place in the row>_<case>_<number>.jpg.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const DT := 1.0 / 60.0
## kind: "" (no kick) or the button; hold: frames; run: how much of the stick; way: where he aims.
const CASES := {
	"run": {"kind": "", "run": 1.0},
	"sprint": {"kind": "", "run": 1.0, "sprint": true},
	"shot": {"kind": "shot", "hold": 38, "run": 1.0},
	"shot_old": {"kind": "shot", "hold": 26, "run": 1.0},
	"shot_across": {"kind": "shot", "hold": 38, "run": 1.0, "move": Vector3(0.6, 0.0, 0.8)},
	"shot_across_left": {"kind": "shot", "hold": 38, "run": 1.0, "move": Vector3(0.6, 0.0, -0.8)},
	"shot_soft": {"kind": "shot", "hold": 20, "run": 1.0},
	"shot_tap": {"kind": "shot", "hold": 5, "run": 1.0},
	"shot_stand": {"kind": "shot", "hold": 38, "run": 0.0},
	"shot_sprint": {"kind": "shot", "hold": 38, "run": 1.0, "sprint": true},
	"shot_first": {"kind": "shot", "hold": 38, "run": 0.0, "comes": 11.0},
	"shot_first_run": {"kind": "shot", "hold": 38, "run": 1.0, "comes": 11.0},
	"curl_left": {"kind": "shot", "hold": 32, "run": 1.0, "type": "curl", "move": Vector3(0.0, 0.0, 1.0), "at": Vector3(16.0, 0.0, -12.0)},
	"curl_right": {"kind": "shot", "hold": 32, "run": 1.0, "type": "curl", "move": Vector3(0.0, 0.0, -1.0), "at": Vector3(16.0, 0.0, 12.0)},
	"curl_left_near": {"kind": "shot", "hold": 30, "run": 1.0, "type": "curl", "to": -1.0, "move": Vector3(0.0, 0.0, 1.0), "at": Vector3(16.0, 0.0, -12.0)},
	"curl_right_near": {"kind": "shot", "hold": 30, "run": 1.0, "type": "curl", "to": 1.0, "move": Vector3(0.0, 0.0, -1.0), "at": Vector3(16.0, 0.0, 12.0)},
	"curl_out": {"kind": "shot", "hold": 31, "run": 1.0, "type": "curl", "move": Vector3(0.0, 0.0, 1.0), "at": Vector3(12.0, 0.0, -1.0)},
	"curl_stand": {"kind": "shot", "hold": 31, "run": 0.0, "type": "curl", "at": Vector3(12.0, 0.0, -5.0)},
	"curl_first": {"kind": "shot", "hold": 38, "run": 0.0, "type": "curl", "comes": 11.0},
	"shot_low": {"kind": "shot", "hold": 30, "run": 1.0, "type": "low"},
	"shot_curl": {"kind": "shot", "hold": 30, "run": 1.0, "type": "curl"},
	"shot_chip": {"kind": "shot", "hold": 30, "run": 1.0, "type": "chip"},
	"pass_run": {"kind": "pass", "hold": 6, "run": 1.0, "way": Vector3(1.0, 0.0, -0.35)},
	"pass_sprint": {"kind": "pass", "hold": 6, "run": 1.0, "sprint": true, "way": Vector3(1.0, 0.0, -0.35)},
	"pass_walk": {"kind": "pass", "hold": 6, "run": 0.35, "way": Vector3(1.0, 0.0, -0.35)},
	"pass_held": {"kind": "pass", "hold": 40, "run": 0.0, "way": Vector3(1.0, 0.0, -0.2)},
	"pass_stand_side": {"kind": "pass", "hold": 6, "run": 0.0, "way": Vector3(0.2, 0.0, 1.0)},
	"pass_side": {"kind": "pass", "hold": 6, "run": 1.0, "way": Vector3(0.3, 0.0, -1.0)},
	"pass_stand": {"kind": "pass", "hold": 6, "run": 0.0, "way": Vector3(1.0, 0.0, -0.2)},
	"through_run": {"kind": "through", "hold": 6, "run": 1.0, "way": Vector3(1.0, 0.0, -0.35)},
	"cross_stand": {"kind": "pass", "hold": 30, "run": 0.0, "lofted": true, "way": Vector3(0.2, 0.0, 1.0), "at": Vector3(11.0, 0.0, -8.0)},
	"cross_stand_face": {"kind": "pass", "hold": 30, "run": 0.0, "lofted": true, "move": Vector3(0.2, 0.0, 1.0), "way": Vector3(0.2, 0.0, 1.0), "at": Vector3(11.0, 0.0, -8.0)},
	"cross_left": {"kind": "pass", "hold": 30, "run": 1.0, "lofted": true, "way": Vector3(0.4, 0.0, 0.9), "at": Vector3(9.0, 0.0, -8.5)},
	"cross_right": {"kind": "pass", "hold": 30, "run": 1.0, "lofted": true, "way": Vector3(0.4, 0.0, -0.9), "at": Vector3(9.0, 0.0, 8.5)},
	"cross_sprint": {"kind": "pass", "hold": 30, "run": 1.0, "sprint": true, "lofted": true, "way": Vector3(0.4, 0.0, 0.9), "at": Vector3(9.0, 0.0, -8.5)},
	"chip_ahead": {"kind": "through", "hold": 10, "run": 1.0, "lofted": true, "way": Vector3(1.0, 0.0, -0.1)},
	"chip_over": {"kind": "through", "hold": 10, "run": 1.0, "lofted": true, "way": Vector3(1.0, 0.0, -0.1), "mate": Vector3(11.4, 0.0, -1.5), "guard": Vector3(10.2, 0.0, -0.2)},
	"chip_ahead_jog": {"kind": "through", "hold": 10, "run": 0.75, "lofted": true, "way": Vector3(1.0, 0.0, -0.1)},
	"chip_ahead_sprint": {"kind": "through", "hold": 10, "run": 1.0, "sprint": true, "lofted": true, "way": Vector3(1.0, 0.0, -0.1)},
	"chip_right": {"kind": "pass", "hold": 12, "run": 1.0, "lofted": true, "way": Vector3(0.5, 0.0, -0.87), "at": Vector3(4.0, 0.0, 8.5)},
	"chip_right_jog": {"kind": "pass", "hold": 12, "run": 0.75, "lofted": true, "way": Vector3(0.5, 0.0, -0.87), "at": Vector3(4.0, 0.0, 8.5)},
	"chip_right_sprint": {"kind": "pass", "hold": 12, "run": 1.0, "sprint": true, "lofted": true, "way": Vector3(0.5, 0.0, -0.87), "at": Vector3(1.0, 0.0, 8.5)},
	"chip_right_wide": {"kind": "pass", "hold": 12, "run": 1.0, "lofted": true, "way": Vector3(0.0, 0.0, -1.0), "at": Vector3(4.0, 0.0, 8.5)},
	"chip_right_far": {"kind": "pass", "hold": 12, "run": 1.0, "lofted": true, "way": Vector3(0.85, 0.0, -0.53), "at": Vector3(4.0, 0.0, 8.5)},
	"chip_left": {"kind": "pass", "hold": 12, "run": 1.0, "lofted": true, "way": Vector3(0.5, 0.0, 0.87), "at": Vector3(4.0, 0.0, -8.5)},
	"chip_left_jog": {"kind": "pass", "hold": 12, "run": 0.75, "lofted": true, "way": Vector3(0.5, 0.0, 0.87), "at": Vector3(4.0, 0.0, -8.5)},
	"chip_left_sprint": {"kind": "pass", "hold": 12, "run": 1.0, "sprint": true, "lofted": true, "way": Vector3(0.5, 0.0, 0.87), "at": Vector3(1.0, 0.0, -8.5)},
	"lofted": {"kind": "pass", "hold": 30, "run": 0.0, "lofted": true, "way": Vector3(1.0, 0.0, -0.2)},
	"lofted_run": {"kind": "pass", "hold": 30, "run": 1.0, "lofted": true, "way": Vector3(1.0, 0.0, -0.35)},
	"long": {"kind": "pass", "hold": 30, "run": 0.0, "lofted": true, "way": Vector3(1.0, 0.0, -0.2), "far": 24.0},
	"long_run": {"kind": "pass", "hold": 30, "run": 1.0, "lofted": true, "way": Vector3(1.0, 0.0, -0.35), "far": 22.0},
	"long_side": {"kind": "pass", "hold": 30, "run": 1.0, "lofted": true, "way": Vector3(0.5, 0.0, 0.87), "at": Vector3(-14.0, 0.0, -9.0), "far": 20.0},
}

var _out := ""
var _view := "side"
var _views: PackedStringArray = ["side"]
var _dump := ""
var _rows: Array = []
var _every := 2
var _foot := 0.0
var _apart := Vector3.ZERO
## His good foot (empty: his own); he chooses the leg himself, as in a match.
var _good := ""
var _trail: MultiMeshInstance3D = null
var _series: PackedStringArray = []
var _prefix := ""
## The frame the button is pressed (press=): another one meets another stride.
var _press := 70
## Nothing nearer than this is seen (m): near=3.3 looks through the fence of a cage from outside.
var _near := 0.05
var _ring := true
var _man := ""
var _him := ""
var _away := 1.0
## What was played at the last contact: the movement, the foot, the speed of his run.
var _shown_clip := ""
var _from := -0.4
var _to := 0.7
var _game: Node
var _camera: Camera3D


func _ready() -> void:
	var only: PackedStringArray = []
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"set":
				# set=animation.reach_inside_out:0.2,animation.kick_shapes.pass_long.back:30 : other numbers to try.
				for change in parts[1].split(",", false):
					var way := change.get_slice(":", 0).split(".")
					var at: Variant = Config.get_section(way[0])
					for k in range(1, way.size() - 1):
						at = at[int(way[k])] if at is Array else at[way[k]]
					var last: Variant = int(way[-1]) if at is Array else way[-1]
					at[last] = float(change.get_slice(":", 1))
			"out":
				_out = parts[1]
			"only":
				only = parts[1].split(",")
			"view":
				# Several at once (side,front,game): each in its own folder of out.
				_views = parts[1].split(",")
				_view = "game" if _views.has("game") else _views[0]
			"dump":
				_dump = parts[1]
			"foot":
				_foot = -1.0 if parts[1] == "left" else 1.0 if parts[1] == "right" else 0.0
			"good":
				_good = parts[1]
			"series":
				_series = parts[1].split(",")
			"trail":
				_trail = _make_trail()
			"every":
				_every = int(parts[1])
			"style":
				# Only that hard shot: a, b, c or jog.
				var shots: Dictionary = Config.get_value("animation", "hard_shots", {})
				(Config.get_section("animation"))["hard_shots"] = {"kick_hard_" + parts[1]: shots["kick_hard_" + parts[1]]}
			"press":
				_press = int(parts[1])
			"apart":
				# apart=0.3:-0.4: the ball that much farther ahead and to his right as he lets the button go.
				_apart = Vector3(float(parts[1].get_slice(":", 0)), 0.0, float(parts[1].get_slice(":", 1)))
			"near":
				_near = float(parts[1])
			"ring":
				# ring=0: without the ring under him.
				_ring = parts[1] != "0"
			"away":
				# away=1.3: the camera that much farther.
				_away = float(parts[1])
			"man":
				# man=man_0: with that man's body.
				_man = parts[1]
			"him":
				# him=moussa_kandere: that player.
				_him = parts[1]
			"from":
				_from = float(parts[1])
			"to":
				_to = float(parts[1])
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
	await _open()
	for i in range(_series.size()):
		_press = int(_series[i].get_slice(":", 1))
		_prefix = "%02d_" % i
		await _film(_series[i].get_slice(":", 0))
	if _series.is_empty():
		for name: String in CASES:
			if only.is_empty() or only.has(name):
				await _film(name)
		for name in only:
			if name.begins_with("to_"):
				await _film(name)
	if not _dump.is_empty():
		FileAccess.open(_dump, FileAccess.WRITE).store_string(JSON.stringify(_rows))
	print("KICK FILM DONE")
	get_tree().quit()


## The match the kicks are played in, stopped: this scene moves it.
func _open() -> void:
	MatchSetup.test_mode = true
	MatchSetup.test_seed = 3
	_game = MATCH_SCENE.instantiate()
	add_child(_game)
	for i in range(4):
		await get_tree().process_frame
	_game.process_mode = Node.PROCESS_MODE_DISABLED
	for child in _game.get_children():
		if child is CanvasLayer:
			child.visible = false
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.fov = 30.0
	_camera.near = _near
	if _views[0] == "game":
		_game._camera.current = true
	else:
		_camera.current = true


## What is played. Besides CASES, a ground pass any way: to_<degrees to his left, below 0 to his right>, then what is wanted of
## _run0.4 (how much of the stick, straight ahead), _sprint, _held (a longer press), _soft (to somebody near), _through (in front of him), _pc (a computer's player).
func _case(name: String) -> Dictionary:
	if CASES.has(name):
		return CASES[name]
	var words := name.split("_")
	var way := Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, deg_to_rad(float(words[1])))
	var setup := {"kind": "pass", "hold": 6, "run": 0.0, "way": way, "far": 8.0}
	for word in words.slice(2):
		if word.begins_with("run"):
			setup["run"] = float(word.trim_prefix("run"))
		elif word == "sprint":
			setup["run"] = 1.0
			setup["sprint"] = true
		elif word == "held":
			setup["hold"] = 34
		elif word == "soft":
			setup["far"] = 4.0
		elif word == "through":
			setup["kind"] = "through"
		elif word == "heel":
			# To somebody behind him (to_180_run0.7_heel).
			setup["heel"] = true
			setup["far"] = 4.0
		elif word == "pc":
			setup["pc"] = true
			setup["hold"] = 1
	return setup


## Played twice: the first time finds the moment the foot meets the ball.
func _film(name: String) -> void:
	var team: Team = _game.ctx.teams[0]
	var shown := team.hard_shots.duplicate()
	var contact := await _play(name, -1)
	var had := _rows.size()
	for again in range(3):
		team.hard_shots = shown.duplicate()
		_rows.resize(had)
		var was := contact
		contact = await _play(name, contact)
		if contact == was:
			break
		# Standing, he began from another pose than the first time: once more, or every picture has a wrong number.
	if name.begins_with("chip_"):
		print("KICK FILM shown %s" % _shown_clip)
	if not team.hard_shots.is_empty() and str(_case(name)["kind"]) == "shot":
		print("KICK FILM last hard shot %s" % team.hard_shots[-1])


## Plays a case; returns the frame the ball left (the middle of the run when there is no kick).
func _play(name: String, contact: int) -> int:
	var setup: Dictionary = _case(name)
	var ctx: MatchContext = _game.ctx
	ctx.rng.seed = 5
	for p in ctx.all_players:
		p.reset_to(Vector3(-18.0 + p.slot_index, 0.0, 11.0 if p.team.index == 0 else -11.0), Vector3.RIGHT)
		p.set_selected(false)
	var a: Player = ctx.teams[0].outfield()[0]
	for p in ctx.teams[0].outfield():
		var body := p.wears.model_scene().get_file().get_basename()
		if p.profile.id == _him or _him.is_empty() and BodyDress.is_photo(body) and (_man.is_empty() or body == _man):
			a = p
			break
	DumpBones.dress(a)
	if not _good.is_empty():
		a.preferred_foot = _good
	var b: Player = ctx.teams[0].outfield()[3] if ctx.teams[0].outfield()[3] != a else ctx.teams[0].outfield()[2]
	var way: Vector3 = (setup.get("way", Vector3.RIGHT) as Vector3).normalized()
	var shot := str(setup["kind"]) == "shot"
	a.reset_to(setup.get("at", Vector3(4.0 if shot else -9.0, 0.0, 0.0)), (setup.get("move", Vector3.RIGHT) as Vector3).normalized() if setup.has("at") else Vector3.RIGHT)
	b.reset_to(a.position + Vector3(4.5, 0.0, 0.0) * float(setup["run"]) + way * (13.0 if setup.has("lofted") else 7.0)
		+ (Vector3(0.0, 0.0, -7.0) if shot else Vector3.ZERO), Vector3.LEFT)
	if setup.has("far"):
		b.reset_to(a.position + Vector3(4.5, 0.0, 0.0) * float(setup["run"]) + way * float(setup["far"]), Vector3.LEFT)
	if setup.has("mate"):
		# He runs behind an opponent who stands in the way of the ball (both from him, when he starts).
		b.reset_to(a.position + (setup["mate"] as Vector3), Vector3.RIGHT)
		(ctx.teams[1].outfield()[0] as Player).reset_to(a.position + (setup["guard"] as Vector3), Vector3.LEFT)
	if setup.has("at") and shot:
		# Alone in the picture: the teammate waits in his own half.
		b.reset_to(Vector3(-8.0, 0.0, 0.0), Vector3.RIGHT)
	a.set_selected(not setup.has("pc"))
	a._ring.visible = _ring and not setup.has("pc")
	# The match stands still: the trail of the ball would hang in the air.
	(_game._ball.get_node("Trail") as Node3D).visible = false
	# The same stride every time, so two versions can be compared.
	a._animator.model.stride._phase = 0.0
	a._animator.model._clock = 1.0
	# Which way he stands is drawn from an id that changes with every file of the game.
	a._animator.model._idle = "idle"
	a._animator._clock = 1.0
	ctx.ball.place(a.position + a.motion.facing * 0.48 + Vector3.UP * ctx.ball.radius)
	ctx.possession.take(a, ctx.ball)
	if setup.has("comes"):
		ctx.ball.place(a.position + Vector3(4.0 + 6.0 * float(setup["run"]), ctx.ball.radius, -5.0))
		ctx.possession.take(b, ctx.ball)
	var kicks := ctx.possession.kick_count
	var kicked := -1
	## His stride (0..1) when the movement began.
	var began := 0.0
	var serial := -1
	var ahead: Array[float] = []
	var numbers := {"span": 0.0, "span_hit": 0.0, "back": 0.0, "high": 0.0, "high_at": 0.0, "lean": 0.0, "miss": 9.0}
	var look := a.position
	var last_ball := ctx.ball.position
	if _trail != null:
		_trail.multimesh.visible_instance_count = 0
	for i in range(_press + 130):
		a.intent = PlayerIntent.new()
		a.intent.move = (setup.get("move", Vector3.RIGHT) as Vector3) * float(setup["run"])
		a.intent.sprint = bool(setup.get("sprint", false)) and i < _press
		a.intent.aim = way
		a.intent.kick_foot = _foot
		var held := i >= _press and i < _press + int(setup.get("hold", 0))
		match str(setup["kind"]):
			"shot":
				a.intent.shoot_held = held
				a.intent.shot_type = str(setup.get("type", ""))
				a.intent.curl_to = float(setup.get("to", 0.0))
			"pass":
				a.intent.pass_held = held and not setup.has("pc")
				a.intent.pass_pressed = held and setup.has("pc")
				a.intent.pass_lofted = setup.has("lofted")
				if setup.has("heel"):
					a.intent.pass_heel = i >= _press and i <= _press + int(setup.get("hold", 0))
					a.intent.aim = Vector3.ZERO
			"through":
				a.intent.through_held = held
				a.intent.through_lofted = setup.has("lofted")
		if _apart != Vector3.ZERO and i == _press + int(setup.get("hold", 0)) - 1:
			ctx.ball.position += _apart
		if setup.has("comes") and i == _press + 14:
			# A teammate's pass comes to him while he asks for the shot.
			ctx.possession.kicked(b, a, ctx.ball, "pass")
			ctx.ball.kick(Steering.flat(a.position + a.motion.velocity * 0.6 + Vector3(0.4, 0.0, 0.0) - ctx.ball.position).normalized() * float(setup["comes"]), 0.0)
			kicks = ctx.possession.kick_count
		b.intent = PlayerIntent.new()
		b.intent.face = Steering.flat(ctx.ball.position - b.position)
		if setup.has("mate") and i > _press - 20:
			b.intent = PlayerIntent.new()
			b.intent.move = Vector3.RIGHT
		last_ball = ctx.ball.position
		for p: Player in [a, b]:
			DribbleAssist.adjust(p, ctx)
			p.move(DT, ctx.court, ctx.possession.holder == p)
		for p: Player in [a, b]:
			p.handling.update(DT, p, ctx)
		_game._ball.simulate(DT, ctx.court)
		_game._ball._show()
		if _trail != null and ctx.possession.kick_count > kicks:
			_draw_trail(last_ball, ctx.ball.position)
		ctx.events.clear()
		if kicked < 0 and a._animator.started != serial:
			serial = a._animator.started
			began = HardShot.stride(a._animator.model.stride._phase, a._animator.side)
		for p in ctx.all_players:
			p.update_look(DT)
		if kicked < 0 and ctx.possession.kick_count > kicks:
			kicked = i
			_shown_clip = "%s, %s foot, run %.1f m/s, stride %.2f" % [a.movement_shown(), "right" if a._animator.side > 0.0 else "left", a.motion.velocity.length(), began]
		if kicked < 0 and i > 40:
			ahead.append((ctx.ball.position - a.position).x)
		look = look.lerp(a.position, 0.3)
		if _view == "game":
			_game._camera.follow(DT, ctx.ball.position, ctx.ball.velocity, ctx.court)
		if contact >= 0:
			_measure(a, (i - contact) * DT, numbers)
			if not _dump.is_empty() and absi(i - contact) <= 80:
				_rows.append(_joints(name, a, i - contact))
			if i == contact - 1 or i == contact:
				# How far the foot is from the ball it plays (ankle or toes to the skin of the ball).
				numbers["miss"] = minf(numbers["miss"], _foot_to(a, last_ball))
			var off := i - contact
			if not _out.is_empty() and off * DT >= _from and off * DT <= _to and off % _every == 0:
				for view in _views:
					await _picture(view, look, "%s%s_%03d.jpg" % [_prefix, name, 500 + off])
	if contact >= 0:
		print("KICK FILM %s: ball ahead %.2f to %.2f m (mean %.2f)%s" % [name, ahead.min(), ahead.max(), ahead.reduce(func(s: float, v: float) -> float: return s + v) / ahead.size(),
			"" if str(setup["kind"]).is_empty() else ", leaves %d frames after the finger, arms open %.2f m (at the ball %.2f), foot %.2f m behind, %.2f m high %.2f s after, chest leans back %.0f degrees, foot %.2f m from the ball it plays" % [
			contact - _press - int(setup["hold"]), numbers["span"], numbers["span_hit"], numbers["back"], numbers["high"], numbers["high_at"], numbers["lean"], numbers["miss"]]])
	return kicked if kicked >= 0 else _press + 40


## One picture of this moment, seen from there.
func _picture(view: String, look: Vector3, file: String) -> void:
	if view == "game":
		_game._camera.current = true
	else:
		var from := {"close": Vector3(0.3, 1.3, 4.3), "right": Vector3(0.3, 1.2, 4.6), "left": Vector3(0.3, 1.2, -4.6), "far": Vector3(0.6, 1.5, -6.4), "front": Vector3(4.6, 1.4, 0.9), "corner": Vector3(3.4, 1.4, 3.2), "back": Vector3(-4.6, 1.7, 0.9), "hips": Vector3(1.0, 1.25, 2.5), "path": Vector3(-6.5, 3.6, 0.0)}.get(view, Vector3(0.6, 1.5, 6.4)) as Vector3
		_camera.current = true
		if view == "goal":
			# Behind him, him and the goal together.
			var goal := Vector3(_game.ctx.court.half_length * signf(look.x), 1.0, 0.0)
			_camera.look_at_from_position(look + Vector3(-7.5, 3.8, 0.0) + Vector3(0.0, 0.0, signf(look.z)) * 1.5, look.lerp(goal, 0.45), Vector3.UP)
			_camera.fov = 45.0
		else:
			_camera.look_at_from_position(look + from * _away, look + Vector3(0.3 if not view in ["back", "front"] else 0.0, 0.85, 0.0), Vector3.UP)
	await RenderingServer.frame_post_draw
	var folder := _out if _views.size() == 1 else _out.path_join(view)
	DirAccess.make_dir_recursive_absolute(folder)
	get_viewport().get_texture().get_image().save_jpg(folder.path_join(file), 0.9)


## Small bright balls along the way of the ball, four to each frame.
func _make_trail() -> MultiMeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.045
	mesh.height = 0.09
	mesh.radial_segments = 8
	mesh.rings = 4
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(1.0, 0.85, 0.1)
	mesh.material = paint
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = 1000
	many.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-40.0, -1.0, -40.0), Vector3(80.0, 20.0, 80.0))
	add_child(node)
	return node


func _draw_trail(from: Vector3, to: Vector3) -> void:
	var many := _trail.multimesh
	for k in range(4):
		if many.visible_instance_count < many.instance_count:
			many.set_instance_transform(many.visible_instance_count, Transform3D(Basis.IDENTITY, from.lerp(to, (k + 1) / 4.0)))
			many.visible_instance_count += 1


## `at`: seconds since the contact.
func _measure(p: Player, at: float, n: Dictionary) -> void:
	if at < -0.3 or at > 0.6:
		return
	var s := ModelLibrary.find(p.get_node("Body"), "Skeleton3D") as Skeleton3D
	var bones: Dictionary = p._animator.model._bones
	var place := func(bone: String) -> Vector3: return s.global_transform * s.get_bone_global_pose(bones[bone]).origin
	var hips: Vector3 = place.call("Hips")
	var foot: Vector3 = place.call("RightFoot" if p._animator.side > 0.0 else "LeftFoot")
	var span: float = (place.call("LeftHand") as Vector3).distance_to(place.call("RightHand"))
	n["span"] = maxf(n["span"], span)
	if absf(at) < 0.01:
		n["span_hit"] = span
	if at <= 0.0:
		n["back"] = maxf(n["back"], hips.x - foot.x)
	elif foot.y > float(n["high"]) and foot.x > hips.x:
		n["high"] = foot.y
		n["high_at"] = at
	var trunk: Vector3 = (place.call("Neck") as Vector3) - hips
	n["lean"] = maxf(n["lean"], rad_to_deg(atan2(-trunk.dot(p.motion.facing), trunk.y)))


func _joints(name: String, p: Player, frame: int) -> Dictionary:
	var row := {"case": name, "frame": frame, "place": [p.position.x, p.position.z], "ball": [_game.ctx.ball.position.x, _game.ctx.ball.position.y, _game.ctx.ball.position.z], "side": p._animator.side, "clip": p._animator.clip, "speed": Steering.flat(p.motion.velocity).length()}
	DumpBones.write(row, p)
	return row


func _foot_to(p: Player, ball: Vector3) -> float:
	var s := ModelLibrary.find(p.get_node("Body"), "Skeleton3D") as Skeleton3D
	var name := "Right" if p._animator.side > 0.0 else "Left"
	var near := 9.0
	for bone: String in ["Foot", "ToeBase"]:
		var at := s.global_transform * s.get_bone_global_pose(p._animator.model._bones[name + bone]).origin
		near = minf(near, at.distance_to(ball) - 0.11)
	return near
