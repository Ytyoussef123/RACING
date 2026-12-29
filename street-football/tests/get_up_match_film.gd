extends "res://tests/slide_match_film.gd"
## Films a fall of a real match and how he gets up (GetUp) with the camera of the match; options as slide_match_film. First the
## list of them (seed, picture, who, which fall), then one:
##   godot --headless --fixed-fps 60 --path . res://tests/get_up_match_film.tscn -- seeds=1,2,3 seconds=90
##   xvfb-run -a -s "-screen 0 1440x720x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 --resolution 1440x720 \
##     res://tests/get_up_match_film.tscn -- seeds=2 at=1234 before=60 after=180 out=/tmp/match
## old=1: this fall with the get-up made before; until then it is the same match. who=<part of a name>: prints where he is on each picture.

## Who has fallen: at which picture, how, how many pictures of it the camera shows.
var _fell := {}


func _physics_process(delta: float) -> void:
	# Before the fall that is filmed the two matches are the same.
	if _frame == _at - 20 and OS.get_cmdline_user_args().has("old=1"):
		(Config.get_section("animation")["get_up"] as Dictionary)["falls"] = []
	super(delta)


func _start_next() -> void:
	_fell.clear()
	super()


func _picture(number: int) -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("who="):
			for p: Player in _match.ctx.all_players:
				if p.display_name.contains(arg.trim_prefix("who=")):
					var seen: Vector2 = _match._camera.unproject_position(p.position + Vector3.UP * 0.6) / get_viewport().get_visible_rect().size
					print("WHERE %d %.4f %.4f" % [number, seen.x, seen.y])
	await super(number)


func _list() -> void:
	for p: Player in _match.ctx.all_players:
		var seen: Vector2 = _match._camera.unproject_position(p.position + Vector3.UP * 0.6) / get_viewport().get_visible_rect().size
		if p.is_down() and not _fell.has(p):
			_fell[p] = {"at": _frame, "is": p.movement_shown(), "in": 0, "near": INF}
		if _fell.has(p):
			var fall: Dictionary = _fell[p]
			if Rect2(0.06, 0.12, 0.88, 0.8).has_point(seen):
				fall["in"] += 1
			for other: Player in _match.ctx.all_players:
				if other != p and _frame > int(fall["at"]) + 40:
					fall["near"] = minf(fall["near"], other.flat_distance_to(p.position))
			if not p.is_down() and _frame > int(fall["at"]) + 150:
				print("FALL seed %d picture %d %s of team %d: %s, on the screen %d of %d pictures, nobody nearer than %.1f m" % [_seeds[_index], fall["at"], p.display_name, p.team.index,
					fall["is"], fall["in"], _frame - int(fall["at"]), fall["near"]])
				_fell.erase(p)
