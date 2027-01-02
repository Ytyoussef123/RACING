extends "res://tests/balance_lab.gd"
## Is the game still exactly the same after a change that should change nothing? A match is played with the bodies, and every 300 pictures it
## prints a running sum of where every man and the ball are ("sim"), and of every joint as it is drawn ("look"). Two versions that are the
## same print the same lines; `from=` prints every man of 320 pictures, to see where they begin to differ. A tool, not a check.
##   godot --headless --fixed-fps 60 --path . res://tests/same_match.tscn -- seeds=1 seconds=40

var _sum: int = 0
var _f: int = 0
var _sims: int = 0
var _from: int = -1


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("from="):
			_from = int(a.substr(5))
	# The same number of pictures and of helpers in both, whatever else the computer does.
	Config.get_section("performance")["out_of_sight_every"] = 1
	Config.get_section("performance")["body_helpers"] = 0
	FrameRate.stop_watching()
	FrameRate.full_motion = true
	process_priority = 100
	super()


func _start_next() -> void:
	super()
	if _match == null:
		return
	var i := 0
	for p: Player in _match.ctx.all_players:
		i += 1
		p._animator._clock = fposmod(i * 0.618, 10.0)


func _process(_d: float) -> void:
	if _match == null or _over:
		return
	_f += 1
	# A busy computer must not draw them with less care: that is another look.
	FrameRate.full_motion = true
	var pic := 0
	var sim := 0
	for p: Player in _match.ctx.all_players:
		if p._animator.model == null:
			p.use_model_body()
		var s: Skeleton3D = p._animator.model._skeleton
		if _from >= 0 and _f >= _from and _f <= _from + 320:
			var h := 0
			for b in range(s.get_bone_count()):
				h = hash([h, s.get_bone_pose_rotation(b), s.get_bone_pose_position(b)])
			print("SAMEP %d %d %d %s %s" % [_f, _match.ctx.all_players.find(p), h, p._animator.doing(), p._animator.action])
		sim = hash([sim, p.position, p.motion.velocity])
		for b in range(0, s.get_bone_count(), 2):
			pic = hash([pic, s.get_bone_pose_rotation(b), s.get_bone_pose_position(b)])
	_sum = hash([_sum, pic])
	_sims = hash([_sims, sim, _match.ctx.ball.position])
	if _f % 300 == 0:
		print("SAME %d sim %d look %d" % [_f, _sims, _sum])


func _report() -> void:
	print("SAME END")
	get_tree().quit()
