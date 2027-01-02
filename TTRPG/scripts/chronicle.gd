class_name Chronicle
extends RefCounted

const WorldAtlas = preload("res://scripts/world_atlas.gd")
const Equipment = preload("res://scripts/equipment_rules.gd")
# Curated from 3.3.5 ItemDisplayInfo model families. Only explicit catalog
# matches inherit a finish. Named pieces and new custom artwork stay unique.
const GEAR_FINISHES := {
	# Wood, metal or stone, and optional cloth or gem tint, in model order.
	# Worn Axe
	"37": {"2066":"walnut dark_iron red", "2530":"ash steel ochre", "3071":"cherry bronze blue",
		"3154":"ebony copper red", "4965":"maple iron blue", "25209":"mossy_oak steel red"},
	# Bastard Sword
	"1194": {"2014":"walnut dark_iron red", "2128":"walnut iron blue", "3196":"walnut steel ochre",
		"7955":"walnut copper blue", "23346":"walnut bronze red", "49778":"walnut iron ochre"},
	# Kobold's Mining Shovel
	"1195": {"1991":"ash copper", "3334":"walnut iron", "4128":"ebony silver",
		"6205":"cherry bronze"},
	# Large Shield
	"1200": {"1438":"walnut steel", "2211":"ash iron", "3650":"ebony bronze",
		"3651":"cherry copper", "5395":"mossy_oak iron", "6560":"maple steel",
		"7108":"smoked_oak iron"},
	# Thistlewood's Axe
	"1386": {"1196":"ebony steel blue", "2025":"ash iron red", "2483":"smoked_oak bronze ochre",
		"3488":"walnut copper blue", "4562":"cherry steel red"},
	# Pitchfork
	"1485": {"39202":"smoked_oak rust"},
	# Anvilmar Hammer
	"2048": {"2500":"ash iron", "5324":"cherry copper", "5580":"walnut steel",
		"7117":"ebony bronze"},
	# Round Shield
	"2129": {"2213":"smoked_oak iron", "2215":"walnut bronze", "2362":"ash copper",
		"3654":"mossy_oak iron", "9764":"cherry steel", "9790":"ebony dark_iron",
		"9843":"yew steel"},
	# Small Shield
	"2133": {"2219":"walnut iron", "2221":"walnut bronze", "2441":"walnut steel",
		"3989":"walnut copper", "3991":"walnut dark_iron"},
	# Dirk
	"2139": {"816":"maple iron", "2137":"cherry steel", "2225":"walnut silver",
		"2502":"ash bronze", "2632":"ebony steel", "2763":"yew copper",
		"2764":"mahogany iron", "10547":"mossy_oak steel", "20982":"ash steel",
		"50057":"smoked_oak dark_iron"},
	# Square Shield
	"2217": {"1202":"walnut iron", "2222":"ash steel", "2448":"ebony bronze",
		"4967":"cherry copper", "6572":"maple iron", "15512":"smoked_oak steel",
		"31415":"mossy_oak iron"},
	# Torch
	"2410": {"6182":"smoked_oak iron blue", "25091":"walnut iron red"},
	# Broad Axe
	"2479": {"1828":"smoked_oak stone red", "2907":"ash steel blue", "3189":"walnut iron ochre",
		"3779":"cherry bronze red"},
	# Large Club
	"2480": {"1990":"maple bronze red", "6093":"walnut iron ochre"},
	# 2H Blade
	"2489": {"3188":"walnut bronze ochre", "9602":"walnut steel red", "27752":"walnut iron blue"},
	# Large Axe
	"2491": {"2175":"ebony dark_iron ochre", "2499":"ash steel blue", "3325":"mossy_oak copper red",
		"25225":"walnut bronze blue"},
	# Small Wooden Mallet
	"2493": {"924":"ash steel red", "1514":"smoked_oak rust blue", "1820":"walnut iron ochre",
		"2501":"cherry bronze blue", "3103":"ebony copper red", "3193":"smoked_oak iron red",
		"3571":"mossy_oak bronze ochre", "4570":"ash iron blue"},
	# Recurve Bow
	"2506": {"2507":"ash iron blue", "2782":"smoked_oak iron ochre", "3028":"walnut iron red",
		"11308":"mossy_oak iron ochre", "24136":"maple iron blue"},
	# Old Blunderbuss
	"2508": {"2510":"walnut iron", "2511":"ash steel", "2774":"smoked_oak rust",
		"2778":"maple copper", "2781":"ebony iron", "3040":"cherry bronze",
		"4362":"yew iron", "4369":"mahogany dark_iron"},
	# Ornate Rifle
	"2509": {"3041":"ebony steel blue", "3042":"walnut bronze red", "4089":"ash copper ochre",
		"4372":"cherry silver blue"},
	# Tarnished Bastard Sword
	"2754": {"2529":"walnut steel", "3487":"ebony copper", "4818":"ash dark_iron",
		"15249":"cherry silver", "23423":"maple iron", "23432":"mahogany bronze"},
	# Trogg's Dagger
	"2787": {"2089":"ash bronze blue", "2266":"walnut flint ochre", "33268":"ebony steel red",
		"43659":"smoked_oak iron blue"},
	# Beatstick
	"3190": {"1197":"walnut iron", "25131":"ebony bronze", "26051":"ash stone"},
	# Forsaken Shortsword
	"3267": {"1951":"ebony steel", "2057":"ash iron", "23393":"cherry bronze",
		"40006":"walnut dark_iron"},
	# Deadman's Cleaver
	"3293": {"1827":"walnut iron", "2029":"maple steel", "15232":"ebony bronze",
		"31268":"ash dark_iron"},
	# Potion
	"3386": {"2633":"walnut iron amber", "5632":"walnut iron slate"},
	# Pouch
	"4496": {"805":"walnut iron red", "828":"walnut iron blue", "5571":"walnut iron charcoal",
		"5572":"walnut iron olive"},
	# Fine Scimitar
	"4560": {"2528":"walnut iron", "8196":"ebony dark_iron", "15215":"mahogany bronze",
		"25933":"ash steel", "33270":"maple copper"},
	# Harpoon
	"5200": {"44053":"maple steel blue"},
	# Lantern
	"5323": {"30857":"walnut bronze"},
	# Elder's Cane
	"5776": {"854":"ash iron", "1010":"walnut iron", "1317":"ebony iron",
		"1411":"smoked_oak iron", "1822":"cherry iron", "3446":"mahogany iron",
		"7094":"maple iron", "25326":"mossy_oak iron"},
	# Pikeman's Shield
	"6078": {"1201":"smoked_oak iron", "2376":"ash copper"},
	# Arcane Orb
	"7507": {"7508":"walnut steel blue", "15912":"walnut steel red", "15918":"walnut steel ochre",
		"15937":"walnut steel ice", "15944":"walnut steel amber", "15946":"walnut steel slate"},
	# Light Crossbow
	"15807": {"15808":"ash steel", "15809":"ebony iron", "23347":"smoked_oak rust",
		"24138":"cherry silver", "25254":"walnut bronze", "25256":"maple copper",
		"25258":"mahogany steel", "25260":"yew iron", "25262":"ash rust",
		"25266":"mossy_oak steel"},
	# Shortspear
	"15810": {"1406":"ash silver blue", "25227":"ebony bronze red", "39987":"walnut iron ochre",
		"59580":"cherry steel blue"},
	"25": {"727":"walnut iron", "2078":"ash steel", "2481":"smoked_oak iron", "2488":"cherry bronze",
		"2496":"ebony steel", "5321":"maple copper", "15210":"bloodwood iron", "15335":"mossy_oak steel", "59554":"mahogany silver"},
	"2131": {"1817":"walnut steel ochre", "1821":"walnut copper blue", "2074":"walnut bronze red", "25155":"walnut iron red"},
	"35": {"2132":"ash iron blue", "2503":"walnut iron ochre", "5393":"mossy_oak iron red", "5778":"smoked_oak iron blue",
		"25173":"ebony iron ochre", "25179":"cherry iron blue", "57241":"maple iron red"},
	"3661": {"3327":"mossy_oak iron blue", "9513":"ash iron red", "20839":"cherry iron ochre", "57494":"ebony iron blue"},
	"4938": {"4961":"ash steel", "9603":"smoked_oak iron", "58984":"walnut bronze", "59558":"cherry copper"},
	"11287": {"5069":"cherry", "5071":"ebony", "5092":"smoked_oak", "5209":"walnut", "5212":"yew",
		"5235":"mossy_oak", "5240":"yew", "5241":"mahogany", "5242":"smoked_oak", "5246":"walnut",
		"5250":"ebony", "5604":"mossy_oak", "7607":"ebony", "11288":"ash", "11289":"maple",
		"22971":"mossy_oak", "25282":"mahogany", "25285":"bloodwood", "25286":"yew", "28151":"ash"},
	"36": {"766":"walnut steel", "1815":"ebony bronze", "20840":"cherry copper"},
	"2361": {"1814":"smoked_oak iron ochre", "5345":"ash steel blue", "5579":"walnut bronze red",
		"5595":"mossy_oak iron blue", "5761":"maple copper blue", "25136":"ebony steel red"},
	"2092": {"2195":"walnut steel red", "2224":"walnut iron ochre", "3268":"walnut dark_iron blue",
		"5392":"walnut bronze blue", "23391":"walnut silver blue", "33269":"walnut copper red"},
	"wa-crude-dagger": {"2218":"walnut bronze red", "2484":"walnut copper blue", "3296":"walnut dark_iron red",
		"4925":"walnut flint ochre", "23504":"walnut silver red", "40005":"walnut steel blue", "50055":"walnut iron ochre"},
	"2490": {"1383":"ash stone blue", "1416":"walnut rust ochre", "1816":"maple iron red", "2054":"smoked_oak bronze red",
		"2265":"mossy_oak stone ochre", "2281":"yew flint blue", "2482":"walnut copper ochre", "2498":"mahogany steel blue",
		"3443":"ebony silver red", "4019":"ebony flint ochre", "4561":"ash bronze red", "5255":"bloodwood iron blue",
		"13818":"ash steel ochre", "25397":"smoked_oak rust blue", "33426":"mossy_oak iron red"},
	"2504": {
		"8179":"yew iron blue", "8180":"ebony iron ochre", "11303":"cherry iron blue",
		"12449":"walnut iron blue", "15296":"ebony iron red", "20980":"bloodwood iron ochre", "23398":"mahogany iron red"},
	"1166": {"876":"smoked_oak iron", "1276":"ebony dark_iron", "2210":"walnut rust",
		"2212":"ash iron", "2214":"maple bronze", "2216":"yew iron", "2249":"walnut steel",
		"2377":"cherry copper", "3649":"bloodwood bronze", "3652":"mossy_oak dark_iron", "3817":"ebony steel"},
	"6176": {"2446":"walnut steel", "6400":"ebony silver"},
	"12282": {"926":"walnut steel blue", "1417":"ash rust red", "1512":"smoked_oak copper ochre", "1812":"maple iron blue",
		"5777":"cherry dark_iron red", "7958":"ebony bronze blue", "15268":"mahogany steel ochre", "23420":"mossy_oak silver red"},
}
const ClassKit = preload("res://scripts/class_kit.gd")
const Racials = preload("res://scripts/racial_abilities.gd")

const Rules = preload("res://scripts/four_rules.gd")
const CLASS_COLORS := {
	"Warrior":"#C79C6E", "Mage":"#69CCF0", "Paladin":"#F58CBA", "Rogue":"#FFF569",
	"Primalist":"#0070DE", "Hunter":"#ABD473", "Priest":"#FFFFFF", "Death Knight":"#C41F3B",
	"Druid":"#FF7D0A", "Bard":"#36D5AF", "Psion":"#B687F5"
}

static func class_color(actor: Dictionary) -> Color:
	return Color(CLASS_COLORS.get(actor.get("class",""),"#FFDA80"))

const SPECIALIZATION_POINTS := 5
const STATS = ["Strength", "Intellect", "Spirit", "Agility"]
const SAVE = "user://chronicle.cfg"
const BACKPACK_SIZE = 16
const RACE_BITS = {"Human": 1, "Kul Tiran": 1 | (1 << 30), "Orc": 2, "Dwarf": 4, "Night Elf": 8,
	"Forgotten": 16, "Forsaken": 16 | (1 << 28), "Tauren": 32, "Gnome": 64,
	"Troll": 128, "Darkspear": 128, "Zandalari": 128 | (1 << 22), "Goblin": 256, "Blood Elf": 512, "Draenei": 1024,
	"High Elf": 1 << 23, "Worgen": 1 << 24, "Dark Iron": 4 | (1 << 21), "Void Elf": 1 << 23, "Mag'har Orc": 2}
const SAVED_RACE_NAMES = {"Darkspear": "Troll", "Zandalari Troll": "Zandalari",
	"Undead": "Forsaken", "Dark Iron Dwarf": "Dark Iron", "Taruen": "Tauren"}
const WORLD_FACTION_RACES = {"Alliance": 1300251725, "Horde": 845153202}
const CLASS_BITS = {"Warrior": 1, "Paladin": 2, "Hunter": 4, "Rogue": 8, "Priest": 16, "Death Knight": 32,
	"Shaman": 64, "Mage": 128, "Warlock": 256, "Druid": 1024}
const BAG_STRIDE = 256
const BAG_KEYS = ["bag1", "bag2", "bag3", "bag4"]
const RETIRED_SKILLS = {
	"seed-161": "Overcharge Shot", "seed-169": "Snap Turn",
	"seed-177": "Reroute Power", "seed-185": "Coordinate Crew"
}
const SLOT_NAMES = {
	"gear1": "Gear I", "gear2": "Gear II", "gear3": "Gear III", "gear4": "Gear IV", "gear5": "Gear V",
	"main": "Main hand", "off": "Off hand", "ranged": "Ranged",
	"bag1": "Bag I", "bag2": "Bag II", "bag3": "Bag III", "bag4": "Bag IV"
}
const RARITY = ["Poor", "Common", "Uncommon", "Rare", "Epic"]
const RARITY_COLORS = ["#aaa295", "#fff1d2", "#8ddd76", "#75b8ff", "#ce96ff"]

var origins := {}
var racial_lore := {}
var racial_abilities := {}
var racial_spell: Dictionary = {}
var class_lore := {}
var spellbook := {}
var class_kits := {}
var class_origins := {}
var trainer_schools := {}
var trainer_races := {}
var spell_icons := {}

