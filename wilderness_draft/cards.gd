extends RefCounted
# Add new cards here. Tier 2 joins the shared deck at draft 2, tier 3 at draft 4.
const DB := {
	"shield": {"name": "Wooden Shield", "defense": 4, "agility": 1},
	"dagger": {"name": "Bronze Dagger", "strength": 5, "tag": "dagger", "combo": 3},
	"sword": {"name": "2H Bronze Sword", "strength": 7},
	"pickaxe": {"name": "Bronze Pickaxe", "strength": 4, "rune": 1},
	"bone": {"name": "Bone Dagger", "cost": 1, "strength": 4, "tag": "dagger", "strip": true, "text": "Removes enemy Defense"},
	"hoard": {"name": "Essence Hoarding", "rune": 2, "agility": 2, "heal": 2},
	"crab": {"name": "Cooked Crab", "heal": 20, "consume": true, "text": "Single use"},
	"crossbow": {"name": "Bronze Crossbow", "bow": true, "agi_half": 1, "text": "Damage: half Agility +1"},
	"fletch": {"name": "Arrow Fletch", "agility": 2, "defense": 3},
	"staff": {"name": "Magic Staff", "strength": 2, "rune": 2},
	"air": {"name": "Air Blast", "cost": 1, "strength": 6, "pierce": true, "text": "Ignores Defense"},
	"iron_dagger": {"name": "Iron Dagger", "tier": 2, "strength": 5, "tag": "dagger", "combo": 5},
	"iron_crossbow": {"name": "Iron Crossbow", "bow": true, "tier": 2, "agi_half": 4, "text": "Damage: half Agility +4"},
	"dart": {"name": "Iron Dart", "tier": 2, "agility": 1, "strength": 4, "hit_damage": 2, "text": "If it hits HP: +2 damage"},
	"kite": {"name": "Iron Kite Shield", "tier": 2, "need_agi": 10, "defense": 10, "def_half": true, "text": "Damage: half your Defense"},
	"battlestaff": {"name": "Magic Battlestaff", "tier": 2, "strength": 2, "rune": 1, "hit_rune": 2, "text": "If it hits HP: +2 Rune"},
	"confuse": {"name": "Confuse", "tier": 2, "cost": 2, "confuse": true, "text": "Enemy's next card fizzles"},
	"wind": {"name": "Wind Blast", "tier": 2, "cost": 1, "strength": 10, "pierce": true, "text": "Ignores Defense"},
	"backpack": {"tier": 3, "name": "Ranger Backpack", "need_agi": 20, "agility": 1, "buff": "backpack", "text": "First Bow/Crossbow that\nhits HP is refunded"},
	"obsidian": {"tier": 3, "name": "Obsidian Armor", "defense": 4, "buff": "obsidian", "text": "Later cards: +4 Defense"},
	"hat": {"tier": 3, "name": "Magic Hat", "rune": 1, "buff": "hat", "text": "Later cards: deal\ndamage equal to Rune"},
	"amulet": {"tier": 3, "name": "Magic Amulet", "rune": 2, "defense": 3, "buff": "amulet", "text": "Later cards: +1 Rune"},
	"trident": {"tier": 3, "name": "Trident of Rune", "rune_mult": 3, "text": "Spend all Rune:\n3 damage each"},
	"torso": {"tier": 3, "name": "Stealth Torso", "defense": 2, "buff": "torso", "text": "Daggers: +3 damage"},
	"ring": {"tier": 3, "name": "Unleasher Ring", "buff": "ring", "text": "First damage of the round\nis 2x if 30 or more"},
	"gloves": {"tier": 3, "name": "Dragonhide Gloves", "rune": 1, "agility": 2, "buff": "gloves", "text": "Later cards: heal 1"},
	"s_dagger": {"tier": 3, "name": "Saphorite Dagger", "strength": 7, "tag": "dagger", "stack_combo": 3, "text": "After a dagger: +3 per\ndagger played this round"},
	"s_crossbow": {"tier": 3, "name": "Saphorite Crossbow", "bow": true, "agi_75": 4, "text": "Damage: 75% Agility +4"},
	"whimsey": {"tier": 3, "name": "Whimsey Bow", "bow": true, "strength": 15, "twice": true, "text": "Plays twice"},
	"light": {"tier": 3, "name": "Light Sword", "cost": 2, "strength": 10, "drain": 2, "text": "Enemy loses 2 Rune"},
	"mjolnir": {"tier": 3, "name": "Godly Mjolnir", "strength": 10, "mjolnir": true, "text": "Its HP damage is added to\nyour later damage cards"},
	"crumble": {"tier": 3, "name": "Crumble Human", "cost": 2, "strength": 15, "execute": true, "text": "2x vs 0 Defense"},
	"curse": {"name": "Curse", "tier": 2, "cost": 2, "curse": true, "text": "Enemy discards 1"},
	"iron_pickaxe": {"name": "Iron Pickaxe", "tier": 2, "strength": 6, "rune": 2},
	"s_pickaxe": {"name": "Saphorite Pickaxe", "tier": 3, "strength": 8, "rune": 4},
	"prep": {"name": "Teleport Prep", "tier": 3, "prep": true, "text": "No wait next draft"},
	"bloodbend": {"name": "Bloodbend Armor", "tier": 4, "rune": 6, "bloodbend": true, "text": "Heal 2x Rune"},
	"hood": {"name": "Blighted Hood", "tier": 4, "rune": 6, "hood": true, "text": "Double Rune now and\nafter your next card"},
	"ballista": {"name": "Void Ballista", "tier": 4, "void": true, "text": "Half Agility damage per\nBow/Crossbow played"},
	"dodge": {"name": "Dodge", "tier": 4, "need_agi": 30, "heal": 10, "dodge": true, "text": "Enemy card fizzles"},
	"helm": {"name": "Unleasher Helm", "tier": 4, "buff": "helm", "text": "Later cards: heal\ndamage dealt"},
	"heat": {"name": "Heat Cape", "tier": 4, "strength": 6, "heat": true, "text": "Halve next 2 enemy cards"},
	"enchant": {"name": "Enchant Bow", "tier": 4, "cost": 2, "buff": "enchant", "text": "Bows: 50% ignore Defense\n20% +15% enemy HP"},
	"tocombat": {"name": "Cards to Combat", "tier": 4, "combat": true, "heal": 10, "text": "Discard 1, +20 Rune\n+1 Combat Level"},
	"steal": {"name": "Telekinetic Steal", "tier": 4, "cost": 8, "steal": true, "text": "Steal an enemy card"},
	"stun": {"name": "Stun", "tier": 4, "cost": 4, "stun": true, "text": "Enemy loses 2 turns"},
	"spirit": {"name": "Spirit Shield", "tier": 4, "def_cost": 10, "spirit": true, "text": "Cost: 10 Defense\n+20 then double Defense\nBlocks Steal/Stun/Confuse"},
	"v_shield": {"name": "Verdeorite Square Shield", "tier": 4, "defense": 15, "agility": 1, "rune": 1},
	"v_dagger": {"name": "Verdeorite Dagger", "tier": 4, "strength": 7, "tag": "dagger", "stack_combo": 7, "text": "After a dagger: +7 per\ndagger played"},
	"v_crossbow": {"name": "Verdeorite Crossbow", "tier": 4, "bow": true, "agi_full": 4, "text": "Damage: Agility +4"},
	"v_pickaxe": {"name": "Verdeorite Pickaxe", "tier": 4, "strength": 10, "rune": 8},
	"wave": {"name": "Magic Wave", "tier": 4, "cost": 2, "strength": 20, "pierce": true, "text": "Ignores Defense"},
	"vuln": {"name": "Vulnerability", "tier": 4, "cost": 2, "vuln": true, "text": "Enemy: no Defense gain\nfor 2 cards"},
	"barrage": {"name": "Barrage of Ice", "tier": 5, "cost": 4, "strength": 30, "pierce": true, "curse": true, "text": "Ignores Defense\nEnemy discards 1"},
	"vengeance": {"name": "Vengeance", "tier": 5, "cost": 2, "vengeance": true, "text": "If next enemy card kills:\nlive at 30, deal 50.\nCard is lost"},
	"reanimate": {"name": "Master Reanimation", "tier": 5, "cost": 4, "reanimate": true, "text": "2 temporary copies of\nyour first card"},
	"robes": {"name": "Ancestor Robes", "tier": 5, "rune": 15, "buff": "robes", "text": "Rune costs -2"},
	"boots": {"name": "Magicbark Boots", "tier": 5, "rune": 2, "boots": true, "text": "Gain Defense = Rune"},
	"gloryful": {"name": "Gloryful Amulet", "tier": 5, "defense": 2, "rune": 1, "glory": true, "text": "Turn all Rune\ninto Agility"},
	"ultrafire": {"name": "Ultrafire Shield", "tier": 5, "need_agi": 20, "defense": 15, "buff": "ultrafire", "text": "Blocked damage\nheals you"},
	"u_kite": {"name": "Ultimite Kiteshield", "tier": 5, "need_agi": 10, "agility": 10, "defense": 20, "buff": "reflect", "text": "Blocked damage also\nhits the enemy"},
	"ultimite_dagger": {"name": "Ultimite Dagger", "tier": 5, "strength": 15, "tag": "dagger", "echo": true, "text": "After a dagger: repeat\nper dagger played"},
	"u_crossbow": {"name": "Ultimite Crossbow", "tier": 5, "bow": true, "agi_150": 4, "text": "Damage: 150% Agility +4"},
	"u_pickaxe": {"name": "Ultimite Pickaxe", "tier": 5, "strength": 15, "rune": 15},
	"whip": {"name": "Dark Whip", "tier": 5, "whip": true, "text": "After dagger: 30 damage\nAfter shield: 10 damage,\n+15 Defense, +15 HP"},
	"greataxe": {"name": "Cursed Greataxe", "tier": 5, "axe": true, "text": "Damage: 0 to HP lost.\nRoll 0 and you DIE"},
	"quiver": {"name": "Blessed Quiver", "tier": 5, "buff": "quiver", "text": "Later cards: deal\nhalf Agility"},
	"dragonbow": {"name": "Dragonflight Bow", "tier": 5, "bow": true, "need_agi": 50, "strength": 45, "twice": true, "text": "Plays twice"},
	"redclaws": {"name": "Heated Redclaws", "tier": 5, "strength": 25, "twice": true, "claws": true, "text": "Plays twice. Defense =\ndamage (2x on HP)"},
	"lobster": {"name": "Buttered Lobster", "tier": 3, "heal": 40, "consume": true, "text": "Single use"},
	"hardsteel": {"name": "Hardsteel Weed", "tier": 3, "portal": "def", "text": "Portal: +1 starting\nDefense"},
	"magiflicker": {"name": "Magiflicker Weed", "tier": 3, "portal": "rune", "text": "Portal: +1 starting\nRune"},
	"vitalis": {"name": "Vitalis Weed", "tier": 3, "portal": "heal", "text": "Portal: heal 2"},
	"quickster": {"name": "Quickster Weed", "tier": 3, "portal": "agi", "text": "Portal: +1 Agility"},
	"bulkirm": {"name": "Bulkirm Weed", "tier": 3, "portal": "cl", "text": "Portal: +1 extra\nCombat Level"},
	"squid": {"name": "Bitesized Squid", "tier": 3, "heal": 10, "consume": true, "squid": true, "text": "Enemy loses 1 turn\nSingle use"},
	"pizza": {"name": "Twoslice Pizza", "tier": 3, "heal": 3, "pizza": true, "text": "First play: get a\ntemporary copy"},
	"tea": {"name": "Gods Tea", "tier": 3, "heal": 5, "agility": 5, "defense": 5, "consume": true, "text": "Single use"},
	"coconut": {"name": "Party Coconut", "tier": 3, "heal": 2, "consume": true, "coconut": true, "text": "Gain a random Weed\nSingle use"},
	"seaweed": {"name": "Edible Seaweed", "tier": 3, "portal": "food", "text": "Portal: gain a\nrandom food"},
	"simple_ring": {"name": "Simple Ring", "tier": 1, "consume": true, "grants": 2, "text": "Gain a random\nPower 2 card\nSingle use"},
	"holy_ring": {"name": "Holy Ring", "tier": 2, "consume": true, "grants": 3, "text": "Gain a random\nPower 3 card\nSingle use"},
	"power_ring": {"name": "Power Ring", "tier": 3, "consume": true, "grants": 4, "text": "Gain a random\nPower 4 card\nSingle use"},
	"glory_ring": {"name": "Glory Ring", "tier": 4, "consume": true, "grants": 5, "text": "Gain a random\nPower 5 card\nSingle use"},
	"ultra_ring": {"name": "Ultra Ring", "tier": 5, "consume": true, "grants": 6, "text": "Gain a random\nPower 6 card\nSingle use"},
	"ogd": {"name": "Ogd Sword", "tier": 6, "strength": 75, "lifesteal": true, "text": "Heal HP damage dealt"},
	"bastion": {"name": "Diane's Bastion", "tier": 6, "defense": 100, "strength": 25, "text": "In hand: start each\nfight with 50 Defense"},
	"scythe": {"name": "Blacksteel Scythe", "tier": 6, "strength": 25, "scythe": true, "text": "Replays 2-6 times"},
	"sledge": {"name": "Cement Sledge", "tier": 6, "strength": 50, "strip": true, "sledge": true, "text": "Removes enemy Defense\nGain a temporary copy"},
	"a_pickaxe": {"name": "Ancient Pickaxe", "tier": 6, "strength": 25, "rune": 200},
	"demon_bow": {"name": "Demon Bow", "tier": 6, "bow": true, "agi_200": 10, "twice": true, "text": "Damage: 200% Agility +10\nPlays twice"},
	"nature": {"name": "Nature's Blessing", "tier": 6, "nature": true, "text": "Damage: half Agility\n+ half Rune. Gain it\nas HP and Defense"},
	"sceptre": {"name": "Evil Dark Sceptre", "tier": 6, "strength": 15, "buff": "sceptre", "text": "Later cards: +20% damage"},
	"twins": {"name": "Staff of Twins", "tier": 6, "twins": true, "text": "Discard 2 of yours.\nDamage: Power x20 each"},
	"pure_silk": {"name": "Pure Silk", "tier": 2, "consume": true, "gold": 3, "text": "Gain 3 Gold\nSingle use"},
	"air_alchemy": {"name": "Air Alchemy", "tier": 3, "gold": 1, "cl": 1, "text": "+1 Gold\n+1 Combat Level"},
	"money_moves": {"name": "Money Moves", "tier": 5, "gold_cost": 2, "dodge": true, "coconut": true, "text": "Cost: 2 Gold\nEnemy card fizzles\nGain a random Weed"},
}
const WEEDS := ["hardsteel", "magiflicker", "vitalis", "quickster", "bulkirm"]
const FOODS := ["coconut", "tea", "pizza", "squid", "lobster", "crab"]
const ONCE_PER_COMBAT := ["backpack", "obsidian", "hat", "amulet", "torso", "ring", "gloves", "mjolnir", "helm", "heat", "enchant", "vengeance", "reanimate", "robes", "ultrafire", "quiver"]
const COPIES_IN_SHARED_DECK := 40
const STARTERS := {
	"Melee": ["dagger", "shield", "sword"],
	"Ranged": ["crossbow", "fletch", "shield"],
	"Magic": ["staff", "air", "shield"],
}

static func ids_for_tier(tier: int) -> Array:
	return DB.keys().filter(func(id): return DB[id].get("tier", 1) == tier)

static func describe(id: String) -> String:
	var c: Dictionary = DB[id]
	var text: String = c["name"]
	if c.has("cost"):
		text += "\nCost: %d Rune" % c["cost"]
	if c.has("need_agi"):
		text += "\nNeeds %d Agility" % c["need_agi"]
	for stat in ["strength", "defense", "agility", "rune", "heal"]:
		if c.has(stat):
			text += "\n+%d %s" % [c[stat], "HP" if stat == "heal" else stat.capitalize()]
	if c.has("combo"):
		text += "\n+%d after a %s" % [c["combo"], c["tag"]]
	if id in ONCE_PER_COMBAT:
		text += "\n(1 per combat)"
	if c.has("text"):
		text += "\n" + c["text"].replace("\n", " ")
	return text
