class_name ChestDrop
extends RefCounted
## From his chest the ball drops to his foot (ChestTouch).


## It leaves his chest, a little in front of him.
func _let_fall(c: ChestTouch, player: Player, ctx: MatchContext) -> void:
	c.stage = ChestTouch.Stage.FALLS
	ctx.ball.controlled = false
	var run := Steering.flat(player.motion.velocity)
	c._drop = c.way.rotated(Vector3.UP, c._after * _n("chest_drop_share", 0.5))
	if c.legs < 0.5 and run.length() > 1.0:
		# On the run it falls in front of his next steps.
		c._drop = run.normalized()
	ctx.ball.velocity.y = -_n("chest_drop_speed", 1.9)


## Falling, it goes to the place in front of him where he will be when it is down.
func _steer_fall(c: ChestTouch, player: Player, ball: BallPhysics, delta: float) -> void:
	var fall := maxf(0.0, ball.position.y - ball.radius)
	var gravity := float(Config.get_value("ball", "gravity", 9.81))
	var down := -ball.velocity.y
	var seconds := maxf(delta, (-down + sqrt(down * down + 2.0 * gravity * fall)) / gravity)
	var near := _n("chest_drop_stay", 0.58) if player.intent.move.length() < 0.2 else _n("chest_drop_ahead", 0.7)
	var far := lerpf(_n("chest_drop_run", 0.75), near, c.legs)
	var goal := player.position + Steering.flat(player.motion.velocity) * seconds + c._drop * far
	var wanted := Steering.flat(goal - ball.position) / seconds
	var now := Steering.flat(ball.velocity)
	var change := wanted - now
	if c._since > _n("chest_ride_seconds", 0.085) + ChestTouch.STEP * 1.5:
		# On its way it only bends a little: nothing pulls a ball in the air.
		change = change.limit_length(_n("chest_drop_fix", 5.0) * delta)
	ball.velocity.x += change.x
	ball.velocity.z += change.z


## Moves the ball to `goal` in this step.
func _push(ball: BallPhysics, goal: Vector3, delta: float) -> void:
	var gravity := float(Config.get_value("ball", "gravity", 9.81))
	var drag := maxf(0.01, 1.0 - float(Config.get_value("ball", "air_drag", 0.12)) * delta)
	ball.controlled = true
	ball.velocity = (goal - ball.position) / (delta * drag) + Vector3.UP * gravity * delta


static func _n(key: String, fallback: float) -> float:
	return ChestBall.number(key, fallback)