# Preserve the original talent IDs and migrate saved specialization names.
const OLD_SCHOOLS := {
	"Bard":{"Petal":"Petals","Leaf":"Leaves","Thorn":"Thorns"},
	"Druid":{"Life":"Restoration"},
	"Rogue":{"Assassination":"Assassin","Outlaw":"Brigand"},
	"Priest":{"Holy":"Life","Discipline":"Death","Shadow":"Void"},
	"Death Knight":{"Unholy":"Plague"},
	"Psion":{"Kinesis":"Bulwark","Telepathy":"Mirage","Foresight":"Cloak"}
}

# Left-to-right order of the three crests on each original artwork sheet.
const SCHOOL_ART := {
	"Warrior":["Arms","Fury","Protection"], "Bard":["Petals","Leaves","Thorns"],
	"Rogue":["Assassin","Brigand","Subtlety"], "Hunter":["Beast Mastery","Marksmanship","Survival"],
	"Paladin":["Holy","Guardian","Retribution"], "Primalist":["Elemental","Enhancement","Restoration"],
	"Priest":["Life","Void","Death"], "Druid":["Balance","Feral","Restoration"],
	"Mage":["Arcane","Fire","Frost"], "Psion":["Cloak","Bulwark","Mirage"],
	"Death Knight":["Blood","Frost","Plague"]
}

static func school_name(job: String, lane: String) -> String:
	return OLD_SCHOOLS.get(job,{}).get(lane,lane)

func configure_schools() -> void:
	trainer_schools = load_json("res://data/trainer_schools.json")
	spell_icons = load_json("res://data/spell_icons.json")
	for faction in ["Alliance","Horde"]:
		for race in origins[faction]:
			trainer_races[race[1]] = race[0]
			for ability in racial_abilities.get(race[0],[]):
				ability[2] = spell_icons[ability[1]][2]
	for job in class_kits:
		var groups := {}
		for old in class_kits[job]:
			var lane := school_name(job,old)
			groups[lane] = class_kits[job][old]
			for spell in groups[lane]:
				if spell.school == old: spell.school = lane
				spell.client_icon = spell_icons[spell.name][2]
		class_kits[job] = groups

var class_training := {}
var mount_factions: Array = []
var zones := {}
var quests := {}
var voice_review := {}
var items := {}
var retired_ammo := {}
var zone_cache := {}
var merchants := {}
var npc_locations := {}
var npc_portraits := {}
var party: Array = []
var active := 0
var location := "9"
var visited := {}
var marked_regions := {}
var met := {}
var journal := {}
var table_mode := true
var audio_enabled := true
var effects_enabled := true
var effects_volume := 0.75
var notes := ""
var notice := ""
var rules := Rules.new()
var seed_items := {}
var item_overrides := {}
var imported_items := {}
var archived_vehicles: Array = []
var retired_opponents: Array = []
var table_notes: Array = []
var resolving_table := false
var roll_log: Array = []
# Session only. Never serialize undo records into a character or cloud save.
var action_history := {}
signal history_changed
signal gameplay_effect(kind: String)
var encounter := {}
var save_path := SAVE
var cloud_revision := 0
var trade_version := 0
var cloud_dirty := false

static func load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}

func load_catalog() -> void:
	origins = load_json("res://data/origins.json")
	racial_lore = load_json("res://data/racial_lore.json")
	racial_abilities = load_json("res://data/racial_abilities.json")
	class_lore = load_json("res://data/class_lore.json")
	spellbook = load_json("res://data/class_spellbook.json")
	class_kits = load_json("res://data/class_kits.json")
	class_training = load_json("res://data/class_training.json")
	expand_catalog(load_json("res://data/techniques.json"))
	configure_schools()
	load_class_origins()
	zones = load_json("res://data/zones.json")
	zones.merge(WorldAtlas.EXTRA_ZONES)
	npc_locations = load_json("res://data/npc_locations.json")
	npc_portraits = load_json("res://data/npc_portraits.json")
	zones["188"] = {"name":"Shadowglen","continent":1,"quests":0,"npcs":0,"map":""}
	for id in WorldAtlas.INSETS:
		var region := WorldAtlas.region(id)
		var bounds: Rect2 = WorldAtlas.STARTERS[id][2]
		var pins := {}
		for key in npc_locations[region].pins:
			var points: Array = npc_locations[region].pins[key].filter(func(pt): return bounds.has_point(Vector2(pt[0],pt[1])))
			if not points.is_empty(): pins[key] = points
		npc_locations[id] = {"pins":pins,"parent":zones[region].map,
			"crop":[bounds.position.x,bounds.position.y,bounds.end.x,bounds.end.y]}
		zones[id].npcs = pins.size()
	quests = load_json("res://data/quests.json")
	var quest_supplies := load_json("res://data/quest_supplies.json")
	for id in quest_supplies:
		if quests.has(id):
			quests[id].rewards.append_array(quest_supplies[id])
	voice_review = load_json("res://data/quest_voice_review.json")
	items = load_json("res://data/items.json")
	merchants = load_json("res://data/vendor_catalog.json")
	prepare_merchants()
	remove_ammunition()
	for id in items: items[id].catalog_key = id
	for id in merchants.bundles:
		items[id].buy_count = int(merchants.bundles[id])
	items["wa-crude-dagger"] = items["2092"].duplicate(true)
	items["wa-crude-dagger"].name = "Crude Dagger"
	items["wa-crude-dagger"].catalog_key = "wa-crude-dagger"
	# Optional transparent PNGs stored verbatim in the shared data export.
	# Name each file item-art-<catalog ID>.bin. The slot icon stays independent.
	for file in DirAccess.get_files_at("res://data"):
		if file.begins_with("item-art-") and file.ends_with(".bin"):
			var code := file.trim_prefix("item-art-").trim_suffix(".bin")
			if items.has(code):
				items[code].illustration = "res://data/"+file
	for base in GEAR_FINISHES:
		if not items[base].has("illustration"): continue
		for id in GEAR_FINISHES[base]:
			if not items.has(id) or items[id].has("illustration"): continue
			items[id].illustration = items[base].illustration
			items[id].finish_model = base
			items[id].finish = GEAR_FINISHES[base][id]
	var supplies := load_json("res://data/consumable_effects.json")
	for id in supplies:
		if items.has(id):
			items[id].effect = supplies[id]
	var tooltip_data := load_json("res://data/item_tooltips.json")
	for id in tooltip_data:
		if items.has(id):
			items[id].merge(tooltip_data[id])
	var mount_source := load_json("res://data/mount_sources.json")
	mount_factions.clear()
	for id in mount_source.get("items", {}):
		if items.has(id):
			items[id].merge(mount_source.items[id], true)
			var required: Array = items[id].get("reputation", [])
			if not required.is_empty() and not required[0] in mount_factions:
				mount_factions.append(required[0])
	for group in HERITAGE.values():
		if not group[1] in mount_factions: mount_factions.append(group[1])
	mount_factions.sort()
	var level_one := load_json("res://data/level_one_items.json")
	for id in level_one.get("ids", []):
		var key := str(int(id))
		if items.has(key):
			items[key].required_level = 1
	var gear_levels := load_json("res://data/gear_levels.json")
	for id in gear_levels:
		if items.has(id):
			items[id].gear_hint = gear_levels[id]
	for item: Dictionary in items.values():
		item.sell = vendor_price(item)
		Equipment.tune_warcraft(item)
	for id in mount_source.get("class_spells", {}):
		var spell: Array = mount_source.class_spells[id]
		items["wa-mount-" + id] = normalize_item({"name": spell[0], "icon": spell[2], "category": "Mounts",
			"collection": 5, "mount_class": spell[1], "mount_tags": ["Class mounts"],
			"description": "Learned from a class trainer or class quest."})
	var props := ["1191","3371"]
	items["1191"].description = "Scatter the marbles to reveal a sloping floor, distract a guard or complicate a pursuit."
	items["3371"].description = "Collect small samples of water, ink or potion ingredients. Sold in packs of five."
	var adventure := load_json("res://data/adventure_items.json")
	for id in adventure:
		var item := normalize_item(adventure[id])
		var group: String = item.category
		item.catalog_group = "Consumables" if group in ["Scrolls", "Potions", "Food & Drink"] else group
		item["class"] = 0 if item.catalog_group == "Consumables" else 15
		item.subclass = {"Scrolls": 4, "Potions": 1, "Food & Drink": 5}.get(group, 0)
		if item.get("roleplay",false):
			item.catalog_key = id
			props.append(id)
		items[id] = item
	# Same supplied counterpart for travel props and alternate catalog entries.
	var counterparts := {"wa-lantern":"5323", "wa-torch":"2410", "37372":"5200", "20912":"1200", "17184":"2133"}
	for id in counterparts:
		var source = counterparts[id]
		items[id].illustration = items[source].illustration
	stock_roleplay_goods(props)
	seed_items = load_json("res://data/fourrunner_library.json")
	for id in RETIRED_SKILLS:
		seed_items.erase(id)
	for id in seed_items:
		var seed: Dictionary = seed_items[id]
		if seed.category == "Ranged" or (seed.category == "Melee" and seed.name.to_lower().contains("sword")) or seed.name in ["Runed Blade", "Runed Pike", "Runed Rapier", "Runeblade"]:
			seed.stat = "Agility"
		elif seed.name in ["Padded Flightsuit", "Fiber Armor", "Mageweave Fiber Armor", "Spellbreaker Weave (Very Rare)"]:
			seed.stat = "Spirit" if seed.name.begins_with("Spellbreaker") else "Intellect"
		items[id] = normalize_item(seed)
	add_origin_gear()
	items["fr-claws"] = normalize_item({"name": "Natural weapon", "category": "Melee", "slots": 0, "die": 4, "stat": "Strength", "description": "Claws, horns, or a bite."})

func remove_ammunition() -> void:
	# Class 6 covers projectiles. These other IDs are ammo dispensers, test
	# boxes, air rifle pellets and crafting plans. Keep bags and quest props.
	retired_ammo.clear()
	for id in items.keys():
		if items[id].get("class") == 6 or id in ["16051","20364","20475","22045","23815","29887",
				"33804","34504","44506","44507","48601","52022","52023"]:
			retired_ammo[id] = true
			items.erase(id)
			merchants.bundles.erase(id)
	for vendor in merchants.vendors.values():
		vendor.offers = vendor.offers.filter(func(offer): return not retired_ammo.has(offer[0]))
		vendor.title = shop_title(vendor.title)
	for quest in quests.values():
		for field in ["rewards","choices"]:
			quest[field] = quest[field].filter(func(entry): return not retired_ammo.has(reward_item_key(entry[0])))

static func shop_title(title: String) -> String:
	return title.replace("Bow & Arrow Merchant","Bow Merchant").replace(" & Ammunition","").replace(
		"Specialty Ammunition Vendor","Ranged Supplies").replace("Specialty Ammunition","Ranged Supplies").replace(
		"Ammunition Vendor","Quivers").replace("Ammunition","Ranged Supplies")

# Reuse the original spell identifiers for existing learned spells and prices.
func expand_catalog(extras: Dictionary) -> void:
	for job in extras:
		var entry: Array = origins.classes.filter(func(row): return row[0] == job)[0]
		if not class_kits.has(job):
			class_kits[job] = {"Shared": []}
			for base: Dictionary in spellbook[job]:
				var spell := base.duplicate(true)
				spell.merge({"ap": 1, "cost": 0, "target": "self", "legacy": true, "stat": entry[2]})
				spell.id = reward_item_key(spell.id)
				class_kits[job].Shared.append(spell)
		for group in extras[job]:
			var lane: Array = class_kits[job].get(group, [])
			var last: Dictionary = lane.pop_back() if group != "Shared" and not lane.is_empty() else {}
			for source in extras[job][group]:
				var profile: String = source.profile
				var stat: String = entry[3] if profile in ["heal", "ward"] else entry[2]
				var die := 10 if lane.size() == 9 else 8 if group != "Shared" and lane.size() >= 4 else 6
				var detail := {
					"strike": "Hit on a %s check of 10 or higher. Deal d%d damage." % [stat, die],
					"heal": "Restore d%d health to one ally." % die,
					"ward": "Add d%d damage reduction against the next hit. Replaces your previous ward." % die,
					"snare": "On a %s check of 10 or higher, reduce one enemy’s movement by 15 ft for one round." % stat,
					"dash": "Gain 15 ft of movement for one round."
				}
				var key: String = source.name.to_snake_case().replace("'", "")
				lane.append({"id": key, "name": source.name, "profile": profile, "stat": stat, "die": die,
					"ap": 2 if profile in ["strike", "heal"] else 1, "cost": 0,
					"school": group if group != "Shared" else job, "description": detail[profile],
					"target": "self" if profile == "dash" else "ally" if profile in ["heal","ward"] else "enemy"})
			if not last.is_empty():
				lane.append(last)
			class_kits[job][group] = lane

# These contacts have generic roles such as Local, Petitioner or Quest giver.
const PVP_CONTACT_IDS = [
	13776,13777,13816,13817,13840,13841,13842,13843, # Alterac Valley
	14983,15021,15350,15351, # Arathi Basin and battleground quartermasters
	18266,18267,18564,18581, # Hellfire Fortifications and Twin Spire scouts
	18821,18822,21474,21485,24866,24881, # Halaa
	24885,24886, # Spirits of Auchindoun
	30489,31051,31101, # Wintergrasp shard merchants
	31841,31842,34952,34953, # Spirit guides and Isle of Conquest portals
]

func tabletop_contact(npc: Dictionary) -> bool:
	var id := int(npc.id)
	if id in PVP_CONTACT_IDS or (id >= 29667 and id <= 29676): return false
	var description := (str(npc.name)+" "+str(npc.role)+" "+str(npc.get("vendor_type",""))).to_lower()
	for term in ["spirit healer","battlemaster","battleground","arena organizer","arena vendor",
			"arena gear","arena weaponry","wintergrasp","pvp","war mount quartermaster"]:
		if term in description: return false
	if "supply officer" in description:
		for faction in ["stormpike","frostwolf","silverwing","warsong","defilers","league of arathor"]:
			if faction+" supply officer" in description: return false
	var key := reward_item_key(id)
	if merchants.vendors.has(key) and merchants.vendors[key].offers.is_empty(): return false
	return not pvp_merchants.has(key)

