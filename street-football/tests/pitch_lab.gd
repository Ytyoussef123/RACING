extends "res://tests/balance_lab.gd"
## balance_lab on a court of another size, with what the size changes: room and time on the ball, the
## emptiness of the midfield, tiredness, long balls, and how many teammates are in the picture.
##   godot --headless --fixed-fps 60 --path . res://tests/pitch_lab.tscn -- court=50x28 seeds=1,2,3 seconds=180
## try=player.sprint_speed:6.5,...: other numbers (ConfigTry). Keys "quick ...": what makes a match feel quick.
## view=close|normal|wide: the camera for "in the picture" (a phone of 20 by 9). Prints "BALANCE {...}"; keys "pitch ...".

const SAMPLE := 0.25
const PHONE := 20.0 / 9.0
## The middle of the court: between these shares of its length.
const MIDDLE := [0.33, 0.67]
## A start: he goes from under SLOW to over FAST (m/s).
const SLOW := 1.5
const FAST := 5.0

var _clock := 0.0
var _view: Dictionary
var _view_name := "normal"
var _won_at := -1.0
var _now := 0.0
var _side := -1
var _shots_seen := [0, 0]
var _kick_seen := -1
var _kick_from := Vector3.ZERO
var _first := true
var _look_away := true
var _bare := false
## What was before this step, for the "quick" keys.
var _was_holder: Player = null
var _was_kick := -1
var _was_won := 0
var _last_act := -1.0
var _slow_at := {}
var _speeds := {}
var _got_at := -1.0
var _pressed := true
var _eye := Vector3.INF
var _eye_speed := Vector3.ZERO
var _flying := -1.0


func _ready() -> void:
	ConfigTry.apply(OS.get_cmdline_user_args())
	if not OS.get_cmdline_user_args().has("fast=0"):
		(Config.get_section("performance") as Dictionary)["out_of_sight_every"] = 5.0
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"court":
				var size := parts[1].split("x")
				ConfigTry.pitch(float(size[0]), float(size[1]))
			"view":
				_view_name = parts[1]
			"bare":
				_bare = parts[1] == "1"
			"fast":
				_look_away = parts[1] == "1"
			"place":
				MatchSetup.court_id = parts[1]
	super()


func _start_next() -> void:
	_shots_seen = [0, 0]
	_side = -1
	_kick_seen = -1
	_was_holder = null
	_was_kick = -1
	_was_won = 0
	_last_act = -1.0
	_slow_at.clear()
	_speeds.clear()
	_got_at = -1.0
	_pressed = true
	_eye = Vector3.INF
	_flying = -1.0
	super()
	if _match != null and _bare:
		# Without the photographed bodies: a third of the time. Only the last step of a hard shot is a little different.
		for p: Player in _match.ctx.all_players:
			if p._animator.model != null:
				p._animator.model = null
				p.set_process(false)
	if _match != null and _look_away:
		# Nobody is looking: bodies are worked out less often (Player.look._out_of_sight). The play is the same.
		var sky := Camera3D.new()
		_match.add_child(sky)
		sky.position = Vector3(0.0, 500.0, 0.0)
		sky.rotation_degrees.x = 90.0
		sky.make_current()
	if _match != null and _first:
		_first = false
		_view = MatchCamera.preset(_view_name)
		_dash()


func _physics_process(delta: float) -> void:
	if _match != null and not _over and _match.flow.state == MatchFlow.State.PLAYING:
		_sample(delta)
		_quick(delta)
	elif _match != null and not _over:
		_eye = Vector3.INF
		_last_act = -1.0
		_flying = -1.0
	super(delta)


## Seconds from one goal line to the other for a man of the person's crew, fresh, sprinting without the ball.
func _dash() -> void:
	var court: CourtData = _match.ctx.court
	var p: Player = _match.ctx.teams[0].outfield()[0]
	var top: float = p.motion._sprint_speed * p.motion._sprint_mult
	var energy := 1.0
	var at := 0.0
	var t := 0.0
	while at < court.length:
		var threshold := StatEffects.num("low_energy_threshold", 0.4)
		at += top * lerpf(StatEffects.num("low_energy_speed_mult", 0.85), 1.0, clampf(energy / threshold, 0.0, 1.0)) / 60.0
		energy = maxf(0.0, energy - p.stat("stamina_drain", 0.06) / 60.0)
		t += 1.0 / 60.0
	print("PITCH DASH %.0fx%.0f: top %.2f m/s, %.2f s, energy left %.2f" % [court.length, court.width, top, t, energy])


