class_name ReplayCamera
extends Camera3D
## The camera of a goal shown again (GoalReplay, look only): it stands low near the goal, like the man with a camera on his
## shoulder, and turns and zooms to keep the ball and the scorer in the picture. The whole goal is on the tape, so its way is
## worked out before the first picture, as smooth as it can be and never late. Numbers: data/config/replay.json.

## Moments of its way in a second.
const RATE := 30.0
## For the places, one of them in so many.
const EVERY := 4

## Tools: only the place so far in front of the goal line and so far from the middle of the goal (m), always.
static var only: Vector2 = Vector2.INF

var place: Vector3 = Vector3.ZERO
## How bad the best place is (tools).
var least: float = INF

var _tape: GoalTape
var _court: CourtData
var _scorer: Player
var _goal: float = 1.0
var _from: float = 0.0
var _shot: float = 0.0
var _crossed: float = 0.0
## At the end it comes back to the scorer.
var _comes_back: bool = true
## What it looks at and how wide, RATE times a second.
var _looks: PackedVector3Array = []
var _lenses: PackedFloat32Array = []
var _balls: PackedVector3Array = []
var _men: PackedVector3Array = []
## The others, looked at LOOKED times a second.
var _others: Array[PackedVector3Array] = []
## The places still to be judged.
var _places: Array[Vector3] = []


## Once the goal is on the tape: from `from` to `to` (seconds of the tape); the scorer shoots at `shot`, and the ball
## is over the line at `crossed`, in the goal of side `goal` (+1: x > 0). Then judge() until it is ready().
func plan(tape: GoalTape, court: CourtData, scorer: Player, goal: float, from: float, to: float, shot: float, crossed: float) -> void:
	_tape = tape
	_court = court
	_scorer = scorer
	_goal = goal
	_from = from
	_shot = shot
	_crossed = crossed
	_comes_back = true
	least = INF
	var middle: PackedVector3Array = []
	_balls.clear()
	_men.clear()
	_lenses.clear()
	for i in range(maxi(2, ceili((to - from) * RATE) + 1)):
		var at := from + i / RATE
		_balls.append(tape.ball_at(at))
		_men.append(tape.man_at(scorer, at) + Vector3.UP * _n("chest_height", 1.0))
		middle.append(_between(i, 1.0))
	_looks = _smooth(_smooth(middle))
	_others.clear()
	for p in tape.men():
		if p != scorer:
			var way: PackedVector3Array = []
			for i in range(0, _balls.size(), EVERY):
				way.append(tape.man_at(p, from + i / RATE))
			_others.append(way)
	_places.clear()
	var edge := court.half_width - _n("wall_room", 0.5)
	for side: float in [1.0, -1.0]:
		for out: float in Config.get_value("replay", "places_out", [6.0]):
			for beside: float in Config.get_value("replay", "places_beside", [9.0]):
				_places.append(Vector3(goal * (court.half_length - out), _n("height", 1.15), side * minf(beside, edge)))
	if only != Vector2.INF:
		_places.assign([Vector3(goal * (court.half_length - only.x), _n("height", 1.15), only.y)])


## Judges one more place (one a picture: nobody feels it). True once they all are, and its way is ready.
func judge() -> bool:
	if not _places.is_empty():
		var spot: Vector3 = _places.pop_back()
		var cost := _cost(spot)
		if cost < least:
			least = cost
			place = spot
	if _places.is_empty() and _lenses.is_empty():
		_keep_the_ball()
		_lenses = _lens()
	return not _lenses.is_empty()


## The picture of that moment.
func follow(at: float) -> void:
	var along := clampf((at - _from) * RATE, 0.0, _looks.size() - 1.0)
	var i := mini(int(along), _looks.size() - 2)
	fov = lerpf(_lenses[i], _lenses[i + 1], along - i)
	look_at_from_position(place, _looks[i].lerp(_looks[i + 1], along - i), Vector3.UP)


