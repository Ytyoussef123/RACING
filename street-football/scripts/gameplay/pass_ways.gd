class_name PassWays
extends RefCounted
## The passes on the ground that are not played with the inside of the foot: with its outside, to that foot's side, without turning the hips, so
## that nobody reads it; and hard and flat with the laces, for a teammate far away. Who gets it, where it goes and how fast are decided before
## (PassTargeting, ThroughLane); only the one with the outside bends a little, and is aimed so that it arrives all the same.
## The movement begins in KickSwing, the body shows it (PlayerAnimator.plays). Numbers: data/config/passes.json.

## Their movements (body.json model_clips).
const OUTSIDE := "pass_outside"
const DRIVEN := "pass_driven"
const LONG_FAR := "pass_long_far"

## The pass in progress (PlayerAnimator.plays): its movement ("": another one), and the way his body faces meanwhile (ZERO: where the ball goes).
var clip: String = ""
var faces: Vector3 = Vector3.ZERO
## How far his leg turns in so that its outside looks the way the ball goes (radians).
var opens: float = 0.0


## Where this pass is between two that look a little different (0..1, KickShape).
var style: float = 0.5
## How fast the ball leaves (m/s; INF: not known): his leg goes as far through as that needs.
var pace: float = INF


## Nothing of that: another movement.
func none() -> void:
	clip = ""
	faces = Vector3.ZERO
	opens = 0.0
	pace = INF


## `asked`: what `choose` has added to the pass (KickSwing).
func begins(asked: Dictionary) -> void:
	none()
	if not asked.has("clip"):
		return
	clip = asked["clip"]
	if clip == OUTSIDE:
		faces = asked["faces"]
		opens = TouchChoice.opens(TouchChoice.OUTSIDE, out_degrees(faces, asked["way"], asked["foot"]))
	elif clip == DRIVEN:
		# His toes look where the ball goes: turned out as recorded, his heel came into the other leg.
		opens = -deg_to_rad(_d("turns_in"))


## Where his body turns for it and stands for it: where the ball goes (`way`), or on as he goes.
func body(way: Vector3) -> Vector3:
	return way if faces == Vector3.ZERO else faces


## Degrees from `facing` to `way`, + to the outside of the foot `side` (+1 right).
static func out_degrees(facing: Vector3, way: Vector3, side: float) -> float:
	var right := Vector3(-facing.z, 0.0, facing.x)
	return rad_to_deg(atan2(way.dot(right), way.dot(facing))) * side


## The movement for the ground pass `asked` (SidePass.asked), the ball leaves in `lead` seconds: "clip", "foot" (+1 right), "faces" and "bends";
## {}: one of the others.
static func choose(player: Player, asked: Dictionary, ctx: MatchContext, lead: float) -> Dictionary:
	if asked.is_empty() or asked.has("heel") or player.ball_in_hands or player.is_keeper or player.in_a_slide() or ExpertPass.expert(player):
		return {}
	var out := _outside(player, asked, ctx, lead)
	return out if not out.is_empty() else _driven(player, asked, lead)


static func _outside(player: Player, asked: Dictionary, ctx: MatchContext, lead: float) -> Dictionary:
	var foot := signf(player.handling.kick_foot) if player.handling.kick_foot != 0.0 else -1.0 if player.preferred_foot == "left" else 1.0
	var facing := player.motion.facing
	var degrees := out_degrees(facing, asked["way"], foot)
	if lead < _o("lead_least") or degrees < _o("from") or degrees > _o("to") or float(asked["pace"]) > _o("pace_most"):
		return {}
	var gap := Steering.flat(ctx.ball.position - player.position)
	if gap.dot(Vector3(-facing.z, 0.0, facing.x)) * foot < _o("side_least"):
		return {}
	var rival := TouchAim.rival(player, ctx)
	var pressed := rival != Vector3.ZERO and rival.length() < _o("rival_near")
	if pressed and rival.length() < _p("from") and rival.normalized().dot(Vector3(-facing.z, 0.0, facing.x)) * foot > _p("side"):
		return {}
	if not pressed and Steering.flat(player.motion.velocity).length() < _o("runs_from") and ctx.possession.kick_count % int(_o("one_in")) != 0:
		return {}
	return {"clip": OUTSIDE, "foot": foot, "faces": facing, "bends": -foot * _o("bends")}


