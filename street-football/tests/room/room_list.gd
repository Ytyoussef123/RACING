class_name RoomList
extends MoveFilmCases
## Everything the test room can open: the situations of MotionLabCases and MoveFilmCases, and every recorded movement of body.json
## alone ("only_<movement>"), so that none of them can be forgotten.

## The recordings that are not acts: [the situation that plays them].
const STRIDES := {"idle": "stand", "idle_b": "stand", "walk": "walk", "walk_fast": "walk", "jog": "run", "run": "run", "sprint": "sprint",
	"jog_backward": "backward", "side_step": "steps_side", "stop": "walk_stop", "stop_run": "x_sprint_stop", "keeper_ready": "keeper_ready", "guard": "jockey"}
## A recording played by an act of another name.
const ACTS := {"turn_sprint": "cut", "turn_run": "cut", "receive_front": "receive", "tackle_slide": "tackle_run", "celebrate_landed": "celebrate_jump",
	"celebrate_rise": "celebrate_knees", "dodge_fast": "dodge", "fall_up": "fall_up", "fall_light_up": "fall_light_up", "fall_back_up": "fall_back_up"}


static func movements() -> Array[String]:
	var all: Array[String] = []
	for clip: String in Config.get_value("body", "model_clips", {}):
		all.append(clip)
	return all


## The situation that shows this recorded movement.
static func of(clip: String) -> String:
	return STRIDES.get(clip, "only_" + clip)


static func everything() -> Dictionary:
	var all := MoveFilmCases.every()
	for clip in movements():
		if not STRIDES.has(clip):
			all["only_" + clip] = {"play": "_only", "act": [ACTS.get(clip, clip), clip], "frames": 150, "skip": 10, "free": true,
				"cast": {"A": MotionLabCases._at(KEEPER if clip in ["keeper_ready", "throw", "throw_far", "kick_keeper", "dive", "catch", "scoop", "place"] else TEO, 0.0, 0.0)}}
	all["walk_stop"] = {"play": "_walk_stop", "frames": 140, "skip": 40, "free": true, "cast": {"A": MotionLabCases._at(TEO, -4.0, 0.0)}}
	all["keeper_ready"] = {"play": "_stand", "frames": 140, "skip": 10, "free": true, "cast": {"A": MotionLabCases._at(KEEPER, 18.5, 0.0, Vector3.LEFT)}}
	return all


func _walk_stop(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	cast["A"].intent.move = Vector3.RIGHT if i < 90 else Vector3.ZERO
	cast["A"].intent.walk = true


## One recorded movement alone, standing.
func _only(cast: Dictionary, _ctx: MatchContext, i: int) -> void:
	if i == 25:
		cast["A"].animate(act[0], 1.0, 0.0, 0.0, act[1])
