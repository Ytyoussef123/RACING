extends Node
## Films a player who receives a ball in the light of a real court, one situation after the other, and
## says which recorded movement he plays and how far his foot is from the ball:
##   xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-driver opengl3 --resolution 960x540 \
##     res://tests/reception_film.tscn -- out=/tmp/reception only=cross_run man=leon_achterbosch every=2
## Headless, without out=: the numbers only ("RECEPTION FILM" lines). from, to: seconds around the touch.
## man: the receiver (a player of the home crew), all: one after the other. view: "side" or "game".
## Pictures: <case>_<man>_<number>.jpg, the touch is number 500.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const DT := 1.0 / 60.0
const HERE := Vector3(-4.0, 0.0, 0.0)
const MAX_SEEDS := 30
## from: where the passer is, seen from the receiver; lofted: a cross; run: the receiver's stick before he
## has the ball; then: after; start: where he starts; rival: where an opponent is; face: where he looks first.
const CASES := {
	"cross_stand": {"from": Vector3(9.0, 0.0, -8.0), "lofted": true, "run": Vector3.ZERO, "then": Vector3.RIGHT},
	"cross_run": {"from": Vector3(9.0, 0.0, -8.0), "lofted": true, "run": Vector3.RIGHT, "then": Vector3.RIGHT, "start": Vector3(-4.0, 0.0, 0.0)},
	"cross_marked": {"from": Vector3(9.0, 0.0, -8.0), "lofted": true, "run": Vector3.ZERO, "then": Vector3.RIGHT, "rival": Vector3(-1.2, 0.0, 0.7)},
	"cross_behind": {"from": Vector3(-10.0, 0.0, -7.0), "lofted": true, "run": Vector3.RIGHT, "then": Vector3.RIGHT, "start": Vector3(-4.0, 0.0, 0.0)},
	"ground_stand": {"from": Vector3(9.0, 0.0, -2.0), "run": Vector3.ZERO, "then": Vector3.RIGHT},
	"ground_front": {"from": Vector3(11.0, 0.0, -2.0), "run": Vector3.RIGHT, "then": Vector3.RIGHT, "start": Vector3(-3.0, 0.0, 0.0)},
	"ground_side": {"from": Vector3(2.0, 0.0, -9.0), "run": Vector3.RIGHT, "then": Vector3.RIGHT, "start": Vector3(-3.0, 0.0, 0.0)},
	"ground_fast_side": {"from": Vector3(4.0, 0.0, -14.0), "run": Vector3.RIGHT, "then": Vector3.RIGHT, "start": Vector3(-3.0, 0.0, 0.8)},
	"ground_fast_behind": {"from": Vector3(-13.0, 0.0, -6.0), "run": Vector3.RIGHT, "then": Vector3.RIGHT, "start": Vector3(-3.0, 0.0, 0.8)},
	"ground_behind": {"from": Vector3(-9.0, 0.0, -4.0), "run": Vector3.RIGHT, "then": Vector3.RIGHT, "start": Vector3(-3.0, 0.0, 0.0)},
}

var _out := ""
var _view := "side"
var _every_man := false
var _every := 2
var _from := -0.6
var _to := 0.9
## What was seen, one per film: {"case", "man", "clips", "miss" (m), "kept" (he still has the ball at the end)}.
var _seen: Array[Dictionary] = []
var _game: Node
var _camera: Camera3D


func _ready() -> void:
	var only: PackedStringArray = []
	var man := ""
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"out":
				_out = parts[1]
			"only":
				only = parts[1].split(",")
			"man":
				man = parts[1]
				_every_man = man == "all"
			"view":
				_view = parts[1]
			"every":
				_every = int(parts[1])
			"from":
				_from = float(parts[1])
			"to":
				_to = float(parts[1])
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
	MatchSetup.test_mode = true
	MatchSetup.test_seed = 3
	_game = MATCH_SCENE.instantiate()
	add_child(_game)
	for i in range(4):
		await get_tree().process_frame
	_game.process_mode = Node.PROCESS_MODE_DISABLED
	for child in _game.get_children():
		if child is CanvasLayer:
			child.visible = false
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.fov = 30.0
	(_game._camera if _view == "game" else _camera).current = true
	var men: Array = _game.ctx.teams[0].outfield()
	if not man.is_empty() and not _every_man:
		men = men.filter(func(p: Player) -> bool: return p.profile.id == man)
	elif not _every_man:
		men = men.slice(0, 1)
	for who: Player in men:
		for name: String in CASES:
			if only.is_empty() or only.has(name):
				await _film(name, who)
	_finish()


func _finish() -> void:
	print("RECEPTION FILM DONE")
	get_tree().quit()


## Tries other seeds until he controls the ball at once, then films that one.
func _film(name: String, who: Player) -> void:
	for number in range(MAX_SEEDS):
		var took := await _play(name, who, number + 1, -1)
		if took >= 0:
			await _play(name, who, number + 1, took)
			return
	print("RECEPTION FILM %s %s: he never takes it" % [name, who.profile.id])
	_seen.append({"case": name, "man": who.profile.id, "clips": [], "miss": 9.0, "kept": false})


