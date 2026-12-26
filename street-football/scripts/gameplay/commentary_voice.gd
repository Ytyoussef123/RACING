class_name CommentaryVoice
extends AudioStreamPlayer
## The commentator's mouth: plays recorded clips one after the other. One remark (a list of clips) is
## said at a time; one more may wait. A more important remark cuts the current one, after the word.
## Keeps its own time (update), so it also works without a sound card and stops with the match.
## Numbers: data/config/commentary.json.

## The remark being said: {"topic", "clips"}, or empty.
var current: Dictionary = {}
## Seconds since he last said something.
var silence: float = 0.0

var _next: Dictionary = {}
var _waited: float = 0.0
var _clip_left: float = 0.0
var _folder: String = ""
var _said_at: Dictionary = {}
var _time: float = 0.0


func _init(language: String) -> void:
	_folder = "res://assets/audio/commentary/%s/" % language
	volume_db = float(Config.get_value("commentary", "volume_db", 0.0))


func _exit_tree() -> void:
	Sfx.duck_db = 0.0


func has_clip(clip: String) -> bool:
	return ResourceLoader.exists(_folder + clip + ".ogg")


## Says the clips now, or soon, or not at all. Returns false when the remark is dropped at once.
func say(topic: String, clips: Array[String]) -> bool:
	if not (Settings.sound_on and Settings.commentary_on):
		return false
	clips = clips.filter(has_clip)
	if clips.is_empty() or _time - float(_said_at.get(topic, -INF)) < topic_number(topic, "again"):
		return false
	var remark := {"topic": topic, "clips": clips}
	if current.is_empty():
		_start(remark)
		return true
	var priority := topic_number(topic, "priority")
	if priority <= topic_number(current["topic"], "priority") and topic_number(topic, "wait") <= 0.0:
		return false
	if not _next.is_empty() and priority < topic_number(_next["topic"], "priority"):
		return false
	_next = remark
	_waited = 0.0
	return true


func update(delta: float) -> void:
	_time += delta
	if current.is_empty():
		silence += delta
		return
	_clip_left -= delta
	if not _next.is_empty():
		_waited += delta
		var cuts := topic_number(_next["topic"], "priority") > topic_number(current["topic"], "priority")
		if cuts and (_clip_left <= 0.0 or _waited >= _n("finish_word_seconds", 0.35)):
			_start(_next)
			return
		if not cuts and _waited > topic_number(_next["topic"], "wait"):
			_next = {}
	if _clip_left > 0.0:
		return
	if not (current["clips"] as Array).is_empty():
		_play_clip()
	elif not _next.is_empty():
		_start(_next)
	else:
		current = {}
		Sfx.duck_db = 0.0


func _start(remark: Dictionary) -> void:
	current = remark
	_next = {}
	silence = 0.0
	_said_at[remark["topic"]] = _time
	Sfx.duck_db = _n("duck_sounds_db", -7.0)
	_play_clip()


func _play_clip() -> void:
	var clip: String = (current["clips"] as Array).pop_front()
	stream = load(_folder + clip + ".ogg")
	_clip_left = stream.get_length() + _n("pause_between_clips", 0.06)
	play()


static func topic_number(topic: String, key: String) -> float:
	var topics: Dictionary = Config.get_value("commentary", "topics", {})
	return float((topics.get(topic, {}) as Dictionary).get(key, 0.0))


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("commentary", key, fallback))
