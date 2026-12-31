extends Node
# One server-run match of 8. Clients only ever receive what they may see.
const Cards = preload("res://cards.gd")
const Rules = preload("res://rules.gd")
const Quests = preload("res://quests.gd")
var send: Callable
var players: Array = []
var deck: Array = []
var offer: Array = []
var shown: Array = []
var stamps: Array = []
var waiting: Array = []
var fights: Array = []
var done: Array = []
var draft_count := 0
var phase := ""
var clock := 0.0
var matchups: Array = []  # next round, decided early: [a, b], or [a] for a bye
var bot_trades: Array = []  # {player, at}: when each bot visits the bank
var spectators := {}  # peer -> {view, me}
var last := {}        # player index -> their latest screen

func start(humans: Array) -> void:  # [[peer, class], ...]
	for id in Cards.ids_for_tier(1):
		for i in Cards.COPIES_IN_SHARED_DECK:
			deck.append(id)
	for i in 8:
		var p := Rules.Player.new()
		var human := i < humans.size()
		p.peer = humans[i][0] if human else 0
		p.cls = humans[i][1] if human else Cards.STARTERS.keys().pick_random()
		p.name = ("Player %d" if human else "Bot %d") % (i + 1)
		p.hand.assign(Cards.STARTERS[p.cls])
		players.append(p)
	_pair()
	_inventory()

func _alive() -> Array:
	return players.filter(func(p): return p.health > 0)

func _humans() -> Array:
	return _alive().filter(func(p): return p.peer != 0)

func _roster() -> Array:
	return players.map(func(o): return {"name": o.name, "hp": o.health, "cl": o.combat_level, "agi": o.agility, "gold": o.gold, "cls": o.cls})

# Keeps everyone's sidebar current without rebuilding their cards.
func _roster_changed() -> void:
	var peers: Array = spectators.keys()
	for p in players:
		if p.peer != 0:
			peers.append(p.peer)
	for peer in peers:
		send.call(peer, {"roster_only": _roster()})

# A random card from whatever the arena could currently offer. The deck keeps it.
func _pool_card() -> String:
	var low := 3 if draft_count >= 8 else (2 if draft_count >= 6 else 1)
	var high := mini(5, 1 + draft_count / 2)
	var options := []
	for id in deck:
		var tier := _tier(id)
		if tier >= low and tier <= high:
			options.append(id)
	return "" if options.is_empty() else options.pick_random()

func _tier(id: String) -> int:
	return Cards.DB[id].get("tier", 1)

# Sells one card for Gold equal to its Power. Nothing is given back.
func _sell(p, from: Array, i: int) -> bool:
	if p.sales >= (2 if Quests.has(p, "shopper") else 1):
		return false
	var id: String = from.pop_at(i)
	deck.append(id)
	Quests.gold(p, _tier(id))
	p.sales += 1
	_roster_changed()
	return true

func _buy(p, k: int) -> bool:
	var price := _tier(p.market[k])
	if p.gold < price or p.hand.size() + p.bag.size() >= Rules.MAX_CARDS:
		return false
	p.gold -= price
	Quests.spend(p, price)
	var bought: String = p.market.pop_at(k)
	if p.hand.size() < Rules.HAND_SIZE:
		p.hand.append(bought)
	else:
		p.bag.append(bought)
	_roster_changed()
	return true

# [zone, index] of the lowest Power card a player holds.
func _weakest(p) -> Array:
	var zone: Array = p.hand
	var index := -1
	for cards in [p.hand, p.bag]:
		for i in cards.size():
			if index < 0 or _tier(cards[i]) < _tier(zone[index]):
				zone = cards
				index = i
	return [zone, index]

# A bot's one visit: sell its weakest card if it has spares or can upgrade, then buy.
func _bot_trade(p) -> void:
	if p.health <= 0 or p.peer != 0:
		return
	var low := _weakest(p)
	if low[1] < 0:
		return
	var floor_tier := _tier(low[0][low[1]])
	var budget: int = p.gold + floor_tier
	var upgrade: bool = p.market.any(func(id): return _tier(id) > floor_tier and _tier(id) <= budget)
	if p.hand.size() + p.bag.size() > Rules.HAND_SIZE or upgrade:
		_sell(p, low[0], low[1])
	var best := -1
	for k in p.market.size():
		var tier := _tier(p.market[k])
		if tier <= p.gold and (best < 0 or tier > _tier(p.market[best])):
			best = k
	if best >= 0:
		_buy(p, best)
	while p.hand.size() < Rules.HAND_SIZE and not p.bag.is_empty():
		p.hand.append(p.bag.pop_back())
	_show_inventory(p)