func zone_data(id: String) -> Dictionary:
	if not zone_cache.has(id):
		zone_cache[id] = load_json("res://data/zones/%s.json" % id)
		var data: Dictionary = zone_cache[id]
		if not data.has("npcs"): data.npcs = []
		var atlas: Dictionary = npc_locations.get(id,{})
		if id in WorldAtlas.INSETS:
			if not data.has("quests"): data.quests = []
			for npc in zone_data(WorldAtlas.region(id)).npcs:
				if not atlas.pins.has(reward_item_key(npc.id)): continue
				data.npcs.append(npc.duplicate(false))
				for q in npc.start + npc.end:
					if q not in data.quests: data.quests.append(q)
			zones[id].quests = data.quests.size()
			return data
		if id in ["4395","90020"]:
			for person in zone_data("2817").npcs:
				if atlas.get("pins",{}).has(reward_item_key(person.id)):
					data.npcs.append(person.duplicate(false))
		for key in atlas.get("extra",{}):
			if key in merchants.extra.get(id,[]): continue
			var entry: Array = atlas.extra[key]
			data.npcs.append({"id":int(key),"name":entry[0],"role":entry[1],"pin":[],
				"start":[],"end":[],"shop":[],"voice_model":"","greeting":""})
		for npc in data.npcs:
			attach_vendor(npc)
		for vendor in merchants.extra.get(id, []):
			data.npcs.append(vendor_contact(vendor))
		data.npcs = data.npcs.filter(tabletop_contact)
		add_visiting_trainers(data,id)
	return zone_cache[id]

func snapshot() -> Dictionary:
	return {
		"party": party, "active": active, "trade_version": trade_version, "location": location, "visited": visited, "marked_regions": marked_regions,
		"met": met, "journal": journal, "table_mode": table_mode,
		"audio": audio_enabled, "effects_enabled":effects_enabled, "effects_volume":effects_volume, "notes": notes, "item_overrides": item_overrides,
		"imported_items": imported_items, "vehicles": archived_vehicles, "retired_opponents": retired_opponents,
		"roll_log": roll_log
	}

func record_discoveries(actor: Dictionary) -> void:
	if not actor.has("discoveries"):
		actor.discoveries = {}
	for stack in actor.bag:
		actor.discoveries[stack.id] = true
	for id in actor.equip.values() + actor.get("mounts", []) + actor.get("pets", []):
		actor.discoveries[id] = true

func save(track_cloud_change: bool = true) -> void:
	for member: Dictionary in party:
		record_discoveries(member)
		place_bag_stacks(member)
	if track_cloud_change: remember_changes()
	if track_cloud_change and save_path != SAVE:
		cloud_dirty = true
	var cfg := ConfigFile.new()
	cfg.set_value("party", "state", snapshot())
	cfg.set_value("cloud", "revision", cloud_revision)
	cfg.set_value("cloud", "dirty", cloud_dirty)
	var temp := save_path + ".tmp"
	if cfg.save(temp) == OK:
		var err := DirAccess.rename_absolute(temp, save_path)
		if err != OK:
			notice = "The chronicle could not be saved (%s)." % error_string(err)
	else:
		notice = "The chronicle could not be written."

func restore() -> void:
	var stored := read_profile(save_path)
	if not stored.is_empty():
		apply_snapshot(stored.snapshot)
		cloud_revision = stored.revision
		cloud_dirty = stored.dirty

static func read_profile(path: String) -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return {}
	return {
		"snapshot": cfg.get_value("party", "state", {}),
		"revision": int(cfg.get_value("cloud", "revision", 0)),
		"dirty": bool(cfg.get_value("cloud", "dirty", false)),
	}

func open_profile(path: String, state: Dictionary, revision: int = 0, pending: bool = false) -> void:
	save_path = path
	cloud_revision = revision
	cloud_dirty = pending
	apply_snapshot(state)

func apply_snapshot(stored: Dictionary) -> void:
	action_history.clear()
	undo_world = {}
	world_steps.clear()
	last_roll = {}
	for id in imported_items.keys() + item_overrides.keys():
		if seed_items.has(id):
			items[id] = normalize_item(seed_items[id])
		elif not str(id).is_valid_int() and id != "fr-claws":
			items.erase(id)
	trade_version = maxi(0,int(stored.get("trade_version",0)))
	party = stored.get("party", [])
	active = clampi(stored.get("active", 0), 0, maxi(0, party.size() - 1))
	location = stored.get("location", "9")
	visited = stored.get("visited", {})
	marked_regions = stored.get("marked_regions", {})
	met = stored.get("met", {})
	journal = stored.get("journal", {})
	table_mode = stored.get("table_mode", true)
	audio_enabled = stored.get("audio", true)
	effects_enabled = stored.get("effects_enabled",true)
	effects_volume = clampf(float(stored.get("effects_volume",0.75)),0.0,1.0)
	notes = stored.get("notes", "")
	item_overrides = stored.get("item_overrides", {})
	imported_items = stored.get("imported_items", {})
	for records in [imported_items, item_overrides]:
		for id in records:
			if not retired_ammo.has(id) and not retired_skill(id, records[id]):
				items[id] = normalize_item(records[id])
	archived_vehicles = stored.get("vehicles", [])
	roll_log = stored.get("roll_log", [])
	encounter = {}
	retired_opponents = stored.get("retired_opponents", []).duplicate()
	var current = hero()
	for member in party:
		if member.get("kind") == "Opponent": retired_opponents.append(member)
	party = party.filter(func(member): return member.get("kind") != "Opponent")
	active = maxi(0,party.find(current))
	for member: Dictionary in party:
		setup_actor(member)
		if not member.has("current_zone"):
			member.current_zone = location
		place_bag_stacks(member)
	remember_changes()

func hero() -> Dictionary:
	return party[active] if not party.is_empty() else {}

func starting_health(stats: Dictionary, ancestry: int = 0) -> int:
	var training := int(stats.Strength) + int(stats.Intellect) + int(stats.Spirit) + int(stats.Agility)
	return maxi(1, training + int(stats.Strength) + ancestry)

const STARTER_KITS := {
	"Warrior": [["Vanguard", ["25", "2362", "2121"]], ["Breaker", ["2361", "6125", "118"]]],
	"Paladin": [["Shield of the Light", ["36", "2362", "2121"]], ["Pilgrim", ["2361", "6129", "wa-scroll-mending"]]],
	"Death Knight": [["Runeblade", ["25", "6125", "118"]], ["Grave Hammer", ["2361", "2121", "wa-scroll-frost"]]],
	"Hunter": [["Bowhunter", ["2504", "1370"]], ["Pathfinder", ["2504", "2092", "wa-rope"]]],
	"Rogue": [["Cutpurse", ["2092", "1370", "118"]], ["Infiltrator", ["2092", "25", "wa-grappling-hook"]]],
	"Priest": [["Cleric", ["35", "6129", "wa-scroll-mending"]], ["Wanderer", ["36", "2121", "118"]]],
	"Primalist": [["Stonecaller", ["36", "2362", "2121"]], ["Stormcaller", ["35", "1370", "wa-scroll-frost"]]],
	"Mage": [["Staff and Sigil", ["35", "6129", "wa-scroll-ember"]], ["Adept’s Blade", ["2092", "2121", "wa-scroll-clarity"]]],
	"Druid": [["Grove Keeper", ["35", "1370", "wa-scroll-mending"]], ["Trail Warden", ["36", "1369", "wa-rope"]]],
	"Psion": [["Focus Staff", ["35", "6129", "wa-scroll-clarity"]], ["Quiet Blade", ["25", "2121", "wa-scroll-guard"]]],
	"Bard": [["Skald", ["25", "1370", "wa-scroll-guard"]], ["Troubadour", ["2092", "1369", "wa-scroll-mending"]]],
}

func starter_kits(job: String) -> Array:
	return STARTER_KITS.get(job, [])

# Origins are independent of specialization and backgrounds. Preserve old save IDs.
func origin_name_key(value: String) -> String:
	return value.to_lower().replace("'", "").replace("’", "").replace(" ", "").replace(":", "")

func load_class_origins() -> void:
	class_origins = load_json("res://data/class_origins.json")
	for job: String in class_origins:
		for entry: Dictionary in class_origins[job].abilities:
			var key := origin_name_key(entry.name)
			if key == "judgement": key = "judgment"
			var found := ""
			for group: String in class_kits[job]:
				for spell: Dictionary in class_kits[job][group]:
					if origin_name_key(spell.name) == key:
						found = str(spell.id)
						break
				if not found.is_empty(): break
			if found.is_empty():
				found = "origin_" + key
				var detail: String = entry.get("description", "")
				if detail.is_empty(): detail = "Introductory class ability."
				var spell := {"id": found, "name": entry.name,
					"school": job, "description": detail + " Exact effects are GM-adjudicated until finalized.",
					"manual_origin": true, "origin_lane": entry.lane}
				if not entry.get("client_icon","").is_empty(): spell.client_icon = entry.client_icon
				class_kits[job].Shared.append(spell)
			entry.id = found

func add_origin_gear() -> void:
	# Missing mundane starter equipment has no invented stat or recovery bonus.
	for entry: Array in [
		["wa-origin-holy-tome", "Holy Tome", "inv_misc_book_07", true],
		["wa-origin-spellbook", "Apprentice Spellbook", "inv_misc_book_09", true],
		["wa-origin-idol", "Nature Idol", "inv_misc_gem_emerald_02", true],
		["wa-origin-focus", "Arcane Focus", "inv_misc_gem_crystal_01", true],
		["wa-origin-flute", "Flute", "inv_misc_flute_01", false],
		["wa-origin-drum", "Hand Drum", "inv_misc_drum_01", false],
		["wa-origin-lute", "Lute", "inv_misc_toy_07", false]]:
		var item := normalize_item({"name":entry[1], "icon":entry[2], "category":"Gear",
			"type":23 if entry[3] else 0, "class":4 if entry[3] else 15,
			"origin_offhand":entry[3], "description":"Starting equipment. Additional effects are not yet defined."})
		item.catalog_key = entry[0]
		items[entry[0]] = item
	for entry: Array in [["wa-origin-spear","Training Spear","39202"], ["wa-origin-fire-wand","Basic Fire Wand","5235"]]:
		var item: Dictionary = items[entry[2]].duplicate(true)
		item.name = entry[1]
		item.catalog_key = entry[0]
		item.erase("illustration")
		item.gear_hint = 1
		item.item_level = 1
		item.required_level = 1
		item.requirements = []
		item.statReq = 0
		item.buy = 0
		item.sell = 0
		Equipment.tune_warcraft(item)
		items[entry[0]] = item

func origin_options(job: String) -> Array:
	return class_origins.get(job, {}).get("origins", [])

func origin_basics(job: String) -> Array:
	return class_origins.get(job, {}).get("abilities", [])

func origin_packages(job: String, choice: int) -> Array:
	var options := origin_options(job)
	if choice >= 0 and choice < options.size(): return options[choice].packages
	var result: Array = []
	if choice == options.size():
		for option: Dictionary in options:
			for package: Array in option.packages:
				if not result.has(package): result.append(package)
	return result

func resolve_origin(job: String, selection: Dictionary) -> Dictionary:
	var options := origin_options(job)
	var choice := int(selection.get("choice", -1))
	var package_index := int(selection.get("package", -1))
	var packages := origin_packages(job, choice)
	if options.is_empty() or choice < 0 or choice > options.size() or package_index < 0 or package_index >= packages.size():
		return {}
	var chosen: Array = selection.get("abilities", []) if choice == options.size() else options[choice].abilities
	if chosen.size() != 2 or chosen[0] == chosen[1]: return {}
	var ids: Array = []
	for name in chosen:
		var match_entry := origin_basics(job).filter(func(entry): return entry.name == name)
		if match_entry.size() != 1: return {}
		ids.append(match_entry[0].id)
	var gear: Array = packages[package_index]
	for id in gear:
		if not items.has(id): return {}
	var name := "Custom" if choice == options.size() else str(options[choice].name)
	if choice == options.size() and not str(selection.get("name", "")).strip_edges().is_empty():
		name = str(selection.name).strip_edges().left(36)
	return {"name":name, "custom":choice == options.size(), "abilities":ids, "gear":gear.duplicate()}

func is_origin_basic(actor: Dictionary, id: String) -> bool:
	if not actor.has("class_origin"): return false
	return origin_basics(actor.get("class", "")).any(func(entry): return entry.id == id)

func basic_lane(actor: Dictionary, spell: Dictionary) -> String:
	if is_origin_basic(actor, str(spell.id)):
		for entry: Dictionary in origin_basics(actor["class"]):
			if entry.id == spell.id: return entry.lane
	return spell.get("origin_lane", BASIC_LANES.get(actor["class"], {}).get(str(spell.id), "Shared"))

func character_zone(actor: Dictionary) -> String:
	var zone: String = actor.get("current_zone", location)
	return zone if zones.has(zone) else location

func create_hero(name: String, faction: String, race: Array, job: Array, stats: Dictionary, start: String, backgrounds: Array = [], signature: String = "", gender: String = "male", references: Array = [], creation: Dictionary = {}) -> void:
	var origin: Dictionary = {}
	if creation.has("origin"):
		origin = resolve_origin(job[0], creation.origin)
		if origin.is_empty(): return
	var recruit := {
		"name": name, "faction": faction, "race": race[0], "portrait": race[1], "class": job[0], "gender": gender,
		"crest": job[1], "primary": job[2], "secondary": job[3], "stats": stats.duplicate(), "references": references.duplicate(),
		"bag": [], "equip": {}, "coin": 0, "hp": starting_health(stats), "last_stat": "",
		"milestones": 0, "mounts": [], "pets": [], "hearth": start, "current_zone": start,
		"starter_class_points": class_stat_total({"stats": stats, "primary": job[2], "secondary": job[3]})
	}
	if not origin.is_empty():
		recruit.class_origin = origin
		recruit.known_abilities = origin.abilities.duplicate()
		recruit.prepared = origin.abilities.duplicate()
		recruit.legacy_talents = []
	setup_actor(recruit)
	recruit.signature = signature
	var training := str(creation.get("racial_skill", ""))
	if training in racial_skills(race):
		recruit.racial_skill = training
	recruit.actor_notes = str(creation.get("backstory", "")).strip_edges()
	if recruit.race == "Worgen":
		receive(recruit.bag, "fr-claws", 1)
	var loadouts := starter_kits(job[0])
	var selected := int(creation.get("kit", -1))
	if not origin.is_empty():
		for id: String in origin.gear:
			receive(recruit.bag, id, 1)
	elif selected >= 0 and selected < loadouts.size():
		for id: String in loadouts[selected][1]:
			receive(recruit.bag, id, 1)
	else:
		receive(recruit.bag, str(int(job[5])), 1)
	receive(recruit.bag, "117", 2)
	receive(recruit.bag, "159", 2)
	receive(recruit.bag, "6948", 1)
	party.append(recruit)
	active = party.size() - 1
	for index in range(backgrounds.size()):
		await choose_background(recruit, index, int(backgrounds[index]), false)
	if party.size() == 1 or not creation.is_empty():
		travel(start)
	else:
		save()

