class_name CourtBounds
extends RefCounted
## Keeps the ball in the court: side and end walls (cage courts), goal posts, crossbar and nets.
## On open courts (no walls) it reports when the ball leaves the court.
## Restitution values come from data/config/ball.json.

enum Event { NONE, OUT }

## Nearer than this (m) to what the posts can touch, everything is looked at (numerical tolerance, not a gameplay value).
const CLEAR := 0.01


static func resolve(ball: BallPhysics, court: CourtData) -> Event:
	if not ball.in_net and maxf(absf(ball.position.x), absf(ball.before.x)) < court.half_length - ball.radius - court.post_radius - CLEAR:
		# Between the two goals, where the ball nearly always is: no post, no net, no end wall can touch it. This is asked
		# dozens of times a step, to see where the ball will be (BallForecast).
		if absf(ball.position.z) <= court.half_width - ball.radius:
			return Event.NONE
		if court.walls:
			_bounce_off_walls(ball, court, float(Config.get_value("ball", "wall_restitution", 0.7)))
			return Event.NONE
		return Event.OUT if _is_out(ball, court) else Event.NONE
	var post_e := float(Config.get_value("ball", "post_restitution", 0.6))
	if not ball.in_net:
		_meet_goal_frame(ball, court, post_e)
	for side: float in [-1.0, 1.0]:
		_collide_posts(ball, court, side, post_e)
		_collide_crossbar(ball, court, side, post_e)
	# In the goal a moment ago and still behind its line: the net beside it holds it, it does not come out behind the post.
	var in_box := _in_goal_box(ball.position, court) \
			or absf(ball.position.x) > court.half_length and _in_goal_box(ball.before, court)
	if not ball.in_net and in_box and absf(ball.position.x) > court.half_length + ball.radius:
		# The whole ball is over the line: a goal. From now on the net keeps it.
		ball.in_net = true
	if ball.in_net or in_box:
		_keep_in_net(ball, court, float(Config.get_value("ball", "net_restitution", 0.15)))
		return Event.NONE
	if court.walls:
		_bounce_off_walls(ball, court, float(Config.get_value("ball", "wall_restitution", 0.7)))
		return Event.NONE
	return Event.OUT if _is_out(ball, court) else Event.NONE


## Ball center is behind a goal line, between the posts and under the crossbar.
static func _in_goal_box(p: Vector3, court: CourtData) -> bool:
	return absf(p.x) > court.half_length and absf(p.z) < court.half_goal_width and p.y < court.goal_height


## The part of the end line where the goal is open (no end wall there).
static func _in_goal_mouth(ball: BallPhysics, court: CourtData) -> bool:
	return absf(ball.position.z) < court.half_goal_width and ball.position.y < court.goal_height + ball.radius


static func _is_out(ball: BallPhysics, court: CourtData) -> bool:
	var p := ball.position
	return absf(p.z) > court.half_width + ball.radius or absf(p.x) > court.half_length + ball.radius


static func _bounce_off_walls(ball: BallPhysics, court: CourtData, e: float) -> void:
	var p := ball.position
	var v := ball.velocity
	var max_z := court.half_width - ball.radius
	if absf(p.z) > max_z:
		var sz := signf(p.z)
		p.z = sz * max_z
		if v.z * sz > 0.0:
			ball.report_hit("wall", absf(v.z))
			v.z = -v.z * e
			ball.spin *= 0.5
	var max_x := court.half_length - ball.radius
	if absf(p.x) > max_x and not _in_goal_mouth(ball, court):
		var sx := signf(p.x)
		p.x = sx * max_x
		if v.x * sx > 0.0:
			ball.report_hit("wall", absf(v.x))
			v.x = -v.x * e
			ball.spin *= 0.5
	ball.position = p
	ball.velocity = v


static func _keep_in_net(ball: BallPhysics, court: CourtData, e: float) -> void:
	var p := ball.position
	var v := ball.velocity
	var side_limit := court.half_goal_width - ball.radius
	if absf(p.z) > side_limit:
		var sz := signf(p.z)
		p.z = sz * side_limit
		if v.z * sz > 0.0:
			v.z = -v.z * e
	var back_limit := court.half_length + court.goal_depth - ball.radius
	if absf(p.x) > back_limit:
		var sx := signf(p.x)
		p.x = sx * back_limit
		if v.x * sx > 0.0:
			ball.report_hit("net", absf(v.x))
			v.x = -v.x * e
	var roof := court.goal_height - ball.radius
	if p.y > roof:
		p.y = roof
		if v.y > 0.0:
			v.y = -v.y * e
	if ball.in_net:
		# The net takes the speed of the ball, which drops and stays in the goal: it never rolls back
		# out over the line, even with spin (user, 0.9.18 test).
		var front := court.half_length + ball.radius
		if absf(p.x) < front:
			var sx := signf(p.x)
			p.x = sx * front
			if v.x * sx < 0.0:
				v.x = -v.x * e
		var keep := exp(-float(Config.get_value("ball", "net_drag", 5.0)) * _step_seconds())
		v.x *= keep
		v.z *= keep
	ball.spin = 0.0
	ball.position = p
	ball.velocity = v


