class_name BodyPlaces
extends RefCounted
## Where the parts of a man are, for the others: his shoulder for a hand that comes on it, his trunk for an opponent who leans on him, his palm
## for the ball he throws, his chest for a ball that must not be in it.

## keep_trunk: of the last two pictures, and which pictures they are.
var _kept_hips: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _kept_neck: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _kept_when: Array[int] = [-100, -100]


## The shoulder (world) that is on the side of `from`.
func shoulder_toward(b: ModelBody, from: Vector3) -> Vector3:
	var left := b._skeleton.global_transform * b._skeleton.get_bone_global_pose(b._bones["LeftArm"]).origin
	var right := b._skeleton.global_transform * b._skeleton.get_bone_global_pose(b._bones["RightArm"]).origin
	return left if left.distance_to(from) < right.distance_to(from) else right


## His hips and his neck, from `place` (where he is drawn), for an opponent who leans on him. He keeps them at the end of each picture
## he is worked out; the others read those of the picture before. So nobody looks at bones that somebody else is moving on another
## core, and it does not matter who is worked out first (BodyCrew).
func keep_trunk(b: ModelBody, place: Vector3) -> void:
	var now := ModelBody._picture()
	var i := 0 if _kept_when[0] <= _kept_when[1] else 1
	if now == _kept_when[1 - i]:
		i = 1 - i
	_kept_when[i] = now
	_kept_hips[i] = b._skeleton.global_transform * b._skeleton.get_bone_global_pose(b._bones["Hips"]).origin - place
	_kept_neck[i] = b._skeleton.global_transform * b._skeleton.get_bone_global_pose(b._bones["Neck"]).origin - place


## Which of the two that he keeps is from the last picture before this one, -1: none.
func _kept() -> int:
	var now := ModelBody._picture()
	var i := 0 if _kept_when[0] > _kept_when[1] else 1
	if _kept_when[i] >= now:
		i = 1 - i
	return i if _kept_when[i] >= now - 10 and _kept_when[i] < now else -1


## Where his skin is `high` (m, for a man of 1.75 who stands) on the side of `from`: on the line from his hips to his neck, `deep` from
## it. `place`: where he is drawn now.
func body_toward(b: ModelBody, from: Vector3, high: float, deep: float, place: Vector3) -> Vector3:
	var i := _kept()
	# The share of his trunk at that height as he stands: bent or low, it goes with him.
	var share := clampf((high - 0.98) / 0.5, 0.0, 1.0)
	var at := place + (_kept_hips[i].lerp(_kept_neck[i], share) if i >= 0 else Vector3.UP * high * b.shape.size)
	return at + Vector3(from.x - at.x, 0.0, from.z - at.z).limit_length(deep * b.shape.size)


## The middle of a ball that lies on the palm of his right (+1) or left (-1) hand (world): on it, not in it.
func hand(b: ModelBody, side: float) -> Vector3:
	var pose := b._skeleton.global_transform * b._skeleton.get_bone_global_pose(b._bones["RightHand" if side > 0.0 else "LeftHand"])
	return pose.origin + pose.basis.orthonormalized().y * float(ModelBody._cfg("model_hand_ball", 0.09)) + palm_way(b, side) * (b.ball_round + float(ModelBody._cfg("model_hand_palm", 0.02))) \
		+ Vector3.DOWN * (b.ball_round - float(Config.get_value("ball", "radius", 0.11)))


## The way the palm that throws looks (world). Where the movement turns it to the ground, the ball would hang under it: it looks up
## as much (KeeperGrip turns the hand).
func palm_way(b: ModelBody, side: float) -> Vector3:
	var bone: int = b._bones["RightHand" if side > 0.0 else "LeftHand"]
	var turned := (b._skeleton.global_transform * b._skeleton.get_bone_global_pose(bone)).basis.orthonormalized()
	# At rest his arms are out and his palms look down.
	var way := (turned * (b._blender.rest_global[bone].inverse() * Vector3.DOWN).slide(Vector3.UP)).normalized()
	way.y = absf(way.y)
	return way.slide(turned.y).normalized()


## How high the bottom of his neck is (world), as he was last drawn.
func neck_height(b: ModelBody) -> float:
	return (b._skeleton.global_transform * b._skeleton.get_bone_global_pose(b._bones["Neck"])).origin.y


## How deep a ball there would be in his chest or belly (world, the way out of the ball), as he was at the last picture.
func ball_inside(b: ModelBody, ball: Vector3) -> Vector3:
	var to_world := b._skeleton.global_transform
	var low := to_world * b._skeleton.get_bone_global_pose(b._bones["Hips"]).origin
	var high := to_world * b._skeleton.get_bone_global_pose(b._bones["Neck"]).origin
	var away := Geometry3D.get_closest_point_to_segment(ball, low, high) - ball
	var deep := float(ModelBody._cfg("model_ball_room", 0.27)) - away.length()
	away.y = 0.0
	return away.normalized() * maxf(0.0, deep) if away.length() > 0.02 else Vector3.ZERO
