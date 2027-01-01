extends "res://tests/sweep.gd"
func _ready() -> void:
	_opt["from"] = "40"; _opt["to"] = "60"; _opt["foot"] = "right"; _opt["case"] = ""
	_read_options()
	set_process(false)
	_list = SweepCases.sweep()
	for name: String in str(_opt["case"]).split(","):
		_opt["body"] = "man_0"
		_opt["who"] = SweepCases.about_sweep(name)
		open(name)
		print("== ", name)
		for i in range(int(_opt["from"]), int(_opt["to"])):
			var t := "%d %s " % [i, tape.facts[i]["move"]]
			for f in 2:
				var m: Dictionary = tape.feet[i][f]
				var s: Array = tape.facts[i]["soles"][f]
				var w: Array = tape.facts[i - 1]["soles"][f]
				t += "| %s %s sl %.1f dr %.2f h %.3f b %.3f t %.3f v %.1f %.1f %.1f " % ["LR"[f], "AIR lan STA SLI".split(" ")[m["state"]], m["slide"], m["drift"], s[0].y - tape.floor_at, s[1].y - tape.floor_at, s[2].y - tape.floor_at, (s[0] - w[0]).slide(Vector3.UP).length() * 60, (s[1] - w[1]).slide(Vector3.UP).length() * 60, (s[2] - w[2]).slide(Vector3.UP).length() * 60]
			print("SOL ", t)
	get_tree().quit()
