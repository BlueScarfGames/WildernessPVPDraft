extends RefCounted
# Game rules only, no UI, so a server can run this later.
const Cards = preload("res://cards.gd")
const Quests = preload("res://quests.gd")
const START_HEALTH := 200
const HAND_SIZE := 5
const MAX_CARDS := 10  # 5 in hand + 5 in the Card Bank

class Player:
	var name := ""
	var cls := ""
	var quests: Array = []
	var offer: Array = []
	var loot: Array = []
	var armor := 0
	var sales := 0
	var zero := false
	var slain := false
	var gold := 0       # lasts the whole game
	var sold := false   # one sale per bank phase
	var market: Array = []  # private offers, kept until bought
	var peer := 0       # 0 = bot
	var start_def := 0
	var start_rune := 0
	var hp_lost := 0     # whole game
	var first_card := ""
	var vengeance := false
	var pizza_copied := false
	var sledge_copies := 0
	var stolen: Array = []
	var heat := 0        # enemy cards that are still halved against me
	var vulnerable := 0  # my cards that cannot gain Defense
	var skip := 0
	var hood := 0
	var bow_plays := 0
	var warded := false
	var prep := false    # lasts until the next draft
	var splats: Array = []  # [HP damage, blocked] hits for the UI
	var used: Array = []
	var health := START_HEALTH
	var defense := 0
	var rune := 0
	var confused := false
	var agility := 0
	var combat_level := 0
	var hand: Array[String] = []   # brought into combat
	var bag: Array[String] = []    # reserve
	var queue: Array[String] = []  # unplayed this combat
	var last_tag := ""
	var buffs := {}
	var daggers := 0
	var refunds := 0
	var mjolnir := 0
	var has_dealt := false

static func start_combat(p: Player) -> void:
	p.defense = p.start_def + 50 * p.hand.count("bastion")
	p.rune = p.start_rune
	p.first_card = ""
	p.vengeance = false
	p.pizza_copied = false
	p.armor = 0
	if Quests.has(p, "bulwark"):
		p.defense += 40
	if Quests.has(p, "song"):
		p.rune += p.combat_level
	p.sledge_copies = 0
	p.confused = false
	p.last_tag = ""
	p.buffs.clear()
	p.used.clear()
	p.stolen.clear()
	p.heat = 0
	p.vulnerable = 0
	p.skip = 0
	p.hood = 0
	p.bow_plays = 0
	p.warded = false
	p.splats.clear()
	p.daggers = 0
	p.refunds = 0
	p.mjolnir = 0
	p.has_dealt = false
	p.queue = p.hand.duplicate()

static func cost_of(p: Player, c: Dictionary) -> int:
	return maxi(0, int(c.get("cost", 0)) - 2 * int(p.buffs.get("robes", 0)))

static func can_play(p: Player, id: String) -> bool:
	var c: Dictionary = Cards.DB[id]
	if id in p.used:
		return false
	return p.gold >= int(c.get("gold_cost", 0)) and p.defense >= int(c.get("def_cost", 0)) and p.rune >= cost_of(p, c) and p.agility >= int(c.get("need_agi", 0))

static func bot_choice(p: Player) -> int:
	var good: Array = []
	for i in p.queue.size():
		if can_play(p, p.queue[i]) and not (p.queue[i] == "greataxe" and p.hp_lost < 30):
			good.append(i)
	return good.pick_random() if not good.is_empty() else randi() % p.queue.size()

# Returns [HP damage, blocked]. The ring checks the amount before multipliers.
static func hit(a: Player, d: Player, base: int, mult := 1, pierce := false) -> Array:
	if base <= 0:
		d.splats.append([0, 0])
		return [0, 0]
	var amount := base * mult
	if not a.has_dealt and base >= 30:
		for i in int(a.buffs.get("ring", 0)):
			amount *= 2
	a.has_dealt = true
	if d.heat > 0:
		amount /= 2
	if Quests.has(d, "ascension"):
		amount = maxi(0, amount - d.rune)
	var blocked := 0 if pierce else mini(d.defense, amount)
	d.defense -= blocked
	var lost := mini(d.health, amount - blocked)
	d.hp_lost += lost
	d.health = maxi(0, d.health - (amount - blocked))
	if d.buffs.has("ultrafire") and d.health > 0:
		Quests.heal(d, blocked, a)
	var back := blocked * int(d.buffs.get("reflect", 0))
	if back > 0:  # reflected damage is not reflected again
		var stopped := mini(a.defense, back)
		a.defense -= stopped
		a.hp_lost += mini(a.health, back - stopped)
		a.health = maxi(0, a.health - (back - stopped))
		a.splats.append([back - stopped, stopped])
	d.splats.append([amount - blocked, blocked])
	Quests.add(d, "hurt", lost)
	return [amount - blocked, blocked]

