class_name Effects
extends Node3D
## One-shot visual effects in the match: dust puffs (tackles, shoulder duels) and goal confetti.
## Small CPU particles, fine on phones with the Compatibility renderer.

static var _disc: GradientTexture2D

## Dust, or water on a wet court.
var dust_color := Color(0.78, 0.74, 0.66, 0.35)


func dust(at: Vector3) -> void:
	_burst(at + Vector3.UP * 0.1, 14, 0.5, dust_color, 1.6, Vector3.UP, 60.0, 0.32, -2.0)


func confetti(at: Vector3, colors: Array[Color]) -> void:
	for c in colors:
		_burst(at + Vector3.UP * 1.0, 36, 1.8, c, 7.0, Vector3.UP, 70.0, 0.07, -6.0)


func _burst(at: Vector3, amount: int, lifetime: float, color: Color, speed: float, direction: Vector3,
		spread_degrees: float, piece_size: float, gravity_y: float) -> void:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.amount = amount
	particles.lifetime = lifetime
	particles.explosiveness = 0.95
	particles.local_coords = false
	# See-through bursts are soft puffs turned to the camera, the others solid pieces.
	var puff := color.a < 1.0
	var mesh: PrimitiveMesh
	if puff:
		mesh = QuadMesh.new()
		mesh.size = Vector2.ONE * piece_size
	else:
		mesh = BoxMesh.new()
		mesh.size = Vector3.ONE * piece_size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if puff:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.albedo_texture = _soft_disc()
	mesh.material = mat
	particles.mesh = mesh
	particles.direction = direction
	particles.spread = spread_degrees
	particles.initial_velocity_min = speed * 0.5
	particles.initial_velocity_max = speed
	particles.gravity = Vector3(0.0, gravity_y, 0.0)
	particles.position = at
	add_child(particles)
	particles.emitting = true
	get_tree().create_timer(lifetime + 0.5).timeout.connect(particles.queue_free)


## White in the middle, clear at the edge.
static func _soft_disc() -> GradientTexture2D:
	if _disc == null:
		_disc = GradientTexture2D.new()
		_disc.gradient = Gradient.new()
		_disc.gradient.colors = PackedColorArray([Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
		_disc.width = 64
		_disc.height = 64
		_disc.fill = GradientTexture2D.FILL_RADIAL
		_disc.fill_from = Vector2(0.5, 0.5)
		_disc.fill_to = Vector2(1.0, 0.5)
	return _disc
