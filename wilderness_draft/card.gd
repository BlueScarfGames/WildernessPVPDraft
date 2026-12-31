extends Button
const Cards = preload("res://cards.gd")
const EDGE := [Color("8a5a2b"), Color("8d949c"), Color("3f7fd1"), Color("3da45a"), Color("9b4fc0"), Color("d8362c")]
const INK := Color("2a1c0e")
const ZOOM := 3.0
const BASE := Vector2(156, 217)
var zoom := 1.0
var no_preview := false
var popup: CanvasLayer
var drag_act: Array = []  # set on bank cards, which can be dragged
signal released(at: Vector2, act: Array)
signal drag_changed(active: bool)
static var dragging := false
static var view_only := false
static var locked := false  # true while a full-screen choice is open
var held := false
var press_at := Vector2.ZERO
var ghost  # the small copy that follows the mouse
var id := ""
var stamp := ""
var frame: Texture2D
var sprite: Texture2D  # held here so it stays in memory while the card is drawn

func setup(card_id: String) -> void:
	id = card_id
	var path := "res://art/%s.png" % id
	if ResourceLoader.exists(path):
		sprite = load(path)
	frame = load("res://art/frame_%d.png" % int(Cards.DB[id].get("tier", 1)))
	custom_minimum_size = BASE * zoom
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())

func _ready() -> void:
	if no_preview or zoom >= ZOOM:
		return
	mouse_entered.connect(_show_preview)
	mouse_exited.connect(_hide_preview)
	# Cards get rebuilt during a match: reopen if the mouse is already here.
	await get_tree().process_frame
	await get_tree().process_frame
	if is_visible_in_tree() and get_global_rect().has_point(get_global_mouse_position()):
		_show_preview()

# A click-through copy on the far side of the screen, so it never covers
# the card you are on or its neighbours, and never blocks the mouse.
func _show_preview() -> void:
	_hide_preview()
	if dragging or locked:
		return
	popup = CanvasLayer.new()
	popup.layer = 5
	popup.add_to_group("card_previews")
	add_child(popup)
	var big = get_script().new()
	big.zoom = ZOOM
	big.setup(id)
	big.stamp = stamp
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.add_child(big)
	var screen := get_viewport_rect().size
	var mine := get_global_rect()
	var large: Vector2 = big.custom_minimum_size
	big.size = large
	var x := screen.x - large.x - 8 if mine.get_center().x < screen.x / 2 else 8.0
	var y := clampf(mine.get_center().y - large.y / 2, 8.0, screen.y - large.y - 8)
	big.position = Vector2(x, y)

func _hide_preview() -> void:
	if is_instance_valid(popup):
		popup.queue_free()
	popup = null

# Bank cards handle their own mouse: a short press is a click, moving drags.
func _gui_input(event: InputEvent) -> void:
	if drag_act.is_empty() or view_only:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			held = true
			press_at = get_global_mouse_position()
		elif held:
			held = false
			if ghost:
				_end_drag()
				released.emit(get_global_mouse_position(), drag_act)
			elif get_global_rect().has_point(get_global_mouse_position()):
				pressed.emit()
	elif event is InputEventMouseMotion and held:
		if not ghost and get_global_mouse_position().distance_to(press_at) > 12.0:
			_start_drag()
		if ghost:
			ghost.position = get_global_mouse_position() - ghost.size / 2

func _start_drag() -> void:
	_hide_preview()
	dragging = true
	drag_changed.emit(true)
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	ghost = get_script().new()
	ghost.zoom = 0.75
	ghost.no_preview = true
	ghost.setup(id)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ghost)
	ghost.size = ghost.custom_minimum_size

func _end_drag() -> void:
	ghost.get_parent().queue_free()
	ghost = null
	dragging = false
	drag_changed.emit(false)

func _exit_tree() -> void:
	if ghost:  # the screen changed in the middle of a drag
		_end_drag()

# A part of the frame, given as fractions of the card.
func _area(x1: float, y1: float, x2: float, y2: float) -> Rect2:
	var whole := BASE * zoom
	return Rect2(whole * Vector2(x1, y1), whole * Vector2(x2 - x1, y2 - y1))

# The largest font size (before zoom) at which the text fits the box.
func _fit(text: String, box: Rect2, largest: int) -> int:
	var font := ThemeDB.fallback_font
	for points in range(largest, 5, -1):
		var used := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, int(points * zoom))
		if used.y <= box.size.y and used.x <= box.size.x + 1.0:
			return points
	return 5

func _write(text: String, box: Rect2, points: int, color := INK) -> void:
	var font := ThemeDB.fallback_font
	var font_size := int(points * zoom)
	var used := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, font_size)
	var top := box.position.y + maxf(0.0, (box.size.y - used.y) / 2.0)
	draw_multiline_string(font, Vector2(box.position.x, top + font.get_ascent(font_size)), text, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, font_size, -1, color)

# Height of the middle of the header banner at x, both as fractions of the card.
func _banner_y(x: float) -> float:
	return 0.119 + 0.34 * (x - 0.52) * (x - 0.52)

