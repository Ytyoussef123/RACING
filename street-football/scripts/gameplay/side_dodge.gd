class_name SideDodge
extends RefCounted
## The side dodge ("esquive"): asked with the SPRINT button (press, slide the finger left or right).
## At any speed, he plants one foot wide, drops that shoulder, and the outside of the other foot pushes the ball diagonally to his
## left or right, ahead along his run; he is on his new way in two steps (TrickMove "dodge") and follows it: a small dribble to
## get past a defender in front without stopping. Anyone can do it (dodge_min_stars); it can fail like the other moves, but less
## often (dodge_success_bonus). Numbers: data/config/skills.json (dodge_*), his run and his steps: tricks.json.


## Where the ball goes. side: +1 = to his right, -1 = to his left (from where he faces).
static func way(player: Player, side: float) -> Vector3:
	var facing := player.motion.facing
	var right := Vector3(-facing.z, 0.0, facing.x)
	var angle := deg_to_rad(_n("dodge_degrees", 40.0))
	return (facing * cos(angle) + right * side * sin(angle)).normalized()


## His foot sends it (TrickMove).
static func kick(player: Player, ctx: MatchContext, to: Vector3) -> void:
	var run := Steering.flat(player.motion.velocity).length()
	var speed := clampf(run * _n("dodge_speed_share", 1.0) + _n("dodge_extra_speed", 1.0),
		_n("dodge_min_speed", 3.5), _n("dodge_max_speed", 8.0))
	ctx.possession.kicked(player, player, ctx.ball, "skill")
	ctx.ball.kick(to * speed, 0.0)
	player.handling.block_control(_n("dodge_retake_block", 0.12))


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("skills", key, fallback))
