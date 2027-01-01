class_name LimbPlacer
extends RefCounted
## Last stage of the 3D body's pose (look only), every frame, after the recorded movements:
##  - the feet stay where they are planted while the body moves (FootPlanter) and never go under
##    the ground;
##  - the body leans over its feet when it speeds up, brakes or turns;
##  - moving at an angle to where he looks, the hips and legs turn that way, not the chest;
##  - a foot meets the ball (touch, pass, shot, tackle), the keeper's hands reach it;
##  - the head turns to what he looks at (HeadLook).
## Works in the skeleton's space. Numbers: data/config/animation.json (plant_*, reach_*, look_*).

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
## Foot on its way to the ball: +1 right / -1 left, where the ball is (world), how much (0..1).
var foot_side: float = 1.0
var foot_goal: Vector3 = Vector3.ZERO
var foot_weight: float = 0.0
## The ball has left: the foot goes on with its movement, and what it was away from it to meet the ball fades with foot_weight.
var foot_follows: bool = false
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
var _stand_was: float = 0.0
var _stand_comes: bool = false
## The foot that plays the ball is on its way there; how much it was at the last picture.
var _to_ball: bool = false
var _ball_was: float = 0.0
## That foot is in the air on its way there.
var stand_comes: bool = false
## He jumps off his standing foot: it leaves the ground with the recording, it does not carry him any longer.
var stand_jumps: bool = false
var _side_rest: Vector3 = Vector3.RIGHT
## Keeps a foot under him; not in the movements that leave the ground (support_free_actions).
var support: FootSupport = FootSupport.new()
var supports: bool = true
## He is about to kick with the foot of `foot_side`: that one is not brought down to carry him.
var strikes: bool = false
## Both feet may be in the air this long (seconds).
var air_most: float = 0.16
var _soles: Array[float] = [0.0, 0.0]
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
## How far his elbow turns around his arm for it (radians), and the weight at the last picture (_elbow_goes).
var _elbow_by: float = 0.0
var _touch_was: float = 0.0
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
var _foot_beside: Array[Vector3] = [Vector3.INF, Vector3.INF]

## The user's own men stand and run with a straight back; null for the others.
var posture: Posture = null

var _s: Skeleton3D
var _clips: ClipBlender
var _origin: Array[Vector3] = []
var _feet: Array[FootPlanter] = [FootPlanter.new(), FootPlanter.new()]
var _legs: Array = []
var _arms: Array = []
var _trunk: Array[int] = []
## The axis of each knee (left, right), in the thigh's own space.
var _hinges: Array[Vector3] = []
var _toe_rest: float = 0.0
var _ankle_rest: float = 0.0
var _hips_drop: float = 0.0
var _foot_away: Vector3 = Vector3.ZERO
## The foot that played the ball is down again and carries him: what is left of foot_weight no longer moves it.
var _played_down: Array[bool] = [false, false]
var _face_rest: Vector3 = Vector3.BACK
var _chest_rest: Vector3 = Vector3.BACK


## `straight`: he holds himself upright (Posture).
func setup(clips: ClipBlender, straight: bool = false) -> void:
	_clips = clips
	_s = clips.skeleton
	for i in range(_s.get_bone_count()):
		_origin.append(_s.get_bone_rest(i).origin)
	var b := clips.bones
	for side in ["Left", "Right"]:
		_legs.append([b[side + "UpLeg"], b[side + "Leg"], b[side + "Foot"], b[side + "ToeBase"]])
		_hinges.append(_s.get_bone_global_rest(b[side + "UpLeg"]).basis.orthonormalized().inverse() * Vector3.RIGHT)
		_arms.append([b[side + "Arm"], b[side + "ForeArm"], b.get(side + "Hand", b[side + "ForeArm"])])
	for key in ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head"]:
		if b.has(key):
			_trunk.append(b[key])
	if straight:
		posture = Posture.new()
		posture.setup(_s, _trunk)
	_toe_rest = _s.get_bone_global_rest(_legs[0][3]).origin.y
	_side_rest = _s.get_bone_global_rest(_trunk[0]).basis.orthonormalized().inverse() * Vector3.RIGHT
	_face_rest = _s.get_bone_global_rest(_trunk[_trunk.size() - 1]).basis.orthonormalized().inverse() * Vector3.BACK
	_chest_rest = _s.get_bone_global_rest(_trunk[_trunk.size() - 3]).basis.orthonormalized().inverse() * Vector3.BACK
	_ankle_rest = _s.get_bone_global_rest(_legs[0][2]).origin.y


