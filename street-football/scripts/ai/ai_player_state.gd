class_name AiPlayerState
extends RefCounted
## What one AI-driven player remembers between frames.

enum Action { NONE, DRIBBLE, SHOOT }
## Job of a player without the ball while his side has it (AttackRoles, AttackShape).
enum AttackRole { NONE, SUPPORT, FORWARD, COVER, WIDE }

var action: Action = Action.NONE
## Time until the next decision (reaction time comes from the difficulty).
var think_timer: float = 0.0
## Direction chosen at the last decision (dribble or shot aim).
var aim: Vector3 = Vector3.RIGHT
## Seconds the shoot button is still held for the current shot, and its type (ShotTypes).
var charge_left: float = 0.0
var shot_type: String = ""
## Opponent this player marks when defending, or null.
var mark: Player = null
var tackle_timer: float = 0.0
## Keeping his distance from the man with the ball (Containment): who, seconds before he goes in, and
## seconds left of going in.
var contain_man: Player = null
var contain_left: float = 0.0
var contain_go: float = 0.0
## He goes in with his body first (HoldOff), not with his foot.
var body_first: bool = false
## It is the moment to go in, and how has been decided (Containment).
var going_in: bool = false
## With the ball: he walks with it now, for how long he has decided that, and how long he had had it then (CarrierPace).
var pace_walks: bool = true
var pace_left: float = 0.0
var pace_had: float = 0.0
## The person holds MATCH-UP: the man he waits for, and for how long he has stood in front of him (MatchUpAssist).
var match_up_man: Player = null
var match_up_stood: float = 0.0
## Seconds before he sees what just changed (a pass, the ball won): each one at his own moment.
var react_left: float = 0.0
var attack_role: AttackRole = AttackRole.NONE
## Team sheet (TeamSheet): the wall of a WIDE player (+1 / -1 in z), and the seconds left of the
## striker's run to the corner (faux attaquant) and its wall.
var wide_side: float = 1.0
var corner_left: float = 0.0
var corner_side: float = 1.0
## Run in behind the last defender: seconds left, seconds before the next one may start, and
## the lane (z) of the run.
var run_left: float = 0.0
var run_cooldown: float = 0.0
var run_z: float = 0.0
## Give-and-go after his pass: seconds left of the run forward, and where he runs.
var go_left: float = 0.0
## Run to offer a pass (OfferRun): seconds left, where to, whether he is there, and the rest before the next.
var offer_left: float = 0.0
var offer_spot: Vector3 = Vector3.ZERO
var offer_there: bool = false
var offer_rest: float = 0.0
## Seconds left of the calm moment after his own pass (AfterPass): no sprint. While the ball travels he watches it.
var after_pass: float = 0.0
var watch: PassWatch = PassWatch.new()
var go_target: Vector3 = Vector3.ZERO
## Keeper: time holding the ball, and the last shot already rolled for a save.
var hold_timer: float = 0.0
var last_save_kick: int = -1
## Kick count of the last shot he dived for (look only).
var last_dive_kick: int = -1

## Steadiness (SteadyRun): the spot he goes to and whether he is there, whether he sprints and since
## when (s), and the direction he runs in (ZERO: none yet).
var spot: Vector3 = Vector3.ZERO
var has_spot: bool = false
var arrived: bool = false
var sprinting: bool = false
var sprint_clock: float = 0.0
var heading: Vector3 = Vector3.ZERO


func reset() -> void:
	has_spot = false
	arrived = false
	sprinting = false
	sprint_clock = 0.0
	heading = Vector3.ZERO
	after_pass = 0.0
	watch.stop()
	action = Action.NONE
	think_timer = 0.0
	charge_left = 0.0
	shot_type = ""
	mark = null
	tackle_timer = 0.0
	contain_man = null
	contain_go = 0.0
	pace_left = 0.0
	pace_had = 0.0
	match_up_man = null
	match_up_stood = 0.0
	react_left = 0.0
	attack_role = AttackRole.NONE
	run_left = 0.0
	run_cooldown = 0.0
	go_left = 0.0
	offer_left = 0.0
	offer_there = false
	offer_rest = 0.0
	hold_timer = 0.0
