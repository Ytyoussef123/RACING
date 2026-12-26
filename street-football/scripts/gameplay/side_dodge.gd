class_name SideDodge
extends RefCounted
## The side dodge ("esquive"): asked with the SPRINT button (press, slide the finger left or right).
## At any speed, he leans and pushes the ball diagonally to his left or right, ahead along his run,
## and follows it: a small dribble to get past a defender in front without stopping. Anyone can do it
## (dodge_min_stars); it can fail like the other moves, but less often (dodge_success_bonus).
## The body plays the "feint" movement mirrored to that side. Numbers: data/config/skills.json (dodge_*).


## side: +1 = to his right, -1 = to his left (from where he faces).
static func play(player: Player, ctx: MatchContext, side: float) -> void:
	var facing := player.motion.facing
	var right := Vector3(-facing.z, 0.0, facing.x)
	var angle := deg_to_rad(_n("dodge_degrees", 40.0))
	var way := (facing * cos(angle) + right * side * sin(angle)).normalized()
	var run := Steering.flat(player.motion.velocity).length()
	var speed := clampf(run * _n("dodge_speed_share", 1.0) + _n("dodge_extra_speed", 1.0),
		_n("dodge_min_speed", 3.5), _n("dodge_max_speed", 8.0))
	# His run bends toward the ball's way at once (he keeps his speed): he follows it.
	var turn := deg_to_rad(_n("dodge_body_degrees", 30.0))
	var body := (facing * cos(turn) + right * side * sin(turn)).normalized()
	player.motion.facing = body
	player.motion.velocity = body * maxf(run, _n("dodge_min_run", 2.0))
	ctx.possession.kicked(player, player, ctx.ball, "skill")
	ctx.ball.kick(way * speed, 0.0)
	player.handling.block_control(_n("dodge_retake_block", 0.12))


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("skills", key, fallback))