func _face(p) -> Dictionary:
	return {"gold": p.gold, "name": p.name, "health": p.health, "cls": p.cls}

func _item(id: String, act: Array, on := true, stamp := "") -> Dictionary:
	return {"id": id, "act": act, "on": on, "stamp": stamp}

func _tell(p, head: String, info: String, mode: String, data := {}, row := [], bag := [], time := -1.0, extra := {}) -> void:
	var index := players.find(p)
	var roster := _roster()
	var state := {"head": head, "info": info, "mode": mode, "data": data, "row": row, "bag": bag,
		"time": clock if time < 0.0 else time, "roster": roster, "you": index, "view": index, "foe": _next_foe(p, mode)}
	state.merge(extra)
	last[index] = {"state": state, "at": Time.get_ticks_msec()}  # kept for spectators, bots too
	if p.peer != 0:
		send.call(p.peer, state)
	for peer in spectators:
		if spectators[peer].view == index:
			send.call(peer, _spectator_state(peer, state, 0.0))

# The watched player's screen, made read-only.
func _spectator_state(peer: int, state: Dictionary, age: float) -> Dictionary:
	var s := state.duplicate(true)
	var watched = players[spectators[peer].view]
	for item in s.row + s.bag:
		item.on = false
	s.erase("inventory")
	s.erase("offer")
	s.erase("join_in")
	if age > 0.0:
		s.erase("splats")
	s.time = maxf(s.time - age, 0.0)
	s.head = "Watching %s: %s" % [watched.name, s.head.replace("you vs", "vs").replace("you are " + watched.name, "cards")]
	if s.mode == "shop" or s.mode == "bank":
		s.info = "Click a player on the right to switch view."
	else:
		s.info = s.info.replace("\nYou: ", "\n%s: " % watched.name).replace("Your effects", "%s's effects" % watched.name)
	s.spectating = true
	s.you = spectators[peer].me
	return s

func _watch(peer: int, index: int) -> void:
	spectators[peer].view = index
	if last.has(index):
		send.call(peer, _spectator_state(peer, last[index].state, (Time.get_ticks_msec() - last[index].at) / 1000.0))

func drop(peer: int) -> void:  # a disconnected player is played by a bot
	spectators.erase(peer)
	for p in players:
		if p.peer == peer:
			p.peer = 0

func receive(peer: int, msg: Array) -> void:
	if spectators.has(peer):
		if msg.size() == 2 and str(msg[0]) == "watch" and typeof(msg[1]) == TYPE_INT:
			if msg[1] >= 0 and msg[1] < players.size() and players[msg[1]].health > 0:
				_watch(peer, msg[1])
		return
	var p = null
	for o in _humans():
		if o.peer == peer:
			p = o
	if p == null or msg.is_empty():
		return
	var n = msg.back()
	if phase == "inventory" and msg.size() == 2 and str(msg[0]) == "quest" and n is Array and not p.offer.is_empty():
		var room: int = 2 - p.quests.size()
		var ids: Array = n.filter(func(id): return id in p.offer)
		if ids.size() > room or (_forced(p) and ids.size() < 2):
			return
		for id in ids:
			Quests.accept(p, id)
		p.offer = []
		_show_inventory(p)
		return
	if phase == "inventory" and not p.offer.is_empty():
		return  # choose or skip the quest first
	if phase == "combat" and msg.size() == 2 and str(msg[0]) == "play" and typeof(n) == TYPE_INT:
		for f in fights:
			if not f.over and f.turn == p and n >= 0 and n < p.queue.size():
				_play(f, n)
	elif phase == "draft" and msg.size() == 2 and str(msg[0]) == "pick" and typeof(n) == TYPE_INT:
		if n >= 0 and n < offer.size():
			_pick(p, n)
	elif phase == "inventory" and str(msg[0]) == "ready":
		if not p in done:
			done.append(p)
			_tell(p, "Waiting for other players", "", "bank", {"me": _face(p)})
	elif phase == "inventory" and msg.size() == 3 and str(msg[0]) == "buy" and not p in done and typeof(msg[1]) == TYPE_INT:
		var k: int = msg[1]
		if k < 0 or k >= p.market.size() or p.market[k] != str(msg[2]):
			return  # stale click
		if _buy(p, k):
			_show_inventory(p)
	elif phase == "inventory" and msg.size() == 4 and str(msg[0]) == "inv" and not p in done:
		var from: Array = p.hand if str(msg[1]) == "hand" else p.bag
		var i = msg[2]
		if typeof(i) != TYPE_INT or i < 0 or i >= from.size():
			return
		var action := str(msg[3])
		if action == "toss":
			_portal(p, from.pop_at(i))
		elif action == "sell":
			_sell(p, from, i)
		elif is_same(from, p.hand):
			if p.bag.size() < Rules.MAX_CARDS - Rules.HAND_SIZE:
				p.bag.append(p.hand.pop_at(i))
		elif p.hand.size() < Rules.HAND_SIZE:
			p.hand.append(p.bag.pop_at(i))
		_show_inventory(p)

