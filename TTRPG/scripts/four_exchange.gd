class_name FourExchange
extends RefCounted

const Rules = preload("res://scripts/four_rules.gd")
const LEGACY_STATS = {"might": "Strength", "mind": "Intellect", "heart": "Spirit", "agile": "Agility"}
const LEGACY_CATEGORIES = {"martial": "Melee", "ranged": "Ranged", "force": "Spell", "tech": "Engineering", "skill": "Skill", "armor": "Armor", "gear": "Gear"}
const LEGACY_RACES = {"human": "Human", "twilek": "Troll", "duros": "Gnome", "zabrak": "Orc", "wookiee": "Tauren",
	"nautolan": "Night Elf", "droid": "Construct", "beast": "Beast", "trooper": "Custom"}

static func markdown(book: RefCounted) -> String:
	var data := {"format": "warcraft-adventures", "version": 1, "campaign": book.snapshot()}
	var names := PackedStringArray()
	for actor: Dictionary in book.party:
		names.append("- %s (%s %s)" % [actor.name.replace("\n", " "), actor.race, actor["class"]])
	return "# Warcraft Adventures chronicle\n\n%s\n\n```json\n%s\n```\n" % ["\n".join(names), JSON.stringify(data, "  ")]

static func read(source: String) -> Dictionary:
	var raw := source.strip_edges()
	if not raw.begins_with("{"):
		var start := raw.find("```json")
		var finish := raw.find("```", start + 7) if start >= 0 else -1
		if finish < 0:
			return {}
		raw = raw.substr(start + 7, finish - start - 7).strip_edges()
	var payload = JSON.parse_string(raw)
	return payload if payload is Dictionary else {}

static func valid_campaign(data: Dictionary) -> bool:
	if not data.get("party") is Array or not data.get("journal") is Dictionary:
		return false
	for key in ["visited", "met", "item_overrides", "imported_items", "encounter"]:
		if data.has(key) and not data[key] is Dictionary:
			return false
	for key in ["party", "vehicles", "roll_log"]:
		if data.has(key) and not data[key] is Array:
			return false
	for actor in data.party:
		if not actor is Dictionary or not actor.get("stats") is Dictionary or not actor.get("bag") is Array or not actor.get("equip") is Dictionary:
			return false
		for key in ["name", "race", "class", "portrait", "faction", "hp", "coin"]:
			if not actor.has(key):
				return false
	return true

static func carry_stats(original: Dictionary) -> Dictionary:
	var result := {}
	for key in LEGACY_STATS:
		result[LEGACY_STATS[key]] = clampi(int(original.get(key, 0)), 0, 10)
	return result

static func legacy_item(row: Dictionary, seed: Dictionary) -> Dictionary:
	var reskinned := row.duplicate(true)
	reskinned.category = LEGACY_CATEGORIES.get(row.get("category"), "Gear")
	reskinned.stat = LEGACY_STATS.get(row.get("stat", {"force": "heart", "tech": "mind", "ranged": "agile"}.get(row.get("category"), "might")), "Strength")
	reskinned.damageType = {"energy": "Arcane", "ion": "Storm", "cryo": "Frost"}.get(row.get("damageType"), "Physical")
	if not seed.is_empty():
		reskinned.name = seed.name
		reskinned.description = seed.description
		if not row.has("stat"):
			reskinned.stat = seed.stat
	reskinned.name = reskinned.get("name", "Imported gear")
	return reskinned

