class_name ModelBody
extends RefCounted
## A skinned 3D body (a Mixamo skeleton) worn instead of the coded one (look only).
## Players wear a human body (body.json human_*, dressed by BodyDress); without one, the character
## of the movements' own file is worn, in one color.
## The model follows the same RigPose as the coded body (running, touches, tackles: each joint
## angle turns the matching bone from its T-pose), and a kick or a pass plays the recorded
## animation on the whole skeleton, blended in and out; running plays a recorded jog in a loop.
## The movements come from one GLB exported by MotionForge Studio (the user's
## animation app): each action plays the movement of the same name (body.json model_clips "anim");
## a kick starts at the moment the movement's ball ("Ballon") leaves the foot. The game moves the
## player on the pitch: only the height of the hips is taken from a movement, never its way forward.
## Other recorded movements (standing, stopping, side steps, more shots) come from the file named by
## "scene" in model_clips. ClipBlender mixes the movements; LimbPlacer then plants the feet, leans the
## body, and brings the foot or the hands to the ball.
## Files and numbers: data/config/body.json (model_*), data/config/animation.json (model_clip_*).

## The name of the body he wears (its file, places.json).
var worn: String = ""
var _model: Node3D
var _skeleton: Skeleton3D
var _bones: Dictionary = {}
var _clips: Dictionary = {}
var _unit: float = 1.0
var _meshes: Array[MeshInstance3D] = []
var _setups: Dictionary = {}
var _blender: ClipBlender = ClipBlender.new()
## Feet, hands, leans and look: set by PlayerAnimator before apply().
var limbs: LimbPlacer = LimbPlacer.new()
## Each new movement starts from the pose he is in; `started` changes when one starts (ModelDriver).
var started: int = 0
var started_lead: float = 0.0
## The kicks after which the stride is set to the foot that stood (the hard shots and the wing cross do it themselves).
const KICKS_ON: Array[String] = ["kick", "kick_power", "kick_placed", "kick_long", "chip", "volley", "pass", "pass_long"]
var _landed_for: int = -1
var _placed: int = 0
var _carry: PoseCarry = PoseCarry.new()
var _hard: HardShot = HardShot.new()
var _wing: WingCross = WingCross.new()
## The helper bones that make the joints bend like flesh; null for a body without them.
var _joints: JointHelpers = null
## The five joints of a back whose skin does not follow the three of the movements; null for a body without them.
var _five: BackJoints = null
## The top, the front and the back of each shoulder; null for a body whose shoulders follow the chest and the arm alone.
var _shoulders: ShoulderJoints = null
var _hands: SoftHands = null
var _limits: JointLimits = null
var _around: HandsApart = null
var _ground: GroundKeeper = GroundKeeper.new()
var _palms: HandsDown = HandsDown.new()
var _hold: FootHold = FootHold.new()
var _weight: FootWeight = FootWeight.new()
var _skims: FootSkims = FootSkims.new()
var _one_down: OneFootDown = OneFootDown.new()
## How fast he goes (world, flat), and whether this movement leaves the ground: then no foot is called down (OneFootDown).
var goes: Vector3 = Vector3.ZERO
var may_fly: bool = false
var _toes: ToeBend = ToeBend.new()
var _arms: ArmWeight = ArmWeight.new()
## The movements were read for this picture (not at every one on a slow phone).
var _read_now: bool = true
var _legs_apart: LegsApart = LegsApart.new()
## His shape for the ball, and his feet out of it: the middle of the ball as it is drawn (INF: none, or it is in his hands).
var shape: BodyShape = BodyShape.new()
var _ball_apart: BallApart = BallApart.new()
var ball_drawn: Vector3 = Vector3.INF
var ball_round: float = 0.132
var _spine_most: Vector4 = Vector4.ONE
## How far his chest may be turned from his hips in this picture (radians).
var _waist: float = 1.0
var _back: Array[Quaternion] = []
## How much the foot goes to the ball for this touch (0: it could not be there in time).
var touch_share: float = 1.0
var _knees: KneeEase = KneeEase.new()
## The pose of the movements (bones' local turns, place of the hips), before `limbs`.
var _locals: Array[Quaternion] = []
var _hips_at: Vector3 = Vector3.ZERO
var _phase: float = 0.0
var _run: float = 0.0
## How fast he goes (m/s).
var _speed: float = 0.0
var _phase_rate: float = 0.0
var _base_rate: float = 0.0
## How long his strides are beside those of the recording's body (model_gaits): as his legs.
var _stride_size: float = 1.0
## How much he runs backward (0..1): his legs go from one way of running to the other.
var _backward: float = 0.0
var _gait_a: String = "jog"
var _gait_b: String = ""
var _gait_t: float = 0.0
## Seconds for the standing movement, the stop in progress (< 0: none) and its mirror.
var _clock: float = 0.0
var _idle: String = "idle"
var _stop_time: float = -1.0
var _stop_clip: String = "stop"
var _stop_mirror: bool = false
## 1 when he moves sideways without turning (side steps), and to which side (+1 right).
var _side_steps: float = 0.0
## 1: to one side, -1: to the other, between the two while he changes.
var _side_way: float = 1.0
## How much he was moving in his side steps: it stays while he changes sides.
var _side_run: float = 0.0
## He falls, or lies where he fell.
var _falls: bool = false
## He gets up on his hands (HandsDown): 1, and 2 from the moment of the movement he pushes himself up (body.json "hands").
var _gets_up: int = 0
var _tick: int = 0
## Defending in front of the carrier: how much of the low guard stance, and its own cycle.
var guard: float = 0.0
## Hands no higher than so far under his shoulders (m; -1: free), when they would come up before his face (HandsApart).
var hands_under: float = -1.0
## They leave his hips round the outside (HandsApart.wide).
var hands_wide: bool = false
## He slides on the ground.
var sliding: bool = false
var guard_side: float = 1.0
## Body against body: how much of the coded arm (PlayerAnimator._brace) is shown, and which one (+1 right).
var brace: float = 0.0
var brace_side: float = 1.0
## How much of the coded arms of a kick (KickShape) is shown.
var open: float = 0.0
## How much each arm is opened for his balance with the ball (left, right; BallStance).
var balance: Array[float] = [0.0, 0.0]
## The foot that swings at the ball (+1 right, -1 left), 0: none.
var kicking: float = 0.0
## He has played that ball.
var has_struck: bool = false
## How much of the coded arms after a goal (PlayerAnimator._open_arms) is shown.
var cheer: float = 0.0
var _guard_phase: float = 0.0
## keep_trunk: of the last two pictures, and which pictures they are.
var _kept_hips: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _kept_neck: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _kept_when: Array[int] = [-100, -100]
## The number of the picture, where somebody works them out by hand (tests); -1: the engine's.
static var by_hand: int = -1

## How much of the action's recorded movement is played (0..1).
var action_weight: float = 1.0
## One of the user's own passes: how much less of it his hips and legs play (0..1).
var legs_weight: float = 1.0
## Seconds after the ball at which his standing foot leaves the ground in it.
var stand_leaves: float = 0.0
## He plays one of them, or waits for it: the ball is still to come.
var _side_pass: bool = false
## The bones of each arm, from the shoulder to the hand.
var _arm_bones: Array = []

## The moment of the action's recording, when the game decides it (TurnBack); below 0: its own clock.
var clip_at: float = -1.0

