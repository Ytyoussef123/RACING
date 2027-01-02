extends "res://tests/pass_step_lab.gd"
## Draws some passes of pass_step_lab, to lay two versions side by side: from the side at 60 pictures a second (plain_<name>_000.jpg), then the
## last step near his feet, four pictures for each step of the game (near_*), with a dot where the ball was at each step: white, only the ground
## slowed it; red, it was moved and nobody touched it.
##   xvfb-run -a -s "-screen 0 640x720x24" godot --path . --rendering-driver opengl3 --resolution 640x720 --fixed-fps 60 \
##     res://tests/pass_step_film.tscn -- out=/tmp/film cases=winger_mine_sprint_pass_20_63 body=mid

const BEFORE := 42
const AFTER := 36
const NEAR_BEFORE := 8
const NEAR_AFTER := 9
const WHITE := Color(1.0, 1.0, 1.0, 0.9)
const RED := Color(1.0, 0.1, 0.08, 0.95)


func _play_all() -> void:
	await _build_court()
	get_tree().root.add_child(_marks)
	DirAccess.make_dir_recursive_absolute(_opt["out"])
	for name: String in str(_opt["cases"]).split(","):
		await _draw_pass(name)
	print("PASS STEP FILM DONE")
	get_tree().quit()


func _draw_pass(name: String) -> void:
	var found := play(name, str(_opt["body"]) != "light")
	var press: int = _asked["press"]
	var at: int = press + int(found["delay"])
	print("PASS STEP FILM %s: pressed %d, leaves %d, moved by nobody in %d steps, %.2f m" % [name, press - TAP, at, found["alone"], found["off"]])
	# The ring of the person's man and his mate would stand in the way.
	_cast["B"].visible = false
	_filmed.set_selected(false)
	_ball.find_child("Trail").visible = false
	var n := 0
	var last := tape.facts.size() - 1
	for i in range(press - BEFORE, mini(at + AFTER, last) if str(_opt.get("views", "plain,near")).contains("plain") else 0):
		tape.show(i)
		_look = tape.facts[i]["place"]
		_way = Vector3.RIGHT
		_aim("front_right")
		_dots(i, 0, -1)
		await _save("plain_%s_%03d" % [name, n])
		n += 1
	n = 0
	for i in range(press - NEAR_BEFORE, mini(at + NEAR_AFTER, last) if str(_opt.get("views", "plain,near")).contains("near") else 0):
		for part in range(4):
			tape._tape.rewind()
			tape._tape.show((i + part * 0.25) * DT + 0.0001, 0.0)
			var him: Vector3 = (tape.facts[i]["place"] as Vector3).lerp(tape.facts[i + 1]["place"], part * 0.25) + Vector3(0.55, 0.0, 0.0)
			_camera.fov = 32.0
			_camera.look_at_from_position(him + Vector3(2.0, 1.7, 2.4), him + Vector3(0.0, 0.42, 0.0), Vector3.UP)
			_dots(i, press - NEAR_BEFORE, at)
			await _save("near_%s_%03d" % [name, n])
			n += 1


## Where the ball was, from step `from` to now, and to step `to` at most.
func _dots(now: int, from: int, to: int) -> void:
	_marks._ink.begin(_camera.global_position)
	for k in range(from, mini(now, to) + 1):
		var at: Vector3 = tape.facts[k]["ball"]
		_marks._ink.plate(Vector3(at.x, tape.floor_at + 0.012, at.z), 0.026, RED if moved_alone(k) else WHITE)
	_marks._ink.finish()


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(str(_opt["out"]).path_join(name + ".jpg"), 0.93)
