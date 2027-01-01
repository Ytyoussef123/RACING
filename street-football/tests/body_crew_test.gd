extends "res://tests/speed_lab.gd"
## The bodies worked out side by side on several cores (BodyCrew) are the ones worked out one after the other: the same
## match twice, every bone of every player at every picture: from the warm-up on, with falls in every way, a goal and new men.
## And nothing they share is still to be filled while they work.
## Run: godot --headless --fixed-fps 60 --path street-football res://tests/body_crew_test.tscn
## Prints one line per check and a last line "BODY CREW TESTS DONE: N failure(s)".

## Long enough for a goal and new men on the pitch. Another match: seeds=18 (looked for when this one has none any more).
const SECONDS := 20.0
const SEED := 11
## On the pitch at the start: more bodies built than that are new men.
const MEN := 10

var _rows: Array[PackedFloat32Array] = []
var _picture := 0
var _different := 0
var _first := -1
## Pictures of the second match with somebody who warms up, who gets up his way (GetUp); goals, and bodies built.
var _warming := 0
var _getting_up := 0
var _goals := 0
var _bodies_built := 0
var _failures := 0


func _ready() -> void:
	if OS.get_processor_count() < 2:
		print("one core only: nothing to compare")
		_done()
		return
	_config("body_helpers", 0)
	_seeds = [SEED]
	super()
	_seeds = [_seeds[0], _seeds[0]]
	_falls = 2.5
	MatchSetup.test_warm_up = true
	MatchSetup.test_match_seconds = SECONDS


func _next() -> void:
	if _index == 0:
		_config("body_helpers", 3)
		_picture = 0
	super()
	if _index == 1:
		_check_tables()


func picture_done() -> void:
	if _match == null:
		return
	var row := _bodies()
	if _index == 0:
		_rows.append(row)
	else:
		if _picture < _rows.size() and row != _rows[_picture]:
			_different += 1
			_first = _picture if _first < 0 else _first
		var men: Array[Player] = _match.ctx.all_players
		_warming += 1 if men.any(func(p: Player) -> bool: return WarmUp.is_one(p._animator.action)) else 0
		_getting_up += 1 if men.any(func(p: Player) -> bool: return GetUp.playing(p._animator)) else 0
		_goals = _match.flow.scores[0] + _match.flow.scores[1]
		_bodies_built = ModelDriver._men
	_picture += 1


func _check_tables() -> void:
	var empty: Array[String] = []
	for info: Dictionary in ProjectSettings.get_global_class_list():
		if not str(info["path"]).begins_with("res://scripts/gameplay/"):
			continue
		var script: GDScript = load(info["path"])
		var table: Variant = script.get("_numbers")
		if table is Dictionary and (table as Dictionary).is_empty():
			empty.append(info["class"])
	_check("what the bodies share is filled before they work", empty.is_empty(), "empty: %s (BodyCrew.shared)" % [empty])


func _report() -> void:
	_check("a whole match was played twice", _rows.size() > SECONDS * 50.0 and _picture == _rows.size(), "%d and %d pictures" % [_rows.size(), _picture])
	_check("it had everything in it", _warming > 200 and _getting_up > 200 and _goals > 0 and _bodies_built > MEN,
		"%d pictures of warming up, %d of getting up, %d goals, %d bodies built" % [_warming, _getting_up, _goals, _bodies_built])
	_check("several cores worked on the bodies", BodyCrew.pictures_shared > _rows.size() / 2, "%d pictures" % BodyCrew.pictures_shared)
	_check("the same bodies on several cores as on one", _different == 0, "%d pictures differ, the first is %d" % [_different, _first])
	_done()



func _done() -> void:
	print("BODY CREW TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(what: String, ok: bool, detail: String) -> void:
	print("TEST %s %s (%s)" % ["PASS" if ok else "FAIL", what, detail])
	if not ok:
		_failures += 1


func _config(key: String, value: Variant) -> void:
	Config.get_section("performance")[key] = value