func travel(zone: String) -> void:
	location = zone
	var member := hero()
	if not member.is_empty() and member.get("kind", "") == "Hero":
		member.current_zone = zone
	visited[zone] = true
	save()

func mark_region(zone: String) -> void:
	if zones.has(zone) and not marked_regions.has(zone):
		marked_regions[zone] = true
		save()

func abandon_quest(id: String) -> bool:
	if quest_state(id) not in ["Active", "Ready"]:
		return false
	journal.erase(id)
	save()
	return true

func meet(npc: Dictionary) -> void:
	met[str(int(npc.id))] = true
	save()

func racial_skills(race: Array) -> Array:
	if race.size() < 7:
		return []
	var family: String = race[5]
	return Rules.SKILL_STATS.keys().filter(func(skill: String) -> bool:
		return family == "Any" or Rules.SKILL_STATS[skill] == family)

func race_classes(race: Array) -> Array:
	if race.size() < 7:
		return []
	var allowed: Array = race[6]
	return origins.get("classes", []).filter(func(job: Array) -> bool:
		return "All" in allowed or job[0] in allowed)

func class_stat_total(actor: Dictionary) -> int:
	var stats: Dictionary = actor.get("stats", {})
	var primary: String = actor.get("primary", "")
	var secondary: String = actor.get("secondary", "")
	return int(stats.get(primary, 0)) + (int(stats.get(secondary, 0)) if primary != secondary else 0)

func ability_known(actor: Dictionary, id: Variant) -> bool:
	return reward_item_key(id) in actor.get("known_abilities", [])

func ability_group(actor: Dictionary, id: String) -> String:
	for group: String in class_kits.get(actor.get("class", ""), {}):
		if class_kits[actor["class"]][group].any(func(spell: Dictionary) -> bool: return str(spell.id) == id):
			return group
	return ""

func class_capacity(actor: Dictionary) -> int:
	return mini(15, maxi(2 if actor.has("class_origin") else 0, class_stat_total(actor)))

# Ordered from keystone to capstone. A fork may converge in a nearby school.
const TALENT_LEVELS := [5,6,6,8,10,10,11,13,13,15]
const TALENT_PARENTS := [[],[0],[0],[1,2],[3],[3],[4,5],[6],[6],[7,8]]

func talent_parents(job: String, lane: String, index: int) -> Array:
	var lanes: Array = SCHOOL_ART[job]
	var col := lanes.find(lane)
	var options := []
	for i in TALENT_PARENTS[index]:
		options.append(class_kits[job][lane][i])
	if index in [3,6,9]:
		if col>0: options.append(class_kits[job][lanes[col-1]][index-1])
		if col<2: options.append(class_kits[job][lanes[col+1]][index-2])
	return options

func talent_path_problem(actor: Dictionary, lane: String, id: String) -> String:
	if lane=="Shared" or is_origin_basic(actor,id): return ""
	var job: String = actor["class"]
	var index: int = class_kits[job][lane].find_custom(func(s): return s.id==id)
	var parents := talent_parents(job,lane,index)
	if parents.is_empty() or parents.any(func(s): return ability_known(actor,s.id)): return ""
	var names := PackedStringArray()
	for spell in parents: names.append(spell.name)
	return "Learn one first · " + " / ".join(names)

func ability_tier(actor: Dictionary, id: String) -> int:
	if is_origin_basic(actor,id): return 0
	var group := ability_group(actor, id)
	if group == "Shared" or group.is_empty():
		return 0
	var lane: Array = class_kits[actor["class"]][group]
	var index := lane.find_custom(func(spell): return str(spell.id) == id)
	return TALENT_LEVELS[index]

func ability_lock(actor: Dictionary, id: String) -> String:
	var tier := ability_tier(actor, id)
	if tier == 0:
		return ""
	var group := ability_group(actor, id)
	# Previously bought lessons retain the old casting thresholds.
	if ability_known(actor,id) and id in actor.get("legacy_talents",[]):
		tier = 5 if tier < 10 else 10 if tier < 15 else 15
	if class_stat_total(actor) < tier:
		return "Requires %d class points" % tier
	var first: Dictionary = class_kits[actor["class"]][group][0]
	if (id == str(first.id) or tier == 15) and ClassKit.state(actor).spec != group:
		return "Requires " + group
	return ""

func ability_ready(actor: Dictionary, id: String) -> bool:
	return ability_known(actor, id) and id in actor.get("prepared", []) and ability_lock(actor, id).is_empty()

# Preparation is an editing state. Already active shortcuts stay usable.
func can_cast_prepared(actor: Dictionary, id: String) -> bool:
	return ability_ready(actor,id) and (not actor.get("preparing",false) or ("spell:"+id) in actor.get("shortcuts",[]))

# The spellbook files basic abilities by theme. Keep their Shared mechanical
# group so learning costs, level requirements and specialization gates stay intact.
const BASIC_LANES = {
	"Warrior":{"heroic_strike":"Arms","charge":"Arms","battle_shout":"Fury","rend":"Arms","victory_rush":"Fury"},
	"Mage":{"fireball":"Fire","frostbolt":"Frost","arcane_intellect":"Arcane","frost_armor":"Frost","conjure_refreshment":"Arcane"},
	"Paladin":{"righteousness":"Holy","judgment":"Retribution","flash":"Holy","might":"Retribution","hammer":"Guardian"},
	"Primalist":{"lightning_bolt":"Elemental","imbue":"Enhancement","healing_wave":"Restoration","earthbind":"Elemental","air_form":"Enhancement"},
	"Bard":{"stepping":"Thorn","ballad":"Petal","travel":"Leaf","respite":"Petal","inspire":"Petal"},
	"Druid":{"cat_form":"Feral","travel_form":"Feral","thorns":"Balance","wrath":"Balance","healing_touch":"Life"},
	"Rogue":{"cloak":"Subtlety","sinister_strike":"Outlaw","backstab":"Subtlety","pickpocket":"Subtlety","eviscerate":"Assassination"},
	"Death Knight":{"45477":"Frost","45462":"Unholy","49576":"Blood","47541":"Unholy","rune_guard":"Blood"},
	"Hunter":{"2973":"Survival","1978":"Marksmanship","3044":"Marksmanship","1499":"Survival","disengage":"Survival"},
	"Priest":{"585":"Holy","2050":"Holy","17":"Discipline","589":"Shadow","renew":"Holy"},
	"Psion":{"30451":"Kinesis","1953":"Foresight","1463":"Kinesis","12042":"Telepathy","mind_spike":"Telepathy"}
}

func spellbook_groups(actor: Dictionary) -> Dictionary:
	var job: String = actor["class"]
	var source: Dictionary = class_kits.get(job,{"Shared":[]})
	var result := {"Shared":[]}
	for lane in source:
		if lane!="Shared": result[lane] = []
	for group in source:
		for spell: Dictionary in source[group]:
			var basic := is_origin_basic(actor, str(spell.id))
			if group == "Shared":
				if not actor.has("class_origin") and spell.get("manual_origin",false): continue
			var lane: String = school_name(job, basic_lane(actor,spell)) if basic or group == "Shared" else group
			# The existing tab system uses legacy discipline names until that migration is approved.
			lane = {"Land":"Elemental", "Sky":"Enhancement", "Sea":"Restoration", "Petal":"Petals", "Leaf":"Leaves"}.get(lane,lane)
			if not result.has(lane): lane = "Shared"
			result[lane].append(spell)
	return result

func sync_prepared(actor: Dictionary) -> void:
	var selected: Array = []
	for id in actor.get("prepared", actor.known_abilities):
		if selected.size() >= class_capacity(actor):
			break
		if id not in selected and ability_known(actor, id) and not ability_group(actor, id).is_empty() and ability_lock(actor, id).is_empty():
			selected.append(id)
	actor.prepared = selected
	if not actor.has("shortcuts"):
		actor.shortcuts = []

func toggle_prepared(actor: Dictionary, id: String) -> bool:
	if not encounter.is_empty() or not (actor.get("preparing", false) or actor.get("rested",false)) or ability_group(actor, id).is_empty() or not ability_known(actor, id) or not ability_lock(actor, id).is_empty():
		return false
	if id in actor.prepared:
		if id == "titans_grip" and not reconcile_grip(actor):
			return false
		actor.prepared.erase(id)
		var data := ClassKit.state(actor)
		if data.seal == id:
			data.seal = ""
		if data.totem == id:
			ClassKit.remove_totem(self, actor)
		for key in ["form", "stance"]:
			if data.effects.get(key, {}).get("kind") == id:
				data.effects.erase(key)
	elif actor.prepared.size() < class_capacity(actor):
		actor.prepared.append(id)
	else:
		return false
	save()
	return true

func trainer_for(actor: Dictionary, npc: Dictionary) -> bool:
	var job: String = actor.get("class", "")
	if npc.has("teaches"): return job == npc.teaches
	var trainer_class: String = class_training.get("trainers", {}).get(str(int(npc.get("id", 0))), "")
	return not job.is_empty() and trainer_class == {"Bard": "Rogue", "Psion": "Mage"}.get(job, job)

# NPC ancestry determines the school. The generic starter NPCs share an ID
# between regions, so give them the local instructor's appearance and school.
static func npc_race(npc: Dictionary, zone: String, portrait_model := "") -> String:
	var race := str(npc.get("race", "")).to_lower().replace(" ", "").replace("-", "")
	if not race.is_empty(): return {"nightelf":"nelf","forsaken":"undead"}.get(race,race)
	if int(npc.get("id", 0)) in [26330, 26332]:
		if zone in ["132","1"]: return "dwarf"
		if zone in ["9","12"]: return "human"
	var model := portrait_model if portrait_model != "" else str(npc.get("voice_model", ""))
	model = model.trim_suffix("female").trim_suffix("male")
	return {"nightelf":"nelf","scourge":"undead","broken":"draenei","felorc":"orc","skeleton":"undead"}.get(model, model)

func trainer_school(actor: Dictionary, npc: Dictionary, zone: String) -> String:
	if not trainer_for(actor, npc): return ""
	var job: String = actor["class"]
	var race := npc_race(npc, zone)
	var people: String = trainer_races.get(race,"")
	if people.is_empty():
		for homeland in trainer_schools:
			if trainer_schools[homeland].zone == zone:
				people = homeland
				break
	if people.is_empty():
		people = "Orc" if zone in ["1637","1638","1497","3487"] else "Human"
	return trainer_schools[people].schools[job]

# Add only missing teachers. A visiting trainer never changes race/class eligibility.
func add_visiting_trainers(data: Dictionary, zone: String) -> void:
	for race in trainer_schools:
		var home: Dictionary = trainer_schools[race]
		if home.zone != zone: continue
		if not data.has("npcs"): data.npcs = []
		for job in home.schools:
			var covered := false
			for person in data.npcs:
				if trainer_races.get(npc_race(person,zone)) == race and trainer_for({"class":job},person) and "Trainer" in person.role:
					covered = true
					break
			if covered: continue
			var lane: String = home.schools[job]
			var key: int = 9900000 + trainer_schools.keys().find(race)*100 + home.schools.keys().find(job)
			data.npcs.append({"id":key,"name":race+" "+job+" Trainer","teaches":job,"race":race,
				"role":lane+" Trainer","start":[],"end":[],"pin":[],"shop":[],"voice_model":"",
				"greeting":"I teach the %s tradition. Shall we begin?" % lane})

func ability_cost(actor: Dictionary, id: Variant) -> int:
	var key := reward_item_key(id)
	var group := ability_group(actor, key)
	if group.is_empty(): return 0
	if group == "Shared" or is_origin_basic(actor,key): return 100
	var job: String = actor["class"]
	for spell in class_kits[job][group]:
		if str(spell.id) != key: continue
		var fee := int(class_training.prices[job].get(spell.name, {}).get("copper", 0))
		if fee > 0: return fee
		# Use the lesson's unlock tier, so the same spell costs the same for every hero.
		var level := maxi(1, ability_tier(actor, key) * 4)
		return int(class_training.rates[job].get(str(level), 0))
	return 0

func training_problem(actor: Dictionary, id: String, npc: Dictionary, zone: String) -> String:
	if not trainer_for(actor, npc) or zone != location:
		return "Visit a class trainer in your current region."
	if not encounter.is_empty():
		return "Train outside an encounter."
	if ability_known(actor, id):
		return "Already known."
	var group := ability_group(actor, id)
	if group.is_empty():
		return "This trainer does not teach that ability."
	var reason := ability_lock(actor, id)
	if not reason.is_empty():
		return reason
	if group != "Shared" and not is_origin_basic(actor,id) and group != trainer_school(actor, npc, zone):
		return "Visit a %s trainer." % group
	var path := talent_path_problem(actor,group,id)
	if not path.is_empty(): return path
	var price := ability_cost(actor, id)
	if price <= 0:
		return "Training price unavailable."
	if int(actor.coin) < price:
		return "Not enough coin."
	return ""

func learn_ability(id: String, npc: Dictionary, zone: String) -> bool:
	var actor := hero()
	if actor.is_empty() or not zone_data(location).get("npcs", []).any(func(entry: Dictionary) -> bool: return int(entry.id) == int(npc.get("id", 0))):
		return false
	notice = training_problem(actor, id, npc, zone)
	if not notice.is_empty():
		return false
	actor.coin -= ability_cost(actor, id)
	actor.known_abilities.append(id)
	save()
	return true

func effective_stat(member: Dictionary, stat: String) -> int:
	if stat == "Arcana":
		var items_seen := {}
		var skill_bonus := 0
		for id: String in member.equip.values():
			if not items_seen.has(id) and meets_gear_stats(member, items.get(id, {})):
				skill_bonus += int(items.get(id, {}).get("arcana_bonus", 0))
				items_seen[id] = true
		return effective_stat(member, "Intellect") + mini(2, skill_bonus)
	if Rules.SKILL_STATS.has(stat):
		return effective_stat(member, Rules.SKILL_STATS[stat])
	var total: int = member.stats.get(stat, 0)
	var bonuses: Array = []
	for item_id in member.equip.values():
		var info: Dictionary = items.get(item_id, {})
		if info.get("bonus", "") == stat and not bonuses.has(item_id) and meets_gear_stats(member, info):
			bonuses.append(item_id)
	var boost: Dictionary = member.get("temporary", {})
	return total + mini(2, bonuses.size()) + int(boost.get(stat, 0)) + ClassKit.attribute(member, stat)

