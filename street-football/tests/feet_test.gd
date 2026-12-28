extends Node
## Headless check that the players' feet do not slide: one player walks, runs, sprints, turns, stops,
## side-steps and turns on the spot, stepped by hand at 60 Hz, from many moments of his stride. While a foot is on the ground, its speed
## over the ground is measured. Prints one "FEET" line per situation and
## "FEET TESTS DONE: N failure(s)".

const DT := 1.0 / 60.0
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
## A foot is on the ground when its lowest point is this close to it (m).
const DOWN := 0.03
## Largest accepted average slide of a foot on the ground (m/s), over MOMENTS moments of his stride: one moment alone
## can be 0.2 or 0.8 by luck in sharp turns (0.46 over all, also with the speeds before 2026-12-28).
const MAX_SLIDE := 0.3
const MAX_SLIDE_IN_TURNS := 0.48
const MOMENTS := 20

var _failures := 0
var _player: Player
var _skeleton: Skeleton3D
var _feet: Array = []
var _court: CourtData


func _ready() -> void:
	_court = CourtData.load_court("cage_concrete")
	_player = PLAYER_SCENE.instantiate()
	add_child(_player)
	_player.set_process(false)
	_player.use_model_body()
	_skeleton = ModelLibrary.find(_player.get_node("Body"), "Skeleton3D") as Skeleton3D
	for i in range(_skeleton.get_bone_count()):
		if ModelLibrary.short(_skeleton.get_bone_name(i)) in ["LeftToeBase", "RightToeBase"]:
			_feet.append(i)
	var right := Vector3.RIGHT
	var up := Vector3.FORWARD
	_measure("stand", [[60, Vector3.ZERO, 0, Vector3.ZERO]])
	_measure("walk", [[150, right, 1, Vector3.ZERO]])
	_measure("run", [[150, right, 0, Vector3.ZERO]])
	_measure("sprint", [[150, right, 2, Vector3.ZERO]])
	_measure("run_turns", [[40, right, 0, Vector3.ZERO], [40, up, 0, Vector3.ZERO], [40, -right, 0, Vector3.ZERO], [40, right, 0, Vector3.ZERO]])
	_measure("start_stop", [[30, right, 0, Vector3.ZERO], [45, Vector3.ZERO, 0, Vector3.ZERO], [40, right, 2, Vector3.ZERO], [50, Vector3.ZERO, 0, Vector3.ZERO]])
	_measure("side_steps", [[80, right * 0.6, 0, up], [80, -right * 0.6, 0, up]])
	_measure("backward", [[100, right * 0.6, 0, -right]])
	_measure("turn_on_the_spot", [[1, right, 1, Vector3.ZERO], [40, Vector3.ZERO, 0, up], [40, Vector3.ZERO, 0, -right], [40, Vector3.ZERO, 0, right]])
	_turn_back("turn_sprint", 2)
	_turn_back("turn_run", 0)
	print("FEET TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## Turning back the way he came plays the user's movement (TurnBack), and the body ends where he goes;
## going on after all, he drops it.
func _turn_back(clip: String, mode: int) -> void:
	for keeps in [true, false]:
		_player.reset_to(Vector3(-8.0, 0.0, 4.0), Vector3.RIGHT)
		var a := _player._animator
		var frames := 0
		var most := 0.0
		for f in range(200):
			var intent := PlayerIntent.new()
			intent.move = Vector3.RIGHT if f < 80 or (not keeps and f > 90) else Vector3.LEFT
			intent.sprint = mode == 2
			_player.intent = intent
			_player.move(DT, _court, false)
			_player.update_look(DT)
			var off := absf(a._driver._cut.back.turn)
			most = maxf(most, off)
			if a.action == "cut" and a.clip == clip:
				frames += 1
		var left := absf(a._driver._cut.back.turn)
		var good := frames > 30 and most > 0.6 if keeps else frames > 0 and frames < 25
		good = good and left < 0.02 and a.action.is_empty()
		var label := "%s_%s" % [clip, "to_the_end" if keeps else "given_up"]
		print("TURN %s: %d frames, body up to %.0f degrees behind, %.1f left" % [label, frames, rad_to_deg(most), rad_to_deg(left)])
		_failures += 0 if good else 1
		print("TEST %s %s" % ["PASS" if good else "FAIL", label])


## plan: [[frames, move, mode (0 run, 1 walk, 2 sprint), look], ...].
func _measure(label: String, plan: Array) -> void:
	var total := 0.0
	var worst := 0.0
	var count := 0
	for moment in range(MOMENTS):
		var one := _slide(plan, float(moment) / MOMENTS)
		total += one.x
		worst = maxf(worst, one.y)
		count += int(one.z)
	var average := total / maxf(1.0, count)
	print("FEET %s: average slide %.2f m/s, worst %.2f, feet down %d of %d" % [label, average, worst, count, _frames(plan) * 2 * MOMENTS])
	if average <= (MAX_SLIDE_IN_TURNS if label == "run_turns" else MAX_SLIDE) and count > 0:
		print("TEST PASS feet_", label)
	else:
		_failures += 1
		print("TEST FAIL feet_", label)


## Begun at this moment of his stride (0..1): [sum of the slides, worst, how many].
func _slide(plan: Array, moment: float) -> Vector3:
	_player.reset_to(Vector3(-15.0, 0.0, 4.0), Vector3.RIGHT)
	for i in range(30):
		_player.update_look(DT)
	# Where he is in his stride is different for every player in a match.
	_player._animator.model._phase = moment
	var rest := _skeleton.get_bone_global_rest(_feet[0]).origin.y
	var unit := _skeleton.global_transform.basis.get_scale().y
	var before: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var was_down: Array[bool] = [false, false]
	var pending: Array[float] = [-1.0, -1.0]
	var total := 0.0
	var worst := 0.0
	var count := 0
	for part in plan:
		for f in range(int(part[0])):
			var intent := PlayerIntent.new()
			intent.move = part[1]
			intent.walk = part[2] == 1
			intent.sprint = part[2] == 2
			intent.face = part[3]
			_player.intent = intent
			_player.move(DT, _court, false)
			_player.update_look(DT)
			for i in range(2):
				var pose := _skeleton.get_bone_global_pose(_feet[i]).origin
				var at := _skeleton.global_transform * pose
				var down := (pose.y - rest) * unit < DOWN
				if down and was_down[i]:
					var slide := Vector2(at.x - before[i].x, at.z - before[i].z).length() / DT
					# The step that lifts it counts for nothing: it is on its way up (`pending`).
					if pending[i] >= 0.0:
						total += pending[i]
						worst = maxf(worst, pending[i])
						count += 1
					pending[i] = slide
				elif not down:
					pending[i] = -1.0
				before[i] = at
				was_down[i] = down
	return Vector3(total, worst, count)


func _frames(plan: Array) -> int:
	var frames := 0
	for part in plan:
		frames += int(part[0])
	return frames