func reset() -> void:
	for foot in _feet:
		foot.reset()
	_foot_beside.fill(Vector3.INF)
	_played_down.fill(false)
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
	var hips_basis := lean * Basis(Vector3.UP, -travel * _travel_hips_share) * hips_turn
	var hips_pos := hips_at + lean * Vector3(0.0, hips_at.y, 0.0) - Vector3(0.0, hips_at.y, 0.0)
	hips_pos.y += rise - (_hips_drop + maxf(crouch * support.grounded, sink)) / unit
	hips_pos += to_skeleton.basis * (shift + make_room)
	if posture != null:
		posture.begin(hips_basis)
		hips_pos += _stand_tall(locals, hips_turn, hips_at.y)
	var yaw := atan2(to_world.basis.z.x, to_world.basis.z.z) - travel
	var wanted_drop := -1.0 if hips_even else 0.0
	if stand_weight <= 0.001:
		_stand_was = 0.0
	stand_ankle = Vector3.INF
	# Once it has played the ball that foot comes down under him and carries him.
	var played := _ball_was
	_to_ball = foot_weight > 0.02 and (foot_weight >= _ball_was or foot_weight > _plant_ball_share)
	_ball_was = foot_weight
	var busy: Array[bool] = [_has_to_go(0) or strikes and foot_side < 0.0, _has_to_go(1) or strikes and foot_side >= 0.0]
	support.air_most = air_most
	support.update(delta, foot_down, foot_at, _soles, busy, to_world * hips_pos, to_world.basis.orthonormalized() * (Basis(Vector3.UP, -travel) * Vector3.BACK), supports and plant > 0.99 and standing < 0.5)
	for i in range(2):
		var leg: Array = _legs[i]
		# The recorded leg, turned the way he goes: hip, knee, ankle, ball of the foot.
		var thigh := warp * hips_turn * Basis(locals[leg[0]])
		var shin := thigh * Basis(locals[leg[1]])
		if (swing_thigh != 0.0 or swing_knee != 0.0) and (foot_side < 0.0) == (i == 0):
			shin = Basis(Vector3.RIGHT, swing_thigh + swing_knee) * shin
			thigh = Basis(Vector3.RIGHT, swing_thigh) * thigh
		if foot_open != 0.0 and (foot_side < 0.0) == (i == 0):
			# Around the leg itself: the knee and the foot turn out, the foot stays where it is.
			var shaft := (thigh * _origin[leg[1]] + shin * _origin[leg[2]]).normalized()
			var out := Basis(shaft, foot_open * (-1.0 if i == 0 else 1.0))
			thigh = out * thigh
			shin = out * shin
		if swing_out[i] != 0.0:
			var open := Basis(Vector3.BACK, swing_out[i] * (1.0 if i == 0 else -1.0))
			thigh = open * thigh
			shin = open * shin
		var foot := shin * Basis(locals[leg[2]])
		var hip := hips_at + warp * (hips_turn * _origin[leg[0]])
		var knee := hip + thigh * _origin[leg[1]]
		var ankle := knee + shin * _origin[leg[2]]
		var toe := ankle + foot * _origin[leg[3]]
		var sole := minf(toe.y - _toe_rest, ankle.y - _ankle_rest) * unit
		var planter := _feet[i]
		planter.near = feet_near
		planter.leaves = feet_leave
		planter.pivots = pivots
		if plant > 0.01:
			# The other foot is on its way beside the ball: it passes low over the ground, it does not stand there yet.
			var on_way := (stand_comes or stand_jumps) and (foot_side < 0.0) != (i == 0) or kick_swings and (foot_side < 0.0) == (i == 0) \
				or _to_ball and not foot_on_top and (foot_side < 0.0) == (i == 0) and support.weight[i] <= 0.0
			if rejoins:
				planter.rejoin(to_world * toe + shift, sole, standing)
			# He needs this foot under him: not farther from his hips than he can stand on.
			var under := Vector3(to_world.origin.x + (to_world.basis * hips_pos).x - (to_world * toe).x, 0.0, to_world.origin.z + (to_world.basis * hips_pos).z - (to_world * toe).z)
			under = under.normalized() * maxf(0.0, under.length() - _support_reach)
			planter.update(delta, to_world * toe + shift, sole, yaw, standing, _feet[1 - i].step_left > 0.0, on_way, support.weight[i], under)
		else:
			planter.reset()
		var recorded := foot
		var twist := Basis(Vector3.UP, planter.twist * plant)
		var goal := to_world * (toe + twist * (ankle - toe)) + shift + planter.offset * plant
		goal.y += planter.lift * plant
		foot = twist * foot
		_soles[i] = maxf(0.0, sole + planter.offset.y)
		if support.weight[i] > 0.0:
			# Its sole flat on the ground, the way it points.
			foot = _flat(foot, _s.get_bone_global_rest(leg[2]).basis.orthonormalized(), support.weight[i])
			goal = goal + to_world.basis * (twist * (toe - ankle)) - to_world.basis * (foot * _origin[leg[3]])
		# The leg hangs from the hips where they really are.
		var new_hip := hips_pos + hips_basis * _origin[leg[0]]
		var hip_there := to_world * new_hip
		if stand_weight > 0.001 and (foot_side < 0.0) != (i == 0):
			# Flat on the ground, pointing the way he looks.
			var flat := Basis(Vector3.UP, stand_turn) * _s.get_bone_global_rest(leg[2]).basis.orthonormalized()
			foot = Basis(foot.get_rotation_quaternion().slerp(flat.get_rotation_quaternion(), stand_weight))
			var spot := stand_goal - to_world.basis * (flat * _origin[leg[3]]) * 0.5
			# On its way there it steps over the ground, it does not slide on it.
			var far := Vector2(spot.x - goal.x, spot.z - goal.z).length()
			spot.y = _ankle_rest * unit
			if stand_steps:
				stand_ankle = spot
			# Still too far for his leg: it waits low in front of him until his body has come, it is not thrown up there.
			var ahead := Vector3(spot.x - hip_there.x, 0.0, spot.z - hip_there.z)
			var most_far := sqrt(maxf(0.0, pow((hip.distance_to(knee) + knee.distance_to(ankle)) * unit * _stance_leg_reach, 2.0) - pow(hip_there.y - spot.y, 2.0)))
			# Once it has stood there it only leaves.
			_stand_comes = stand_weight > _stand_was or _stand_comes and stand_weight == _stand_was
			var too_far := maxf(0.0, ahead.length() - most_far) if _stand_comes else 0.0
			if too_far > 0.0:
				spot -= ahead.normalized() * too_far
				spot.y += _stance_wait_height * stand_lift * smoothstep(0.0, 0.08, too_far)
			# It leaves the ground before it goes.
			var goes := smoothstep(stand_leaves, 1.0, stand_weight) if _stand_comes and stand_leaves > 0.0 else stand_weight
			goal = LimbSolver.swing(hip_there, goal, spot, goes)
			goal.y += stand_lift * sqrt(maxf(0.0, sin(stand_weight * PI))) * minf(_stance_step_lift, far * 0.5)
			if stand_weight > 0.95 and too_far < 0.02:
				_stand_comes = false
				_hold_as_drawn(i, to_world, to_world * toe + shift, goal, foot, recorded, yaw, false)
			elif stand_weight > 0.5:
				planter.reset()
			_stand_was = stand_weight
		var plays := foot_weight > 0.001 and (foot_side < 0.0) == (i == 0)
		_played_down[i] = _played_down[i] and plays and foot_weight <= played
		plays = plays and not _played_down[i]
		if plays:
			if foot_rolls:
				foot = _flat(foot, _s.get_bone_global_rest(leg[2]).basis.orthonormalized(), foot_weight)
			if not foot_follows:
				_foot_away = _ankle_at_ball(to_world, foot * _origin[leg[3]], unit) - goal
			# Over the ground, there and back.
			var step := Vector2(_foot_away.x, _foot_away.z).length()
			var away := _foot_away
			if foot_lands:
				away.y *= foot_weight
				step = 0.0
			# A ball under his own hips is out of reach: no leg folds that far.
			if foot_low:
				# Too far for his leg: the foot goes as near as it can over the ground, the leg is not thrown up toward it.
				var there := goal + away - hip_there
				var most_far := sqrt(maxf(0.0, pow((hip.distance_to(knee) + knee.distance_to(ankle)) * unit * _stance_leg_reach, 2.0) - there.y * there.y))
				var out := Vector2(there.x, there.z).length()
				if out > most_far:
					away -= Vector3(there.x, 0.0, there.z) * (1.0 - most_far / out)
			var room := smoothstep(_reach_too_near, _reach_near_enough, hip_there.distance_to(goal + away) / maxf(0.01, (hip.distance_to(knee) + knee.distance_to(ankle)) * unit))
			goal = LimbSolver.swing(hip_there, goal, goal + away, foot_weight * room)
			goal.y += pow(sin(foot_weight * room * PI), 2.0) * minf(_reach_step_lift, step * 0.3)
		# Neither its toes nor its ankle go into the ground on the way.
		var toe_at := goal.y + (to_world.basis * (foot * _origin[leg[3]])).y
		# The foot that plays the ball passes over the ground, it does not sweep it, as long as the other one carries him.
		var skims := _reach_over_ground * foot_weight if (foot_side < 0.0) == (i == 0) and not planter.planted and foot_down[1 - i] else 0.0
		goal.y += maxf(0.0, maxf(floor_height() + skims - toe_at, (to_world * Vector3(0.0, _ankle_rest * 0.7, 0.0)).y - goal.y)) * plant
		var goal_here := to_skeleton * goal
		var length := hip.distance_to(knee) + knee.distance_to(ankle)
		# It comes down from the ball: where it lands it stays, it is not drawn back over the ground to where the recording has it,
		# if he can stand on it there.
		if plays and planter.planted and foot_weight < played and toe_at < floor_height() + _played_lands \
				and new_hip.distance_to(goal_here) < length:
			_played_down[i] = true
			_hold_as_drawn(i, to_world, to_world * toe + shift, goal, foot, recorded, yaw, true)
		if drops and not (foot_rises and (foot_side < 0.0) == (i == 0)):
			wanted_drop = maxf(wanted_drop, new_hip.distance_to(goal_here) - length * _plant_leg_stretch)
		# Left too far behind to stay on the ground: it lifts instead of being dragged.
		# The same when his body comes down on it.
		if planter.planted and ((new_hip.distance_to(goal_here) - length) * unit > _plant_overreach \
				or new_hip.distance_to(goal_here) < length * _plant_underreach):
			planter.let_go()
		foot_at[i] = goal + to_world.basis * (foot * _origin[leg[3]]) * 0.5
		foot_down[i] = planter.planted
		var beside := foot_at[i] - to_world * hips_pos
		if delta > 0.0:
			foot_speed[i] = Vector3.ZERO if _foot_beside[i] == Vector3.INF else ((beside - _foot_beside[i]) / delta).limit_length(12.0)
			_foot_beside[i] = beside
		var moved := new_hip - hip
		var bend := Vector3.ZERO
		if knee_ahead > 0.0 and foot_weight > 0.001 and (foot_side < 0.0) == (i == 0):
			bend = warp * Vector3.BACK * hip.distance_to(knee) * knee_ahead * foot_weight
		var turns := LimbSolver.solve(new_hip, knee + moved, ankle + moved, goal_here, _plant_leg_stretch, bend, false, thigh * _hinges[i], true)
		var heel := _raise_heel(turns, foot * _origin[leg[3]], foot_down[i])
		if heel > 0.0:
			# His ankle cannot fold more: the heel comes up over the toes that stay down.
			var tilt := Basis((turns[0] as Basis) * thigh * _hinges[i], heel)
			var toes_by := foot * _origin[leg[3]] - tilt * foot * _origin[leg[3]]
			# On its way the heel turns alone, but its toes do not go into the ground for it.
			var under_by := floor_height() - (to_world * (goal_here + tilt * foot * _origin[leg[3]])).y
			if foot_down[i] or under_by > 0.0:
				goal_here += toes_by if foot_down[i] else to_skeleton.basis * (Vector3.UP * minf(under_by, maxf(0.0, (to_world.basis * toes_by).y)))
				turns = LimbSolver.solve(new_hip, knee + moved, ankle + moved, goal_here, _plant_leg_stretch, bend, false, thigh * _hinges[i], true)
			foot = tilt * foot
		thigh = (turns[0] as Basis) * thigh
		shin = (turns[1] as Basis) * shin
		_pose(leg[0], hips_basis, thigh)
		_pose(leg[1], thigh, shin)
		_pose(leg[2], shin, foot)
	var most := _plant_hips_drop
	_hips_drop = lerpf(_hips_drop, clampf(_hips_drop + wanted_drop * unit, 0.0, most) if wanted_drop > 0.0 or hips_even else 0.0,
		1.0 - exp(-_plant_hips_rate * delta))
	_s.set_bone_pose_position(hips_bone, hips_pos)
	_s.set_bone_pose_rotation(hips_bone, hips_basis.get_rotation_quaternion())
	_place_trunk(locals, hips_turn, hips_basis, hips_pos, lean, to_skeleton)


