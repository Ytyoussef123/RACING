class_name Player
extends Node3D
## A player on the court: movement (PlayerMotion), look, identity (PlayerProfile + stat sheet),
## stamina, and links to its team, ball handling and AI memory.
## Controllers write `intent`; the match calls move() then handling.

var motion: PlayerMotion
var radius: float
var height: float
var team: Team
var slot_index: int = 0
var role: String = "MID"
var is_keeper: bool = false
## The person plays him now (HumanControl).
var selected: bool = false
var intent: PlayerIntent = PlayerIntent.new()
var handling: BallHandling = BallHandling.new()
var reception: Reception = Reception.new()
## The roulette he is doing, if any: it moves him and the ball.
var roulette: RouletteMove = RouletteMove.new()
## Another trick done foot by foot (drag-back): it moves him and the ball too.
var trick: TrickMove = TrickMove.new()
## How steady he is on his legs (BodyDuel).
var footing: Footing = Footing.new()
var ai: AiPlayerState = AiPlayerState.new()
## Seconds left slowed down after a missed tackle or a lost shoulder duel (or fooled by a skill).
var stun_timer: float = 0.0
## Seconds left during which the ball passes through this player (nutmegged).
var ghost_timer: float = 0.0
## Identity and attributes; null for anonymous test players.
var profile: PlayerProfile = null
var number: int = 0
var display_name: String = ""
## Physical attributes used in shoulder duels (0..99).
var strength: float = 50.0
var balance: float = 50.0
## "right" or "left", and weak foot accuracy 1..4.
var preferred_foot: String = "right"
var weak_foot: int = 4
## Gameplay numbers from the attributes for the current role (StatEffects); empty = neutral.
var sheet: Dictionary = {}
## Stamina left, 0..1: sprinting uses it, the rest of the time it comes back.
var energy: float = 1.0
## He sprints now (his circle shows it).
var sprinting: bool = false
## Keeper only: the ball is in his hands (KeeperHands), and for how long (seconds).
var ball_in_hands: bool = false
var _in_hand := BallInHand.new()
var _grip := KeeperGrip.new()
## What keeps the ball he holds out of his body (look only).
var _held_room := BallRoom.new()
## The foot of the volley in progress (+1 right, -1 left), set by Volley (look: KickStance.foot).
var volley_side: float = 1.0
var hands_time: float = 0.0
## Keeper only: seconds since he began to put the ball down (below 0: he is not putting it down).
var place_time: float = -1.0
## Keeper only: seconds left during which the other side still leaves him the ball he has just put down.
var placed_left: float = 0.0
## Where he caught it, from his feet (KeeperHands brings it to his chest).
var caught_at: Vector3 = Vector3.ZERO
## The match ball, for the look only (head, feet and hands follow it); set by BallHandling.
var ball: BallPhysics = null

## Slide tackle in progress: seconds left, its length, direction and starting speed.
var slide_time: float = 0.0
var tackle_pending: bool = false
## The slide has won the ball of this opponent: it leaves when the foot is there, in so many seconds at the most.
var slide_wins: Player = null
var slide_wins_left: float = 0.0
## Seconds since this slide took the ball away (< 0: it has not).
var slide_took: float = -1.0
var _held_ball: bool = false
## The slide has already taken a man, or won the ball: it is not judged again (Fouls).
var slide_judged: bool = false
## On the ground after a foul: seconds until he can move again. Then the time he still limps.
var down_time: float = 0.0
var injury_left: float = 0.0
var _fall_way: Vector3 = Vector3.ZERO
var _get_up: GetUp = GetUp.new()
## An opponent leans on him: seconds since (counting down), and where he is.
var _contact_left: float = 0.0
var _contact_way: Vector3 = Vector3.ZERO
var _contact_with: Player = null
## Led by GoalCelebration: he goes at this speed whatever his intent, his movement does the rest.
var led: bool = false
## The way he faces at the end of the step he is led (ZERO: as before).
var _led_way: Vector3 = Vector3.ZERO
## He and a teammate hold each other (CelebrationGroup): their bodies are not pushed apart.
var held: bool = false
## What his arms do after a goal (CheerArms): "open" on the run, "up", "clap", "pat" (his hand on somebody),
## or "" for nothing special; and the point his hand goes to.
var gesture: String = ""
var gesture_at: Vector3 = Vector3.ZERO
## What he looks at instead of the ball (watch).
var _watched: Vector3 = Vector3.ZERO
var _watching: bool = false

var _slide_total: float = 1.0
var _slide_dir: Vector3 = Vector3.RIGHT
var _slide_speed: float = 0.0

var _stun_move_factor: float
## Jointed body (look only): joints and meshes built under Body/Pose.
var _rig: PlayerRig
var _animator: PlayerAnimator
var _glide: StepGlide = StepGlide.new()
## Seconds his look has to catch up, and the pictures it let pass (_out_of_sight).
var _look_due: float = 0.0
var _looks_skipped: int = 0