static func _driven(player: Player, asked: Dictionary, lead: float) -> Dictionary:
	if lead < _d("lead_least") or float(asked["pace"]) < _d("pace_from") or absf(out_degrees(player.motion.facing, asked["way"], 1.0)) > _d("degrees"):
		return {}
	return {"clip": DRIVEN, "foot": KickStance.foot(player, "pass", asked["way"])}


## The opponent who is on him as he plays a pass: where he is (from him, flat); ZERO: nobody near.
static func near_man(player: Player, ctx: MatchContext) -> Vector3:
	var rival := TouchAim.rival(player, ctx)
	return Vector3.ZERO if rival.length() > _p("from") else rival


## The foot for a ball along `way` with a man at `near`: the one away from him when its inside can send it there, else `usual`.
static func far_foot(facing: Vector3, way: Vector3, near: Vector3, usual: float) -> float:
	if near == Vector3.ZERO or way == Vector3.ZERO:
		return usual
	var foot := away_from(facing, near)
	var own := out_degrees(facing, way, foot)
	return foot if own <= _p("own") and own >= -_p("across") else usual


## The leg (+1 right) that is not on the side of a man at `near`.
static func away_from(facing: Vector3, near: Vector3) -> float:
	return -1.0 if near.dot(Vector3(-facing.z, 0.0, facing.x)) >= 0.0 else 1.0


## Where the `count`-th kick of the match by the man with this shirt is between two that look a little different (0..1).
static func style_of(count: int, shirt: int) -> float:
	return fposmod(count * 0.618 + shirt * 0.37, 1.0)


## How far away the ball in the air he is asked for comes down (m; 0: none).
static func lands(player: Player, ctx: MatchContext) -> float:
	var asked := player.handling.asked_pass(player)
	if asked.is_empty() or not bool(asked["lofted"]):
		return 0.0
	return float(Kicks.lofted_plan(player, ctx, asked["aim"], float(asked["power"]), asked["kind"] == "through")["distance"])


## The movement of a ball in the air that would play `movement` and lands `far` m away.
static func lofted(movement: String, far: float, count: int) -> String:
	if not movement in ["pass_long", "cross_run"]:
		return movement
	return LONG_FAR if far >= _v("long_from") or count % maxi(1, int(_v("long_every"))) == 0 else movement


## The ball leaves bending by `bends`: aimed so much to the inside that it comes to the same place. `far`: how far away that is (m).
static func aimed(velocity: Vector3, bends: float, far: float, ball: BallPhysics) -> Vector3:
	var pace := Steering.flat(velocity).length()
	if bends == 0.0 or pace < 1.0 or far < 0.5:
		return velocity
	var seconds := 2.0 * far / (pace + maxf(1.0, ball.speed_after(pace, far)))
	return velocity.rotated(Vector3.UP, -atan2(ball.drifts(bends, seconds), far))


static func _o(key: String) -> float:
	return float((Config.get_value("passes", "outside", {}) as Dictionary)[key])


static func _d(key: String) -> float:
	return float((Config.get_value("passes", "driven", {}) as Dictionary)[key])


static func outside(key: String) -> float:
	return _o(key)


static func driven(key: String) -> float:
	return _d(key)


## Where he stands for that movement: how far behind the ball and how far beside it (m).
static func stands(movement: String) -> Vector2:
	return Vector2(_o("behind"), _o("beside")) if movement == OUTSIDE else Vector2(_d("behind"), _d("beside"))


static func _p(key: String) -> float:
	return float((Config.get_value("passes", "pressed", {}) as Dictionary)[key])


static func pressed(key: String) -> float:
	return _p(key)


static func _v(key: String) -> float:
	return float((Config.get_value("passes", "varies", {}) as Dictionary)[key])


static func varies(key: String) -> float:
	return _v(key)
