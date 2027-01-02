class_name LimbPlacer
extends RefCounted
## Last stage of the 3D body's pose (look only), every frame, after the recorded movements:
##  - the feet stay where they are planted while the body moves (FootPlanter), never under the ground;
##  - the body leans over its feet when it speeds up, brakes or turns;
##  - moving at an angle to where he looks, the hips and legs turn that way, not the chest; a foot meets the ball, the keeper's hands reach it;
##  - the head turns to what he looks at (HeadLook). Works in the skeleton's space. Numbers: data/config/animation.json (plant_*, reach_*, look_*).

## Radians: + forward, and + to his left.
var lean_forward: float = 0.0
var lean_side: float = 0.0
## How much his head stays upright when he leans to a side (0..1; BallStance).
var head_level: float = 0.0
## His shoulders are turned this much further than his hips (radians, + to his left): he turns on the spot.
var shoulders_ahead: float = 0.0
## How much he turns on the spot (0..1): the foot he turns on stays, its heel comes round.
var pivots: float = 0.0
## Radians between where he goes and where he looks, + = to his right.
var travel: float = 0.0
## How far his chest turns with his hips (radians): he runs to the side and looks at the ball.
var chest_turn: float = 0.0
## 1 standing still, 0 running.
var standing: float = 1.0
## How near their recorded place his feet stay (FootPlanter.near).
var feet_near: float = 1.0
## They leave the ground as soon as the recording lifts them (FootPlanter.leaves).
var feet_leave: bool = false
## His hips come up again only by what his legs have to spare (WarmUp): standing long on a stretched leg, they went up and
## down by 1 cm several times a second.
var hips_even: bool = false
## 0 lets the recorded feet go (slides, dives), 1 plants them.
var plant: float = 1.0
## Foot on its way to the ball: +1 right / -1 left, where the ball is (world), how much.
var foot_side: float = 1.0
var foot_goal: Vector3 = Vector3.ZERO
var foot_weight: float = 0.0
## The ball has left: the foot goes on with its movement, and what it was away from it to meet the ball fades with foot_weight.
var foot_follows: bool = false
## How far its place on the ball is from his hip, over the ground (m, at the last picture), and whether that leg may fold a good deal for it.
var foot_out: float = 0.0
var foot_folds: bool = false
## It has pushed the ball on in his stride: it comes down now, it does not step back over the ground.
var foot_lands: bool = false
## That leg goes on up after the ball (a hard shot): it does not pull the hips down. After a cross from the wing they do sink with it.
var foot_rises: bool = false
## How much the knee of that leg is kept in front (0: as recorded).
var knee_ahead: float = 0.0
## A kick (KickShape), radians: the thigh of that leg swings back (+) or up (-), its knee folds, the chest leans back.
var swing_thigh: float = 0.0
var swing_knee: float = 0.0
## Each leg (left, right) stays out to its own side by this much.
var swing_out: Array[float] = [0.0, 0.0]
var lean_back: float = 0.0
## The way the ball is sent when the inside of the foot plays it (flat), or zero: the toe or the top plays it.
var foot_inside: Vector3 = Vector3.ZERO
## It meets the ball nearer to his toes (0..1): the ball is far from him.
var foot_stretches: float = 0.0
## He plays it with his heel, that way (flat); ZERO: he does not (BackHeel).
var foot_heel: Vector3 = Vector3.ZERO
## Radians the kicking leg is turned out from the hip, so that the inside of the foot meets the ball.
var foot_open: float = 0.0
## The top of the foot plays it: the toes this much down (radians).
var foot_points: float = 0.0
## The sole is on top of the ball.
var foot_on_top: bool = false
## It lies flat on it, as high as the ball is: he rolls it (BallRound).
var foot_rolls: bool = false
## A touch as he turns: the foot stays low when the ball is out of its reach.
var foot_low: bool = false
## The top of the foot is under the ball.
var foot_under: bool = false
## The other foot, standing beside the ball (world, on the ground), how much (0..1).
var stand_goal: Vector3 = Vector3.ZERO
var stand_weight: float = 0.0
## One of the user's own passes as he walks or runs: that foot goes there in one step from the start (PoseCarry.step_to); where its ankle
## comes (world, INF: no such step).
var stand_steps: bool = false
var stand_ankle: Vector3 = Vector3.INF
## Seconds left until the ball.
var stand_seconds: float = 0.1
## Where it points beside his body (radians, + to his left).
var stand_turn: float = 0.0
## How much he stood there at the last picture, and whether that foot is still on its way; how far the foot that plays went (LegPlacer).
var stand_was: float = 0.0
var stand_coming: bool = false
var foot_away: Vector3 = Vector3.ZERO
## The foot that plays the ball is on its way there; how much it was at the last picture.
var to_ball: bool = false
var _ball_was: float = 0.0
## That foot is in the air on its way there.
var stand_comes: bool = false
## He jumps off his standing foot: it leaves the ground with the recording, it does not carry him any longer.
var stand_jumps: bool = false
## Keeps a foot under him; not in the movements that leave the ground (support_free_actions).
var support: FootSupport = FootSupport.new()
var supports: bool = true
## He is about to kick with the foot of `foot_side`: that one is not brought down to carry him.
var strikes: bool = false
## Both feet may be in the air this long (seconds).
var air_most: float = 0.16
var soles: Array[float] = [0.0, 0.0]
## How high the standing foot steps on its way (1: as after a run, less from standing).
var stand_lift: float = 1.0
## The share of its step it only goes up for (a cut takes a foot that still stands).
var stand_leaves: float = 0.0
## The chest folds over the hips by this much (radians, below 0: opens), little by little along the spine.
var fold: float = 0.0
## The foot that meets the ball swings low over the ground: it does not stand there.
var kick_swings: bool = false
## Another movement started at this picture (ModelBody).
var rejoins: bool = false
## Hips lowered by this much (m).
var crouch: float = 0.0
## The same in his balance with the ball (BallStance): also for the moment when both his feet are in the air.
var sink: float = 0.0
## How much higher the hips are than in the recording (skeleton units): he bends his knees less, his feet stay.
var rise: float = 0.0
## His hips go down for a foot that is out of reach. Not when he lies with a leg stretched along the ground.
var drops: bool = true
## Hips carried this far over the standing foot (world, flat); a foot in the air goes with them.
var shift: Vector3 = Vector3.ZERO
## The seconds he has to get there when he is asked there at once (0: as fast as the rest of him joins the movement).
var shift_seconds: float = 0.0
## The hips alone go there (world): back, to leave room for the ball he holds against him.
var make_room: Vector3 = Vector3.ZERO
## Hands on the ball (world), how much (0..1).
var hands_goal: Vector3 = Vector3.ZERO
var hands_weight: float = 0.0
## Half the space between the two hands on the ball (m; below 0: reach_hands_gap).
var hands_gap: float = -1.0
## One hand on something else (a teammate's shoulder): +1 right / -1 left, where (world), how much (0..1).
var touch_side: float = 1.0
var touch_goal: Vector3 = Vector3.ZERO
var touch_weight: float = 0.0
## Where the elbow of that arm goes (world): ZERO, it stays on the side where the movement has it.
var touch_elbow: Vector3 = Vector3.ZERO
## Down along the body it lies on (world).
var touch_down: Vector3 = Vector3.DOWN
## Where the head is turned (HeadLook): radians to his left, down, and how much it is held there.
var look_yaw: float = 0.0
var look_pitch: float = 0.0
## How much of its share the neck takes in that look (0: the head alone looks, his neck stays as recorded and he never bows
## his head more than recorded).
var look_neck: float = 1.0
var look_hold: float = 0.0
## The most the head may be turned from the chest (radians), whatever the recorded movement does; 0: free.
var neck_most: float = 0.0

