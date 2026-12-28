class_name TeamData
extends RefCounted
## One fictional street crew, loaded from res://data/teams/<id>.json: name, colors, home court
## and its players (player id + shirt number).

const TEAMS_DIR := "res://data/teams/"

var id: String = ""
var name: String = ""
var short_name: String = ""
var home_court: String = ""
var colors: Dictionary = {}
## Shirt pattern: a name of body.json -> kit_patterns.
var kit_pattern: String = "plain"
## Mark on the crew's badge (CrewCrest): crown, tower, bolt, star, paw, skull or sun.
var crest: String = "star"
## [{"id": player id, "number": shirt number}, ...]
var players: Array = []
## The formation for which `players` are in the order of its places, chosen by the person (My Crew).
## "" = nobody chose: SlotAssigner puts each one where he is strongest.
var placed_for: String = ""


static func load_team(team_id: String) -> TeamData:
	var team := TeamData.new()
	team.id = team_id
	var path := TEAMS_DIR + team_id + ".json"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("TeamData: cannot read %s" % path)
		return team
	var d: Dictionary = parsed
	team.name = str(d.get("name", team_id))
	team.short_name = str(d.get("short_name", team.name.substr(0, 3).to_upper()))
	team.home_court = str(d.get("home_court", ""))
	team.colors = d.get("colors", {})
	team.kit_pattern = str(d.get("kit_pattern", "plain"))
	team.crest = str(d.get("crest", "star"))
	team.players = d.get("players", [])
	return team


func color(key: String, fallback: Color) -> Color:
	if colors.has(key):
		return Color.html(str(colors[key]))
	return fallback


## Everything to dress a player: shirt, trim (second color), shorts, socks and pattern, for the
## first or alternate kit. Keepers wear one color with dark shorts.
func kit_style(alt: bool, keeper: bool) -> Dictionary:
	var prefix := "alt_" if alt else ""
	if keeper:
		var shirt := color(prefix + "keeper", Color.GRAY)
		var dark := shirt.get_luminance() < 0.12
		return {"shirt": shirt, "trim": Color.WHITE if dark else Color(0.06, 0.06, 0.08),
			"shorts": shirt.darkened(0.3) if dark else Color(0.07, 0.07, 0.09), "socks": shirt, "pattern": "plain"}
	var kit := color(prefix + "kit", Color.WHITE)
	return {"shirt": kit, "trim": color(prefix + "trim", Color.WHITE), "shorts": color(prefix + "shorts", kit.darkened(0.45)),
		"socks": color(prefix + "socks", kit), "pattern": kit_pattern}