## Running with the ball: the cycle goes this much faster (cycles per second), see ModelDriver.
var steer: float = 0.0

## The human body's clothes and look, or null for the plain character.
var dress: BodyDress = null
## Standing with the ball, ready to pass (PassReady): how much, and where in that movement (s).
var ready: float = 0.0
var ready_at: float = 0.0
## How much of it is for a long ball.
var ready_far: float = 0.0
var _apart: float = INF
## The user's own passes (SidePass): how far across his body the one in progress goes, and the one he waits for (degrees;
## ready_side: he waits for one of them).
var across: float = 0.0
var ready_across: float = 0.0
var ready_side: bool = false
## How much the leg he does not kick with goes on running (KickStance.in_stride).
var stride_leg: float = 0.0
## How much of the action's hips and legs is played (0: they go on with his stride).
var own_legs: float = 1.0
## The foot of `limbs.foot_side` passes low over the ground in a trick, it does not stand there (TrickMove).
var passes_low: bool = false


## Loads the model under `parent`, sized to `height` meters. `human`: the path of a human body
## (BodyDress.body_scene), empty for the plain character. `first_step`: where in his stride he begins (0..1): the
## moment a kick leaves waits for his stride, so the same match must begin with the same one. False when it cannot be used.
func build(parent: Node3D, height: float, human: String = "", first_step: float = 0.0) -> bool:
	var scene: PackedScene = ModelLibrary.load_scene(human)
	var is_human := scene != null
	var pack := str(_cfg("model_scene", ""))
	if not is_human:
		scene = ModelLibrary.load_scene(pack)
	if scene == null:
		return false
	_model = scene.instantiate()
	parent.add_child(_model)
	worn = human.get_file().get_basename() if is_human else ""
	# The ball exported with the movements is not part of the player.
	var ball := _model.find_child("Ballon", true, false)
	if ball != null:
		ball.get_parent().remove_child(ball)
		ball.free()
	_skeleton = ModelLibrary.find(_model, "Skeleton3D") as Skeleton3D
	if _skeleton == null:
		_model.queue_free()
		return false
	if not _blender.setup(_skeleton):
		_model.queue_free()
		return false
	_bones = _blender.bones
	_joints = JointHelpers.new()
	if not _joints.setup(_blender):
		_joints = null
	_five = BackJoints.new()
	if not _five.setup(_blender):
		_five = null
	var most: Array = _cfg("spine_most_degrees", [26.0, 70.0, 45.0, 32.0])
	_spine_most = Vector4(deg_to_rad(most[0]), deg_to_rad(most[1]), deg_to_rad(most[2]), deg_to_rad(most[3]))
	_ground.setup(_blender)
	_palms.setup(_blender, human.get_file().get_basename())
	_hold.setup(_blender)
	_weight.setup(_blender)
	_skims.setup(_blender)
	_legs_apart.setup(_blender)
	_arm_bones.clear()
	for arm: String in ["Left", "Right"]:
		_arm_bones.append(["Shoulder", "Arm", "ForeArm", "Hand"].map(func(part: String) -> int: return int(_bones.get(arm + part, -1))))
	_arms.setup(_blender, _arm_bones)
	_around = HandsApart.new()
	if not _around.setup(_blender):
		_around = null
	_limits = JointLimits.new()
	_limits.setup(_blender)
	_hands = SoftHands.new()
	if not _hands.setup(_blender):
		_hands = null
	limbs.setup(_blender, BodyDress.is_photo(human))
	_one_down.setup(_blender, limbs.legs())
	_toes.setup(_blender, limbs.legs())
	ball_round = float(Config.get_value("ball", "radius", 0.11)) * float(_anim_cfg("ball_visual_scale", 1.2))
	_locals.resize(_skeleton.get_bone_count())
	var top := float(_skeleton.get_bone_global_rest(_bones.get("HeadTop_End", _bones["Neck"])).origin.y)
	var low := float(_skeleton.get_bone_global_rest(_bones.get("LeftToeBase", _bones["LeftLeg"])).origin.y)
	var skeleton_scale := absf((_model.global_transform.affine_inverse() * _skeleton.global_transform).basis.get_scale().y)
	var tall := maxf(0.01, (top - low) * skeleton_scale)
	var factor := height / tall
	_model.scale = Vector3.ONE * factor
	_model.position = Vector3(0.0, -low * skeleton_scale * factor + float(_cfg("human_foot_height" if is_human else "model_foot_height", 0.03)), 0.0)
	_unit = maxf(0.0001, skeleton_scale * factor)
	shape.setup(_blender, limbs.legs())
	_ball_apart.setup(_blender, shape)
	_collect_meshes(_model)
	_shoulders = ShoulderJoints.new()
	if _meshes.is_empty() or not _shoulders.setup(_blender, worn, _meshes[0].skin, _five):
		_shoulders = null
	if is_human:
		dress = BodyDress.new()
		dress.wear(_meshes, human)
		if LighterCopy.wear(_meshes, human, _skeleton) == null:
			ShadowTwin.wear(_meshes, human, _skeleton)
	if bool(_cfg("model_hide_joints", false)):
		for mesh in _meshes:
			if mesh.name.to_lower().contains("joint"):
				mesh.visible = false
	_load_clips(pack)
	_phase = fposmod(first_step, 1.0)
	_clock = _phase * 10.0
	# Not everybody stands the same way.
	_idle = "idle_b" if _phase > 0.5 and _clips.has("idle_b") else "idle"
	return true


## Removes the body from the player: somebody else takes his place.
func take_off() -> void:
	_model.hide()
	_model.queue_free()


## The recorded movements, with this body's hips height over the one of their skeleton.
func _load_clips(pack: String) -> void:
	_setups = ModelLibrary.clips(_cfg("model_clips", {}), pack, str(_cfg("model_folder", "")))
	for action: String in _setups:
		var setup: Dictionary = _setups[action]
		_clips[action] = setup["animation"]
		_blender.know(setup["animation"])
		setup["hips_ratio"] = _skeleton.get_bone_rest(_bones["Hips"]).origin.y / ModelLibrary.hips_height(str(setup.get("scene", pack)))
	if not (_cfg("model_gaits", []) as Array).is_empty():
		_stride_size = float((_setups[str(_cfg("model_gaits", [])[0]["clip"])] as Dictionary)["hips_ratio"]) * _unit


## Put in place for a restart: he stands there, joined to nothing he did before.
func reset() -> void:
	_stop_time = -1.0
	_side_steps = 0.0
	guard = 0.0
	brace = 0.0
	cheer = 0.0
	_carry.reset()
	_knees.reset()
	if _limits != null:
		_limits.reset()
	_hold.reset()
	_weight.reset()
	_skims.reset()
	_one_down.reset()
	_toes.reset()
	_arms.reset()
	_legs_apart.reset()
	_ball_apart.reset()
	if _around != null:
		_around.reset()
	if _hands != null:
		_hands.reset()
	limbs.reset()


## The shoulder (world) that is on the side of `from`.
func shoulder_toward(from: Vector3) -> Vector3:
	var left := _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones["LeftArm"]).origin
	var right := _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones["RightArm"]).origin
	return left if left.distance_to(from) < right.distance_to(from) else right


