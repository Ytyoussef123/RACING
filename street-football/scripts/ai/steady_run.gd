class_name SteadyRun
extends RefCounted
## Keeps the AI players from changing their mind all the time: a player's spot glides instead of
## jumping, once there he stays until it is clearly somewhere else, a sprint lasts a moment, and he
## does not swing his run around from one frame to the next.
## Numbers: data/config/ai.json (steady_*).


## The spot he goes to, following `wanted` smoothly; a spot far from the last one (a new job, the
## ball changed sides) is taken at once.
static func spot(player: Player, wanted: Vector3, delta: float) -> Vector3:
	var state := player.ai
	if not state.has_spot or state.spot.distance_to(wanted) > Steering.num("steady_spot_jump", 5.0):
		state.spot = wanted
		state.has_spot = true
	else:
		state.spot = state.spot.lerp(wanted, 1.0 - exp(-Steering.num("steady_spot_rate", 4.0) * delta))
	return state.spot


## Runs to a spot like Steering.seek, but stops there: he goes again only when it is more than
## steady_leave_distance away.
static func seek(player: Player, target: Vector3) -> PlayerIntent:
	var state := player.ai
	var d := player.flat_distance_to(target)
	if state.arrived and d < Steering.num("steady_leave_distance", 1.0):
		return PlayerIntent.new()
	state.arrived = d < Steering.num("steady_arrive_distance", 0.3)
	if state.arrived:
		return PlayerIntent.new()
	var intent := Steering.seek(player, target)
	# A few steps to make: he walks or jogs there, he does not dash and brake.
	intent.move *= clampf(d / Steering.num("steady_pace_distance", 5.0), Steering.num("steady_pace_min", 0.35), 1.0)
	return intent


## Last touch on an outfield player's intent: a sprint started or stopped lasts a moment
## (steady_sprint_on / _off seconds), and his direction turns at most steady_turn_degrees a second.
## An intent with a kick or a skill keeps its aim.
static func apply(player: Player, intent: PlayerIntent, delta: float) -> void:
	var state := player.ai
	state.sprint_clock += delta
	var length := intent.move.length()
	if intent.shoot_held or intent.pass_pressed or intent.through_pressed or intent.skill != Vector3.ZERO \
			or intent.pass_lofted or intent.through_lofted or length < 0.05:
		state.heading = Vector3.ZERO
		return
	if intent.sprint != state.sprinting:
		var least := Steering.num("steady_sprint_on", 0.8) if state.sprinting else Steering.num("steady_sprint_off", 0.5)
		if state.sprint_clock < least and length > 0.9:
			intent.sprint = state.sprinting
		else:
			state.sprinting = intent.sprint
			state.sprint_clock = 0.0
	var wanted := intent.move / length
	if state.heading != Vector3.ZERO:
		var most := deg_to_rad(Steering.num("steady_turn_degrees", 400.0)) * delta
		var angle := state.heading.signed_angle_to(wanted, Vector3.UP)
		if absf(angle) > most:
			wanted = state.heading.rotated(Vector3.UP, signf(angle) * most)
	state.heading = wanted
	intent.move = wanted * length