## Plays a case; returns the frame he takes the ball (-1: he does not, or not at the first touch).
func _play(name: String, b: Player, number: int, taken: int) -> int:
	var setup: Dictionary = CASES[name]
	var ctx: MatchContext = _game.ctx
	ctx.rng.seed = number
	for p in ctx.all_players:
		p.reset_to(Vector3(-18.0 + p.slot_index, 0.0, 11.0 if p.team.index == 0 else -11.0), Vector3.RIGHT)
		p.handling.reset()
		p.set_selected(false)
	var a: Player = ctx.teams[0].outfield().filter(func(p: Player) -> bool: return p != b)[0]
	var rival: Player = ctx.teams[1].outfield()[0]
	var way := Steering.flat(-(setup["from"] as Vector3)).normalized()
	b.reset_to(HERE + (setup.get("start", Vector3.ZERO) as Vector3), -way if setup["run"] == Vector3.ZERO else Vector3.RIGHT)
	a.reset_to(HERE + (setup["from"] as Vector3), way)
	if setup.has("rival"):
		rival.reset_to(HERE + (setup["rival"] as Vector3), -way)
	b.set_selected(true)
	for p: Player in [a, b]:
		# The same stride every time, so two versions can be compared.
		p._animator.model._phase = 0.0
		p._animator.model._clock = 1.0
		p._animator._clock = 1.0
	ctx.ball.place(a.position + way * 0.48 + Vector3.UP * ctx.ball.radius)
	ctx.possession.take(a, ctx.ball)
	var took := -1
	var look := b.position
	var played := {}
	var miss := 9.0
	for i in range(260):
		a.intent = PlayerIntent.new()
		a.intent.aim = Steering.flat(b.position - a.position).normalized()
		a.intent.pass_pressed = i == 12
		a.intent.pass_lofted = setup.has("lofted")
		b.intent = PlayerIntent.new()
		b.intent.move = setup["then"] if took >= 0 and i - took > 6 else setup["run"]
		if ctx.possession.pass_target == b and ctx.possession.holder == null:
			b.intent = ReceiveAssist.apply(b, b.intent, ctx)
		var cast: Array[Player] = [a, b]
		if setup.has("rival"):
			cast.append(rival)
			rival.intent = PlayerIntent.new()
			rival.intent.face = Steering.flat(ctx.ball.position - rival.position)
		for p in cast:
			DribbleAssist.adjust(p, ctx)
			p.reception.guide(p, ctx, DT)
			p.move(DT, ctx.court, ctx.possession.holder == p)
		for p: Player in [a, b]:
			p.handling.update(DT, p, ctx)
		_game._ball.simulate(DT, ctx.court)
		_game._ball._show()
		ctx.events.clear()
		for p in cast:
			p.update_look(DT)
		if took < 0 and ctx.possession.holder == b:
			took = i
		if took < 0 and ctx.possession.holder == null and ctx.possession.pass_target != b and i > 20:
			return -1
		if taken < 0:
			if took >= 0:
				return took
			continue
		look = look.lerp(b.position, 0.3)
		var off := i - taken
		if b._animator.action.begins_with("receive"):
			played[b._animator.clip] = true
			if absf(b._animator.action_time - b._animator.lead) < 0.1:
				miss = minf(miss, _foot_to(b, ctx.ball.position))
		if _view == "game":
			_game._camera.follow(DT, ctx.ball.position, ctx.ball.velocity, ctx.court)
		if off * DT > _to:
			break
		if not _out.is_empty() and off * DT >= _from and off % _every == 0:
			_camera.look_at_from_position(look + Vector3(0.9, 1.5, 6.4), look + Vector3(0.3, 0.9, 0.0), Vector3.UP)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(_out.path_join("%s_%s_%03d.jpg" % [name, b.profile.id, 500 + off]), 0.9)
	if taken >= 0:
		var kept: bool = ctx.possession.holder == b
		_seen.append({"case": name, "man": b.profile.id, "clips": played.keys(), "miss": miss, "kept": kept})
		print("RECEPTION FILM %s %s: plays %s, foot %.2f m from the ball, %s" % [name, b.profile.id, ", ".join(played.keys()), miss, "keeps it" if kept else "loses it"])
	return took


## From the ankle or the toes to the skin of the ball.
func _foot_to(p: Player, ball: Vector3) -> float:
	var s := ModelLibrary.find(p.get_node("Body"), "Skeleton3D") as Skeleton3D
	var near := 9.0
	for bone: String in ["Foot", "ToeBase"]:
		var at := s.global_transform * s.get_bone_global_pose(p._animator.model._bones[("Right" if p._animator.side > 0.0 else "Left") + bone]).origin
		near = minf(near, at.distance_to(ball) - 0.11)
	return near
