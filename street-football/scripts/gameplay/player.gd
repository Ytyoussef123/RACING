class_name Player
extends PlayerState
## A player on the court: movement (PlayerMotion), look, identity (PlayerProfile + stat sheet),
## stamina, and links to its team, ball handling and AI memory. All that is known about him: PlayerState.
## Controllers write `intent`; the match calls move() then handling.

@onready var _body: Node3D = $Body
@onready var _ring: SelectionRing = $SelectionRing
@onready var _shadow: Node3D = $Shadow

## Its parts: the movements he is asked for, his body as it is drawn, who he is and what he wears, his falls and slides.
var acts: PlayerActs = PlayerActs.new(self)
var look: PlayerLook = PlayerLook.new(self)
var wears: PlayerBody = PlayerBody.new(self)
var falls: PlayerFalls = PlayerFalls.new(self)
var steps: PlayerSteps = PlayerSteps.new(self)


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
	wears._scale_body()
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
	if look._out_of_sight() and _looks_skipped + 1 < int(Config.get_value("performance", "out_of_sight_every", 3)):
		_looks_skipped += 1
		return
	if not BodyCrew.takes(self, part, ball_in_hands or look._held_ball or look._in_hand.active() or _animator.new_body()):
		look_now(part)


## His body for the time that has passed since it was last worked out (BodyCrew: on any core).
func look_now(part: float) -> void:
	look.update_look(_look_due, part)
	_look_due = 0.0
	_looks_skipped = 0


## Where he is drawn, `part` (0..1) of the way through the game's last step.
func shown_position(part: float) -> Vector3:
	return _glide.place(position, part)


## His body for `delta` seconds (PlayerLook); tests that step the match by hand call it themselves.
func update_look(delta: float, part: float = 1.0) -> void:
	look.update_look(delta, part)


## He wears a 3D man, `human` or his own (PlayerBody). False if it cannot load.
func use_model_body(human: String = "") -> bool:
	return wears.use_model_body(human)


func _rig_shown(on: bool) -> void:
	$Body/Pose.visible = on


## Plays a short animation: "kick", "tackle", "shoulder", "dive", "skill", "celebrate".
## side: +1 right / -1 left (dive and shoulder direction); kicks use the preferred foot.
## reach: for a kick, how far the ball is (the body lunges toward a far ball).
func animate(action: String, side: float = 1.0, reach: float = 0.0, lead: float = 0.0, clip: String = "", way: Vector3 = Vector3.ZERO) -> void:
	if _animator.play(action, side, reach, lead, way) and not clip.is_empty():
		_animator.use_clip(clip)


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


## Dribble touch with the right (+1) or left (-1) foot: the foot reaches the ball in `lead` seconds.
func animate_touch(side: float, lead: float, turning: bool = false, push: Vector3 = Vector3.ZERO, only: String = "") -> void:
	_animator._touches.play_touch(_animator, side, lead, turning, push, only)


## A small tap with the inside of that foot, there in `lead` seconds.
func animate_tap(foot: float, lead: float, push: Vector3) -> void:
	_animator._touches.play_tap(_animator, foot, lead, push)


## The nearest defender as he goes to play the ball (from him, flat; ZERO: nobody near): the far foot plays it (TouchChoice).
func feels(rival: Vector3) -> void:
	_animator._touches.presses = rival


## The touch on its way will push the ball this way (flat, one long).
func aim_touch(push: Vector3) -> void:
	_animator._touches.aims(_animator, push)


## The ball is not there yet when the foot of a touch is: it waits for it.
func touch_waits(delta: float) -> void:
	_animator.touch_lead += delta


## The sole of the right (+1) or left (-1) foot (0: the free one) comes onto the ball in `lead` seconds and rolls it for `seconds`, `way` (flat);
## `stays`: it rests there until something else begins.
func animate_sole(side: float, lead: float, seconds: float, way: Vector3, stays: bool = false) -> void:
	_animator._touches.play_sole(_animator, side, lead, seconds, way, stays)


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


## Changes the role (formation slot) and recomputes the stat sheet for it.
func set_role(new_role: String) -> void:
	role = new_role
	if profile != null:
		sheet = StatEffects.build_sheet(profile, role)
		motion.apply_sheet(sheet)


## A gameplay number from the stat sheet, or `fallback` for players without a profile.
func stat(effect: String, fallback: float) -> float:
	return float(sheet.get(effect, fallback))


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
	falls._get_up.stop()
	led = false
	held = false
	gesture = ""
	_watching = false
	_animator.reset()
	_update_visual()


## Moves the player with its current intent (PlayerSteps). dribbling: this player has the ball.
func move(delta: float, court: CourtData, dribbling: bool) -> void:
	steps.move(delta, court, dribbling)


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


func _update_visual() -> void:
	_show_at(Vector3.ZERO, _yaw())


func _yaw() -> float:
	return atan2(motion.facing.x, motion.facing.z)


## Draws him `offset` away from where the game has him, turned by `yaw`.
func _show_at(offset: Vector3, yaw: float) -> void:
	for part: Node3D in [_body, _ring, _shadow]:
		part.position = Vector3(offset.x, part.position.y, offset.z)
	_body.rotation.y = yaw