@onready var _body: Node3D = $Body
@onready var _ring: SelectionRing = $SelectionRing
@onready var _shadow: Node3D = $Shadow


func _ready() -> void:
	motion = PlayerMotion.new()
	radius = float(Config.get_value("player", "radius", 0.35))
	height = float(Config.get_value("player", "height", 1.75))
	_stun_move_factor = float(Config.get_value("player", "stun_move_factor", 0.25))
	strength = float(Config.get_value("player", "default_strength", 50.0))
	balance = strength
	_rig = PlayerRig.new()
	_rig.build($Body/Pose)
	_animator = PlayerAnimator.new(_rig)
	_scale_body()
	set_selected(false)
	# The soft shade under him sets him on the ground; darker when it stands in for the sun's shadow
	# (switched off in Settings). All players share the material.
	var shade: StandardMaterial3D = (_shadow as MeshInstance3D).mesh.surface_get_material(0)
	shade.albedo_color.a = CourtMaterials.number("foot_shade", 0.34) if Settings.shadows_on else CourtMaterials.number("foot_shade_alone", 0.55)


func _process(delta: float) -> void:
	var part := Engine.get_physics_interpolation_fraction()
	_show_at(shown_position(part) - position, _glide.yaw(_yaw(), part))
	if selected:
		_ring.point(handling.aim_direction(self, intent), delta)
		_ring.show_sprint(sprinting)
	_look_due += delta
	if _out_of_sight() and _looks_skipped + 1 < int(Config.get_value("performance", "out_of_sight_every", 3)):
		_looks_skipped += 1
		return
	if not BodyCrew.takes(self, part, ball_in_hands or _held_ball or _in_hand.active() or _animator.new_body()):
		look_now(part)


## His body for the time that has passed since it was last worked out (BodyCrew: on any core).
func look_now(part: float) -> void:
	update_look(_look_due, part)
	_look_due = 0.0
	_looks_skipped = 0


## Nobody sees him now, nor will at the next pictures, and he does nothing special: his body is worked out less often
## (it is most of the phone's work). The game itself does not change.
func _out_of_sight() -> bool:
	if selected or ball_in_hands or handling.dribbling.active or not _animator.action.is_empty():
		return false
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	var margin := float(Config.get_value("performance", "out_of_sight_margin", 1.5))
	for off: Vector3 in [Vector3.ZERO, Vector3(margin, 0.0, 0.0), Vector3(-margin, 0.0, 0.0), Vector3(0.0, 0.0, margin),
			Vector3(0.0, 0.0, -margin), Vector3(0.0, height + 0.5, 0.0)]:
		if camera.is_position_in_frustum(position + off):
			return false
	return true


## Where he is drawn, `part` (0..1) of the way through the game's last step.
func shown_position(part: float) -> Vector3:
	return _glide.place(position, part)