## The foot drawn at `goal` (its ankle) and turned as `foot` stays there when nothing else holds it: `at` and `recorded`, where
## the recording has the ball of that foot and how it is turned.
func _hold_as_drawn(i: int, to_world: Transform3D, at: Vector3, goal: Vector3, foot: Basis, recorded: Basis, yaw: float, there: bool) -> void:
	var toe := goal + to_world.basis * (foot * _origin[_legs[i][3]])
	var rest := _s.get_bone_global_rest(_legs[i][2]).basis.orthonormalized().inverse() * Vector3.BACK
	var now := foot * rest
	var was := recorded * rest
	_feet[i].hold(at, toe - at, yaw, wrapf(atan2(now.x, now.z) - atan2(was.x, was.z), -PI, PI), there)


## This foot has something else to do than to carry him: play the ball, stand where a kick or a cut wants it.
func _has_to_go(i: int) -> bool:
	var plays := (foot_side < 0.0) == (i == 0)
	# Low over the ground after a long time in the air, the foot that has played the ball may carry him.
	var lands := _to_ball and not kick_swings and support.air > _support_ball_air and _soles[i] < _support_ball_height
	return plays and (_to_ball and not lands or kick_swings) or not plays and (stand_weight > 0.001 or stand_jumps)


## `foot` with its sole flat, by `share`, pointing the same way.
func _flat(foot: Basis, rest: Basis, share: float) -> Basis:
	var way := foot * rest.inverse() * Vector3.BACK
	var level := Basis(Vector3.UP, atan2(way.x, way.z)) * rest
	return Basis(foot.get_rotation_quaternion().slerp(level.get_rotation_quaternion(), share))


