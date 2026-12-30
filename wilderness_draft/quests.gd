extends RefCounted
# Quest data, progress and rewards. p is a Rules.Player (untyped to avoid a preload loop).
const Cards = preload("res://cards.gd")
# id: [power, name, goal, reward, progress key, target]
const DB := {
	"voracious": [2, "Voracious Assistance", "Eat 3 foods during combat rounds.", "Food may be used in the portal for the rest of the game.", "food", 3],
	"waterfall": [2, "Waterfall Mystery", "Take 30 damage.", "Heal 20 HP, gain 10 Agility, 3 Gold, 5 Combat Levels and a Power Ring.", "hurt", 30],
	"studies": [2, "Card Studies", "Play 11 cards during combat rounds.", "All cards played generate 2 Rune for the rest of the game.", "cards", 11],
	"dwarf": [2, "Dwarf's Quest", "Play 3 Pickaxe cards during combat rounds.", "Damage cards deal +3 and shields give +5 Defense.", "pickaxe", 3],
	"wizard": [2, "Wizard's House", "Deal 40 damage during combat rounds.", "Gain 50 HP and never wait to draft.", "damage", 40],
	"archer": [2, "Archer Mobsters", "Play 3 Crossbow cards during combat rounds.", "10 Agility. Crossbows give +1 extra Combat Level in the portal.", "crossbow", 3],
	"ringcraft": [2, "Ring Crafter", "Play 5 Ring cards during combat rounds.", "Rings give a card 1 Power higher (not Ultra Ring).", "ring", 5],
	"dragon": [4, "Dragon Killer", "Deal 50 damage with crossbows during combat rounds.", "Gain 50% of your Agility and a Ranger Backpack.", "bowdmg", 50],
	"hardcore": [4, "Hardcore Reset", "Play a combat round with zero cards.", "5 random Power 4 cards and 10 HP.", "zero", 1],
	"thief": [4, "Thief's Guild", "Play 5 dagger cards during combat rounds.", "Dagger cards play an additional time.", "dagger", 5],
	"bulwark": [4, "Between a Shield...", "Gain 30 Defense in one combat round.", "Start each combat round with 40 Defense.", "armor", 30],
	"shopper": [4, "Secret Shopper", "Gain 5 Gold.", "Gold spent also heals you and adds Combat Level. Sell two cards per turn.", "gold", 5],
	"mentor": [4, "Health Mentor", "Gain 50 HP.", "Healing is doubled, and in combat it also damages your opponent.", "healed", 50],
	"song": [4, "Mage's Song", "Spend 15 Rune on card costs during combat rounds.", "Start each combat round with Rune equal to your Combat Level.", "spent", 15],
	"slayer": [5, "Kill or Be Killed", "Kill another player.", "Gain the cards in their hand and 100 HP.", "kill", 1],
	"bet": [5, "Death's Bet", "Play a combat round with zero cards.", "5 random Power 6 cards and 25 Combat Levels.", "zero", 1],
	"potion": [5, "Potion Master", "Place 5 weeds into your portal.", "Each weed you portal gives a Party Coconut.", "weeds", 5],
	"ascension": [5, "Mage Ascension", "Earn 50 Rune during combat rounds.", "Enemy damage is reduced by your current Rune.", "earned", 50],
	"robbery": [5, "Highway Robbery", "Discard 3 cards during combat rounds.", "Your first card each turn plays an extra time.", "discard", 3],
	"course": [5, "Course Master", "Gain 20 Agility.", "All Agility gain is doubled.", "agi", 20],
	"peak": [5, "Mountain's Peak", "Play 3 food cards during combat rounds.", "Heal 50 HP, then double your health.", "food", 3],
}

static func of_power(power: int) -> Array:
	return DB.keys().filter(func(id): return DB[id][0] == power)

static func has(p, id: String) -> bool:
	return p.quests.any(func(q): return q.id == id and q.done)

static func accept(p, id: String) -> void:
	p.quests.append({"id": id, "n": 0, "done": false})

static func add(p, key: String, amount: int) -> void:
	for q in p.quests:
		if not q.done and DB[q.id][4] == key and amount > 0:
			q.n = mini(q.n + amount, DB[q.id][5])
			if q.n >= DB[q.id][5]:
				q.done = true
				_reward(p, q.id)

static func heal(p, amount: int, foe = null) -> void:
	if amount <= 0:
		return
	var mentor := has(p, "mentor")
	if mentor:
		amount *= 2
	p.health += amount
	add(p, "healed", amount)
	if mentor and foe:
		var blocked: int = mini(foe.defense, amount)
		foe.defense -= blocked
		foe.health = maxi(0, foe.health - (amount - blocked))
		foe.splats.append([amount - blocked, blocked])

static func agi(p, amount: int) -> void:
	if has(p, "course"):
		amount *= 2
	p.agility += amount
	add(p, "agi", amount)

static func rune(p, amount: int) -> void:
	p.rune += amount
	add(p, "earned", amount)

static func armor(p, amount: int) -> void:
	p.defense += amount
	p.armor += amount
	var best: int = p.armor
	for q in p.quests:
		if q.id == "bulwark" and not q.done:
			add(p, "armor", best - q.n)

static func gold(p, amount: int) -> void:
	p.gold += amount
	add(p, "gold", amount)

static func spend(p, amount: int) -> void:
	if amount > 0 and has(p, "shopper"):
		heal(p, amount)
		p.combat_level += amount

static func _reward(p, id: String) -> void:
	match id:
		"waterfall":
			heal(p, 20)
			agi(p, 10)
			gold(p, 3)
			p.combat_level += 5
			p.bag.append("power_ring")
		"wizard": heal(p, 50)
		"archer": agi(p, 10)
		"dragon":
			agi(p, p.agility / 2)
			p.bag.append("backpack")
		"hardcore":
			for i in 5:
				p.bag.append(Cards.ids_for_tier(4).pick_random())
			heal(p, 10)
		"slayer":
			p.bag.append_array(p.loot)
			heal(p, 100)
		"bet":
			for i in 5:
				p.bag.append(Cards.ids_for_tier(6).pick_random())
			p.combat_level += 25
		"peak":
			heal(p, 50)
			p.health *= 2
