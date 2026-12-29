class_name PoseCarry
extends RefCounted
## Joins one movement to the next (look only). A new movement, or a new touch of the ball, starts from
## the pose the body is really in and with the speed each part of it has (Glide): the leg that was
## swinging goes on swinging and bends its way into the new movement. The same for a part that would
## jump inside a movement (its goal changed): nothing on a body changes its speed at once.
## The feet join in the world, not by the turns of the legs: a foot that stands on the ground stays there,
## and one that must stand elsewhere steps to its new place. Works on the finished pose, after LimbPlacer.
## Numbers: data/config/animation.json (carry_*).

## The leg that swings at the ball (0 left, 1 right, -1 none): it may go faster (carry_kick_change).
var kicking: int = -1
## How much the knees are kept in front while the legs join a hard shot (0: as they are).
var knees_ahead: float = 0.0
## The axis of each knee, in its thigh's own space (LimbPlacer.hinges).
var hinges: Array[Vector3] = []
## The toes from each ankle, in the foot's own space, and how high they are on the ground (world).
var toes: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var floors: float = 0.0

## Turns of the bones asked for now and at the last two pictures, and shown at the last two.
var _asked: Array[Quaternion] = []
var _raw: Array[Quaternion] = []
var _raw_before: Array[Quaternion] = []
var _shown: Array[Quaternion] = []
var _shown_before: Array[Quaternion] = []
var _glides: Array[Glide] = []
## Parts whose join began at the last picture: their speed is known now (the speed they had).
var _new: Array[int] = []
var _learns: Dictionary = {}
var _new_speed: Array[Vector3] = []
var _new_seconds: Array[float] = []
## The leg that swings at the ball is brought from its pose to the movement, always between the two: a swing that goes back
## and comes forward again before the join is over would carry a gap added to it far beyond. The turns it leaves from.
var _leaves: Dictionary = {}
## The same for places: 0 the hips (in the body), 1 the left ankle, 2 the right one (in the world); then their turns.
var _places: Array[PoseCarryPlace] = [PoseCarryPlace.new(), PoseCarryPlace.new(), PoseCarryPlace.new()]
var _foot_turn_gaps: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _foot_turns: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]
## How much each foot joins along its own way in the world (1) or with its leg (0).
var _low: Array[float] = [1.0, 1.0]
## How high each ankle was when its join began (world).
var _from_high: Array[float] = [0.0, 0.0]
var _asked_high: Array[float] = [0.0, 0.0]
var _joined: Array[bool] = [false, false]
## He is on his feet and stays there (not a dive or a tackle): both feet may go one after the other.
var steps: bool = true
## The foot that waits for the other one to have made its step (-1: none), where it stands meanwhile (world).
var _waits: int = -1
var _wait_at: Transform3D = Transform3D.IDENTITY
var _ready: int = 0
var _last_delta: float = 1.0 / 60.0
var _serial: int = 0
## How the body is turned in the world, which bone its hips are, where he was.
var _way: Quaternion = Quaternion.IDENTITY
var _hips_bone: int = 0
var _stood: Vector3 = Vector3.ZERO
## How far each foot still is from its place while it joins (m).
var away: Array[float] = [0.0, 0.0]
## One of the user's own passes (SidePass): the other foot goes to its place by the shortest way, over the ground until it is there.
var steps_in: bool = false
## The same as he walks or runs: where that ankle comes (world, INF: as asked), whatever its leg reaches meanwhile, his body is on its way too.
var step_to: Vector3 = Vector3.INF
var step_seconds: float = 0.1
## The bones of each arm, for a movement whose ball leaves so soon that his leg has to join it faster than an arm moves (SidePass.joins):
## his arms take the time they need. Empty: they join with the rest of him.
var arms: Array = []
## The seconds his hips have to get to their place (0: as the rest of him). They go there over the ground, whatever way he turns meanwhile.
var hips_seconds: float = 0.0
## The movement that starts has turned the player at once (GetUp: he falls the way he faces, recorded from the way he will look).
var turned: bool = false