## How much the heel must come up (radians) so that the foot is not folded toward the shin more than a
## person's: `turns` from LimbSolver, `toe` from the ankle.
func _raise_heel(turns: Array, toe: Vector3, down: bool) -> float:
	var up := (turns[3] as Vector3) - (turns[2] as Vector3)
	var fold := up.angle_to(toe)
	var least := deg_to_rad(_ankle_least_degrees)
	var soft := deg_to_rad(_ankle_soft_degrees)
	if fold >= least + soft:
		return 0.0
	# It gives way little by little before the limit.
	var allowed := least + soft * exp((fold - least - soft) / soft)
	# The knee folds as the ankle rises, which closes the ankle again: a little more.
	return (allowed - fold) * (1.35 if down else 1.0)


## Standing still: the hips above the feet, and up to where the straighter leg is almost stretched (the
## feet that are under the ground will be lifted out of it).
func _stand_tall(locals: Array[Quaternion], hips_turn: Basis, hips_y: float) -> Vector3:
	if posture.tall <= 0.0:
		return Vector3.ZERO
	var reach: Array[Vector3] = []
	for leg: Array in _legs:
		var thigh := hips_turn * Basis(locals[leg[0]])
		var shin := thigh * Basis(locals[leg[1]])
		var ankle := thigh * _origin[leg[1]] + shin * _origin[leg[2]]
		var hip := hips_y + (hips_turn * _origin[leg[0]]).y
		var toe := ankle + shin * Basis(locals[leg[2]]) * _origin[leg[3]]
		var under := minf(0.0, hip + minf(toe.y - _toe_rest, ankle.y - _ankle_rest))
		reach.append(ankle - Vector3(0.0, under, 0.0))
	var leg: Array = _legs[0]
	return posture.stand(reach, _origin[leg[1]].length() + _origin[leg[2]].length(), _s.get_bone_global_rest(leg[2]).origin.z - _s.get_bone_global_rest(leg[0]).origin.z)


