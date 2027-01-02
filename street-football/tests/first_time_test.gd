extends Node
## Headless checks of a pass played first time (KickStance.soon, BallStance.first_time), run by CI:
##   godot --headless --path street-football res://tests/first_time_test.tscn
## Prints one "TEST PASS" / "TEST FAIL" line per check, then "FIRST TIME TESTS DONE: N failure(s)".

const DT := 1.0 / 60.0
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
## His hips go beside him no faster than this (m/s), and change that by no more in one picture. Before 2027-01-01: 4 to 12, and 3 to 9.
const FASTEST := 4.3
const JOLT := 3.2
## The ball is no further from his ankle or toes than this (m from its skin) as he plays it, in a pass far behind him, and on average.
const FOOT := 0.29
const FOOT_MEAN := 0.13
## The sole of the other foot is no higher than this where it is lowest (m): on the ground, or about to land.
const LANDS := 0.05

var _failures := 0


func _ready() -> void:
	var grounded := 0
	var all := 0
	var far := 0.0
	for man: String in ["man_0", "body_1"]:
		for from: float in [15.0, -40.0, 70.0]:
			for to: float in [-100.0, 80.0]:
				var r := _plays(man, from, to)
				var what := "%s, the ball from %d, to %d" % [man, int(from), int(to)]
				if not r["kicked"] or r["lead"] > 0.16:
					_check(what + ": he plays it first time", false, "%s, %.2f s before it" % [r["kicked"], r["lead"]])
					continue
				print("FIRST TIME %s: hips beside him %.1f m/s, jolt %.1f, foot %.2f m from the ball, the other one %.2f m high, %.2f s before it" % [what, r["fastest"], r["jolt"], r["foot"], r["stands"], r["lead"]])
				_check(what + ": his hips do not slip aside", r["fastest"] < FASTEST and r["jolt"] < JOLT, "%.1f m/s, jolt %.1f" % [r["fastest"], r["jolt"]])
				_check(what + ": his foot is at the ball", r["foot"] < FOOT, "%.2f m" % r["foot"])
				all += 1
				far += r["foot"]
				grounded += 1 if r["stands"] < LANDS else 0
	# Where his stride is when the ball comes is luck: from nearer and from further away too.
	for away: float in [6.5, 7.5, 9.5, 10.5]:
		for from: float in [15.0, -40.0, 70.0]:
			for to: float in [-100.0, 80.0]:
				var r := _plays("man_0", from, to, away)
				if r["kicked"] and r["lead"] <= 0.16:
					all += 1
					far += r["foot"]
					grounded += 1 if r["stands"] < LANDS else 0
	_check("his foot is at the ball", far / maxi(1, all) < FOOT_MEAN, "%.2f m on average" % (far / maxi(1, all)))
	# 10 of 24 until stage 6: it went on with his stride. Now it stays, or lands where his stride takes it (KickStance._in_his_step). Six of these are
	# asked as the ball is already at his foot.
	_check("the other foot stands on the ground", grounded * 3 >= all * 2, "%d of %d" % [grounded, all])
	print("FIRST TIME TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", test_name)
	else:
		_failures += 1
		print("TEST FAIL ", test_name, " ", detail)


## A pass comes to him from `from` degrees and he plays it at once to `to` degrees (0: where he looks, + to his left).
func _plays(man: String, from: float, to: float, away: float = 8.5) -> Dictionary:
	var team := Team.new()
	team.index = 0
	team.attack_sign = 1.0
	team.tuning = AiTuning.for_difficulty("normal")
	var all: Array[Player] = []
	for i in range(3):
		var one: Player = PLAYER_SCENE.instantiate()
		add_child(one)
		one.team = team
		team.players.append(one)
		all.append(one)
	var p := all[0]
	p.use_model_body("res://assets/art/players/bodies/%s.glb" % man)
	p.reset_to(Vector3.ZERO, Vector3.RIGHT)
	p.selected = true
	var came := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(from))
	var goes := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(to))
	all[1].reset_to(came * 9.0, -came)
	all[2].reset_to(goes * 8.0, -goes)
	var ctx := MatchContext.new()
	ctx.court = CourtData.load_court("cage_concrete")
	ctx.add_team(team)
	ctx.ball = BallPhysics.new()
	ctx.ball.place(came * away + Vector3.UP * float(Config.get_value("ball", "radius", 0.11)))
	ctx.possession.kicked(all[1], p, ctx.ball, "pass")
	all[1].handling.block_control(2.0)
	ctx.ball.kick(-came * 13.5, 0.0)
	var out := {"kicked": false, "lead": 9.0, "fastest": 0.0, "jolt": 0.0, "foot": 9.0, "stands": 9.0}
	var kicks := ctx.possession.kick_count
	var s: Skeleton3D = null
	var was := Vector3.INF
	var speed := Vector3.INF
	var left := 0.5
	for i in range(int(2.0 / DT)):
		var intent := PlayerIntent.new()
		if i * DT > 0.35:
			intent.move = goes
		intent.pass_pressed = absf(i * DT - 0.4) < DT * 0.6
		p.intent = intent
		if ctx.possession.kick_count == kicks:
			p.intent = ReceiveAssist.apply(p, intent, ctx)
		for one in all:
			one.move(DT, ctx.court, ctx.possession.holder == one)
			one.handling.update(DT, one, ctx)
		# The ball where his foot has just played it, before it goes.
		var there := ctx.ball.position
		ctx.ball.step(DT)
		p.update_look(DT)
		s = p._animator.model._skeleton
		var hips := _flat(_at(p, "Hips") - p.position)
		if was != Vector3.INF and i * DT > 0.3:
			var now := (hips - was) / DT
			out["fastest"] = maxf(out["fastest"], now.length())
			if speed != Vector3.INF:
				out["jolt"] = maxf(out["jolt"], (now - speed).length())
			speed = now
		was = hips
		if ctx.possession.kick_count > kicks and not out["kicked"]:
			out["kicked"] = true
			out["lead"] = p._animator.lead
			var kicker := "Left" if _near(p, "Left", there) < _near(p, "Right", there) else "Right"
			out["foot"] = _near(p, kicker, there) - 0.11
			out["stands"] = _under(p, 1 if kicker == "Left" else 0)
		if out["kicked"]:
			left -= DT
			if left <= 0.0:
				break
	for one in all:
		one.free()
	return out


func _at(p: Player, bone: String) -> Vector3:
	var s: Skeleton3D = p._animator.model._skeleton
	return s.global_transform * s.get_bone_global_pose(p._animator.model._bones[bone]).origin


## How high the sole of that foot (0 left, 1 right) is, where it is lowest: its heel lands before its toes.
func _under(p: Player, i: int) -> float:
	var low := INF
	for part: Array in p.shape().leg(i).slice(0, 2):
		low = minf(low, minf((part[0] as Vector3).y - float(part[2]), (part[1] as Vector3).y - float(part[3])))
	return low


func _near(p: Player, side: String, ball: Vector3) -> float:
	return minf(_at(p, side + "Foot").distance_to(ball), _at(p, side + "ToeBase").distance_to(ball))


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