func _sample(delta: float) -> void:
	var ctx: MatchContext = _match.ctx
	var court := ctx.court
	var holder := ctx.possession.holder
	_now += delta
	# From winning the ball to the shot.
	if holder != null and holder.team.index != _side:
		_side = holder.team.index
		_won_at = _now
	for side in range(2):
		if ctx.stats.shots[side] > _shots_seen[side]:
			_shots_seen[side] = ctx.stats.shots[side]
			_add("pitch attacks with a shot")
			_add("pitch seconds from ball won to shot", _now - _won_at)
	if ctx.possession.kick_count != _kick_seen:
		_kick_seen = ctx.possession.kick_count
		_kick_from = ctx.ball.position
	if holder != null and holder.is_keeper:
		_add("pitch seconds with a keeper", delta)
	_add("pitch seconds", delta)
	_clock += delta
	if _clock < SAMPLE:
		return
	_clock = 0.0
	_add("pitch samples")
	for team: Team in ctx.teams:
		for p in team.outfield():
			_add("pitch energy", p.energy)
			_add("pitch tired", float(p.energy < StatEffects.num("low_energy_threshold", 0.4)))
			_add("pitch speed", Vector2(p.motion.velocity.x, p.motion.velocity.z).length())
			_add("pitch men")
	# The middle: how far the nearest player is from any point of it, and how many players are in it.
	for i in range(5):
		for k in range(5):
			var x := lerpf(MIDDLE[0], MIDDLE[1], i / 4.0) * court.length - court.half_length
			var z := (k / 4.0 - 0.5) * (court.width - 2.0)
			var near := INF
			for p in ctx.all_players:
				near = minf(near, Vector2(p.position.x - x, p.position.z - z).length())
			_add("pitch middle room", near / 25.0)
	for p in ctx.all_players:
		var frac := p.position.x / court.length + 0.5
		_add("pitch men in the middle", float(frac > MIDDLE[0] and frac < MIDDLE[1]))
	if holder == null or holder.is_keeper:
		return
	var room := INF
	for opp in holder.team.opponent.outfield():
		room = minf(room, opp.flat_distance_to(holder.position))
	var frac := holder.position.x / court.length + 0.5
	var middle: bool = frac > MIDDLE[0] and frac < MIDDLE[1]
	_add("pitch carrier samples")
	_add("pitch carrier room", minf(room, 12.0))
	if middle:
		_add("pitch carrier middle samples")
		_add("pitch carrier middle room", minf(room, 12.0))
	if holder.team.index != 0:
		return
	# The person's teammates: how far, and in the picture or not.
	var focus := _focus(ctx)
	var ahead := 0
	for mate in holder.team.outfield():
		if mate == holder:
			continue
		var seen := _in_picture(mate.position + Vector3.UP, focus)
		_add("pitch mates")
		_add("pitch mates in the picture", float(seen))
		_add("pitch mates distance", mate.flat_distance_to(holder.position))
		if (mate.position.x - holder.position.x) * holder.team.attack_sign > 0.0:
			_add("pitch mates ahead")
			_add("pitch mates ahead in the picture", float(seen))


