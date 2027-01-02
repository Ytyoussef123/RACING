extends "res://tests/move_film.gd"
## The test room: every movement of the game, on any man, from any side, at any speed, picture by picture, with marks over it (RoomMarks).
## One situation is played by the real game code and kept (RoomTape); then any picture of it can be looked at, forward and back. Slow speed
## exists here only, never in a match.
##   godot --path . res://tests/test_room.tscn                       the window: lists on the left, keys below
##   ... -- case=turn marks=bones,feet,pace,ball,why out=/tmp/f views=right,front from=40 to=90 every=2     pictures (as move_film)
##   ... -- case=turn speed=0.25 out=/tmp/f                           four pictures for each one of the game: a film at 60 a second is slow
## Other options: those of move_film.gd (body, foot, mine, phase, wait, seed, near, aim, set).
## Keys: space plays or stops, left / right one picture, up / down the speed, V the side, N / P the next or last movement, M the man, F his good
## foot, 1 to 5 the marks, Escape leaves.

const MEN: Array[String] = ["man_0", "man_1", "man_2", "body_0", "body_1", "body_2", "body_3"]
const SPEEDS: Array[float] = [1.0, 0.5, 0.25, 0.125]

var tape: RoomTape
var _marks: RoomMarks = RoomMarks.new()
var _list: Dictionary
var _panel: RoomPanel
## The picture shown (pictures, with a part when it is slow), whether it goes on, and how fast.
var _at: float = 0.0
var _plays: bool = true
var _speed: float = 1.0
var _view: String = "right"


func _ready() -> void:
	_list = RoomList.everything()
	# A situation of the sweep opens by its name too, to see what it found.
	_list.merge(SweepCases.sweep())
	_list.merge(BallCases.balls())
	_list.merge(PassCases.passes())
	_opt["marks"] = ""
	_opt["speed"] = "1"
	_opt["body"] = "man_0"
	_read_options()
	set_process(false)
	if str(_opt["out"]).is_empty() and DisplayServer.get_name() == "headless":
		print("TEST ROOM: nothing to show, give out=<folder> or a window")
		get_tree().quit(1)
		return
	await _build_court()
	get_tree().root.add_child(_marks)
	_marks.choose(str(_opt["marks"]).split(",", false))
	if not str(_opt["out"]).is_empty():
		DirAccess.make_dir_recursive_absolute(_opt["out"])
		for name: String in str(_opt["case"]).split(","):
			open(name)
			await _save_pictures(name)
		print("TEST ROOM DONE")
		get_tree().quit()
		return
	_view = str(_opt["views"]).get_slice(",", 0)
	_panel = RoomPanel.new()
	add_child(_panel)
	_panel.fill(_list.keys(), MEN, VIEWS.keys(), RoomMarks.ALL, _marks.on)
	_panel.chosen.connect(_choose)
	open(str(_opt["case"]))
	set_process(true)


func _every() -> Dictionary:
	return _list


func _new_cases() -> MoveFilmCases:
	return PassCases.new()


## Plays that situation to its end and keeps it.
func open(name: String) -> void:
	var setup := _prepare(name)
	# The tape shows it: by itself it would stay where the game has ended.
	_ball.set_process(false)
	var players: Array[Player] = []
	for p: Player in _cast.values():
		players.append(p)
	var skip := int(setup.get("skip", 0))
	var pictures := int(setup["frames"])
	tape = RoomTape.new(_filmed, players, _ball, _ctx, pictures)
	for i in range(skip + pictures):
		_step(setup["play"], maxi(0, i - int(_opt["wait"])))
		if i >= skip:
			_ball._show(1.0, DT)
			tape.write()
	tape.finish()
	# Shown where the tape has it, not where the play ended.
	_ball.set_process(false)
	_opt["case"] = name
	_at = 0.0


