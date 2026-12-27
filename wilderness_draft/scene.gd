extends Control
# Backdrops drawn in code. Swap for sprite art later.
const SKIN := Color("e8b98a")
const STONE := Color("7d7a73")
const PURPLE := Color("b25cd6")
var mode := "bank"
var data := {}
var t := 0.0
var splats: Array = []
var glow := false  # true while a card is being dragged
const SPLAT_LIFE := 1.4

# Each splat picks the random body spot farthest from the ones still showing.
func add_splats(target, hits: Array) -> void:
	var delay := 0.0
	for h in hits:
		if h[1] > 0:
			_add_splat(target, h[1], "shield", delay)
		if h[0] > 0 or h[1] == 0:
			_add_splat(target, h[0], "hit", delay)
		delay += 0.12

func _add_splat(target, value: int, kind: String, delay: float) -> void:
	var best := Vector2.ZERO
	var best_gap := -1.0
	for i in 8:
		var spot := Vector2(randf_range(-30, 30), randf_range(-95, -12))
		var gap := 999.0
		for s in splats:
			if s["target"] == target:
				gap = minf(gap, spot.distance_to(s["pos"]))
		if gap > best_gap:
			best = spot
			best_gap = gap
	splats.append({"target": target, "value": value, "kind": kind, "pos": best, "age": -delay})

func _draw_splat(center: Vector2, s: Dictionary) -> void:
	var alpha := clampf((SPLAT_LIFE - s["age"]) / 0.6, 0.0, 1.0)
	var points := PackedVector2Array()
	if s["kind"] == "shield":
		for p in [Vector2(-15, -16), Vector2(15, -16), Vector2(15, 3), Vector2(0, 19), Vector2(-15, 3)]:
			points.append(center + p)
		draw_colored_polygon(points, Color(0.45, 0.48, 0.55, alpha))
		points.append(points[0])
		draw_polyline(points, Color(0.9, 0.8, 0.4, alpha), 3)
	else:
		for i in 20:
			var radius := 19.0 if i % 2 == 0 else 12.0
			points.append(center + Vector2.from_angle(i * TAU / 20.0) * radius)
		var color := Color("a80d0d") if s["value"] > 0 else Color("2430d6")
		draw_colored_polygon(points, Color(color, alpha))
	_text(center + Vector2(1, 7), str(s["value"]), 17, Color(0, 0, 0, alpha))
	_text(center + Vector2(0, 6), str(s["value"]), 17, Color(1, 1, 1, alpha))

func _portal_at() -> Vector2:
	return Vector2(size.x * 0.83, size.y * 0.55)

func is_over_portal(global_at: Vector2) -> bool:
	return mode == "bank" and (global_at - global_position).distance_to(_portal_at()) < 110.0

func show_scene(new_mode: String, new_data := {}) -> void:
	if new_mode != mode:
		t = 0.0
		if new_mode != "teleport":
			splats.clear()
	mode = new_mode
	data = new_data

func _process(delta: float) -> void:
	t += delta
	for s in splats:
		s["age"] += delta
	splats = splats.filter(func(s): return s["age"] < SPLAT_LIFE)
	queue_redraw()

