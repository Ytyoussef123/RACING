extends Node
## The three pitch sizes of Settings (match.json -> pitch_sizes): every court grows with them, what stands
## around it stays outside, a match is played on the size picked, and the size is kept.
##   godot --headless --fixed-fps 60 --path . res://tests/pitch_size_test.tscn --quit-after 9000
## Prints "TEST PASS/FAIL ..." and "PITCH SIZE TESTS DONE: N failure(s)".

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const PLAYED_FRAMES := 600
## [court, small, medium, large]: the courts that are smaller stay a little smaller.
const SIZES := [
	["cage_concrete", Vector2(42, 25), Vector2(50, 28), Vector2(58, 30)],
	["city_night", Vector2(42, 25), Vector2(50, 28), Vector2(58, 30)],
	["snow_peak", Vector2(42, 25), Vector2(50, 28), Vector2(58, 30)],
	["rooftop_cage", Vector2(42, 25), Vector2(50, 28), Vector2(58, 30)],
	["open_lot", Vector2(40, 23), Vector2(48, 26), Vector2(55, 28)],
	["beach_sand", Vector2(38, 23), Vector2(45, 26), Vector2(52, 28)],
]
const KEYS := ["small", "medium", "large"]

var _failures := 0


func _ready() -> void:
	SaveGame.in_memory = true
	SaveGame.start_new()
	MatchSetup.test_mode = true
	MatchSetup.test_seed = 5
	Engine.max_fps = 0
	_test_courts()
	_test_kept()
	_test_my_team()
	for i in range(KEYS.size()):
		await _test_match("city_night", KEYS[i], SIZES[1][i + 1])
		await _test_match("snow_peak", KEYS[i], SIZES[2][i + 1])
	Settings.set_pitch_size("medium")
	MatchSetup.court_id = ""
	print("PITCH SIZE TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test_courts() -> void:
	var listed: Array = Config.get_value("match", "courts", [])
	_check("every court of the game is looked at", listed.size() == SIZES.size(), str(listed))
	for one: Array in SIZES:
		var file := CourtData.load_court(one[0])
		_check("%s: its own size without a choice" % one[0], Vector2(file.length, file.width) == one[1] and file.growth == Vector2.ONE)
		for i in range(KEYS.size()):
			var court := CourtData.load_court(one[0], KEYS[i])
			_check("%s, %s" % [one[0], KEYS[i]], Vector2(court.length, court.width) == one[i + 1] and court.goal_width == file.goal_width,
				"%s x %s" % [court.length, court.width])
	var unknown := CourtData.load_court("cage_concrete", "giant")
	_check("an unknown size: the one of the file", unknown.length == 42.0)


func _test_kept() -> void:
	Settings.set_pitch_size("large")
	Settings.pitch_size = "small"
	Settings._load()
	_check("the size picked is kept", Settings.pitch_size == "large", Settings.pitch_size)
	Settings.set_pitch_size("giant")
	Settings.pitch_size = "medium"
	Settings._load()
	_check("a size that does not exist is not taken", Settings.pitch_size == "medium", Settings.pitch_size)
	Settings.save()


## The men stand on the lines of the page's picture, taken of the court of its file.
func _test_my_team() -> void:
	var places: Array[Vector3] = []
	for key: String in KEYS:
		Settings.pitch_size = key
		places.append(PitchCamera.new().spot(0.72, 0.6))
	_check("My Team: the same places at the three sizes", places[0] == places[1] and places[1] == places[2], str(places))


func _test_match(court_id: String, key: String, size: Vector2) -> void:
	Settings.pitch_size = key
	MatchSetup.court_id = court_id
	var stage := MATCH_SCENE.instantiate()
	add_child(stage)
	var label := "%s, %s" % [court_id, key]
	var court: CourtData = stage.ctx.court
	_check("%s: the match is on it" % label, Vector2(court.length, court.width) == size)
	var around: Array[Vector3] = []
	for node: Node in stage.find_children("*", "Node3D", true, false):
		if node is NightStreet:
			around.append_array((node as NightStreet).lamps)
		elif node is SnowScene:
			for fir: Array in (node as SnowScene)._firs:
				around.append(fir[0])
	var inside := around.filter(func(at: Vector3) -> bool: return absf(at.x) < court.half_length + 1.0 and absf(at.z) < court.half_width + 1.0)
	_check("%s: lamps and trees stand outside" % label, around.size() > 3 and inside.is_empty(), "%d of %d inside" % [inside.size(), around.size()])
	while stage._frame < PLAYED_FRAMES:
		await get_tree().physics_frame
	var out: Array = stage.ctx.all_players.filter(func(p: Player) -> bool: return absf(p.position.x) > court.half_length + 1.0 or absf(p.position.z) > court.half_width + 1.0)
	_check("%s: everybody plays on it" % label, out.is_empty())
	stage.free()


func _check(what: String, passed: bool, detail: String = "") -> void:
	if not passed:
		_failures += 1
	print("TEST %s: %s%s" % ["PASS" if passed else "FAIL", what, "" if passed or detail.is_empty() else " (%s)" % detail])
