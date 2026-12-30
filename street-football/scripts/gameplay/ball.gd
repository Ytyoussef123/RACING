class_name Ball
extends Node3D
## The match ball node: owns the BallPhysics simulation and shows it (rolling mesh and shadow).

## Small lift so the shadow does not flicker with the ground (visual only).
const SHADOW_LIFT := 0.012

var physics: BallPhysics
## The match it is in: whose bodies it is not drawn into (BallRoom); null: nobody's.
var ctx: MatchContext = null
var _room: BallRoom = BallRoom.new()
var _visual_scale: float = 1.0
## Its place after the last step, and where it was last drawn.
var _placed: Vector3 = Vector3.ZERO
var _drawn: Vector3 = Vector3.ZERO

@onready var _visual: Node3D = $Visual
@onready var _body: Node3D = $Visual/Body
@onready var _shadow: Node3D = $Shadow
@onready var _trail: CPUParticles3D = $Trail


func _ready() -> void:
	# After the players: a ball in a hand is drawn where that hand is now.
	process_priority = 2
	physics = BallPhysics.new()
	# Drawn bigger than its physics size so it reads well on a phone, lifted to touch the ground.
	_visual_scale = float(Config.get_value("animation", "ball_visual_scale", 1.0))
	_body.scale = Vector3.ONE * physics.radius * _visual_scale
	_visual.position.y = physics.radius * (_visual_scale - 1.0)
	physics.glide = StepGlide.new()
	_placed = physics.position
	physics.glide.begin(_placed)
	_show()


func _process(delta: float) -> void:
	_show(Engine.get_physics_interpolation_fraction(), delta)


## One fixed physics step: movement, then walls / posts / nets. Returns OUT on open courts.
func simulate(delta: float, court: CourtData) -> CourtBounds.Event:
	physics.glide.begin(_placed)
	physics.last_hit = ""
	physics.last_hit_speed = 0.0
	physics.step(delta)
	var event := CourtBounds.resolve(physics, court)
	_placed = physics.position
	return event


## Draws it `part` (0..1) of the way through the last step, rolled by the way it went since, out of the players' bodies.
func _show(part: float = 1.0, delta: float = 0.0) -> void:
	position = physics.shown(part)
	if ctx == null or delta <= 0.0 or physics.controlled and physics.in_hand != Vector3.INF or ctx.possession.holder != null and ctx.possession.holder.ball_in_hands:
		_room.reset()
	else:
		var lift := Vector3.UP * physics.radius * (_visual_scale - 1.0)
		position += _room.step(delta, ctx, position + lift, physics.radius * _visual_scale, position.y < physics.radius + 0.03)
	var travelled := Vector3(position.x - _drawn.x, 0.0, position.z - _drawn.z)
	var dist := travelled.length()
	_drawn = position
	if dist > 0.0001 and dist < StepGlide.JUMP:
		var axis := Vector3.UP.cross(travelled / dist)
		# Rolls without slipping at the size it is drawn.
		_visual.rotate(axis, dist / (physics.radius * _visual_scale))
		_visual.basis = _visual.basis.orthonormalized()
	_finish(physics.horizontal_speed())


## How it is turned (GoalTape).
func turned() -> Quaternion:
	return _visual.quaternion


## GoalReplay shows it again where it was.
func show_again(at: Vector3, turn: Quaternion, speed: float) -> void:
	position = at
	_visual.quaternion = turn
	_finish(speed)


## Its trail and its shadow, where it is drawn now.
func _finish(speed: float) -> void:
	_trail.emitting = speed > float(Config.get_value("animation", "ball_trail_min_speed", 14.0))
	var height := position.y - physics.radius
	_shadow.position = Vector3(0.0, -position.y + SHADOW_LIFT, 0.0)
	var shadow_size := physics.radius * _visual_scale * lerpf(1.3, 0.6, clampf(height / 3.0, 0.0, 1.0))
	_shadow.scale = Vector3(shadow_size, 1.0, shadow_size)
