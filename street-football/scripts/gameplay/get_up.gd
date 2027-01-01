class_name GetUp
extends RefCounted
## The user's way of getting back up after a fall, from his Mixamo files "Standing Up 2" and "Standing Up 3" on his own man: on one
## hip with both hands on the ground he pushes himself up, walks his feet under him and stands, a quarter turn from the way he
## fell. Each fall of the game is joined to it in one movement (tools/players/get_up.py): on his belly he comes up on his right hip,
## on his back he rolls onto his left one; mirrored, on the other one. A player who is hurt, and one duel in a few, still gets up
## as before (over a knee): new movements are extra.
## He really goes where his hands take him: his place follows his hips over the ground (`step`), so that hands and feet stay where
## they are. How long he is out of play is as before (fall_light), or ends with the whistle (fouls).
## Numbers: data/config/animation.json (get_up); the movements: data/config/body.json (model_clips, <fall>_up).

## The movement for each fall (action): its name with this behind.
const UP := "_up"

var _clip: String = ""
var _time: float = 0.0
var _at: Vector3 = Vector3.ZERO
var _yaw: float = 0.0
var _side: float = 1.0
var _size: float = 1.0


## The movement he plays for the fall `action` ("": the fall made before).
static func clip(p: Player, action: String, hurt: bool) -> String:
	var name := action + UP
	if hurt or not (_n("falls", []) as Array).has(action) or not p.acts.has_movement(name):
		return ""
	if action == "fall_light" and p.team != null:
		p.team.falls += 1
		var every := int(_n("old_every", 3))
		if every > 0 and p.team.falls % every == 0:
			return ""
	return name


static func playing(a: PlayerAnimator) -> bool:
	return a.clip.ends_with(UP) and not a.action.is_empty()


## The side he comes up on after a fall in a duel: the one from which he ends looking toward the ball.
static func side(p: Player) -> float:
	if p.ball == null:
		return 1.0
	var to := Steering.flat(p.ball.position - p.position)
	return 1.0 if p.motion.facing.cross(to).y >= 0.0 else -1.0


## He begins: returns the way he will look once he is up. The movement is recorded from there: he falls the way he faces now.
func begin(which: String, way: Vector3, new_side: float, size: float) -> Vector3:
	_clip = which
	_time = 0.0
	_side = new_side
	_size = size
	_yaw = atan2(way.x, way.z) - deg_to_rad(float((_n("turns", {}) as Dictionary).get(which, 0.0))) * new_side
	_at = _place(_moment(which, 0.0))
	return Vector3(sin(_yaw), 0.0, cos(_yaw))


func stop() -> void:
	_clip = ""


## How far his hips go over the ground in this step of the game (world, flat).
func step(delta: float) -> Vector3:
	if _clip.is_empty():
		return Vector3.ZERO
	_time += delta
	var before := _at
	_at = _place(_moment(_clip, _time))
	if _moment(_clip, _time) >= _ends(_clip):
		_clip = ""
	return _at - before


## Every picture while it plays, before the pose: he stands or runs on from the pose he is in once he is up.
static func update(a: PlayerAnimator, model: ModelBody, velocity: Vector3) -> void:
	if not playing(a):
		return
	a.action_duration = 9.0
	var speed := Vector2(velocity.x, velocity.z).length()
	var at := _moment(a.clip, a.action_time)
	var runs := smoothstep(0.3, float(_n("runs_on", 1.5)), speed) if stands(a) else 0.0
	if at < lerpf(_ends(a.clip), _ends(a.clip) - float(_n("runs_sooner", 0.2)), runs):
		return
	a.action = ""
	a.joins(-lerpf(float(_n("ends_seconds", 0.45)), float(_n("ends_runs_seconds", 0.28)), runs))
	if speed > 0.2:
		model.stride.meet_stride(model, velocity.normalized(), 1.0 / 60.0)


## Both his feet are on the ground and stay there.
static func stands(a: PlayerAnimator) -> bool:
	return _moment(a.clip, a.action_time) > _ends(a.clip) - float(_n("stands_before", 0.38))


static func _setup(which: String) -> Dictionary:
	return (Config.get_value("body", "model_clips", {}) as Dictionary)[which]


static func _moment(which: String, time: float) -> float:
	return PoseMix._clock_at(_setup(which)["clock"], time)


static func _ends(which: String) -> float:
	return float((_setup(which)["clock"] as Array)[-1][1])


func _place(moment: float) -> Vector3:
	var at := _path(_clip, moment)
	return Basis(Vector3.UP, _yaw) * Vector3(at.x * _side, 0.0, at.y) * _size


## The way of the hips over the ground in each movement, 60 places a second.
static var _paths: Dictionary = {}


static func _path(which: String, moment: float) -> Vector2:
	if not _paths.has(which):
		var setup := _setup(which)
		var anim := ModelLibrary.animation_named(str(setup["scene"]), str(setup["anim"]))
		var way: Array[Vector2] = []
		for track in range(anim.get_track_count()):
			if anim.track_get_type(track) == Animation.TYPE_POSITION_3D and str(anim.track_get_path(track)).ends_with("Hips"):
				for k in range(int(anim.length * 60.0) + 1):
					var there := anim.position_track_interpolate(track, k / 60.0)
					way.append(Vector2(there.x, there.z))
		_paths[which] = way
	var path: Array = _paths[which]
	var t := clampf(moment * 60.0, 0.0, path.size() - 1.001)
	return (path[int(t)] as Vector2).lerp(path[int(t) + 1], t - floorf(t))


static func _n(key: String, fallback: Variant) -> Variant:
	return (Config.get_value("animation", "get_up", {}) as Dictionary).get(key, fallback)
