class_name PoseJoin
extends RefCounted
## Joins one movement to the next, bone by bone, no faster than a body does it (PoseCarry).

static var _numbers: Dictionary = {}


## The bones' turns: what is left of each gap in front of the turn asked for. True when one is not closed.
func _join_bones(c: PoseCarry, delta: float, skeleton: Skeleton3D, bones: Array[int], starts: bool, jumps: Dictionary, seconds: float, swings: Array) -> bool:
	# The parts that started at the last picture: how fast the new movement goes is known now.
	var slow := _carry_slow_turn
	for n in range(c._new.size()):
		var k := c._new[n]
		var asked := PoseCarry._vector(c._asked[k] * c._raw[k].inverse()) / delta
		var glide := c._glides[k]
		glide.start(glide.gap, c._new_speed[n] - asked, c._new_seconds[n], slow, _carry_far_turn)
	c._new.clear()
	c._new_speed.clear()
	c._new_seconds.clear()
	c._learns.clear()
	var arms_join := {}
	if starts:
		c._leaves.clear()
		arms_join = _arms_join(c, bones, seconds)
	var any := false
	for k in range(bones.size()):
		var asked := c._asked[k]
		var glide := c._glides[k]
		if starts or jumps.has(bones[k]):
			# It goes on as it went for one picture more, and leaves for the new movement from there.
			var speed := (PoseCarry._vector(c._shown[k] * c._shown_before[k].inverse()) / c._last_delta).limit_length(_carry_fastest_turn) if c._ready > 1 else Vector3.ZERO
			var from := PoseCarry._turn(speed * delta) * c._shown[k]
			if starts and swings.has(bones[k]):
				c._leaves[k] = [from, speed.limit_length(_carry_swing_fastest)]
				glide.start(Vector3.ZERO, Vector3.ZERO, seconds, slow)
				c._put(skeleton, bones[k], from)
				any = true
				continue
			c._leaves.erase(k)
			var own: float = arms_join.get(bones[k], seconds)
			glide.start(PoseCarry._vector(from * asked.inverse()), Vector3.ZERO, own, slow)
			c._new.append(k)
			c._learns[k] = true
			c._new_speed.append(speed)
			c._new_seconds.append(own)
			c._put(skeleton, bones[k], from)
			any = true
		elif glide.playing():
			if c._leaves.has(k):
				var left := glide.pass_time(delta)
				var from: Quaternion = PoseCarry._turn((c._leaves[k][1] as Vector3) * glide.drift()) * (c._leaves[k][0] as Quaternion)
				c._put(skeleton, bones[k], asked.slerp(from, left).normalized())
			else:
				c._put(skeleton, bones[k], (PoseCarry._turn(glide.step(delta)) * asked).normalized())
			any = true
	return any


## Seconds each of the `arms` takes to join, all its bones together: as long as the rest of him, longer when its farthest turn would go
## faster than an arm does (a gap that closes softly is at 1.875 times its mean speed halfway). Bone -> seconds.
func _arms_join(c: PoseCarry, bones: Array[int], seconds: float) -> Dictionary:
	var join := {}
	for arm: Array in c.arms:
		var far := 0.0
		for bone: int in arm:
			var k := bones.find(bone)
			if k >= 0:
				far = maxf(far, c._shown[k].angle_to(c._asked[k]))
		for bone: int in arm:
			join[bone] = clampf(far * 1.875 / _carry_arm_fastest, seconds, maxf(seconds, _carry_arm_most))
	return join


## The turn of a bone in its parent; the hips' in the world.
func _turn_shown(c: PoseCarry, skeleton: Skeleton3D, bone: int) -> Quaternion:
	var turn := skeleton.get_bone_pose_rotation(bone)
	return c._way * turn if bone == c._hips_bone else turn


## Seconds a new movement takes to be joined.
func _join_seconds(c: PoseCarry, lead: float) -> float:
	# A shot has its last step for that: the pose he was in is gone before the leg is back, or it would hide the swing.
	var most := _carry_seconds if c.knees_ahead <= 0.0 else _carry_shot_seconds
	if lead < 0.0:
		return -lead
	if lead > 0.0:
		# The foot has to be free when it meets the ball.
		return clampf(lead * _carry_lead_share, _carry_seconds_min, most)
	return most


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return _numbers.get(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _carry_arm_fastest: float = _n("carry_arm_fastest", 10.0)
var _carry_arm_most: float = _n("carry_arm_most", 0.25)
var _carry_far_turn: float = _n("carry_far_turn", 0.3)
var _carry_fastest_turn: float = _n("carry_fastest_turn", 22.0)
var _carry_lead_share: float = _n("carry_lead_share", 0.8)
var _carry_seconds: float = _n("carry_seconds", 0.16)
var _carry_seconds_min: float = _n("carry_seconds_min", 0.06)
var _carry_shot_seconds: float = _n("carry_shot_seconds", 0.12)
var _carry_slow_turn: float = _n("carry_slow_turn", 250.0)
var _carry_swing_fastest: float = _n("carry_swing_fastest", 12.0)
