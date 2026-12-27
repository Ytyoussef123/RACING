class_name MoveFilmCases
extends MotionLabCases
## More situations for tests/move_film.gd: how he moves without the ball, each pace alone, starts and stops.
## "free": nobody has the ball, it lies far away.

static var MORE: Dictionary = {
	"walk": {"play": "_pace", "frames": 200, "skip": 40, "free": true, "pace": 1, "cast": {"A": _at(TEO, -6.0, 0.0)}},
	"run": {"play": "_pace", "frames": 200, "skip": 60, "free": true, "pace": 0, "cast": {"A": _at(TEO, -14.0, 0.0)}},
	"sprint": {"play": "_pace", "frames": 160, "skip": 60, "free": true, "pace": 2, "cast": {"A": _at(TEO, -16.0, 0.0)}},
	"stand": {"play": "_stand", "frames": 200, "skip": 20, "free": true, "cast": {"A": _at(TEO, 0.0, 0.0)}},
	"start_stop": {"play": "_start_stop", "frames": 330, "skip": 20, "free": true, "cast": {"A": _at(TEO, -12.0, 0.0)}},
	"run_turns": {"play": "_run_turns", "frames": 240, "skip": 20, "free": true, "cast": {"A": _at(TEO, -6.0, 0.0)}},
	"weave": {"play": "_weave", "frames": 260, "skip": 20, "free": true, "cast": {"A": _at(TEO, -12.0, 0.0)}},
	"steps_side": {"play": "_side_steps", "frames": 220, "skip": 10, "free": true, "cast": {"A": _at(TEO, 0.0, 0.0)}},
	"backward": {"play": "_backward", "frames": 200, "skip": 10, "free": true, "cast": {"A": _at(TEO, 4.0, 0.0)}},
	"dribble_walk": {"play": "_dribble_walk", "frames": 200, "skip": 20, "cast": {"A": _at(TEO, -6.0, 0.0)}},
	"dribble_sprint": {"play": "_dribble_sprint", "frames": 170, "skip": 60, "cast": {"A": _at(TEO, -14.0, 0.0)}},
	"dribble_weave": {"play": "_weave", "frames": 260, "skip": 20, "cast": {"A": _at(TEO, -12.0, 0.0)}},
}


static func every() -> Dictionary:
	var all := ALL.duplicate()
	all.merge(MORE)
	return all


func _pace(cast: Dictionary, _ctx: MatchContext, _i: int) -> void:
	var a: Player = cast["A"]
	a.intent.move = Vector3.RIGHT
	a.intent.walk = pace == 1
	a.intent.sprint = pace == 2


## Set by move_film for _pace.
var pace: int = 0


func _stand(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	cast["A"].intent.face = Vector3.RIGHT if i < 90 else Vector3(0.6, 0.0, 0.8)


func _start_stop(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	var a: Player = cast["A"]
	a.intent.move = Vector3.RIGHT if (i > 40 and i < 110) or (i > 180 and i < 260) else Vector3.ZERO
	a.intent.sprint = i > 180


func _run_turns(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	var ways := [Vector3.RIGHT, Vector3(0.7, 0.0, 0.7), Vector3.FORWARD, Vector3.LEFT, Vector3(-0.7, 0.0, 0.7)]
	cast["A"].intent.move = ways[mini(ways.size() - 1, i / 52)]


## A long run that bends left and right without a stop.
func _weave(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	cast["A"].intent.move = Vector3(1.0, 0.0, 0.9 * sin(i / 60.0 * 2.6)).normalized()


func _side_steps(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	cast["A"].intent.move = (Vector3.FORWARD if (i / 70) % 2 == 0 else Vector3.BACK) * 0.6
	cast["A"].intent.face = Vector3.RIGHT


func _backward(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	cast["A"].intent.move = Vector3.LEFT * (0.6 if i < 150 else 0.0)
	cast["A"].intent.face = Vector3.RIGHT


func _dribble_walk(cast: Dictionary, _ctx: MatchContext, _i: int) -> void:
	cast["A"].intent.move = Vector3.RIGHT
	cast["A"].intent.walk = true


func _dribble_sprint(cast: Dictionary, _ctx: MatchContext, _i: int) -> void:
	cast["A"].intent.move = Vector3.RIGHT
	cast["A"].intent.sprint = true
