class_name PlayerTag
extends RefCounted
## Places the human's player's name tag and power bar over him on the screen (look only).

## Height above the player's feet where the shot power bar is drawn.
const POWER_BAR_HEIGHT := 2.6
## Height above the player's head where his name tag is drawn.
const TAG_HEIGHT_OFFSET := 0.25


## `part`: how far through the game's last step the picture is (0..1).
static func update(hud: MatchHud, camera: MatchCamera, player: Player, part: float) -> void:
	if player == null:
		hud.update_power(0.0, false, Vector2.ZERO)
		hud.update_player_tag("", 0.0, false, Vector2.ZERO)
		return
	var feet := player.shown_position(part)
	var bar_point := feet + Vector3(0.0, POWER_BAR_HEIGHT, 0.0)
	hud.update_power(player.handling.bar_value(), player.handling.bar_shown() and not camera.is_position_behind(bar_point),
		camera.unproject_position(bar_point))
	var tag_point := feet + Vector3(0.0, player.height + TAG_HEIGHT_OFFSET, 0.0)
	hud.update_player_tag(_text(player), player.energy, not camera.is_position_behind(tag_point),
		camera.unproject_position(tag_point))


## "7  T. Varmanetti  86": shirt number, name, overall in the current role.
static func _text(player: Player) -> String:
	if player.profile == null:
		return ""
	var tag := "%d  %s  %d" % [player.number, player.display_name, Ratings.overall(player.profile, player.role)]
	return tag + "  " + TranslationServer.translate("HUD_HANDS") if player.ball_in_hands else tag
