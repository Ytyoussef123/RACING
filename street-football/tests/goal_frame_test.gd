extends Node
## Headless checks of the posts and the bar against hard shots, run by CI:
##   godot --headless --path street-football res://tests/goal_frame_test.tscn
## A shot of 26 m/s goes 43 cm in a step, a post with the ball around it is 30 cm wide: looked at only where a step ends, two
## shots in three went through it. Prints "GOAL FRAME TESTS DONE: N failure(s)".

const DT := 1.0 / 60.0
const SPEEDS: Array[float] = [12.0, 18.0, 22.0, 26.0]
## Moments of the step at which the ball comes to the frame.
const MOMENTS := 200
const RANDOM_SHOTS := 1500

var _failures := 0


func _ready() -> void:
	for name: String in ["cage_concrete", "open_lot"]:
		var court := CourtData.load_court(name)
		for speed in SPEEDS:
			for z: float in [-1.0, 1.0]:
				for inside: float in [0.0, 0.08, 0.12]:
					_shots(court, name, speed, Vector3(0.0, 0.6, z * (court.half_goal_width - inside)), "post")
			for under: float in [0.0, 0.08]:
				_shots(court, name, speed, Vector3(0.0, court.goal_height - under, 0.3), "bar")
		_random_shots(court, name)
	_stays_in_the_goal()
	_hit_is_heard()
	print("GOAL FRAME TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", test_name)
	else:
		_failures += 1
		print("TEST FAIL ", test_name, " ", detail)


## Straight at a place of the frame, each time a little sooner in the step: every one of them comes back off it.
func _shots(court: CourtData, court_name: String, speed: float, at: Vector3, what: String) -> void:
	var through := 0
	for k in range(MOMENTS):
		var ball := BallPhysics.new()
		var away := 1.0 + k / float(MOMENTS) * speed * DT
		ball.place(Vector3(court.half_length - away, at.y, at.z))
		# Its fall until there is taken back, so that it comes at the height asked for.
		ball.velocity = Vector3(speed, 0.5 * 9.81 * away / speed, 0.0)
		var met := false
		for i in range(20):
			ball.last_hit = ""
			ball.step(DT)
			CourtBounds.resolve(ball, court)
			if ball.last_hit == "post":
				met = true
				break
		if not met:
			through += 1
	_check("%s at %.0f m/s, %s %.2f: none goes through" % [what, speed, court_name, at.z if what == "post" else at.y],
		through == 0, "%d of %d went through" % [through, MOMENTS])


## Shots from everywhere, with and without curve: no step's way goes through a post or the bar.
func _random_shots(court: CourtData, court_name: String) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var steps := 0
	var hits := 0
	for k in range(RANDOM_SHOTS):
		var side := 1.0 if k % 2 == 0 else -1.0
		var from := Vector3(side * (court.half_length - random.randf_range(1.0, 14.0)), random.randf_range(0.11, 0.3), random.randf_range(-9.0, 9.0))
		var to := Vector3(side * court.half_length, random.randf_range(0.11, 1.9),
			(1.0 if random.randf() < 0.5 else -1.0) * (court.half_goal_width + random.randf_range(-0.25, 0.25)))
		if random.randf() < 0.4:
			to.y = court.goal_height + random.randf_range(-0.25, 0.25)
			to.z = random.randf_range(-1.4, 1.4)
		var seconds := Vector2(to.x - from.x, to.z - from.z).length() / random.randf_range(4.0, 34.0)
		var ball := BallPhysics.new()
		ball.place(from)
		ball.kick((to - from) / seconds + Vector3.UP * 0.5 * 9.81 * seconds, random.randf_range(-1.0, 1.0))
		for i in range(90):
			var was := ball.position
			ball.last_hit = ""
			ball.step(DT)
			CourtBounds.resolve(ball, court)
			if ball.last_hit == "post":
				hits += 1
			if ball.in_net:
				break
			# A ball squeezed between the end wall and a post may leave it along the wall: it never goes in that way.
			if absf(ball.position.x) > court.half_length and absf(was.x) < court.half_length and _deep(was, ball.position, court, side) > 0.02:
				steps += 1
	_check("%d shots from everywhere, %s: none goes in through the frame" % [RANDOM_SHOTS, court_name], steps == 0 and hits > 300,
		"%d steps through it, %d hits" % [steps, hits])


## How deep the way from `a` to `b` goes into a post or the bar (m).
func _deep(a: Vector3, b: Vector3, court: CourtData, side: float) -> float:
	var reach := BallPhysics.new().radius + court.post_radius
	var near := INF
	for i in range(21):
		var p := a.lerp(b, i / 20.0)
		var x := p.x - side * court.half_length
		if p.y <= court.goal_height:
			near = minf(near, Vector2(x, absf(p.z) - court.half_goal_width).length())
		if absf(p.z) <= court.half_goal_width:
			near = minf(near, Vector2(x, p.y - court.goal_height).length())
	return reach - near


## A shot that goes in beside the post, sent outwards: the net beside it holds it, it does not come out behind the post.
func _stays_in_the_goal() -> void:
	var out := 0
	for name: String in ["cage_concrete", "open_lot"]:
		var court := CourtData.load_court(name)
		for k in range(MOMENTS):
			var ball := BallPhysics.new()
			ball.place(Vector3(court.half_length - 3.0 - k / 100.0, 0.5, 0.0))
			ball.velocity = Vector3(1.0, 0.0, (court.half_goal_width - 0.25) / (3.0 + k / 100.0)).normalized() * 26.0
			var scored := false
			for i in range(90):
				ball.step(DT)
				CourtBounds.resolve(ball, court)
				scored = scored or GoalDetector.check(ball, court) != 0
				if scored and absf(ball.position.z) > court.half_goal_width:
					out += 1
					break
	_check("a shot in beside the post stays in the goal", out == 0, "%d came out" % out)


## The ball on the post is heard as hard as it came.
func _hit_is_heard() -> void:
	var court := CourtData.load_court("cage_concrete")
	var ball := BallPhysics.new()
	ball.place(Vector3(court.half_length - 1.0, 0.5, court.half_goal_width))
	ball.velocity = Vector3(26.0, 0.0, 0.0)
	var heard := 0.0
	for i in range(10):
		ball.last_hit = ""
		ball.last_hit_speed = 0.0
		ball.step(DT)
		CourtBounds.resolve(ball, court)
		if ball.last_hit == "post":
			heard = ball.last_hit_speed
			break
	_check("a shot of 26 m/s on the post is heard as one", heard > 23.0, "%.1f m/s" % heard)
	_check("and it comes back off it", ball.velocity.x < -10.0, "%.1f m/s" % ball.velocity.x)
