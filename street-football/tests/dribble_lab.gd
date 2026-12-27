extends Node
## How often a dribbler has to go back for his own ball, with a thumb that moves like a real one: turns
## of every size at any moment, long bends, SPRINT pressed and let go, walks, short stops. Nobody else is
## on the pitch, so every ball he loses is his own fault.
##   godot --headless --path . res://tests/dribble_lab.tscn -- players=thiago_ferraduz,omar_benslimar \
##     courts=cage_concrete,beach_sand minutes=2 seed=1
## "DRIBBLE LAB" lines: the times a minute he
##   turns back: his legs take him more than TURNED_AWAY degrees off the thumb for TURNED_FOR frames;
##   leaves it behind: he runs the way of the thumb and the ball is more than BEHIND m behind him;
##   loses it: the ball is no longer his.
## list=8 prints that many of the worst moments (seconds and what the thumb did); trace=18.5,20 prints
## every second frame between these two seconds; set=dribble_run_gap:0.6 tries another number of player.json.

const DT := 1.0 / 60.0
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const TURNED_AWAY := 60.0
const TURNED_FOR := 6
const BEHIND := 0.35
const MODES := ["run", "sprint", "walk"]

var _list := 0
var _trace := Vector2(-1.0, -1.0)


func _ready() -> void:
	# dribble_test only borrows `measure`.
	if get_tree().current_scene != self:
		return
	var players: PackedStringArray = ["omar_benslimar", "hamza_oulkadi", "thiago_ferraduz", "jaylen_marchbanks"]
	var courts: PackedStringArray = ["cage_concrete", "beach_sand"]
	var minutes := 2.0
	var first_seed := 1
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"players":
				players = parts[1].split(",")
			"courts":
				courts = parts[1].split(",")
			"minutes":
				minutes = float(parts[1])
			"seed":
				first_seed = int(parts[1])
			"list":
				_list = int(parts[1])
			"set":
				Config.get_section("player")[parts[1].get_slice(":", 0)] = float(parts[1].get_slice(":", 1))
			"trace":
				_trace = Vector2(float(parts[1].get_slice(",", 0)), float(parts[1].get_slice(",", 1)))
	for court in courts:
		for id in players:
			measure(id, court, minutes, first_seed)
	print("DRIBBLE LAB DONE")
	get_tree().quit()


## Plays `minutes` with this player on this court; returns how many times he turned back ("back"), left the
## ball behind ("behind") and lost it ("lost").
func measure(id: String, court_id: String, minutes: float, first_seed: int) -> Dictionary:
	var team := Team.new()
	team.index = 0
	team.attack_sign = 1.0
	team.tuning = AiTuning.for_difficulty("normal")
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.team = team
	team.players.append(p)
	p.apply_profile(Roster.player(id), "forward", 9)
	p.set_selected(true)
	var ctx := MatchContext.new()
	ctx.court = CourtData.load_court(court_id)
	# No wall in his way.
	ctx.court.length = 4000.0
	ctx.court.width = 4000.0
	ctx.add_team(team)
	ctx.ball = BallPhysics.new()
	ctx.ball.apply_surface(ctx.court.ball_friction_mult, ctx.court.ball_bounce_mult)
	p.reset_to(Vector3.ZERO, Vector3.RIGHT)
	ctx.ball.place(Vector3(0.48, ctx.ball.radius, 0.0))
	ctx.possession.take(p, ctx.ball)
	var thumb := Thumb.new(first_seed)
	var frames := int(minutes * 3600.0)
	var count := {"back": 0, "behind": 0, "lost": 0}
	var by_cause := {}
	var worst: Array = []
	var away := 0
	var past := 0
	var gaps: Array[float] = []
	var off_thumb := 0.0
	var off_frames := 0
	for i in range(frames):
		var stick := thumb.next(DT)
		var intent := PlayerIntent.new()
		intent.move = stick
		intent.sprint = thumb.sprint
		intent.walk = thumb.walk
		p.intent = intent
		DribbleAssist.adjust(p, ctx)
		var legs := Steering.flat(p.intent.move)
		p.move(DT, ctx.court, ctx.possession.holder == p)
		p.handling.update(DT, p, ctx)
		ctx.ball.step(DT)
		var to_ball := Steering.flat(ctx.ball.position - p.position)
		if i * DT >= _trace.x and i * DT <= _trace.y and i % 2 == 0:
			var d := p.handling.dribbling
			print("    %.2f %s thumb %4.0f legs %4.0f | runs %4.0f at %.1f | ball %.2f m at %4.0f, rolls %4.0f at %.1f | wait %.2f foot %.2f%s%s" % [i * DT, thumb._mode(),
				_deg(stick), _deg(legs), _deg(p.motion.velocity), p.motion.velocity.length(), to_ball.length(), _deg(to_ball), _deg(ctx.ball.velocity),
				ctx.ball.velocity.length(), d._touch_timer, d._windup, " turning" if d._turning else "", " sprint touch" if d.sprint_touch else ""])
		if ctx.possession.holder != p:
			count["lost"] += 1
			_note(by_cause, "lost " + thumb.last)
			worst.append([99.0, i * DT, "lost", thumb.last])
			p.handling.reset()
			ctx.ball.place(p.position + p.motion.facing * 0.48 + Vector3.UP * ctx.ball.radius)
			ctx.possession.take(p, ctx.ball)
			away = 0
			past = 0
			continue
		gaps.append(to_ball.length())
		var asks := stick.length() > 0.2
		if asks and p.motion.velocity.length() > 1.0:
			off_thumb += rad_to_deg(p.motion.velocity.angle_to(stick))
			off_frames += 1
		var turned := asks and legs.length() > 0.1 and rad_to_deg(legs.angle_to(stick)) > TURNED_AWAY
		away = away + 1 if turned else 0
		if away == TURNED_FOR:
			count["back"] += 1
			_note(by_cause, thumb.last)
			worst.append([to_ball.length(), i * DT, "turns back", thumb.last])
		var left := asks and Steering.flat(p.motion.velocity).dot(stick.normalized()) > 1.0 and to_ball.dot(stick.normalized()) < -BEHIND
		past = past + 1 if left else 0
		if past == 3:
			count["behind"] += 1
			_note(by_cause, "behind " + thumb.last)
			worst.append([to_ball.length(), i * DT, "leaves it behind", thumb.last])
	gaps.sort()
	print("DRIBBLE LAB %s, %s: a minute: turns back %.1f, leaves it behind %.1f, loses it %.1f. Ball at %.2f m half of the time, %.2f m at most 95 %%, %.2f m at the farthest. He runs %.1f degrees off the thumb on average" % [
		court_id, id, count["back"] / minutes, count["behind"] / minutes, count["lost"] / minutes, gaps[gaps.size() / 2], gaps[int(gaps.size() * 0.95)], gaps[-1], off_thumb / off_frames])
	var causes := by_cause.keys()
	causes.sort_custom(func(a: String, b: String) -> bool: return by_cause[a] > by_cause[b])
	if _list > 0:
		for cause: String in causes.slice(0, _list):
			print("    %3d x %s" % [by_cause[cause], cause])
		worst.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for w: Array in worst.slice(0, _list):
			print("    at %.2f s: %s, ball %.2f m away, after: %s" % [w[1], w[2], w[0], w[3]])
	p.free()
	return count