func max_health(member: Dictionary) -> int:
	if member.get("kind", "") == "Opponent" and int(member.get("boss_health", 0)) > 0:
		return clampi(int(member.boss_health), 1, 100)
	var scores := {}
	for stat in STATS:
		scores[stat] = effective_stat(member, stat)
	var bonus := int(member.get("temporary", {}).get("stamina", 0))
	var used := {}
	for id: String in member.equip.values():
		if not used.has(id) and meets_gear_stats(member, items.get(id, {})):
			bonus += int(items.get(id, {}).get("health_bonus", 0))
			used[id] = true
	return mini(50, starting_health(scores, int(member.get("ancestry_hp", 0))) + mini(6, bonus))

func armor_pool(member: Dictionary, attacker: Dictionary = {}) -> Dictionary:
	var temporary: Dictionary = member.get("temporary", {})
	var flat := int(temporary.get("guard", 0)) + int(temporary.get("decoy", 0))
	var parts := []
	var dice := {}
	var sources := PackedStringArray()
	for slot: String in Equipment.FLEX_SLOTS + ["off"]:
		var item: Dictionary = items.get(member.equip.get(slot, ""), {})
		if not meets_gear_stats(member, item): continue
		if (slot == "off") != (int(item.get("type", 0)) == 14):
			continue
		var profile := Equipment.reduction(item)
		flat += profile.x
		if profile.z > 0:
			for n in range(profile.z):
				parts.append([profile.y, int(item.get("quality", 1)), item.name])
			dice[profile.y] = int(dice.get(profile.y, 0)) + profile.z
		if profile.x > 0 or profile.z > 0:
			sources.append("%s · %s" % [item.name, Equipment.reduction_text(profile) + (Equipment.adv_label(item) if profile.z else "")])
	if int(temporary.get("guard", 0)) > 0:
		sources.append("Protection · %d" % int(temporary.guard))
	if int(temporary.get("decoy", 0)) > 0:
		sources.append("Target dummy · %d" % int(temporary.decoy))
	for term: Array in ClassKit.armor_terms(self, member, attacker):
		flat += int(term[1])
		if int(term[2]) > 1:
			parts.append([term[2], 1, term[0]])
			dice[term[2]] = int(dice.get(term[2], 0)) + 1
		sources.append("%s · %s" % [term[0], "d%d" % term[2] if int(term[2]) > 1 else str(term[1])])
	for extra in member.get("bonus_armor", []):
		var face := int(extra)
		if face in Rules.DICE:
			dice[face] = int(dice.get(face, 0)) + 1
			parts.append([face, 1, "Temporary"])
			sources.append("Temporary · d%d" % face)
	return {"parts": parts, "flat": flat, "dice": dice, "formula": Equipment.dice_expression(dice, flat), "sources": sources}

func roll_reduction(member: Dictionary, attacker: Dictionary = {}) -> Dictionary:
	var pool := armor_pool(member, attacker)
	var total: int = pool.flat
	var rolls := PackedStringArray()
	for part in pool.parts:
		var mode := Rules.with_advantage(0, Equipment.advantage({"quality":part[1]}))
		var faces: Array = await rules.faces_for(int(part[0]), Rules.mode_count(mode))
		var kept := Rules.kept_face(faces, mode)
		total += kept
		rolls.append(str(kept) if mode == 0 else "%s keep %d" % [faces, kept])
		rules.rolled.emit(int(part[0]), faces, {"total":kept,"groups":[[kept]],"crit":false,"fumble":false})
	if pool.flat: rolls.append(str(pool.flat))
	return {"icon":"Armor Icon","total":total,"text":pool.formula + (" (%s = %d)" % [" + ".join(rolls),total] if not pool.parts.is_empty() else "")}

func grant_milestone() -> void:
	var actor := hero()
	if table_mode and not actor.is_empty() and Equipment.total_points(actor) + int(actor.milestones) < 25:
		actor.milestones += 1
		save()

static func stat_ceiling(_actor: Dictionary, _stat: String) -> int:
	return 10

static func training_budget(_actor: Dictionary) -> int:
	return 25

static func can_train(actor: Dictionary, stat: String) -> bool:
	return not actor.is_empty() and stat in STATS and int(actor.milestones) > 0 and actor.last_stat != stat and int(actor.stats[stat]) < 10 and Equipment.total_points(actor) < 25

func duplicate_category(worn: Dictionary, item: Dictionary, slot: String) -> bool:
	var kind := int(item.get("type", 0))
	if slot not in Equipment.FLEX_SLOTS or kind in [0, 11]:
		return false
	for other in Equipment.FLEX_SLOTS:
		if other == slot or not worn.has(other):
			continue
		var existing := int(items.get(worn[other], {}).get("type", 0))
		if existing == kind or existing in [5, 20] and kind in [5, 20]:
			return true
	return false

func gear_slots(member: Dictionary, item: Dictionary) -> Array:
	return Equipment.slots_for(item, ClassKit.titan_grip(member))

func reconcile_grip(member: Dictionary) -> bool:
	var worn: Dictionary = member.equip.duplicate()
	var bag: Array = member.bag.duplicate(true)
	if int(items.get(worn.get("off", ""), {}).get("type", 0)) == 17:
		receive(bag, worn.off, 1)
		worn.erase("off")
	if int(items.get(worn.get("main", ""), {}).get("type", 0)) == 17 and worn.has("off"):
		receive(bag, worn.off, 1)
		worn.erase("off")
	return apply_loadout(member, bag, worn)

func train(stat: String) -> bool:
	var member := hero()
	if not can_train(member, stat):
		return false
	member.stats[stat] += 1
	member.last_stat = stat
	member.milestones -= 1
	save()
	return true

func capacity(_member: Dictionary, equipment: Dictionary) -> int:
	var slots := BACKPACK_SIZE
	for slot in BAG_KEYS:
		slots += clampi(int(items.get(equipment.get(slot, ""), {}).get("bag", 0)), 0, BAG_STRIDE)
	return slots

func bag_capacity(member: Dictionary) -> int:
	return capacity(member, member.equip)

func container_size(member: Dictionary, container: int) -> int:
	if container == 0:
		return BACKPACK_SIZE
	if container < 0 or container > BAG_KEYS.size():
		return 0
	return clampi(int(items.get(member.equip.get(BAG_KEYS[container - 1], ""), {}).get("bag", 0)), 0, BAG_STRIDE)

func container_address(container: int, index: int) -> int:
	return container * BAG_STRIDE + index

func stack_at(member: Dictionary, address: int) -> int:
	for index in range(member.bag.size()):
		if int(member.bag[index].get("slot", -1)) == address:
			return index
	return -1

func free_address(member: Dictionary, container: int) -> int:
	for index in range(container_size(member, container)):
		var address := container_address(container, index)
		if stack_at(member, address) < 0:
			return address
	return -1

func valid_address(member: Dictionary, address: int) -> bool:
	return address >= 0 and address % BAG_STRIDE < container_size(member, address / BAG_STRIDE)

func place_bag_stacks(member: Dictionary) -> void:
	var occupied := {}
	for stack: Dictionary in member.bag:
		var address := int(stack.get("slot", -1))
		if not valid_address(member, address) or occupied.has(address):
			stack.slot = -1
		else:
			occupied[address] = true
	var free: Array[int] = []
	for container in range(BAG_KEYS.size() + 1):
		for index in range(container_size(member, container)):
			var address := container_address(container, index)
			if not occupied.has(address):
				free.append(address)
	var next := 0
	for stack: Dictionary in member.bag:
		if next < free.size() and int(stack.slot) < 0:
			stack.slot = free[next]
			next += 1

func move_stack(member: Dictionary, origin: int, destination: int) -> bool:
	if origin < 0 or origin >= member.bag.size() or not valid_address(member, destination):
		return false
	var source: Dictionary = member.bag[origin]
	if int(source.get("slot", -1)) == destination:
		return false
	var target_index := stack_at(member, destination)
	if target_index >= 0:
		var target: Dictionary = member.bag[target_index]
		var amount := mini(int(source.qty), int(items[source.id].stack) - int(target.qty)) if source.id == target.id else 0
		if amount > 0:
			target.qty += amount
			remove(member.bag, origin, amount)
			save()
			return true
		if int(source.get("slot", -1)) < 0:
			notice = "Move an overflow item into an empty slot."
			return false
		target.slot = source.slot
	source.slot = destination
	save()
	return true

func receive(bag: Array, id: String, quantity: int) -> void:
	if not items.has(id):
		return
	var stack_limit: int = items[id].stack
	for stack in bag:
		if stack.id == id and stack.qty < stack_limit:
			var count := mini(quantity, stack_limit - int(stack.qty))
			stack.qty += count
			quantity -= count
			if quantity == 0:
				return
	while quantity > 0:
		var count := mini(quantity, stack_limit)
		bag.append({"id": id, "qty": count})
		quantity -= count

func remove(bag: Array, index: int, amount: int = 1) -> void:
	bag[index].qty -= amount
	if bag[index].qty <= 0:
		bag.remove_at(index)

static func vendor_price(item: Dictionary) -> int:
	# Copper is the smallest unit. Discard fractional copper once per item.
	return maxi(0,int(item.get("buy",0))) * 3 / (4 * maxi(1,int(item.get("buy_count",1))))

# Stable NPC ID, Renown faction, then three armor pieces, two weapons and a mount.
const HERITAGE := {
	"human": [9800101,"Stormwind",[12422,12428,12429,28428,25133,18778]],
	"kultiran": [9800102,"Kul Tiras",[7486,7491,7487,35808,38177,18777]],
	"worgen": [9800103,"Gilneas",[2317,4252,5961,28581,18737,2411]],
	"highelf": [9800104,"Silver Covenant",[24743,24747,24746,25249,50046,18776]],
	"nelf": [9800105,"Darnassus",[35337,35336,35334,37809,25494,18766]],
	"dwarf": [9800106,"Ironforge",[4082,4733,4084,7941,2099,18785]],
	"gnome": [9800107,"Gnomeregan Exiles",[7935,23829,7926,25270,25292,18773]],
	"taunka": [9800108,"Clan Wintermoore",[22661,22941,22701,18420,36666,18793]],
	"orc": [9800109,"Orgrimmar",[15514,15513,15511,25823,36598,18797]],
	"troll": [9800110,"Darkspear Trolls",[24695,24699,24698,33474,25183,18788]],
	"tauren": [9800111,"Thunder Bluff",[16841,16844,16843,25494,18420,18794]],
	"undead": [9800112,"Undercity",[22009,22008,22007,18737,13055,18791]],
	"forgotten": [9800113,"The Forgotten",[7930,19059,7921,13246,44244,13334]],
	"bloodelf": [9800114,"The Sin'Dorei",[24864,24868,24867,25138,28425,29223]],
	"goblin": [9800115,"Goblin Loyalists",[15640,45118,15646,8194,1991,41508]],
	"vrykul": [9800116,"Vrykul Exiles",[41353,41351,41347,43858,36607,44225]],
	"draenei": [9800117,"Exodar",[23487,23488,23489,20504,2072,28481]],
}

# Draw from the least stocked goods for each race. Sorting and using a private
# seed keeps shops identical across saves and devices without affecting rolls.
func stock_roleplay_goods(props: Array) -> void:
	props.sort()
	for id in props: items[id].roleplay = true
	var counts := {}
	var keys: Array = merchants.vendors.keys()
	keys.sort()
	var rng := RandomNumberGenerator.new()
	for key in keys:
		var vendor: Dictionary = merchants.vendors[key]
		if not ("General Goods" in vendor.title or vendor.title in [
				"General Supplies","General & Trade Supplies","General Provisioner"]): continue
		var race: String = vendor.get("race","")
		if not counts.has(race): counts[race] = {}
		var sold: Dictionary = counts[race]
		var available := props.duplicate()
		for offer in vendor.offers: available.erase(offer[0])
		rng.seed = ("general:"+key).hash()
		# A couple of shops already sell vials. Keep the filtered list at three or fewer.
		var draws := 2 if available.size() < props.size() else rng.randi_range(2,3)
		for draw in range(draws):
			var choices := []
			var lowest := 2147483647
			for id in available:
				var total := int(sold.get(id,0))
				if total < lowest:
					choices.clear()
					lowest = total
				if total == lowest: choices.append(id)
			if choices.is_empty(): break
			var id: String = choices[rng.randi_range(0,choices.size()-1)]
			vendor.offers.append([id,int(items[id].buy),""])
			available.erase(id)
			sold[id] = lowest+1

var pvp_merchants := {}

func prepare_merchants() -> void:
	pvp_merchants.clear()
	# Convert the Honor component once. Mixed offers retain other requirements.
	for key in merchants.vendors:
		var vendor: Dictionary = merchants.vendors[key]
		var pvp_offers := 0
		for offer in vendor.offers:
			var cost: Dictionary = merchants.costs.get(offer[2],{})
			var honor := int(cost.get("honor",0))
			if honor > 0 or cost.get("arena",0) > 0 or cost.get("rating",0) > 0:
				pvp_offers += 1
			if honor > 0:
				offer[1] = int(offer[1]) + honor * 100
				vendor.revered = true
		# Keep mixed shops such as tabard designers and water vendors.
		if pvp_offers > 0 and (pvp_offers == vendor.offers.size() or "Quartermaster" in vendor.title):
			pvp_merchants[key] = true
	for cost in merchants.costs.values(): cost.erase("honor")
	for race in HERITAGE:
		var group: Array = HERITAGE[race]
		var key := str(group[0])
		var people: String = trainer_races.get(race,"Draenei")
		var zone: String = "3557" if race=="draenei" else trainer_schools[people].zone
		var stock := []
		for code in group[2]:
			var id := str(code)
			stock.append([id,int(items[id].buy),""])
		merchants.vendors[key] = {"name":people+" Quartermaster","race":race,"revered":true,
			"title":group[1]+" · Heritage","offers":stock}
		if not merchants.extra.has(zone): merchants.extra[zone] = []
		merchants.extra[zone].append(key)

func merchant_faction(npc: Dictionary) -> String:
	var vendor: Dictionary = merchants.vendors.get(reward_item_key(npc.get("id",0)),{})
	var race: String = vendor.get("race","")
	if race.is_empty(): race = npc_race(npc,location)
	return HERITAGE[race][1] if race in HERITAGE else ""

static func standing(actor: Dictionary, faction: String) -> int:
	var rep: Dictionary = actor.get("reputation",{})
	if faction == "": return 3
	var alias: String = {"The Sin'Dorei":"Silvermoon City","Silver Covenant":"The Silver Covenant"}.get(faction,faction)
	return clampi(int(rep.get(faction,rep.get(alias,3))),0,7)