## Builds the body meshes if needed and animates the body for `delta` seconds (look only).
## Called every frame; tests that step the match by hand call it themselves.
func update_look(delta: float, part: float = 1.0) -> void:
	_rig.refresh()
	_animator.keeper = is_keeper
	_animator.holding = ball_in_hands
	_animator.awaiting = reception.expecting()
	_animator.next_way = handling.next_way
	_animator.has_ball = handling.dribbling.active
	# With the ball, where he wants to take it; not the steps he makes to go to it (DribbleAssist).
	var goes := intent.dribble_dir if intent.dribble_dir != Vector3.ZERO and handling.dribbling.active else intent.move
	_animator.carries = goes if goes != intent.move else Vector3.ZERO
	_animator.wanted = Vector3(goes.x, 0.0, goes.z) if not is_keeper and stun_timer <= 0.0 and slide_time <= 0.0 else Vector3.ZERO
	_animator.strafing = intent.face.length() > 0.1 or is_keeper
	_animator.pivot = motion.spot.shown()
	_animator.pivot_left = motion.spot.left
	_animator.watches = ai.watch.active
	_animator.guarding = intent.match_up_held and intent.face.length() > 0.1
	_animator.sliding = slide_time > 0.0
	_animator.slide_took = slide_took
	_animator.slide_wins = is_instance_valid(slide_wins)
	# Nobody has the ball yet in a warm-up: "ball != null" asked by several cores at once is not safe while it is null (BodyCrew).
	var ball_is := is_instance_valid(ball)
	_animator.ball_known = ball_is
	_animator.team = team
	_animator.rival = _contact_way if _contact_left > 0.0 and down_time <= 0.0 else Vector3.ZERO
	_animator.duel = footing.lean if down_time <= 0.0 else 0.0
	_animator.rival_man = _contact_with if _animator.rival != Vector3.ZERO and is_instance_valid(_contact_with) else null
	_animator.holds = footing.lean if is_instance_valid(footing.held_by) and down_time <= 0.0 else 0.0
	_animator.hurt = injury_left > 0.0 and down_time <= 0.0
	_animator.beat = float(number + (team.index * 7 if team != null else 0))
	if ball_is:
		if ball_in_hands and _animator.model != null and not _animator.throwing():
			_hold_under_chin(part, delta)
		_animator.ball_at = ball.shown(part)
		_animator.ball_speed = Vector3(ball.velocity.x, 0.0, ball.velocity.z)
		_animator.ball_rise = ball.velocity.y
		_animator.ball_meets = handling.dribbling.next_touch(self, ball) if handling.dribbling.active else -1.0
	if _watching:
		_animator.ball_known = true
		_animator.ball_at = _watched
		_animator.ball_speed = Vector3.ZERO
	_animator.gesture = gesture
	_animator.gesture_at = gesture_at
	_animator.calm = _watching
	_animator.chest = handling.chest
	# A held kick winds the body up: the shot or clearance, or the pass.
	_animator.windup = ""
	_animator.windup_amount = 0.0
	_animator.pass_held = handling.held_kick.kind in ["pass", "through"]
	_animator.pass_long = handling.held_kick.lofted
	if _animator.pass_held:
		_animator.windup_side = KickStance.foot(self, "pass_long" if _animator.pass_long else "pass", handling.next_way)
	_hold_side_pass()
	if handling.bar_shown():
		_animator.windup = "kick" if handling.is_charging or handling.held_kick.kind == "clear" else "pass"
		_animator.windup_amount = handling.bar_value()
		if _animator.held_way == Vector3.ZERO:
			_animator.windup_side = KickStance.foot(self, _animator.windup, Vector3.ZERO)
	# As he is drawn (_show_at): a move can turn him after that, the next picture shows it.
	_animator.update(delta, motion.velocity, Vector3(sin(_body.rotation.y), 0.0, cos(_body.rotation.y)), motion.turn_rate, motion.top_speed(true))
	if ball_in_hands and ball_is and _animator.model != null and _animator.throwing():
		_in_hand.see(_animator.model.places.hand(_animator.model, _animator.side), delta)
		ball.in_hand = _in_hand.drawn(_animator.action_time)
		if ball.in_hand == Vector3.INF:
			ball.in_hand = ball.shown(part)
		ball.in_hand += _out_of_him(ball.in_hand, delta)
	elif _in_hand.active():
		_in_hand.forget()
		if ball_is:
			ball.in_hand = Vector3.INF
	elif ball_is and ball_in_hands == false and _held_ball:
		ball.in_hand = Vector3.INF
	if ball_in_hands or _grip.active():
		_grip.finish(self, delta, ball.shown(part) + Vector3.UP * (_animator.model.ball_round - ball.radius) if ball_is and ball_in_hands and _animator.model != null else Vector3.INF)
	_held_ball = ball_in_hands
	if _contact_left > 0.0 and _animator.model != null:
		_animator.model.places.keep_trunk(_animator.model, shown_position(part))


## PASS is held and he stands: he waits for one of the user's own passes (SidePass), on the foot that will play it. Once he
## waits so he does not change his mind while the bar fills.
func _hold_side_pass() -> void:
	var held := handling.held_pass
	var had := _animator.held_way != Vector3.ZERO
	if not _animator.pass_held or _animator.pass_long or held.is_empty() or not had and not SidePass.plays(self, held["way"], held["pace"], 1.0):
		if not _animator.striking():
			_animator.held_way = Vector3.ZERO
		return
	_animator.windup_side = _side_foot(held["way"])
	_animator.held_way = held["way"]
	_animator.held_across = SidePass.across(motion.facing, held["way"], _animator.windup_side)


## The keeper gathers the ball: it comes up to his chest as his back does, not in front of his face (look only). His
## hands go to it (LimbPlacer) and lie on it (KeeperGrip).
func _hold_under_chin(part: float, delta: float) -> void:
	ball.in_hand = Vector3.INF
	var at := ball.shown(part)
	var over := at.y - (_animator.model.places.neck_height(_animator.model) - float(Config.get_value("player", "keeper_ball_under_neck", 0.3)))
	if over > 0.0 and not _animator.playing("dive"):
		at += Vector3.DOWN * minf(over, 0.35)
	ball.in_hand = at + _out_of_him(at, delta)


