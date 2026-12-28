class_name TogetherRoom
extends RefCounted
## The trunks, upper arms and heads that an arm has to go around when several men hold each other (look only): seven egg shapes per man
## (data/config/places.json "rounds", tools/players/body_places.py), where he is in this picture. TogetherHands asks where a
## point of an arm has to go so as not to be inside one of them.

## Each: the egg as a unit ball (Transform3D: ball -> world), and back.
var _balls: Array[Transform3D] = []
var _back: Array[Transform3D] = []


## Adds him. `margin`: half the thickness of the arms that go around him (m).
func add(p: Player, margin: float) -> void:
	var model := p._animator.model
	if model == null:
		return
	var s: Skeleton3D = model._skeleton
	for round: Dictionary in TogetherHands.body(p).get("rounds", []):
		var bone := s.global_transform * s.get_bone_global_pose(int(model._bones[round["bone"]]))
		var axes := Basis.IDENTITY
		for i in range(3):
			var axis := bone.basis * TogetherHands._v(round["axes"][i])
			axes[i] = axis * (1.0 + margin / maxf(0.01, axis.length()))
		var ball := Transform3D(axes, bone * TogetherHands._v(round["at"]))
		_balls.append(ball)
		_back.append(ball.affine_inverse())


## How far `point` has to go to be outside of all of them. `from`: the shoulder; a point in the very middle goes back there.
func out_of(point: Vector3, from: Vector3) -> Vector3:
	var now := point
	for again in range(2):
		for i in range(_balls.size()):
			var at := _back[i] * now
			var deep := at.length()
			if deep >= 1.0:
				continue
			var way := at / deep if deep > 0.05 else (_back[i].basis * (from - now)).normalized()
			now = _balls[i] * way
	return now - point