## His hips and his neck, from `place` (where he is drawn), for an opponent who leans on him. He keeps them at the end of each picture
## he is worked out; the others read those of the picture before. So nobody looks at bones that somebody else is moving on another
## core, and it does not matter who is worked out first (BodyCrew).
func keep_trunk(place: Vector3) -> void:
	var now := _picture()
	var i := 0 if _kept_when[0] <= _kept_when[1] else 1
	if now == _kept_when[1 - i]:
		i = 1 - i
	_kept_when[i] = now
	_kept_hips[i] = _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones["Hips"]).origin - place
	_kept_neck[i] = _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones["Neck"]).origin - place


## Which of the two that he keeps is from the last picture before this one, -1: none.
func _kept() -> int:
	var now := _picture()
	var i := 0 if _kept_when[0] > _kept_when[1] else 1
	if _kept_when[i] >= now:
		i = 1 - i
	return i if _kept_when[i] >= now - 10 and _kept_when[i] < now else -1


static func _picture() -> int:
	return by_hand if by_hand >= 0 else Engine.get_process_frames()


## Where his skin is `high` (m, for a man of 1.75 who stands) on the side of `from`: on the line from his hips to his neck, `deep` from
## it. `place`: where he is drawn now.
func body_toward(from: Vector3, high: float, deep: float, place: Vector3) -> Vector3:
	var i := _kept()
	# The share of his trunk at that height as he stands: bent or low, it goes with him.
	var share := clampf((high - 0.98) / 0.5, 0.0, 1.0)
	var at := place + (_kept_hips[i].lerp(_kept_neck[i], share) if i >= 0 else Vector3.UP * high * shape.size)
	return at + Vector3(from.x - at.x, 0.0, from.z - at.z).limit_length(deep * shape.size)


## The middle of a ball that lies on the palm of his right (+1) or left (-1) hand (world): on it, not in it.
func hand(side: float) -> Vector3:
	var pose := _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones["RightHand" if side > 0.0 else "LeftHand"])
	return pose.origin + pose.basis.orthonormalized().y * float(_cfg("model_hand_ball", 0.09)) + palm_way(side) * (ball_round + float(_cfg("model_hand_palm", 0.02))) \
		+ Vector3.DOWN * (ball_round - float(Config.get_value("ball", "radius", 0.11)))


## The way the palm that throws looks (world). Where the movement turns it to the ground, the ball would hang under it: it looks up
## as much (KeeperGrip turns the hand).
func palm_way(side: float) -> Vector3:
	var bone: int = _bones["RightHand" if side > 0.0 else "LeftHand"]
	var turned := (_skeleton.global_transform * _skeleton.get_bone_global_pose(bone)).basis.orthonormalized()
	# At rest his arms are out and his palms look down.
	var way := (turned * (_blender.rest_global[bone].inverse() * Vector3.DOWN).slide(Vector3.UP)).normalized()
	way.y = absf(way.y)
	return way.slide(turned.y).normalized()


## His arms have been moved after apply() (TogetherHands): the helper bones follow.
func rejoin() -> void:
	if _joints != null:
		_joints.finish()
	if _shoulders != null:
		_shoulders.finish()


## The bones that make his pose, the hips first (GoalTape). The others follow them (_bend_skin).
func posed_bones() -> PackedInt32Array:
	return PackedInt32Array(_blender.active)


## Writes his pose as it is drawn: the turns of these bones into `turns`, from place `from` on. Returns where his hips are.
func write_pose(bones: PackedInt32Array, turns: Array[Quaternion], from: int) -> Vector3:
	for bone in bones:
		turns[from] = _skeleton.get_bone_pose_rotation(bone)
		from += 1
	return _skeleton.get_bone_pose_position(int(_bones["Hips"]))


## Shows a pose written before: `share` of the way from the one at place `a` of `turns` to the one at `b`. His clothes follow it,
## at `speed` (m/s, world).
func show_pose(delta: float, speed: Vector3, bones: PackedInt32Array, hips: Vector3, turns: Array[Quaternion], a: int, b: int, share: float) -> void:
	_skeleton.set_bone_pose_position(int(_bones["Hips"]), hips)
	for i in range(bones.size()):
		_skeleton.set_bone_pose_rotation(bones[i], turns[a + i].slerp(turns[b + i], share))
	_bend_skin()
	if dress != null:
		dress.blow(delta, speed, way())


## How high the bottom of his neck is (world), as he was last drawn.
func neck_height() -> float:
	return (_skeleton.global_transform * _skeleton.get_bone_global_pose(_bones["Neck"])).origin.y


## How tall he is, as his player's height (m).
func tall() -> float:
	return _model.global_basis.get_scale().y / _model.scale.y * float(_cfg("reference_height", 1.75))


## Where the body stands (world).
func place() -> Vector3:
	return _model.global_position


## How deep a ball there would be in his chest or belly (world, the way out of the ball), as he was at the last picture.
func ball_inside(ball: Vector3) -> Vector3:
	var to_world := _skeleton.global_transform
	var low := to_world * _skeleton.get_bone_global_pose(_bones["Hips"]).origin
	var high := to_world * _skeleton.get_bone_global_pose(_bones["Neck"]).origin
	var away := Geometry3D.get_closest_point_to_segment(ball, low, high) - ball
	var deep := float(_cfg("model_ball_room", 0.27)) - away.length()
	away.y = 0.0
	return away.normalized() * maxf(0.0, deep) if away.length() > 0.02 else Vector3.ZERO


## How the body is turned in the world.
func way() -> Basis:
	return _model.global_basis


## Turns the body by `yaw` from where the player faces (a kick to the side).
func turn(yaw: float) -> void:
	_model.rotation.y = yaw


func turned() -> float:
	return _model.rotation.y


func length_of(action: String) -> float:
	return (_clips[action] as Animation).length if _clips.has(action) else 0.0


func has_clip(action: String) -> bool:
	return _clips.has(action)


## The movement keeps something of its own that is held back in the others ("own_arms" in body.json: his arms as high as
## recorded, and no lean of the run added to his own).
func keeps(action: String, what: String) -> bool:
	return _setups.has(action) and bool((_setups[action] as Dictionary).get(what, false))


## His size beside the skeleton of `action`'s movement (m of the world for one of the movement).
func size_for(action: String) -> float:
	return float((_setups[action] as Dictionary)["hips_ratio"]) * _unit if _setups.has(action) else 1.0


## How far his hips are from his place at this moment of a movement on the spot (world, flat): over the feet, as recorded.
func hips_beside(action: String, at: float, mirror: bool) -> Vector3:
	if not _clips.has(action):
		return Vector3.ZERO
	var there := _blender.hips_beside(_clips[action], at) * float((_setups[action] as Dictionary)["hips_ratio"])
	return _skeleton.global_basis * Vector3(-there.x if mirror else there.x, 0.0, there.y)


## The entry of a recorded movement (body.json model_clips).
func setup_of(action: String) -> Dictionary:
	return _setups[action]


## He brakes to a stop: from a walk the recorded one, from a `run` the one that digs in with the foot that lands now.
func stop(run: bool) -> void:
	if stopping():
		return
	_stop_clip = "stop_run" if run and _clips.has("stop_run") else "stop"
	if _clips.has(_stop_clip):
		_stop_time = 0.0
		_stop_mirror = fposmod(_phase - float(_cfg("model_left_front_phase", 0.22)) + 0.42, 1.0) > 0.5 if run else _phase < 0.5


func stopping() -> bool:
	return _stop_time >= 0.0


func cancel_stop() -> void:
	_stop_time = -1.0