## What keeps the ball he holds at `at` out of his chest and his legs, as he was at the last picture.
func _out_of_him(at: Vector3, delta: float) -> Vector3:
	var model := _animator.model
	var round := model.ball_round
	# On the ground after a dive his arms lie on it, too.
	return _held_room.out_of(delta, model.shape.trunk(_animator.playing("dive")) + model.shape.leg(0) + model.shape.leg(1), at + Vector3.UP * (round - ball.radius),
		round + (0.0 if _animator.throwing() else float(Config.get_value("player", "keeper_ball_room", 0.03))), false)


## Plays a short animation: "kick", "tackle", "shoulder", "dive", "skill", "celebrate".
## side: +1 right / -1 left (dive and shoulder direction); kicks use the preferred foot.
## reach: for a kick, how far the ball is (the body lunges toward a far ball).
func animate(action: String, side: float = 1.0, reach: float = 0.0, lead: float = 0.0, clip: String = "", way: Vector3 = Vector3.ZERO) -> void:
	if _animator.play(action, side, reach, lead, way) and not clip.is_empty():
		_animator.use_clip(clip)


## A kick's movement ("pass", "kick", "chip"...) with the preferred foot, which meets the ball in
## `lead` seconds, and goes along `way`. When it has already started (BallHandling), it goes on.
## `asked`: a ground pass as it will leave (SidePass.asked): it may be one of the user's own.
func animate_kick(action: String, reach: float, lead: float = 0.0, way: Vector3 = Vector3.ZERO, asked: Dictionary = {}) -> void:
	if lead <= 0.0 and _animator.striking():
		return
	var foot := KickStance.foot(self, action, way)
	var movement := CrossKick.movement(self, action, way)
	_animator.meets = asked.get("meets", Vector3.INF)
	if not asked.is_empty() and (asked.has("meets") or SidePass.plays(self, asked["way"], asked["pace"], lead)) and _animator.model != null:
		# An expert has chosen his foot and his moment already (PassStep).
		var side: float = asked.get("foot", _side_foot(asked["way"]))
		var across: float = asked.get("across", SidePass.across(motion.facing, asked["way"], side))
		if asked.has("meets") or _animator.can_stand(asked["way"], across, side, lead, position, motion.velocity):
			_animator.pace = asked["pace"] if SidePass.steps(self) and not BackHeel.behind(across) else INF
			way = asked["way"]
			foot = side
			movement = SidePass.CLIP
			_animator.across = across
			# How he gets to a ball farther away: SidePassGround, he does not lean to it.
			reach = 0.0
	if action == HardShot.ACTION:
		movement = _hard_shot(foot, lead)
		if team != null:
			team.hard_shots.append(movement)
			if team.hard_shots.size() > 6:
				team.hard_shots.pop_front()
	if lead > 0.0 and (action == HardShot.ACTION or ChipPass.is_one(action)):
		lead = HardShot.on_step(movement, lead)
	if not _animator.play(action, foot, reach, lead, way):
		return
	_animator.use_clip(movement)
	if movement == SidePass.CLIP:
		_animator.started_lead = SidePass.joins(lead)


## The kick just started meets a ball that only comes now (FirstTouch), not the one at his feet.
func plays_first_time() -> void:
	_animator.first_time = true


## The kick just started is the long pass of an expert: a full swing (KickShape).
func swings_long(on: bool) -> void:
	_animator.long_swing = on


## The foot for one of the user's own passes: the leg asked for, or the one that sends it across him.
func _side_foot(way: Vector3) -> float:
	if handling.kick_foot != 0.0:
		return signf(handling.kick_foot)
	return SidePass.foot(motion.facing, way, -1.0 if preferred_foot == "left" else 1.0, _animator.windup_side if _animator.held_way != Vector3.ZERO else 0.0)


## PassStep: the foot he would play that ground pass with, his size beside the skeleton of the movement, and whether he can stand upright
## for it in `lead` seconds, the ball at `meets` from him then.
func pass_foot(way: Vector3) -> float:
	return _side_foot(way)


func pass_size() -> float:
	return _animator.model.recordings.size_for(_animator.model, SidePass.CLIP)


func stands_for(way: Vector3, across: float, foot: float, lead: float, meets: Vector3) -> bool:
	return _animator.can_stand(way, across, foot, lead, position, motion.velocity, meets)


## How fast (m/s, beside his body) the leg that kicks would have to go back to swing for a ball that leaves in `lead` seconds.
func swings_back(foot: float, lead: float) -> float:
	return _animator.swings_back(foot, lead, position, motion.facing)


## How far that foot is from the ball (m, over the ground).
func foot_from_ball(foot: float) -> float:
	return _animator.foot_from_ball(foot, motion.facing)


## Seconds his last step takes before a hard shot (HardShot) or a cross from the wing (WingCross), from the stride he is in.
func last_step(action: String, way: Vector3, usual: float) -> float:
	if _animator.model == null:
		return usual
	var foot := KickStance.foot(self, action, way)
	if action == WingCross.ACTION:
		return _animator.model.stride.wing_step(foot)
	return _animator.model.stride.hard_step(_hard_shot(foot, usual) if action == HardShot.ACTION else action, foot)


