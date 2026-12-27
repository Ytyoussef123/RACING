class_name CrossKick
extends RefCounted
## Look only: which recorded movement a lofted pass plays. On the run every one is the same movement, a
## cross or a long pass. Standing, it is a cross from the wing, near the opponents' goal and toward the middle.
## Numbers: data/config/animation.json (cross_*).


## The name of the movement (body.json model_clips) for this kick.
static func movement(player: Player, action: String, way: Vector3) -> String:
	if action != "pass_long":
		return action
	if Steering.flat(player.motion.velocity).length() >= _n("cross_stand_speed", 2.0):
		return "cross_run"
	return "cross_stand" if player.team != null and is_cross(player.position, player.team.attack_sign, way) else action


static func is_cross(from: Vector3, attack_sign: float, way: Vector3) -> bool:
	return from.x * attack_sign >= _n("cross_min_x", 7.0) and absf(from.z) >= _n("cross_min_z", 4.0) \
		and -way.z * signf(from.z) >= _n("cross_min_inward", 0.4)


## The leg of a ball crossed in the air from a wing: the outside one, whoever he is and whichever way he faces (+1 right on
## his right wing, -1 left on his left wing); 0 when it is not one. From farther back and closer in than is_cross.
static func wing_foot(player: Player, way: Vector3) -> float:
	if player.team == null or player.is_keeper:
		return 0.0
	var from := player.position
	var sign := player.team.attack_sign
	if from.x * sign < _n("cross_foot_min_x", 0.0) or absf(from.z) < _n("cross_foot_min_z", 3.0) or -way.z * signf(from.z) < _n("cross_foot_min_inward", 0.25):
		return 0.0
	return signf(from.z * sign)


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