static func _deg(way: Vector3) -> float:
	return rad_to_deg(atan2(-way.z, way.x))


func _note(counts: Dictionary, what: String) -> void:
	counts[what] = int(counts.get(what, 0)) + 1


## A thumb on the stick: it changes its mind every 0.25 to 1.6 s; it takes 0.03 to 0.15 s to get to the new
## place, or bends there slowly. The same seed gives the same thumb.
class Thumb:
	var sprint := false
	var walk := false
	var last := "start"
	var rng := RandomNumberGenerator.new()
	var _angle := 0.0
	var _goal := 0.0
	var _rate := 0.0
	var _left := 1.0
	var _stop := false

	func _init(first_seed: int) -> void:
		rng.seed = first_seed

	func next(delta: float) -> Vector3:
		_left -= delta
		if _left <= 0.0:
			_change()
		_angle = move_toward(_angle, _goal, _rate * delta)
		return Vector3.ZERO if _stop else Vector3.RIGHT.rotated(Vector3.UP, _angle)

	func _change() -> void:
		_left = rng.randf_range(0.25, 1.6)
		var before: String = _mode()
		_stop = false
		var roll := rng.randf()
		var what := ""
		if roll < 0.6:
			var turn := rng.randf_range(20.0, 180.0)
			_goal = _angle + deg_to_rad(turn) * (1.0 if rng.randf() < 0.5 else -1.0)
			_rate = deg_to_rad(turn) / rng.randf_range(0.03, 0.15)
			what = "turn %d" % (int(turn / 45.0) * 45)
		elif roll < 0.75:
			_goal = _angle + deg_to_rad(rng.randf_range(90.0, 270.0)) * (1.0 if rng.randf() < 0.5 else -1.0)
			_rate = deg_to_rad(rng.randf_range(90.0, 300.0))
			_left = maxf(_left, 0.8)
			what = "bend"
		elif roll < 0.82:
			_stop = true
			_left = minf(_left, 0.5)
			what = "stop"
		var pace := rng.randf()
		if pace < 0.45:
			sprint = rng.randf() < 0.5
			walk = not sprint and rng.randf() < 0.2
		last = "%s, %s to %s" % [what if not what.is_empty() else "straight", before, _mode()]

	func _mode() -> String:
		return "stop" if _stop else ("walk" if walk else ("sprint" if sprint else "run"))
