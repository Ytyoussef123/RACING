class_name CourtBounds
extends RefCounted
## Keeps the ball in the court: side and end walls (cage courts), goal posts, crossbar and nets.
## On open courts (no walls) it reports when the ball leaves the court.
## Restitution values come from data/config/ball.json.

enum Event { NONE, OUT }


static func resolve(ball: BallPhysics, court: CourtData) -> Event:
	ball.in_goal = _is_in_goal(ball, court)
	var post_e := float(Config.get_value("ball", "post_restitution", 0.6))
	for side: float in [-1.0, 1.0]:
		_collide_posts(ball, court, side, post_e)
		_collide_crossbar(ball, court, side, post_e)
	if ball.in_goal:
		_keep_in_net(ball, court)
		_keep_from_leaving(ball, court)
		return Event.NONE
	if court.walls:
		_bounce_off_walls(ball, court, float(Config.get_value("ball", "wall_restitution", 0.7)))
		return Event.NONE
	if _in_goal_box(ball.position, court):
		# It touches the net from outside: it stops against it.
		ball.position = ball.last_position
		ball.velocity *= -_num("net_restitution", 0.05)
		ball.spin = 0.0
	return Event.OUT if _is_out(ball, court) else Event.NONE


## True when the ball is in a goal: it went over the line between the posts and under the bar, and has not
## come back. Its place alone is not enough: a fast ball is beyond the side net or the roof after one step.
static func _is_in_goal(ball: BallPhysics, court: CourtData) -> bool:
	var beyond := absf(ball.position.x) - court.half_length
	if beyond <= 0.0:
		return false
	if ball.in_goal:
		return true
	var before := absf(ball.last_position.x) - court.half_length
	if before > 0.0:
		# Already behind the line when the step began: put there by hand (a restart, a keeper), or outside.
		return _in_goal_box(ball.last_position, court)
	var line := ball.last_position.lerp(ball.position, before / (before - beyond))
	return absf(line.z) < court.half_goal_width and line.y < court.goal_height


## Behind a goal line, between the posts and under the crossbar.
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
	# Behind the line without being in the goal: it went over the bar or beside a post.
	if absf(p.x) > max_x and (absf(p.x) > court.half_length or not _in_goal_mouth(ball, court)):
		var sx := signf(p.x)
		p.x = sx * max_x
		if v.x * sx > 0.0:
			ball.report_hit("wall", absf(v.x))
			v.x = -v.x * e
			ball.spin *= 0.5
	ball.position = p
	ball.velocity = v


## The net gives: it takes nearly all the speed of the ball into it, and holds back the ball sliding along it.
static func _keep_in_net(ball: BallPhysics, court: CourtData) -> void:
	var side_limit := court.half_goal_width - ball.radius
	var back_limit := court.half_length + court.goal_depth - ball.radius
	var p := ball.position
	if absf(p.z) > side_limit:
		_touch_net(ball, Vector3(0.0, 0.0, signf(p.z)))
	if absf(p.x) > back_limit:
		_touch_net(ball, Vector3(signf(p.x), 0.0, 0.0))
	if p.y > court.goal_height - ball.radius:
		_touch_net(ball, Vector3.UP)
	ball.position = Vector3(clampf(p.x, -back_limit, back_limit), minf(p.y, court.goal_height - ball.radius),
		clampf(p.z, -side_limit, side_limit))
	ball.spin = 0.0


## `out`: the way out through this part of the net.
static func _touch_net(ball: BallPhysics, out: Vector3) -> void:
	var into := ball.velocity.dot(out)
	if into <= 0.0:
		return
	ball.report_hit("net", into)
	var along := ball.velocity - out * into
	ball.velocity = along.move_toward(Vector3.ZERO, into * _num("net_grip", 0.5)) - out * into * _num("net_restitution", 0.05)


## Once the whole ball is over the line it stays in the goal: it never rolls toward the pitch faster than
## what stops by itself before the line (goal_hold_brake, m/s2; goal_hold_margin: how far behind it, m).
static func _keep_from_leaving(ball: BallPhysics, court: CourtData) -> void:
	var over := absf(ball.position.x) - court.half_length - ball.radius
	if over <= 0.0:
		return
	var side := signf(ball.position.x)
	var room := maxf(0.0, over - _num("goal_hold_margin", 0.2))
	var fastest := sqrt(2.0 * _num("goal_hold_brake", 1.2) * room)
	ball.velocity.x = side * maxf(ball.velocity.x * side, -fastest)


static func _num(key: String, fallback: float) -> float:
	return float(Config.get_value("ball", key, fallback))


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
		var vn := ball.velocity.x * n.x + ball.velocity.z * n.y
		if vn < 0.0:
			ball.report_hit("post", -vn)
			ball.velocity.x -= (1.0 + e) * vn * n.x
			ball.velocity.z -= (1.0 + e) * vn * n.y
			ball.spin = 0.0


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
	var vn := ball.velocity.x * n.x + ball.velocity.y * n.y
	if vn < 0.0:
		ball.report_hit("post", -vn)
		ball.velocity.x -= (1.0 + e) * vn * n.x
		ball.velocity.y -= (1.0 + e) * vn * n.y
		ball.spin = 0.0


## Unit vector pushing the ball away from a bar, or ZERO when they don't touch.
static func _push_direction(offset: Vector2, min_dist: float) -> Vector2:
	var dist := offset.length()
	if dist >= min_dist or dist < 0.0001:
		return Vector2.ZERO
	return offset / dist