## The leg his stride brings sooner for this movement, his `good` one when it does not matter much.
func stride_leg(action: String, good: float) -> float:
	if _animator.model == null:
		return good
	return good if _animator.model.stride.hard_step(action, good) <= _animator.model.stride.hard_step(action, -good) + float(Config.get_value("animation", "chip_good_leg_waits", 0.03)) else -good


## The leg (+1 right, -1 left) that will come forward in his stride `seconds` from now.
func leg_coming(seconds: float) -> float:
	return 1.0 if _animator.model == null else _animator.model.stride.swinging_foot(seconds)


func has_movement(clip: String) -> bool:
	return _animator.model != null and _animator.model.recordings.has_clip(clip)


## The recorded movement he is playing (body.json model_clips).
func movement_shown() -> String:
	return _animator.clip


## A roulette or another trick moves him and the ball: he does not steer.
func in_a_trick() -> bool:
	return roulette.active or trick.active()


## He slides for the ball (either slide), or gets up from it: what he plays now he plays from the ground (SlideTackle.lies) or as he
## rises, not with a movement that starts from his feet (SidePass, ChipPass).
func in_a_slide() -> bool:
	return _animator.action in ["tackle", "tackle_run"]


## Which hard shot he plays now; with too little time for a last step, one that suits a first-time shot.
func _hard_shot(foot: float, lead: float) -> String:
	if _animator.model == null:
		return HardShot.ACTION
	var recent: Array[String] = []
	return _animator.model.stride.hard_shot(foot, lead < float(Config.get_value("animation", "hard_lead_min", 0.2)), recent if team == null else team.hard_shots)


## Where the ball in his hands is: with the hand that throws it, once the throw has begun (as shown), falling in front
## of his foot before he kicks it out, else `at`.
func thrown_ball(at: Vector3) -> Vector3:
	if _animator.action == KeeperHands.DROP_KICK and _animator.lead > 0.0:
		var way := _animator.kick_way if _animator.kick_way != Vector3.ZERO else motion.facing
		return BallInHand.dropped(at, position, way, maxf(0.0, _animator.lead - _animator.action_time))
	if not _animator.throwing() or _animator.model == null:
		return at
	return _in_hand.thrown(at, _animator.action_time, 1.0 / Engine.physics_ticks_per_second)


## Dribble touch with the right (+1) or left (-1) foot: the foot reaches the ball in `lead` seconds.
func animate_touch(side: float, lead: float, turning: bool = false, push: Vector3 = Vector3.ZERO) -> void:
	_animator._touches.play_touch(_animator, side, lead, turning, push)


## The ball is not there yet when the foot of a touch is: it waits for it.
func touch_waits(delta: float) -> void:
	_animator.touch_lead += delta


## The sole of the right (+1) or left (-1) foot comes onto the ball in `lead` seconds and rolls it for `seconds` (BallRound).
func animate_sole(side: float, lead: float, seconds: float) -> void:
	_animator._touches.play_sole(_animator, side, lead, seconds)


## Keeper dive toward a point: rolls to the side where it is.
func animate_dive(toward: Vector3) -> void:
	var right_dir := Vector3(-motion.facing.z, 0.0, motion.facing.x)
	animate("dive", 1.0 if (toward - position).dot(right_dir) >= 0.0 else -1.0)


## That movement ends here, if it is the one he plays: he goes on from the pose he is in.
func drop_action(action: String) -> void:
	if _animator.playing(action):
		_animator.end_action()


func is_diving() -> bool:
	return _animator.playing("dive")


## Gives this player an identity and the stats for his role.
func apply_profile(new_profile: PlayerProfile, new_role: String, shirt_number: int) -> void:
	profile = new_profile
	number = shirt_number
	display_name = profile.short_name
	strength = profile.attr("strength")
	balance = profile.attr("balance")
	preferred_foot = profile.preferred_foot
	weak_foot = profile.weak_foot
	height = profile.height_cm / 100.0
	_scale_body()
	_apply_look()
	set_role(new_role)


## Somebody else takes his place during the match (MatchBench): same spot, same job, same ball.
## `human`: the newcomer's body.
func become(new_profile: PlayerProfile, shirt_number: int, human: String) -> void:
	stun_timer = 0.0
	slide_time = 0.0
	tackle_pending = false
	slide_wins = null
	down_time = 0.0
	roulette.cancel()
	trick.cancel()
	footing.reset()
	var worn := _animator.model
	_animator.model = null
	if worn != null:
		worn.take_off()
	apply_profile(new_profile, role, shirt_number)
	if worn != null and not use_model_body(human):
		$Body/Pose.visible = true
	_animator.reset()


