extends RefCounted

const FLEX_SLOTS := ["gear1", "gear2", "gear3", "gear4", "gear5"]
const WEAPON_SLOTS := ["main", "off", "ranged"]
const BAG_SLOTS := ["bag1", "bag2", "bag3", "bag4"]
const SLOTS := FLEX_SLOTS + WEAPON_SLOTS + BAG_SLOTS
const MATERIALS := ["Cosmetic", "Cloth", "Leather", "Mail", "Plate"]
const CLASS_LIMITS := {
	"Warrior": 4, "Paladin": 4, "Death Knight": 4,
	"Hunter": 3, "Shaman": 3, "Primalist": 3,
	"Druid": 2, "Rogue": 2, "Bard": 2,
	"Priest": 1, "Mage": 1, "Warlock": 1, "Psion": 1, "Scion": 1,
}
const SHIELD_CLASSES := ["Warrior", "Paladin", "Shaman", "Primalist", "Bard", "Psion"]
const ACCESSORIES := [2, 11, 12, 23, 28]
const GARMENTS := [1, 3, 5, 6, 7, 8, 9, 10, 16, 20]

static func slots_for(item: Dictionary, titan_grip: bool = false) -> Array:
	if item.get("origin_offhand",false): return ["off"]
	if int(item.get("bag", 0)) > 0:
		return BAG_SLOTS
	match int(item.get("type", 0)):
		0: return []
		13: return ["main", "off"]
		14: return ["off"]
		15, 25, 26: return ["ranged"]
		17: return ["main", "off"] if titan_grip else ["main"]
		21: return ["main"]
		22: return ["off"]
		18, 27: return BAG_SLOTS
		1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 16, 19, 20, 23, 28: return FLEX_SLOTS
	return []

static func is_weapon(item: Dictionary) -> bool:
	return int(item.get("class", -1)) != 4 and int(item.get("type", 0)) in [13, 15, 17, 21, 22, 25, 26]

static func material(item: Dictionary) -> int:
	var inventory := int(item.get("type", 0))
	if inventory not in GARMENTS:
		return 0
	if int(item.get("class", 0)) == 4:
		return clampi(int(item.get("subclass", 0)), 0, 4)
	return 1 if item.get("category", "") == "Armor" else 0

static func armor_limit(job: String) -> String:
	return MATERIALS[int(CLASS_LIMITS.get(job, 4))]

static func restriction(member: Dictionary, item: Dictionary) -> String:
	var job: String = member.get("class", "")
	if not CLASS_LIMITS.has(job):
		return ""
	if int(item.get("type", 0)) == 14 and job not in SHIELD_CLASSES:
		return "%s cannot equip shields." % job
	var rank := material(item)
	if rank > int(CLASS_LIMITS[job]):
		return "%s can equip up to %s armor." % [job, armor_limit(job)]
	return ""

const EPIC := 4

static func quality(item: Dictionary) -> int:
	return clampi(int(item.get("quality", 1)), 0, EPIC)

static func tune_warcraft(item: Dictionary) -> void:
	var group := int(item.get("class", 0))
	var type := int(item.get("type", 0))
	var rarity := quality(item)
	item.quality = rarity
	tune_requirements(item)
	var level := int(item.get("gear_level", 1))
	var tier := 0 if level <= 10 else 1 if level <= 30 else 2 if level <= 50 else 3 if level <= 60 else 4 if level <= 70 else 5
	if group == 2 and is_weapon(item):
		var family := int(item.get("subclass", -1))
		item.stat = weapon_stat(item)
		var profile := [6, 6, 8, 10, 12, 20]
		if family in [15, 16, 19]:
			profile = [4, 6, 8, 10, 10, 12]
		elif type in [15, 17, 26]:
			profile = [8, 8, 10, 12, 20, 20]
		item.damage = profile[tier]
		item.diceCount = 1
		if tier >= 3 and family in [1, 5, 8, 18]:
			item.damage = [6, 8, 10][tier - 3]
			item.diceCount = 2
	var rank := material(item)
	item.armor_flat = 0
	item.armor_die = 0
	if type == 14:
		item.armor_die = [6, 6, 6, 8, 8, 10][tier]
	elif rank > 0:
		# Reserve larger rolls for body armor so five gear slots don't swamp attacks.
		if type in [5, 20]:
			item.armor_die = [[0, 0, 4, 4, 4, 6], [0, 4, 4, 4, 6, 6],
				[4, 4, 4, 6, 6, 8], [6, 6, 6, 8, 8, 10]][rank - 1][tier]
		elif type == 7 and rank >= 3:
			item.armor_die = 6 if rank == 4 else 4
		if not item.armor_die:
			item.armor_flat = 2 if rank == 4 and type in [1, 3] else 1
	item.armor = 0
	if type in ACCESSORIES:
		for row: Array in item.get("stats", []):
			match row[0]:
				"Stamina":
					item.health_bonus = 2 if rarity >= 3 else 1
				"Spell power", "Healing":
					if type == 2:
						item.arcana_bonus = 1
					elif str(item.get("bonus", "")).is_empty():
						item.bonus = "Intellect"
				"Intellect", "Spell penetration":
					if type == 2:
						item.arcana_bonus = 1
				"Critical strike", "Hit", "Haste", "Attack Power":
					if str(item.get("bonus", "")).is_empty():
						item.bonus = "Agility"

