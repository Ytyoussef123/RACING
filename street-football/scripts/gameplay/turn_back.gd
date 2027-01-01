class_name TurnBack
extends RefCounted
## He runs and turns back the way he came (look only), with the user's two recorded movements: low and
## hard out of a sprint (turn_sprint), upright out of a run (turn_run). The recording turns round itself:
## its heading (body.json model_clips "heading") is taken out of it when it is loaded, and given back here
## to the whole body, stretched to the turn he really makes. The recording goes at the pace of the game:
## it reaches its "pivot" when his way forward is used up. The game itself has already turned him.
## Numbers: data/config/animation.json (turn_*).

const CLIPS := ["turn_sprint", "turn_run"]

## Turned from where the player faces (radians, + to his left).
var turn: float = 0.0

var _way: Vector3 = Vector3.ZERO
var _from: float = 0.0
var _total: float = PI
var _speed: float = 1.0
var _at: float = 0.0
var _clip: String = ""
## Where the recording begins this time (seconds).
var _begin: float = 0.0
## Seconds of the action when he stopped going the old way (< 0: not yet).
var _turned_at: float = -1.0


static func playing(a: PlayerAnimator) -> bool:
	return a.action == "cut" and a.clip in CLIPS


static func wants(a: PlayerAnimator, velocity: Vector3) -> bool:
	return rad_to_deg(velocity.angle_to(a.wanted)) > _n("turn_back_degrees", 130.0)


## Begins the movement (the action "cut" is already playing).
func start(a: PlayerAnimator, model: ModelBody, facing: Vector3, velocity: Vector3) -> void:
	# Low and hard only when it is needed: with the ball, or when it is near. Far from it he turns upright.
	var needed := a.has_ball or a.ball_known and a.ball_at.distance_to(model.place()) < _n("turn_hard_near", 7.0)
	var clip := "turn_sprint" if needed and velocity.length() > _n("turn_sprint_speed", 5.2) else "turn_run"
	if not model.recordings.has_clip(clip):
		return
	a.use_clip(clip)
	_clip = clip
	a.joins(-_n("turn_join_seconds", 0.16))
	_way = velocity.normalized()
	_speed = velocity.length()
	_from = atan2(facing.x, facing.z) + turn
	_total = wrapf(atan2(a.wanted.x, a.wanted.z) - _from, -PI, PI)
	_begin = float(model.recordings.setup_of(clip).get("start", 0.0))
	_from_his_stride(model)
	# The recordings turn to the left.
	a.side = 1.0 if _total >= 0.0 else -1.0
	_at = _begin
	_turned_at = -1.0


## The step he is in goes on into the turn: the recording begins at the moment where the feet are the most like his
## ("feet" of its clip: seconds, how far in front of the hips the foot that brakes is, and the other one). Right
## round, he turns to the side of the foot that comes forward.
func _from_his_stride(model: ModelBody) -> void:
	var place := model.place()
	var ahead: Array[float] = [(model.limbs.foot_at[0] - place).dot(_way), (model.limbs.foot_at[1] - place).dot(_way)]
	var sides: Array[float] = [1.0 if _total >= 0.0 else -1.0]
	if absf(_total) > deg_to_rad(_n("turn_either_side_degrees", 155.0)):
		sides.append(-sides[0])
	var start := _begin
	var best := INF
	for side: float in sides:
		var brakes := 1 if side > 0.0 else 0
		for row: Array in model.recordings.setup_of(_clip).get("feet", []):
			var away := absf(ahead[brakes] - float(row[1])) + absf(ahead[1 - brakes] - float(row[2])) + (start - float(row[0])) * _n("turn_early_cost", 0.8)
			if away < best:
				best = away
				_begin = float(row[0])
				if signf(_total) * side < 0.0:
					_total += TAU * side


func update(delta: float, a: PlayerAnimator, model: ModelBody, facing: Vector3, velocity: Vector3) -> void:
	model.clip_at = -1.0
	if not playing(a):
		turn *= exp(-_n("turn_leave_rate", 14.0) * delta)
		return
	# He may change his mind on the way: the turn ends where he wants to go now, or where he faces if he stops.
	var to := a.wanted if a.wanted.length() > 0.3 else facing
	var side := signf(_total)
	_total = wrapf(atan2(to.x, to.z) - _from, -PI, PI)
	if _total * side < -PI * 0.5:
		# A little past half a turn: he goes on round the same side.
		_total += TAU * side
	if absf(_total) < deg_to_rad(_n("turn_give_up_degrees", 80.0)):
		# He goes on after all: his legs run again.
		a.action = ""
		a.joins(-_n("turn_give_up_seconds", 0.22))
		return
	var setup := model.recordings.setup_of(a.clip)
	var pivot := float(setup.get("pivot", 1.0))
	if _turned_at < 0.0:
		var left := velocity.dot(_way) / _speed
		_at = maxf(_at, lerpf(_begin, pivot, clampf(1.0 - left, 0.0, 1.0)))
		if left <= 0.02 or a.action_time > _n("turn_most_seconds", 0.9):
			_turned_at = a.action_time
	else:
		_at += delta * float(setup.get("rate", 1.0))
	var leaves := _n("turn_go_seconds", 0.4)
	a.action_duration = (a.action_time if _turned_at < 0.0 else _turned_at) + leaves
	model.clip_at = _at
	var shown := _from + _total * ModelLibrary.heading_at(setup["heading"], _at) / ModelLibrary.heading_at(setup["heading"], INF)
	var gap := wrapf(shown - atan2(facing.x, facing.z), -PI, PI)
	if _turned_at >= 0.0:
		gap *= 1.0 - smoothstep(0.3, 1.0, (a.action_time - _turned_at) / leaves)
	turn = gap


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
