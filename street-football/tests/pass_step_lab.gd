extends "res://tests/test_room.gd"
## Ground passes on the run at every moment of his stride, in many directions: does anything but the ground move the ball in his last step
## (PassStep), how long after the finger does it leave, and what do his feet and hips do. A tool, not a check.
##   godot --headless --path . res://tests/pass_step_lab.tscn -- out=/tmp/a.json [who=winger,playmaker,defender,expert,other] [mine=1,0]
##     [paces=sprint,run] [kinds=pass,through] [only=<part of a name>]
##   python3 -I tools/motion_lab/pass_step.py /tmp/before.json /tmp/now.json      the two versions side by side
## mine: he is the person's man, and the finger goes from SPRINT to the button. Names: <who>_<mine or pc>_<pace>_<kind>_<degrees>_<step of the press>.

const WAYS := [0, 20, 45, 75, -20, -45, -75]
const PRESSES := [60, 63, 66, 69, 72, 75, 78, 81, 84, 87]
## The steps of the game the finger stays on the button.
const TAP := 6
const WHO := {"expert": {"team": 0, "who": "moussa_kandere", "number": 10}, "other": {"team": 0, "who": "teo_varmanetti", "number": 7},
	"winger": {"team": 0, "who": "ilyes_benzerrak", "number": 2}, "playmaker": {"team": 0, "who": "moussa_kandere", "number": 5}, "defender": {"team": 0, "who": "leon_achterbosch", "number": 4}}
const BODIES := {"winger": "man_1", "playmaker": "man_0", "defender": "man_2"}
## The most that the ground, his last touch and his foot on a ball far ahead of him take off its speed in a step (m/s).
const SLOWED := 0.2
const NO_CHANGE := 0.01

var _all := {"who": "winger,playmaker,defender", "mine": "1", "paces": "sprint", "kinds": "pass", "only": ""}
var _touch := 0.0
var _rows: Array[Dictionary] = []
var _asked := {}


class Cases extends RoomList:
	var now := {}


	func _runs_and_passes(cast: Dictionary, ctx: MatchContext, i: int) -> void:
		var a: Player = cast["A"]
		var intent := a.intent
		var press: int = now["press"]
		a.selected = now["mine"]
		intent.move = Vector3.RIGHT
		intent.sprint = now["pace"] == "sprint" and (not now["mine"] or i < press - TAP)
		intent.aim = Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(now["way"]))
		var through: bool = now["kind"] == "through"
		if now["mine"]:
			intent.pass_held = not through and i >= press - TAP and i < press
			intent.through_held = through and i >= press - TAP and i < press
		else:
			intent.pass_pressed = not through and i == press
			intent.through_pressed = through and i == press
		_receive(cast["B"], ctx, Vector3.ZERO)


func _new_cases() -> MoveFilmCases:
	var cases := Cases.new()
	cases.now = _asked
	return cases


func _ready() -> void:
	for key: String in _all:
		_opt[key] = _all[key]
	_read_options()
	for key: String in _all:
		_all[key] = str(_opt[key])
	_opt["who"] = "A"
	_list = {}
	set_process(false)
	_play_all.call_deferred()


func _play_all() -> void:
	var found: Array = []
	for who: String in _all["who"].split(","):
		for mine: String in _all["mine"].split(","):
			for pace: String in _all["paces"].split(","):
				for kind: String in _all["kinds"].split(","):
					for way: int in WAYS:
						for press: int in PRESSES:
							var name := "%s_%s_%s_%s_%d_%d" % [who, "mine" if mine == "1" else "pc", pace, kind, way, press]
							if _all["only"] == "" or _all["only"] in name:
								found.append(play(name))
	var file := FileAccess.open(str(_opt["out"]), FileAccess.WRITE)
	file.store_string(JSON.stringify(found))
	file.close()
	print("PASS STEP LAB DONE: %d passes" % found.size())
	get_tree().quit()


## Plays that one and says how it went.
func play(name: String, real: bool = false) -> Dictionary:
	var part := name.split("_")
	_asked = {"mine": part[1] == "mine", "pace": part[2], "kind": part[3], "way": int(part[4]), "press": int(part[5])}
	_opt["mine"] = "1" if _asked["mine"] else "0"
	_opt["body"] = BODIES.get(part[0], "man_0") + ("_real" if real else "")
	_opt["foot"] = "" if BODIES.has(part[0]) else "right"
	var far := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(_asked["way"])) * 9.0
	_list[name] = {"play": "_runs_and_passes", "frames": _asked["press"] + 50, "skip": 0, "cast": {"A": MotionLabCases._at(WHO[part[0]], -9.0 if _asked["pace"] == "sprint" else -7.0, 0.0),
		"B": MotionLabCases._at(MotionLabCases.YANIS, clampf(far.x + 1.0, -17.0, 17.0), clampf(far.z, -9.0, 9.0), -far.normalized())}}
	_rows.clear()
	_touch = 0.0
	open(name)
	return _judge(name)


func _step(what: String, i: int) -> void:
	super(what, i)
	var a: Player = _cast["A"]
	var dribbling := a.handling.dribbling
	_rows.append({"goes": Steering.flat(_ball.physics.velocity), "touched": dribbling._touch_timer > _touch + 0.05, "kicks": _ctx.possession.kick_count, "clip": a.movement_shown(),
		"step": not a.handling._swing._step.is_empty() and a.handling._swing._left > 0.0})
	_touch = dribbling._touch_timer


## Whether the ball was moved in step `i` by something else than the ground or his foot.
func moved_alone(i: int) -> bool:
	if i < 1 or _rows[i]["touched"] or _rows[i]["kicks"] != _rows[i - 1]["kicks"]:
		return false
	return _pushed(i).length() > NO_CHANGE


func _pushed(i: int) -> Vector3:
	var was: Vector3 = _rows[i - 1]["goes"]
	var goes: Vector3 = _rows[i]["goes"]
	return goes - Geometry3D.get_closest_point_to_segment(goes, was, was.move_toward(Vector3.ZERO, SLOWED))


func _judge(name: String) -> Dictionary:
	var press: int = _asked["press"]
	var out := {"name": name, "delay": -1, "clip": "", "alone": 0, "off": 0.0}
	out.merge(_asked)
	var at := press
	while at < _rows.size() and _rows[at]["kicks"] == _rows[press - 1]["kicks"]:
		at += 1
	if at == _rows.size():
		return out
	out["delay"] = at - press
	out["clip"] = _rows[at]["clip"]
	var way := Vector3.ZERO
	var off := Vector3.ZERO
	for i in range(press, at):
		if _rows[i]["touched"]:
			way = Vector3.ZERO
			off = Vector3.ZERO
		elif moved_alone(i):
			out["alone"] += 1
			way += _pushed(i)
		off += way * DT
	# How far from its own way that took it (m).
	out["off"] = off.length()
	var worst := PoseFaults.worst_of(tape)
	for kind: String in worst:
		out[kind] = snappedf(worst[kind][0], 0.001) if worst[kind][0] != INF else 9.0
	return out