## Shows picture `i` from that side, with its marks.
func look(i: int, view: String) -> void:
	i = clampi(i, 0, tape.size() - 1)
	tape.show(i)
	var speed: Vector3 = tape.facts[i]["speed"]
	_way = (speed if speed.length() > 1.0 and str(_opt["turn"]) == "1" else tape.facts[i]["facing"] as Vector3) if view != _view or _way == Vector3.ZERO else _way
	_look = tape.facts[i]["place"]
	_aim(view)
	_marks.draw(tape, i, _camera.global_position)


func _save_pictures(name: String) -> void:
	var last := mini(int(_opt["to"]), tape.size() - 1)
	var number := 0
	# The side is that of the way he goes over the whole take, or the camera would turn with him.
	var side := _whole_way(int(_opt["from"]), last)
	var by := 1.0 / float(_opt["speed"]) / maxf(1.0, float(_opt["every"]))
	for i in range(int(_opt["from"]), last + 1, int(_opt["every"])):
		for again in range(maxi(1, roundi(by)) if float(_opt["speed"]) < 1.0 else 1):
			for view: String in str(_opt["views"]).split(","):
				_view = view
				_way = side
				look(i, view)
				await RenderingServer.frame_post_draw
				var picture := number if float(_opt["speed"]) < 1.0 else i
				get_viewport().get_texture().get_image().save_jpg(str(_opt["out"]).path_join("%s_%s_%03d.jpg" % [name, view, picture]), 0.92)
			number += 1
	print("TEST ROOM %s: %d pictures of the game, %d changes" % [name, tape.size(), tape.watch.changes.size()])
	for change in tape.watch.changes:
		print("  %4d %s -> %s (%.2f s): %s" % [change["step"], change["from"], change["to"], change["lasted"], change["why"] if not str(change["why"]).is_empty() else "NO REASON"])


func _whole_way(from: int, to: int) -> Vector3:
	var far: Vector3 = tape.facts[to]["place"] - tape.facts[clampi(from, 0, to)]["place"]
	return far.normalized() if far.length() > 0.5 else tape.facts[clampi(from, 0, to)]["facing"] as Vector3


func _process(delta: float) -> void:
	if _plays:
		_at = fmod(_at + delta * 60.0 * _speed, float(tape.size()))
	look(int(_at), _view)
	_panel.tell(str(_opt["case"]), int(_at), tape.size(), _speed, _view)


func _choose(what: String, value: String) -> void:
	match what:
		"case":
			open(value)
			_way = _whole_way(0, tape.size() - 1)
		"body", "foot":
			_opt[what] = value
			open(str(_opt["case"]))
		"view":
			_view = value
		"speed":
			_speed = float(value)
		"at":
			_at = float(value)
			_plays = false
		"mark":
			_marks.on[value] = not _marks.on.get(value, false)


func _unhandled_key_input(event: InputEvent) -> void:
	if _panel == null or not event.pressed:
		return
	var key := (event as InputEventKey).keycode
	match key:
		KEY_SPACE:
			_plays = not _plays
		KEY_LEFT, KEY_RIGHT:
			_plays = false
			_at = fposmod(floorf(_at) + (1.0 if key == KEY_RIGHT else -1.0), float(tape.size()))
		KEY_UP, KEY_DOWN:
			_speed = SPEEDS[clampi(SPEEDS.find(_speed) + (1 if key == KEY_DOWN else -1), 0, SPEEDS.size() - 1)]
		KEY_V:
			_view = VIEWS.keys()[(VIEWS.keys().find(_view) + 1) % VIEWS.size()]
		KEY_N, KEY_P:
			_choose("case", _list.keys()[posmod(_list.keys().find(_opt["case"]) + (1 if key == KEY_N else -1), _list.size())])
		KEY_M:
			_choose("body", MEN[(MEN.find(_opt["body"]) + 1) % MEN.size()])
		KEY_F:
			_choose("foot", "left" if _opt["foot"] != "left" else "right")
		KEY_ESCAPE:
			get_tree().quit()
		_:
			if key >= KEY_1 and key < KEY_1 + RoomMarks.ALL.size():
				_choose("mark", RoomMarks.ALL[key - KEY_1])