## Where the middle of each foot is (world; left, right), and whether it stands there.
var foot_at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var foot_down: Array[bool] = [false, false]
## How fast each foot goes beside his hips (m/s, world).
var foot_speed: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]

## The user's own men stand and run with a straight back; null for the others.
var posture: Posture = null

var _s: Skeleton3D
var _clips: ClipBlender
var _origin: Array[Vector3] = []
var _each: Array[LegPlacer] = []
var _hands: HandPlacer = HandPlacer.new()
var _trunks: TrunkPlacer = TrunkPlacer.new()
var _legs: Array = []
var _arms: Array = []
var _trunk: Array[int] = []
## The axis of each knee (left, right), in the thigh's own space.
var _hinges: Array[Vector3] = []
var _toe_rest: float = 0.0
var _ankle_rest: float = 0.0
var _hips_drop: float = 0.0
var _hips_goes: float = 0.0


## `straight`: he holds himself upright (Posture).
func setup(clips: ClipBlender, straight: bool = false) -> void:
	_clips = clips
	_s = clips.skeleton
	for i in range(_s.get_bone_count()):
		_origin.append(_s.get_bone_rest(i).origin)
	var b := clips.bones
	for side in ["Left", "Right"]:
		_legs.append([b[side + "UpLeg"], b[side + "Leg"], b[side + "Foot"], b[side + "ToeBase"]])
		_each.append(LegPlacer.new(_each.size(), _s, _legs[_each.size()], _origin))
		_hinges.append(_each[-1].hinge)
		_arms.append([b[side + "Arm"], b[side + "ForeArm"], b.get(side + "Hand", b[side + "ForeArm"])])
	for key in ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head"]:
		if b.has(key):
			_trunk.append(b[key])
	if straight:
		posture = Posture.new()
		posture.setup(_s, _trunk)
	_toe_rest = _s.get_bone_global_rest(_legs[0][3]).origin.y
	_trunks._side_rest = _s.get_bone_global_rest(_trunk[0]).basis.orthonormalized().inverse() * Vector3.RIGHT
	_trunks._face_rest = _s.get_bone_global_rest(_trunk[_trunk.size() - 1]).basis.orthonormalized().inverse() * Vector3.BACK
	_trunks._chest_rest = _s.get_bone_global_rest(_trunk[_trunk.size() - 3]).basis.orthonormalized().inverse() * Vector3.BACK
	_ankle_rest = _s.get_bone_global_rest(_legs[0][2]).origin.y
	for leg in _each:
		leg.stands_at_rest(_toe_rest, _ankle_rest)