## Which foot swings forward `seconds` from now at this speed (+1 right, -1 left): the one that
## can touch the ball in its stride.
func swinging_foot(seconds: float) -> float:
	var ahead := fposmod(_phase + _phase_rate * seconds - float(_cfg("model_left_front_phase", 0.22)) + 0.25, 1.0)
	return -1.0 if ahead < 0.5 else 1.0


## The foot (+1 right, -1 left) that can best take the ball `seconds` from now: the one his stride brings in front,
## unless the other one is already far nearer. In a `movement` that is not his stride, the nearer one that is not standing.
func touch_foot(seconds: float, movement: bool) -> float:
	var usual := swinging_foot(seconds)
	var way := _model.global_basis.z
	way = Vector3(way.x, 0.0, way.z).normalized()
	var ahead: Array[float] = [0.0, 0.0]
	for i in range(2):
		ahead[i] = (limbs.foot_at[i] - _model.global_position).dot(way) - (float(_cfg("model_touch_standing", 0.15)) if limbs.foot_down[i] else 0.0)
	var nearer := 1.0 if ahead[1] > ahead[0] else -1.0
	return nearer if movement or absf(ahead[1] - ahead[0]) > float(_cfg("model_touch_nearer", 0.4)) else usual


## `foot`, or the other one when that one is too far behind to come to the ball `at` within `seconds` and the other is
## much nearer: nobody throws a leg from behind him in a tenth of a second.
func nearer_foot(foot: float, at: Vector3, seconds: float) -> float:
	var away: Array[float] = [0.0, 0.0]
	for i in range(2):
		# Where it will be: the foot that swings forward, not the one that goes back under him and would be thrown there and back.
		var there := limbs.foot_at[i] + limbs.foot_speed[i] * seconds * float(_cfg("model_touch_foresees", 0.6))
		away[i] = Vector2(there.x - at.x, there.z - at.z).length()
	var wanted := 1 if foot > 0.0 else 0
	var most := maxf(0.1, seconds) * float(_cfg("model_touch_foot_speed", 8.0))
	if away[wanted] > most and away[1 - wanted] < away[wanted] * float(_cfg("model_touch_other", 0.85)):
		foot = -foot
	# Neither can be there in time (the ball is left behind a turn): the leg goes on with its stride, it is not thrown at it.
	var short := away[1 if foot > 0.0 else 0] / most
	touch_share = 1.0 - smoothstep(float(_cfg("model_touch_far_from", 0.8)), float(_cfg("model_touch_far_to", 1.05)), short)
	return foot


## He is about to touch the ball: his stride goes to the moment when that foot (+1 right, -1 left) will be
## in front `seconds` from now. PoseCarry joins his legs to it; without it the foot leaves its stride for
## the ball and comes back to a stride where it is still behind.
func meet_ball(seconds: float, foot: float) -> void:
	var front := float(_cfg("model_left_front_phase", 0.22)) + (0.5 if foot > 0.0 else 0.0) - float(_cfg("model_touch_before_front", 0.03))
	var error := fposmod(front - _phase - _base_rate * seconds + 0.5, 1.0) - 0.5
	if absf(error) < float(_cfg("model_touch_shift_most", 0.36)):
		# The stride can hurry or wait a little by itself (ModelDriver._steer).
		var own := _base_rate * seconds * 0.4
		_phase = fposmod(_phase + error - clampf(error, -own, own), 1.0)


## The hard shot that suits the stride he is in (HardShot).
func hard_shot(foot: float, first_time: bool, recent: Array[String]) -> String:
	return HardShot.choose(_phase, foot, _run, first_time, recent, _speed)


## Seconds before the ball that a hard shot (`which` movement) needs from the stride he is in.
func hard_step(which: String, foot: float) -> float:
	return HardShot.lead_for(which, _phase, foot, _run)


## The same for a cross from the wing (WingCross).
func wing_step(foot: float) -> float:
	return WingCross.lead_for(_phase, foot, _run)


## Where the stride is: 1 when his weight is on the right leg, -1 on the left one.
func over_right_leg() -> float:
	return cos((_phase - float(_cfg("model_left_front_phase", 0.22)) + 0.25) * TAU) * -1.0


## A movement of his legs is over and he runs again: his stride goes on from where his feet are (the foot that is in
## front comes down, the other one leaves), not from where it would be without that movement. `way`: where he runs.
func meet_stride(way: Vector3, delta: float) -> void:
	var apart := (limbs.foot_at[0] - limbs.foot_at[1]).dot(way)
	var rate := (apart - _apart) / maxf(delta, 0.001) if _apart != INF else 0.0
	# Half a stride's length between his feet at most, there and back once per cycle.
	var most := maxf(absf(apart), float(_cfg("stride_apart_most", 0.55)))
	var turning := TAU * maxf(0.8, _base_rate)
	_phase = fposmod(float(_cfg("model_left_front_phase", 0.22)) + atan2(-rate / (turning * most), apart / most) / TAU, 1.0)


## Remembers how far apart his feet are along `way` (meet_stride).
func watch_stride(way: Vector3) -> void:
	_apart = (limbs.foot_at[0] - limbs.foot_at[1]).dot(way)


## How far the cycle is, `seconds` from now, from the nearest moment a foot is in front (cycles, as a
## share of the stride's own speed: + = it must hurry).
func stride_error(seconds: float) -> float:
	var front := float(_cfg("model_left_front_phase", 0.22)) - float(_cfg("model_touch_before_front", 0.03))
	var ahead := fposmod(_phase + _base_rate * seconds - front + 0.25, 0.5) - 0.25
	return -ahead / maxf(0.1, _base_rate)


## One flat color (the plain character only; humans are dressed by `dress`).
func set_kit(kit: Color) -> void:
	for mesh in _meshes:
		var material := StandardMaterial3D.new()
		var joints := mesh.name.to_lower().contains("joint")
		material.albedo_color = kit.darkened(float(_cfg("model_joint_darken", 0.5))) if joints else kit
		material.roughness = 0.8
		mesh.material_override = material