static func reduction(item: Dictionary) -> Vector3i:
	if item.has("armor_die") or item.has("armor_flat"):
		var sides := maxi(0, int(item.get("armor_die", 0)))
		return Vector3i(maxi(0, int(item.get("armor_flat", 0))), sides, 1 if sides > 1 else 0)
	var legacy := int(item.get("armor", 0))
	if legacy in [4, 6, 8, 10, 12, 20]:
		return Vector3i(0, legacy, clampi(int(item.get("diceCount", 1)), 1, 24))
	return Vector3i(clampi(legacy, 0, 3), 0, 0)

static func dice_expression(dice: Dictionary, flat: int) -> String:
	var terms := PackedStringArray()
	var sides := dice.keys()
	sides.sort()
	sides.reverse()
	for die: int in sides:
		var count := int(dice[die])
		if flat and count>1:
			for i in range(count): terms.append("d%d" % die)
		else:
			terms.append(("%d" % count if count > 1 else "") + ("d%d" % die))
	if flat > 0 or terms.is_empty():
		terms.append(str(flat))
	return " + ".join(terms) + (" − %d" % absi(flat) if flat < 0 and not dice.is_empty() else "")

static func reduction_text(profile: Vector3i) -> String:
	return dice_expression({profile.y: profile.z} if profile.z > 0 else {}, profile.x)

static func supply(item: Dictionary) -> Dictionary:
	if item.has("effect"):
		var ap := 3 if int(item.get("subclass", -1)) == 5 else 1 if int(item.get("subclass", -1)) in [1, 2, 3] else 0
		return item.effect.merged({"ap": ap})
	var name := str(item.get("name", "")).to_lower()
	var icon := str(item.get("icon", ""))
	var group := int(item.get("class", -1))
	var subtype := int(item.get("subclass", -1))
	var tier := clampi(int(item.get("item_level", 1)) / 20, 0, 3)
	if not name.begins_with("schematic:") and (group == 7 and subtype in [2, 3] or group == 0):
		if "target dummy" in name:
			return {"kind": "decoy"}
		if "bomb" in name or "grenade" in name or "dynamite" in name or subtype == 2 and icon.begins_with("inv_misc_bomb"):
			return {"kind": "explosive", "die": 6 if tier < 2 else 8}
	return {}

static func supply_description(effect: Dictionary) -> String:
	var description := supply_effect_text(effect)
	var ap := int(effect.get("ap", 0))
	return "%s %d AP in combat." % [description, ap] if ap > 0 else description