func reset() -> void:
	for leg in _each:
		leg.reset()
	support.reset()


## Both legs (thigh, shin, foot, toes), left first.
func legs() -> Array:
	return _legs


## The axis of each knee, in its thigh's own space.
func hinges() -> Array[Vector3]:
	return _hinges


## The ball of each foot from its ankle (m), in the foot's own space.
func toes() -> Array[Vector3]:
	var unit := _s.global_basis.get_scale().y
	return [_origin[_legs[0][3]] * unit, _origin[_legs[1][3]] * unit]


## How high the ball of a foot that stands on the ground is (world).
func floor_height() -> float:
	return (_s.global_transform * Vector3(0.0, _toe_rest, 0.0)).y


## Finishes the pose: `locals` and `hips_at` come from the movements and are left untouched.
func place(delta: float, locals: Array[Quaternion], hips_at: Vector3) -> void:
	var to_world := _s.global_transform
	var to_skeleton := to_world.affine_inverse()
	var unit := maxf(0.0001, to_world.basis.get_scale().y)
	var warp := Basis(Vector3.UP, -travel)
	var hips_bone := _trunk[0]
	var hips_turn := Basis(locals[hips_bone])
	var lean := Basis.from_euler(Vector3(lean_forward - lean_back, 0.0, -lean_side))
	# Nearly to the side, his hips go with his legs, no leg turns that far under them, and his chest comes along a little.
	var far := smoothstep(_travel_far_from, _travel_far_to, absf(travel))
	chest_turn = -travel * _travel_chest_far * far
	var hips_basis := lean * Basis(Vector3.UP, -travel * lerpf(_travel_hips_share, _travel_hips_far, far)) * hips_turn
	var hips_pos := hips_at + lean * Vector3(0.0, hips_at.y, 0.0) - Vector3(0.0, hips_at.y, 0.0)
	hips_pos.y += rise - (_hips_drop + maxf(crouch * support.grounded, sink)) / unit
	hips_pos += to_skeleton.basis * (shift + make_room)
	if posture != null:
		posture.begin(hips_basis)
		hips_pos += _trunks._stand_tall(self, locals, hips_turn, hips_at.y)
	var yaw := atan2(to_world.basis.z.x, to_world.basis.z.z) - travel
	var wanted_drop := -1.0 if hips_even else 0.0
	if stand_weight <= 0.001:
		stand_was = 0.0
	stand_ankle = Vector3.INF
	# Once it has played the ball that foot comes down under him and carries him.
	var played := _ball_was
	to_ball = foot_weight > 0.02 and (foot_weight >= _ball_was or foot_weight > _plant_ball_share)
	_ball_was = foot_weight
	var busy: Array[bool] = [_each[0].has_to_go(self) or strikes and foot_side < 0.0, _each[1].has_to_go(self) or strikes and foot_side >= 0.0]
	support.air_most = air_most
	support.update(delta, foot_down, foot_at, soles, busy, to_world * hips_pos, to_world.basis.orthonormalized() * (Basis(Vector3.UP, -travel) * Vector3.BACK), supports and plant > 0.99 and standing < 0.5)
	for i in range(2):
		var leg := _each[i]
		leg.begin(to_world, to_skeleton, unit, warp, hips_basis, hips_pos, yaw)
		leg.as_recorded(self, locals, hips_turn, hips_at)
		leg.on_the_ground(self, delta, _each[1 - i].planter.step_left > 0.0)
		leg.beside_the_ball(self)
		leg.to_the_ball(self, played)
		wanted_drop = leg.bends(self, delta, played, wanted_drop)
	_sit(clampf(_hips_drop + wanted_drop * unit, 0.0, _plant_hips_drop) if wanted_drop > 0.0 or hips_even else 0.0, delta)
	_s.set_bone_pose_position(hips_bone, hips_pos)
	_s.set_bone_pose_rotation(hips_bone, hips_basis.get_rotation_quaternion())
	_trunks._place_trunk(self, locals, hips_turn, hips_basis, hips_pos, lean, to_skeleton)