## How badly the goal is seen from there: men in front of the ball or of the scorer, or right before the camera; the scorer too
## near or too far, seen from behind; the mouth of the goal seen from its edge; the far side.
func _cost(spot: Vector3) -> float:
	var sum := 0.0
	var weights := 0.0
	var biggest := 0.0
	var k := 0
	for i in range(0, _balls.size(), EVERY):
		# From just before the shot until it is in the net counts most.
		var at := _from + i / RATE
		var weight := 1.0 + _n("shot_counts", 4.0) * smoothstep(_shot - 0.6, _shot - 0.35, at) * (1.0 - smoothstep(_crossed + 0.2, _crossed + 0.45, at))
		var bad := 0.0
		for way in _others:
			bad += _hides(spot, _balls[i], way[k]) + _n("hidden_man", 0.6) * _hides(spot, _men[i], way[k])
			var fills := _fills(spot, _looks[i], way[k])
			bad += fills
			biggest = maxf(biggest, fills)
		bad += _n("too_near", 2.0) * (1.0 - smoothstep(1.5, 3.5, Vector2(_men[i].x - spot.x, _men[i].z - spot.z).length()))
		sum += bad * weight
		weights += weight
		k += 1
	# A back that fills the picture for a moment is remembered, however short.
	var cost := sum / weights + _n("big_man", 0.8) * biggest
	var shoots := _tape.man_at(_scorer, _shot)
	var mouth := Vector3(_goal * _court.half_length, 0.0, 0.0)
	var from_him := Vector2(spot.x - shoots.x, spot.z - shoots.z)
	var shot := Vector2(mouth.x - shoots.x, mouth.z - shoots.z).normalized()
	cost += _n("far_cost", 0.05) * maxf(0.0, from_him.length() - _n("best_distance", 8.0))
	cost += _n("behind_cost", 0.4) * maxf(0.0, -from_him.normalized().dot(shot))
	var from_mouth := Vector2(spot.x - mouth.x, spot.z).normalized()
	cost += _n("edge_cost", 0.8) * maxf(0.0, _n("edge_least", 0.4) - absf(from_mouth.x))
	return cost + (_n("far_side_cost", 0.5) if spot.z < 0.0 else 0.0)


## How much a man who stands at `man` hides `what` from a camera at `eye` (0..1).
static func _hides(eye: Vector3, what: Vector3, man: Vector3) -> float:
	var to := Vector2(what.x - eye.x, what.z - eye.z)
	var him := Vector2(man.x - eye.x, man.z - eye.z)
	var along := him.dot(to.normalized())
	if along < -0.3 or along > to.length() - 0.4:
		return 0.0
	if him.length() < 1.2:
		return 2.0
	return 1.0 - smoothstep(0.3, 0.9, sqrt(maxf(0.0, him.length_squared() - along * along)))


## How much a man who stands at `man` fills the picture of a camera at `eye` that looks at `at` (0..1): beside what it looks at he
## is so many times nearer, and he is in its lens, which shows `tall` meters there.
func _fills(eye: Vector3, at: Vector3, man: Vector3) -> float:
	var to := Vector2(at.x - eye.x, at.z - eye.z)
	var him := Vector2(man.x - eye.x, man.z - eye.z)
	var times := to.length() / maxf(0.3, him.length())
	if times < 1.6:
		return 0.0
	# To the edge of the picture, and half of him.
	var edge := atan(_n("tall", 3.1) * 0.5 * _shape() / maxf(1.0, to.length()))
	return smoothstep(1.6, 3.6, times) * (1.0 - smoothstep(edge, edge + 0.3 / maxf(0.5, him.length()), absf(him.angle_to(to))))


## The point it looks at, at moment `i`: on the way from the ball to the scorer, `share` of what it is when both are near.
func _between(i: int, share: float) -> Vector3:
	# Once he has shot, it goes with the ball; when that is in the net, it comes back toward him.
	var him := _n("man_share_end", 0.5) if _ends(i) else _n("man_share", 0.45) if _from + i / RATE < _shot else _n("man_share_after", 0.2)
	var point := _balls[i].lerp(_men[i], share * him)
	point.y = maxf(point.y, _n("look_lowest", 0.8))
	return point