func reset() -> void:
	_ready = 0
	_waits = -1
	_new.clear()
	_leaves.clear()
	for glide in _glides:
		glide.stop()
	for place in _places:
		place.reset()


## `serial` changes when another movement starts; its foot meets the ball `lead` seconds later
## (0: no ball; below 0: takes that many seconds to join it).
## `legs`: both legs (thigh, shin, foot).
func finish(delta: float, skeleton: Skeleton3D, bones: Array[int], hips: int, serial: int, lead: float, legs: Array) -> void:
	var starts := serial != _serial
	_serial = serial
	var to_world := skeleton.global_transform
	if to_world.origin.distance_to(_stood) > 1.0:
		# Put somewhere else between two pictures: joined to nothing. His place tells, not his hips: after a chip or the shot at a
		# jog they are up to 1 m behind it (hard_travel), and a slide tackle just then brings them back.
		reset()
	_stood = to_world.origin
	if _shown.size() != bones.size():
		_setup(bones.size())
	# The hips are turned in the world: if the player faces another way at once (Player.face_now), his body has not moved.
	var way := skeleton.global_basis.orthonormalized().get_rotation_quaternion()
	if (turned and starts or hips_seconds > 0.0) and _ready > 0:
		# Nor have they moved: in a pass or a control they are up to half a meter beside his place, they went round it with him.
		_places[0].turn_back(way.inverse() * _way)
	_way = way
	_hips_bone = hips
	if delta <= 0.0:
		return
	var seconds := _join_seconds(lead) if starts else _carry_jump_seconds
	var watch := FrameRate.full_motion and _ready > 1
	# The feet as asked, before the bones above them move.
	var feet: Array[Transform3D] = []
	for leg: Array in legs:
		feet.append(to_world * skeleton.get_bone_global_pose(leg[2]))
	if step_to != Vector3.INF and kicking >= 0:
		feet[1 - kicking].origin = step_to
	starts = starts and _ready > 0
	var goes := _one_by_one(starts and steps and (lead <= 0.0 or lead > _carry_wait_lead), starts, feet)
	_read(skeleton, bones)
	var jumps := _find_jumps(delta, bones, legs, feet) if watch and not starts else {}
	var moved := _join_bones(delta, skeleton, bones, starts, jumps, seconds, legs[kicking] if kicking >= 0 else [])
	var hips_at := skeleton.get_bone_pose_position(hips)
	var hips_gap := _places[0].follow(delta, hips_at, starts, maxf(seconds, hips_seconds), INF)
	if hips_gap != Vector3.ZERO:
		skeleton.set_bone_pose_position(hips, hips_at + hips_gap)
		moved = true
	for i in range(legs.size()):
		var place := _places[i + 1]
		var quick := _carry_kick_seconds if i == kicking and not starts else seconds
		place.reach = _carry_step_reach if steps_in and i != kicking else -1.0
		if step_to != Vector3.INF and i != kicking:
			quick = step_seconds
		var gap := place.follow(delta, feet[i].origin, starts or goes == i or jumps.has(legs[i][2]), quick, 1.6 if step_to == Vector3.INF else 3.0)
		away[i] = gap.length()
		if place.just_started:
			var turn := _foot_turns[i] * feet[i].basis.get_rotation_quaternion().inverse()
			_foot_turn_gaps[i] = turn if turn.w >= 0.0 else -turn
		var foot := feet[i]
		if moved or place.playing() or _waits == i or step_to != Vector3.INF:
			moved = true
			foot = _foot_between(to_world * skeleton.get_bone_global_pose(legs[i][2]), foot, gap, i, delta)
			_stand(skeleton, legs[i], to_world.affine_inverse() * foot, hinges[i], knees_ahead)
		_joined[i] = place.playing()
		_asked_high[i] = feet[i].origin.y
		_foot_turns[i] = foot.basis.get_rotation_quaternion()
	var was := _shown_before
	_shown_before = _shown
	_shown = was
	for k in range(bones.size()):
		_shown[k] = _turn_shown(skeleton, bones[k]) if moved else _asked[k]
	if _ready == 0:
		_shown_before.assign(_shown)
	was = _raw_before
	_raw_before = _raw
	_raw = _asked
	_asked = was
	_ready = mini(_ready + 1, 3)
	_last_delta = delta