func _process(delta: float) -> void:
	clock -= delta
	if phase != "" and spectators.is_empty() and not players.any(func(p): return p.peer != 0):
		queue_free()
	elif phase == "inventory" and bot_trades.any(func(t): return clock <= t.at):
		for plan in bot_trades.duplicate():
			if clock <= plan.at:
				bot_trades.erase(plan)
				_bot_trade(plan.player)
	elif phase == "inventory" and (clock <= 0.0 or (not _humans().is_empty() and _humans().all(func(p): return p in done))):
		_start_round()
	elif phase == "combat":
		for f in fights:
			f.time -= delta
			if not f.over and f.time <= 0.0:
				var i := 0
				if f.turn.peer == 0:
					i = Rules.bot_choice(f.turn)
				else:  # never gamble with the Greataxe on a timeout
					while i < f.turn.queue.size() - 1 and f.turn.queue[i] == "greataxe":
						i += 1
				_play(f, i)
		if fights.all(func(f): return f.over and f.time <= 0.0):
			phase = "teleport"
			clock = 1.5
			for f in fights:
				for p in [f.a, f.b]:
					var other = f.b if p == f.a else f.a
					_tell(p, "Teleporting...", "", "teleport", {"me": _face(p), "foe": _face(other)})
	elif phase == "teleport" and clock <= 0.0:
		_draft()
	elif phase == "draft":
		var elapsed := 30.0 - clock
		var changed := false
		for e in waiting.duplicate():
			if not e.open and elapsed >= e.opens:
				e.open = true
				changed = true
			if e.player.peer == 0 and elapsed >= e.bot:
				var open_slots := range(offer.size()).filter(func(i): return offer[i] != "")
				if not open_slots.is_empty():
					_pick(e.player, open_slots.pick_random())
		if changed:
			_show_draft()
		if clock <= 0.0:
			for id in offer:
				if id != "":
					deck.append(id)
			_inventory()

# --- Inventory ---
func _inventory() -> void:
	phase = "inventory"
	clock = 45.0 if not _humans().is_empty() else 4.0
	done.clear()
	bot_trades.clear()
	for p in _alive():
		p.sales = 0
		p.offer = []
		var power: int = {3: 2, 6: 4, 8: 5}.get(draft_count, 0)
		if power > 0 and p.quests.size() < 2:
			var pool := Quests.of_power(power)
			pool.shuffle()
			p.offer = pool.slice(0, 3)
			if p.peer == 0:  # bots decide at once
				var take := 2 if _forced(p) else int(randf() < 0.6)
				for i in take:
					Quests.accept(p, p.offer[i])
				p.offer = []
		for n in 3:  # offers pile up over the match
			var offered := _pool_card()
			if offered != "":
				p.market.append(offered)
		if p.peer == 0:
			bot_trades.append({"player": p, "at": randf_range(0.5, clock - 1.0)})
		_show_inventory(p)

func _show_inventory(p) -> void:
	# Rings and drafts add to the bank: spill any overflow into open hand slots.
	while p.bag.size() > Rules.MAX_CARDS - Rules.HAND_SIZE and p.hand.size() < Rules.HAND_SIZE:
		p.hand.append(p.bag.pop_back())
	var row := []
	var bag := []
	for i in p.hand.size():
		row.append(_item(p.hand[i], ["inv", "hand", i]))
	for i in p.bag.size():
		bag.append(_item(p.bag[i], ["inv", "bag", i]))
	_tell(p, "Bank: you are %s" % p.name, "Top: your hand (max 5). Bottom: your Card Bank. Max 10 cards in total.", "bank",
		{"me": _face(p)}, row, bag, -1.0, {"inventory": true, "market": p.market.duplicate(), "gold": p.gold, "sold": p.sales >= (2 if Quests.has(p, "shopper") else 1), "quests": p.quests.duplicate(true), "offer": p.offer, "forced": _forced(p), "full": p.hand.size() + p.bag.size() >= Rules.MAX_CARDS})

# The last quest tier cannot be skipped by someone with no quests.
func _forced(p) -> bool:
	return p.quests.is_empty() and not p.offer.is_empty() and Quests.DB[p.offer[0]][0] == 5