# Draws the name letter by letter along the banner, shrinking long names to fit.
func _curved_name(text: String) -> void:
	var font := ThemeDB.fallback_font
	var whole := BASE * zoom
	var room := whole.x * 0.55
	var font_size := int(12 * zoom)
	while font_size > int(5 * zoom) and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > room:
		font_size -= 1
	var x := whole.x * 0.557 - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / 2.0
	var drop := (font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
	for letter in text:
		var width := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var fx := (x + width / 2.0) / whole.x
		var angle := atan(0.68 * (fx - 0.52) * whole.y / whole.x)
		draw_set_transform(Vector2(x + width / 2.0, _banner_y(fx) * whole.y), angle)
		draw_string(font, Vector2(-width / 2.0, drop), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)
		x += width
	draw_set_transform(Vector2.ZERO)

# The card's Power level, on the pile of gold.
func _power_number(tint: Color) -> void:
	var bold := FontVariation.new()
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.8
	var number := str(Cards.DB[id].get("tier", 1))
	var font_size := int(30 * zoom)
	var width := bold.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var at := BASE * zoom * Vector2(0.135, 0.15) + Vector2(-width / 2.0, bold.get_ascent(font_size) * 0.36)
	draw_string_outline(bold, at, number, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, int(7 * zoom), Color.BLACK * tint)
	draw_string(bold, at, number, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)

func _draw() -> void:
	var tint := Color(0.62, 0.62, 0.62) if disabled else Color.WHITE
	draw_texture_rect(frame, Rect2(Vector2.ZERO, BASE * zoom), false, tint)
	# The artist's boxes: picture and description. The name follows the header.
	var picture := _area(0.229, 0.186, 0.858, 0.583)
	var text_box := _area(0.215, 0.685, 0.835, 0.897)
	var lines := Cards.describe(id).split("\n")
	_curved_name(lines[0])
	_power_number(tint)
	if sprite:
		var fit := sprite.get_size() * minf(picture.size.x * 0.92 / sprite.get_width(), picture.size.y * 0.92 / sprite.get_height())
		draw_texture_rect(sprite, Rect2(picture.get_center() - fit / 2, fit), false, tint)
	else:
		draw_set_transform(picture.get_center(), 0.0, Vector2(zoom, zoom) * 1.2)
		_art(Vector2.ZERO)
		draw_set_transform(Vector2.ZERO)
	# One stat per line if that reads well, otherwise run them together.
	var body := "\n".join(lines.slice(1))
	var packed := ", ".join(lines.slice(1))
	var points := _fit(body, text_box, 12)
	if points < 9 and _fit(packed, text_box, 12) > points:
		body = packed
		points = _fit(packed, text_box, 12)
	_write(body, text_box, points)
	if stamp != "":
		var band := _area(0.1, 0.32, 0.95, 0.45)
		draw_rect(band, Color("8b1a1a"))
		_write(stamp, band, _fit(stamp, band, 12), Color.WHITE)

func _shape(c: Vector2, points: Array, color: Color) -> void:
	var moved := PackedVector2Array()
	for p in points:
		moved.append(c + p)
	draw_colored_polygon(moved, color)

# Cards with a sprite in art/ use it. Everything else is a placeholder icon.
func _art(c: Vector2) -> void:
	var title: String = Cards.DB[id]["name"]
	var metal: Color = EDGE[int(Cards.DB[id].get("tier", 1)) - 1].lightened(0.25)
	var wood := Color("9a6b3a")
	if title.ends_with(" Ring"):
		draw_arc(c + Vector2(0, 6), 22, 0.0, TAU, 32, metal, 8)
		draw_circle(c + Vector2(0, -18), 9, Color("e0445c"))
	elif "Shield" in title:
		_shape(c, [Vector2(-24, -28), Vector2(24, -28), Vector2(22, 6), Vector2(0, 30), Vector2(-22, 6)], metal)
		draw_circle(c + Vector2(0, -4), 8, wood)
	elif "Pickaxe" in title:
		draw_line(c + Vector2(-16, 28), c + Vector2(10, -14), wood, 7)
		draw_arc(c + Vector2(-6, 8), 34, -1.9, 0.1, 20, metal, 8)
	elif "Bow" in title or "Ballista" in title:
		draw_arc(c + Vector2(-10, 0), 30, -1.2, 1.2, 20, wood, 6)
		draw_line(c + Vector2(1, -28), c + Vector2(1, 28), Color.WHITE, 1)
		draw_line(c + Vector2(-22, 0), c + Vector2(32, 0), metal, 3)
	elif "Sword" in title or "Dagger" in title:
		draw_line(c + Vector2(-12, 14), c + Vector2(24, -26), metal, 9)
		draw_line(c + Vector2(-22, 6), c + Vector2(-2, 24), wood, 6)
		draw_line(c + Vector2(-13, 16), c + Vector2(-26, 30), wood, 7)
	elif "Staff" in title or "staff" in title:
		draw_line(c + Vector2(-20, 30), c + Vector2(14, -18), wood, 6)
		draw_circle(c + Vector2(17, -22), 10, Color("5ad1ff"))
	elif "Armor" in title or "Torso" in title or "Hood" in title or "Helm" in title or "Cape" in title:
		_shape(c, [Vector2(-30, -20), Vector2(-10, -28), Vector2(10, -28), Vector2(30, -20), Vector2(22, -4), Vector2(16, -8), Vector2(18, 28), Vector2(-18, 28), Vector2(-16, -8), Vector2(-22, -4)], metal)
	else:  # spells and items
		draw_circle(c, 26, Color(metal, 0.35))
		draw_circle(c, 15, metal)
		draw_circle(c + Vector2(-5, -5), 5, Color.WHITE)