## He stands on both feet and the new movement wants both elsewhere: one steps, then the other. Both at once would slide.
## `feet` as asked: the one that waits is asked to stay. Returns the foot that goes now after its wait (-1: none).
func _one_by_one(may: bool, starts: bool, feet: Array[Transform3D]) -> int:
	if starts:
		_waits = -1
		if may and kicking < 0 and _ready > 2:
			var far: Array[float] = [0.0, 0.0]
			for i in range(2):
				var place := _places[i + 1]
				var stands := place.shown().y + (Basis(_foot_turns[i]) * toes[i]).y - floors < 0.03 and place.speed().length() < _carry_wait_speed
				far[i] = (place.shown() - feet[i].origin).slide(Vector3.UP).length() if stands else 0.0
			if minf(far[0], far[1]) > _carry_wait_from:
				_waits = 0 if far[0] < far[1] else 1
				_wait_at = Transform3D(Basis(_foot_turns[_waits]), _places[_waits + 1].shown())
	elif _waits >= 0:
		var first := _places[2 - _waits].glide
		if not first.playing() or first.left() < _carry_wait_until:
			var goes := _waits
			_waits = -1
			return goes
	if _waits >= 0:
		feet[_waits] = _wait_at
	return -1


## Where a foot goes while its leg is joined: high in the air as the leg swings, near the ground along
## its own way in the world (a foot that stands does not move, one that comes down lands where it must).
func _foot_between(swung: Transform3D, asked: Transform3D, gap: Vector3, i: int, delta: float) -> Transform3D:
	var glide := _places[i + 1].glide
	var part := glide.left() if glide.playing() else 0.0
	var at := asked.origin + gap
	# A foot that is asked to stand near here is down before its join is over: it does not hover over its place.
	var sole := asked.origin.y + (asked.basis.orthonormalized() * toes[i]).y - floors
	at.y -= maxf(0.0, gap.y) * (1.0 - smoothstep(_carry_down_until, 1.0, part)) * (1.0 - smoothstep(0.02, 0.07, sole)) \
		* (1.0 - smoothstep(_carry_down_near, _carry_down_far, Vector2(gap.x, gap.z).length()))
	# It steps over the ground, it does not slide on it.
	at.y += pow(maxf(0.0, sin(part * PI)), 1.5) * (1.0 - smoothstep(0.12, 0.25, at.y)) \
		* minf(_carry_step_lift, Vector2(glide.gap.x, glide.gap.z).length() * 0.7)
	if steps_in and i != kicking:
		at.y = maxf(at.y, asked.origin.y + minf(_carry_step_lift if step_to == Vector3.INF else _carry_step_high, Vector2(gap.x, gap.z).length() * _carry_step_over))
	var turn := Quaternion.IDENTITY.slerp(_foot_turn_gaps[i], part) * asked.basis.get_rotation_quaternion()
	var wanted := 0.0 if _swing_leaves(i) else 1.0 - smoothstep(_carry_low, _carry_high, minf(at.y, swung.origin.y))
	# It does not change its mind at once.
	_low[i] = wanted if _places[i + 1].just_started or part <= 0.0 else move_toward(_low[i], wanted, _carry_low_rate * delta)
	if step_to != Vector3.INF and i != kicking:
		_low[i] = 1.0
	var low := _low[i]
	var foot := Transform3D(Basis(swung.basis.get_rotation_quaternion().slerp(turn, low)), swung.origin.lerp(at, low))
	# Whatever its way, not lower than both feet it goes between.
	var under := minf(asked.origin.y + (asked.basis.orthonormalized() * toes[i]).y, floors) - (foot.origin.y + (foot.basis * toes[i]).y)
	foot.origin.y += maxf(0.0, under)
	if step_to != Vector3.INF and i != kicking:
		# Its toes hang as it comes: they pass over the ground too.
		foot.origin.y += maxf(0.0, minf(_carry_step_high, Vector2(gap.x, gap.z).length() * _carry_step_over) - (foot.origin.y + (foot.basis * toes[i]).y - floors))
	if i != kicking:
		# Nor far above both: the speed it had does not throw it up in the air.
		# Joined again before the first join is over, it counts from where it should have been.
		if _places[i + 1].just_started or not _joined[i]:
			_from_high[i] = maxf(_from_high[i], _asked_high[i]) if _joined[i] else _asked_high[i]
		else:
			# It comes down as a foot does that has to carry him.
			_from_high[i] = maxf(asked.origin.y, _from_high[i] - _carry_over_falls * delta)
		var over := foot.origin.y - maxf(_from_high[i], asked.origin.y) - _carry_over_free
		if over > 0.0:
			var most := _carry_over_most
			foot.origin.y += most * (1.0 - exp(-over / most)) - over
	return foot


