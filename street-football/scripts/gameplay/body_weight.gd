class_name BodyWeight
extends RefCounted
## Where the weight of a man is: each part of his body has its share of it, and its own middle between two joints.
## The point on the ground under it is his balance point: over the foot that carries him he stands, beside it he falls.
## Only worked out when somebody asks for it. Numbers: data/config/body_weight.json.

const GRAVITY := 9.81

## [from, to, share, at], the joints as bones of the skeleton; the same for every body with these names.
var _parts: Array = []
var _skeleton: Skeleton3D


func _init(skeleton: Skeleton3D, bones: Dictionary) -> void:
	_skeleton = skeleton
	for part: Dictionary in Config.get_value("body_weight", "parts", []):
		if bones.has(part["from"]) and bones.has(part["to"]):
			_parts.append([int(bones[part["from"]]), int(bones[part["to"]]), float(part["share"]), float(part["at"])])


## The middle of his weight as he is drawn now (world).
func middle() -> Vector3:
	var sum := Vector3.ZERO
	var whole := 0.0
	for part: Array in _parts:
		var from := _skeleton.get_bone_global_pose(part[0]).origin
		var to := _skeleton.get_bone_global_pose(part[1]).origin
		sum += from.lerp(to, part[3]) * part[2]
		whole += part[2]
	return _skeleton.global_transform * (sum / maxf(0.001, whole))


## His balance point on the ground (height `floor_at`) when his weight is at `middle` and is being pulled by `pull` (m/s2, flat: he speeds
## up, brakes or turns): it has to be over his feet then. Standing still it is right under his weight; in a turn a man leans to the
## inside until it comes back under his foot.
static func balance(middle: Vector3, pull: Vector3, floor_at: float) -> Vector3:
	var high := maxf(0.0, middle.y - floor_at)
	return Vector3(middle.x - pull.x * high / GRAVITY, floor_at, middle.z - pull.z * high / GRAVITY)


## How far `point` (flat) is outside what the soles stand on (m, 0: over them). `soles`: points of them on the ground.
static func outside(point: Vector3, soles: Array[Vector3]) -> float:
	if soles.is_empty():
		return INF
	var flat: PackedVector2Array = []
	for at in soles:
		flat.append(Vector2(at.x, at.z))
	var here := Vector2(point.x, point.z)
	if flat.size() == 1:
		return here.distance_to(flat[0])
	var hull := Geometry2D.convex_hull(flat)
	if hull.size() > 3 and Geometry2D.is_point_in_polygon(here, hull):
		return 0.0
	var nearest := INF
	for i in range(hull.size() - 1):
		nearest = minf(nearest, here.distance_to(Geometry2D.get_closest_point_to_segment(here, hull[i], hull[i + 1])))
	return nearest
