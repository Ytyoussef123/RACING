extends Node
## The ball stays in the goal: hundreds of goals on every court (soft, hard, from the side, rising,
## curling), each followed for as long as a celebration lasts. Run by CI:
##   godot --headless --path street-football res://tests/goal_net_test.tscn
## A goal here is found by this test itself: the whole ball goes over the line clear of the posts and the bar.

const DT := 1.0 / 60.0
## A celebration lasts 6.8 s at most.
const SECONDS := 7.0

var _failures := 0


func _ready() -> void:
	for id: String in Config.get_value("match", "courts", ["cage_concrete"]):
		_goals_on(CourtData.load_court(id), id)
	_from_outside()
	print("GOAL NET TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if not ok:
		_failures += 1
	print("TEST %s %s %s" % ["PASS" if ok else "FAIL", test_name, detail])


func _goals_on(court: CourtData, id: String) -> void:
	var goals := 0
	var missed := 0
	var back := 0
	var through := 0
	var moving := 0
	var worst := ""
	for side: float in [-1.0, 1.0]:
		for from: Vector2 in [Vector2(3.0, 0.0), Vector2(2.0, 5.0), Vector2(7.0, -7.0), Vector2(12.0, 4.0)]:
			for speed: float in [5.0, 9.0, 14.0, 20.0, 27.0, 34.0]:
				for spin: float in [-1.0, 0.0, 1.0]:
					for z: float in [-1.25, 0.0, 1.25]:
						for up: float in [0.0, 2.0, 5.0]:
							var ball := BallPhysics.new()
							ball.apply_surface(court.ball_friction_mult, court.ball_bounce_mult)
							ball.place(Vector3(side * (court.half_length - from.x), ball.radius, from.y))
							var way := Vector3(from.x * side, 0.0, z - from.y).normalized()
							ball.kick(way * speed + Vector3.UP * up, spin)
							var seen := _follow(ball, court, side)
							if not seen["goal"]:
								continue
							goals += 1
							missed += int(not seen["counted"])
							back += int(seen["back"])
							through += int(seen["through"])
							moving += int(seen["moving"])
							if worst.is_empty() and (seen["back"] or seen["through"] or not seen["counted"]):
								worst = "first: from %s speed %s spin %s to z=%s up %s" % [from, speed, spin, z, up]
	_check("%s: every ball over the line is a goal" % id, goals > 300 and missed == 0, "%d not counted of %d" % [missed, goals])
	_check("%s: no ball comes back out of the goal" % id, back == 0, "%d of %d came out. %s" % [back, goals, worst])
	_check("%s: no ball goes through the net" % id, through == 0, "%d of %d" % [through, goals])
	_check("%s: the ball lies still at the end" % id, moving == 0, "%d of %d still move" % [moving, goals])


func _follow(ball: BallPhysics, court: CourtData, side: float) -> Dictionary:
	var seen := {"goal": false, "counted": false, "back": false, "through": false, "moving": false}
	var clear := ball.radius + court.post_radius
	var over := court.half_length + ball.radius
	var after := 0.0
	var time := 0.0
	while after < SECONDS and time < 12.0:
		time += DT
		var before := ball.position
		ball.step(DT)
		var p := ball.position
		var event := CourtBounds.resolve(ball, court)
		if not seen["goal"]:
			if ball.last_hit == "wall" or ball.last_hit == "post" and before.x * side < over or event == CourtBounds.Event.OUT:
				return seen
			if before.x * side < over and p.x * side >= over:
				var at := before.lerp(p, (over - before.x * side) / (p.x * side - before.x * side))
				if absf(at.z) > court.half_goal_width - clear or at.y > court.goal_height - clear:
					return seen
				seen["goal"] = true
		if seen["goal"]:
			after += DT
			var here := ball.position
			seen["counted"] = seen["counted"] or GoalDetector.check(ball, court) != 0
			seen["back"] = seen["back"] or here.x * side < over
			seen["through"] = seen["through"] or here.x * side > court.half_length + court.goal_depth \
				or absf(here.z) > court.half_goal_width or here.y > court.goal_height
			if ball.is_on_ground() and ball.velocity.length() < 0.001:
				break
	seen["moving"] = ball.velocity.length() > 0.2
	return seen


## On a court without walls: a ball that touches the net from outside is not a goal and stays outside.
func _from_outside() -> void:
	var court := CourtData.load_court("open_lot")
	var inside := 0
	for z: float in [2.0, 3.0]:
		for speed: float in [3.0, 10.0, 25.0]:
			var ball := BallPhysics.new()
			ball.place(Vector3(court.half_length + 0.5, ball.radius, z))
			ball.kick(Vector3(0.0, 0.0, -speed), 0.0)
			for i in range(180):
				ball.step(DT)
				CourtBounds.resolve(ball, court)
				inside += absi(GoalDetector.check(ball, court))
	_check("the net stops a ball that comes from outside", inside == 0, "%d steps inside" % inside)
