class_name CourtBuilder
extends Node3D
## Builds the court's look from CourtData: ground, lines, goals, walls and fence for cage courts, and
## the scenery around it (CourtScenery). Pure visuals: collisions are in CourtBounds.
## Everything is batched by material (CourtBatch), cheap on phones.

## Visual thickness of the side boards and fence posts (meters).
const BOARD_THICKNESS := 0.22
const FENCE_POST_SPACING := 3.0
const LINE_HEIGHT := 0.006
const CAP_HEIGHT := 0.07

var _court: CourtData
var _batch: CourtBatch


func build(court: CourtData) -> void:
	_court = court
	for child in get_children():
		child.queue_free()
	_batch = CourtBatch.new()
	_batch.court_size = Vector2(court.length, court.width)
	_build_ground()
	_build_lines()
	for side: float in [-1.0, 1.0]:
		_build_goal(side)
	if court.walls:
		_build_walls()
	CourtScenery.build(court, _batch)
	_batch.commit(self)


func _build_ground() -> void:
	var repeat := CourtMaterials.meters("ground_meters", 7.0)
	var around := CourtMaterials.ground(_court.color("surround", Color(0.23, 0.24, 0.26)))
	# Beyond the apron there is nothing to see on courts without scenery.
	var apron := _court.number("apron", 6.0) if _court.text("scenery", "").is_empty() else 40.0
	_batch.box(Vector3(_court.length + apron * 2.0, 0.1, _court.width + apron * 2.0), Vector3(0.0, -0.07, 0.0), around, false, repeat * 1.3)
	var ground_color := _court.color("ground", Color(0.36, 0.38, 0.4))
	var pitch := CourtMaterials.ground(ground_color)
	if _is_worn():
		# The wear image darkens everything by "wear_neutral": the color makes up for it.
		var neutral := CourtMaterials.number("wear_neutral", 0.84)
		var lifted := Color(minf(1.0, ground_color.r / neutral), minf(1.0, ground_color.g / neutral), minf(1.0, ground_color.b / neutral))
		pitch = CourtMaterials.worn(CourtMaterials.ground(lifted), "court_wear.png")
	_batch.box(Vector3(_court.length, 0.1, _court.width), Vector3(0.0, -0.05, 0.0), pitch, false, repeat)


## Hard courts whose file says "worn".
func _is_worn() -> bool:
	return _court.number("worn", 0.0) > 0.0


func _build_lines() -> void:
	var lw := _court.number("line_width", 0.1)
	var paint := CourtMaterials.solid(_court.color("lines", Color.WHITE), "ground.png", "", 0.8)
	if _is_worn():
		CourtMaterials.worn(paint, "paint_wear.png")
	var hl := _court.half_length
	var hw := _court.half_width
	# Goal areas, painted when the court gives them a color.
	var depth := _court.number("goal_area_depth", 3.0)
	var area_w := _court.number("goal_area_width", 7.0)
	var area_color := _court.color("area", Color.TRANSPARENT)
	var area := CourtMaterials.ground(area_color)
	if _is_worn():
		CourtMaterials.worn(area, "court_wear.png")
	for side: float in [-1.0, 1.0]:
		if area_color.a > 0.0:
			_line(Vector2(depth, area_w), Vector2(side * (hl - depth * 0.5), 0.0), area, 0.5, CourtMaterials.meters("ground_meters", 7.0))
		_line(Vector2(lw, area_w), Vector2(side * (hl - depth), 0.0), paint)
		for z_sign: float in [-1.0, 1.0]:
			_line(Vector2(depth, lw), Vector2(side * (hl - depth * 0.5), z_sign * area_w * 0.5), paint)
		_line(Vector2(lw, _court.width), Vector2(side * (hl - lw * 0.5), 0.0), paint)
		_line(Vector2(_court.length, lw), Vector2(0.0, side * (hw - lw * 0.5)), paint)
	_line(Vector2(lw, _court.width), Vector2.ZERO, paint)
	_batch.ring(_court.number("center_circle_radius", 2.5), lw, LINE_HEIGHT, paint)
	_batch.disc(lw * 1.5, LINE_HEIGHT, paint)


## Paint on the ground: `size` along x and z, centered at (x, z).
func _line(size: Vector2, at: Vector2, mat: Material, height_factor: float = 1.0, repeat: Vector2 = Vector2.ONE * 3.0) -> void:
	var h := LINE_HEIGHT * height_factor
	_batch.box(Vector3(size.x, h, size.y), Vector3(at.x, h * 0.5, at.y), mat, false, repeat)