static func play(a: Player, d: Player, index: int) -> String:
	var id: String = a.queue.pop_at(index)
	var c: Dictionary = Cards.DB[id]
	var warded := id in ["steal", "stun", "confuse"] and (a.warded or d.warded)
	if a.confused or warded or not can_play(a, id):
		_tick(a, d)
		a.confused = false
		a.last_tag = ""
		return "%s's %s fizzled!" % [a.name, c["name"]]
	a.rune -= cost_of(a, c)
	a.gold -= int(c.get("gold_cost", 0))
	Quests.spend(a, int(c.get("gold_cost", 0)))
	Quests.gold(a, int(c.get("gold", 0)))
	Quests.add(a, "cards", 1)
	Quests.add(a, "spent", cost_of(a, c))
	if id in Cards.FOODS or id == "seaweed":
		Quests.add(a, "food", 1)
	for pair in [["Pickaxe", "pickaxe"], ["Crossbow", "crossbow"], [" Ring", "ring"]]:
		if pair[0] in c["name"]:
			Quests.add(a, pair[1], 1)
	if Quests.has(a, "studies"):
		Quests.rune(a, 2)
	a.combat_level += int(c.get("cl", 0))
	if id in Cards.ONCE_PER_COMBAT:
		a.used.append(id)
	if c.has("consume"):
		if id in a.stolen:
			a.stolen.erase(id)
		else:
			a.hand.erase(id)
	a.defense -= int(c.get("def_cost", 0))
	var hood_now := a.hood
	a.hood = 0
	var note := ""

	var tag: String = c.get("tag", "")
	var strength: int = c.get("strength", 0)
	var bonus_def := 0
	var bonus_heal := 0
	if c.has("whip"):
		if a.last_tag == "dagger":
			tag = "dagger"
			strength = 30
		elif a.last_tag == "shield":
			strength = 10
			bonus_def = 15
			bonus_heal = 15
	if tag == "" and "hield" in c["name"]:
		tag = "shield"
	var casts := 2 if c.has("twice") else 1
	if c.has("echo") and a.last_tag == "dagger":
		casts += a.daggers
	if c.has("scythe"):
		casts += randi_range(2, 6)
	if tag == "dagger":
		Quests.add(a, "dagger", 1)
		if Quests.has(a, "thief"):
			casts += 1
	if a.first_card == "" and Quests.has(a, "robbery"):
		casts += 1
	var total := 0
	var total_blocked := 0
	var hat_damage := 0
	var hat_blocked := 0
	var hat_active := int(a.buffs.get("hat", 0)) > 0
	var landed := false
	for cast in casts:
		Quests.rune(a, int(c.get("rune", 0)))
		if a.vulnerable == 0:
			var guard: int = int(c.get("defense", 0)) + bonus_def + 4 * int(a.buffs.get("obsidian", 0))
			if "hield" in c["name"] and Quests.has(a, "dwarf"):
				guard += 5
			Quests.armor(a, guard)
			if c.has("spirit"):
				Quests.armor(a, a.defense + 40)
		Quests.agi(a, int(c.get("agility", 0)))
		Quests.heal(a, int(c.get("heal", 0)) + bonus_heal, d)
		if c.has("confuse"):
			d.confused = true
		if c.has("strip"):
			d.defense = 0
		if c.has("drain"):
			d.rune = maxi(0, d.rune - int(c["drain"]))

		if c.has("spirit"):
			a.warded = true
		if c.has("bloodbend"):
			Quests.heal(a, a.rune * 2, d)
		if c.has("hood"):
			Quests.rune(a, a.rune)
			a.hood += 1
		if c.has("heat"):
			a.heat = 2
		if c.has("dodge"):
			d.confused = true
		if c.has("vuln"):
			d.vulnerable = 2
		if c.has("stun"):
			d.skip += 2
		if c.has("prep"):
			a.prep = true
		if c.has("combat"):
			if not a.queue.is_empty():
				note += " - discarded %s" % Cards.DB[a.queue.pop_at(randi() % a.queue.size())]["name"]
				Quests.add(a, "discard", 1)
			Quests.rune(a, 20)
			a.combat_level += 1
		if (c.has("curse") or c.has("steal")) and not d.queue.is_empty():
			var taken: String = d.queue.pop_at(randi() % d.queue.size())
			if c.has("steal"):
				a.queue.append(taken)
				a.stolen.append(taken)
			else:
				Quests.add(d, "discard", 1)
			note += " - %s %s" % ["stole" if c.has("steal") else "discarded", Cards.DB[taken]["name"]]

		if c.has("boots") and a.vulnerable == 0:
			Quests.armor(a, a.rune)
		if c.has("glory"):
			Quests.agi(a, a.rune)
			a.rune = 0
		if c.has("vengeance"):
			a.vengeance = true
		if c.has("squid"):
			d.skip += 1
		if c.has("pizza") and not a.pizza_copied:
			a.pizza_copied = true
			a.queue.append(id)
			a.stolen.append(id)
		if c.has("grants"):
			var gift: int = c["grants"]
			if gift < 6 and Quests.has(a, "ringcraft"):
				gift += 1
			a.bag.append(Cards.ids_for_tier(gift).pick_random())
			note += " - gained a Power %d card" % gift
		if c.has("coconut"):
			a.bag.append(Cards.WEEDS.pick_random())
		if c.has("reanimate") and a.first_card != "":
			for i in 2:
				a.queue.append(a.first_card)
				a.stolen.append(a.first_card)

		# Limited per combat, or the copies would copy themselves forever.
		if c.has("sledge") and a.sledge_copies < maxi(1, a.hand.count(id)):
			a.sledge_copies += 1
			a.queue.append(id)
			a.stolen.append(id)

		var damage := strength
		if c.has("agi_200"):
			damage += a.agility * 2 + int(c["agi_200"])
		if c.has("nature"):
			damage += a.agility / 2 + a.rune / 2
		if c.has("twins"):
			for i in mini(2, a.queue.size()):
				var gone: String = a.queue.pop_at(randi() % a.queue.size())
				damage += 20 * int(Cards.DB[gone].get("tier", 1))
				note += " - discarded %s" % Cards.DB[gone]["name"]
				Quests.add(a, "discard", 1)
		if c.has("agi_150"):
			damage += a.agility * 3 / 2 + int(c["agi_150"])
		var rolled_zero := false
		if c.has("axe"):
			damage = randi_range(0, a.hp_lost)
			rolled_zero = damage == 0
		var pierce := c.has("pierce")
		if c.has("agi_full"):
			damage += a.agility + int(c["agi_full"])
		if c.has("void"):
			damage += a.agility / 2 * a.bow_plays
		if c.has("agi_half"):
			damage += a.agility / 2 + int(c["agi_half"])
		if c.has("agi_75"):
			damage += a.agility * 3 / 4 + int(c["agi_75"])
		if c.has("def_half"):
			damage += a.defense / 2
		if c.has("rune_mult"):
			damage += a.rune * int(c["rune_mult"])
			a.rune = 0
		if tag == "dagger":
			damage += 3 * int(a.buffs.get("torso", 0))
			if a.last_tag == "dagger":
				damage += int(c.get("combo", 0)) + int(c.get("stack_combo", 0)) * a.daggers
		if c.has("bow"):
			a.bow_plays += 1
			if a.buffs.has("enchant"):
				pierce = pierce or randf() < 0.5
				if randf() < 0.2:
					damage += int(d.health * 0.15)
		if damage > 0:
			damage += a.mjolnir
			damage = damage * (10 + 2 * int(a.buffs.get("sceptre", 0))) / 10

		if damage > 0 and Quests.has(a, "dwarf"):
			damage += 3

		var mult := 2 if c.has("execute") and d.defense == 0 else 1
		var result := [0, 0]
		if damage > 0 or c.has("rune_mult") or c.has("void") or c.has("axe"):
			result = hit(a, d, damage, mult, pierce)
		var hp: int = result[0]
		if c.has("claws") and a.vulnerable == 0:
			Quests.armor(a, int(result[1]) + 2 * hp)
		if c.has("lifesteal"):
			Quests.heal(a, hp, d)
		if c.has("nature"):
			var drained := hp + int(result[1])
			Quests.heal(a, drained, d)
			if a.vulnerable == 0:
				Quests.armor(a, drained)
		if rolled_zero:
			a.health = 0
		total_blocked += int(result[1])
		if hp > 0:
			landed = true
			var extra := int(c.get("hit_damage", 0))
			if d.heat > 0:
				extra /= 2
			d.health = maxi(0, d.health - extra)
			d.hp_lost += extra
			hp += extra
			d.splats.back()[0] += extra
			Quests.rune(a, int(c.get("hit_rune", 0)))
			if c.has("mjolnir"):
				a.mjolnir += int(result[0])
		total += hp
		if "Crossbow" in c["name"]:
			Quests.add(a, "bowdmg", hp)

		# Effects from earlier cards trigger after each play.
		Quests.heal(a, int(a.buffs.get("gloves", 0)), d)
		Quests.rune(a, int(a.buffs.get("amulet", 0)))
		if cast == 0:
			for i in hood_now:
				Quests.rune(a, a.rune)
		var zapped := 0
		for i in int(a.buffs.get("hat", 0)):
			var zap := hit(a, d, a.rune)
			zapped += int(zap[0])
			hat_damage += int(zap[0])
			hat_blocked += int(zap[1])

		if a.buffs.has("quiver"):
			var arrow := hit(a, d, a.agility / 2 * int(a.buffs["quiver"]))
			zapped += int(arrow[0])
			total += int(arrow[0])
			total_blocked += int(arrow[1])
		if a.buffs.has("helm"):
			Quests.heal(a, hp + zapped, d)

	_tick(a, d)
	Quests.add(a, "damage", total)
	if d.health <= 0 and not d.slain:
		d.slain = true
		a.loot = d.hand.duplicate()
		Quests.add(a, "kill", 1)
	a.last_tag = tag
	if a.first_card == "" and not c.has("reanimate"):
		a.first_card = id
	if tag == "dagger":
		a.daggers += 1
	var refunded := false
	if c.has("bow") and a.refunds > 0:
		a.refunds -= 1
		if landed:
			a.queue.append(id)
			refunded = true
	if c.has("buff"):
		var buff: String = c["buff"]
		a.buffs[buff] = int(a.buffs.get(buff, 0)) + 1
		if buff == "backpack":
			a.refunds += 1

	var text := "%s played %s" % [a.name, c["name"]]
	if total + total_blocked > 0:
		text += ": %d damage (%d blocked)" % [total, total_blocked]
	if hat_active:
		text += " | Magic Hat: %d damage (%d blocked)" % [hat_damage, hat_blocked]
	text += note
	if refunded:
		text += " - refunded!"
	return text

static func _tick(a: Player, d: Player) -> void:
	d.heat = maxi(0, d.heat - 1)
	a.vulnerable = maxi(0, a.vulnerable - 1)
	if d.vengeance:
		d.vengeance = false
		if d.health <= 0:
			d.health = 30
			d.hand.erase("vengeance")
			hit(d, a, 50)

# Who acts after a has played. A stunned player loses the turn.
static func after_play(a: Player, d: Player) -> Player:
	if d.skip > 0:
		d.skip -= 1
		return a
	return d

static func goes_first(a: Player, b: Player) -> Player:
	if a.combat_level == b.combat_level:
		return a if randf() < 0.5 else b
	return a if a.combat_level > b.combat_level else b

static func auto_fight(a: Player, b: Player) -> void:
	start_combat(a)
	start_combat(b)
	var turn := goes_first(a, b)
	while a.health > 0 and b.health > 0 and not (a.queue.is_empty() and b.queue.is_empty()):
		var foe := b if turn == a else a
		if not turn.queue.is_empty():
			play(turn, foe, bot_choice(turn))
			turn = after_play(turn, foe)
		else:
			turn = foe