## Changes the role (formation slot) and recomputes the stat sheet for it.
func set_role(new_role: String) -> void:
	role = new_role
	if profile != null:
		sheet = StatEffects.build_sheet(profile, role)
		motion.apply_sheet(sheet)


## A gameplay number from the stat sheet, or `fallback` for players without a profile.
func stat(effect: String, fallback: float) -> float:
	return float(sheet.get(effect, fallback))


## Dresses the player: shirt in the kit color, shorts, socks, number; keepers wear gloves.
## style: TeamData.kit_style() (without it: shorts and socks from the kit color).
func set_kit(kit_color: Color, style: Dictionary = {}) -> void:
	_rig.set_kit(kit_color, is_keeper)
	if _animator.model == null:
		return
	if _animator.model.dress == null:
		_animator.model.set_kit(kit_color)
		return
	var kit := style if not style.is_empty() else {"shirt": kit_color, "trim": Color.WHITE,
		"shorts": kit_color.darkened(0.45), "socks": kit_color}
	_animator.model.dress.set_kit(kit, number, is_keeper)


## The body he wears: a man made by the user for the home team, else one for his skin tone.
func model_scene() -> String:
	if profile == null:
		return ""
	var own := ""
	if team != null and team.index == 0:
		# In My Crew a player keeps his man in every formation. Another crew gives them by role,
		# each man once, and the others wear its kit.
		if team.data != null and team.data.id == SaveGame.MY_CREW_ID:
			own = BodyDress.crew_man(profile.id)
		else:
			own = BodyDress.home_man(role)
			var same := team.players.filter(func(p: Player) -> bool: return BodyDress.home_man(p.role) == own)
			if not same.is_empty() and same[0] != self:
				own = ""
	return own if not own.is_empty() else BodyDress.body_scene(profile.id, _skin())


## Wears a skinned 3D human (ModelBody) instead of the coded body. False if it cannot load.
## `human`: the scene of the body, or his own (model_scene).
func use_model_body(human: String = "") -> bool:
	var model := ModelBody.new()
	if human.is_empty():
		human = model_scene()
	if not model.build(_body, float(Config.get_value("body", "reference_height", 1.75)), human, _first_step()):
		return false
	$Body/Pose.visible = false
	_animator.model = model
	if profile != null:
		_apply_look()
	return true


## Where in his stride he begins: another place for each man on the pitch (they do not run in step), the same one each time
## the same match is played.
func _first_step() -> float:
	var side := team.index * team.players.size() if team != null else 0
	return fposmod((side + slot_index) * float(Config.get_value("body", "first_step_apart", 0.37)), 1.0)


func reset_to(ground_position: Vector3, facing: Vector3) -> void:
	position = Vector3(ground_position.x, 0.0, ground_position.z)
	motion.reset(facing)
	_glide.begin(position, _yaw())
	intent = PlayerIntent.new()
	stun_timer = 0.0
	ghost_timer = 0.0
	ball_in_hands = false
	hands_time = 0.0
	place_time = -1.0
	placed_left = 0.0
	handling.reset()
	roulette.cancel()
	trick.cancel()
	ai.reset()
	reception.reset()
	footing.reset()
	slide_time = 0.0
	tackle_pending = false
	slide_wins = null
	down_time = 0.0
	_get_up.stop()
	led = false
	held = false
	gesture = ""
	_watching = false
	_animator.reset()
	_update_visual()


