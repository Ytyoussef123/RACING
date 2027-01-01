class_name PlayerState
extends Node3D
## All that is known about a player at this moment: who he is, what he does, what happened to him (Player).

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
## The slide has already taken a man, or won the ball: it is not judged again (Fouls).
var slide_judged: bool = false
## On the ground after a foul: seconds until he can move again. Then the time he still limps.
var down_time: float = 0.0
var injury_left: float = 0.0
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


var _stun_move_factor: float
## Jointed body (look only): joints and meshes built under Body/Pose.
var _rig: PlayerRig
var _animator: PlayerAnimator
var _glide: StepGlide = StepGlide.new()
## Seconds his look has to catch up, and the pictures it let pass (_out_of_sight).
var _look_due: float = 0.0
var _looks_skipped: int = 0
