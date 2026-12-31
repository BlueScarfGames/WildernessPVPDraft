extends Control
# Sell slot, Marketplace button and the Marketplace window (bank phase only).
const Cards = preload("res://cards.gd")
const CardView = preload("res://card.gd")
const GOLD := Color("e8c04a")
signal buy(index: int, id: String)
signal ready_pressed
var sell: PanelContainer
var window: PanelContainer
var grid: GridContainer
var market: Array = []
var gold := 0
var sold := false
var buttons: Array = []
var full := false
var heading: Label
var sell_text: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var done := _button("Ready", func(): ready_pressed.emit())
	done.position = Vector2(830, 420)
	done.size = Vector2(210, 62)
	add_child(done)
	buttons.append(done)
	var open := _button("Marketplace", _open)
	open.position = Vector2(830, 500)
	open.size = Vector2(210, 52)
	add_child(open)
	buttons.append(open)
	sell = _stone()
	sell.position = Vector2(830, 562)
	sell.size = Vector2(210, 290)
	sell_text = _label("", 22)
	sell.add_child(sell_text)
	add_child(sell)
	window = _stone()
	window.position = Vector2(70, 100)
	window.size = Vector2(970, 700)
	add_child(window)
	var column := VBoxContainer.new()
	window.add_child(column)
	heading = _label("", 22)
	column.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	column.add_child(_button("Close", window.hide))
	window.hide()

func _open() -> void:
	window.show()
	_fill()

func _stone() -> PanelContainer:
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("463c30")
	box.border_color = Color("7a6a50")
	box.set_border_width_all(5)
	box.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", box)
	return panel

func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", GOLD)
	return label

func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 22)
	button.pressed.connect(action)
	return button

func update(new_market: Array, new_gold: int, has_sold: bool, is_full := false) -> void:
	full = is_full
	heading.text = "Your 10 card slots are full. Sell or portal a card to buy." if full else "Shown below is a summary of your offers."
	sold = has_sold
	sell_text.text = "Sold!\n\nOne sale per\nbank phase" if sold else "Sell\n\nDrag a card here\nfor Gold equal\nto its Power"
	sell.modulate = Color(0.55, 0.55, 0.55) if sold else Color.WHITE
	market = new_market
	gold = new_gold
	if window.visible:
		_fill()

func set_blocked(on: bool) -> void:
	for button in buttons:
		button.disabled = on
	if on:
		window.hide()

func is_over_sell(at: Vector2) -> bool:
	return visible and not window.visible and sell.get_global_rect().has_point(at)

func _fill() -> void:
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	for slot in maxi(6, market.size()):
		var i := market.size() - 1 - slot  # newest offers first
		var cell := _stone()
		cell.custom_minimum_size = Vector2(300, 260)
		grid.add_child(cell)
		var column := VBoxContainer.new()
		cell.add_child(column)
		column.add_child(_label("Buy", 20))
		if i < 0:
			continue
		var id: String = market[i]
		var price: int = Cards.DB[id].get("tier", 1)
		var line := HBoxContainer.new()
		column.add_child(line)
		var card := CardView.new()
		card.setup(id)
		card.disabled = full or gold < price
		card.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		card.pressed.connect(func(): buy.emit(i, id))
		line.add_child(card)
		var text := _label("%s\n\n%d Gold" % [Cards.DB[id]["name"], price], 17)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.autowrap_mode = TextServer.AUTOWRAP_WORD
		line.add_child(text)
