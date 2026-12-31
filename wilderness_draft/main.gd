extends Control
# Browser client (and the entry point for the server, started with -- --server).
const Cards = preload("res://cards.gd")
const Scenery = preload("res://scene.gd")
const CardView = preload("res://card.gd")
const MainMenu = preload("res://menu.gd")
const Roster = preload("res://roster.gd")
const Shop = preload("res://shop.gd")
const SlotRow = preload("res://slots.gd")
const QuestsUI = preload("res://quests_ui.gd")
const CLASS_TIPS := {
	"Melee": {
		"Daggers": "Build stacking dagger combos that deal more damage based on previously using dagger cards.",
		"Defense": "Stack Defense high to prevent damage, fizzle spells, and deal damage back to enemies. This resource is lost at the end of combat rounds."},
	"Ranged": {
		"Agility": "A continuously stacking number that carries between combat rounds. It is used as a requirement for cards to activate and in damage calculations.",
		"Multi-hit Bows": "Stack Multi-attack bows, bow enchantments, and attack count payoffs for big finishers."},
	"Magic": {
		"Rune": "A magical resource used to cast cards. If you do not have enough Rune when attempting to cast a card, the card will fizzle. Stack Rune high for powerful cards and combos. This resource is lost at the end of combat rounds.",
		"Hand Manipulation": "Prevent enemies from gaining defense, steal their cards, and play their own hand against them to win."},
}

var server: Node
var menu: MainMenu
var chosen := ""
var solo := false
var state := {}
var time_left := 0.0
var join_in := 0.0  # seconds until this player may draft
var title: Label
var clock: Label
var roster: Roster
var shop: Shop
var quest_ui: QuestsUI
var draft_cards: Array = []
var watching := -1
var info: Label
var art: Scenery
var row: HFlowContainer
var bag_row: HFlowContainer
var gallery: ScrollContainer

@rpc("any_peer", "call_remote", "reliable")
func to_server(msg: Array) -> void:
	if server:
		server.receive(multiplayer.get_remote_sender_id(), msg)

@rpc("authority", "call_remote", "reliable")
func to_client(new_state: Dictionary) -> void:
	if new_state.has("roster_only"):
		roster.players = new_state.roster_only
		return
	state = new_state
	time_left = state.time
	_render()
	for s in state.get("splats", []):
		art.add_splats(s[0], s[1])

func _ready() -> void:
	if "--server" in OS.get_cmdline_user_args():
		server = load("res://server.gd").new()
		add_child(server)
		return
	var box := VBoxContainer.new()
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 20)
	box.offset_right = -230.0  # leaves room for the player icons
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 30)
	box.add_child(header)
	title = _label(header, 28)
	clock = _label(header, 24)
	var top := HBoxContainer.new()
	box.add_child(top)
	art = Scenery.new()
	art.custom_minimum_size = Vector2(0, 230)
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art.clip_contents = true
	top.add_child(art)
	info = _label(box, 15)
	row = HFlowContainer.new()
	box.add_child(row)
	bag_row = HFlowContainer.new()
	box.add_child(bag_row)
	gallery = ScrollContainer.new()
	gallery.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gallery.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(gallery)
	roster = Roster.new()
	roster.position = Vector2(1060, 30)
	roster.size = Vector2(200, 820)
	add_child(roster)
	roster.chosen.connect(func(i): to_server.rpc_id(1, ["watch", i]))
	shop = Shop.new()
	add_child(shop)
	shop.buy.connect(func(i, id): to_server.rpc_id(1, ["buy", i, id]))
	shop.ready_pressed.connect(_act.bind(["ready"]))
	shop.hide()
	quest_ui = QuestsUI.new()
	add_child(quest_ui)
	quest_ui.chosen.connect(func(ids): to_server.rpc_id(1, ["quest", ids]))
	quest_ui.blocker = shop.window
	quest_ui.blocked.connect(shop.set_blocked)
	quest_ui.hide()
	menu = MainMenu.new()
	add_child(menu)
	menu.solo_pressed.connect(_choose_class.bind(true))
	menu.multi_pressed.connect(_choose_class.bind(false))
	menu.cards_pressed.connect(_show_gallery)
	multiplayer.connected_to_server.connect(func(): to_server.rpc_id(1, ["solo" if solo else "join", chosen]))
	multiplayer.connection_failed.connect(_main_menu.bind("Could not reach the server."))
	multiplayer.server_disconnected.connect(_main_menu.bind("Connection lost."))
	_main_menu()
	_splash()

