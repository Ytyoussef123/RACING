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
var _unit: float = 1.0
var _meshes: Array[MeshInstance3D] = []
var _blender: ClipBlender = ClipBlender.new()
## Feet, hands, leans and look: set by PlayerAnimator before apply().
var limbs: LimbPlacer = LimbPlacer.new()
## Where he is in his stride, and which gaits it mixes.
var stride: Stride = Stride.new()
## The layers of his pose, in this order (apply), and the sheet they write on.
var mixer: PoseMix = PoseMix.new()
var recordings: BodyClips = BodyClips.new()
var moving: LayerLegs = LayerLegs.new()
var acts: LayerActs = LayerActs.new()
var upper: LayerArms = LayerArms.new()
var corrects: LayerCorrections = LayerCorrections.new()
## How fast he goes (world, flat), and whether this movement leaves the ground: then no foot is called down (OneFootDown).
var goes: Vector3 = Vector3.ZERO
var may_fly: bool = false
## Where the parts of his body are, for the others.
var places: BodyPlaces = BodyPlaces.new()
## Each new movement starts from the pose he is in; `started` changes when one starts (ModelDriver).
var started: int = 0
var started_lead: float = 0.0
## The kicks after which the stride is set to the foot that stood (the hard shots and the wing cross do it themselves).
const KICKS_ON: Array[String] = ["kick", "kick_power", "kick_placed", "kick_long", "chip", "volley", "pass", "pass_long", PassWays.OUTSIDE, PassWays.DRIVEN, PassWays.LONG_FAR]
var _placed: int = 0
## The helper bones that make the joints bend like flesh; null for a body without them.
var _joints: JointHelpers = null
## The five joints of a back whose skin does not follow the three of the movements; null for a body without them.
var _five: BackJoints = null
## The top, the front and the back of each shoulder; null for a body whose shoulders follow the chest and the arm alone.
var _shoulders: ShoulderJoints = null
## The movements were read for this picture (not at every one on a slow phone).
var _read_now: bool = true
## His shape for the ball, and his feet out of it: the middle of the ball as it is drawn (INF: none, or it is in his hands).
var shape: BodyShape = BodyShape.new()
var ball_drawn: Vector3 = Vector3.INF
var ball_round: float = 0.132
var _spine_most: Vector4 = Vector4.ONE
## How far his chest may be turned from his hips in this picture (radians).
var _waist: float = 1.0
## Of the picture in hand: the coded pose, how much of what he does leans by itself, how far his back may bend.
var _coded: Array[Quaternion] = []
var _own_lean: float = 0.0
var _most: Vector4 = Vector4.ONE
## The pose of the movements (bones' local turns, place of the hips), before `limbs`.
var _locals: Array[Quaternion] = []
var _hips_at: Vector3 = Vector3.ZERO
## Seconds for the standing movement, the stop in progress (< 0: none) and its mirror.
var _clock: float = 0.0
var _idle: String = "idle"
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
## The number of the picture, where somebody works them out by hand (tests); -1: the engine's.
static var by_hand: int = -1

## How much of the action's recorded movement is played (0..1).
var action_weight: float = 1.0
## He goes, or takes the ball: no recorded act that throws his feet about.
var plain: bool = true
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


## The human body's clothes and look, or null for the plain character.
var dress: BodyDress = null
## Standing with the ball, ready to pass (PassReady): how much, and where in that movement (s).
var ready: float = 0.0
var ready_at: float = 0.0
## How much of it is for a long ball.
var ready_far: float = 0.0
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


## Loads the model under `parent`, sized to `height` meters (BodyBuild). False when it cannot be used.
func build(parent: Node3D, height: float, human: String = "", first_step: float = 0.0) -> bool:
	return BodyBuild.new().build(self, parent, height, human, first_step)


## Removes the body from the player: somebody else takes his place.
func take_off() -> void:
	_model.hide()
	_model.queue_free()


## Put in place for a restart: he stands there, joined to nothing he did before.
func reset() -> void:
	stride._stop_time = -1.0
	stride._side_steps = 0.0
	stride.passage.forget()
	guard = 0.0
	brace = 0.0
	cheer = 0.0
	corrects.reset()
	limbs.reset()