## Chest, neck and head: the chest keeps looking ahead, the head goes toward the ball. Then the hands.
func _place_trunk(locals: Array[Quaternion], hips_turn: Basis, hips_basis: Basis, hips_pos: Vector3,
		lean: Basis, to_skeleton: Transform3D) -> void:
	var recorded := hips_turn
	# The recorded head already looks somewhere: only the difference is added.
	var face := hips_turn
	var front := Vector3.BACK
	for k in range(1, _trunk.size()):
		face = face * Basis(locals[_trunk[k]])
		if k == _trunk.size() - 3:
			front = face * _chest_rest
	var ahead := face * _face_rest
	var keep := look_hold * _look_steady
	var yaw := look_yaw - atan2(ahead.x, ahead.z) * keep
	if neck_most > 0.0:
		var turned := wrapf(atan2(ahead.x, ahead.z) + yaw - atan2(front.x, front.z), -PI, PI)
		yaw += clampf(turned, -neck_most, neck_most) - turned
	var pitch := look_pitch - atan2(-ahead.y, Vector2(ahead.x, ahead.z).length()) * keep
	# A movement that keeps his neck: he does not bow his head more than in the recording, his eyes do the rest.
	pitch = lerpf(minf(pitch, 0.0), pitch, look_neck)
	var parent := hips_basis
	var at := hips_pos
	var chest := hips_basis
	var chest_at := hips_pos
	for k in range(1, _trunk.size()):
		var bone := _trunk[k]
		var origin := _origin[bone]
		recorded = recorded * Basis(locals[bone])
		var wanted := lean * recorded
		var is_head := k == _trunk.size() - 1
		if k >= _trunk.size() - 2:
			var share := 1.0 if is_head else _look_neck_share * look_neck
			wanted = Basis(Vector3.UP, yaw * share) * Basis(Basis(Vector3.UP, look_yaw * share) * Vector3.RIGHT, pitch * share) * recorded
		elif k == 1:
			# Half the turn between hips and chest here, the rest above.
			wanted = Basis(parent.get_rotation_quaternion().slerp(wanted.get_rotation_quaternion(), 0.5)) \
				if absf(travel) > 0.05 else wanted
		if head_level > 0.0 and k >= _trunk.size() - 2:
			# His eyes stay level: the neck gives back half of it, the head the rest.
			wanted = Basis(Vector3.BACK, lean_side * head_level * (1.0 if is_head else 0.5)) * wanted
		if k == _trunk.size() - 3:
			# The shoulders come along a little, more when he looks over one of them.
			wanted = Basis(Vector3.UP, look_yaw * look_hold * lerpf(_look_chest_share, _look_chest_share_far, smoothstep(0.7, 1.4, absf(look_yaw)))) * wanted
		if posture != null:
			wanted = posture.straighten(k, wanted)
		if shoulders_ahead != 0.0 and k <= _trunk.size() - 3:
			wanted = Basis(Vector3.UP, shoulders_ahead * float(k) / float(_trunk.size() - 3)) * wanted
		if fold != 0.0 and k <= _trunk.size() - 3:
			# Around the hips' own left to right.
			wanted = Basis((hips_basis * _side_rest).normalized(), fold * float(k) / float(_trunk.size() - 3)) * wanted
		at += parent * origin
		_pose(bone, parent, wanted)
		parent = wanted
		if k <= _trunk.size() - 3:
			chest = wanted
			chest_at = at
	if hands_weight > 0.001 or touch_weight > 0.001:
		_place_hands(locals, chest, chest_at, to_skeleton)
	_touch_was = touch_weight


