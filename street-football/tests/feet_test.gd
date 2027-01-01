extends Node
## Headless check that the players' feet do not slide: one player walks, runs, sprints, turns, stops,
## side-steps and turns on the spot, stepped by hand at 60 Hz, from many moments of his stride. While a foot is on the ground, its speed
## over the ground is measured. Then his toes as he pushes off, and that no hand or foot jumps in sharp turns. Prints one "FEET" line per situation and
## "FEET TESTS DONE: N failure(s)".

const DT := 1.0 / 60.0
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
## A foot is on the ground when its lowest point is this close to it (m).
const DOWN := 0.03
## Largest accepted average slide of a foot on the ground (m/s), over MOMENTS moments of his stride: one moment alone
## can be better or worse by luck in sharp turns (0.06 over all since 2027-01-01, 0.23 before, 0.46 before 2026-12-28).
const MAX_SLIDE := 0.15
const MAX_SLIDE_IN_TURNS := 0.15
const MOMENTS := 20
## From the ball of his foot to the tip of his shoe (m), and the most a hand or a foot changes its speed in one picture (m/s).
const TIP := 0.07
const JOLT_MOST := 10.0
## The longest he may go without a foot on the ground in a hard turn (s): a sprinter's flight, and the step that ends it. On average over all
## the turns and the longest one (0.28 and 0.48 before OneFootDown, 2027-01-01).
const AIR_MEAN := 0.25
const AIR_MOST := 0.4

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
		if BoneNames.bare(_skeleton.get_bone_name(i)) in ["LeftToeBase", "RightToeBase"]:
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
	for pace in range(3):
		_toes(["run", "walk", "sprint"][pace], pace)
	for slow: bool in [false, true]:
		_weighs(slow)
	_carried()
	_turn_back("turn_sprint", 2)
	_turn_back("turn_run", 0)
	print("FEET TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## As he pushes off the front of his shoe stays flat on the ground: bent enough, and its tip does not go into the ground (ToeBend).
func _toes(label: String, mode: int) -> void:
	_player.reset_to(Vector3(-15.0, 0.0, 4.0), Vector3.RIGHT)
	var bent := 0.0
	var deepest := INF
	for f in range(150):
		_go(Vector3.RIGHT, mode)
		if f < 40:
			continue
		for i in range(2):
			bent = maxf(bent, rad_to_deg(_player._animator.model.corrects._toes.bend[i]))
			var toe := _skeleton.global_transform * _skeleton.get_bone_global_pose(_feet[i])
			var ahead := (toe.basis.orthonormalized() * _skeleton.get_bone_global_rest(_feet[i]).basis.orthonormalized().inverse() * Vector3.BACK).normalized()
			deepest = minf(deepest, toe.origin.y + ahead.y * TIP)
	var good := bent > 20.0 and bent < 45.0 and deepest > 0.0
	print("TOES %s: bent %.0f degrees at most, the tip %.3f m over the ground at the lowest" % [label, bent, deepest])
	_failures += 0 if good else 1
	print("TEST %s toes_%s" % ["PASS" if good else "FAIL", label])


## One foot carries him, in the hardest turns too: he does not float over the ground with both feet on their way (OneFootDown).
func _carried() -> void:
	var bones: Dictionary = _player._animator.model._blender.bones
	var parts := [bones["LeftToeBase"], bones["RightToeBase"], bones["LeftFoot"], bones["RightFoot"]]
	var longest := 0.0
	var sum := 0.0
	var turns := 0
	for mode: int in [0, 2]:
		for degrees: float in [-135.0, -90.0, 90.0, 135.0, 180.0]:
			for moment in range(0, MOMENTS, 2):
				_player.reset_to(Vector3(-12.0, 0.0, 0.0), Vector3.RIGHT)
				_player._animator.model.stride._phase = float(moment) / MOMENTS
				var air := 0.0
				var most := 0.0
				for f in range(110):
					_go(Vector3.RIGHT if f < 40 else Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(degrees)), mode)
					var low := INF
					for bone: int in parts:
						low = minf(low, (_skeleton.global_transform * _skeleton.get_bone_global_pose(bone).origin).y - (_skeleton.global_transform * Vector3(0.0, _skeleton.get_bone_global_rest(bone).origin.y, 0.0)).y)
					air = 0.0 if low < DOWN or f < 40 else air + DT
					most = maxf(most, air)
				longest = maxf(longest, most)
				sum += most
				turns += 1
	var good := longest < AIR_MOST and sum / turns < AIR_MEAN
	print("CARRIED: %d hard turns, the longest time without a foot on the ground %.2f s, %.3f s on average" % [turns, longest, sum / turns])
	_failures += 0 if good else 1
	print("TEST %s one_foot_carries_him" % ["PASS" if good else "FAIL"])