func _build_goal(side: float) -> void:
	var frame := CourtMaterials.solid(_court.color("goal", Color.WHITE), "", "", 0.35)
	var net := CourtMaterials.mesh_wire(Color.WHITE, "net.png")
	var knots := CourtMaterials.meters("net_meters", 0.24)
	var hl := _court.half_length
	var hgw := _court.half_goal_width
	var gh := _court.goal_height
	var depth := _court.goal_depth
	var post := _court.post_radius * 2.0
	var back_x := side * (hl + depth)
	var mid_x := side * (hl + depth * 0.5)
	for z_sign: float in [-1.0, 1.0]:
		_batch.box(Vector3(post, gh, post), Vector3(side * hl, gh * 0.5, z_sign * hgw), frame)
		_batch.box(Vector3(0.05, gh, 0.05), Vector3(back_x, gh * 0.5, z_sign * hgw), frame)
		_batch.box(Vector3(depth, 0.05, 0.05), Vector3(mid_x, gh, z_sign * hgw), frame)
		_batch.box(Vector3(depth, gh, 0.004), Vector3(mid_x, gh * 0.5, z_sign * hgw), net, false, knots)
	_batch.box(Vector3(post, post, _court.goal_width + post), Vector3(side * hl, gh, 0.0), frame)
	_batch.box(Vector3(0.05, 0.05, _court.goal_width), Vector3(back_x, gh, 0.0), frame)
	_batch.box(Vector3(0.004, gh, _court.goal_width), Vector3(back_x, gh * 0.5, 0.0), net, false, knots)
	_batch.box(Vector3(depth, 0.004, _court.goal_width), Vector3(mid_x, gh, 0.0), net, false, knots)


func _build_walls() -> void:
	var brick := _court.text("wall_texture", "") == "brick"
	var color := _court.color("walls", Color(0.17, 0.18, 0.2))
	var wall := CourtMaterials.solid(color, "brick.png", "brick_normal.png") if brick else CourtMaterials.solid(color, "ground.png")
	var repeat := CourtMaterials.meters("brick_meters", 1.7)
	var cap := CourtMaterials.solid(_court.color("accent", Color(1.0, 0.36, 0.1)), "ground.png")
	var h := _court.number("wall_height", 0.7)
	var t := BOARD_THICKNESS
	var hl := _court.half_length
	var hw := _court.half_width
	# Long side boards (near and far), then the end boards, split around the goal mouth.
	for z_sign: float in [-1.0, 1.0]:
		_board(Vector2(_court.length + t * 2.0, t), Vector2(0.0, z_sign * (hw + t * 0.5)), h, wall, cap, repeat)
	var seg_len := hw + t - _court.half_goal_width - _court.post_radius
	for side: float in [-1.0, 1.0]:
		for z_sign: float in [-1.0, 1.0]:
			_board(Vector2(t, seg_len), Vector2(side * (hl + t * 0.5), z_sign * (hw + t - seg_len * 0.5)), h, wall, cap, repeat)
	_build_fence()


## A low wall with a coping on top; `size` and `at` along x and z.
func _board(size: Vector2, at: Vector2, h: float, wall: Material, cap: Material, repeat: Vector2) -> void:
	_batch.box(Vector3(size.x, h, size.y), Vector3(at.x, h * 0.5, at.y), wall, true, repeat)
	_batch.box(Vector3(size.x + 0.06, CAP_HEIGHT, size.y + 0.06), Vector3(at.x, h + CAP_HEIGHT * 0.5, at.y), cap, true, Vector2.ONE * 3.0)


## Tall see-through fence on the far side and the ends (not on the near side: it would hide the play).
func _build_fence() -> void:
	var top := _court.number("fence_height", 3.0)
	if top <= 0.0:
		return
	var steel := CourtMaterials.solid(_court.color("fence", Color(0.12, 0.12, 0.14)), "", "", 0.5)
	var wire := CourtMaterials.mesh_wire(Color.WHITE, "fence.png")
	var knots := CourtMaterials.meters("fence_meters", 0.42)
	var r := CourtMaterials.number("post_radius_fence", 0.045) * 2.0
	var low := _court.number("wall_height", 0.7) + CAP_HEIGHT
	var far_z := -_court.half_width - BOARD_THICKNESS * 0.5
	var count := int(ceil(_court.length / FENCE_POST_SPACING))
	for i in range(count + 1):
		_batch.box(Vector3(r, top, r), Vector3(-_court.half_length + _court.length * float(i) / count, top * 0.5, far_z), steel)
	_batch.box(Vector3(_court.length, r, r), Vector3(0.0, top, far_z), steel)
	_batch.box(Vector3(_court.length, top - low, 0.004), Vector3(0.0, (top + low) * 0.5, far_z), wire, false, knots)
	# The ends: above the boards and over the goals.
	var goal_top := _court.goal_height + 0.1
	for side: float in [-1.0, 1.0]:
		var x := side * (_court.half_length + BOARD_THICKNESS * 0.5)
		var wing := _court.half_width - _court.half_goal_width
		for z_sign: float in [-1.0, 1.0]:
			_batch.box(Vector3(0.004, top - low, wing), Vector3(x, (top + low) * 0.5, z_sign * (_court.half_goal_width + wing * 0.5)), wire, false, knots)
			for k in range(4):
				_batch.box(Vector3(r, top, r), Vector3(x, top * 0.5, z_sign * (_court.half_goal_width + 0.12 + (wing - 0.12) * k / 3.0)), steel)
		_batch.box(Vector3(0.004, top - goal_top, _court.goal_width), Vector3(x, (top + goal_top) * 0.5, 0.0), wire, false, knots)
		_batch.box(Vector3(r, r, _court.width), Vector3(x, top, 0.0), steel)