# Studio logo on white, then a fade into the menu. A click skips it.
func _splash() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var cover := ColorRect.new()
	cover.color = Color.WHITE
	layer.add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var logo := TextureRect.new()
	logo.texture = load("res://art/studio_logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_child(logo)
	logo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 160)
	logo.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(logo, "modulate:a", 1.0, 0.5)
	tween.tween_interval(1.3)
	tween.tween_property(cover, "modulate:a", 0.0, 0.7)
	tween.tween_callback(layer.queue_free)
	cover.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed:
			tween.kill()
			layer.queue_free())

func _process(delta: float) -> void:
	if clock:
		time_left -= delta
		clock.text = "%.1fs" % time_left if time_left > 0.0 else ""
	if join_in > 0.0:
		join_in -= delta
		info.text = "Time until you may draft: %.1fs" % maxf(join_in, 0.0)

func _label(parent: Node, font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	parent.add_child(l)
	return l

func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(145, 90)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _card(parent: Node, id: String, zoom := 1.0) -> CardView:
	var card := CardView.new()
	card.zoom = zoom
	card.setup(id)
	parent.add_child(card)
	return card

func _screen(heading: String) -> void:
	title.text = heading
	draft_cards.clear()
	if menu:
		menu.hide()
	join_in = 0.0
	info.text = ""
	roster.hide()
	shop.hide()
	quest_ui.hide()
	bag_row.custom_minimum_size.x = 0.0
	bag_row.size_flags_horizontal = Control.SIZE_FILL
	row.custom_minimum_size.x = 0.0
	row.size_flags_horizontal = Control.SIZE_FILL
	art.get_parent().show()
	gallery.hide()
	for container in [row, bag_row, gallery]:
		for child in container.get_children():
			child.queue_free()

# --- Menus ---
func _main_menu(message := "") -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	time_left = 0.0
	_screen("Wilderness Draft")
	menu.message.text = message
	menu.show()

# Singleplayer starts on a class click. Multiplayer selects, then Matchmake confirms.
func _choose_class(single: bool) -> void:
	solo = single
	chosen = ""
	_screen("Singleplayer: choose your class" if single else "Multiplayer: choose your class")
	var group := ButtonGroup.new()
	var go := Button.new()
	go.text = "Matchmake"
	go.custom_minimum_size = Vector2(220, 90)
	go.add_theme_font_size_override("font_size", 26)
	go.disabled = true
	go.pressed.connect(func(): _join(chosen))
	var tip := PanelContainer.new()
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.custom_minimum_size = Vector2(640, 0)
	text.add_theme_font_size_override("normal_font_size", 20)
	text.add_theme_font_size_override("bold_font_size", 22)
	tip.add_child(text)
	for c in Cards.STARTERS:
		var button := _button(row, c, _join.bind(c) if single else _select.bind(c, tip, text, go))
		if not single:
			button.toggle_mode = true
			button.button_group = group
			button.toggled.connect(func(on): button.modulate = Color("ffd85a") if on else Color.WHITE)
		button.mouse_entered.connect(_show_tip.bind(tip, text, c))
		button.mouse_exited.connect(_rest_tip.bind(tip, text))
	_button(row, "Back", _main_menu)
	if single:
		go.free()
	else:
		var spacer := Control.new()
		spacer.custom_minimum_size.x = 320.0
		row.add_child(spacer)
		row.add_child(go)
	bag_row.add_child(tip)
	tip.hide()

func _select(c: String, tip: PanelContainer, text: RichTextLabel, go: Button) -> void:
	chosen = c
	go.disabled = false
	_show_tip(tip, text, c)

# When the mouse leaves, fall back to the selected class's tooltip.
func _rest_tip(tip: PanelContainer, text: RichTextLabel) -> void:
	if chosen == "":
		tip.hide()
	else:
		_show_tip(tip, text, chosen)

func _show_tip(tip: PanelContainer, text: RichTextLabel, c: String) -> void:
	var parts := PackedStringArray()
	for keyword in CLASS_TIPS[c]:
		parts.append("[b][color=#ffd85a]%s[/color][/b]\n%s" % [keyword, CLASS_TIPS[c][keyword]])
	text.text = "\n\n".join(parts)
	tip.show()

func _join(c: String) -> void:
	chosen = c
	_screen("Connecting...")
	_button(row, "Cancel", _main_menu)
	var url := "ws://127.0.0.1:9080"
	if OS.has_feature("web"):
		url = JavaScriptBridge.eval("(location.protocol==='https:'?'wss://':'ws://')+location.host+'/ws'")
	var peer := WebSocketMultiplayerPeer.new()
	if peer.create_client(url) != OK:
		_main_menu("Could not reach the server.")
		return
	multiplayer.multiplayer_peer = peer

func _show_gallery() -> void:
	_screen("All Cards")
	art.get_parent().hide()
	gallery.show()
	_button(row, "Back", _main_menu)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gallery.add_child(list)
	for tier in [1, 2, 3, 4, 5, 6]:
		_label(list, 22).text = "Power %d" % tier
		var flow := HFlowContainer.new()
		list.add_child(flow)
		for id in Cards.ids_for_tier(tier):
			_card(flow, id).mouse_filter = Control.MOUSE_FILTER_PASS

# --- In a match ---
# Updates the arena cards where they are. Rebuilding them made previews flicker.
func _refresh_draft() -> bool:
	if state.mode != "shop" or draft_cards.is_empty() or draft_cards.size() != state.row.size():
		return false
	for i in draft_cards.size():
		if draft_cards[i].id != state.row[i].id:
			return false
	title.text = state.head
	join_in = state.get("join_in", 0.0)
	info.text = "Time until you may draft: %.1fs" % join_in if join_in > 0.0 else state.info
	if state.has("roster"):
		roster.update(state.roster, state.you, state.view, state.has("spectating"), state.get("foe", -1))
	if state.has("view"):
		watching = state.view
	art.show_scene(state.mode, state.data.duplicate())
	for i in draft_cards.size():
		draft_cards[i].disabled = not state.row[i].on
		draft_cards[i].stamp = state.row[i].stamp
		draft_cards[i].queue_redraw()
	return true

func _render() -> void:
	if _refresh_draft():
		return
	_screen(state.head)
	info.text = state.info
	join_in = state.get("join_in", 0.0)
	if join_in > 0.0:
		info.text = "Time until you may draft: %.1fs" % join_in
	var spectating: bool = state.has("spectating")
	if state.has("roster"):
		roster.update(state.roster, state.you, state.view, spectating, state.get("foe", -1))
		roster.show()
	if state.has("view") and state.view != watching:
		watching = state.view
		art.splats.clear()
	if state.mode == "shop":  # two rows of four
		row.custom_minimum_size.x = 640.0
		row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var data: Dictionary = state.data.duplicate()
	art.show_scene(state.mode, data)
	if state.has("inventory"):
		for container in [row, bag_row]:  # keep clear of the Sell slot
			container.custom_minimum_size.x = 800.0
			container.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		shop.show()
		shop.update(state.market, state.gold, state.sold, state.full)
	else:
		shop.window.hide()
	var slotted: bool = state.mode == "bank" and (state.has("inventory") or spectating)
	for pair in [[row, state.row], [bag_row, state.bag]]:
		var slots: SlotRow = null
		if slotted:
			slots = SlotRow.new()
			slots.setup(maxi(5, pair[1].size()), pair[0] == bag_row)
			pair[0].add_child(slots)
		var index := 0
		for item in pair[1]:
			var card: CardView
			if slots:
				card = _card(slots, item.id, slots.card_zoom())
				slots.place(card, index)
			else:
				card = _card(pair[0], item.id)
			index += 1
			if state.mode == "shop":
				draft_cards.append(card)
			card.disabled = not item.on
			card.stamp = item.stamp
			if state.has("inventory"):
				card.drag_act = item.act  # a click moves it, a drag can portal it
				card.button_mask = 0  # the card reads the mouse itself
				card.released.connect(_drop_card)
				card.drag_changed.connect(func(active): art.glow = active)
			else:
				card.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
			card.pressed.connect(_act.bind(item.act))
	if state.has("quests"):
		quest_ui.show()
		quest_ui.update(state.quests, state.get("offer", []), state.get("forced", false))
	if state.has("inventory"):
		info.text += "\nClick a card to move it. Drag it to the portal (+1 Combat Level) or the Sell slot (Gold equal to its Power)."
	if state.has("over"):
		_button(row, "Main menu", _main_menu)
	elif spectating:
		_button(row, "Leave match", _main_menu)
	elif state.head == "Matchmaking...":
		_button(row, "Cancel", _main_menu)

func _act(act: Array) -> void:
	var msg := act.duplicate()
	if msg[0] == "inv":
		msg.append("move")
	to_server.rpc_id(1, msg)

func _drop_card(at: Vector2, act: Array) -> void:
	if not state.has("inventory"):
		return
	if shop.is_over_sell(at):
		to_server.rpc_id(1, act + ["sell"])
	elif art.is_over_portal(at) and not shop.window.visible:
		to_server.rpc_id(1, act + ["toss"])
