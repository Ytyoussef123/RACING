class_name RoomTape
extends RefCounted
## A situation played once by the real game code and kept picture by picture (GoalTape: the bodies and the ball as drawn), with what the
## marks of the test room need about the man it is about. Any picture can be shown again, at any speed, forward or back.

const DT := 1.0 / 60.0
## How far ahead the way of the ball is foreseen (pictures).
const AHEAD := 90
## The pictures on each side in which his weight speeds up or turns (0.13 s).
const PULL := 8

## The joints kept of each picture (PoseFaults).
const JOINTS: Array[String] = ["Hips", "Spine1", "Neck", "Head", "LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand",
	"LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]

var man: Player
var ctx: MatchContext
var ball: Ball
var watch: MoveWatch
## Per picture: {"speed", "asked", "facing", "weight" (world), "pull" (m/s2), "balance" (his balance point), "soles", "ball", "ball_goes", "spin", "held", "move", "why"...}.
var facts: Array[Dictionary] = []
## Per picture, each foot: SoleMarks.judge.
var feet: Array = []
var floor_at: float = 0.0
var _tape: GoalTape
var _weight: BodyWeight
var _soles: SoleMarks


func _init(star: Player, players: Array[Player], the_ball: Ball, context: MatchContext, pictures: int) -> void:
	man = star
	ctx = context
	ball = the_ball
	_tape = GoalTape.new(players, ball, (pictures + 2) * DT)
	watch = MoveWatch.new(star)
	var model := star.body_shown()
	_weight = BodyWeight.new(model._skeleton, model._bones)
	_soles = SoleMarks.new(model._skeleton, model._bones)
	floor_at = star.global_position.y


func write() -> void:
	_tape.write(facts.size() * DT)
	watch.see(ctx, DT)
	var physics := ball.physics
	var goal := Vector3(man.intent.move.x, 0.0, man.intent.move.z)
	facts.append({"place": man.position, "speed": man.motion.velocity, "asked": goal.normalized() * man.motion.goal_speed(), "facing": man.motion.facing,
		"weight": _weight.middle(), "joints": _joints(), "act": man._animator.action, "soles": _soles.places(), "ball": physics.position, "ball_goes": physics.velocity, "spin": physics.spin,
		"held": physics.controlled or physics.in_net, "drawn": physics.shown(1.0), "hit": physics.last_hit, "slows": _slowed(), "move": watch.move, "words": watch.words()})


func _joints() -> Array[Vector3]:
	var model := man.body_shown()
	var all: Array[Vector3] = []
	for joint in JOINTS:
		all.append(model._skeleton.global_transform * model._skeleton.get_bone_global_pose(model._bones[joint]).origin)
	return all


## A man who dribbles it: his ball rolls slower than a free one (Dribbling), m/s in a second.
func _slowed() -> float:
	var holder := ctx.possession.holder
	return holder.handling.dribbling._slows if holder != null and holder.handling.dribbling.active else 0.0


## Once it is played to its end.
func finish() -> void:
	feet = SoleMarks.judge(facts.map(func(f: Dictionary) -> Array: return f["soles"]), floor_at, DT)
	for i in range(facts.size()):
		facts[i]["pull"] = _pull(i)
		facts[i]["balance"] = BodyWeight.balance(facts[i]["weight"], facts[i]["pull"], floor_at)


## How his weight speeds up, brakes or turns around picture `i` (m/s2, flat): the bend of its way over PULL pictures on each side.
func _pull(i: int) -> Vector3:
	var n := mini(PULL, mini(i, facts.size() - 1 - i))
	if n < 3:
		return Vector3.ZERO
	var here: Vector3 = facts[i]["weight"]
	var sum := Vector3.ZERO
	var whole := 0.0
	for k in range(-n, n + 1):
		# The curve through them (least squares): how much it bends is worth more far from the middle.
		var much := float(k * k) - float(n * (n + 1)) / 3.0
		sum += ((facts[i + k]["weight"] as Vector3) - here) * much
		whole += much * float(k * k) * 0.5
	var bend := sum / maxf(0.001, whole) / (DT * DT)
	return Vector3(bend.x, 0.0, bend.z)


## How far the balance point of a man who moves is outside what he stands on at that picture (m; INF: no foot on the ground).
func tips(i: int) -> float:
	return BodyWeight.outside(facts[i]["balance"], SoleMarks.stands_on(facts[i]["soles"], floor_at))


func size() -> int:
	return facts.size()


## Draws picture number `i` again.
func show(i: int) -> void:
	_tape.rewind()
	_tape.show(i * DT + 0.0001, 0.0)


## How far his balance point is outside his soles at that picture (m; INF: no foot on the ground).
func outside(i: int) -> float:
	return BodyWeight.outside(facts[i]["weight"], SoleMarks.stands_on(facts[i]["soles"], floor_at))


## Where the ball will go from that picture on, if nobody touches it: [places, the pictures in which it hits something].
func ball_way(i: int, pictures: int = AHEAD) -> Array:
	var now := facts[i]
	var twin := ball.physics.copy()
	twin.place(now["ball"])
	twin.velocity = now["ball_goes"]
	twin.spin = now["spin"]
	var places: Array[Vector3] = [now["ball"]]
	var hits: Array[int] = []
	for k in range(pictures):
		twin.last_hit = ""
		twin.last_hit_speed = 0.0
		twin.step(DT)
		var flat := Vector3(twin.velocity.x, 0.0, twin.velocity.z)
		if float(now["slows"]) > 0.0 and twin.is_on_ground():
			flat = flat.move_toward(Vector3.ZERO, float(now["slows"]) * DT)
			twin.velocity = Vector3(flat.x, twin.velocity.y, flat.z)
		CourtBounds.resolve(twin, ctx.court)
		if not twin.last_hit.is_empty():
			hits.append(k + 1)
		places.append(twin.position)
		if twin.in_net:
			break
	return [places, hits]