## The ball is in the net, and the camera comes back to him.
func _ends(i: int) -> bool:
	return _comes_back and _from + i / RATE > _crossed + _n("back_to_him", 0.45)


## Seen from its place, the ball and the scorer may be too far apart for its widest lens: then it goes with the ball.
func _keep_the_ball() -> void:
	var middle: PackedVector3Array = []
	# Half of what that lens shows from left to right, less the room.
	var most := atan(tan(deg_to_rad(_n("fov_most", 48.0)) * 0.5) * _shape()) / _n("room", 1.35)
	# It does not come back to him where half of him would be at the edge of the picture.
	_comes_back = range(_balls.size()).all(func(i: int) -> bool: return not _ends(i) or absf(_flat(_men[i]).angle_to(_flat(_balls[i]))) < most * 2.0)
	for i in range(_balls.size()):
		var off := absf(_flat(_between(i, 1.0)).angle_to(_flat(_balls[i])))
		middle.append(_between(i, clampf(most / maxf(0.01, off), 0.0, 1.0)))
	_looks = _smooth(_smooth(middle))


## The way from the camera to a point, over the ground.
func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x - place.x, at.z - place.z)


## How wide the screen is beside its height.
func _shape() -> float:
	var screen := get_viewport().get_visible_rect().size
	return screen.x / maxf(1.0, screen.y)


## Its lens at each moment: wide enough for the ball and the scorer until he has shot, then for the ball.
func _lens() -> PackedFloat32Array:
	var wide: PackedFloat32Array = []
	var shape := _shape()
	for i in range(_balls.size()):
		var to := _looks[i] - place
		var need := 2.0 * atan(_n("tall", 3.1) * 0.5 / maxf(0.5, to.length()))
		var points: Array[Vector3] = [_balls[i]]
		if _from + i / RATE < _shot + _n("smooth_seconds", 0.3) or _ends(i):
			points.append(_men[i])
		for point in points:
			var way := point - place
			var across := absf(Vector2(to.x, to.z).angle_to(Vector2(way.x, way.z)))
			var up := absf(asin(clampf(way.normalized().y, -1.0, 1.0)) - asin(clampf(to.normalized().y, -1.0, 1.0)))
			need = maxf(need, 2.0 * maxf(atan(tan(minf(across * _n("room", 1.35), 1.4)) / shape), up * _n("room", 1.35)))
		wide.append(clampf(rad_to_deg(need), _n("fov_least", 12.0), _n("fov_most", 48.0)))
	# The widest of the moments around, then smooth: it opens before it has to.
	var flat: PackedVector3Array = []
	var half := roundi(_n("smooth_seconds", 0.3) * RATE)
	for i in range(wide.size()):
		var most := 0.0
		for k in range(maxi(0, i - half), mini(wide.size(), i + half + 1)):
			most = maxf(most, wide[k])
		flat.append(Vector3(most, 0.0, 0.0))
	flat = _smooth(_smooth(flat))
	for i in range(wide.size()):
		wide[i] = flat[i].x
	return wide


## Each number the middle of those around it.
static func _smooth(line: PackedVector3Array) -> PackedVector3Array:
	var half := maxi(1, roundi(_n("smooth_seconds", 0.3) * RATE))
	var last := line.size() - 1
	var out: PackedVector3Array = []
	# The sum of them all goes on from one to the next: one comes in, one goes out.
	var sum := Vector3.ZERO
	for k in range(-half, half + 1):
		sum += line[clampi(k, 0, last)]
	for i in range(line.size()):
		out.append(sum / (2 * half + 1))
		sum += line[mini(i + half + 1, last)] - line[maxi(i - half, 0)]
	return out


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("replay", key, fallback))
