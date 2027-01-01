class_name PlayerFalls
extends RefCounted
## He goes down: a slide for the ball, a foul, a lost duel (Player, GetUp).

var _p: Player
var _fall_way: Vector3 = Vector3.ZERO
var _get_up: GetUp = GetUp.new()
var _slide_total: float = 1.0
var _slide_dir: Vector3 = Vector3.RIGHT
var _slide_speed: float = 0.0


func _init(who: Player) -> void:
	_p = who


## Starts a slide (tackle): `seconds` long, from `speed` m/s down to a stop, the way he runs or faces.
func start_slide(seconds: float, speed: float) -> void:
	var way := Vector3(_p.motion.velocity.x, 0.0, _p.motion.velocity.z)
	_slide_dir = way.normalized() if way.length() > 0.5 else _p.motion.facing
	_slide_total = maxf(0.05, seconds)
	_p.slide_time = _slide_total
	_slide_speed = speed
	_p.slide_judged = false
	_p.slide_wins = null
	_p.slide_took = -1.0


## Brought down (Fouls): `forward` on his hands and chest, else on his back; he stays on the ground
## `longer` seconds more when he is hurt.
func fall(forward: bool, side: float, longer: float) -> void:
	_go_down("fall" if forward else "fall_back", side, longer)


## Off his feet in a fair duel (BodyDuel): he goes down the way he runs and is soon up again.
func stumble_down() -> void:
	_go_down("fall_light", 1.0, 0.0)


func _go_down(movement: String, side: float, longer: float) -> void:
	_p.slide_time = 0.0
	_p.tackle_pending = false
	_p.slide_wins = null
	_p.roulette.cancel()
	_p.trick.cancel()
	_p.handling.reset()
	var clip := GetUp.clip(_p, movement, longer > 0.0)
	_get_up.stop()
	if not clip.is_empty():
		if movement == "fall_light":
			side = GetUp.side(_p)
		_p.face_now(_get_up.begin(clip, _p.motion.facing, side, _p._animator.model.recordings.size_for(_p._animator.model, clip) * _p._body.scale.y))
	_p.animate(movement, side, 0.0, 0.0, clip)
	_p._animator.hold_left = longer
	# He can walk again a moment before the movement ends.
	_p.down_time = _p._animator.action_duration + longer - 0.3
	_fall_way = Steering.flat(_p.motion.velocity).limit_length(float(Config.get_value("player", "fall_max_speed", 4.0)))