func _portal(p, id: String) -> void:
	var c: Dictionary = Cards.DB[id]
	if Quests.has(p, "voracious") and (id in Cards.FOODS):
		Quests.heal(p, c.get("heal", 0))
		Quests.agi(p, c.get("agility", 0))
		if c.has("coconut"):
			p.bag.append(Cards.WEEDS.pick_random())
	if "Crossbow" in c["name"] and Quests.has(p, "archer"):
		p.combat_level += 1
	if id in Cards.WEEDS:
		if Quests.has(p, "potion"):
			p.bag.append("coconut")
		Quests.add(p, "weeds", 1)
	deck.append(id)
	p.combat_level += 1
	match Cards.DB[id].get("portal", ""):
		"def": p.start_def += 1
		"rune": p.start_rune += 1
		"heal": Quests.heal(p, 2)
		"agi": Quests.agi(p, 1)
		"cl": p.combat_level += 1
		"food": p.bag.append(Cards.FOODS.pick_random())

# --- Combat ---
func _start_round() -> void:
	for p in _alive():
		if p.peer != 0 and _forced(p):  # ran out of time on a required choice
			Quests.accept(p, p.offer[0])
			Quests.accept(p, p.offer[1])
		p.offer = []
		p.zero = p.hand.is_empty() and p.bag.is_empty()
	for plan in bot_trades:  # bots that had not visited yet, if everyone readied early
		_bot_trade(plan.player)
	bot_trades.clear()
	for p in _alive():
		while p.hand.size() < Rules.HAND_SIZE and not p.bag.is_empty():
			p.hand.append(p.bag.pop_front())
		while p.hand.size() + p.bag.size() > Rules.MAX_CARDS:
			_portal(p, p.bag.pop_back() if not p.bag.is_empty() else p.hand.pop_back())
	phase = "combat"
	fights.clear()
	for matchup in matchups:
		if matchup.size() == 1:
			_tell(matchup[0], "You have no opponent this round", "", "bank", {"me": _face(matchup[0])})
			continue
		var a = matchup[0]
		var b = matchup[1]
		if a.peer == 0 and b.peer == 0 and spectators.is_empty():
			Rules.auto_fight(a, b)
			continue
		Rules.start_combat(a)
		Rules.start_combat(b)
		var f := {"a": a, "b": b, "turn": Rules.goes_first(a, b), "time": 0.0, "over": false}
		fights.append(f)
		_advance(f, "Fight!")

func _pair() -> void:
	matchups.clear()
	var pool := _alive()
	pool.shuffle()
	while pool.size() >= 2:
		matchups.append([pool.pop_back(), pool.pop_back()])
	for p in pool:
		matchups.append([p])

# Who to mark in the sidebar: only while banking or drafting.
func _next_foe(p, mode: String) -> int:
	if mode == "bank" or mode == "shop":
		for matchup in matchups:
			if matchup.size() == 2 and p in matchup:
				return players.find(matchup[1] if matchup[0] == p else matchup[0])
	return -1

func _play(f: Dictionary, index: int) -> void:
	var a = f.turn
	var d = f.b if a == f.a else f.a
	var text := Rules.play(a, d, index)
	f.turn = Rules.after_play(a, d)
	_advance(f, text)

func _advance(f: Dictionary, text: String) -> void:
	var a = f.a
	var b = f.b
	f.over = a.health <= 0 or b.health <= 0 or (a.queue.is_empty() and b.queue.is_empty())
	if not f.over and f.turn.queue.is_empty():
		f.turn = b if f.turn == a else a
	f.time = 1.5 if f.over else (15.0 if f.turn.peer != 0 else 1.0)
	for p in [a, b]:
		var o = b if p == a else a
		var row := []
		for i in p.queue.size():
			row.append(_item(p.queue[i], ["play", i], not f.over and f.turn == p))
		var info := "%s\nYou: %d HP, %d DEF, %d Rune, %d AGI\n%s: %d HP, %d DEF, %d Rune, %d cards\nYour effects: %s\nEnemy effects: %s" % [
			text, p.health, p.defense, p.rune, p.agility, o.name, o.health, o.defense, o.rune, o.queue.size(), p.buffs, o.buffs]
		_tell(p, "Wilderness: you vs %s" % o.name, info, "wild", {"me": _face(p), "foe": _face(o)}, row, [], f.time,
			{"splats": [["me", p.splats.duplicate(true)], ["foe", o.splats.duplicate(true)]]})
	a.splats.clear()
	b.splats.clear()

