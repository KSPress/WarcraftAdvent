extends RefCounted

const FLEX_SLOTS := ["gear1", "gear2", "gear3", "gear4", "gear5", "gear6"]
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
const SHIELD_CLASSES := ["Warrior", "Paladin", "Shaman", "Primalist"]
const ACCESSORIES := [2, 11, 12, 23, 28]
const GARMENTS := [1, 3, 5, 6, 7, 8, 9, 10, 16, 20]

static func slots_for(item: Dictionary, titan_grip: bool = false) -> Array:
	if int(item.get("bag", 0)) > 0:
		return BAG_SLOTS
	match int(item.get("type", 0)):
		0: return []
		13: return ["main", "off"]
		15, 25, 26: return ["ranged"]
		17: return ["main", "off"] if titan_grip else ["main"]
		21: return ["main"]
		22: return ["off"]
		18, 27: return BAG_SLOTS
		1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 14, 16, 19, 20, 23, 28: return FLEX_SLOTS
	return []

static func is_weapon(item: Dictionary) -> bool:
	return int(item.get("type", 0)) in [13, 15, 17, 21, 22, 25, 26]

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

static func tune_warcraft(item: Dictionary) -> void:
	var group := int(item.get("class", 0))
	var type := int(item.get("type", 0))
	var rarity := int(item.get("quality", 0))
	var level := int(item.get("item_level", 1))
	if group == 2 and is_weapon(item):
		var die := 4 if int(item.get("subclass", 0)) in [15, 19] else 8 if type in [15, 17, 26] else 6
		item.damage = mini(12, die + (2 if rarity >= 3 else 0) + (2 if level >= 65 and rarity >= 2 else 0))
		item.stat = "Agility" if type in [15, 25, 26] else "Strength"
		if int(item.get("subclass", 0)) in [10, 19] and item.get("bonus", "") in ["Intellect", "Spirit"]:
			item.stat = item.bonus
	var rank := material(item)
	item.armor_flat = 0
	item.armor_die = 0
	if type == 14:
		item.armor_die = 6
	elif rank > 0:
		if type in [5, 7, 20] and rank >= 3:
			item.armor_die = 6 if rank == 4 else 4
		else:
			item.armor_flat = 2 if rank == 4 and type in [1, 3, 5, 7, 20] else 1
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
		terms.append(("%d" % count if count > 1 else "") + ("d%d" % die))
	if flat > 0 or terms.is_empty():
		terms.append(str(flat))
	return " + ".join(terms) + (" − %d" % absi(flat) if flat < 0 and not dice.is_empty() else "")

static func reduction_text(profile: Vector3i) -> String:
	return dice_expression({profile.y: profile.z} if profile.z > 0 else {}, profile.x)

static func supply(item: Dictionary) -> Dictionary:
	if item.has("effect"):
		return item.effect
	var name := str(item.get("name", "")).to_lower()
	var icon := str(item.get("icon", ""))
	var group := int(item.get("class", -1))
	var subtype := int(item.get("subclass", -1))
	var tier := clampi(int(item.get("item_level", 1)) / 20, 0, 3)
	if group == 0 and subtype in [2, 3, 4]:
		for stat in ["Strength", "Intellect", "Spirit", "Agility"]:
			if stat.to_lower() in name:
				return {"kind": "stat", "stat": stat}
		if "protection" in name:
			return {"kind": "guard"}
		if "stamina" in name or "fortitude" in name:
			return {"kind": "stamina"}
	if not name.begins_with("schematic:") and (group == 7 and subtype in [2, 3] or group == 0):
		if "target dummy" in name:
			return {"kind": "decoy"}
		if "bomb" in name or "grenade" in name or "dynamite" in name or subtype == 2 and icon.begins_with("inv_misc_bomb"):
			return {"kind": "explosive", "die": 6 if tier < 2 else 8}
	if group == 0:
		if subtype == 5 and (icon.begins_with("inv_drink") or "water" in name or "milk" in name or "juice" in name):
			return {"kind": "restore", "amount": 2 + tier}
		if subtype in [5, 7] or "healing potion" in name or "draught" in name and "healing" in name:
			return {"kind": "heal", "amount": 4 + tier * 2}
		if subtype == 1:
			if "mana" in name or "restorative" in name or "rejuvenation" in name:
				return {"kind": "restore", "amount": 2 + tier}
			if "swiftness" in name or "speed" in name:
				return {"kind": "speed"}
			if "rage" in name:
				return {"kind": "rage", "amount": 2 + tier}
			if "resistance" in name or "stoneshield" in name:
				return {"kind": "guard"}
			if "cleansing" in name or "purification" in name or "curing" in name:
				return {"kind": "cleanse"}
			if "healing" in name:
				return {"kind": "heal", "amount": 4 + tier * 2}
			if "deprecated" not in name and not item.get("description", "").is_empty():
				return {"kind": "table", "text": item.description}
	return {}

