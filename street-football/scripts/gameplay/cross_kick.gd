class_name CrossKick
extends RefCounted
## Look only: which recorded movement a lofted pass plays. From the wing, near the opponents' goal and
## toward the middle, it is a cross: one movement standing, another on the run.
## Numbers: data/config/animation.json (cross_*).


## The name of the movement (body.json model_clips) for this kick.
static func movement(player: Player, action: String, way: Vector3) -> String:
	if action != "pass_long" or player.team == null or not is_cross(player.position, player.team.attack_sign, way):
		return action
	return "cross_stand" if Steering.flat(player.motion.velocity).length() < _n("cross_stand_speed", 2.0) else "cross_run"


static func is_cross(from: Vector3, attack_sign: float, way: Vector3) -> bool:
	return from.x * attack_sign >= _n("cross_min_x", 7.0) and absf(from.z) >= _n("cross_min_z", 4.0) \
		and -way.z * signf(from.z) >= _n("cross_min_inward", 0.4)


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
