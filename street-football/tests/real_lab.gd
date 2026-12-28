extends Node
## What the full models of the players (body.json real_men) cost in a match beside their light bodies: the
## same match, the same pictures, one choice at a time (rendered, not headless):
##   xvfb-run -a -s "-screen 0 960x432x24" godot --path . --rendering-driver opengl3 --resolution 960x432 \
##     res://tests/real_lab.tscn -- body=real court=cage_concrete
## body: "real", "light" or "one" (only the first player's full model). shadow=own: his shadow thrown by the full model too. out=/tmp/x: also saves pictures.
## step=20: draws and measures one frame of 20. near=1: the camera stays 4 m beside him. Prints one "REAL LAB {...}" line (measures only: it checks nothing).

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const WATCHED: Dictionary = {
	"triangles": RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME,
	"draw_calls": RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME,
}

var _body := "real"
var _own_shadow := false
var _court := "cage_concrete"
var _out := ""
var _near := false
var _frames := 240
var _every := 40
## Only one frame of so many is drawn and measured (a large screen is slow to draw here).
var _step := 1


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"body":
				_body = parts[1]
			"shadow":
				_own_shadow = parts[1] == "own"
			"court":
				_court = parts[1]
			"out":
				_out = parts[1]
			"near":
				_near = parts[1] == "1"
			"frames":
				_frames = int(parts[1])
			"every":
				_every = int(parts[1])
			"step":
				_step = int(parts[1])
	Settings.real_bodies = _body != "light"
	if _body == "one":
		Config.get_section("body")["real_men"] = {"moussa_kandere": BodyDress.real_man("moussa_kandere")}
	if _own_shadow:
		Config.get_section("body")["shadow_bodies"] = {}
	MatchSetup.test_mode = true
	MatchSetup.test_seed = 3
	MatchSetup.home_team_id = SaveGame.MY_CREW_ID
	MatchSetup.court_id = _court
	var kept: Array = []
	var started := Time.get_ticks_usec()
	for id: String in ["moussa_kandere", "ilyes_benzerrak", "leon_achterbosch"]:
		for file: String in [".glb", "_photo.png", "_relief.png"]:
			kept.append(load(BodyDress.crew_man(id).get_basename() + file))
	var loaded := Time.get_ticks_usec()
	var game := MATCH_SCENE.instantiate()
	add_child(game)
	var result := {"body": _body, "court": _court, "screen": str(get_viewport().get_visible_rect().size),
		"load_ms": (loaded - started) / 1000.0, "open_ms": (Time.get_ticks_usec() - loaded) / 1000.0}
	await _watch(game, result)
	print("REAL LAB ", JSON.stringify(result))
	get_tree().quit()


func _watch(game: Node, result: Dictionary) -> void:
	var man := _man(game.ctx)
	var camera := Camera3D.new()
	add_child(camera)
	camera.fov = 30.0
	var sums := {"triangles": 0.0, "draw_calls": 0.0, "process_ms": 0.0, "draw_ms": 0.0}
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
	var drawn := 0
	for i in range(_frames):
		RenderingServer.render_loop_enabled = i % _step == 0
		if i % _step != 0:
			await get_tree().process_frame
			continue
		drawn += 1
		if _near and man != null:
			camera.current = true
			camera.look_at_from_position(man.position + Vector3(0.6, 1.5, 4.0), man.position + Vector3(0.0, 0.95, 0.0))
		await RenderingServer.frame_post_draw
		for key: String in WATCHED:
			sums[key] += RenderingServer.get_rendering_info(WATCHED[key])
		sums["process_ms"] += 1000.0 * (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
		sums["draw_ms"] += RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid())
		if not _out.is_empty() and i % _every == 0:
			get_viewport().get_texture().get_image().save_png("%s/%s_%03d.png" % [_out, _body, i])
	for key: String in sums:
		result[key] = snappedf(sums[key] / drawn, 0.01)
	result["buffers_mb"] = snappedf(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0, 0.1)
	result["textures_mb"] = snappedf(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0, 0.1)
	result["memory_mb"] = snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1)
	result["man"] = "none" if man == null else man.profile.id


## The player of my crew who has a full model.
func _man(ctx: MatchContext) -> Player:
	var men: Dictionary = Config.get_value("body", "real_men", {})
	for p in ctx.teams[0].players:
		if p.profile != null and men.has(p.profile.id):
			return p
	return null