## A hand or a foot does not change its speed at once in sharp turns (FootWeight, ArmWeight), on a slow phone neither, where the movements
## are read at every other picture.
func _weighs(slow: bool) -> void:
	FrameRate.stop_watching()
	FrameRate.full_motion = not slow
	var worst := {}
	for moment in range(MOMENTS):
		_player.reset_to(Vector3(-15.0, 0.0, 4.0), Vector3.RIGHT)
		_player._animator.model.stride._phase = float(moment) / MOMENTS
		var was := {}
		for f in range(160):
			_go([Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT][f / 40], 2 if f < 80 else 0)
			for part: String in ["LeftHand", "RightHand", "LeftFoot", "RightFoot"]:
				var bones: Dictionary = _player._animator.model._blender.bones
				var at := _skeleton.global_transform * _skeleton.get_bone_global_pose(bones[part]).origin - _skeleton.global_transform * _skeleton.get_bone_global_pose(bones["Hips"]).origin
				var speed: Vector3 = (at - was[part][0]) / DT if was.has(part) else Vector3.ZERO
				if f > 20 and was.has(part):
					worst[part] = maxf(worst.get(part, 0.0), speed.distance_to(was[part][1]))
				was[part] = [at, speed]
	var most: float = worst.values().max()
	print("WEIGHS %s: %s m/s in one picture at most" % ["slow phone" if slow else "fast phone", str(worst)])
	_failures += 0 if most < JOLT_MOST else 1
	print("TEST %s weighs_%s" % ["PASS" if most < JOLT_MOST else "FAIL", "slow" if slow else "fast"])
	FrameRate.full_motion = true


func _go(move: Vector3, mode: int) -> void:
	var intent := PlayerIntent.new()
	intent.move = move
	intent.walk = mode == 1
	intent.sprint = mode == 2
	_player.intent = intent
	_player.move(DT, _court, false)
	_player.update_look(DT)


## Turning back the way he came plays the user's movement (TurnBack), and the body ends where he goes;
## going on after all, he drops it.
func _turn_back(clip: String, mode: int) -> void:
	for keeps in [true, false]:
		_player.reset_to(Vector3(-8.0, 0.0, 4.0), Vector3.RIGHT)
		_player.ball = BallPhysics.new()
		var a := _player._animator
		var frames := 0
		var most := 0.0
		for f in range(200):
			var intent := PlayerIntent.new()
			intent.move = Vector3.RIGHT if f < 80 or (not keeps and f > 90) else Vector3.LEFT
			intent.sprint = mode == 2
			_player.intent = intent
			# Low and hard only when the ball is near.
			_player.ball.place(_player.position + Vector3(0.0, 0.11, 2.0))
			_player.move(DT, _court, false)
			_player.update_look(DT)
			var off := absf(a._driver._cut.back.turn)
			most = maxf(most, off)
			if a.action == "cut" and a.clip == clip:
				frames += 1
		_player.ball = null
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
	_player._animator.model.stride._phase = moment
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
