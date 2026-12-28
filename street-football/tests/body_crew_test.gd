extends "res://tests/speed_lab.gd"
## The bodies worked out side by side on several cores (BodyCrew) are the ones worked out one after the other: the same
## match twice, every bone of every player at every picture. And nothing they share is still to be filled while they work.
## Run: godot --headless --fixed-fps 60 --path street-football res://tests/body_crew_test.tscn
## Prints one line per check and a last line "BODY CREW TESTS DONE: N failure(s)".

## Long enough for a goal and new men on the pitch.
const SECONDS := 20.0
const SEED := 44

var _rows: Array[PackedFloat32Array] = []
var _picture := 0
var _different := 0
var _first := -1
var _helped := 0
var _failures := 0


func _ready() -> void:
	if OS.get_processor_count() < 2:
		print("one core only: nothing to compare")
		_done()
		return
	_config("body_helpers", 0)
	super()
	_seeds = [SEED, SEED]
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
	elif _picture < _rows.size() and row != _rows[_picture]:
		_different += 1
		_first = _picture if _first < 0 else _first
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
