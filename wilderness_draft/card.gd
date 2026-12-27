extends Button
const Cards = preload("res://cards.gd")
const EDGE := [Color("8a5a2b"), Color("8d949c"), Color("3f7fd1"), Color("3da45a"), Color("9b4fc0"), Color("d8362c")]
const INK := Color("2a1c0e")
const ZOOM := 3.0
var zoom := 1.0
var popup: CanvasLayer
var drag_act: Array = []  # set on bank cards, which can be dragged
signal released(at: Vector2, act: Array)
signal drag_changed(active: bool)
static var dragging := false
var held := false
var press_at := Vector2.ZERO
var ghost  # the small copy that follows the mouse
var id := ""
var stamp := ""
var sprite: Texture2D  # held here so it stays in memory while the card is drawn

func setup(card_id: String) -> void:
	id = card_id
	var path := "res://art/%s.png" % id
	if ResourceLoader.exists(path):
		sprite = load(path)
	custom_minimum_size = Vector2(145, 196) * zoom
	var tier: int = Cards.DB[id].get("tier", 1)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("f0e0b8") if state == "hover" else Color("dcc797")
		box.border_color = Color("ffd85a") if state == "hover" else EDGE[tier - 1]
		box.set_border_width_all(int(5 * zoom))
		box.set_corner_radius_all(int(10 * zoom))
		add_theme_stylebox_override(state, box)

func _ready() -> void:
	if zoom != 1.0:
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
	if dragging:
		return
	popup = CanvasLayer.new()
	popup.layer = 5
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
	if drag_act.is_empty():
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

# Text is drawn at its real size so the preview stays sharp.
func _line(y: float, text: String, font_size: int, color := INK) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(4, y) * zoom, text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 8 * zoom, int(font_size * zoom), color)

func _draw() -> void:
	var lines := Cards.describe(id).split("\n")
	_line(19, lines[0], 11)
	draw_rect(Rect2(Vector2(10, 26) * zoom, Vector2(size.x - 20 * zoom, 74 * zoom)), Color("4b4238"))
	draw_set_transform(Vector2(size.x / 2, 63 * zoom), 0.0, Vector2(zoom, zoom))
	_art(Vector2.ZERO)
	draw_set_transform(Vector2.ZERO)
	for i in range(1, lines.size()):
		_line(100 + i * 14, lines[i], 11)
	if disabled:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.25))
	if stamp != "":
		draw_rect(Rect2(0, 50 * zoom, size.x, 26 * zoom), Color("8b1a1a"))
		_line(68, stamp, 13, Color.WHITE)

func _shape(c: Vector2, points: Array, color: Color) -> void:
	var moved := PackedVector2Array()
	for p in points:
		moved.append(c + p)
	draw_colored_polygon(moved, color)

# Cards with a sprite in art/ use it. Everything else is a placeholder icon.
func _art(c: Vector2) -> void:
	if sprite:
		var s := sprite.get_size() * minf(121.0 / sprite.get_width(), 70.0 / sprite.get_height())
		draw_texture_rect(sprite, Rect2(c - s / 2, s), false)
		return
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