## His hips go as low as his feet need, like a weight on a spring: as soon as the foot behind him left the ground they came up 2 cm in one picture.
func _sit(low: float, delta: float) -> void:
	var rate := _plant_hips_rate if low > _hips_drop else _plant_hips_up
	var gap := _hips_drop - low
	var goes := _hips_goes + rate * gap
	var fades := exp(-rate * delta)
	_hips_drop = maxf(0.0, low + (gap + goes * delta) * fades)
	_hips_goes = (_hips_goes - rate * goes * delta) * fades


static func pose(skeleton: Skeleton3D, bone: int, parent: Basis, turned: Basis) -> void:
	skeleton.set_bone_pose_rotation(bone, (parent.inverse() * turned).get_rotation_quaternion())


func _pose(bone: int, parent: Basis, turned: Basis) -> void:
	pose(_s, bone, parent, turned)


## animation.json, asked for many times a picture.
static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return _numbers.get(key, fallback)


var _plant_ball_share: float = _n("plant_ball_share", 0.85)
var _plant_hips_drop: float = _n("plant_hips_drop", 0.1)
var _plant_hips_rate: float = _n("plant_hips_rate", 30.0)
var _plant_hips_up: float = _n("plant_hips_up", 14.0)
var _travel_chest_far: float = _n("travel_chest_far", 0.2)
var _travel_far_from: float = _n("travel_far_from", 0.7)
var _travel_far_to: float = _n("travel_far_to", 1.4)
var _travel_hips_far: float = _n("travel_hips_far", 0.75)
var _travel_hips_share: float = _n("travel_hips_share", 0.6)
