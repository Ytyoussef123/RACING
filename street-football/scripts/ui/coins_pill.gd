class_name CoinsPill
extends PanelContainer
## The player's coins in a glass pill. refresh() after spending or earning.

var _amount: Label


func _init() -> void:
	theme_type_variation = "PillPanel"
	size_flags_vertical = SIZE_SHRINK_CENTER
	custom_minimum_size.y = UiBuild.ROUND_SIZE
	var row := UiBuild.hbox(16)
	add_child(row)
	var coin := UiBuild.coin()
	coin.custom_minimum_size.x += 20.0
	row.add_child(coin)
	_amount = UiBuild.plain("", "button")
	row.add_child(_amount)
	row.add_child(Control.new())
	refresh()


func refresh() -> void:
	_amount.text = str(SaveGame.coins)