func _place_hands(locals: Array[Quaternion], chest: Basis, chest_at: Vector3, to_skeleton: Transform3D) -> void:
	var per_meter := to_skeleton.basis.get_scale().y
	# On the ball: each palm on its side of it, as it is drawn.
	var on_ball := hands_gap < 0.0
	var ball := to_skeleton * (hands_goal + (Vector3.UP * _ball_lift if on_ball else Vector3.ZERO))
	var gap := (_ball_shown + _reach_hands_gap if on_ball else hands_gap) * per_meter
	for i in range(2):
		var arm: Array = _arms[i]
		var shoulder: int = _clips.parents[arm[0]]
		var base := chest
		var at := chest_at
		if shoulder != _trunk[_trunk.size() - 3]:
			at += base * _origin[shoulder]
			base = base * Basis(locals[shoulder])
		at += base * _origin[arm[0]]
		var upper := base * Basis(locals[arm[0]])
		var fore := upper * Basis(locals[arm[1]])
		var elbow := at + upper * _origin[arm[1]]
		var wrist := elbow + fore * _origin[arm[2]]
		# Each hand on its side of the ball.
		var side := (chest * Vector3.RIGHT) * (gap if i == 0 else -gap)
		var place := ball + side
		if on_ball:
			# The wrist is a palm's length before it, the way the arm comes.
			var comes := place - at
			place -= comes.normalized() * _reach_hands_palm * per_meter
		var goal := wrist.lerp(place, hands_weight)
		var bend := Vector3.ZERO
		if touch_weight > 0.001 and (touch_side < 0.0) == (i == 0):
			goal = wrist.lerp(to_skeleton * touch_goal, touch_weight)
			bend = _elbow_goes(elbow - at, wrist - at, goal - at, to_skeleton.basis * touch_elbow, touch_weight)
			if touch_elbow != Vector3.ZERO:
				# Only as far as the hand is on him: an arm that is his own again folds as in the movement.
				goal = goal.lerp(_lower_on_him(at, goal, (to_skeleton.basis * touch_down).normalized(), _touch_folds * per_meter), smoothstep(0.0, 0.5, touch_weight))
		var turns := LimbSolver.solve(at, elbow, wrist, goal, 0.98, bend)
		upper = (turns[0] as Basis) * upper
		_pose(arm[0], base, upper)
		_pose(arm[1], upper, (turns[1] as Basis) * fore)


