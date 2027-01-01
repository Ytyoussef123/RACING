extends Node
## Every script of the game and of the tests can be read by the engine (a film or a lab that nobody starts would stay broken unseen), and
## no script of the game grows long again: one job for each file, about 300 lines.
##   godot --headless --path . res://tests/scripts_test.tscn
## Prints TEST PASS / FAIL, then "SCRIPTS TESTS DONE: N failure(s)".

const MOST_LINES := 310

var _failures: int = 0
var _count: int = 0
var _longest: int = 0


func _ready() -> void:
	_all_in("res://scripts", true)
	_all_in("res://tests", false)
	print("SCRIPTS read: %d, the longest of the game has %d lines" % [_count, _longest])
	_test("all_of_them_are_there", _count > 400)
	print("SCRIPTS TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _test(what: String, good: bool) -> void:
	_failures += 0 if good else 1
	print("TEST %s %s" % ["PASS" if good else "FAIL", what])


func _all_in(folder: String, of_the_game: bool) -> void:
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".gd"):
			continue
		_count += 1
		var script := load(folder.path_join(file)) as GDScript
		if script == null or not script.can_instantiate():
			_test("reads_%s" % file, false)
		if of_the_game:
			var lines := FileAccess.get_file_as_string(folder.path_join(file)).count("\n")
			_longest = maxi(_longest, lines)
			if lines > MOST_LINES:
				_test("short_%s has %d lines" % [file, lines], false)
	for inner in DirAccess.get_directories_at(folder):
		_all_in(folder.path_join(inner), of_the_game)