func _text(pos: Vector2, text: String, font_size := 14, color := Color.WHITE) -> void:
	draw_string(ThemeDB.fallback_font, pos - Vector2(150, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 300, font_size, color)

func _person(foot: Vector2, tunic: Color, cls := "", alpha := 1.0) -> void:
	var a := Color(1, 1, 1, alpha)
	draw_line(foot + Vector2(-9, 0), foot + Vector2(-4, -30), Color("4a3524") * a, 7)
	draw_line(foot + Vector2(9, 0), foot + Vector2(4, -30), Color("4a3524") * a, 7)
	draw_rect(Rect2(foot + Vector2(-11, -66), Vector2(22, 38)), tunic * a)
	draw_circle(foot + Vector2(0, -79), 13, SKIN * a)
	if cls == "Melee":
		draw_line(foot + Vector2(14, -42), foot + Vector2(36, -84), Color("c0c4cc") * a, 5)
		draw_line(foot + Vector2(10, -52), foot + Vector2(26, -43), Color("6b4a2b") * a, 4)
	elif cls == "Ranged":
		draw_arc(foot + Vector2(10, -50), 28, -1.2, 1.2, 16, Color("8b5a2b") * a, 4)
		draw_line(foot + Vector2(20, -76), foot + Vector2(20, -24), a, 1)
	elif cls == "Magic":
		draw_line(foot + Vector2(22, 0), foot + Vector2(18, -100), Color("8b5a2b") * a, 4)
		draw_circle(foot + Vector2(18, -102), 6, Color("5ad1ff") * a)
		draw_colored_polygon(PackedVector2Array([foot + Vector2(-18, -88), foot + Vector2(18, -88), foot + Vector2(0, -118)]), Color("3b4cc0") * a)

func _bricks(height: float) -> void:
	draw_rect(Rect2(0, 0, size.x, height), STONE)
	for row in int(height / 24) + 1:
		draw_line(Vector2(0, row * 24), Vector2(size.x, row * 24), STONE.darkened(0.3), 2)
		var x := 25.0 * (row % 2)
		while x < size.x:
			draw_line(Vector2(x, row * 24), Vector2(x, row * 24 + 24), STONE.darkened(0.3), 2)
			x += 50.0

func _spiral(center: Vector2) -> void:
	var points := PackedVector2Array()
	for i in 60:
		points.append(center + Vector2.from_angle(i * 0.3 + t * 8.0) * i * 0.8)
	draw_polyline(points, PURPLE, 5)

func _fighter(p, x: float, ground: float, color: Color, alpha: float) -> void:
	_person(Vector2(x, ground), color, p.cls, alpha)
	draw_rect(Rect2(x - 75, 22, 150, 18), Color("8b1a1a"))
	draw_rect(Rect2(x - 75, 22, 150 * clampf(p.health / 200.0, 0.0, 1.0), 18), Color("2e8b3a"))
	_text(Vector2(x, 36), "%s  %d HP" % [p.name, p.health])

func _draw() -> void:
	var w := size.x
	var h := size.y
	var ground := h - 30
	if mode == "bank":
		_bricks(h * 0.7)
		draw_rect(Rect2(0, h * 0.7, w, h * 0.3), Color("8a6a46"))
		_text(Vector2(w * 0.5, 40), "BANK", 34, Color("ffd85a"))
		if data.has("me"):  # upper left, above the clerks
			_text(Vector2(155, 46), "Gold: %d" % data["me"].gold, 32, Color("ffd85a"))
		for x in [30.0, 170.0]:  # teller booths
			_person(Vector2(x + 55, h * 0.7 + 20), Color("2f5d8a"))
			draw_rect(Rect2(x, h * 0.7 - 20, 110, 70), Color("5c3b20"))
			draw_rect(Rect2(x - 5, h * 0.7 - 26, 120, 10), Color("7a5230"))
		var me = data.get("me")
		_person(Vector2(w * 0.55, ground), Color("a33b2b"), me.cls if me else "")
		var portal := _portal_at()
		draw_circle(portal, 65, Color(PURPLE, 0.8 if glow else 0.3))
		_spiral(portal)
		_text(Vector2(portal.x, h - 12), "Drag cards here: +1 Combat Level")
	elif mode == "wild" or mode == "teleport":
		draw_rect(Rect2(0, 0, w, h), Color("3a3340"))
		draw_rect(Rect2(0, h * 0.65, w, h * 0.35), Color("4d4232"))
		for i in 6:  # dead trees
			var x := w * (i + 0.5) / 6.0
			draw_line(Vector2(x, h * 0.68), Vector2(x, h * 0.4), Color("241c18"), 6)
			draw_line(Vector2(x, h * 0.52), Vector2(x + 22, h * 0.4), Color("241c18"), 3)
		var fade := 1.0 if mode == "wild" else maxf(0.0, 1.0 - t / 1.2)
		_fighter(data["me"], w * 0.25, ground, Color("a33b2b"), fade)
		_fighter(data["foe"], w * 0.75, ground, Color("2b6ca3"), fade)
		if mode == "teleport":
			_spiral(Vector2(w * 0.25, ground - 45))
			_spiral(Vector2(w * 0.75, ground - 45))
		for s in splats:
			if s["age"] >= 0.0:
				var x := w * (0.25 if s["target"] == "me" else 0.75)
				_draw_splat(Vector2(x, ground) + s["pos"], s)
	elif mode == "shop":
		_bricks(h * 0.5)
		draw_rect(Rect2(0, h * 0.5, w, h * 0.5), Color("9b8866"))
		var mid := w * 0.5
		var girl := Vector2(mid, h * 0.68)
		_person(girl, Color("3f7d4e"))
		draw_arc(girl + Vector2(0, -81), 14, PI, TAU, 16, Color("d8261c"), 8)
		draw_polyline(PackedVector2Array([girl + Vector2(8, -92), girl + Vector2(23, -84), girl + Vector2(21, -54)]), Color("d8261c"), 8)
		draw_rect(Rect2(mid - 80, h * 0.53, 160, h * 0.4), Color("6b4526"))  # counter
		for x in [mid - 80, mid + 70]:
			draw_rect(Rect2(x, 50, 10, h * 0.53 - 50), Color("5c3b20"))
		draw_rect(Rect2(mid - 90, 20, 180, 36), Color("a33b2b"))
		_text(Vector2(mid, 46), "SHOP", 24, Color("ffd85a"))
		var shoppers: Array = data.get("players", [])
		for i in shoppers.size():
			var side := -1.0 if i % 2 == 0 else 1.0
			var x: float = mid + side * (130 + int(i / 2) * 90)
			var foot := Vector2(x, ground - (int(i / 2) % 2) * 25)
			_person(foot, Color.from_hsv(i / 8.0, 0.6, 0.7), shoppers[i].cls)
			_text(foot + Vector2(0, 18), shoppers[i].name)