## What to add to the elbow so that it turns around the arm, from its side in the movement to where `pull` has it, by `share`.
## Simply added, a pull the other way went through the arm: the elbow changed sides in one picture.
func _elbow_goes(elbow: Vector3, wrist: Vector3, goal: Vector3, pull: Vector3, share: float) -> Vector3:
	var dir := goal.normalized()
	var own := (LimbSolver.arc(wrist, goal) * elbow).slide(dir)
	var full := (own + pull).slide(dir)
	if own.length() < 0.0001 or full.length() < 0.0001:
		return pull * share
	var by := own.signed_angle_to(full, dir)
	# The way round it has begun: behind him both ways are as long.
	if _touch_was > 0.0 and absf(by + TAU * signf(_elbow_by) - _elbow_by) < absf(by - _elbow_by):
		by += TAU * signf(_elbow_by)
	_elbow_by = by
	return Basis(dir, by * share) * own.lerp(own.normalized() * full.length(), share) - own


## His shoulder is right at the place for his hand: the arm cannot fold that much, the hand would go through. It goes lower down.
static func _lower_on_him(shoulder: Vector3, goal: Vector3, down: Vector3, least: float) -> Vector3:
	var to := goal - shoulder
	if to.length() >= least:
		return goal
	var along := to.dot(down)
	return goal + down * (sqrt(along * along + least * least - to.length_squared()) - along)


## Where the ankle must be for the foot to touch the ball from behind.
func _ankle_at_ball(to_world: Transform3D, toe_from_ankle: Vector3, unit: float) -> Vector3:
	var ahead := Vector3(to_world.basis.z.x, 0.0, to_world.basis.z.z).normalized()
	var way := (to_world.basis * toe_from_ankle)
	if foot_rolls:
		return foot_goal - Vector3(way.x, 0.0, way.z) * _sole_rolls_share + Vector3.UP * (_ball_top + _toe_rest * unit - way.y)
	if foot_on_top:
		return foot_goal - Vector3(way.x, 0.0, way.z) * 0.7 + Vector3.UP * _reach_sole_height
	if foot_under:
		var below := foot_goal - Vector3(way.x, 0.0, way.z) * _reach_under_share
		below.y = maxf(foot_goal.y - _reach_under_drop, _ankle_rest * unit)
		return below
	if foot_heel != Vector3.ZERO:
		# On the other side of the ball, the heel at its middle.
		return foot_goal - foot_heel * _reach_heel_gap + Vector3.UP * (_reach_heel_height * unit - foot_goal.y + _ankle_rest * unit)
	if foot_inside != Vector3.ZERO:
		# The middle of the foot, square behind the ball.
		var square := foot_goal - foot_inside * lerpf(_reach_inside_gap, _pivot_inside_gap, pivots) - way * lerpf(_reach_inside_share, _reach_toe_share, foot_stretches)
		square.y = maxf(square.y, _ankle_rest * unit)
		return square
	# The toe of the shoe on the skin of the ball.
	var goal := foot_goal - ahead * _reach_ball_gap - Vector3(way.x, 0.0, way.z) * _reach_toe_share
	goal.y -= way.y * _reach_foot_share
	goal.y = maxf(goal.y, _ankle_rest * unit)
	return goal