## Moves the player with its current intent. dribbling: this player has the ball.
func move(delta: float, court: CourtData, dribbling: bool) -> void:
	_glide.begin(position, _yaw())
	stun_timer = maxf(0.0, stun_timer - delta)
	ghost_timer = maxf(0.0, ghost_timer - delta)
	injury_left = maxf(0.0, injury_left - delta)
	_contact_left = maxf(0.0, _contact_left - delta)
	if down_time > 0.0:
		# He falls on along his way, then stays there.
		down_time = maxf(0.0, down_time - delta)
		_fall_way *= exp(-float(Config.get_value("player", "fall_slowing", 3.5)) * delta)
		motion.velocity = _fall_way
		position += motion.velocity * delta + _get_up.step(delta)
		clamp_to_court(court)
		_update_visual()
		return
	if led:
		motion.turn_rate = 0.0
		if _led_way != Vector3.ZERO:
			# He leans into his curve, not into a movement he makes with others.
			motion.turn_rate = 0.0 if held else motion.facing.signed_angle_to(_led_way, Vector3.UP) / maxf(0.001, delta)
			motion.facing = _led_way
		position += motion.velocity * delta
		clamp_to_court(court)
		_update_visual()
		return
	if slide_time > 0.0:
		# Sliding: he goes on along his way, slowing down, and cannot steer.
		slide_time = maxf(0.0, slide_time - delta)
		if slide_took >= 0.0:
			slide_took += delta
		motion.velocity = _slide_dir * _slide_speed * (slide_time / _slide_total)
		position += motion.velocity * delta
		clamp_to_court(court)
		_update_visual()
		return
	if trick.may_end() and trick.asked_out(intent, handling.has_queued_kick()):
		trick.cancel()
		_animator.end_action()
	if (in_a_trick() or trick.runs_on) and stun_timer <= 0.0:
		if roulette.active:
			roulette.step(self, delta)
		else:
			trick.step(self, delta)
		position += motion.velocity * delta
		clamp_to_court(court)
		_update_visual()
		return
	var dir := intent.move
	if dir.length() > 0.1:
		_get_up.stop()
	position += _get_up.step(delta)
	var sprint := intent.sprint
	var walk := intent.walk
	var knock_on := intent.knock_on and dribbling
	if injury_left > 0.0:
		dir *= float(Config.get_value("player", "injury_move_factor", 0.85))
		knock_on = false
	if stun_timer > 0.0:
		dir *= _stun_move_factor
		sprint = false
		walk = false
		knock_on = false
	if handling.steps_in(self) and not is_keeper and not RunOn.running(self):
		dir *= float(Config.get_value("player", "kick_swing_slow", 1.0))
		sprint = false
		knock_on = false
	sprinting = (sprint or knock_on) and dir.length() > 0.2
	Stamina.update(self, delta, sprinting, walk or dir.length() < 0.2)
	# On the ground after a dive, he does not turn.
	var face := motion.facing if is_diving() else intent.face
	if _animator.releasing():
		# He stands and looks where he throws it, not at the ball behind his shoulder.
		dir = Vector3.ZERO
		face = _animator.kick_way
	motion.duel_mult = footing.speed_mult()
	motion.turn_factor *= roulette.turn_share(delta)
	motion.in_a_slide = in_a_slide()
	motion.soft_braking = RunOn.braking(self, dribbling)
	motion.calm_to = RunOn.calm_pace(self) if dribbling and intent.calm else 0.0
	motion.at_once = handling.has_queued_kick() or handling.is_charging or not handling.held_kick.kind.is_empty()
	motion.keeps = is_keeper
	motion.spot.good_side = 1.0 if preferred_foot == "left" else -1.0
	motion.step(delta, dir, sprint, dribbling, walk, knock_on, face)
	position += motion.velocity * delta
	if ball_in_hands:
		KeeperHands.clamp_to_area(self, court)
	clamp_to_court(court)
	_update_visual()


## Starts a slide (tackle): `seconds` long, from `speed` m/s down to a stop, the way he runs or faces.
func start_slide(seconds: float, speed: float) -> void:
	var way := Vector3(motion.velocity.x, 0.0, motion.velocity.z)
	_slide_dir = way.normalized() if way.length() > 0.5 else motion.facing
	_slide_total = maxf(0.05, seconds)
	slide_time = _slide_total
	_slide_speed = speed
	slide_judged = false
	slide_wins = null
	slide_took = -1.0


## GoalCelebration moves him: `velocity` until the next call (reset_to ends it). `way`: he turns to face it (ZERO: he does not turn).
func lead(velocity: Vector3, way: Vector3 = Vector3.ZERO) -> void:
	led = true
	motion.velocity = velocity
	_led_way = way


## He is his own again after lead(), and the movement he was playing ends: he goes on from the pose he is in.
func release() -> void:
	led = false
	held = false
	_animator.end_action()


## He faces `way` (flat) from now on, at once: for a movement that has turned his body by itself.
func face_now(way: Vector3) -> void:
	motion.facing = way
	_update_visual()
	_glide.begin(position, _yaw())


## The 3D body he wears, or null (GoalTape).
func body_shown() -> ModelBody:
	return _animator.model


## His body was worked out for this picture (_out_of_sight).
func look_is_new() -> bool:
	return _looks_skipped == 0


## Where he is drawn (x, z), and how his 3D body is turned (y, radians).
func drawn_at() -> Vector3:
	return Vector3(position.x + _body.position.x, _body.rotation.y + _animator.model.turned(), position.z + _body.position.z)


## GoalReplay shows him `at` a place he was in (flat), his 3D body turned by `yaw`. The kick-off puts him back in the game (reset_to).
func show_again(at: Vector3, yaw: float) -> void:
	position = at
	_glide.begin(at, yaw)
	_show_at(Vector3.ZERO, yaw)
	_animator.model.turn(0.0)


## Where his shoulder is (world), on the side of `from`: for a hand that comes on it.
func shoulder_toward(from: Vector3) -> Vector3:
	if _animator.model == null:
		return position + Vector3.UP * height * 0.8
	return _animator.model.places.shoulder_toward(_animator.model, from)