func _swing_leaves(i: int) -> bool:
	return i == kicking and not _leaves.is_empty() and _places[i + 1].glide.playing()


## The bones that change their speed too much in one picture. A leg goes all together.
func _find_jumps(delta: float, bones: Array[int], legs: Array, feet: Array[Transform3D]) -> Dictionary:
	# The middle of a turn asked for, against the one before and the one before that: half the change of speed.
	var most_turn := pow(_carry_jump_turn * delta * 0.5, 2.0)
	var jumps := {}
	for k in range(bones.size()):
		if not _learns.has(k):
			if (_asked[k] - _raw[k] * 2.0 + _raw_before[k]).length_squared() > most_turn:
				jumps[bones[k]] = true
	for i in range(legs.size()):
		var most := _carry_kick_change if i == kicking else _carry_jump_change
		var leg: Array = legs[i]
		if _swing_leaves(i):
			# On its way from the pose he was in: it goes as fast as the swing asks.
			for part in range(3):
				jumps.erase(leg[part])
			continue
		if _places[i + 1].jumps(delta, feet[i].origin, most) or i != kicking and (jumps.has(leg[0]) or jumps.has(leg[1])):
			for part in range(3):
				jumps[leg[part]] = true
		else:
			# The leg that kicks: only its foot tells.
			for part in range(3):
				jumps.erase(leg[part])
	return jumps


