class_name SoleMarks
extends RefCounted
## The soles of a man in the test room: the heel, the ball and the tip of each shoe (world), which of them touch the ground,
## and how fast the one that touches goes along it. A foot that stands does not go: then the mark is green, else red.
## The pictures in which a foot lands or leaves say nothing: it is on its way then (judge()).

## Lower than this it touches the ground (m).
const TOUCHES := 0.03
## The parts of a sole this much higher than its lowest one carry him as well, and can be the one it rolls over (m).
const FLAT := 0.025
const ROLLS := 0.012
## Faster than this on the ground it slides (m/s).
const SLIDES := 0.25
## From the ball of his foot to the tip of his shoe, from his ankle back to his heel, half the width of the sole (m, a man of 1.75).
const TIP := 0.07
const HEEL := 0.05
const HALF := 0.04

enum {AIR, LANDS, STANDS, SLIDES_NOW}

var _skeleton: Skeleton3D
## Per foot: [bone, where the point is in the foot at rest] for the heel, the ball and the tip.
var _points: Array = []


func _init(skeleton: Skeleton3D, bones: Dictionary) -> void:
	_skeleton = skeleton
	var unit := skeleton.global_transform.basis.get_scale().y
	for side: String in ["Left", "Right"]:
		var ankle: int = bones[side + "Foot"]
		var toe: int = bones[side + "ToeBase"]
		var a := skeleton.get_bone_global_rest(ankle)
		var t := skeleton.get_bone_global_rest(toe)
		_points.append([
			[ankle, a.affine_inverse() * Vector3(a.origin.x, 0.0, a.origin.z - HEEL / unit)],
			[toe, t.affine_inverse() * Vector3(t.origin.x, 0.0, t.origin.z)],
			[toe, t.affine_inverse() * Vector3(t.origin.x, 0.0, t.origin.z + TIP / unit)]])


## The heel, the ball and the tip of each foot now: [[heel, ball, tip], [heel, ball, tip]], the left foot first.
func places() -> Array:
	var feet := []
	for foot: Array in _points:
		var at: Array[Vector3] = []
		for point: Array in foot:
			at.append(_skeleton.global_transform * (_skeleton.get_bone_global_pose(point[0]) * (point[1] as Vector3)))
		feet.append(at)
	return feet


## From the places of all the pictures of a take: per picture and foot {"state", "slide" (m/s), "at", "drift" (m since it landed)}.
static func judge(takes: Array, floor_at: float, dt: float) -> Array:
	var out := []
	for i in range(takes.size()):
		out.append([{}, {}])
	for foot in range(2):
		var down: Array[bool] = []
		for take: Array in takes:
			down.append(_lowest(take[foot]).y - floor_at < TOUCHES)
		var i := 0
		while i < takes.size():
			if not down[i]:
				out[i][foot] = {"state": AIR, "slide": 0.0, "at": _lowest(takes[i][foot]), "drift": 0.0}
				i += 1
				continue
			var end := i
			while end < takes.size() and down[end]:
				end += 1
			_contact(out, takes, foot, i, end, dt)
			i = end
	return out


static func _contact(out: Array, takes: Array, foot: int, from: int, to: int, dt: float) -> void:
	var drift := 0.0
	for i in range(from, to):
		var at := _lowest(takes[i][foot])
		var slide := 0.0
		if i > from + 1 and i < to - 2:
			slide = _goes(takes, foot, i) / dt
			drift += slide * dt
		var state := STANDS if slide < SLIDES else SLIDES_NOW
		if i <= from + 1 and from > 0 or i >= to - 2 and to < takes.size():
			state = LANDS
		out[i][foot] = {"state": state, "slide": slide, "at": at, "drift": drift}


## How far the part of the sole that stands has gone since the picture before: the one of the three points on the ground that
## goes least, for a foot rolls over one of them.
static func _goes(takes: Array, foot: int, i: int) -> float:
	var least := INF
	var low := _lowest(takes[i][foot]).y
	for k in range(3):
		var at: Vector3 = takes[i][foot][k]
		var was: Vector3 = takes[i - 1][foot][k]
		if at.y - low < ROLLS:
			least = minf(least, Vector2(at.x - was.x, at.z - was.z).length())
	return 0.0 if least == INF else least


static func _lowest(points: Array) -> Vector3:
	var low: Vector3 = points[0]
	for at: Vector3 in points:
		if at.y < low.y:
			low = at
	return low


## The corners of the soles that are on the ground: what he stands on (BodyWeight.outside).
static func stands_on(feet: Array, floor_at: float) -> Array[Vector3]:
	var on: Array[Vector3] = []
	for foot: Array in feet:
		var low := _lowest(foot).y
		if low - floor_at >= TOUCHES:
			continue
		var ahead: Vector3 = ((foot[2] as Vector3) - (foot[0] as Vector3)) * Vector3(1.0, 0.0, 1.0)
		var aside := ahead.normalized().cross(Vector3.UP) * HALF
		for at: Vector3 in foot:
			if at.y - low < FLAT:
				on.append(at + aside)
				on.append(at - aside)
	return on
