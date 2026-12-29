class_name TogetherHands
extends RefCounted
## Puts a man's hand on another one's body (look only), once both have their pose for this picture: the arm bends to where that
## body really is, whatever the size of the two men. The palm lies flat on the place, the fingers go the way the forearm
## comes, and the elbow stays on the side the movement wants it. Places on each body: data/config/places.json
## (tools/players/body_places.py); numbers: data/config/celebration.json, hands_*.

const FOLDED := 0.883


## Where the place `name` of his body is now: [point, way out of his skin] (world).
static func place_of(p: Player, name: String) -> Array:
	var model := p._animator.model
	var all := body(p)
	if model == null or not all.has(name):
		return [p.position + Vector3.UP * p.height * 0.75, Vector3.UP]
	var spot: Dictionary = all[name]
	var s: Skeleton3D = model._skeleton
	var bone := s.global_transform * s.get_bone_global_pose(int(model._bones[spot["bone"]]))
	return [bone * _v(spot["at"]), (bone.basis * _v(spot["out"])).normalized()]


## The places of the body he wears. A more detailed model of a man ("man_1_real") has those of the lighter one.
static func body(p: Player) -> Dictionary:
	var worn := p._animator.model.worn if p._animator.model != null else ""
	var all := Config.get_section("places")
	for name: String in [worn, worn.trim_suffix("_real")]:
		if all.has(name):
			return all[name]
	return all.get("man_0", {})


## How far his chest is in front of his hips (m, world).
static func depth(p: Player) -> float:
	var model := p._animator.model
	var deep: Array = body(p).get("deep", [0.13, 0.155])
	return float(deep[0]) * (model._skeleton.global_basis.get_scale().y if model != null else 1.0)


## `hand`: "left" or "right". `at`, `out`: the place (world). `weight`: 0 leaves the arm as it is. `elbow`: the way his elbow
## points, seen from his chest (his left +x, up, ahead). `off`: how far the hand is from the skin (m). `room`: the bodies the
## arm goes around, also with no hand on anybody. `path`: how far the hand is from the straight way there (m, seen from his chest).
## `before`: what is remembered of the last picture ("delta" seconds ago): which way round his elbow went, what pushed the arm aside.
static func lay(p: Player, hand: String, at: Vector3, out: Vector3, weight: float, elbow: Vector3, off: float = 0.0, room: TogetherRoom = null,
		path: Vector3 = Vector3.ZERO, before: Dictionary = {}) -> void:
	var model := p._animator.model
	if model == null or weight <= 0.001 and room == null:
		return
	var s: Skeleton3D = model._skeleton
	var b: Dictionary = model._bones
	var side := hand.capitalize()
	var arm := int(b[side + "Arm"])
	var fore := int(b[side + "ForeArm"])
	var palm_bone := int(b[side + "Hand"])
	var to_world := s.global_transform
	var from_world := to_world.affine_inverse()
	var above := s.get_bone_global_pose(s.get_bone_parent(arm))
	var shoulder := s.get_bone_global_pose(arm)
	var low := s.get_bone_global_pose(fore)
	var wrist := s.get_bone_global_pose(palm_bone)
	var a := shoulder.origin
	var upper := a.distance_to(low.origin)
	var lower := low.origin.distance_to(wrist.origin)
	# The hand's own axes: the fingers, the way the palm looks, the middle of the palm.
	var own: Dictionary = body(p).get("palm_" + hand, {"way": [0, 0, 1], "fingers": [0, 1, 0], "at": [0, 0.09, 0.04]})
	var palm := _v(own["way"]).normalized()
	var fingers := _v(own["fingers"]).slide(palm).normalized()
	var mine := Basis(fingers, palm, fingers.cross(palm))
	var skin := (from_world.basis * out).normalized()
	var spot := from_world * (at + out * (off + _n("hands_off", 0.004)))
	var chest := s.get_bone_global_pose(int(b.get("Spine2", b["Spine"]))).basis.orthonormalized() \
		* s.get_bone_global_rest(int(b.get("Spine2", b["Spine"]))).basis.orthonormalized().inverse()
	var pole := (chest * elbow).normalized()
	var turned := wrist.basis.orthonormalized()
	var goal := spot
	var bend := low.origin
	for again in range(3):
		var way := (spot - bend).slide(skin)
		if way.length() < 0.001:
			way = (spot - a).slide(skin)
		way = way.normalized()
		var flat := Basis(way, -skin, way.cross(-skin)) * mine.inverse()
		turned = Basis(wrist.basis.orthonormalized().get_rotation_quaternion().slerp(flat.get_rotation_quaternion(), weight))
		goal = wrist.origin.lerp(spot - flat * _v(own["at"]), weight) + chest * path
		bend = _bend(a, goal, upper, lower, low.origin, pole, weight, before, hand)
	var reach := (upper + lower) * 0.985
	if room != null and weight > 0.0:
		# Too far for his arm: his hand lies nearer on that body, it does not stop inside it.
		for again in range(2):
			if a.distance_to(goal) > reach:
				goal = a + (goal - a).limit_length(reach)
				var middle := goal + turned * _v(own["at"])
				goal += to_skeleton(to_world, room.out_of(to_world * middle, to_world * a)) * weight
	if room != null:
		# On his way there and back the hand goes around them, and so do his forearm and his elbow all the time.
		var free := 1.0 - smoothstep(0.94, 1.0, weight)
		var tips := goal + turned * _v(own["at"]) * 1.8
		var out_there := goal + to_skeleton(to_world, room.out_of(to_world * tips, to_world * a)) * free
		out_there += to_skeleton(to_world, room.out_of(to_world * out_there, to_world * a)) * free
		# What pushes an arm aside comes and goes at once; the arm does not.
		var share := 1.0 - exp(-_n("hands_push_rate", 14.0) * float(before.get("delta", 1.0)))
		before["push " + hand] = (before.get("push " + hand, Vector3.ZERO) as Vector3).lerp(out_there - goal, share)
		goal += before["push " + hand]
		bend = _bend(a, goal, upper, lower, bend, Vector3.ZERO, 0.0)
		var line := (goal - a).normalized()
		var straight := (bend - a).slide(line)
		var turned_aside := straight.signed_angle_to((_around(room, to_world, a, goal, bend, upper, lower) - a).slide(line), line) if straight.length() > 0.01 else 0.0
		var was_turned := float(before.get("turn " + hand, 0.0))
		before["turn " + hand] = was_turned + (wrapf(turned_aside - was_turned, -PI, PI) if absf(turned_aside) > 0.01 else -was_turned) * share
		bend = a + (bend - a).rotated(line, float(before["turn " + hand]))
		# Where the arm is nearly straight its elbow could be on any side: it goes round, it does not change sides at once.
		var on := (bend - a).slide(line)
		var was_on := (chest * (before.get("side " + hand, chest.inverse() * on) as Vector3)).slide(line)
		if on.length() > 0.005 and was_on.length() > 0.005:
			var most := _n("hands_elbow_rate", 12.0) * float(before.get("delta", 1.0))
			var goes := was_on.signed_angle_to(on, line)
			bend = a + (bend - a).rotated(line, clampf(goes, -most, most) - goes)
		before["side " + hand] = chest.inverse() * (bend - a).slide(line).normalized()
	var length := a.distance_to(goal)
	if length > reach:
		goal = a + (goal - a) * reach / length
	var high := Basis(LimbSolver.arc(low.origin - a, bend - a)) * shoulder.basis.orthonormalized()
	var under := Basis(LimbSolver.arc(wrist.origin - low.origin, goal - bend)) * low.basis.orthonormalized()
	# The palm turns with the forearm: most of what the hand rolls around it is given to the forearm, a wrist does not wring.
	var axis := (goal - bend).normalized()
	var over := under * (low.basis.orthonormalized().inverse() * wrist.basis.orthonormalized())
	var by := (turned * over.inverse()).get_rotation_quaternion()
	var roll := 2.0 * atan2(Vector3(by.x, by.y, by.z).dot(axis), by.w)
	under = Basis(axis, wrapf(roll, -PI, PI) * _n("hands_roll_share", 0.7)) * under
	# And bends no further than a wrist does.
	var own_way := under * (low.basis.orthonormalized().inverse() * wrist.basis.orthonormalized())
	var bent := own_way.get_rotation_quaternion().angle_to(turned.get_rotation_quaternion())
	var wrist_most := deg_to_rad(_n("hands_wrist_most", 62.0))
	if bent > wrist_most:
		turned = Basis(own_way.get_rotation_quaternion().slerp(turned.get_rotation_quaternion(), wrist_most / bent))
	s.set_bone_pose_rotation(arm, (above.basis.orthonormalized().inverse() * high).get_rotation_quaternion())
	s.set_bone_pose_rotation(fore, (high.inverse() * under).get_rotation_quaternion())
	s.set_bone_pose_rotation(palm_bone, (under.inverse() * turned).get_rotation_quaternion())


