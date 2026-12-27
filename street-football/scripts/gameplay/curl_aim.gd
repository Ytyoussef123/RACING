class_name CurlAim
extends RefCounted
## Finds the kick of a curled shot (ShotTypes.curl): the direction and the lift that bring the ball to `target` on the
## goal line at this speed and spin. Tried on simulated flights (no walls): each try turns the kick by the angle it
## missed by, seen from the ball, and lifts it by the height it lacked.

const SIM_STEP := 1.0 / 60.0
const SIM_FRAMES := 180
const TRIES := 6


## {"way": Vector3 (flat, length 1), "lift": m/s}. `lift`: a first guess.
static func solve(from: Vector3, target: Vector3, speed: float, lift: float, spin: float) -> Dictionary:
	var to := Steering.flat(target - from)
	var way := to.normalized()
	for i in range(TRIES):
		var hit := crossing(from, way * speed + Vector3.UP * lift, spin, target.x)
		var at: Vector3 = hit["at"]
		if at == Vector3.INF:
			# It bends away before the line: aimed less wide.
			way = way.slerp(to.normalized(), 0.5).normalized()
			continue
		var there := Steering.flat(at - from)
		way = way.rotated(Vector3.UP, there.signed_angle_to(to, Vector3.UP))
		lift += (target.y - at.y) / maxf(0.1, float(hit["time"]))
		if absf(at.z - target.z) < 0.02 and absf(at.y - target.y) < 0.03:
			break
	return {"way": way, "lift": lift}


## Where ("at", or Vector3.INF) and when ("time") a ball kicked from `from` crosses x = goal_x.
static func crossing(from: Vector3, kick_velocity: Vector3, spin: float, goal_x: float) -> Dictionary:
	var sim := BallPhysics.new()
	sim.place(from)
	sim.kick(kick_velocity, spin)
	var side := signf(goal_x - from.x)
	var previous := sim.position
	for i in range(SIM_FRAMES):
		sim.step(SIM_STEP)
		if (sim.position.x - goal_x) * side >= 0.0:
			var t := (goal_x - previous.x) / maxf(0.0001, absf(sim.position.x - previous.x)) * side
			return {"at": previous.lerp(sim.position, clampf(t, 0.0, 1.0)), "time": (i + t) * SIM_STEP}
		previous = sim.position
	return {"at": Vector3.INF, "time": 0.0}