static func _picture() -> int:
	return by_hand if by_hand >= 0 else Engine.get_process_frames()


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


## How tall he is, as his player's height (m).
func tall() -> float:
	return _model.global_basis.get_scale().y / _model.scale.y * float(_cfg("reference_height", 1.75))


## Where the body stands (world).
func place() -> Vector3:
	return _model.global_position


## How the body is turned in the world.
func way() -> Basis:
	return _model.global_basis


## Turns the body by `yaw` from where the player faces (a kick to the side).
func turn(yaw: float) -> void:
	_model.rotation.y = yaw


func turned() -> float:
	return _model.rotation.y


## One flat color (the plain character only; humans are dressed by `dress`).
func set_kit(kit: Color) -> void:
	for mesh in _meshes:
		var material := StandardMaterial3D.new()
		var joints := mesh.name.to_lower().contains("joint")
		material.albedo_color = kit.darkened(float(_cfg("model_joint_darken", 0.5))) if joints else kit
		material.roughness = 0.8
		mesh.material_override = material


## Poses the skeleton, one layer after the other (docs/features/code-map.md):
##   1. the legs that move (LayerLegs): the coded pose, then the recorded cycles of his stride;
##   2. the legs that act (LayerActs): the wind-up, the wait before a pass, the recording of `action` (if any), mirrored for side -1: its key
##      moment ("start", the contact of a kick) comes `lead` seconds after the action starts;
##   3. the upper body (LayerArms): the arms that protect, balance or cheer, over what his legs do; his back and his shoulders;
##   4. the ball (LimbPlacer): feet, hands and head go where the ball and the ground are;
##   5. the corrections (LayerCorrections): what no body does is taken out;
##   6. the last pose (_bend_skin): the bones that carry only the skin.
func apply(delta: float, p: RigPose, action: String, time: float, duration: float, side: float, keeper: bool,
		windup: String = "", windup_amount: float = 0.0, lead: float = 0.0) -> void:
	if _skeleton == null:
		return
	# On a slow phone, nothing special going on: the movements are read every other frame, the feet every frame.
	_tick += 1
	plain = action.is_empty() or action.begins_with("receive")
	_read_now = FrameRate.full_motion or not action.is_empty() or windup_amount > 0.01 or stride._stop_time >= 0.0 or stride.passage.playing() or _tick <= 1 \
		or _tick % maxi(1, int(_cfg("model_pose_every", 2))) == 0
	if _read_now:
		# What he does is recorded, standing too: the coded pose is worked out only for the arms that take it.
		var covered := maxf(maxf(brace, cheer), maxf(open, maxf(balance[0], balance[1]))) <= LayerArms.SEEN and _tick > 1 \
			and recordings._clips.has("keeper_ready" if keeper else _idle)
		if covered:
			_hips_at = mixer._coded_hips(self, p)
		else:
			mixer._coded_pose(self, p)
		_coded = _locals.duplicate()
		limbs.rise = 0.0
		limbs.look_neck = 1.0
		moving._moving_pose(self, keeper)
		acts._wind_up(self, action, windup, windup_amount, side, keeper)
		acts._wait_for_pass(self, side)
		acts._act(self, action, time, duration, side, keeper, lead)
		upper._arms_over(self)
		upper._write(self)
	limbs.rejoins = started != _placed
	_placed = started
	limbs.place(delta, _locals, _hips_at)
	corrects._correct(self, delta)
	_bend_skin()
	_read_now = true


## The bones that carry only the skin, from those of the movements.
func _bend_skin() -> void:
	if _joints != null:
		_joints.finish()
	if _five != null:
		_five.finish()
	if _shoulders != null:
		_shoulders.finish()


## body.json, asked for many times a picture.
static var _numbers: Dictionary = {}


static func _cfg(key: String, fallback: Variant) -> Variant:
	if _numbers.is_empty():
		_numbers = Config.get_section("body")
	return _numbers.get(key, fallback)


static func _anim_cfg(key: String, fallback: Variant) -> Variant:
	return Config.get_value("animation", key, fallback)