## Advances the walking / running cycle: `speed` m/s over `delta` seconds, `backward` when
## back-pedalling. `moving` (0..1) is how much of the recorded cycle replaces the coded pose
## (0 standing). The cycle is the blend of the two recorded gaits around this speed (model_gaits:
## walk, jog, run, sprint), each loop covering its stride.
## `side_steps`: he moves sideways without turning, to his right (+1) or left (-1); 0: he does not.
func advance(delta: float, speed: float, backward: bool, moving: float, side_steps: float = 0.0) -> void:
	_backward = move_toward(_backward, 1.0 if backward else 0.0, delta / maxf(0.01, float(_cfg("model_backward_seconds", 0.25))))
	_run = moving
	_speed = speed
	_clock += delta
	# Changing sides, he stays low on his legs: the steps to one side become the steps to the other.
	if side_steps != 0.0:
		_side_way = side_steps if _side_steps < 0.05 else move_toward(_side_way, side_steps, delta * float(_cfg("model_side_change_rate", 6.0)))
	_side_steps = move_toward(_side_steps, 1.0 if side_steps != 0.0 else 0.0, delta * float(_cfg("model_side_rate", 7.0)))
	# He stops: he gets up from the side steps with their own fade (not in one picture, his hips 26 cm higher).
	_side_run = maxf(_side_run, moving) if side_steps != 0.0 or _side_steps > 0.0 else moving
	if _stop_time >= 0.0:
		_stop_time += delta
		if _stop_time > float((_setups[_stop_clip] as Dictionary).get("seconds", 1.0)):
			_stop_time = -1.0
	_guard_phase = fposmod(_guard_phase + speed * delta / maxf(0.1, float(_cfg("model_guard_stride", 0.95))), 1.0)
	var gaits: Array = _cfg("model_gaits", [])
	var stride := float(_cfg("model_jog_stride", 2.1))
	_gait_a = "jog"
	_gait_b = ""
	_gait_t = 0.0
	if not gaits.is_empty():
		var first: Dictionary = gaits[0]
		_gait_a = str(first.get("clip", "jog"))
		stride = float(first.get("stride", stride))
		for i in range(1, gaits.size()):
			var low: Dictionary = gaits[i - 1]
			var high: Dictionary = gaits[i]
			if speed < float(low.get("speed", 0.0)):
				break
			_gait_a = str(low.get("clip", "jog"))
			_gait_b = str(high.get("clip", "jog"))
			_gait_t = clampf((speed - float(low.get("speed", 0.0))) / maxf(0.01, float(high.get("speed", 1.0)) - float(low.get("speed", 0.0))), 0.0, 1.0)
			stride = lerpf(float(low.get("stride", stride)), float(high.get("stride", stride)), _gait_t)
		stride *= _stride_size
	if backward:
		stride = float(_cfg("model_jog_stride", 2.1))
	if _side_steps > 0.5:
		stride = float(_cfg("model_side_stride", 1.4))
	_base_rate = speed / maxf(0.1, stride)
	_phase_rate = _base_rate
	if not backward and _side_steps < 0.5:
		_phase_rate *= 1.0 + steer
	_phase = fposmod(_phase + _phase_rate * delta, 1.0)


## Poses the skeleton: the RigPose first, then the recorded cycle when moving, then the clip of
## `action` (if any), mirrored for side -1: its key moment ("start", the contact of a kick) comes
## `lead` seconds after the action starts. Then the limbs find their place (LimbPlacer).
func apply(delta: float, p: RigPose, action: String, time: float, duration: float, side: float, keeper: bool,
		windup: String = "", windup_amount: float = 0.0, lead: float = 0.0) -> void:
	if _skeleton == null:
		return
	# On a slow phone, nothing special going on: the movements are read every other frame, the feet every frame.
	_tick += 1
	if not FrameRate.full_motion and action.is_empty() and windup_amount <= 0.01 and _stop_time < 0.0 and _tick > 1 \
			and _tick % maxi(1, int(_cfg("model_pose_every", 2))) != 0:
		_read_now = false
		_place_limbs(delta)
		_read_now = true
		return
	# Running with nothing else going on, the recorded cycle covers the coded pose: it is not worked out.
	var covered := action.is_empty() and ready <= 0.0 and windup_amount <= 0.01 and _run >= 1.0 and _side_steps < 0.99 and not keeper \
		and brace <= 0.01 and cheer <= 0.01 and open <= 0.0 and balance[0] <= 0.0 and balance[1] <= 0.0 and _tick > 1
	if covered:
		_hips_at = _coded_hips(p)
	else:
		_coded_pose(p)
	var coded := _locals.duplicate()
	limbs.rise = 0.0
	limbs.look_neck = 1.0
	_moving_pose(keeper)
	# Wind-up while a kick is being charged: the clip's backswing, before its contact.
	var wind_key := windup + "_keeper" if keeper and _clips.has(windup + "_keeper") else windup
	if action.is_empty() and windup_amount > 0.01 and _clips.has(wind_key):
		var wind_setup: Dictionary = _setups[wind_key]
		var wind_at := maxf(0.0, float(wind_setup.get("start", 0.0)) - float(wind_setup.get("wind", 0.15)))
		_mix(wind_key, wind_at, smoothstep(0.0, float(_cfg("model_windup_full", 0.35)), windup_amount) \
			* float(_cfg("model_windup_weight", 0.85)), side < 0.0)
	# His stride leans as people do (human_gaits.py).
	var own_lean := _run if not keeper and _side_steps < 0.5 and _backward < 0.5 else 0.0
	if _stop_time >= 0.0 and _stop_clip == "stop_run":
		var stop_setup: Dictionary = _setups[_stop_clip]
		var stopped := _stop_time / float(stop_setup.get("seconds", 1.0))
		own_lean = maxf(own_lean, RigPose.envelope(stopped, float(stop_setup.get("in", 0.12)), float(stop_setup.get("out", 0.55))))
	if ready > 0.0 and _clips.has(PassReady.CLIP):
		var before := _locals.duplicate()
		var before_y := _hips_at.y
		if ready_side:
			_mix_side(SidePass.READY, ready_at, ready_across, 1.0, side < 0.0)
		else:
			_mix(PassReady.CLIP, ready_at, 1.0, side < 0.0)
		if ready_far > 0.0:
			_mix(PassReady.LONG, ready_at, ready_far, side < 0.0)
		for bone in _blender.active:
			_locals[bone] = (before[bone] as Quaternion).slerp(_locals[bone], ready)
		_hips_at.y = lerpf(before_y, _hips_at.y, ready)
		own_lean = maxf(own_lean, ready)
	limbs.kick_swings = passes_low and TrickMove.is_one(action)
	var most := _spine_most
	_side_pass = ready > 0.0 and ready_side
	_falls = action.begins_with("fall")
	_gets_up = 0
	# The action's recorded movement.
	var key := action + "_keeper" if keeper and _clips.has(action + "_keeper") else action
	if _clips.has(key):
		var setup: Dictionary = _setups[key]
		var t := clampf(time / maxf(0.01, duration), 0.0, 1.0)
		# It counts fully from its first picture: PoseCarry joins it to the pose he was in. Coming in by
		# itself as well, it would start with no gap to join, then jump within two pictures.
		var enters := float(setup.get("in", _anim_cfg("clip_blend_in", 0.08)))
		var w := RigPose.envelope(maxf(t, enters), enters, float(setup.get("out", _anim_cfg("clip_blend_out", 0.6))))
		w *= float(setup.get("weight", 1.0)) * action_weight
		var from_key := (time - lead) * float(setup.get("rate", 1.0))
		# A soft kick: the leg does not follow through as far as the recorded one ("follow", seconds).
		var follow := float(setup.get("follow", 0.0))
		if follow > 0.0 and from_key > 0.0:
			from_key = follow * (1.0 - exp(-from_key / follow))
		var at := float(setup.get("start", 0.0)) + from_key
		if setup.has("clock"):
			at = _clock_at(setup["clock"], time)
			if setup.has("hands"):
				_gets_up = 2 if at >= float(setup["hands"]) else 1
		if HardShot.is_one(action):
			_hard.clip = action
			at = maxf(0.0, float(setup.get("start", 0.0)) + _hard.at(started, time, lead, _phase, side, _run))
			var step := _hard.landing(time, lead, side, _phase_rate)
			if step >= 0.0:
				_phase = step
		if action == WingCross.ACTION:
			var from_ball := _wing.at(started, time, lead, _phase, side, _run)
			at = maxf(0.0, float(setup.get("start", 0.0)) + from_ball)
			limbs.stand_comes = WingCross.stepping(from_ball)
			limbs.kick_swings = WingCross.swings(from_ball)
			var step := _wing.landing(time, lead, side, _phase_rate)
			if step >= 0.0:
				_phase = step
		if lead > 0.0 and _run > 0.5 and stride_leg <= 0.0 and _landed_for != started and time - lead >= 0.0 and (key in KICKS_ON or key == SidePass.CLIP):
			# The foot that stood is the one that leaves the ground when his legs run again: his stride, still hidden by
			# the kick, goes there now.
			_landed_for = started
			_phase = fposmod(float(_anim_cfg("kick_stride_phase", 0.5)) + (0.0 if side >= 0.0 else 0.5) \
				- _phase_rate * ((stand_leaves + SidePass._n("stride_after", 0.06) if key == SidePass.CLIP else float(_anim_cfg("kick_stride_at", 0.16))) - time + lead), 1.0)
		_side_pass = _side_pass or key == SidePass.CLIP and time < lead
		if key == SidePass.CLIP:
			at = float(setup["start"]) + SidePass.at(time, lead)
		if clip_at >= 0.0:
			at = clip_at
		own_lean = lerpf(own_lean, 1.0 if bool(setup.get("own_lean", false)) else 0.0, w)
		if setup.get("own_waist", false):
			# His hips go further through the ball than his chest, and further forward: that is where this movement has
			# its strength. Held back, they take his back with them: he leans to the front.
			most = most.lerp(Vector4.ONE * PI, w)
			limbs.look_neck = 1.0 - w
		var hips_before := _hips_at.y
		var runs := _locals.duplicate() if stride_leg > 0.0 else []
		if key == SidePass.CLIP:
			_mix_side(key, at, across, w, side < 0.0, legs_weight)
		else:
			_mix(key, at, w, side < 0.0, own_legs, own_legs < 1.0)
		if stride_leg > 0.0:
			for part: String in ["UpLeg", "Leg", "Foot", "ToeBase"]:
				var bone := int(_bones[("Left" if side > 0.0 else "Right") + part])
				_locals[bone] = _locals[bone].slerp(runs[bone], stride_leg)
			_hips_at.y = lerpf(_hips_at.y, hips_before, stride_leg * 0.5)
		if HardShot.is_one(action):
			# His hips rise and fall less than in the recording: he goes on running.
			_hips_at.y = lerpf(hips_before, _hips_at.y, float(HardShot.value(action, "hard_hips_share", 0.6)))
		elif setup.has("hips_up") and _hips_at.y > hips_before:
			# The recording leaps after the ball: he goes up less, he is about to run on.
			_hips_at.y = lerpf(hips_before, _hips_at.y, float(setup["hips_up"]))
		if setup.has("low"):
			# Recorded lower on his legs than a player who runs on.
			limbs.rise = maxf(0.0, hips_before - _hips_at.y) * (1.0 - float(setup["low"]))
		if bool(setup.get("coded_arm", false)):
			# The arm on the side of the opponent stays tucked, as PlayerActions poses it.
			for part: String in ["Arm", "ForeArm"]:
				var bone := int(_bones[("Left" if side < 0.0 else "Right") + part])
				_locals[bone] = _locals[bone].slerp(coded[bone], w)
	_waist = most.z
	if brace > 0.01:
		for part: String in ["Arm", "ForeArm"]:
			var bone := int(_bones[("Left" if brace_side < 0.0 else "Right") + part])
			_locals[bone] = _locals[bone].slerp(coded[bone], brace)
	if cheer > 0.01:
		for part: String in ["LeftArm", "LeftForeArm", "RightArm", "RightForeArm"]:
			_locals[int(_bones[part])] = _locals[int(_bones[part])].slerp(coded[int(_bones[part])], cheer)
	for i in range(2):
		if balance[i] > 0.0:
			for part: String in ["Arm", "ForeArm"]:
				var bone := int(_bones[("Left" if i == 0 else "Right") + part])
				_locals[bone] = _locals[bone].slerp(coded[bone], balance[i])
	if open > 0.0:
		for part: String in ["LeftArm", "LeftForeArm", "RightArm", "RightForeArm"]:
			_locals[int(_bones[part])] = _locals[int(_bones[part])].slerp(coded[int(_bones[part])], open)
	_blender.share_spine(_locals, deg_to_rad(float(_cfg("spine_uneven_degrees", 9.0))), most)
	if limbs.posture != null:
		limbs.posture.own = own_lean
		_blender.slope_shoulders(_locals, deg_to_rad(float(_cfg("photo_shoulder_slope_degrees", 0.0))), deg_to_rad(float(_cfg("photo_shoulder_back_degrees", 0.0))))
		_blender.carry_shoulders(_locals, float(_cfg("shoulder_carry", 0.0)), float(_cfg("shoulder_hang_degrees", 15.0)), float(_cfg("shoulder_free_degrees", 35.0)), float(_cfg("shoulder_most_degrees", 38.0)), float(_cfg("shoulder_farthest_degrees", 45.0)))
	else:
		_blender.slope_shoulders(_locals, deg_to_rad(float(_cfg("model_shoulder_slope_degrees", 11.0))))
	for i in _blender.active:
		_skeleton.set_bone_pose_rotation(i, _locals[i])
	_place_limbs(delta)


