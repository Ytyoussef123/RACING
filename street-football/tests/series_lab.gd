extends "res://tests/motion_lab.gd"
## Series lab: several movements in a row, by several players, with the real game code (a pass, its
## control, a run, a cross, its control...), written to a JSON file for the "Séries" part of the 3D
## page (see docs/features/motion-series.md). What is looked at is how one movement leads to the next.
##
##   godot --headless --path . res://tests/series_lab.tscn -- out=/tmp/series.json [only=a,b] [seed=N]
##
## A series is played with other seeds until every one of its steps has happened, in order. Then
## the links are measured (LINK lines): the largest jump of a bone from one
## picture to the next.

## Seconds kept after the last step.
const TAIL := 1.1

var _series: SeriesLabCases = SeriesLabCases.new()


func _ready() -> void:
	var options := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		if parts.size() == 2:
			options[parts[0]] = parts[1]
	var only: PackedStringArray = str(options.get("only", "")).split(",", false)
	var out := {"fps": 60 / EVERY, "bones": [], "looks": {}, "cases": {}}
	var failures := 0
	_cases = _series
	for name: String in SeriesLabCases.SERIES:
		if not only.is_empty() and not only.has(name):
			continue
		var setup: Dictionary = SeriesLabCases.SERIES[name]
		var record := {}
		var first := int(options.get("seed", 1))
		var tried := ""
		for number in range(first, first + (1 if options.has("seed") else MAX_SEEDS)):
			_series.start(_ctx)
			record = _play(setup, number, out)
			var seen := _series.marks.map(func(m: Array) -> String: return str(m[1]))
			if seen == setup["steps"]:
				record["seed"] = number
				break
			tried = "seed %d: %s" % [number, _series.marks]
			record = {}
		if record.is_empty():
			failures += 1
			print("LAB %s: never complete; last %s" % [name, tried])
			continue
		_finish(record, int(setup.get("skip", 0)))
		out["cases"][name] = record
		print("LAB %s: seed %d, %s" % [name, record["seed"], record["events"]])
		_measure(record, out["bones"])
	var file := FileAccess.open(str(options.get("out", "user://series_lab.json")), FileAccess.WRITE)
	file.store_string(JSON.stringify(out))
	file.close()
	print("SERIES LAB DONE: %d failure(s)" % failures)
	get_tree().quit(1 if failures > 0 else 0)


## The steps become the events of the page; what comes long after the last one is cut.
func _finish(record: Dictionary, skip: int) -> void:
	record["events"] = _series.marks.map(func(m: Array) -> Array: return [snappedf((int(m[0]) - skip) * DT, 0.01), m[1], m[2]])
	var keep := int((float(record["events"][-1][0]) + TAIL) * 60.0 / EVERY)
	record["ball"] = (record["ball"] as Array).slice(0, keep)
	for one: Dictionary in record["cast"].values():
		for part in ["at", "turn", "hips", "bones"]:
			one[part] = (one[part] as Array).slice(0, keep)


## Prints, for each step, the worst jump of a bone around it.
func _measure(record: Dictionary, names: Array) -> void:
	for event: Array in record["events"]:
		var one: Dictionary = record["cast"][event[2]]
		var middle := int(float(event[0]) * 60.0 / EVERY)
		var worst := 0.0
		var where := ""
		for f in range(maxi(1, middle - 12), mini((one["bones"] as Array).size(), middle + 18)):
			for bone in range(names.size()):
				var a := _turn_of(one["bones"][f - 1], bone)
				var b := _turn_of(one["bones"][f], bone)
				var turned := rad_to_deg(a.angle_to(b))
				if turned > worst:
					worst = turned
					where = "%s at %.2f" % [names[bone], f * float(EVERY) / 60.0]
		print("LINK %.2f %s %s: worst jump %.0f degrees (%s)" % [event[0], event[1], event[2], worst, where])


static func _turn_of(bones: Array, bone: int) -> Quaternion:
	return Quaternion(bones[bone * 4], bones[bone * 4 + 1], bones[bone * 4 + 2], bones[bone * 4 + 3]).normalized()
