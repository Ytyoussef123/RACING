class_name CelebrationCamera
extends RefCounted
## The camera of a goal celebration (look only): from its place high on the side it comes down in one move to a
## few meters in front of the scorer, as high as his belt, and turns slowly around him. It waits near the place where he will
## stop, so that he runs toward it. When his teammates hold him it goes back a little to show them all, and when they leave it
## goes up again to the camera of the match. MatchCamera calls it. Numbers: data/config/camera.json, "party".

## Where it stands, seen from what it looks at: radians from the near side of the court (+z), + to the right of the picture.
var yaw: float = 0.0
## How much it is down there, 0 (the match camera) to 1.
var near: float = 0.0

var _party: GoalCelebration
var _court: CourtData
var _time: float = 0.0
## Where he will be when he has stopped, how far the camera is from what it looks at.
var _end: Vector3
var _far: float
var _at: Vector3
var _glide: Vector3 = Vector3.ZERO
var _drift: float = 1.0


func _init(party: GoalCelebration, court: CourtData) -> void:
	_party = party
	_court = court
	_end = party.end_place()
	_far = _n("distance", 3.6)
	_at = _chest(1.0)
	yaw = _best_yaw(party.end_facing())
	# It turns toward the middle of the near side, where there is the most to see behind him.
	_drift = -1.0 if yaw > 0.0 else 1.0
	_party.seen_from = Vector3(sin(yaw), 0.0, cos(yaw))


## Moves on by `delta`. `eye`, `look`, `fov`: the match camera now. Returns the same three for the picture.
func follow(delta: float, part: float, eye: Vector3, look: Vector3, fov: float) -> Array:
	_time += delta
	var leaving := _party.stage == GoalCelebration.Stage.LEAVE
	var goal := 0.0 if leaving or _time < _n("starts", 0.45) else 1.0
	near = move_toward(near, goal, delta / maxf(0.1, _n("up_seconds", 1.6) if leaving else _n("down_seconds", 1.7)))
	var held := _party.held()
	var moved := MatchCamera.glide(_at, _glide, _chest(part), 0.0, _n("look_seconds", 0.35), delta)
	_at = moved[0]
	_glide = moved[1]
	var wide := lerpf(_n("distance", 3.6), _n("group_distance", 4.4), smoothstep(0.0, 1.0, held))
	_far = lerpf(_far, wide, 1.0 - exp(-_n("distance_rate", 2.2) * delta))
	if near >= 1.0 and not leaving:
		yaw += _drift * deg_to_rad(_n("turn_degrees", 5.0)) * delta
		_end = _end.lerp(Vector3(_at.x, 0.0, _at.z), 1.0 - exp(-_n("follow_rate", 2.0) * delta))
	var w := ease_both(near)
	var there := _inside(_end + Vector3(sin(yaw), 0.0, cos(yaw)) * _far + Vector3.UP * _n("height", 1.05))
	if w <= 0.0:
		return [eye, look, fov]
	var to := look.lerp(_at, smoothstep(0.0, 0.75, near))
	# Around what it looks at: its distance, its height and its side change together, so it comes down in a curve.
	var a := eye - to
	var b := there - to
	var far := exp(lerpf(log(maxf(0.5, a.length())), log(maxf(0.5, b.length())), w))
	var up := lerpf(asin(clampf(a.y / maxf(0.01, a.length()), -1.0, 1.0)), asin(clampf(b.y / maxf(0.01, b.length()), -1.0, 1.0)), w)
	var side := lerp_angle(atan2(a.x, a.z), atan2(b.x, b.z), w)
	var from := to + Vector3(sin(side) * cos(up), sin(up), cos(side) * cos(up)) * far
	return [from, to, lerpf(fov, _n("fov", 32.0), w)]


## What it looks at: his chest, or the middle of those who hold him.
func _chest(part: float) -> Vector3:
	var at := _party.middle(part)
	at.y = maxf(_n("look_lowest", 0.8), _party.neck_height() * _n("look_share", 0.86))
	return at


## Slow at both ends.
static func ease_both(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)


## The side to stand on: a little beside where he looks at the end, on the near half of the court, inside it, with nobody in between.
func _best_yaw(facing: Vector3) -> float:
	var ahead := atan2(facing.x, facing.z)
	var best := 0.0
	var least := INF
	var off := _n("beside_degrees", 18.0)
	for i in range(-18, 19):
		var way := deg_to_rad(i * 5.0)
		var spot := _end + Vector3(sin(way), 0.0, cos(way)) * _n("distance", 3.6)
		var cost := absf(absf(rad_to_deg(angle_difference(way, ahead))) - off) / 30.0
		cost += maxf(0.0, absf(rad_to_deg(way)) - _n("side_most_degrees", 60.0)) * 0.1
		cost += spot.distance_to(_inside(spot)) * _n("wall_cost", 2.0)
		for p in _party.keepers():
			cost += _n("keeper_cost", 2.0) * maxf(_in_the_way(spot, p.position), _in_the_way(_end + (spot - _end) * 1.4, p.position))
		if cost < least:
			least = cost
			best = way
	return best


## How much a man who stands at `at` hides the scorer from a camera at `spot` (0..1): the keepers stay where they are.
func _in_the_way(spot: Vector3, at: Vector3) -> float:
	var to := _end - spot
	var man := Vector3(at.x, 0.0, at.z) - Vector3(spot.x, 0.0, spot.z)
	if man.length() > to.length() * 0.9:
		return 0.0
	return 1.0 if man.length() < 0.8 else 1.0 - smoothstep(32.0, 50.0, rad_to_deg(Vector3(to.x, 0.0, to.z).angle_to(man)))


func _inside(spot: Vector3) -> Vector3:
	var room := _n("wall_room", 0.6)
	return Vector3(clampf(spot.x, room - _court.half_length, _court.half_length - room), spot.y, clampf(spot.z, room - _court.half_width, _court.half_width - room))


static func _n(key: String, fallback: float) -> float:
	return float((Config.get_value("camera", "party", {}) as Dictionary).get(key, fallback))