## Holding himself straight, looking and joining movements bend one level of the back more than the others: shared again
## at the end, the chest where it is. Nor is his chest turned further from his hips than a back goes: joining a shot to his
## run, the hips were late and the waist wrung; they go with the chest.
func _share_back() -> void:
	var back: Array[int] = [_bones["Spine"], _bones.get("Spine1", -1), _bones.get("Spine2", -1), _bones["Hips"], _bones["LeftUpLeg"], _bones["RightUpLeg"]]
	if back[1] < 0 or back[2] < 0:
		return
	_back.resize(_skeleton.get_bone_count())
	for bone in back:
		_back[bone] = _skeleton.get_bone_pose_rotation(bone)
	_blender.share_spine(_back, deg_to_rad(float(_cfg("spine_uneven_degrees", 9.0))), Vector4(9.0, 9.0, maxf(_waist, deg_to_rad(float(_cfg("spine_late_turn_degrees", 50.0)))), 9.0))
	for bone in back:
		_skeleton.set_bone_pose_rotation(bone, _back[bone])


func _place_limbs(delta: float) -> void:
	limbs.rejoins = started != _placed
	_placed = started
	limbs.place(delta, _locals, _hips_at)
	var loose := _falls or limbs.plant < 0.98
	_carry.steps = not loose
	_carry.steps_in = _side_pass
	_carry.turned = _gets_up > 0
	_carry.hips_seconds = limbs.shift_seconds
	_carry.arms = _arm_bones if _side_pass and kicking != 0.0 else []
	_carry.step_to = limbs.stand_ankle if _side_pass and kicking != 0.0 else Vector3.INF
	_carry.step_seconds = maxf(0.03, limbs.stand_seconds * float(_anim_cfg("carry_step_share", 0.85)))
	_carry.kicking = -1 if kicking == 0.0 else 0 if kicking < 0.0 else 1
	_carry.knees_ahead = limbs.knee_ahead
	_carry.hinges = limbs.hinges()
	_carry.toes = limbs.toes()
	_carry.floors = limbs.floor_height()
	_carry.finish(delta, _skeleton, _blender.active, _bones["Hips"], started, started_lead, limbs.legs())
	_share_back()
	var on_ball := limbs.foot_weight > 0.4
	_knees.finish(delta, _skeleton, limbs.legs(), limbs.hinges(), [limbs.foot_down[0] or on_ball and limbs.foot_side < 0.0,
		limbs.foot_down[1] or on_ball and limbs.foot_side > 0.0], _carry.kicking)
	var toe := float(_cfg("human_foot_height", 0.03))
	var free: Array[bool] = [false, false]
	for i in range(2):
		# While he kicks, the standing foot has its own place beside the ball (KickStance): held once it is there.
		var side := -1.0 if i == 0 else 1.0
		free[i] = loose and _gets_up < 2 or kicking == side or kicking != 0.0 and not limbs.foot_down[i] or on_ball and limbs.foot_side == side
		# One of the user's own passes: held where it lands, not a step before, still on its way there.
		free[i] = free[i] or _side_pass and _carry.away[i] > 0.01
	_hold.finish(delta, limbs.floor_height(), limbs.legs(), limbs.hinges(), free)
	if not loose and not sliding:
		_legs_apart.finish(delta, limbs.legs(), [free[0] and on_ball or limbs.foot_down[0], free[1] and on_ball or limbs.foot_down[1]])
	_ground.comes = -1 if kicking == 0.0 else 1 if kicking < 0.0 else 0
	_ground.steps = _gets_up == 2
	_ground.stand(delta, limbs.floor_height() - toe, limbs.legs(), limbs.hinges(), toe)
	if _limits != null:
		_limits.finish(delta, limbs.foot_down)
	# On the ground he slides, lies and gets up as recorded.
	var recorded := loose or sliding or _gets_up > 0
	if not recorded:
		_one_down.finish(delta, limbs.legs(), limbs.hinges(), _busy_feet(), goes, may_fly)
	if not _falls and _gets_up == 0:
		var plays := (0 if limbs.foot_side < 0.0 else 1) if limbs.foot_weight > 0.05 else -1
		_ball_apart.finish(delta, ball_drawn, ball_round, limbs.legs(), limbs.hinges(), _carries_him(), plays, limbs.floor_height() - toe)
	# The foot that is asked for a kick now is the kick's.
	_weight.held = [_one_down.has(0) and kicking != -1.0, _one_down.has(1) and kicking != 1.0]
	_weight.finish(delta, limbs.floor_height(), limbs.legs(), limbs.hinges(), _foot_change(), recorded)
	if not recorded:
		_skims.finish(delta, limbs.floor_height(), limbs.legs(), limbs.hinges(), _one_down.lands() if kicking == 0.0 or has_struck else 1 if kicking < 0.0 else 0, _one_down.leaves())
		_one_down.watch(delta, limbs.legs(), _skims.high)
		_toes.finish(delta, limbs.floor_height(), limbs.legs())
	else:
		_skims.reset()
		_one_down.reset()
		_toes.reset()
	_ground.fallen = _falls
	_ground.kneels = not limbs.drops
	_ground.lie(delta, limbs.legs(), limbs.hinges(), toe)
	if _gets_up > 0:
		_palms.finish(delta, limbs.floor_height() - toe, _ground.arms, _gets_up == 2)
		_ground.carried = _palms.held
	elif _palms.used:
		_palms.reset()
	if _around != null:
		_around.wide = hands_wide
		_around.finish(delta, limbs.hands_weight, hands_under)
	_arms.finish(delta, recorded or limbs.hands_weight > 0.02, _read_now)
	if _hands != null:
		_hands.finish(delta, limbs.hands_weight)
	_bend_skin()


