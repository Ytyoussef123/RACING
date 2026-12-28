extends "res://tests/balance_lab.gd"
## Films a slide tackle (SlideTackle) of a real match with the camera of the match (BalanceBot plays the person's side).
## First, without out=, the list of them (seed, picture, who, what became of it):
##   godot --headless --fixed-fps 60 --path . res://tests/slide_match_film.tscn -- seeds=1,2,3 seconds=90
## Then one of them:
##   xvfb-run -a -s "-screen 0 1440x720x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 --resolution 1440x720 \
##     res://tests/slide_match_film.tscn -- seeds=2 at=1234 before=90 after=120 out=/tmp/match

var _out := ""
var _at := -1
var _before := 90
var _after := 120
var _frame := 0
## Who is sliding: since when, whether his foot has taken the ball, how fast and with which leg he went.
var _slides := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"out": _out = value
			"at": _at = int(value)
			"before": _before = int(value)
			"after": _after = int(value)
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
		RenderingServer.render_loop_enabled = false
	super()


func _start_next() -> void:
	_frame = 0
	_slides.clear()
	super()


func _physics_process(delta: float) -> void:
	super(delta)
	if _match == null or _over:
		return
	_frame += 1
	if _out.is_empty():
		_list()
	elif _frame >= _at - _before - 2:
		RenderingServer.render_loop_enabled = true
		if _frame >= _at - _before:
			_picture(_frame - _at + 500)


func _picture(number: int) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(_out.path_join("match_%04d.jpg" % number), 0.93)
	if number >= 500 + _after:
		get_tree().quit()


func _list() -> void:
	var ctx: MatchContext = _match.ctx
	for p: Player in ctx.all_players:
		var slides: bool = SlideTackle.playing(p._animator)
		if slides and not _slides.has(p):
			_slides[p] = [_frame, false, p.motion.velocity.length(), p._animator.side]
		elif slides and p.slide_took >= 0.0:
			_slides[p][1] = true
		elif not slides and _slides.has(p):
			var was: Array = _slides[p]
			_slides.erase(p)
			print("SLIDE seed %d picture %d %s %s: %s, %.1f m/s, %s leg, %.0f m from the middle, x %.0f" % [_seeds[_index], was[0], "person's" if p.team.index == 0 else "computer's", p.profile.id,
				"won" if was[1] else ("foul" if not ctx.foul.is_empty() else "missed"), was[2], "right" if float(was[3]) > 0.0 else "left", absf(p.position.z), p.position.x])