func _finish(ranked: Array) -> void:
	var winner: String = "Nobody" if ranked.is_empty() else ranked[0].name
	var everyone: Array = spectators.keys()
	spectators.clear()
	for p in players:
		if p.peer != 0:
			everyone.append(p.peer)
	var roster := _roster()
	for peer in everyone:
		send.call(peer, {"head": "%s wins!" % winner, "info": "", "mode": "bank", "data": {}, "row": [], "bag": [],
			"time": 0.0, "roster": roster, "you": -1, "view": -1, "over": true})
	phase = ""
	queue_free()

# --- Arena draft ---
func _draft() -> void:
	for p in _alive():
		if p.zero:
			p.zero = false
			Quests.add(p, "zero", 1)
	var out: Array = []  # peers eliminated this round
	for i in players.size():
		var p = players[i]
		if p.health > 0:
			continue
		deck.append_array(p.hand + p.bag)
		p.hand.clear()
		p.bag.clear()
		if p.peer != 0:
			out.append([p.peer, i])
			p.peer = 0
	var ranked := _alive()
	ranked.sort_custom(func(a, b): return a.health > b.health)
	var leader := 0 if ranked.is_empty() else players.find(ranked[0])
	for entry in out:
		spectators[entry[0]] = {"view": leader, "me": entry[1]}
	for peer in spectators:
		if players[spectators[peer].view].health <= 0:
			spectators[peer].view = leader
	if ranked.size() <= 1:
		_finish(ranked)
		return
	_pair()
	draft_count += 1
	var unlocks := {2: 2, 4: 3, 6: 4, 8: 5}
	if unlocks.has(draft_count):
		for id in Cards.ids_for_tier(unlocks[draft_count]):
			for i in Cards.COPIES_IN_SHARED_DECK:
				deck.append(id)
	if draft_count >= 6:
		var lowest := 3 if draft_count >= 8 else 2
		deck = deck.filter(func(id): return Cards.DB[id].get("tier", 1) >= lowest)
	# Power 6 only ever comes from an Ultra Ring, never from the shared deck.
	deck = deck.filter(func(id): return Cards.DB[id].get("tier", 1) < 6)
	deck.shuffle()
	offer.clear()
	while offer.size() < 8 and not deck.is_empty():
		offer.append(deck.pop_back())
	shown = offer.duplicate()
	stamps.clear()
	stamps.resize(offer.size())
	stamps.fill("")
	var order := _alive()
	order.shuffle()
	order.sort_custom(func(a, b): return a.health < b.health)
	waiting.clear()
	for i in order.size():
		var opens := 0.0 if order[i].prep or Quests.has(order[i], "wizard") else i * 2.0
		order[i].prep = false
		waiting.append({"player": order[i], "opens": opens, "bot": opens + randf_range(0.5, 6.0), "open": opens <= 0.0})
	phase = "draft"
	clock = 30.0
	_show_draft()

func _show_draft() -> void:
	var faces := _alive().map(_face)
	for p in _alive():
		var mine := waiting.filter(func(e): return e.player == p)
		var can: bool = not mine.is_empty() and mine[0].open
		var row := []
		for i in shown.size():
			row.append(_item(shown[i], ["pick", i], can and offer[i] != "", stamps[i]))
		var info := "Card drafted." if mine.is_empty() else ("Pick now!" if can else "")
		var extra := {}
		if not mine.is_empty() and not can:
			extra["join_in"] = mine[0].opens - (30.0 - clock)
		_tell(p, "Marketplace: pick one card", info, "shop", {"players": faces}, row, [], -1.0, extra)

func _pick(p, index: int) -> void:
	var mine := waiting.filter(func(e): return e.player == p)
	if mine.is_empty() or not mine[0].open or offer[index] == "":
		return
	waiting.erase(mine[0])
	var id: String = offer[index]
	offer[index] = ""
	stamps[index] = "Taken by %s" % p.name
	if p.hand.size() < Rules.HAND_SIZE:
		p.hand.append(id)
	else:
		p.bag.append(id)
	if p.peer == 0:  # bots portal weeds and swap new cards in
		if Cards.DB[id].has("portal"):
			p.hand.erase(id)
			p.bag.erase(id)
			_portal(p, id)
		while p.hand.size() + p.bag.size() > Rules.MAX_CARDS:
			if p.hand.is_empty() or p.bag.is_empty():
				_portal(p, p.bag.pop_back() if p.hand.is_empty() else p.hand.pop_back())
				continue
			var slot: int = randi() % p.hand.size()
			var old: String = p.hand[slot]
			p.hand[slot] = p.bag.pop_back()
			_portal(p, old)
	if waiting.is_empty() or offer.all(func(c): return c == ""):
		clock = minf(clock, 1.5)
	_show_draft()