static func supply_effect_text(effect: Dictionary) -> String:
	if int(effect.get("radius", 0)) > 0:
		var personal := effect.duplicate()
		personal.erase("radius")
		return "Splash · %d ft. %s" % [effect.radius, supply_effect_text(personal)]
	match effect.get("kind", ""):
		"heal": return "Recover up to %d health." % effect.amount
		"mana": return "Restore up to %d Mana." % effect.amount
		"rejuvenate": return "Recover up to %d health and %d Mana." % [effect.amount, effect.mana]
		"stat": return "+%d to the next %s d20 check. Bonuses of the same type do not stack." % [effect.get("amount", 1), effect.stat]
		"guard": return "+%d damage reduction on the next armor defense." % effect.get("amount", 2)
		"stamina": return "+%d maximum health until the next rest." % effect.get("amount", 3)
		"decoy": return "+4 flat damage reduction against the next hit you defend with armor."
		"explosive": return "Roll 1d%d damage against one nearby target." % effect.die
		"spell_damage": return "Deal 1d%d %s damage to one nearby enemy." % [effect.die, effect.school]
		"snare": return "Halve movement on the target’s next turn."
		"speed": return "Gain %d ft of movement until the end of the next turn." % effect.get("amount", 10)
		"rage": return "Restore up to %d Rage." % effect.amount
		"cleanse": return "Remove Poison or Curse from the drinker."
		"freedom": return "Remove a root, stun, or movement slow."
		"recall": return "Return to your hearth outside an encounter."
		"conceal": return "Advantage on the next Stealth d20 check."
		"attack": return "+%d to the next d20 attack check." % effect.get("amount", 1)
		"narrative": return str(effect.text)
	return ""

const ITEM_GROUPS := ["Consumables", "Bags", "Weapons", "Gems", "Gear", "Reagents", "Ammunition",
	"Trade Goods", "Item Enhancements", "Recipes", "Currency", "Quivers", "Quest Items", "Keys",
	"Permanent Items", "Miscellaneous", "Glyphs"]
const CONSUMABLE_TYPES := ["Other Consumables", "Potions", "Elixirs", "Flasks", "Scrolls",
	"Food & Drink", "Item Enhancements", "Bandages", "Other Consumables"]
const WEAPON_TYPES := ["One-Hand Axes", "Two-Hand Axes", "Bows", "Guns", "One-Hand Maces",
	"Two-Hand Maces", "Polearms", "One-Hand Swords", "Two-Hand Swords", "Warblades", "Staves",
	"Exotic Weapons", "Two-Hand Exotic Weapons", "Fist Weapons", "Tools", "Daggers", "Thrown Weapons",
	"Spears", "Crossbows", "Wands", "Fishing Poles"]
const GEAR_TYPES := ["", "Head", "Necklace", "Shoulders", "Shirt", "Chest", "Waist", "Legs", "Feet",
	"Wrists", "Hands", "Ring", "Trinket", "", "Shield", "", "Cloak", "", "", "Tabard", "Robe",
	"", "", "Held Off-Hand", "", "", "", "", "Relic"]
const TRADE_TYPES := ["Other Materials", "Engineering Parts", "Explosives", "Engineering Devices",
	"Jewelcrafting", "Cloth", "Leather", "Metal & Stone", "Cooking", "Herbs", "Elemental",
	"Other Materials", "Enchanting", "Materials", "Item Enchantments", "Weapon Enchantments"]
const RECIPE_TYPES := ["Books", "Leatherworking", "Tailoring", "Engineering", "Blacksmithing",
	"Cooking", "Alchemy", "First Aid", "Enchanting", "Fishing", "Jewelcrafting", "Inscription"]
const BAG_TYPES := ["General Bags", "Soul Bags", "Herb Bags", "Enchanting Bags", "Engineering Bags",
	"Gem Bags", "Mining Bags", "Leatherworking Bags", "Inscription Bags"]
const MOUNT_TYPES := ["Race mounts", "Class mounts", "Dungeon & raid mounts", "Renown mounts", "Other mount sources"]
const REPUTATION_RANKS := ["Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted"]

static func catalog_group(item: Dictionary) -> String:
	match int(item.get("collection", 0)):
		5: return "Mounts"
		2: return "Companions"
	if item.has("catalog_group"):
		return item.catalog_group
	var group := int(item.get("class", -1))
	return ITEM_GROUPS[group] if group >= 0 and group < ITEM_GROUPS.size() else "Miscellaneous"