## Turns the elbow around the line from the shoulder to the hand until the arm is outside of the others.
static func _around(room: TogetherRoom, to_world: Transform3D, a: Vector3, goal: Vector3, bend: Vector3, upper: float, lower: float) -> Vector3:
	var now := _bend(a, goal, upper, lower, bend, Vector3.ZERO, 0.0)
	for again in range(4):
		var push := Vector3.ZERO
		for spot: Vector3 in [now, now.lerp(goal, 0.35), now.lerp(goal, 0.7), now.lerp(a, 0.3)]:
			var out := to_skeleton(to_world, room.out_of(to_world * spot, to_world * a))
			if out.length() > push.length():
				push = out
		if push.length() < 0.003:
			break
		now = _bend(a, goal, upper, lower, now + push * 1.5, Vector3.ZERO, 0.0)
	return now


static func to_skeleton(to_world: Transform3D, way: Vector3) -> Vector3:
	return to_world.basis.inverse() * way


## Where the elbow goes: at the right distance of both, on the side of `pole`.
static func _bend(a: Vector3, goal: Vector3, upper: float, lower: float, was: Vector3, pole: Vector3, weight: float,
		before: Dictionary = {}, hand: String = "") -> Vector3:
	var line := goal - a
	var length := clampf(line.length(), sqrt(upper * upper + lower * lower - 2.0 * upper * lower * FOLDED), (upper + lower) * 0.985)
	var dir := line.normalized()
	var along := (upper * upper + length * length - lower * lower) / (2.0 * length)
	var out := sqrt(maxf(0.0, upper * upper - along * along))
	var now := (was - a).slide(dir)
	var wanted := pole.slide(dir)
	var side := wanted.normalized() if wanted.length() > 0.02 else now.normalized()
	if now.length() > 0.02 and wanted.length() > 0.02:
		# Round the arm's own line from where it is, not through it.
		var turn := now.signed_angle_to(wanted, dir)
		if before.has(hand):
			turn = float(before[hand]) + wrapf(turn - float(before[hand]), -PI, PI)
		if not hand.is_empty():
			before[hand] = turn
		side = now.normalized().rotated(dir, turn * weight)
	return a + dir * along + side * out


static func _v(row: Array) -> Vector3:
	return Vector3(row[0], row[1], row[2])


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("celebration", key, fallback))