static func renown_price(base: int, rank: int) -> int:
	if base <= 0: return 0
	var percent: int = [120,120,120,100,90,80,70,70][rank]
	return maxi(1,(base * percent + 50) / 100)

func merchant_requirement(actor: Dictionary, npc: Dictionary) -> String:
	var vendor: Dictionary = merchants.vendors.get(reward_item_key(npc.get("id",0)),{})
	var faction := merchant_faction(npc)
	if vendor.get("revered",false) and standing(actor,faction) < 6:
		return "Requires Revered with "+faction+"."
	return ""

func sale_price(item: Dictionary, npc: Dictionary = {}) -> int:
	var member := hero()
	var key: String = item.get("catalog_key","")
	var value := vendor_price(item)
	if key == "" or member.is_empty(): return value
	var seller := reward_item_key(npc.get("id", member.get("last_sellers",{}).get(key,0)))
	var vendor: Dictionary = merchants.vendors.get(seller,{})
	if vendor.is_empty(): return value
	var rank := standing(member,merchant_faction({"id":seller}))
	for offer in vendor.offers:
		if offer[0] == key:
			value = mini(value,renown_price(int(offer[1]),rank) / int(merchants.bundles.get(key,1)))
	return value

func sell_stack_item(index: int, npc: Dictionary = {}) -> bool:
	var member := hero()
	if member.is_empty() or index < 0 or index >= member.bag.size():
		return false
	var item: Dictionary = items.get(member.bag[index].id, {})
	var value := sale_price(item,npc)
	if value <= 0:
		return false
	if not member.has("buyback"): member.buyback = []
	member.buyback.push_front({"id":member.bag[index].id, "price":value})
	if member.buyback.size() > 12: member.buyback.pop_back()
	remove(member.bag, index)
	member.coin += value
	notice = "Sold %s for %s." % [item.name, item_price(value)]
	save()
	return true

func meets_gear_stats(member: Dictionary, item: Dictionary) -> bool:
	for stat in item.get("gates", {}):
		if int(member.stats.get(stat, 0)) < int(item.gates[stat]):
			return false
	return true

func item_gate(member: Dictionary, item: Dictionary) -> String:
	if not meets_gear_stats(member, item):
		return "%s requires %s." % [item.name, " and ".join(Equipment.requirement_text(item))]
	if item.has("points_required") and not item.has("gates") and int(item.points_required) > Equipment.total_points(member):
		return "%s requires %d total stat points." % [item.name, item.points_required]
	var job: String = item.get("mount_class", "")
	if not job.is_empty() and job != member.get("class"):
		return "%s is a %s mount." % [item.name, job]
	var old_stat: String = item.get("stat", "Strength")
	if int(item.get("statReq", 0)) > 0 and effective_stat(member, old_stat) < int(item.statReq):
		return "%s requires %s %d." % [item.name, old_stat, item.statReq]
	return ""

func equip(index: int, slot: String) -> bool:
	var member := hero()
	if member.is_empty() or index < 0 or index >= member.bag.size():
		return false
	var id: String = member.bag[index].id
	var info: Dictionary = items[id]
	var restriction := Equipment.restriction(member, info)
	if not restriction.is_empty():
		notice = restriction
		return false
	var gate := item_gate(member, info)
	if not gate.is_empty():
		notice = gate
		return false
	if duplicate_category(member.equip, info, slot):
		notice = "Replace the equipped piece of this type. Only rings can repeat."
		return false
	if not gear_slots(member, info).has(slot):
		return false
	var worn: Dictionary = member.equip.duplicate()
	var bag: Array = member.bag.duplicate(true)
	remove(bag, index)
	if worn.has(slot):
		receive(bag, worn[slot], 1)
	worn[slot] = id
	if not ClassKit.titan_grip(member) and slot == "main" and int(info.type) == 17 and worn.has("off"):
		receive(bag, worn["off"], 1)
		worn.erase("off")
	if not ClassKit.titan_grip(member) and slot == "off" and int(items.get(worn.get("main", ""), {}).get("type", 0)) == 17:
		receive(bag, worn["main"], 1)
		worn.erase("main")
	return apply_loadout(member, bag, worn)

func drop_equipment(slot: String,address: int) -> bool:
	var member := hero()
	if not member.equip.has(slot) or not valid_address(member,address): return false
	var target := stack_at(member,address)
	if target>=0:
		notice = ""
		if equip(target,slot): return true
		if notice.is_empty(): notice = "Drop onto an empty slot or compatible gear."
		return false
	var worn: Dictionary = member.equip.duplicate()
	var bag: Array = member.bag.duplicate(true)
	bag.append({"id":worn[slot],"qty":1,"slot":address})
	worn.erase(slot)
	return apply_loadout(member,bag,worn)

func unequip(slot: String) -> bool:
	var member := hero()
	if member.is_empty() or not member.equip.has(slot):
		return false
	var worn: Dictionary = member.equip.duplicate()
	var bag: Array = member.bag.duplicate(true)
	receive(bag, worn[slot], 1)
	worn.erase(slot)
	return apply_loadout(member, bag, worn)

func apply_loadout(member: Dictionary, bag: Array, worn: Dictionary) -> bool:
	if slot_use(bag, worn) > capacity(member, worn) and (bag.size() > member.bag.size() or capacity(member, worn) < bag_capacity(member)):
		notice = "Free a backpack slot first."
		return false
	member.bag = bag
	member.equip = worn
	member.hp = mini(member.hp, max_health(member))
	save()
	return true

func repurchase(index: int) -> bool:
	var actor := hero()
	var history: Array = actor.get("buyback", [])
	if index < 0 or index >= history.size(): return false
	var sale: Dictionary = history[index]
	if not items.has(sale.id) or int(sale.price) <= 0 or actor.coin < sale.price: return false
	var bag: Array = actor.bag.duplicate(true)
	receive(bag, sale.id, 1)
	if slot_use(bag) > bag_capacity(actor):
		notice = "Your backpack is full."
		return false
	actor.bag = bag
	actor.coin -= int(sale.price)
	history.remove_at(index)
	save()
	return true

func attach_vendor(npc: Dictionary) -> void:
	var vendor: Dictionary = merchants.vendors.get(reward_item_key(npc.id), {})
	if vendor.is_empty(): return
	npc.role = shop_title(npc.role)
	npc.vendor_type = vendor.title + (" · Revered" if vendor.get("revered",false) else "")
	if vendor.get("race","") and not npc.get("voice_model",""): npc.race = vendor.race
	npc.shop = vendor.offers
	if not npc.role.contains("Vendor"): npc.role += " · Vendor"

func vendor_contact(id: String) -> Dictionary:
	var vendor: Dictionary = merchants.vendors[id]
	var npc := {"id":int(id), "name":vendor.name, "role":"Vendor", "pin":[], "start":[],
		"end":[], "voice_model":"", "greeting":"Welcome, $n."}
	attach_vendor(npc)
	return npc

func visiting_merchants() -> Array:
	var result := []
	if table_mode:
		for id in merchants.visiting:
			var visitor := vendor_contact(id)
			if tabletop_contact(visitor): result.append(visitor)
	return result

func payment_text(cost: Dictionary) -> String:
	var parts := PackedStringArray()
	for key in ["arena"]:
		if cost.get(key,0) > 0: parts.append("%d %s" % [cost[key],key.capitalize()])
	for token in cost.get("tokens",{}):
		parts.append("%d × %s" % [cost.tokens[token],items[token].name])
	if cost.get("rating",0) > 0:
		parts.append("%d rating%s" % [cost.rating," (3v3 or 5v5)" if cost.bracket else ""])
	return " + ".join(parts)

func payment_problem(member: Dictionary, cost: Dictionary) -> String:
	for key in ["arena"]:
		if int(member.get(key,0)) < int(cost.get(key,0)): return "Not enough "+key.capitalize()+" points."
	var rating := int(member.get("arena_rating_3plus",0))
	if not cost.get("bracket",0): rating = maxi(rating,int(member.get("arena_rating",0)))
	if rating < int(cost.get("rating",0)): return "Arena rating too low."
	for token in cost.get("tokens",{}):
		var need := int(cost.tokens[token])
		for stack in member.bag:
			if stack.id == token: need -= int(stack.qty)
		if need > 0: return "Missing %d × %s." % [need,items[token].name]
	return ""

func buy(npc: Dictionary, index: int) -> bool:
	var member := hero()
	var key := reward_item_key(npc.get("id",0))
	var offers: Array = merchants.vendors.get(key,{}).get("offers",[])
	if member.is_empty() or index < 0 or index >= offers.size(): return false
	if not (table_mode and key in merchants.visiting) and not zone_data(location).get("npcs",[]).any(
			func(entry): return reward_item_key(entry.id) == key):
		return false
	var offer: Array = offers[index]
	var id: String = offer[0]
	notice = merchant_requirement(member,npc)
	if not notice.is_empty(): return false
	var price := renown_price(int(offer[1]),standing(member,merchant_faction(npc)))
	if not items.has(id) or price < 0 or member.coin < price: return false
	if offer[2] != "" and not merchants.costs.has(offer[2]): return false
	var cost: Dictionary = merchants.costs.get(offer[2],{})
	notice = payment_problem(member,cost)
	if not notice.is_empty(): return false
	var requirement: Array = items[id].get("reputation", [])
	if not requirement.is_empty():
		var rank := int(member.get("reputation", {}).get(requirement[0], 3))
		if rank < Equipment.REPUTATION_RANKS.find(requirement[1]):
			notice = "Requires %s with %s." % [requirement[1], requirement[0]]
			return false
	# Stage token removal and delivery together so a full pack never consumes currency.
	var bag: Array = member.bag.duplicate(true)
	for token in cost.get("tokens",{}):
		var remaining := int(cost.tokens[token])
		for i in range(bag.size()-1,-1,-1):
			if bag[i].id != token: continue
			var used := mini(remaining,int(bag[i].qty))
			remove(bag,i,used)
			remaining -= used
			if remaining == 0: break
	receive(bag,id,int(merchants.bundles.get(id,1)))
	if slot_use(bag, member.equip) > bag_capacity(member):
		notice = "Your backpack is full."
		return false
	member.bag = bag
	member.coin -= price
	if not member.has("last_sellers"): member.last_sellers = {}
	member.last_sellers[id] = key
	for currency in ["arena"]:
		if cost.get(currency,0): member[currency] -= int(cost[currency])
	save()
	return true

func reward_item_key(id: Variant) -> String:
	return str(int(id)) if id is float else str(id)

func quest_state(id: Variant) -> String:
	return journal.get(str(int(id)), {}).get("state", "")

func quest_condition_branch(branches: Array) -> bool:
	if branches.is_empty():
		return true
	for group: Array in branches:
		if group.all(quest_condition):
			return true
	return false

func quest_condition(test: Array) -> bool:
	if test.is_empty():
		return true
	var passes := true
	if test[0] is String and test[0] == "or":
		passes = quest_condition_branch(test[2])
	else:
		var state := quest_state(test[2])
		match int(test[0]):
			8: passes = state == "Completed"
			9: passes = state in ["Active", "Ready"]
			14: passes = state.is_empty()
			28: passes = state == "Ready"
			47:
				var status_bit: int = {"": 1, "Ready": 2, "Active": 8, "Completed": 64}.get(state, 0)
				passes = (int(test[3]) & status_bit) != 0
	return passes != bool(test[1])

func prerequisite_met(requirement: Variant) -> bool:
	var id := absi(int(requirement))
	var requirement_quest: Dictionary = quests.get(str(id), {})
	var members: Array = [id]
	if int(requirement_quest.get("group", 0)) < 0:
		members.append_array(requirement_quest.get("alternatives", []))
	for member in members:
		var state := quest_state(member)
		if int(requirement) > 0 and state != "Completed":
			return false
		if int(requirement) < 0 and state not in ["Active", "Ready"]:
			return false
	return true

func quest_block(id: String) -> String:
	var quest: Dictionary = quests.get(id, {})
	if quest.is_empty() or quest.get("disabled", false):
		return "This quest is unavailable."
	var actor := hero()
	if actor.is_empty():
		return "Create a hero to accept quests."
	if journal.has(id):
		return "This quest is already in the journal."
	var faction_mask: int = WORLD_FACTION_RACES.get(actor.faction, 0)
	var race_mask: int = RACE_BITS.get(actor.race, faction_mask)
	var allowed_races := int(quest.get("mask", 0))
	if allowed_races > 0 and (allowed_races & race_mask) == 0:
		return "Your character’s race is ineligible."
	var allowed_classes := int(quest.get("class_mask", 0))
	if allowed_classes > 0 and (allowed_classes & int(CLASS_BITS.get(actor["class"], 0))) == 0:
		return "Your character’s class is ineligible."
	var previous := int(quest.get("prev", 0))
	var requirements: Array = quest.get("requirements", [previous] if previous else [])
	if not requirements.is_empty() and not requirements.any(prerequisite_met):
		var names: PackedStringArray = []
		for requirement in requirements:
			var key := str(absi(int(requirement)))
			names.append("%s%s" % [quests.get(key, {}).get("title", "Quest " + key), " (active)" if int(requirement) < 0 else ""])
		return "Requires " + " or ".join(names) + "."
	if not quest_condition_branch(quest.get("quest_conditions", [])):
		return "Requires additional quest progress."
	if int(quest.get("group", 0)) > 0 and quest.get("alternatives", []).any(func(other: Variant) -> bool: return not quest_state(other).is_empty()):
		return "The party has already chosen another quest on this branch."
	if int(quest.get("breadcrumb_for", 0)) != 0 and not quest_state(quest.breadcrumb_for).is_empty():
		return "The party already started the destination quest."
	if quest.get("breadcrumbs", []).any(func(other: Variant) -> bool: return quest_state(other) in ["Active", "Ready"]):
		return "Turn in the introductory quest first."
	return ""

func accept(id: String) -> bool:
	var blocked := quest_block(id)
	if not blocked.is_empty():
		notice = blocked
		return false
	var q: Dictionary = quests[id]
	var bag: Array = hero().bag.duplicate(true)
	if q.start_item:
		receive(bag, str(int(q.start_item)), 1)
	if slot_use(bag, hero().equip) > bag_capacity(hero()) and slot_use(bag, hero().equip) > slot_use(hero().bag, hero().equip):
		notice = "Free a backpack slot for the quest item."
		return false
	hero().bag = bag
	var progress: Array = []
	progress.resize(q.objectives.size())
	progress.fill(0)
	journal[id] = {"state": "Active", "progress": progress, "zone": location}
	save()
	return true

func has_quest_offer_item(quest: Dictionary) -> bool:
	var actor := hero()
	if actor.is_empty():
		return false
	return actor.bag.any(func(stack: Dictionary) -> bool: return quest.get("offer_items", []).has(float(stack.id)))