## What makes a match feel quick: how often something happens, how long a man has before somebody is on him, how
## fast men, ball and picture go, and how hard men start and stop.
func _quick(delta: float) -> void:
	var ctx: MatchContext = _match.ctx
	var holder := ctx.possession.holder
	var acts := 0
	_add("quick seconds", delta)
	if ctx.possession.kick_count != _was_kick:
		_was_kick = ctx.possession.kick_count
		acts += 1
		_add("quick kicks")
		_flying = _now
	var won: int = ctx.stats.balls_won[0] + ctx.stats.balls_won[1]
	if holder != _was_holder:
		if holder != null:
			acts += 1
			if _was_holder != null or _flying >= 0.0:
				_add("quick new man")
			if _flying >= 0.0:
				_add("quick flights")
				_add("quick flight seconds", _now - _flying)
			_flying = -1.0
			_got_at = _now
			_pressed = holder.is_keeper
		_was_holder = holder
	elif won > _was_won:
		acts += 1
	_was_won = won
	if acts > 0:
		if _last_act >= 0.0:
			_add("quick gaps")
			_add("quick gap seconds", _now - _last_act)
		_add("quick acts")
		_last_act = _now
	# How long until an opponent is within 1.5 m of the man who got the ball.
	if holder != null and not _pressed:
		for opp in holder.team.opponent.outfield():
			if opp.flat_distance_to(holder.position) < 1.5:
				_pressed = true
		if _pressed:
			_add("quick pressed")
			_add("quick pressed at once", float(_now - _got_at < 0.3))
			_add("quick seconds before pressed", _now - _got_at)
	for p in ctx.all_players:
		if p.is_keeper:
			continue
		var v := Vector2(p.motion.velocity.x, p.motion.velocity.z)
		var speed := v.length()
		var who := "computer" if p.team.index == 1 else ("person" if _match._human != null and _match._human.controlled == p else "mates")
		_add("quick %s men" % who)
		_add("quick %s sprinting" % who, float(p.sprinting))
		_add("quick %s speed" % who, speed)
		_add("quick %s over 5.5" % who, float(speed > 5.5))
		if _speeds.has(p):
			var push := (v - (_speeds[p] as Vector2)).length() / delta
			if push < 60.0:
				_add("quick push", push)
				_add("quick pushes")
				_add("quick hard pushes", float(push > 8.0))
		_speeds[p] = v
		if speed < SLOW:
			_slow_at[p] = _now
		elif speed > FAST and _slow_at.has(p):
			if _now - float(_slow_at[p]) < 2.0:
				_add("quick starts")
				_add("quick start seconds", _now - float(_slow_at[p]))
			_slow_at.erase(p)
	var ball := Vector2(ctx.ball.velocity.x, ctx.ball.velocity.z).length()
	_add("quick ball speed", ball * delta)
	if holder == null:
		_add("quick free ball seconds", delta)
		_add("quick free ball speed", ball * delta)
	# The picture: how fast the camera slides, and how hard it changes its mind.
	var target := _focus(ctx)
	if _eye == Vector3.INF:
		_eye = target
		_eye_speed = Vector3.ZERO
	var next: Vector3 = MatchCamera.glide(_eye, _eye_speed, target, float(_view["distance"]) * float(Config.get_value("camera", "free_room_share", 0.075)),
		float(Config.get_value("camera", "follow_seconds", 0.45)), delta)[0]
	var speed_now := (next - _eye) / delta
	_add("quick camera speed", speed_now.length() * delta)
	_add("quick camera push", (speed_now - _eye_speed).length())
	_eye = next
	_eye_speed = speed_now


func _focus(ctx: MatchContext) -> Vector3:
	var ball := ctx.ball.position + Vector3(ctx.ball.velocity.x, 0.0, ctx.ball.velocity.z) * 0.25
	var most := ctx.court.half_length - float(Config.get_value("camera", "x_limit_margin", 6.0))
	return Vector3(clampf(ball.x, -most, most), 0.0, ball.z * float(_view["z_follow_factor"]))


func _in_picture(at: Vector3, focus: Vector3) -> bool:
	var pitch := deg_to_rad(float(_view["pitch_degrees"]))
	var from := focus + Vector3(0.0, sin(pitch), cos(pitch)) * float(_view["distance"])
	var eye := Transform3D(Basis.IDENTITY, from).looking_at(focus, Vector3.UP)
	var seen := eye.affine_inverse() * at
	var high := tan(deg_to_rad(float(_view["fov"])) * 0.5) * -seen.z
	return seen.z < 0.0 and absf(seen.y) < high and absf(seen.x) < high * PHONE


func _follow_pass(ctx: MatchContext, now: Player, playing: bool) -> void:
	if not _pass.is_empty() and now != null and now.team.index == _pass["side"]:
		_add("pitch passes received")
		_add("pitch pass length", Vector2(now.position.x - _kick_from.x, now.position.z - _kick_from.z).length())
	super(ctx, now, playing)
