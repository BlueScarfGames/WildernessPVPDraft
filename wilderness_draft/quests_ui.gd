extends Control
# Quest pages on the bank counters, hover review, and the offer screen.
const Quests = preload("res://quests.gd")
const CardView = preload("res://card.gd")
const SPOTS := [Rect2(74, 213, 58, 68), Rect2(215, 213, 58, 68)]
signal chosen(ids: Array)
signal blocked(on: bool)
var concealed := false
var hider: Button
var quests: Array = []
var offer: Array = []
var forced := false
var picked: Array = []
var hovered := -1
var accept: Button
var skip: Button
var page: Texture2D
var blocker: Control  # the Marketplace window, which should cover the pages

func _ready() -> void:
	page = load("res://art/quest_page.png")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hider = _button("Hide", 130, _toggle)
	accept = _button("Accept", 515, func(): chosen.emit(picked.duplicate()))
	skip = _button("Skip", 901, func(): chosen.emit([]))
	visibility_changed.connect(func():
		if not visible:
			CardView.locked = false
			CardView.view_only = false
			blocked.emit(false))

func _button(text: String, x: float, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = Vector2(x, 744)
	b.size = Vector2(260, 92)
	b.add_theme_font_size_override("font_size", 34)
	b.pressed.connect(action)
	add_child(b)
	return b

func update(mine: Array, offered: Array, must: bool) -> void:
	if offered != offer:
		picked.clear()
	quests = mine
	offer = offered
	forced = must
	_refresh()

func _refresh() -> void:
	var open := not offer.is_empty()
	if not open:
		concealed = false
	var showing := open and not concealed
	mouse_filter = Control.MOUSE_FILTER_STOP if showing else Control.MOUSE_FILTER_IGNORE
	accept.visible = showing
	skip.visible = showing and not forced
	hider.visible = open
	hider.text = "Unhide" if concealed else "Hide"
	accept.disabled = picked.is_empty() or (forced and picked.size() < 2)
	CardView.locked = showing  # no card previews over the quest pages
	CardView.view_only = open  # look, but don't touch, until a choice is made
	blocked.emit(open)
	if showing:
		get_tree().call_group("card_previews", "queue_free")
	queue_redraw()

func _toggle() -> void:
	concealed = not concealed
	_refresh()

func _card_at(i: int) -> Rect2:
	return Rect2(23 + i * 431, 247, 386, 466)

func _gui_input(event: InputEvent) -> void:
	if offer.is_empty() or not (event is InputEventMouseButton and event.pressed):
		return
	for i in offer.size():
		if _card_at(i).has_point(event.position):
			var id: String = offer[i]
			if id in picked:
				picked.erase(id)
			elif picked.size() < 2 - quests.size():
				picked.append(id)
			_refresh()

func _process(_delta: float) -> void:
	var at := get_local_mouse_position()
	var now := -1
	for i in quests.size():
		if SPOTS[i].grow(14).has_point(at):
			now = i
	hovered = now
	queue_redraw()

func _write(text: String, y: float, box: Rect2, font_size: int) -> float:
	var font := ThemeDB.fallback_font
	var at := Vector2(box.position.x + 34, y + font.get_ascent(font_size))
	var width := box.size.x - 68
	draw_multiline_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, -1, 8, Color.BLACK)
	draw_multiline_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size)
	return y + font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size).y

func _page(id: String, box: Rect2, progress := "") -> void:
	var q: Array = Quests.DB[id]
	draw_texture_rect(page, box, false)
	var y := _write(q[1], box.position.y + 36, box, 26) + 18
	y = _write(q[2], y, box, 24) + 22
	y = _write("REWARD:\n" + q[3], y, box, 24) + 12
	if progress != "":
		_write(progress, y, box, 22)

func _draw() -> void:
	if offer.is_empty() and blocker and blocker.visible:
		return
	var font := ThemeDB.fallback_font
	for i in 2:
		var spot: Rect2 = SPOTS[i]
		draw_texture_rect(page, spot, false)
		var c := Vector2(spot.end.x + 1, spot.position.y - 1)
		if i >= quests.size():
			draw_circle(c, 19, Color.BLACK)
			draw_circle(c, 16, Color("f0e8da"))
			for d in [-8, 0, 8]:
				draw_circle(c + Vector2(d, 0), 3, Color.BLACK)
		elif quests[i].done:
			draw_circle(c, 19, Color("5ee06a"))
			draw_polyline(PackedVector2Array([c + Vector2(-9, 0), c + Vector2(-3, 7), c + Vector2(10, -7)]), Color.WHITE, 5)
		else:
			draw_circle(c, 19, Color("ff3b3b"))
			draw_line(c + Vector2(-8, -8), c + Vector2(8, 8), Color.WHITE, 5)
			draw_line(c + Vector2(8, -8), c + Vector2(-8, 8), Color.WHITE, 5)
	if not offer.is_empty() and not concealed:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.82))
		var title := "I have a Quest for You!"
		draw_string_outline(font, Vector2(0, 120), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 68, 12, Color.BLACK)
		draw_string(font, Vector2(0, 120), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 68)
		draw_string(font, Vector2(0, 190), "Click to select%s" % (" two quests" if forced else " (two quests per game)"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 24)
		for i in offer.size():
			_page(offer[i], _card_at(i))
			if offer[i] in picked:
				draw_rect(_card_at(i), Color("ffd85a"), false, 8)
	elif hovered >= 0 and hovered < quests.size():
		var q: Dictionary = quests[hovered]
		var state: String = "Complete!" if q.done else "Progress: %d/%d" % [q.n, Quests.DB[q.id][5]]
		_page(q.id, Rect2(150, 290, 386, 466), state)