func objectives_met(id: String) -> bool:
	var counts: Array = journal.get(id, {}).get("progress", [])
	var objectives: Array = quests.get(id, {}).get("objectives", [])
	for index in range(objectives.size()):
		if index >= counts.size() or int(counts[index]) < int(objectives[index][1]):
			return false
	return true

func finish(id: String, choice: int, completion_voice: String = "", speaker: String = "") -> bool:
	if hero().is_empty() or not journal.has(id) or journal[id].state != "Ready":
		return false
	if not objectives_met(id):
		notice = "Complete the quest objectives first."
		return false
	var q: Dictionary = quests[id]
	if not q.choices.is_empty() and (choice < 0 or choice >= q.choices.size()):
		notice = "Choose a reward before turning in the quest."
		return false
	var member := hero()
	if int(q.get("cost", 0)) > member.coin:
		notice = "You need %s for this turn-in." % coin_text(q.cost)
		return false
	var payouts: Array = q.rewards.duplicate(true)
	if not q.choices.is_empty():
		payouts.append(q.choices[choice])
	for reward in payouts:
		if not items.has(reward_item_key(reward[0])) or int(reward[1]) <= 0:
			notice = "The selected reward is missing from the item catalog."
			return false
	var bag: Array = member.bag.duplicate(true)
	for objective in q.objectives:
		if objective.size() < 3:
			continue
		var remaining: int = int(objective[1])
		var item_id := str(int(objective[2]))
		for index in range(bag.size() - 1, -1, -1):
			if bag[index].id == item_id:
				var count := mini(remaining, bag[index].qty)
				remove(bag, index, count)
				remaining -= count
				if remaining == 0:
					break
	for reward in payouts:
		receive(bag, reward_item_key(reward[0]), int(reward[1]))
	if slot_use(bag, member.equip) > bag_capacity(member) and slot_use(bag, member.equip) > slot_use(member.bag, member.equip):
		notice = "Free space in the backpack for your rewards."
		return false
	member.bag = bag
	place_bag_stacks(member)
	var payment := int(q.money) - int(q.get("cost", 0))
	member.coin += payment
	journal[id].state = "Completed"
	journal[id].recipient = member.name
	journal[id].reward_copper = payment
	journal[id].reward_items = payouts
	if not completion_voice.is_empty():
		journal[id].completion_voice = completion_voice
	if not speaker.is_empty():
		journal[id].completion_speaker = speaker
	save()
	return true

static func item_price(copper: int) -> String:
	return "%d\ue810  %d\ue811  %d\ue812" % [copper / 10000, (copper / 100) % 100, copper % 100]

static func coin_text(copper: int) -> String:
	var parts: PackedStringArray = []
	if copper >= 10000:
		parts.append("%d g" % (copper / 10000))
	if copper >= 100:
		parts.append("%d s" % ((copper / 100) % 100))
	parts.append("%d c" % (copper % 100))
	return "  ".join(parts)

static func dialogue(source: String, member: Dictionary) -> String:
	var rendered := source.replace("$B", "\n").replace("$b", "\n").replace("$N", "$n").replace("$R", "$r").replace("$C", "$c")
	var gender := RegEx.new()
	gender.compile("(?i)\\$g\\s*([^:;]+):([^;]+);")
	rendered = gender.sub(rendered, "$2" if member.get("gender", "male") == "female" else "$1", true)
	return rendered.replace("$n", member.get("name", "adventurer")).replace("$r", member.get("race", "traveler")).replace("$c", member.get("class", "adventurer"))


static func normalize_item(source: Dictionary) -> Dictionary:
	var item := source.duplicate(true)
	var category: String = item.get("category", "Gear")
	var grip: String = item.get("handedness", "")
	var inventory := 0
	match category:
		"Melee": inventory = 17 if grip == "two" else 13
		"Ranged": inventory = 15
		"Armor": inventory = 14 if "Shield" in item.get("name", "") or "Buckler" in item.get("name", "") else 5
	var die := int(item.get("die", 0)) if item.get("die", null) != null else 0
	var reduction: bool = item.get("dieType", "") == "reduction" or category == "Armor"
	item.merge({"icon": "", "quality": 1, "type": inventory, "class": 0 if "Draught" in item.get("name", "") else 15,
		"stack": 1, "bag": 0, "description": "", "damage": 0 if reduction else die, "armor": die if reduction else 0,
		"die": die, "buy": 0, "sell": 0, "bonus": "", "category": category, "stat": "Strength",
		"slots": 1, "damageType": "Physical", "statReq": 0, "diceCount": 1}, false)
	item.sell = vendor_price(item)
	item.quality = Equipment.quality(item)
	item.die = die
	item.slots = clampi(int(item.slots), 0, 20)
	item.diceCount = clampi(int(item.diceCount), 1, 24)
	return item

func retired_skill(id: String, item: Dictionary = {}) -> bool:
	return RETIRED_SKILLS.has(id) or (
		id.begins_with("fr-legacy-") and item.get("category") == "Skill" and RETIRED_SKILLS.values().has(item.get("name"))
	)

func archive_retired_skills(actor: Dictionary) -> void:
	var retired: Array = actor.get("retired_gear", [])
	for index in range(actor.bag.size() - 1, -1, -1):
		var stack: Dictionary = actor.bag[index]
		if retired_ammo.has(stack.id) or retired_skill(stack.id, imported_items.get(stack.id, {})):
			retired.append(actor.bag.pop_at(index))
	if actor.has("buyback"):
		actor.buyback = actor.buyback.filter(func(entry): return not retired_ammo.has(entry.id))
	if actor.has("learned_recipes"):
		actor.learned_recipes = actor.learned_recipes.filter(func(id): return not retired_ammo.has(id))
	var shortcuts: Array = actor.get("shortcuts",[])
	for i in range(shortcuts.size()):
		if str(shortcuts[i]).begins_with("item:") and retired_ammo.has(str(shortcuts[i]).trim_prefix("item:")):
			shortcuts[i] = ""
	if not retired.is_empty():
		actor.retired_gear = retired

func setup_actor(actor: Dictionary) -> void:
	if actor.get("class", "") == "Scion":
		actor["class"] = "Psion"
	if actor.get("class", "") == "Death Knight":
		actor.secondary = "Spirit"
	var saved_race := str(actor.get("race", ""))
	if SAVED_RACE_NAMES.has(saved_race):
		actor.race = SAVED_RACE_NAMES[saved_race]
	for race: Array in origins.get(actor.get("faction", ""), []):
		if race[0] == actor.get("race", ""):
			actor.portrait = race[1]
			break
	archive_retired_skills(actor)
	var ancestry: Array = Rules.RACES.get(actor.get("race", ""), Rules.RACES.Custom)
	if not actor.has("ancestry_hp"):
		actor.ancestry_hp = ancestry[0]
		if int(actor.hp) > 0:
			actor.hp = int(actor.hp) + int(ancestry[0])
	if actor.get("kind", "") == "Opponent" and not actor.has("boss_health"):
		var old_max := int(actor.ancestry_hp) + effective_stat(actor, "Strength") * 2
		for stat in ["Intellect", "Spirit", "Agility"]:
			old_max += effective_stat(actor, stat)
		if old_max > 50:
			actor.boss_health = mini(100, old_max)
	actor.merge({"identity": make_id("hero"), "kind": "Hero", "owner": "", "move": ancestry[2],
		"healing_die": ancestry[1], "feature": ancestry[3], "backgrounds": [{}, {}], "background_paid": [],
		"signature": "", "signature_notes": "", "signature_used": false, "actor_notes": "", "heroic": true,
		"door": Rules.empty_door(), "temporary": {}, "boss_health": 0}, false)
	if ClassKit.resource_max(actor) > 0:
		ClassKit.state(actor)
	if not actor.has("legacy_talents"):
		actor.legacy_talents = actor.get("known_abilities",[]).duplicate()
	if not actor.has("known_abilities"):
		actor.known_abilities = []
	if class_stat_total(actor) < SPECIALIZATION_POINTS and not str(actor.get("kit", {}).get("spec", "")).is_empty():
		var kit := ClassKit.state(actor)
		kit.spec = ""
		for id in kit.effects.keys():
			if not str(id).begins_with("supply_"):
				kit.effects.erase(id)
		kit.seal = ""
		kit.totem = ""
		kit.elemental.clear()
	for stat in STATS:
		if actor.temporary.has(stat):
			ClassKit.effect(actor, "supply_check_" + stat, stat + " check bonus",
				{"amount": int(actor.temporary[stat]), "charges": 1})
			actor.temporary.erase(stat)
	if actor.temporary.has("guard"):
		ClassKit.effect(actor, "supply_guard", "Consumable ward",
			{"armor": int(actor.temporary.guard), "charges": 1})
		actor.temporary.erase("guard")
	if actor.kind == "Hero" and not actor.has("point_revision"):
		actor.point_revision = 1
		var old: Dictionary = actor.stats.duplicate()
		for stat in STATS:
			actor.stats[stat] = clampi(int(actor.stats.get(stat, 0)), 0, 10)
		while Equipment.total_points(actor) > 25:
			var largest: String = STATS[0]
			for stat in STATS:
				if actor.stats[stat] > actor.stats[largest]:
					largest = stat
			actor.stats[largest] -= 1
		if old != actor.stats:
			actor.legacy_stats = old
			actor.milestones = int(actor.get("milestones", 0)) + Equipment.total_points({"stats": old}) - Equipment.total_points(actor)
		actor.milestones = clampi(maxi(int(actor.get("milestones", 0)), 5 - Equipment.total_points(actor)), 0, 25 - Equipment.total_points(actor))
	var spec: String = actor.get("kit", {}).get("spec", "")
	if spec != "":
		spec = school_name(actor.get("class",""),spec)
		actor.kit.spec = spec
	sync_prepared(actor)
	migrate_loadout(actor)
	record_discoveries(actor)
	actor.hp = mini(int(actor.hp), max_health(actor))
	if int(actor.hp) == 0:
		actor.door.active = true

func migrate_loadout(actor: Dictionary) -> void:
	var saved: Dictionary = actor.equip
	var loadout := {}
	for slot: String in saved:
		var item: Dictionary = items.get(saved[slot], {})
		if not duplicate_category(loadout, item, slot) and gear_slots(actor, item).has(slot) and Equipment.restriction(actor, item).is_empty():
			loadout[slot] = saved[slot]
	var off_allowed := ClassKit.titan_grip(actor) or int(items.get(loadout.get("main", ""), {}).get("type", 0)) != 17
	if not off_allowed:
		loadout.erase("off")
	for slot: String in saved:
		if loadout.has(slot):
			continue
		var id: String = saved[slot]
		var item: Dictionary = items.get(id, {})
		var placed := false
		if Equipment.restriction(actor, item).is_empty():
			for candidate: String in gear_slots(actor, item):
				if candidate == "off" and not off_allowed:
					continue
				if not loadout.has(candidate) and not duplicate_category(loadout, item, candidate):
					loadout[candidate] = id
					placed = true
					break
		if not placed:
			if items.has(id):
				receive(actor.bag, id, 1)
			else:
				var archived: Array = actor.get("retired_gear", [])
				archived.append({"id": id, "qty": 1})
				actor.retired_gear = archived
	actor.equip = loadout

# A save is the transaction boundary for both button actions and dice rolls.
# Store old values only for changed fields. A trade belongs to both characters.
var undo_world := {}
var last_roll: Dictionary = {}
var world_steps := []
var restoring_step := false

func actions_for(actor: Dictionary) -> Array:
	var history: Dictionary = action_history.get(actor.identity,{})
	if not is_same(history.get("actor"),actor):
		history = {"actor":actor,"steps":[],"previous":actor.duplicate(true)}
		action_history[actor.identity] = history
	return history.steps

func undo_fields(before: Dictionary, after: Dictionary) -> Array:
	var result := []
	var keys := before.duplicate()
	keys.merge(after)
	for key in keys:
		if key=="bar_row": continue # Page navigation is not a character edit.
		if before.has(key)!=after.has(key) or before.get(key)!=after.get(key):
			result.append([key,before.has(key),before.get(key)])
	return result

func remember_changes() -> void:
	var world := {"journal":journal,"met":met,"marked_regions":marked_regions,"visited":visited,"encounter":encounter}
	var current: Dictionary = roll_log.front() if roll_log else {}
	var rolled := not current.is_empty() and not is_same(current,last_roll)
	last_roll = current
	var step := {"title":"character change","actors":[],"fields":{},"world":[],"roll":current if rolled else {}}
	if undo_world and not restoring_step:
		step.world = undo_fields(undo_world,world)
	undo_world = world.duplicate(true)
	for member: Dictionary in party:
		if not member.has("identity"): continue
		var id: String = member.identity
		var known := action_history.has(id) and is_same(action_history[id].actor,member)
		actions_for(member)
		var history: Dictionary = action_history[id]
		var previous: Dictionary = history.previous
		var edits := undo_fields(previous,member)
		history.previous = member.duplicate(true)
		if not known or restoring_step: continue
		if previous.has("hp") and member.has("hp") and int(member.hp)<int(previous.hp):
			gameplay_effect.emit("damage")
		var previous_stats: Dictionary = previous.get("stats",{})
		var current_stats: Dictionary = member.get("stats",{})
		for stat in current_stats:
			if previous_stats.has(stat) and int(current_stats[stat])>int(previous_stats[stat]):
				gameplay_effect.emit("stat")
				break
		if edits or (rolled and current.get("owner","")==id) or (step.world and is_same(member,hero())):
			step.actors.append(id)
			step.fields[id] = edits
			if edits: step.title = str(edits[0][0]).capitalize()
	if rolled: step.title = current.get("text","roll")
	if step.world and step.actors: world_steps.append(step)
	for id in step.actors:
		action_history[id].steps.append(step)
	history_changed.emit()

func restore_fields(target: Dictionary, edits: Array) -> void:
	for edit in edits:
		if edit[1]: target[edit[0]] = edit[2]
		else: target.erase(edit[0])

func undo_action(actor: Dictionary) -> void:
	var steps := actions_for(actor)
	if steps.is_empty(): return
	var step: Dictionary = steps.back()
	if step.world and not is_same(world_steps.back(),step):
		notice = "Undo the party’s newer journal or travel change first."
		return
	for id in step.actors:
		var history: Dictionary = action_history.get(id,{})
		if not history or not party.has(history.actor) or not history.steps or not is_same(history.steps.back(),step):
			notice = "Undo the other character’s newer changes first."
			return
	for id in step.actors:
		var history: Dictionary = action_history[id]
		restore_fields(history.actor,step.fields[id])
		history.steps.pop_back()
	if step.world: world_steps.pop_back()
	for edit in step.world:
		if edit[1]: set(edit[0],edit[2])
	if step.roll:
		var index := roll_log.find_custom(func(entry): return is_same(entry,step.roll))
		if index>=0: roll_log.remove_at(index)
	location = character_zone(hero())
	notice = "Undid " + step.title
	restoring_step = true
	save()
	restoring_step = false

