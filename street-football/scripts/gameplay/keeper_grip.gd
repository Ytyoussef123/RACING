class_name KeeperGrip
extends RefCounted
## The keeper's palms lie on the ball he holds (look only): two hands around it, a little under it and in front, and the hand
## that throws behind and under it. The arms are already there (LimbPlacer._place_hands); here the hands turn to the ball.
## Numbers: data/config/player.json (keeper_grip_*).

## How much his two hands, and the one that throws, are on the ball (0..1).
var _two: float = 0.0
var _one: float = 0.0
var _before: Dictionary = {}
## The hand that threw: from its wrist to where the ball lay on it, and the way out of the ball there.
var _spot: Vector3 = Vector3.ZERO
var _out: Vector3 = Vector3.DOWN


func active() -> bool:
	return maxf(_two, _one) > 0.001


## Once he has his pose for this picture. `ball`: its middle as it is drawn (world; INF: he has none in his hands).
func finish(p: Player, delta: float, ball: Vector3) -> void:
	var a := p._animator
	var throws := a.throwing()
	if ball == Vector3.INF:
		_two = 0.0
		_one = move_toward(_one, 0.0, delta / _n("keeper_grip_seconds", 0.12)) if throws else 0.0
		if _one > 0.001:
			# The ball has left: his hand goes back to its own way.
			var bare := "left" if a.side < 0.0 else "right"
			TogetherHands.lay(p, bare, _wrist(a.model, bare) + _spot, _out, _one, _elbow(a.model, bare, _chest(a.model)), 0.0, null, Vector3.ZERO, _before)
			a.model.rejoin()
		return
	var on := 0.0 if throws else a.model.limbs.hands_weight
	_two = move_toward(_two, on, delta / _n("keeper_grip_seconds", 0.12))
	_one = move_toward(_one, 1.0 if throws else 0.0, delta / _n("keeper_grip_seconds", 0.12))
	if maxf(_two, _one) <= 0.001:
		_before.clear()
		return
	var chest := _chest(a.model)
	for hand: String in ["left", "right"]:
		var side := -1.0 if hand == "left" else 1.0
		var out := (chest * Vector3(-side * _n("keeper_grip_aside", 0.8), -_n("keeper_grip_under", 0.35), _n("keeper_grip_ahead", 0.4))).normalized()
		var share := _two
		if throws and side == a.side:
			share = maxf(_two, _one)
			out = out.slerp(-a.model.places.palm_way(a.model, side), _one).normalized()
			_out = out
			_spot = ball + out * a.model.ball_round - _wrist(a.model, hand)
		if share > 0.001:
			TogetherHands.lay(p, hand, ball + out * a.model.ball_round, out, share, _elbow(a.model, hand, chest), 0.0, null, Vector3.ZERO, _before)
	a.model.rejoin()


## His left, up and ahead as his chest is now (skeleton space is turned as he is).
static func _chest(model: ModelBody) -> Basis:
	var s: Skeleton3D = model._skeleton
	var bone := int(model._bones.get("Spine2", model._bones["Spine"]))
	return s.global_transform.basis.orthonormalized() * s.get_bone_global_pose(bone).basis.orthonormalized() * s.get_bone_global_rest(bone).basis.orthonormalized().inverse()


static func _wrist(model: ModelBody, hand: String) -> Vector3:
	var s: Skeleton3D = model._skeleton
	return (s.global_transform * s.get_bone_global_pose(int(model._bones[hand.capitalize() + "Hand"]))).origin


## The side his elbow is on now, seen from his chest.
static func _elbow(model: ModelBody, hand: String, chest: Basis) -> Vector3:
	var s: Skeleton3D = model._skeleton
	var b: Dictionary = model._bones
	var side := hand.capitalize()
	var at := s.get_bone_global_pose(int(b[side + "Arm"])).origin
	var bend := s.get_bone_global_pose(int(b[side + "ForeArm"])).origin
	var wrist := s.get_bone_global_pose(int(b[side + "Hand"])).origin
	var way := (bend - at).slide((wrist - at).normalized())
	return chest.inverse() * (s.global_transform.basis.orthonormalized() * way).normalized() if way.length() > 0.01 else Vector3(0.0, -1.0, 0.0)


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
