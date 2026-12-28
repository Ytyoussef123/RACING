class_name ConfigTry
extends RefCounted
## Tests only: other numbers than those of data/config for one run, to compare them:
##   -- try=player.sprint_speed:6.5,player.run_speed:4.0,ai.difficulties.normal.speed_factor:0.9
## Call it before the match is made.


static func apply(args: PackedStringArray) -> void:
	for arg in args:
		if not arg.begins_with("try="):
			continue
		for one in arg.substr(4).split(",", false):
			var pair := one.split(":")
			var path := pair[0].split(".")
			var place: Dictionary = Config.get_section(path[0])
			for i in range(1, path.size() - 1):
				place = place.get(path[i], {})
			if not place.has(path[-1]):
				push_error("ConfigTry: no %s" % pair[0])
				continue
			print("TRY %s: %s -> %s" % [pair[0], str(place[path[-1]]), pair[1]])
			place[path[-1]] = float(pair[1])


## Any size of the pitch for one run (a court that is smaller in its file stays smaller).
static func pitch(length: float, width: float) -> void:
	(Config.get_section("match")["pitch_sizes"] as Dictionary)["try"] = [length, width]
	Settings.pitch_size = "try"
