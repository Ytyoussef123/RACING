class_name SaveReader
extends RefCounted
## What a saved game must hold before it is used, and the parts that are made again when they are missing (SaveGame).


## A crew with five starters, every one of them known and his own.
static func is_whole(d: Dictionary) -> bool:
	var read_owned := strings(d.get("owned", []))
	var read_starters := strings(d.get("starters", []))
	if read_owned.is_empty() or read_starters.size() != 5:
		return false
	for player_id in read_owned:
		if Roster.player_exists(player_id) == false:
			return false
	for player_id in read_starters:
		if not read_owned.has(player_id):
			return false
	return true


## The numbers of a new crew: 1 for the keeper, then 2 to 5.
static func first_shirts(starters: Array[String]) -> Dictionary:
	var shirts := {}
	var number := 2
	for player_id in starters:
		var p: PlayerProfile = Roster.player(player_id)
		if p != null and p.is_keeper() and not shirts.values().has(1):
			shirts[player_id] = 1
		else:
			shirts[player_id] = number
			number += 1
	return shirts


static func strings(values: Variant) -> Array[String]:
	var result: Array[String] = []
	if values is Array:
		for v in values:
			result.append(str(v))
	return result
