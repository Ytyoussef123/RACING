class_name PassLine
extends MeshInstance3D
## While PASS or THROUGH is held: dashes on the ground from the ball to the place the pass will go
## (PassPreview), and a circle under the teammate who will get it. An arrow head ends a pass on the
## ground; a dot marks where a ball in the air comes down. Once the ball has left, the last line
## fades out. While SHOOT is held: one plain green line to the point of the goal he aims at.
## Look only. Numbers: data/config/ui.json (pass_line, colors aim_line, aim_shot and aim_edge).

var _marks: ImmediateMesh = ImmediateMesh.new()
var _plan: Dictionary = {}
## A pass is asked now; false: the last plan is fading out.
var _asked: bool = false
## The game's step of the last look, and the seconds since the plan was made.
var _step: int = -1
var _age: float = 0.0
## What is drawn: it glides to the plan, so that a change of teammate sweeps instead of jumping.
var _from: Vector3 = Vector3.ZERO
var _end: Vector3 = Vector3.ZERO
var _alpha: float = 0.0
var _fresh: bool = true
var _flow: float = 0.0


func _ready() -> void:
	mesh = _marks
	material_override = GroundMarks.material()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	position.y = _n("height", 0.02)
	visible = false


## Every picture. `player`: the person's player, or null when no kick can be asked (play is stopped).
func follow(player: Player, ctx: MatchContext, delta: float, part: float) -> void:
	_age += delta
	# The plan only changes with the game's steps; the pictures in between keep it.
	if player == null:
		_asked = false
	elif Engine.get_physics_frames() != _step:
		_step = Engine.get_physics_frames()
		if not (_asked and _age < _n("search_seconds", 0.1) and PassPreview.searching(player, ctx)):
			var now := PassPreview.plan(player, ctx)
			_asked = not now.is_empty()
			if _asked:
				# From a pass to a shot the line starts anew, it does not sweep across the court.
				_fresh = _plan.is_empty() or bool(_plan["shot"]) != bool(now["shot"])
				_plan = now
				_age = 0.0
	if _asked:
		_from = Steering.flat(ctx.ball.shown(part))
		_end = _plan["end"] if not visible or _fresh else _end.lerp(_plan["end"], 1.0 - exp(-_n("glide_speed", 22.0) * delta))
		_fresh = false
		_alpha = minf(1.0, _alpha + delta / maxf(0.01, _n("show_seconds", 0.06)))
	else:
		_alpha = maxf(0.0, _alpha - delta / maxf(0.01, _n("shot_fade_seconds", 0.5) if _is_shot() else _n("fade_seconds", 0.25)))
	visible = _alpha > 0.0 and not _plan.is_empty()
	if not visible:
		_plan = {}
		return
	_flow = fmod(_flow + delta * _n("flow_speed", 2.5), _n("dash", 0.55) + _gap())
	_render(part)


func _render(part: float) -> void:
	var line := UiTheme.color("aim_shot" if _is_shot() else "aim_line")
	var edge := UiTheme.color("aim_edge")
	line.a *= _alpha
	edge.a *= _alpha
	var border := _n("edge", 0.05)
	var target: Player = _plan["target"]
	var lofted: bool = _plan["lofted"]
	var ring_radius := _n("ring_radius", 0.62)
	_marks.clear_surfaces()
	_marks.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var way := _end - _from
	var length := way.length()
	way = way / length if length > 0.01 else Vector3.RIGHT
	if _is_shot():
		_band(way, _n("start_gap", 0.35), length, line, edge, border)
		_marks.surface_end()
		return
	# A receiver who waits there: the line stops at his circle.
	var stop := length
	if target != null:
		var at := Steering.flat(target.shown_position(part))
		GroundMarks.ring(_marks, at, ring_radius, _n("ring_width", 0.1) + border * 2.0, edge)
		GroundMarks.ring(_marks, at, ring_radius, _n("ring_width", 0.1), line)
		if not lofted and at.distance_to(_end) < ring_radius:
			stop = minf(length, (at - _from).dot(way) - ring_radius - border)
	if lofted:
		var dot := _n("dot_radius", 0.2)
		GroundMarks.ring(_marks, _end, dot * 0.5 + border * 0.5, dot + border, edge, 16)
		GroundMarks.ring(_marks, _end, dot * 0.5, dot, line, 16)
		stop -= dot + border
	else:
		var head := _n("head_length", 0.5)
		if stop > head:
			var tip := _from + way * stop
			GroundMarks.arrow(_marks, tip + way * border, way, head + border * 2.0, _n("head_width", 0.6) + border * 3.0, 0.2, edge)
			GroundMarks.arrow(_marks, tip, way, head, _n("head_width", 0.6), 0.2, line)
		stop -= head
	_dashes(way, stop, line, edge, border)
	_marks.surface_end()


## Dashes that run toward the receiver, fainter near the ball. Wider apart for a ball in the air.
func _dashes(way: Vector3, stop: float, line: Color, edge: Color, border: float) -> void:
	var start := _n("start_gap", 0.35)
	var dash := _n("dash", 0.55)
	var at := start + _flow - dash - _gap()
	while at < stop:
		var a := maxf(start, at)
		var b := minf(stop, at + dash)
		if b - a > 0.05:
			var strength := lerpf(_n("near_alpha", 0.45), 1.0, clampf(a / maxf(0.1, stop), 0.0, 1.0))
			_band(way, a, b, Color(line, line.a * strength), Color(edge, edge.a * strength), border)
		at += dash + _gap()


func _band(way: Vector3, a: float, b: float, line: Color, edge: Color, border: float) -> void:
	var width := _n("width", 0.16)
	GroundMarks.band(_marks, _from + way * (a - border), _from + way * (b + border), width + border * 2.0, edge)
	GroundMarks.band(_marks, _from + way * a, _from + way * b, width, line)


func _is_shot() -> bool:
	return bool(_plan.get("shot", false))


func _gap() -> float:
	return _n("gap_lofted", 0.7) if bool(_plan.get("lofted", false)) else _n("gap", 0.3)


static func _n(key: String, fallback: float) -> float:
	return float((Config.get_value("ui", "pass_line", {}) as Dictionary).get(key, fallback))