## The bones' turns: what is left of each gap in front of the turn asked for. True when one is not closed.
func _join_bones(delta: float, skeleton: Skeleton3D, bones: Array[int], starts: bool, jumps: Dictionary, seconds: float, swings: Array) -> bool:
	# The parts that started at the last picture: how fast the new movement goes is known now.
	var slow := _carry_slow_turn
	for n in range(_new.size()):
		var k := _new[n]
		var asked := _vector(_asked[k] * _raw[k].inverse()) / delta
		var glide := _glides[k]
		glide.start(glide.gap, _new_speed[n] - asked, _new_seconds[n], slow, _carry_far_turn)
	_new.clear()
	_new_speed.clear()
	_new_seconds.clear()
	_learns.clear()
	var arms_join := {}
	if starts:
		_leaves.clear()
		arms_join = _arms_join(bones, seconds)
	var any := false
	for k in range(bones.size()):
		var asked := _asked[k]
		var glide := _glides[k]
		if starts or jumps.has(bones[k]):
			# It goes on as it went for one picture more, and leaves for the new movement from there.
			var speed := (_vector(_shown[k] * _shown_before[k].inverse()) / _last_delta).limit_length(_carry_fastest_turn) if _ready > 1 else Vector3.ZERO
			var from := _turn(speed * delta) * _shown[k]
			if starts and swings.has(bones[k]):
				_leaves[k] = [from, speed.limit_length(_carry_swing_fastest)]
				glide.start(Vector3.ZERO, Vector3.ZERO, seconds, slow)
				_put(skeleton, bones[k], from)
				any = true
				continue
			_leaves.erase(k)
			var own: float = arms_join.get(bones[k], seconds)
			glide.start(_vector(from * asked.inverse()), Vector3.ZERO, own, slow)
			_new.append(k)
			_learns[k] = true
			_new_speed.append(speed)
			_new_seconds.append(own)
			_put(skeleton, bones[k], from)
			any = true
		elif glide.playing():
			if _leaves.has(k):
				var left := glide.pass_time(delta)
				var from: Quaternion = _turn((_leaves[k][1] as Vector3) * glide.drift()) * (_leaves[k][0] as Quaternion)
				_put(skeleton, bones[k], asked.slerp(from, left).normalized())
			else:
				_put(skeleton, bones[k], (_turn(glide.step(delta)) * asked).normalized())
			any = true
	return any


## Seconds each of the `arms` takes to join, all its bones together: as long as the rest of him, longer when its farthest turn would go
## faster than an arm does (a gap that closes softly is at 1.875 times its mean speed halfway). Bone -> seconds.
func _arms_join(bones: Array[int], seconds: float) -> Dictionary:
	var join := {}
	for arm: Array in arms:
		var far := 0.0
		for bone: int in arm:
			var k := bones.find(bone)
			if k >= 0:
				far = maxf(far, _shown[k].angle_to(_asked[k]))
		for bone: int in arm:
			join[bone] = clampf(far * 1.875 / _carry_arm_fastest, seconds, maxf(seconds, _carry_arm_most))
	return join


## The turns the movements ask for, each on the same side as the one before (a turn has two numbers).
func _read(skeleton: Skeleton3D, bones: Array[int]) -> void:
	for k in range(bones.size()):
		var turn := skeleton.get_bone_pose_rotation(bones[k])
		if bones[k] == _hips_bone:
			turn = _way * turn
		_asked[k] = turn if turn.dot(_raw[k]) >= 0.0 else -turn
	if _ready == 0:
		_raw.assign(_asked)
		_raw_before.assign(_asked)


## The turn of a bone in its parent; the hips' in the world.
func _turn_shown(skeleton: Skeleton3D, bone: int) -> Quaternion:
	var turn := skeleton.get_bone_pose_rotation(bone)
	return _way * turn if bone == _hips_bone else turn


func _put(skeleton: Skeleton3D, bone: int, turn: Quaternion) -> void:
	skeleton.set_bone_pose_rotation(bone, _way.inverse() * turn if bone == _hips_bone else turn)


func _setup(count: int) -> void:
	_glides.clear()
	for k in range(count):
		_glides.append(Glide.new())
	for list: Array[Quaternion] in [_asked, _raw, _raw_before, _shown, _shown_before]:
		list.resize(count)
		list.fill(Quaternion.IDENTITY)
	_ready = 0


## Bends the leg so that its foot is where it stood.
static func _stand(skeleton: Skeleton3D, leg: Array, foot: Transform3D, hinge: Vector3, ahead: float = 0.0) -> void:
	var thigh := skeleton.get_bone_global_pose(leg[0])
	var shin := skeleton.get_bone_global_pose(leg[1])
	var ankle := skeleton.get_bone_global_pose(leg[2]).origin
	var turns := LimbSolver.solve(thigh.origin, shin.origin, ankle, foot.origin, 0.999,
		Vector3.BACK * thigh.origin.distance_to(shin.origin) * ahead, true, thigh.basis * hinge)
	var above := skeleton.get_bone_global_pose(skeleton.get_bone_parent(leg[0])).basis
	var new_thigh := (turns[0] as Basis) * thigh.basis
	var new_shin := (turns[1] as Basis) * shin.basis
	for step: Array in [[leg[0], above, new_thigh], [leg[1], new_thigh, new_shin], [leg[2], new_shin, foot.basis]]:
		skeleton.set_bone_pose_rotation(step[0], ((step[1] as Basis).inverse() * (step[2] as Basis)).get_rotation_quaternion())