## The fixed physics step (the net slows the ball by so much each step).
static func _step_seconds() -> float:
	return 1.0 / float(Engine.physics_ticks_per_second)


## A hard shot goes further in a step than a post is thick: looked at only where the step ends, two in three of those on the
## post went through it. The first post or bar on the way of this step stops the ball where it touches it, and it goes away
## from there in the next step, so there is a picture of the ball on the post.
static func _meet_goal_frame(ball: BallPhysics, court: CourtData, e: float) -> void:
	var from := ball.before
	var to := ball.position
	var side := signf(from.x + to.x)
	var line := side * court.half_length
	var reach := ball.radius + court.post_radius
	var first := 2.0
	var normal := Vector3.ZERO
	for post_z: float in [-court.half_goal_width, court.half_goal_width]:
		var at := _touches(Vector2(from.x - line, from.z - post_z), Vector2(to.x - line, to.z - post_z), reach)
		var place := from.lerp(to, minf(at, 1.0))
		if at < first and place.y <= court.goal_height + ball.radius:
			first = at
			normal = Vector3(place.x - line, 0.0, place.z - post_z) / reach
	var bar := _touches(Vector2(from.x - line, from.y - court.goal_height), Vector2(to.x - line, to.y - court.goal_height), reach)
	var under := from.lerp(to, minf(bar, 1.0))
	if bar < first and absf(under.z) <= court.half_goal_width:
		first = bar
		normal = Vector3(under.x - line, under.y - court.goal_height, 0.0) / reach
	if first > 1.0:
		return
	ball.position = from.lerp(to, first)
	_bounce_off_bar(ball, normal, e)


## How far along the way from `a` to `b` (0..1) it comes as near as `reach` to the middle of a bar; 2: never, or it is
## already that near, or it goes away from it.
static func _touches(a: Vector2, b: Vector2, reach: float) -> float:
	var way := b - a
	var along := a.dot(way)
	var length := way.length_squared()
	var outside := a.length_squared() - reach * reach
	if along >= 0.0 or outside < 0.0:
		return 2.0
	var root := along * along - length * outside
	if root < 0.0:
		return 2.0
	var at := (-along - sqrt(root)) / length
	return at if at <= 1.0 else 2.0


## The ball leaves a post or the bar it touches: `normal` points from the bar to the ball.
static func _bounce_off_bar(ball: BallPhysics, normal: Vector3, e: float) -> void:
	var into := ball.velocity.dot(normal)
	if into < 0.0:
		ball.report_hit("post", -into)
		ball.velocity -= (1.0 + e) * into * normal
		ball.spin = 0.0


## Posts are vertical cylinders at the two ends of each goal line.
static func _collide_posts(ball: BallPhysics, court: CourtData, side: float, e: float) -> void:
	if ball.position.y > court.goal_height + ball.radius:
		return
	for post_z: float in [-court.half_goal_width, court.half_goal_width]:
		var d := Vector2(ball.position.x - side * court.half_length, ball.position.z - post_z)
		var n := _push_direction(d, ball.radius + court.post_radius)
		if n == Vector2.ZERO:
			continue
		var min_dist := ball.radius + court.post_radius
		ball.position.x = side * court.half_length + n.x * min_dist
		ball.position.z = post_z + n.y * min_dist
		_bounce_off_bar(ball, Vector3(n.x, 0.0, n.y), e)


## The crossbar is a horizontal cylinder along z, on top of the goal.
static func _collide_crossbar(ball: BallPhysics, court: CourtData, side: float, e: float) -> void:
	if absf(ball.position.z) > court.half_goal_width:
		return
	var d := Vector2(ball.position.x - side * court.half_length, ball.position.y - court.goal_height)
	var n := _push_direction(d, ball.radius + court.post_radius)
	if n == Vector2.ZERO:
		return
	var min_dist := ball.radius + court.post_radius
	ball.position.x = side * court.half_length + n.x * min_dist
	ball.position.y = court.goal_height + n.y * min_dist
	_bounce_off_bar(ball, Vector3(n.x, n.y, 0.0), e)


## Unit vector pushing the ball away from a bar, or ZERO when they don't touch.
static func _push_direction(offset: Vector2, min_dist: float) -> Vector2:
	var dist := offset.length()
	if dist >= min_dist or dist < 0.0001:
		return Vector2.ZERO
	return offset / dist
