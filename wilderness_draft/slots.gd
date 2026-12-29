extends Control
# A row of card slots with a tag: the helmet for your hand, or "CARD BANK".
const WIDTH := 800.0
const HEIGHT := 207.0
const TAG := 34.0  # strip above the slots, so tags never cover card names
const GAP := 6.0
var count := 5
var is_bank := false

func setup(slot_count: int, bank: bool) -> void:
	count = slot_count
	is_bank = bank
	custom_minimum_size = Vector2(WIDTH, TAG + HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func slot_width() -> float:
	return minf(152.0, (WIDTH - GAP * (count - 1)) / count)

# Cards shrink only if the bank holds more than five.
func card_zoom() -> float:
	return (slot_width() - 12.0) / 156.0

func place(card: Control, i: int) -> void:
	var used := card.custom_minimum_size
	card.size = used
	card.position = Vector2(i * (slot_width() + GAP), TAG) + (Vector2(slot_width(), HEIGHT) - used) / 2.0

func _box(rect: Rect2, fill: Color, edge: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	draw_style_box(style, rect)

func _draw() -> void:
	var w := slot_width()
	for i in count:
		var x := i * (w + GAP)
		_box(Rect2(x, TAG, w, HEIGHT), Color("6c6a62") if is_bank else Color("7b7a73"), Color("17130f"))
		_box(Rect2(x + 7, TAG + 7, w - 14, HEIGHT - 14), Color(0, 0, 0, 0.18), Color(0, 0, 0, 0.25))
	var right := count * (w + GAP) - GAP
	if is_bank:
		var tag := Rect2(right - 160, 4, 156, TAG + 2)
		_box(tag, Color("7b7a73"), Color("17130f"))
		var font := ThemeDB.fallback_font
		var at := Vector2(tag.position.x, 30)
		draw_string_outline(font, at, "CARD BANK", HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 22, 6, Color("c9a227"))
		draw_string(font, at, "CARD BANK", HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 22, Color.WHITE)
	else:
		var x := right - 56
		_box(Rect2(x, 0, 48, TAG + 6), Color("7b7a73"), Color("17130f"))
		draw_circle(Vector2(x + 24, 7), 5, Color("e0445c"))  # plume
		var helm := PackedVector2Array()
		for p in [Vector2(10, 34), Vector2(11, 17), Vector2(16, 9), Vector2(24, 7), Vector2(32, 9), Vector2(37, 17), Vector2(38, 34), Vector2(30, 28), Vector2(24, 37), Vector2(18, 28)]:
			helm.append(Vector2(x, 0) + p)
		draw_colored_polygon(helm, Color("c9d1d9"))
		draw_polyline(PackedVector2Array([Vector2(x + 14, 19), Vector2(x + 24, 23), Vector2(x + 34, 19)]), Color("2a2f36"), 4)
		draw_line(Vector2(x + 24, 22), Vector2(x + 24, 34), Color("2a2f36"), 4)