func use_consumable(index: int) -> bool:
	var actor := hero()
	if actor.is_empty() or index < 0 or index >= actor.bag.size():
		return false
	var item: Dictionary = items.get(actor.bag[index].id, {})
	var effect := Equipment.supply(item)
	var gate := item_gate(actor, item)
	if not gate.is_empty():
		notice = gate
		return false
	var ap := int(effect.get("ap", 0))
	var problem := ClassKit.ap_error(self, actor, ap)
	if not problem.is_empty():
		notice = problem
		return false
	var target_type: String = effect.get("target", "")
	var targets := [ClassKit.table_result()] if target_type.begins_with("enem") else [actor]
	var outcomes := PackedStringArray()
	for target: Dictionary in targets:
		var outcome := (await apply_supply(target, effect, actor))
		if not outcome.is_empty():
			outcomes.append(target.name + " · " + outcome)
	if target_type.begins_with("all"):
		outcomes.append("At the table · "+Equipment.supply_effect_text(effect))
	if outcomes.is_empty():
		notice = "This item would have no effect right now."
		return false
	ClassKit.spend_ap(self, ap)
	remove(actor.bag, index)
	notice = item.name + " · " + " / ".join(outcomes)
	log_roll("%s used %s" % [actor.name, notice], {"icon":"res://assets/icons/%s.webp" % item.get("icon","")}, false)
	save()
	return true

func apply_supply(target: Dictionary, effect: Dictionary, source: Dictionary = {}) -> String:
	var temporary: Dictionary = target.get("temporary",{})
	match effect.get("kind", ""):
		"heal", "mana", "rejuvenate":
			var restored := PackedStringArray()
			if effect.kind != "mana":
				var healing := ClassKit.heal(self, target, int(effect.amount))
				if healing > 0:
					restored.append("%d HP" % healing)
			if effect.kind != "heal" and ClassKit.resource(target) == "Mana" and ClassKit.resource_max(target) > 0:
				var before := int(ClassKit.state(target).pool)
				ClassKit.adjust_resource(target, int(effect.get("mana", effect.amount)))
				var mana := int(ClassKit.state(target).pool) - before
				if mana > 0:
					restored.append("%d Mana" % mana)
			if not restored.is_empty():
				return "restored " + " and ".join(restored)
		"stat":
			var key := "supply_check_" + str(effect.stat)
			var amount := int(effect.get("amount", 1))
			if int(ClassKit.active(target).get(key, {}).get("amount", 0)) < amount:
				ClassKit.effect(target, key, str(effect.stat) + " check bonus", {"amount": amount, "charges": 1})
				return Equipment.supply_effect_text(effect)
		"guard":
			var amount := int(effect.get("amount", 2))
			if int(ClassKit.active(target).get("supply_guard", {}).get("armor", 0)) < amount:
				ClassKit.effect(target, "supply_guard", "Consumable ward", {"armor": amount, "charges": 1})
				return Equipment.supply_effect_text(effect)
		"stamina", "decoy":
			var amount := int(effect.get("amount", 3 if effect.kind == "stamina" else 4))
			if int(temporary.get(effect.kind, 0)) < amount:
				temporary[effect.kind] = amount
				return Equipment.supply_effect_text(effect)
		"explosive":
			return "%d damage to one nearby target" % Racials.outgoing(self, source, int((await rules.dice_roll(effect.die)).total))
		"spell_damage":
			var roll := int((await rules.dice_roll(effect.die)).total)
			return "%d %s damage" % [ClassKit.deal(self, target, roll, source, true), effect.school]
		"snare", "speed":
			ClassKit.effect(target, "supply_" + effect.kind, "Chilled" if effect.kind == "snare" else "Swiftness",
				{"move": 0 if effect.kind == "snare" else int(effect.get("amount", 10)), "supply_turn": true,
				"supply_pending": effect.kind == "snare" and not encounter.is_empty(), "rounds": 1})
			return Equipment.supply_effect_text(effect)
		"conceal", "attack":
			var id := "supply_" + str(effect.kind)
			if not ClassKit.active(target).has(id):
				ClassKit.effect(target, id, "Concealment" if effect.kind == "conceal" else "Attack bonus",
					{"amount": int(effect.get("amount", 1)), "charges": 1})
				return Equipment.supply_effect_text(effect)
		"narrative":
			return str(effect.text)
		"rage":
			if ClassKit.resource(target) == "Rage":
				var before: int = ClassKit.state(target).pool
				ClassKit.adjust_resource(target, effect.amount)
				if int(ClassKit.state(target).pool) > before:
					return "%d Rage restored" % (int(ClassKit.state(target).pool) - before)
		"cleanse":
			var poison := ClassKit.active(target).erase("poison")
			var curse := ClassKit.active(target).erase("curse")
			if poison or curse:
				return "cleansed"
		"freedom":
			var freed := false
			for id in ["rooted", "stunned", "supply_snare"]:
				freed = ClassKit.active(target).erase(id) or freed
			if freed:
				return "movement restored"
		"recall":
			var hearth := str(target.get("hearth", ""))
			if encounter.is_empty() and zones.has(hearth) and location != hearth:
				location = hearth
				target.current_zone = hearth
				visited[hearth] = true
				return "returned to " + str(zones[hearth].name)
	return ""

func expire_supplies(actor: Dictionary) -> void:
	actor.temporary.clear()
	actor.hp = mini(int(actor.hp), max_health(actor))

func make_id(prefix: String) -> String:
	return "%s-%s" % [prefix, Crypto.new().generate_random_bytes(8).hex_encode()]

func slot_use(bag: Array, _worn: Dictionary = {}) -> int:
	return bag.size()

func log_roll(message: String, result: Dictionary = {}, persist: bool = true) -> void:
	if resolving_table and table_notes:
		var details := table_notes.filter(func(note): return not (note.ends_with(" damage") and ("takes " in message or "damage rolled" in message)))
		if details: message += " · " + " · ".join(details)
	var entry := {"owner":result.get("owner", hero().get("identity","")), "time":Time.get_datetime_string_from_system(false,true), "icon":result.get("icon",""), "text": message, "crit": result.get("crit", false), "fumble": result.get("fumble", false)}
	if result.has("spell"): entry.spell = result.spell
	roll_log.push_front(entry)
	if roll_log.size() > 120:
		roll_log.resize(120)
	if persist:
		save()

func weapon_stat(item: Dictionary) -> String:
	if not Equipment.is_weapon(item): return ""
	return Equipment.weapon_stat(item)

func weapon_damage(actor: Dictionary, item: Dictionary) -> Dictionary:
	var dice := item_dice(item,actor)
	var result: Dictionary = await rules.dice_roll(maxi(2,dice.x),maxi(1,dice.y),true,true,false,false,true,Equipment.advantage(item))
	if result.fumble: result.total = 0
	result.icon = "Attack Icon"
	result.owner = actor.get("identity","")
	result.detail = "%dd%d%s (%s)" % [dice.y,dice.x,Equipment.adv_label(item),Rules.dice_text(result.groups)]
	if result.fumble: result.detail += " · Miss"
	return result

func item_dice(item: Dictionary, actor: Dictionary = {}) -> Vector2i:
	var raw_die := int(item.get("die", maxi(int(item.get("damage", 0)), int(item.get("armor", 0)))))
	var raw_count := int(item.get("diceCount", 1))
	var stat := effective_stat(actor, item.get("stat", "Strength")) if actor.has("equip") else int(actor.get("stats", {}).get(item.get("stat", "Strength"), 0))
	var die := Rules.scale(item.get("dieByStat", {}), stat, raw_die)
	if Equipment.is_weapon(item):
		var count := Rules.scale(item.get("diceCountByStat", {}), stat, raw_count)
		if die * count > 20:
			return Vector2i(10, 2)
		return Vector2i(die, count)
	return Vector2i(die, Rules.scale(item.get("diceCountByStat", {}), stat, raw_count))

func choose_background(actor: Dictionary, slot: int, index: int, persist: bool = true) -> bool:
	if slot not in [0, 1] or (slot == 1 and actor.race != "Human") or index < 0 or index >= Rules.BACKGROUNDS.size():
		return false
	var source: Array = Rules.BACKGROUNDS[index]
	if actor.backgrounds[1 - slot].get("name", "") == source[0] and source[0] != "Custom":
		notice = "Choose a different background for this slot."
		return false
	actor.backgrounds[slot] = {"name": source[0], "proficiency": source[1], "dice": source[2], "custom": source[0] == "Custom", "kit": source[3]}
	if source[0] != "Custom":
		await grant_background(actor, slot, false)
	if persist:
		save()
	return true

func grant_background(actor: Dictionary, slot: int, persist: bool = true) -> void:
	if slot in actor.background_paid or actor.backgrounds[slot].is_empty():
		return
	var record: Dictionary = actor.backgrounds[slot]
	actor.background_paid.append(slot)
	var count := clampi(int(record.dice), 0, 12)
	if count:
		var result: Dictionary = (await rules.dice_roll(6, count))
		actor.coin += result.total * 100
		log_roll("%s background · %dd6 (%s) = %d silver" % [record.name, count, Rules.dice_text(result.groups), result.total], result, false)
	for label: String in record.kit:
		var id := ""
		for candidate in seed_items:
			if items[candidate].name == label:
				id = candidate
				break
		if id.is_empty():
			id = "fr-kit-" + label.to_lower().replace(" ", "-")
			if not items.has(id):
				imported_items[id] = {"name": label, "category": "Gear", "slots": 1, "description": "Background starting gear."}
				items[id] = normalize_item(imported_items[id])
		receive(actor.bag, id, 1)
	if persist:
		save()

func add_companion(name: String, kind: String, owner: String) -> void:
	var actor := {"name": name, "kind": kind, "race": kind, "owner": owner, "portrait": "@inv_misc_groupneedmore",
		"faction": party[0].faction if not party.is_empty() else "Alliance", "class": "Companion", "crest": "hunter",
		"primary": "Strength", "secondary": "Agility", "stats": {"Strength": 1, "Agility": 1, "Intellect": 1, "Spirit": 1},
		"hp": 5, "bag": [], "equip": {}, "coin": 0, "milestones": 0, "last_stat": "", "mounts": [], "pets": [], "hearth": location}
	setup_actor(actor)
	if kind == "Beast":
		receive(actor.bag, "fr-claws", 1)
	party.append(actor)
	active = party.size() - 1
	save()

func remove_actor(index: int) -> void:
	var id: String = party[index].identity
	party.remove_at(index)
	for actor: Dictionary in party:
		if actor.owner == id:
			actor.owner = ""
	if index < active:
		active -= 1
	active = clampi(active, 0, maxi(0, party.size() - 1))
	encounter = {}
	save()

func actor_by_id(id: String) -> Dictionary:
	for actor: Dictionary in party:
		if actor.identity == id:
			return actor
	return {}

func transfers(source: Dictionary) -> Array:
	var targets: Array = []
	for entry: Dictionary in party:
		if entry.identity != source.identity:
			targets.append(entry)
	return targets

func transfer(source: Dictionary, index: int, destination: Dictionary, quantity: int, slot: String = "") -> bool:
	if source.is_empty() or destination.is_empty() or source.identity == destination.identity or not party.has(source) or not party.has(destination):
		return false
	var id: String
	if not slot.is_empty():
		id = source.get("equip", {}).get(slot, "")
		quantity = 1
		if slot in ["bag1", "bag2", "bag3", "bag4"]:
			var without: Dictionary = source.equip.duplicate()
			without.erase(slot)
			if slot_use(source.bag, without) > capacity(source, without):
				notice = "Free the bag’s space before transferring it."
				return false
	else:
		if index < 0 or index >= source.bag.size():
			return false
		id = source.bag[index].id
		quantity = mini(quantity, source.bag[index].qty)
	if not items.has(id) or quantity <= 0:
		return false
	var bag: Array = destination.bag.duplicate(true)
	receive(bag, id, quantity)
	if slot_use(bag, destination.equip) > bag_capacity(destination):
		notice = "The recipient has insufficient carrying space."
		return false
	destination.bag = bag
	if not slot.is_empty():
		source.equip.erase(slot)
		source.hp = mini(int(source.hp), max_health(source))
	else:
		remove(source.bag, index, quantity)
	notice = "Sent %s to %s." % [items[id].name, destination.name]
	save()
	return true

func add_library_item(actor: Dictionary, id: String, training: bool = false, staff: bool = false) -> bool:
	if actor.is_empty() or not party.has(actor) or not items.has(id):
		return false
	var item: Dictionary = items[id]
	var cost := 0
	if training:
		if not staff or effective_stat(actor, item.stat) < int(item.statReq):
			notice = "Meet the stat requirement and consult an expert."
			return false
		cost = 10000 * int(item.statReq)
		if int(actor.coin) < cost:
			notice = "Training costs %s." % coin_text(cost)
			return false
	if item.get("category") in ["Skill", "Spell"]:
		if actor.bag.any(func(stack: Dictionary) -> bool: return stack.id == id):
			notice = "This entry is already on the sheet."
			return false
	var bag: Array = actor.bag.duplicate(true)
	receive(bag, id, 1)
	if slot_use(bag, actor.equip) > bag_capacity(actor):
		notice = "There is insufficient carrying space."
		return false
	actor.bag = bag
	if cost:
		actor.coin -= cost
	notice = "Added %s." % item.name
	save()
	return true

func store_item(id: String, record: Dictionary) -> void:
	if id.is_empty():
		id = make_id("fr-custom")
	item_overrides[id] = normalize_item(record)
	items[id] = item_overrides[id]
	save()

func erase_item(id: String) -> bool:
	if not id.begins_with("fr-custom-") or not item_overrides.has(id):
		return false
	for actor: Dictionary in party:
		if actor.get("equip", {}).values().has(id) or actor.bag.any(func(stack: Dictionary) -> bool: return stack.id == id):
			notice = "This entry is still carried or equipped."
			return false
	item_overrides.erase(id)
	items.erase(id)
	save()
	return true

func turn_actor() -> Dictionary:
	if encounter.is_empty() or encounter.entries.is_empty():
		return {}
	return actor_by_id(encounter.entries[encounter.turn].id)

