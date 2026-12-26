extends "res://tests/balance_lab.gd"
## Plays a match as on the phone and prints what the commentator says. With Godot's movie writer it
## gives a film with the picture and the sound of the game:
##   xvfb-run -a -s "-screen 0 1280x576x24" godot --path . --rendering-driver opengl3 --resolution 1280x576 \
##     --fixed-fps 30 --write-movie /tmp/film/match.avi res://tests/commentary_film.tscn -- seeds=2 seconds=180 stop=60
## Without a screen (--headless, no --write-movie, same --fixed-fps) it only prints: use it to choose the seed.

var _stop := 60.0
var _time := 0.0
var _last := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("stop="):
			_stop = float(arg.substr(5))
	Settings.sound_on = true
	Settings.commentary_on = true
	super()


func _physics_process(delta: float) -> void:
	super(delta)
	if _match == null or _over:
		return
	_time += delta
	var voice: CommentaryVoice = _match._commentator.voice
	var now: String = "" if voice.current.is_empty() else voice.stream.resource_path.get_file().get_basename()
	if now != _last and not now.is_empty():
		print("SAYS %5.1f %s" % [_time, now])
	_last = now
	if _time >= _stop:
		get_tree().quit()