## The bones that carry only the skin, from those of the movements.
func _bend_skin() -> void:
	if _joints != null:
		_joints.finish()
	if _five != null:
		_five.finish()
	if _shoulders != null:
		_shoulders.finish()


## The feet that stand on the ground and carry him: not the one that plays the ball.
func _carries_him() -> Array[bool]:
	var carries: Array[bool] = [false, false]
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		var plays := limbs.foot_weight > 0.05 and limbs.foot_side == side
		carries[i] = not plays and kicking != side and (limbs.foot_down[i] or kicking != 0.0)
	return carries


## The feet that have something else to do than to carry him: until the strike both, the one that kicks and the one that stands beside the
## ball (KickStance); the one that is at the ball.
func _busy_feet() -> Array[bool]:
	var busy: Array[bool] = [false, false]
	for i in range(2):
		busy[i] = kicking != 0.0 and not has_struck or limbs.foot_side == (-1.0 if i == 0 else 1.0) and limbs.foot_weight > 0.5
	return busy


## How much each foot may change its speed in a second: the one that kicks is whipped, the one on the ball has to be there.
func _foot_change() -> Array[float]:
	var most: Array[float] = [0.0, 0.0]
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		var on_ball := limbs.foot_side == side and limbs.foot_weight > 0.05
		most[i] = _weight.usual if _one_down.has(i) and kicking != side else _weight.kick if kicking != 0.0 else _weight.ball if on_ball else _weight.usual
	return most


## The jointed body's pose (RigPose): each joint angle turns the matching bone from its T-pose.
func _coded_pose(p: RigPose) -> void:
	var v := p.v
	var root := Basis.from_euler(Vector3(v[RigPose.ROOT_X], 0.0, v[RigPose.ROOT_Z]))
	var hips := root * Basis.from_euler(Vector3(0.0, v[RigPose.HIPS_Y], v[RigPose.HIPS_Z]))
	var spine := hips * Basis.from_euler(Vector3(v[RigPose.SPINE_X], v[RigPose.SPINE_Y], v[RigPose.SPINE_Z]))
	var driven := {
		_bones["Hips"]: hips, _bones["Spine"]: spine,
		_bones["Neck"]: spine * Basis.from_euler(Vector3(v[RigPose.NECK_X], 0.0, 0.0)),
	}
	for limb in [["Left", RigPose.THIGH_L_X, RigPose.THIGH_L_Z, RigPose.KNEE_L, RigPose.ARM_L_X, RigPose.ARM_L_Z, RigPose.ELBOW_L, -1.0],
			["Right", RigPose.THIGH_R_X, RigPose.THIGH_R_Z, RigPose.KNEE_R, RigPose.ARM_R_X, RigPose.ARM_R_Z, RigPose.ELBOW_R, 1.0]]:
		var thigh: Basis = hips * Basis.from_euler(Vector3(v[limb[1]], 0.0, v[limb[2]]))
		driven[_bones[limb[0] + "UpLeg"]] = thigh
		driven[_bones[limb[0] + "Leg"]] = thigh * Basis.from_euler(Vector3(v[limb[3]], 0.0, 0.0))
		# The model's arms are level in its T-pose: ours hang down at zero.
		var down := Basis.from_euler(Vector3(0.0, 0.0, float(limb[7]) * PI * 0.5))
		var arm: Basis = spine * Basis.from_euler(Vector3(v[limb[4]], 0.0, v[limb[5]]))
		driven[_bones[limb[0] + "Arm"]] = arm * down
		driven[_bones[limb[0] + "ForeArm"]] = arm * Basis.from_euler(Vector3(v[limb[6]], 0.0, 0.0)) * down
	var globals := {}
	for i in _blender.active:
		var parent_basis: Basis = globals.get(_blender.parents[i], Basis.IDENTITY)
		var global_basis: Basis = (driven[i] as Basis) * _blender.rest_global[i] if driven.has(i) else parent_basis * _blender.rest_local[i]
		globals[i] = global_basis
		_locals[i] = (parent_basis.inverse() * global_basis).get_rotation_quaternion()
	_hips_at = _coded_hips(p)


