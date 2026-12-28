extends MenuScreen
## Shop: sign free agents and unlock courts with coins, on two pages (players, courts). A tap on a
## player opens his statistics. Signed players join My Crew's bench.

const PLAYER_TILE := Vector2(412.0, 690.0)
const COURT_TILE := Vector2(540.0, 690.0)
const GAP := 28

var _player_card: PlayerCard
var _players_box: HBoxContainer
var _courts_box: HBoxContainer
var _from := ""


func _ready() -> void:
	_from = MatchSetup.shop_from
	MatchSetup.shop_from = ""
	build_frame("MENU_SHOP")
	top_bar.add_child(UiBuild.segments("Page", [["players", "SHOP_PLAYERS"], ["courts", "SHOP_COURTS"]], "players", _show_page))
	add_coins()
	_players_box = _page()
	_courts_box = _page()
	_player_card = PlayerCard.new()
	add_child(_player_card)
	_show_page("players")
	_refresh()


func go_back() -> void:
	if _player_card.visible:
		_player_card.hide()
		return
	Screens.go(_from if not _from.is_empty() else "main_menu")


## A row of goods that scrolls sideways.
func _page() -> HBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	content.add_child(scroll)
	var row := UiBuild.hbox(GAP)
	scroll.add_child(row)
	return row


func _show_page(id: String) -> void:
	(_players_box.get_parent() as Control).visible = id == "players"
	(_courts_box.get_parent() as Control).visible = id == "courts"


func _refresh() -> void:
	coins_pill.refresh()
	for box: Container in [_players_box, _courts_box]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	var agents: Array[PlayerProfile] = []
	for player_id in Roster.free_agent_ids():
		if not SaveGame.owned.has(player_id):
			agents.append(Roster.player(player_id))
	agents.sort_custom(func(a: PlayerProfile, b: PlayerProfile) -> bool: return Ratings.best_overall(a) > Ratings.best_overall(b))
	for profile in agents:
		var tile := PlayerTile.new(profile, PLAYER_TILE)
		tile.pressed.connect(func() -> void: _player_card.show_player(profile, 0))
		_add_goods(_players_box, tile, "Buy_" + profile.id, SaveGame.player_price(profile), SaveGame.buy_player.bind(profile.id))
	for court_id in Config.get_value("match", "courts", []):
		var id := str(court_id)
		if SaveGame.court_unlocked(id):
			continue
		var court := CourtData.load_court(id, Settings.pitch_size)
		var tile := PictureTile.new(court.name_key, tr("COURT_SIZE_FMT") % [int(court.length), int(court.width)])
		tile.cover_picture = PlayerPictures.court(id)
		tile.custom_minimum_size = COURT_TILE
		tile.mouse_filter = MOUSE_FILTER_IGNORE
		_add_goods(_courts_box, tile, "Unlock_" + id, SaveGame.court_price(id), SaveGame.unlock_court.bind(id))
	for box: Container in [_players_box, _courts_box]:
		if box.get_child_count() == 0:
			box.add_child(UiBuild.label("SHOP_EMPTY", "body", "text_dim"))


func _add_goods(box: Container, tile: Control, button_name: String, price: int, buy: Callable) -> void:
	var goods := UiBuild.vbox(20)
	goods.add_child(tile)
	var button := UiBuild.price_button("", price, "")
	button.name = button_name
	UiBuild.set_payable(button, SaveGame.coins >= price)
	button.pressed.connect(func() -> void:
		buy.call()
		_refresh())
	goods.add_child(button)
	box.add_child(goods)
