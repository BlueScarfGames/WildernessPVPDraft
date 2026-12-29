extends Control
# Main menu. To use real art, add these files (no code changes needed):
#   art/menu_bg.png     full-screen background
#   art/title_logo.png  the Wilderness Draft logo
const DISCORD := "https://discord.gg/PtJju5pkuJ"
signal solo_pressed
signal multi_pressed
signal cards_pressed
var background: Texture2D
var message: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	if ResourceLoader.exists("res://art/menu_bg.png"):
		background = load("res://art/menu_bg.png")
	var column := VBoxContainer.new()
	column.position = Vector2(80, 70)
	column.custom_minimum_size = Vector2(480, 0)
	column.add_theme_constant_override("separation", 16)
	add_child(column)
	if ResourceLoader.exists("res://art/title_logo.png"):
		var logo := TextureRect.new()
		logo.texture = load("res://art/title_logo.png")
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.custom_minimum_size = Vector2(480, 260)
		column.add_child(logo)
	else:
		_title(column, "WILDERNESS", 68, Color("ffd85a"))
		_title(column, "DRAFT", 92, Color("d8362c"))
		_title(column, "The PVP Card Game", 24, Color("f0e0b8"))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 80)
	column.add_child(gap)
	_button(column, "Singleplayer", func(): solo_pressed.emit())
	_button(column, "Multiplayer", func(): multi_pressed.emit())
	_button(column, "All Cards", func(): cards_pressed.emit())
	_button(column, "Community", func(): OS.shell_open(DISCORD))
	_how_to_play()
	message = Label.new()
	message.add_theme_font_size_override("font_size", 20)
	message.add_theme_color_override("font_outline_color", Color.BLACK)
	message.add_theme_constant_override("outline_size", 6)
	column.add_child(message)

# A button on the right that opens the guide graphic over the menu.
func _how_to_play() -> void:
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.92)
	_button(self, "How to Play", overlay.show)
	var button: Button = get_child(get_child_count() - 1)
	button.position = Vector2(880, 500)
	button.size = Vector2(300, 68)
	add_child(overlay)  # added after the button so it covers it
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var graphic := TextureRect.new()
	graphic.texture = load("res://art/how_to_play.png")
	graphic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	graphic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	graphic.position = Vector2(0, 80)
	graphic.size = Vector2(1280, 720)
	overlay.add_child(graphic)
	_button(overlay, "X", overlay.hide)
	var close: Button = overlay.get_child(overlay.get_child_count() - 1)
	close.position = Vector2(1200, 8)
	close.custom_minimum_size = Vector2(68, 68)  # must shrink before resizing
	close.size = Vector2(68, 68)
	overlay.hide()
	visibility_changed.connect(overlay.hide)

func _title(parent: Node, text: String, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("1c1008"))
	label.add_theme_constant_override("outline_size", 16)
	parent.add_child(label)

func _button(parent: Node, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(300, 68)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 28)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("5a3a1e") if state == "hover" else Color("241c18")
		box.border_color = Color("ffd85a") if state == "hover" else Color("8a6a46")
		box.set_border_width_all(3)
		box.set_corner_radius_all(6)
		if state == "focus":
			box.draw_center = false
		button.add_theme_stylebox_override(state, box)
	button.pressed.connect(action)
	parent.add_child(button)

func _shape(points: Array, color: Color) -> void:
	var scaled := PackedVector2Array()
	for p in points:
		scaled.append(p * size)  # points are fractions of the screen
	draw_colored_polygon(scaled, color)

func _draw() -> void:
	if background:
		var s := background.get_size()
		s *= maxf(size.x / s.x, size.y / s.y)
		draw_texture_rect(background, Rect2((size - s) / 2, s), false)
		return
	# Placeholder wilderness until the real background arrives.
	draw_rect(Rect2(Vector2.ZERO, size), Color("2c2438"))
	draw_rect(Rect2(0, size.y * 0.35, size.x, size.y * 0.3), Color("4a3048"))
	draw_circle(size * Vector2(0.78, 0.2), 70, Color("e8dcc0"))
	_shape([Vector2(0, 0.7), Vector2(0.2, 0.42), Vector2(0.38, 0.62), Vector2(0.58, 0.34), Vector2(0.8, 0.6), Vector2(0.9, 0.46), Vector2(1, 0.58), Vector2(1, 0.75), Vector2(0, 0.75)], Color("241e2a"))
	_shape([Vector2(0, 0.68), Vector2(0.35, 0.74), Vector2(0.7, 0.66), Vector2(1, 0.72), Vector2(1, 1), Vector2(0, 1)], Color("3d3428"))
	for x in [0.52, 0.66, 0.9]:
		var base: Vector2 = size * Vector2(x, 0.8)
		draw_line(base, base + Vector2(0, -170), Color("140f0c"), 14)
		draw_line(base + Vector2(0, -100), base + Vector2(55, -165), Color("140f0c"), 8)
		draw_line(base + Vector2(0, -130), base + Vector2(-50, -185), Color("140f0c"), 7)