func _pose(bone: int, parent: Basis, turned: Basis) -> void:
	_s.set_bone_pose_rotation(bone, (parent.inverse() * turned).get_rotation_quaternion())


## animation.json, asked for many times a picture.
static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return _numbers.get(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _ankle_least_degrees: float = _n("ankle_least_degrees", 78.0)
var _ankle_soft_degrees: float = _n("ankle_soft_degrees", 14.0)
var _look_chest_share: float = _n("look_chest_share", 0.12)
var _look_chest_share_far: float = _n("look_chest_share_far", 0.2)
var _look_neck_share: float = _n("look_neck_share", 0.4)
var _look_steady: float = _n("look_steady", 0.8)
var _plant_ball_share: float = _n("plant_ball_share", 0.85)
var _plant_hips_drop: float = _n("plant_hips_drop", 0.1)
var _plant_hips_rate: float = _n("plant_hips_rate", 18.0)
var _plant_leg_stretch: float = _n("plant_leg_stretch", 0.995)
var _plant_overreach: float = _n("plant_overreach", 0.05)
var _plant_underreach: float = _n("plant_underreach", 0.4)
var _reach_ball_gap: float = _n("reach_ball_gap", 0.12)
var _reach_toe_share: float = _n("reach_toe_share", 1.24)
var _reach_foot_share: float = _n("reach_foot_share", 0.75)
var _reach_hands_palm: float = _n("reach_hands_palm", 0.08)
var _reach_hands_gap: float = _n("reach_hands_gap", 0.13)
var _reach_heel_gap: float = _n("reach_heel_gap", 0.18)
var _reach_heel_height: float = _n("reach_heel_height", 0.04)
var _reach_inside_gap: float = _n("reach_inside_gap", 0.15)
var _reach_inside_share: float = _n("reach_inside_share", 0.45)
var _reach_near_enough: float = _n("reach_near_enough", 0.6)
var _reach_over_ground: float = _n("reach_over_ground", 0.035)
var _played_lands: float = _n("played_lands", 0.02)
var _pivot_inside_gap: float = _n("pivot_inside_gap", 0.17)
var _sole_rolls_share: float = _n("sole_rolls_share", 0.85)
## The top of the ball as it is drawn, over its middle in the game.
var _ball_lift: float = float(Config.get_value("ball", "radius", 0.11)) * (_n("ball_visual_scale", 1.2) - 1.0)
var _ball_shown: float = float(Config.get_value("ball", "radius", 0.11)) * _n("ball_visual_scale", 1.2)
var _ball_top: float = float(Config.get_value("ball", "radius", 0.11)) * (2.0 * _n("ball_visual_scale", 1.2) - 1.0)
var _reach_sole_height: float = _n("reach_sole_height", 0.2)
var _reach_step_lift: float = _n("reach_step_lift", 0.06)
var _reach_too_near: float = _n("reach_too_near", 0.35)
var _reach_under_drop: float = _n("reach_under_drop", 0.12)
var _reach_under_share: float = _n("reach_under_share", 0.8)
var _stance_leg_reach: float = _n("stance_leg_reach", 0.97)
var _stance_step_lift: float = _n("stance_step_lift", 0.09)
var _stance_wait_height: float = _n("stance_wait_height", 0.1)
var _support_ball_air: float = _n("support_ball_air", 0.13)
var _support_ball_height: float = _n("support_ball_height", 0.09)
var _support_reach: float = _n("support_reach", 0.4)
var _touch_folds: float = _n("touch_folds", 0.34)
var _travel_hips_share: float = _n("travel_hips_share", 0.6)