## Seconds a new movement takes to be joined.
func _join_seconds(lead: float) -> float:
	# A shot has its last step for that: the pose he was in is gone before the leg is back, or it would hide the swing.
	var most := _carry_seconds if knees_ahead <= 0.0 else _carry_shot_seconds
	if lead < 0.0:
		return -lead
	if lead > 0.0:
		# The foot has to be free when it meets the ball.
		return clampf(lead * _carry_lead_share, _carry_seconds_min, most)
	return most


## A turn as an axis times its angle (radians), and back.
static func _vector(turn: Quaternion) -> Vector3:
	var q := turn if turn.w >= 0.0 else -turn
	var side := Vector3(q.x, q.y, q.z)
	var size := side.length()
	return side * 2.0 if size < 0.0001 else side * (2.0 * atan2(size, q.w) / size)


static func _turn(vector: Vector3) -> Quaternion:
	var angle := vector.length()
	return Quaternion.IDENTITY if angle < 0.00001 else Quaternion(vector / angle, angle)


## animation.json, asked for many times a picture.
static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return _numbers.get(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _carry_arm_fastest: float = _n("carry_arm_fastest", 10.0)
var _carry_arm_most: float = _n("carry_arm_most", 0.25)
var _carry_down_far: float = _n("carry_down_far", 0.25)
var _carry_down_near: float = _n("carry_down_near", 0.08)
var _carry_down_until: float = _n("carry_down_until", 0.6)
var _carry_far_turn: float = _n("carry_far_turn", 0.3)
var _carry_fastest_turn: float = _n("carry_fastest_turn", 22.0)
var _carry_high: float = _n("carry_high", 0.32)
var _carry_jump_change: float = _n("carry_jump_change", 7.0)
var _carry_jump_seconds: float = _n("carry_jump_seconds", 0.12)
var _carry_jump_turn: float = _n("carry_jump_turn", 14.0)
var _carry_kick_change: float = _n("carry_kick_change", 16.0)
var _carry_kick_seconds: float = _n("carry_kick_seconds", 0.05)
var _carry_lead_share: float = _n("carry_lead_share", 0.8)
var _carry_low: float = _n("carry_low", 0.12)
var _carry_low_rate: float = _n("carry_low_rate", 8.0)
var _carry_over_falls: float = _n("carry_over_falls", 3.0)
var _carry_over_free: float = _n("carry_over_free", 0.04)
var _carry_over_most: float = _n("carry_over_most", 0.06)
var _carry_seconds: float = _n("carry_seconds", 0.16)
var _carry_seconds_min: float = _n("carry_seconds_min", 0.06)
var _carry_shot_seconds: float = _n("carry_shot_seconds", 0.12)
var _carry_slow_turn: float = _n("carry_slow_turn", 250.0)
var _carry_step_high: float = _n("carry_step_high", 0.06)
var _carry_step_lift: float = _n("carry_step_lift", 0.07)
var _carry_step_over: float = _n("carry_step_over", 0.5)
var _carry_step_reach: float = _n("carry_step_reach", 0.03)
var _carry_swing_fastest: float = _n("carry_swing_fastest", 12.0)
var _carry_wait_from: float = _n("carry_wait_from", 0.06)
var _carry_wait_lead: float = _n("carry_wait_lead", 0.25)
var _carry_wait_speed: float = _n("carry_wait_speed", 0.4)
var _carry_wait_until: float = _n("carry_wait_until", 0.1)
