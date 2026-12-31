extends Control
# Player icons down the right side, ranked by HP. Dead players sink and grey out.
signal chosen(index: int)
const SLOT := 100.0
var players: Array = []
var you := -1
var view := -1
var spectating := false
var foe := -1  # your next opponent
var heights := {}  # player index -> current y, so icons slide between ranks

func update(list: Array, own: int, watched: int, watching: bool, next_foe := -1) -> void:
	foe = next_foe
	players = list
	you = own
	view = watched
	spectating = watching

func _process(delta: float) -> void:
	var order := range(players.size())
	order.sort_custom(func(a, b): return players[a].hp > players[b].hp or (players[a].hp == players[b].hp and a < b))
	for rank in order.size():
		var i: int = order[rank]
		heights[i] = lerpf(heights.get(i, rank * SLOT), rank * SLOT, minf(delta * 8.0, 1.0))
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if not (spectating and event is InputEventMouseButton and event.pressed):
		return
	for i in heights:
		if i < players.size() and players[i].hp > 0 and Rect2(0, heights[i], size.x, SLOT - 6).has_point(event.position):
			chosen.emit(i)

func _text(pos: Vector2, text: String, font_size: int, color := Color.WHITE) -> void:
	draw_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, size.x - pos.x, font_size, color)

# Red frame with crossed swords.
func _next_opponent(y: float) -> void:
	draw_rect(Rect2(0, y, size.x, SLOT - 6), Color("e30f17"), false, 6)
	var c := Vector2(8, y + 47)
	for side in [-1.0, 1.0]:
		var tip := c + Vector2(20 * side, -22)
		var hilt := c + Vector2(-13 * side, 14)
		draw_line(hilt, tip, Color("20242a"), 9)
		draw_line(hilt, tip, Color("cfd6de"), 6)
		draw_line(hilt + Vector2(-7 * side, -8), hilt + Vector2(8 * side, 8), Color("a3392f"), 5)
		draw_line(hilt, hilt + Vector2(-8 * side, 9), Color("6b3b22"), 5)
		draw_circle(hilt + Vector2(-9 * side, 10), 4, Color("f0a030"))

func _draw() -> void:
	for i in heights:
		if i >= players.size():
			continue
		var p: Dictionary = players[i]
		var y: float = heights[i]
		var alive: bool = p.hp > 0
		var fade := Color.WHITE if alive else Color(0.45, 0.45, 0.45)
		var edge := Color("5ad1ff") if spectating and i == view else (Color("ffd85a") if i == you else Color("6b5a44"))
		draw_rect(Rect2(0, y, size.x, SLOT - 6), Color("241c18"))
		draw_rect(Rect2(0, y, size.x, SLOT - 6), edge, false, 3)
		var head := Vector2(34, y + 50)
		draw_circle(head, 20, Color.from_hsv(i / 8.0, 0.6, 0.7) * fade)
		draw_circle(head + Vector2(0, -3), 12, Color("e8b98a") * fade)
		if p.cls == "Magic":
			draw_colored_polygon(PackedVector2Array([head + Vector2(-17, -10), head + Vector2(17, -10), head + Vector2(0, -38)]), Color("3b4cc0") * fade)
		elif p.cls == "Melee":
			draw_rect(Rect2(head + Vector2(-13, -21), Vector2(26, 12)), Color("c0c4cc") * fade)
		else:
			draw_arc(head + Vector2(0, -4), 15, PI, TAU, 16, Color("3f7d4e") * fade, 9)
		_text(Vector2(64, y + 22), p.name + (" (you)" if i == you else ""), 15, fade)
		draw_rect(Rect2(64, y + 30, 126, 18), Color("8b1a1a") * fade)
		draw_rect(Rect2(64, y + 30, 126 * clampf(p.hp / 200.0, 0.0, 1.0), 18), Color("2e8b3a") * fade)
		_text(Vector2(70, y + 44), "%d HP" % p.hp if alive else "Eliminated", 13)
		_text(Vector2(64, y + 66), "CL %d AGI %d Gold %d" % [p.cl, p.agi, p.gold], 11, fade)
		if spectating and alive:
			_text(Vector2(64, y + 84), "Watching" if i == view else "Click to watch", 11, edge)
		if i == foe and alive:
			_next_opponent(y)
