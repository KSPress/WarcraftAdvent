extends SceneTree

const Rules = preload("res://scripts/four_rules.gd")
const Exchange = preload("res://scripts/four_exchange.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func expect(check: bool, label: String) -> void:
	if not check:
		push_error(label)
		failed = true

func settle() -> void:
	for index in range(4):
		await process_frame

func run() -> void:
	root.size = Vector2i(1260, 820)
	var hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	var book: RefCounted = hub.book
	if not book.party.is_empty():
		push_error("Use an empty profile for this regression test.")
		quit(1)
		return
	expect(book.seed_items.size() == 234, "The playable collection must exclude the four vessel skills")
	expect(not book.items.has("seed-161"), "A retired vessel skill remains playable")
	expect(Rules.formula("{{S}} {{Smod}} {{Sx5}} {{Sd4}}", 6) == "6 +6 30 6d4", "Scaled formulas changed")
	var scaled := {"5": 1, "7": 3, "10": 6}
	expect(Rules.scale(scaled, 8, 0) == 3, "Scaling must use the highest eligible threshold")
	book.rules.random.seed = 421
	var saw_critical := false
	for number in range(40):
		var weapon: Dictionary = (await book.rules.dice_roll(4, 3, true))
		var armor: Dictionary = (await book.rules.dice_roll(4, 3))
		saw_critical = saw_critical or weapon.crit
		expect(armor.total >= 3 and armor.total <= 12 and not armor.crit, "Armor must not explode")
		expect(not (await book.rules.dice_roll(4, 3, true, false)).crit, "Minions cannot crit")
	expect(saw_critical, "Exploding weapon dice did not record a crit")
	var stats := {"Strength": 3, "Agility": 1, "Spirit": 0, "Intellect": 0}
	await book.create_hero("Tala", "Alliance", book.origins.Alliance[0], book.origins.classes[0], stats, "9", [0, 1], "Read tracks")
	var hero: Dictionary = book.hero()
	expect(hero.hp == 15 and hero.healing_die == 8 and hero.background_paid.size() == 2, "Ancestry and backgrounds did not initialize")
	book.store_item("fr-custom-armor-test", {"name": "Test Coat", "category": "Armor", "die": 6})
	book.store_item("fr-custom-shield-test", {"name": "Test Shield", "category": "Armor", "die": 4, "diceCount": 2})
	hero.equip.chest = "fr-custom-armor-test"
	hero.equip.off = "fr-custom-shield-test"
	book.migrate_loadout(hero)
	var reduction: Dictionary = hub.tabletop.roll_armor(hero)
	expect(hero.equip.has("gear1") and hero.equip.get("off") == "fr-custom-shield-test", "Armor must migrate to gear and keep a shield in the off hand")
	expect(book.armor_pool(hero).formula == "d6 + 2d4" and int(reduction.total) in range(3, 15), "Imported armor must keep all of its reduction dice")
	hero.equip = {"off": "1201", "gear2": "285", "gear3": "718", "gear5": "40680"}
	expect(book.armor_pool(hero).formula == "d6 + d4 + 1", "A shield, mail vest and gloves must combine as d6 + d4 + 1")
	for index in range(20):
		var stacked: Dictionary = hub.tabletop.roll_armor(hero)
		expect(int(stacked.total) in range(3, 12), "Armor must roll every equipped die once and add flat reduction")
	var prior_stats: Dictionary = hero.stats.duplicate()
	expect(book.effective_stat(hero, "Arcana") == book.effective_stat(hero, "Intellect"), "Unqualified gear grants no Arcana")
	for key in book.items["40680"].gates:
		hero.stats[key] = book.items["40680"].gates[key]
	expect(book.effective_stat(hero, "Arcana") == book.effective_stat(hero, "Intellect") + 1, "A spellcaster necklace must add one to Arcana")
	hero.stats = prior_stats
	hub.go("Party")
	hub.tabletop.select_page("Sheet")
	await settle()
	hub.panes.explain("Armor")
	var formula_visible := false
	for line in hub.panes.modal.find_children("*","Label",true,false):
		if "d6 + d4 + 1" in line.text: formula_visible = true
	expect(formula_visible, "The armor hold panel must show the full reduction formula")
	hub.panes.dismiss()
	hero.equip = {"gear5": "718"}
	hub.tabletop.incoming = 6
	var before_hit: int = hero.hp
	await hub.tabletop.take_hit(hero, "Armor")
	expect(hero.hp == before_hit - 5, "Flat-only armor must reduce an incoming hit without rolling")
	hero.equip.clear()
	var currency: int = hero.coin
	await book.grant_background(hero, 0)
	expect(hero.coin == currency, "A background could be claimed twice")
	var max_hp: int = book.max_health(hero)
	Rules.adjust_hp(hero, -max_hp, max_hp)
	expect(hero.hp == 0 and hero.door.active and hero.door.failures == 0, "Initial knockout did not enter Death’s Door correctly")
	Rules.adjust_hp(hero, -1, max_hp)
	expect(hero.door.failures == 1, "Taking damage while down must fail one save")
	for counter in range(3):
		Rules.death_save(hero, 11)
	expect(hero.hp == 1 and not hero.door.active, "Three successful saves must stabilize at 1 HP")
	hero.signature_used = true
	await hub.tabletop.rest(hero)
	expect(hero.hp > 1 and not hero.signature_used, "Racial rest must heal and refresh the signature")
	book.add_companion("Gale", "Beast", hero.identity)
	var pet: Dictionary = book.hero()
	expect(pet.bag[0].id == "fr-claws", "Beast did not gain its natural weapon")
	expect(pet.owner==hero.identity and book.encounter.is_empty(),"Companion needs its owner without a turn queue")
	var ship := {"identity": "old-vessel", "name": "Moonwake", "capacity": 20, "bag": [], "systems": [["Deck Gun", 4]]}
	book.archived_vehicles.append(ship)
	expect(book.transfers(hero).size() == 1 and not book.transfer(hero, 0, ship, 1), "Archived vessels must not be transfer targets")
	expect(book.transfer(hero, 0, pet, 1), "Party gear transfer was removed")
	book.receive(pet.bag, "2361", book.bag_capacity(pet) - pet.bag.size())
	var hero_count: int = hero.bag.size()
	expect(not book.transfer(hero, 0, pet, 1) and hero.bag.size() == hero_count, "Over-capacity transfer mutated the source")
	hero.bag.append({"id": "seed-161", "qty": 1})
	book.active = 0
	# Qualify for the bridle's converted riding-item point gate before collecting it.
	for stat: String in ["Strength", "Intellect", "Spirit", "Agility"]:
		hero.stats[stat] = 5
	book.receive(hero.bag, "2411", 1)
	hub.selected_stack = hero.bag.size() - 1
	hub.learn_collectible()
	expect(hero.mounts.has("2411"), "Warcraft mounts must still be collectible")
	hub.go("Party")
	await settle()
	for page: String in ["Roster", "Rules", "Archive", "Sheet"]:
		hub.tabletop.select_page(page)
		await settle()
	hub.go("Pack")
	hub.inventory_mode = "Library"
	await settle()
	hub.tabletop.inspect_item("seed-233")
	await settle()
	var export_text := Exchange.markdown(book)
	var payload := Exchange.read(export_text)
	expect(Exchange.valid_campaign(payload.campaign), "Could not validate our own archive")
	book.apply_snapshot(payload.campaign)
	expect(book.party.size() == 2 and book.archived_vehicles[0].systems[0][0] == "Deck Gun" and int(book.archived_vehicles[0].systems[0][1]) == 4, "Earlier vehicle records did not round-trip")
	expect(book.hero().mounts.has("2411"), "Campaign reload lost a learned mount")
	expect(book.hero().retired_gear[0].id == "seed-161" and not book.hero().bag.any(func(stack: Dictionary) -> bool: return stack.id == "seed-161"), "Earlier vessel skills should be preserved outside of playable gear")
	var legacy := {
		"version": 1,
		"character": {"id": "traveler", "name": "Imported", "race": {"id": "human", "hpDie": 8, "hpBonus": 8},
			"stats": {"might": 3, "agile": 1}, "inventory": ["seed-233"], "equipped": ["seed-233"], "deathDoor": Rules.empty_door()},
		"library": [{"id": "seed-233", "name": "Lightsaber", "category": "martial", "die": 4, "stat": "heart"}],
		"vehicle": {"id": "legacy-ship", "name": "Legacy vessel", "stats": {"agile": 2},
			"cargo": ["seed-233"], "techSlots": [{"id": "system", "techId": "tech-ion-cannon"}]}
	}
	expect(Exchange.import_legacy(book, legacy), "Legacy archive did not import")
	expect(book.party.size() == 3 and book.archived_vehicles[1].fourrunner[0].id == "legacy-ship", "Legacy import must preserve ship data in the archive")
	var gear_id: String = book.party[2].equip.main
	expect(book.items[gear_id].name == "Runeblade", "Legacy gear did not receive the Azeroth name")
	print("Verified character mechanics, gear transfers, collectible mounts, and archival preservation of earlier Voyage records.")
	quit(1 if failed else 0)