func _coded_hips(p: RigPose) -> Vector3:
	return _skeleton.get_bone_rest(_bones["Hips"]).origin + Vector3(0.0, p.v[RigPose.ROOT_Y], p.v[RigPose.ROOT_FWD]) / _unit


## Standing, walking, running, side steps and stopping: the recorded cycles over the coded pose.
func _moving_pose(keeper: bool) -> void:
	# A keeper stands ready, swaying a little.
	if keeper and _run < 0.99 and _clips.has("keeper_ready"):
		var sway := 0.5 - 0.5 * cos(_clock * TAU / float(_cfg("model_ready_period", 2.4)))
		_mix("keeper_ready", sway * float((_setups["keeper_ready"] as Dictionary).get("seconds", 0.3)), 1.0, false)
	elif not keeper and _run < 0.99 and _clips.has(_idle):
		_mix(_idle, fposmod(_clock, (_clips[_idle] as Animation).length), float(_cfg("model_idle_weight", 0.6)), false)
	if _run > 0.01:
		var back_part := smoothstep(0.0, 1.0, _backward) if _clips.has("jog_backward") else 0.0
		if _side_steps < 0.99 and _clips.has(_gait_a):
			if back_part < 1.0:
				_mix(_gait_a, _phase * (_clips[_gait_a] as Animation).length, _run, false)
				if _clips.has(_gait_b) and _gait_t > 0.01:
					_mix(_gait_b, _phase * (_clips[_gait_b] as Animation).length, _run * _gait_t, false)
			if back_part > 0.0:
				# The same foot is in front in both.
				var at := fposmod(_phase + float(_cfg("model_backward_phase", 0.55)), 1.0)
				_mix("jog_backward", at * (_clips["jog_backward"] as Animation).length, _run * back_part, false)
	if _side_steps > 0.01 and _clips.has("side_step"):
		var at := _phase * (_clips["side_step"] as Animation).length
		var other := 0.5 - 0.5 * _side_way
		if other < 0.99:
			_mix("side_step", at, _side_run * _side_steps, false)
		if other > 0.01:
			_mix("side_step", at, _side_run * _side_steps * smoothstep(0.0, 1.0, other), true)
	if guard > 0.01 and _clips.has("guard"):
		# The recording steps one way only: his arms and chest are the guard's, his legs go where he goes. Else, going back,
		# he left both feet in front of him and sat behind them.
		_mix("guard", _guard_phase * (_clips["guard"] as Animation).length, guard, guard_side > 0.0, 1.0 - _run)
	if _stop_time >= 0.0:
		var setup: Dictionary = _setups[_stop_clip]
		var t := _stop_time / maxf(0.01, float(setup.get("seconds", 1.0)))
		var before := _hips_at.y
		_mix(_stop_clip, float(setup.get("start", 0.0)) + _stop_time * float(setup.get("rate", 1.0)),
			RigPose.envelope(t, float(setup.get("in", 0.12)), float(setup.get("out", 0.55)))
				# Off backward again before he has stopped: else both feet stayed in front of him.
				* (1.0 - smoothstep(0.05, 0.6, _backward) * smoothstep(0.0, 0.6, _run)), _stop_mirror)
		if setup.has("low"):
			# Recorded sitting back on his legs: he brakes a little taller.
			limbs.rise = maxf(limbs.rise, maxf(0.0, before - _hips_at.y) * (1.0 - float(setup["low"])))


## Where the recording is, `time` seconds after the action began: "clock" gives [seconds, moment of the recording].
static func _clock_at(clock: Array, time: float) -> float:
	for i in range(1, clock.size()):
		if time < float(clock[i][0]):
			return remap(time, float(clock[i - 1][0]), float(clock[i][0]), float(clock[i - 1][1]), float(clock[i][1]))
	return float(clock[-1][1])


## Mixes the clip `key` at `at` seconds into the pose, with weight w.
func _mix(key: String, at: float, w: float, mirror: bool, below: float = 1.0, upright: bool = false) -> void:
	var anim: Animation = _clips[key]
	_hips_at.y = _blender.blend(_locals, anim, clampf(at, 0.0, anim.length), w, mirror, _hips_at.y,
		float((_setups[key] as Dictionary)["hips_ratio"]), below, upright)


## The same for one of the user's own passes: between the two whose ways are nearest to `degrees`.
## `legs`: the share of it the hips and the legs take.
func _mix_side(kind: String, at: float, degrees: float, w: float, mirror: bool, legs: float = 1.0) -> void:
	var before := _locals.duplicate()
	var before_y := _hips_at.y
	var two := SidePass.between(degrees)
	_mix(SidePass.clip(kind, two[0]), at, 1.0, mirror)
	if float(two[2]) > 0.01:
		_mix(SidePass.clip(kind, two[1]), at, two[2], mirror)
	if w < 1.0 or legs < 1.0:
		var chest := _chest_turn(before).slerp(_chest_turn(_locals), w)
		var line := _back_line(before).slerp(_back_line(_locals), w)
		for bone in _blender.active:
			_locals[bone] = (before[bone] as Quaternion).slerp(_locals[bone], w * legs if _blender.is_below(bone) else w)
		_hips_at.y = lerpf(before_y, _hips_at.y, w * legs)
		# His hips run on before his chest has done: the chest keeps its own way, and his back the line it has in the movement.
		# Going with the hips, he bowed to the front.
		_turn_back(chest * _chest_turn(_locals).inverse(), 1.0 / 3.0)
		for again in range(3):
			_turn_back(Quaternion(_back_line(_locals), line), 0.5)


## Turns his back and all above it (in the skeleton's space): each of its joints by that share of `turn`.
func _turn_back(turn: Quaternion, share: float) -> void:
	var part := Quaternion.IDENTITY.slerp(turn if turn.w >= 0.0 else -turn, share)
	var above: Quaternion = _locals[int(_bones["Hips"])]
	for key: String in ["Spine", "Spine1", "Spine2"]:
		if _bones.has(key):
			var bone := int(_bones[key])
			_locals[bone] = (above.inverse() * part * above * _locals[bone]).normalized()
			above = above * _locals[bone]


## From his hips to his neck in the pose `locals` (skeleton's space, length 1).
func _back_line(locals: Array[Quaternion]) -> Vector3:
	var turn := locals[int(_bones["Hips"])]
	var line := Vector3.ZERO
	for key: String in ["Spine", "Spine1", "Spine2", "Neck"]:
		if _bones.has(key):
			line += turn * _skeleton.get_bone_rest(int(_bones[key])).origin
			turn = turn * locals[int(_bones[key])]
	return line.normalized()


## How his chest is turned in the pose `locals`, in the skeleton's space.
func _chest_turn(locals: Array[Quaternion]) -> Quaternion:
	var turn := locals[int(_bones["Hips"])]
	for key: String in ["Spine", "Spine1", "Spine2"]:
		if _bones.has(key):
			turn = turn * locals[int(_bones[key])]
	return turn


func _collect_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		_meshes.append(node)
	for child in node.get_children():
		_collect_meshes(child)


## body.json, asked for many times a picture.
static var _numbers: Dictionary = {}


static func _cfg(key: String, fallback: Variant) -> Variant:
	if _numbers.is_empty():
		_numbers = Config.get_section("body")
	return _numbers.get(key, fallback)


static func _anim_cfg(key: String, fallback: Variant) -> Variant:
	return Config.get_value("animation", key, fallback)
