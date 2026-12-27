extends Node
## Films the team sheet (wing play with 1-2-1) in a real match seen from above, the same start
## without the sheet (sheet=0) and with it (sheet=1). All ten players are the computer's; the home
## side (orange ring under its last man) plays the sheet.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##     --fixed-fps 60 res://tests/sheet_film.tscn -- out=/tmp/sheet case=attack sheet=1
## Without a screen (--headless, no out=) it only prints "FILM ..." lines: where the home last man
## was, and the shape. case: attack, counter (or all). Pictures: <out>/<case>/0000.jpg..., 30 a second.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const FRAMES := {"attack": 420, "counter": 360, "peek": 4}

var _out := ""
var _cases: Array[String] = ["attack", "counter"]
var _seed := 5
var _sheet := 1
var _trace := false
var _match: Node
var _shot := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"out": _out = parts[1]
			"case":
				if parts[1] != "all":
					_cases.assign([parts[1]])
			"seed": _seed = int(parts[1])
			"sheet": _sheet = int(parts[1])
			"trace": _trace = parts[1] == "1"
	TeamSheet.sides_override = _sheet
	MatchSetup.test_mode = true
	MatchSetup.test_match_seconds = 600.0
	MatchSetup.court_id = "cage_concrete"
	MatchSetup.difficulty = "normal"
	MatchSetup.formation_id = "1-2-1"
	if DisplayServer.get_name() != "headless" and not _out.is_empty():
		RenderingServer.render_loop_enabled = false
	for c in _cases:
		await _film(c)
	print("FILM DONE")
	get_tree().quit()


func _film(case_name: String) -> void:
	MatchSetup.test_seed = _seed
	_match = MATCH_SCENE.instantiate()
	add_child(_match)
	for i in range(3):
		await get_tree().physics_frame
	var ctx: MatchContext = _match.ctx
	var home: Team = ctx.teams[0]
	var away: Team = ctx.teams[1]
	for p in ctx.all_players:
		if p._animator.model == null:
			p.use_model_body()
	for p in home.players:
		p.motion.speed_factor = 1.0
	_match._touch.visible = false
	_match._human = null
	_match.flow.state = MatchFlow.State.PLAYING
	var setup: Dictionary = call("_setup_" + case_name, ctx, home, away)
	var cam := _top_camera(ctx)
	var ring := _ring()
	var discs := {}
	for p in ctx.all_players:
		discs[p] = _disc(Color(1.0, 0.45, 0.1) if p.team == home else Color(0.25, 0.65, 1.0))
	var dir := ""
	if not _out.is_empty():
		dir = _out.path_join(case_name)
		DirAccess.make_dir_recursive_absolute(dir)
	_shot = 0
	var info := {"exposed_s": 0.0, "walls_s": 0.0, "ours_s": 0.0, "goals": [0, 0]}
	var lose_at := int(setup.get("lose_at", -1))
	for f in range(int(FRAMES[case_name])):
		await get_tree().physics_frame
		if f == lose_at:
			var thief: Player = setup["thief"]
			ctx.possession.reset(ctx.ball)
			ctx.ball.place(thief.position + thief.motion.facing * 0.5 + Vector3.UP * ctx.ball.radius)
			ctx.possession.take(thief, ctx.ball)
		var last := _last_man(home, ctx)
		if last != null:
			ring.global_position = Vector3(last.position.x, 0.06, last.position.z)
		for p in discs:
			(discs[p] as Node3D).global_position = Vector3(p.position.x, 0.03, p.position.z)
		_measure(ctx, home, info)
		if _trace and f % 30 == 0:
			_print_trace(f, ctx, home)
		if not dir.is_empty() and f % 2 == 0:
			await _save(dir)
	info["goals"] = _match.flow.scores.duplicate()
	for k in ["exposed_s", "walls_s", "ours_s"]:
		info[k] = snappedf(float(info[k]), 0.1)
	print("FILM %s sheet=%d seed=%d: %s" % [case_name, _sheet, _seed, JSON.stringify(info)])
	cam.queue_free()
	ring.queue_free()
	for p in discs:
		(discs[p] as Node).queue_free()
	_match.queue_free()
	await get_tree().process_frame


## With the sheet: its last man; without: the formation's defender (to see where he goes).
func _last_man(home: Team, ctx: MatchContext) -> Player:
	if home.brain.anchor != null:
		return home.brain.anchor
	for p in home.outfield():
		if p.role == "DEF":
			return p
	return null


func _print_trace(f: int, ctx: MatchContext, home: Team) -> void:
	var holder := ctx.possession.holder
	var line := "TRACE %d ball=(%.1f,%.1f) holder=%s:" % [f, ctx.ball.position.x, ctx.ball.position.z,
		"none" if holder == null else ("%s%s" % ["H" if holder.team == home else "A", holder.role])]
	for p in home.outfield():
		line += " %s(%.1f,%.1f)%s%s[g%.1f r%.1f o%.1f p%d a%.1f]" % [p.role, p.position.x, p.position.z,
			["-", "S", "F", "C", "W"][p.ai.attack_role], "*" if home.brain.is_anchor(p) else "",
			p.ai.go_left, p.ai.run_left, p.ai.offer_left, home.brain.plays.part_of(p), p.ai.after_pass]
		line += "{%s}" % ("far" if p == home.brain.far_guard else "chase" if p == home.brain.chaser else ("cover" if p == home.brain.cover else ("p2" if p == home.brain.presser2 else ("mark" if p.ai.mark != null else "zone"))))
	print(line)


