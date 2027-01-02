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
## Each foot stands on the ground, as asked (FootPlanter).
var stands: Array[bool] = [false, false]
## The movement that starts has turned the player at once (GetUp: he falls the way he faces, recorded from the way he will look).
var turned: bool = false
## The foot that plays the ball in a touch (0 left, 1 right, -1 none) and how much it is on it (0..1): what is left of its join is gone by
## then, or it would pass beside the ball.
var on_ball: int = -1
var ball_share: float = 0.0
var _given: Array[float] = [0.0, 0.0]
## Each foot was put elsewhere after this in the last picture (drawn); a movement has begun from there now.
var _moved: Array[bool] = [false, false]
var from_drawn: Array[bool] = [false, false]
var _joins: PoseJoin = PoseJoin.new()
var _steps_over: FootJoin = FootJoin.new()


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
	var seconds := _joins._join_seconds(self, lead) if starts else _carry_jump_seconds
	var watch := FrameRate.full_motion and _ready > 1
	# The feet as asked, before the bones above them move.
	var feet: Array[Transform3D] = []
	for leg: Array in legs:
		feet.append(to_world * skeleton.get_bone_global_pose(leg[2]))
	if starts and kicking >= 0 and knees_ahead > 0.0 and lead > _carry_wait_lead and _ready > 1:
		# The leg that swings is still in front of him, on the ball it has just touched: it goes back no faster than a leg does, and there is time.
		var way_back := Vector2(feet[kicking].origin.x - _places[kicking + 1].shown().x, feet[kicking].origin.z - _places[kicking + 1].shown().z).length()
		seconds = clampf(way_back * 1.875 / _carry_swing_goes, seconds, maxf(seconds, lead - _carry_swing_free))
	if step_to != Vector3.INF and kicking >= 0:
		feet[1 - kicking].origin = step_to
	starts = starts and _ready > 0
	var goes := _steps_over._one_by_one(self, starts and steps and (lead <= 0.0 or lead > _carry_wait_lead), starts, feet)
	_read(skeleton, bones)
	var jumps := _find_jumps(delta, bones, legs, feet) if watch and not starts else {}
	var moved := _joins._join_bones(self, delta, skeleton, bones, starts, jumps, seconds, legs[kicking] if kicking >= 0 else [])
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
		from_drawn[i] = _moved[i] and place.just_started
		_moved[i] = false
		if place.just_started:
			var turn := _foot_turns[i] * feet[i].basis.get_rotation_quaternion().inverse()
			_foot_turn_gaps[i] = turn if turn.w >= 0.0 else -turn
		var foot := feet[i]
		if moved or place.playing() or _waits == i or step_to != Vector3.INF:
			moved = true
			foot = _steps_over._foot_between(self, to_world * skeleton.get_bone_global_pose(legs[i][2]), foot, gap, i, delta)
			_given[i] = maxf(0.0 if place.just_started or not place.playing() else _given[i], ball_share if on_ball == i else 0.0)
			if _given[i] > 0.0:
				foot = Transform3D(Basis(foot.basis.get_rotation_quaternion().slerp(feet[i].basis.get_rotation_quaternion(), _given[i])), foot.origin.lerp(feet[i].origin, _given[i]))
				place.drawn(foot.origin, delta)
			_stand(skeleton, legs[i], to_world.affine_inverse() * foot, hinges[i], knees_ahead)
		_joined[i] = place.playing()
		_asked_high[i] = feet[i].origin.y
		_foot_turns[i] = foot.basis.get_rotation_quaternion()
	var was := _shown_before
	_shown_before = _shown
	_shown = was
	for k in range(bones.size()):
		_shown[k] = _joins._turn_shown(self, skeleton, bones[k]) if moved else _asked[k]
	if _ready == 0:
		_shown_before.assign(_shown)
	was = _raw_before
	_raw_before = _raw
	_raw = _asked
	_asked = was
	_ready = mini(_ready + 1, 3)
	_last_delta = delta


## OneFootDown has put foot `i` on the ground after this: the next movement begins from where it stands, not from where it was going.
func drawn(skeleton: Skeleton3D, bones: Array[int], leg: Array, i: int) -> void:
	var at := skeleton.global_transform * skeleton.get_bone_global_pose(leg[2])
	_places[i + 1].drawn(at.origin, _last_delta)
	_moved[i] = true
	_foot_turns[i] = at.basis.get_rotation_quaternion()
	for part in range(3):
		_shown[bones.find(leg[part])] = _joins._turn_shown(self, skeleton, leg[part])


## Foot `i` goes on at `speed` (world) when the next movement begins, whatever moved it in the last picture.
func goes(i: int, speed: Vector3) -> void:
	_places[i + 1]._shown_speed = speed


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
		if _steps_over._swing_leaves(self, i):
			# On its way from the pose he was in: it goes as fast as the swing asks.
			for part in range(3):
				jumps.erase(leg[part])
			continue
		if _places[i + 1].jumps(delta, feet[i].origin, most) or i != kicking and not stands[i] and (jumps.has(leg[0]) or jumps.has(leg[1])):
			for part in range(3):
				jumps[leg[part]] = true
		else:
			# The leg that kicks: only its foot tells. So does a foot that has just landed: the ground stops it, and its leg with it. Joined as
			# a jump, it went on over the ground, and he set off at a sprint without his second step.
			for part in range(3):
				jumps.erase(leg[part])
	return jumps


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


var _carry_jump_change: float = _n("carry_jump_change", 7.0)
var _carry_jump_seconds: float = _n("carry_jump_seconds", 0.12)
var _carry_jump_turn: float = _n("carry_jump_turn", 14.0)
var _carry_kick_change: float = _n("carry_kick_change", 16.0)
var _carry_kick_seconds: float = _n("carry_kick_seconds", 0.05)
var _carry_swing_free: float = _n("carry_swing_free", 0.12)
var _carry_swing_goes: float = _n("carry_swing_goes", 9.0)
var _carry_step_reach: float = _n("carry_step_reach", 0.03)
var _carry_wait_lead: float = _n("carry_wait_lead", 0.25)
