class_name TrunkPlacer
extends RefCounted
## His back, chest, neck and head (LimbPlacer asks): the chest keeps looking ahead, the head goes toward the ball. Then the hands.
## Numbers: data/config/animation.json.

var _side_rest: Vector3 = Vector3.RIGHT
var _face_rest: Vector3 = Vector3.BACK
var _chest_rest: Vector3 = Vector3.BACK


## Chest, neck and head: the chest keeps looking ahead, the head goes toward the ball. Then the hands.
func _place_trunk(p: LimbPlacer, locals: Array[Quaternion], hips_turn: Basis, hips_basis: Basis, hips_pos: Vector3,
		lean: Basis, to_skeleton: Transform3D) -> void:
	var recorded := hips_turn
	# The recorded head already looks somewhere: only the difference is added.
	var face := hips_turn
	var front := Vector3.BACK
	for k in range(1, p._trunk.size()):
		face = face * Basis(locals[p._trunk[k]])
		if k == p._trunk.size() - 3:
			front = face * _chest_rest
	var ahead := face * _face_rest
	var keep := p.look_hold * _look_steady
	var yaw := p.look_yaw - atan2(ahead.x, ahead.z) * keep
	if p.neck_most > 0.0:
		var turned := wrapf(atan2(ahead.x, ahead.z) + yaw - atan2(front.x, front.z), -PI, PI)
		yaw += clampf(turned, -p.neck_most, p.neck_most) - turned
	var pitch := p.look_pitch - atan2(-ahead.y, Vector2(ahead.x, ahead.z).length()) * keep
	# A movement that keeps his neck: he does not bow his head more than in the recording, his eyes do the rest.
	pitch = lerpf(minf(pitch, 0.0), pitch, p.look_neck)
	var parent := hips_basis
	var at := hips_pos
	var chest := hips_basis
	var chest_at := hips_pos
	for k in range(1, p._trunk.size()):
		var bone := p._trunk[k]
		var origin := p._origin[bone]
		recorded = recorded * Basis(locals[bone])
		var wanted := lean * recorded
		var is_head := k == p._trunk.size() - 1
		if p.chest_turn != 0.0 and k <= p._trunk.size() - 3:
			wanted = Basis(Vector3.UP, p.chest_turn) * wanted
		if k >= p._trunk.size() - 2:
			var share := 1.0 if is_head else _look_neck_share * p.look_neck
			wanted = Basis(Vector3.UP, yaw * share) * Basis(Basis(Vector3.UP, p.look_yaw * share) * Vector3.RIGHT, pitch * share) * recorded
		elif k == 1:
			# Half the turn between hips and chest here, the rest above.
			wanted = Basis(parent.get_rotation_quaternion().slerp(wanted.get_rotation_quaternion(), 0.5)) \
				if absf(p.travel) > 0.05 else wanted
		if p.head_level > 0.0 and k >= p._trunk.size() - 2:
			# His eyes stay level: the neck gives back half of it, the head the rest.
			wanted = Basis(Vector3.BACK, p.lean_side * p.head_level * (1.0 if is_head else 0.5)) * wanted
		if k == p._trunk.size() - 3:
			# The shoulders come along a little, more when he looks over one of them.
			wanted = Basis(Vector3.UP, p.look_yaw * p.look_hold * lerpf(_look_chest_share, _look_chest_share_far, smoothstep(0.7, 1.4, absf(p.look_yaw)))) * wanted
		if p.posture != null:
			wanted = p.posture.straighten(k, wanted)
		if p.shoulders_ahead != 0.0 and k <= p._trunk.size() - 3:
			wanted = Basis(Vector3.UP, p.shoulders_ahead * float(k) / float(p._trunk.size() - 3)) * wanted
		if p.fold != 0.0 and k <= p._trunk.size() - 3:
			# Around the hips' own left to right.
			wanted = Basis((hips_basis * _side_rest).normalized(), p.fold * float(k) / float(p._trunk.size() - 3)) * wanted
		at += parent * origin
		p._pose(bone, parent, wanted)
		parent = wanted
		if k <= p._trunk.size() - 3:
			chest = wanted
			chest_at = at
	if p.hands_weight > 0.001 or p.touch_weight > 0.001:
		p._hands._place_hands(p, locals, chest, chest_at, to_skeleton)
	p._hands._touch_was = p.touch_weight


## Standing still: the hips above the feet, and up to where the straighter leg is almost stretched (the
## feet that are under the ground will be lifted out of it).
func _stand_tall(p: LimbPlacer, locals: Array[Quaternion], hips_turn: Basis, hips_y: float) -> Vector3:
	if p.posture.tall <= 0.0:
		return Vector3.ZERO
	var reach: Array[Vector3] = []
	for leg: Array in p._legs:
		var thigh := hips_turn * Basis(locals[leg[0]])
		var shin := thigh * Basis(locals[leg[1]])
		var ankle := thigh * p._origin[leg[1]] + shin * p._origin[leg[2]]
		var hip := hips_y + (hips_turn * p._origin[leg[0]]).y
		var toe := ankle + shin * Basis(locals[leg[2]]) * p._origin[leg[3]]
		var under := minf(0.0, hip + minf(toe.y - p._toe_rest, ankle.y - p._ankle_rest))
		reach.append(ankle - Vector3(0.0, under, 0.0))
	var leg: Array = p._legs[0]
	return p.posture.stand(reach, p._origin[leg[1]].length() + p._origin[leg[2]].length(), p._s.get_bone_global_rest(leg[2]).origin.z - p._s.get_bone_global_rest(leg[0]).origin.z)


func _n(key: String, fallback: float) -> float:
	return LimbPlacer._n(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _look_chest_share: float = _n("look_chest_share", 0.12)
var _look_chest_share_far: float = _n("look_chest_share_far", 0.2)
var _look_neck_share: float = _n("look_neck_share", 0.4)
var _look_steady: float = _n("look_steady", 0.8)