static func catalog_types(item: Dictionary) -> Array:
	var group := catalog_group(item)
	var subtype := int(item.get("subclass", -1))
	var labels: Array = []
	match group:
		"Mounts": return item.get("mount_tags", ["Other mount sources"])
		"Weapons": labels = WEAPON_TYPES
		"Bags": labels = BAG_TYPES
		"Consumables":
			if subtype == 1 and int(item.get("effect", {}).get("radius", 0)) > 0:
				return ["Potions", "Splash Potions"]
			if subtype == 1:
				return ["Potions", "Drinking Potions"]
			labels = CONSUMABLE_TYPES
		"Gear":
			var slot := int(item.get("type", 0))
			var result: Array = []
			if slot > 0 and slot < GEAR_TYPES.size() and not GEAR_TYPES[slot].is_empty():
				result.append(GEAR_TYPES[slot])
			if material(item) > 0:
				result.append(MATERIALS[material(item)])
			return result
		"Trade Goods": labels = TRADE_TYPES
		"Recipes": labels = RECIPE_TYPES
	return [labels[subtype]] if subtype >= 0 and subtype < labels.size() else []

static func total_points(actor: Dictionary) -> int:
	var points := 0
	for name in ["Strength", "Intellect", "Spirit", "Agility"]:
		points += int(actor.get("stats", {}).get(name, 0))
	return points

static func weapon_stat(item: Dictionary) -> String:
	match int(item.get("subclass", -1)):
		0, 1, 4, 5: return "Strength"
		2, 3, 6, 7, 8, 9, 13, 15, 16, 17, 18: return "Agility"
		10: return "Spirit"
		19: return "Intellect"
	return "Agility" if int(item.type) in [15, 25, 26] else str(item.get("stat", "Strength"))

static func advantage(item: Dictionary) -> int:
	return maxi(0, quality(item) - 1)

static func adv_label(item: Dictionary) -> String:
	var n := advantage(item)
	return " · %d ADV" % n if n else ""

static func gear_stats(item: Dictionary) -> Array:
	var values := {"Strength": 0, "Agility": 0, "Intellect": 0, "Spirit": 0}
	for row in item.get("stats", []):
		if values.has(row[0]):
			values[row[0]] = int(row[1])
	var primary: String = item.get("bonus", "")
	var rank := material(item)
	if is_weapon(item):
		primary = weapon_stat(item)
	elif rank >= 3 or int(item.type) == 14:
		primary = "Strength"
	elif rank == 2:
		primary = "Agility"
	elif rank == 1:
		primary = "Spirit" if values.Spirit > values.Intellect or (values.Spirit == values.Intellect and primary == "Spirit") else "Intellect"
	elif not values.has(primary):
		primary = "Intellect" if int(item.type) in [23, 28] else "Agility"
	var secondary: String = {"Strength":"Agility", "Agility":"Strength", "Intellect":"Spirit", "Spirit":"Intellect"}[primary]
	for stat in values:
		if stat != primary and values[stat] > values[secondary]:
			secondary = stat
	return [primary, secondary]

static func tune_requirements(item: Dictionary) -> void:
	var level := int(item.get("required_level", 0))
	for line: String in item.get("requirements", []):
		if line.begins_with("WoW level "):
			level = int(line.trim_prefix("WoW level "))
			break
	if int(item.get("class", -1)) not in [2, 4] or slots_for(item).is_empty() or int(item.type) in [4, 19]:
		item.points_required = clampi(5 + ceili((level - 1) / 4.0), 5, 25) if level > 1 else 0
		return
	if level <= 0:
		# Unlabelled expansion drops use item level only as a last resort.
		var ilvl := int(item.get("item_level", 1))
		level = mini(ilvl, 60) if ilvl < 81 else 61 + floori((ilvl - 81) / 6.0)
	level = clampi(int(item.get("gear_hint", level)), 1, 80)
	item.gear_level = level
	var gates := {}
	if level > 10:
		var pair := gear_stats(item)
		gates[pair[0]] = mini(10, 1 + floori((level - 11) * 9.0 / 49.0))
		if level > 60:
			gates[pair[1]] = ceili((level - 60) * 0.4)
	item.gates = gates
	item.points_required = gates.values().reduce(func(a, b): return a + b, 0)

static func requirement_text(item: Dictionary) -> Array[String]:
	var labels: Array[String] = []
	if item.has("gates"):
		for stat in item.gates:
			labels.append("%s %d" % [stat, item.gates[stat]])
	elif int(item.get("points_required", 0)) > 0:
		labels.append("%d total stat points" % int(item.points_required))
	if int(item.get("statReq", 0)) > 0:
		labels.append("%s %d" % [item.get("stat", "Strength"), item.statReq])
	if not str(item.get("mount_class", "")).is_empty():
		labels.append(str(item.mount_class))
	return labels