static func supply_description(effect: Dictionary) -> String:
	if int(effect.get("radius", 0)) > 0:
		var personal := effect.duplicate()
		personal.erase("radius")
		return "Splash · %d ft. %s" % [effect.radius, supply_description(personal)]
	match effect.get("kind", ""):
		"heal": return "Recover up to %d health." % effect.amount
		"restore": return "Recover up to %d health and refresh your signature skill." % effect.amount
		"stat": return "+1 %s until you rest. Scroll bonuses of the same type do not stack." % effect.stat
		"guard": return "+2 flat damage reduction until you rest."
		"stamina": return "+3 maximum health until you rest."
		"decoy": return "+4 flat damage reduction against the next hit you defend with armor."
		"explosive": return "Roll 1d%d damage against one nearby target." % effect.die
		"spell_damage": return "Deal 1d%d %s damage to one nearby enemy." % [effect.die, effect.school]
		"snare": return "Reduce movement by 10 ft for two rounds."
		"speed": return "Gain 10 ft of movement for two rounds."
		"rage": return "Restore up to %d Rage." % effect.amount
		"cleanse": return "Remove Poison or Curse from the drinker."
		"table": return str(effect.text)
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

static func tune_requirements(item: Dictionary) -> void:
	var source_level := int(item.get("required_level", 0))
	for line: String in item.get("requirements", []):
		if line.begins_with("WoW level "):
			source_level = int(line.trim_prefix("WoW level "))
			break
	item.points_required = ceili(source_level / 2.0)
	if item.points_required < 3:
		return
	var job_stat := ""
	var group := catalog_group(item)
	if group == "Weapons" and not int(item.get("subclass", 0)) in [14, 20]:
		job_stat = str(item.get("stat", "Strength"))
		if int(item.get("subclass", 0)) in [15, 13, 16]:
			job_stat = "Agility"
	if group == "Gear":
		if int(item.get("type", 0)) == 14 or material(item) == 4:
			job_stat = "Strength"
		elif int(item.get("quality", 0)) >= 2 and str(item.get("bonus", "")) in ["Agility", "Intellect", "Spirit", "Strength"]:
			job_stat = item.bonus
	if not job_stat.is_empty():
		item.gate_stat = job_stat
		item.gate_amount = clampi(ceili(int(item.points_required) / 4.0), 1, 10)

static func requirement_text(item: Dictionary) -> Array[String]:
	var labels: Array[String] = []
	if int(item.get("points_required", 0)) > 0:
		labels.append("%d total stat points" % int(item.points_required))
	if int(item.get("gate_amount", 0)) > 0:
		labels.append("%s %d" % [item.gate_stat, item.gate_amount])
	if int(item.get("statReq", 0)) > 0:
		labels.append("%s %d" % [item.get("stat", "Strength"), item.statReq])
	if not str(item.get("mount_class", "")).is_empty():
		labels.append(str(item.mount_class))
	return labels