static func import_legacy(book: RefCounted, payload: Dictionary) -> bool:
	if not (payload.get("character") is Dictionary or payload.get("roster") is Array):
		return false
	var originals := {}
	for entry in payload.get("roster", []):
		if entry is Dictionary and entry.get("data") is Dictionary:
			originals[str(entry.get("id", book.make_id("entry")))] = [entry.get("type", "character"), entry.data]
	for key in ["character", "vehicle"]:
		var row = payload.get(key, {})
		if row is Dictionary and not str(row.get("id", "")).is_empty():
			originals[str(row.id)] = ["character" if key == "character" else "ship", row]
	if originals.is_empty():
		return false
	var mapping := {}
	for item in payload.get("library", []):
		if not item is Dictionary or not item.has("id"):
			continue
		var previous := str(item.id)
		var id: String = book.make_id("fr-legacy")
		var converted := legacy_item(item, book.seed_items.get(previous, {}))
		book.imported_items[id] = converted
		if not book.retired_skill(previous) and not book.retired_skill(id, converted):
			book.items[id] = book.normalize_item(converted)
		mapping[previous] = id
	var was_empty: bool = book.party.is_empty()
	var count := 0
	var inactive: Array = []
	for entry: Array in originals.values():
		if entry[0] == "character":
			book.party.append(legacy_actor(book, entry[1], mapping))
			count += 1
		else:
			inactive.append(entry[1])
	if not inactive.is_empty():
		book.archived_vehicles.append({"fourrunner": inactive, "item_ids": mapping})
	if was_empty and not book.party.is_empty():
		book.active = 0
	book.notice = "Imported %d FourRunner character sheets." % count if count else "Preserved the FourRunner vehicle records in the campaign archive."
	book.save()
	return true

static func legacy_actor(book: RefCounted, row: Dictionary, mapping: Dictionary) -> Dictionary:
	var race: Dictionary = row.get("race", {})
	var race_name: String = LEGACY_RACES.get(race.get("id"), "Custom")
	var kind := race_name if race_name in ["Beast", "Construct"] else "Hero"
	var stats := carry_stats(row.get("stats", {}))
	var bonus := clampi(int(race.get("hpBonus", 0)), 0, 100)
	var door: Dictionary = row.get("deathDoor", Rules.empty_door())
	var maximum: int = book.starting_health(stats, bonus)
	var hp = row.get("currentHP")
	var skill: Dictionary = row.get("skill", {})
	var who := {"name": str(row.get("name", "Traveler")), "race": race_name, "kind": kind,
		"class": "Companion" if kind != "Hero" else "Adventurer", "crest": "warrior", "primary": "Strength",
		"secondary": "Agility", "portrait": "@inv_misc_groupneedmore", "faction": book.party[0].faction if not book.party.is_empty() else "Alliance",
		"stats": stats, "ancestry_hp": bonus, "healing_die": die_number(race.get("hpDie")),
		"move": clampi(int(race.get("movement", race.get("move", 30))), 0, 500), "door": door,
		"hp": clampi(int(hp), 0, maximum) if hp != null else maximum, "bag": [], "equip": {},
		"coin": maxi(0, int(row.get("currency", 0))) * 100, "last_stat": "", "milestones": 0,
		"mounts": [], "pets": [], "hearth": book.location, "signature": str(skill.get("name", "")),
		"signature_notes": str(skill.get("note", "")), "actor_notes": str(row.get("notes", "")),
		"backgrounds": [legacy_background(row.get("background", {})), legacy_background(row.get("background2", {}))],
		"background_paid": [0, 1]}
	book.setup_actor(who)
	for old in row.get("inventory", []):
		if mapping.has(str(old)):
			var id: String = mapping[str(old)]
			if book.retired_skill(str(old)) or book.retired_skill(id, book.imported_items.get(id, {})):
				if not who.has("retired_gear"):
					who.retired_gear = []
				who.retired_gear.append({"id": id, "qty": 1})
			else:
				book.receive(who.bag, id, 1)
	for old in row.get("equipped", []):
		var id: String = mapping.get(str(old), "")
		var item: Dictionary = book.items.get(id, {})
		for slot in book.Equipment.slots_for(item):
			if who.equip.has(slot):
				continue
			for index in range(who.bag.size()):
				if who.bag[index].id == id:
					book.remove(who.bag, index)
					who.equip[slot] = id
					break
			break
	return who

static func legacy_background(record: Dictionary) -> Dictionary:
	if str(record.get("name", "")).is_empty():
		return {}
	return {"name": str(record.name), "proficiency": str(record.get("proficiency", "")), "dice": int(record.get("currencyDice", 0)), "kit": [], "custom": true}

static func die_number(value) -> int:
	return int(str(value).strip_edges().to_lower().trim_prefix("d"))