## Where his skin is at this height (m, for a man of 1.75), on the side of `from` (world): for the hand of an opponent who leans on him.
func body_toward(from: Vector3, high: float, deep: float) -> Vector3:
	var place := shown_position(Engine.get_physics_interpolation_fraction())
	if _animator.model == null:
		return place + Vector3.UP * high + Steering.flat(from - place).limit_length(deep)
	return _animator.model.places.body_toward(_animator.model, from, high, deep, place)


## He looks at this point (world) instead of the ball, until reset_to.
func watch(point: Vector3) -> void:
	_watched = point
	_watching = true


## He looks where he likes again.
func look_free() -> void:
	_watching = false


## Before the kick-off (WarmUp): a movement on the spot, `since` seconds after it began.
func warm_up(action: String, side: float, since: float) -> void:
	animate(action, side)
	_animator.action_time = since


## It ends now: he goes on from the pose he is in.
func end_warm_up() -> void:
	if WarmUp.is_one(_animator.action):
		_animator.end_action()
	look_free()


## Brought down (Fouls): `forward` on his hands and chest, else on his back; he stays on the ground
## `longer` seconds more when he is hurt.
func fall(forward: bool, side: float, longer: float) -> void:
	_go_down("fall" if forward else "fall_back", side, longer)


## Off his feet in a fair duel (BodyDuel): he goes down the way he runs and is soon up again.
func stumble_down() -> void:
	_go_down("fall_light", 1.0, 0.0)


func _go_down(movement: String, side: float, longer: float) -> void:
	slide_time = 0.0
	tackle_pending = false
	slide_wins = null
	roulette.cancel()
	trick.cancel()
	handling.reset()
	var clip := GetUp.clip(self, movement, longer > 0.0)
	_get_up.stop()
	if not clip.is_empty():
		if movement == "fall_light":
			side = GetUp.side(self)
		face_now(_get_up.begin(clip, motion.facing, side, _animator.model.recordings.size_for(_animator.model, clip) * _body.scale.y))
	animate(movement, side, 0.0, 0.0, clip)
	_animator.hold_left = longer
	# He can walk again a moment before the movement ends.
	down_time = _animator.action_duration + longer - 0.3
	_fall_way = Steering.flat(motion.velocity).limit_length(float(Config.get_value("player", "fall_max_speed", 4.0)))


## An opponent's body is against his, on the side of `way` (PlayerCollisions).
func touch_body(way: Vector3, who: Player = null) -> void:
	if who != null or _contact_left <= 0.0:
		_contact_with = who
	_contact_left = float(Config.get_value("player", "contact_arm_seconds", 0.35))
	_contact_way = way


func is_down() -> bool:
	return down_time > 0.0


func set_selected(on: bool) -> void:
	selected = on
	_ring.visible = on


## His body as it is in this picture, for the ball (look only); null without a skinned body.
func shape() -> BodyShape:
	return _animator.model.shape if _animator.model != null else null


func flat_distance_to(pos: Vector3) -> float:
	return Vector2(pos.x - position.x, pos.z - position.z).length()


func clamp_to_court(court: CourtData) -> void:
	var max_x := court.half_length - radius
	var max_z := court.half_width - radius
	if absf(position.x) > max_x:
		position.x = signf(position.x) * max_x
		motion.velocity.x = 0.0
	if absf(position.z) > max_z:
		position.z = signf(position.z) * max_z
		motion.velocity.z = 0.0
	position.y = 0.0


## The body is built for reference_height (data/config/body.json) and scaled to the player's height.
func _scale_body() -> void:
	_body.scale = Vector3.ONE * height / float(Config.get_value("body", "reference_height", 1.75))


func _skin() -> Color:
	return profile.look_color("skin", Color.html(str(Config.get_value("body", "default_skin", "#c68a5e"))))


func _apply_look() -> void:
	var hair := profile.look_color("hair", Color.html(str(Config.get_value("body", "default_hair", "#1e1610"))))
	var style := str(profile.look.get("hair_style", "short"))
	var boots := PlayerRig.boot_color_for(profile.id)
	_rig.set_look(_skin(), hair, style, boots)
	if _animator.model != null and _animator.model.dress != null:
		_animator.model.dress.set_look(profile.id, _skin(), hair, style, boots)
		_animator.model.dress.set_build(strength)


func _update_visual() -> void:
	_show_at(Vector3.ZERO, _yaw())


func _yaw() -> float:
	return atan2(motion.facing.x, motion.facing.z)


## Draws him `offset` away from where the game has him, turned by `yaw`.
func _show_at(offset: Vector3, yaw: float) -> void:
	for part: Node3D in [_body, _ring, _shadow]:
		part.position = Vector3(offset.x, part.position.y, offset.z)
	_body.rotation.y = yaw
