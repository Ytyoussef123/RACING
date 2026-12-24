class_name ClothSway
extends RefCounted
## Where the loose bottom of a player's shirt and shorts goes (look only): pushed back by the air when
## he runs, thrown on when he brakes or turns, then it swings back. One spring per player, the shader
## (footballer.gdshader) does the rest. Numbers: data/config/body.json (cloth_*).

## Meters, in the world.
var away: Vector3 = Vector3.ZERO
## Meters the cloth shakes in the wind of his run.
var flutter: float = 0.0
var _speed: Vector3 = Vector3.ZERO
var _last: Vector3 = Vector3.ZERO


func update(delta: float, velocity: Vector3) -> void:
	if delta <= 0.0:
		return
	var step := minf(delta, 0.033)
	var push := (velocity - _last) / delta
	_last = velocity
	var hardest := _n("cloth_push_max", 25.0)
	var goal := -velocity * _n("cloth_wind", 0.004) - push.limit_length(hardest) * _n("cloth_inertia", 0.0016)
	_speed += ((goal - away) * _n("cloth_stiffness", 160.0) - _speed * _n("cloth_damping", 9.0)) * step
	away = (away + _speed * step).limit_length(_n("cloth_reach", 0.05))
	flutter = minf(velocity.length() * _n("cloth_flutter", 0.0006), _n("cloth_flutter_max", 0.004))


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("body", key, fallback))