func _measure(ctx: MatchContext, home: Team, info: Dictionary) -> void:
	var holder := ctx.possession.holder
	if holder == null or holder.is_keeper:
		return
	var dt := 1.0 / 60.0
	var court := ctx.court
	if holder.team != home:
		var ours := 1.0
		for p in home.outfield():
			ours = minf(ours, home.to_frac(p.position.x, court))
		if ours > TeamSheet.most_advanced_frac(home, ctx):
			info["exposed_s"] += dt
		return
	info["ours_s"] += dt
	var hw := court.half_width
	var bz := ctx.ball.position.z
	var left := false
	var right := false
	for p in home.outfield():
		left = left or p.position.z < -0.6 * hw
		right = right or p.position.z > 0.6 * hw
	if (left and right) if absf(bz) < 0.35 * hw else (right if bz < 0.0 else left):
		info["walls_s"] += dt


func _top_camera(ctx: MatchContext) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = 52.0
	add_child(cam)
	cam.global_position = Vector3(0.0, 27.0, 24.0)
	cam.look_at(Vector3(0.0, 0.0, 1.5), Vector3.UP)
	cam.current = true
	return cam


## A flat disc under a player in his side's colour, so the shape reads from far away.
func _disc(color: Color) -> MeshInstance3D:
	var disc := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.7
	mesh.bottom_radius = 0.7
	mesh.height = 0.02
	disc.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material_override = mat
	add_child(disc)
	return disc


func _ring() -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 1.0
	mesh.outer_radius = 1.35
	ring.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.84, 0.1)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	add_child(ring)
	return ring


func _save(dir: String) -> void:
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [dir, _shot], 0.9)
	_shot += 1


static func _at(team: Team, ctx: MatchContext, from_own_line: float, z: float) -> Vector3:
	return Vector3(team.own_goal_x(ctx.court) + team.attack_sign * from_own_line, 0.0, z)


static func _put(team: Team, ctx: MatchContext, spots: Array) -> void:
	var i := 0
	for p in team.players:
		var s: Array = spots[i] if not p.is_keeper else [1.0, 0.0]
		if not p.is_keeper:
			i += 1
		p.reset_to(_at(team, ctx, float(s[0]), float(s[1])), Vector3(team.attack_sign, 0.0, 0.0))


static func _role(team: Team, role: String) -> Player:
	for p in team.outfield():
		if p.role == role:
			return p
	return null


static func _place_roles(team: Team, ctx: MatchContext, by_role: Dictionary) -> void:
	var mids := 0
	for p in team.players:
		var s: Array
		if p.is_keeper:
			s = [1.0, 0.0]
		elif p.role == "MID":
			s = by_role["MID"][mids]
			mids += 1
		else:
			s = by_role[p.role]
		p.reset_to(_at(team, ctx, float(s[0]), float(s[1])), Vector3(team.attack_sign, 0.0, 0.0))


static func _give(ctx: MatchContext, p: Player) -> void:
	ctx.possession.reset(ctx.ball)
	ctx.ball.place(p.position + p.motion.facing * 0.5 + Vector3.UP * ctx.ball.radius)
	ctx.possession.take(p, ctx.ball)


## Our defender has the ball in our half, the midfielders close to him: the shape builds from there.
func _setup_attack(ctx: MatchContext, home: Team, away: Team) -> Dictionary:
	_place_roles(home, ctx, {"DEF": [9.0, 0.0], "MID": [[13.0, -3.5], [13.0, 3.5]], "ATT": [21.0, 0.0]})
	_place_roles(away, ctx, {"DEF": [9.0, 0.0], "MID": [[14.0, -5.0], [14.0, 5.0]], "ATT": [19.0, 1.0]})
	_give(ctx, _role(home, "DEF"))
	return {}


## We attack high on one side, the defender up with the play; the ball is lost and they counter.
func _setup_counter(ctx: MatchContext, home: Team, away: Team) -> Dictionary:
	_place_roles(home, ctx, {"DEF": [20.0, 1.0], "MID": [[27.0, -6.0], [28.0, 8.0]], "ATT": [31.0, 2.0]})
	_place_roles(away, ctx, {"DEF": [6.0, 2.0], "MID": [[9.0, -5.0], [10.0, 7.0]], "ATT": [16.0, -2.0]})
	var mid: Player = null
	for p in home.outfield():
		if p.role == "MID" and p.position.z > 0.0:
			mid = p
	_give(ctx, mid)
	var thief: Player = null
	for p in away.outfield():
		if p.role == "MID" and p.position.z > 0.0:
			thief = p
	return {"lose_at": 75, "thief": thief}
