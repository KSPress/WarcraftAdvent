extends SceneTree

const Kit := preload("res://scripts/class_kit.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var hub := (load("res://hub.tscn") as PackedScene).instantiate()
	root.add_child(hub)
	var book: Chronicle = hub.book
	book.party.clear()
	var job: Array = book.origins.classes.filter(func(entry: Array) -> bool: return entry[0] == "Primalist")[0]
	var stats := {"Strength": 1, "Spirit": 2, "Intellect": 1, "Agility": 0}
	await book.create_hero("Runa", "Alliance", book.origins.Alliance[0], job, stats, "9", [], "", "female", [], {"kit": 0})
	var actor := book.hero()
	verify(actor.known_abilities.is_empty(), "New heroes must purchase starter spells")
	verify(not Kit.change_specialization(book, actor, "Elemental"), "Starting stats must not unlock specialization")
	actor.stats[actor.primary] += 1
	verify(not Kit.change_specialization(book, actor, "Elemental"), "Four combined points must leave specialization locked")
	actor.stats[actor.secondary] += 1
	verify(Kit.change_specialization(book, actor, "Elemental"), "Five combined points across the class stats must unlock specialization")
	book.setup_actor(actor)
	verify(not book.ability_known(actor, "flame_shock") and "flame_shock" not in actor.prepared, "Specialization and reload cannot grant unpaid spells")
	verify(book.ability_cost({"class":"Warrior"},"charge")==100, "Charge costs one silver")
	verify(book.ability_cost(actor,"flame_shock")==400, "Flame Shock costs four silver")
	var count := 0
	for role in book.origins.classes:
		var groups: Dictionary = book.class_kits[role[0]]
		verify(groups.size() == 4, "Each class needs three lanes and General")
		var seen := {}
		for lane in groups:
			verify(groups[lane].size() == (5 if lane == "Shared" else 10), "Unexpected capacity for " + lane)
			for entry in groups[lane]:
				verify(not seen.has(entry.id), "Duplicate ability " + entry.id)
				seen[entry.id] = true
				var hero := {"class":role[0]}
				var price := book.ability_cost(hero,entry.id)
				var level := maxi(1,4*book.ability_tier(hero,entry.id))
				var expected := 100 if lane == "Shared" else int(book.class_training.prices[role[0]].get(entry.name,{}).get("copper",book.class_training.rates[role[0]][str(level)]))
				verify(price > 0 and price == expected, "Wrong price for " + entry.name)
				count += 1
	verify(count == 385, "Verify all 385 class lessons")
	var dwarf: Dictionary = book.zone_data("132").npcs.filter(func(n):return book.trainer_school(actor,n,"132")=="Elemental")[0]
	book.location = "132"
	actor.coin = 399
	verify(not book.learn_ability("flame_shock",dwarf,"132") and actor.coin == 399, "Keystone requires full payment")
	actor.coin = 400
	verify(book.learn_ability("flame_shock",dwarf,"132") and actor.coin == 0, "Keystone charges the listed fee")
	book.setup_actor(actor)
	verify(book.ability_known(actor,"flame_shock"), "Preserve paid spells")
	book.location = "9"
	for ancestry in [6, 12]:
		for power in [0, 10]:
			var scores := {"Strength":power,"Spirit":10,"Agility":5,"Intellect":10-power}
			verify(book.starting_health(scores, ancestry) == ancestry + 25 + power, "Wrong racial HP")
	verify(book.ability_tier(actor, "lightning_shield") == 6 and book.ability_lock(actor, "lightning_shield") != "" and book.ability_lock(actor, "earth_shock") != "", "Branch lessons need six points, keystones stay exclusive")
	verify(book.ability_lock(actor, "thunderstorm") != "", "Capstone must wait for mastery")
	var shields: int = pack_index(actor, "2362")
	verify(shields >= 0 and not book.equip(shields, "gear1") and book.equip(shields, "off"), "A starter shield must fit only the off hand")
	verify(book.armor_pool(actor).formula == "d6", "An off-hand shield must provide its normal armor reduction")
	actor.equip = {"gear2": "2362"}
	book.migrate_loadout(actor)
	verify(actor.equip.get("off") == "2362" and not actor.equip.has("gear2"), "Legacy flexible shields must migrate without duplicating")
	var npc: Dictionary = book.zone_data("9").npcs.filter(func(entry: Dictionary) -> bool: return book.trainer_for(actor, entry))[0]
	verify(book.training_problem(actor, "thunderstorm", npc, "9").contains("15"), "Trainer must enforce mastery")
	var price := book.ability_cost(actor, "earthbind")
	verify(price > 0, "Use the local trainer’s spell price")
	actor.coin = price - 1
	verify(not book.learn_ability("earthbind", npc, "9"), "Unaffordable training must fail")
	actor.coin = price + 70
	verify(not book.learn_ability("earthbind", npc, "12") and book.learn_ability("earthbind", npc, "9"), "Only the current region’s trainer may teach")
	verify(actor.coin == 70 and not book.learn_ability("earthbind", npc, "9") and actor.coin == 70, "Training must be paid once")
	verify(not book.ability_ready(actor, "earthbind") and not book.toggle_prepared(actor, "earthbind"), "Buying must not grant an active slot")
	await hub.tabletop.rest(actor)
	verify(book.toggle_prepared(actor, "earthbind") and book.ability_ready(actor, "earthbind"), "Rest unlocks preparation")
	actor.preparing = false
	var copy := actor.duplicate(true)
	copy.stats = {"Strength":10, "Spirit":5, "Intellect":5, "Agility":5}
	verify(book.class_capacity(copy) == 15 and book.ability_lock(copy, "thunderstorm").is_empty(), "15 combined grants mastery")
	copy.stats.Spirit = 10
	verify(book.class_capacity(copy) == 15, "Capacity stays at 15")
	copy.milestones = 2
	copy.stats.Spirit = 5
	verify(not book.can_train(copy,"Agility"), "Cannot exceed 25")
	copy.stats.Agility = 2
	copy.last_stat = "Spirit"
	verify(not book.can_train(copy,"Spirit") and not book.can_train(copy,"Strength") and book.can_train(copy,"Agility"), "Alternate attributes up to ten")
	copy.equip = {"gear1":"718","gear6":"718"}
	copy.bag = []
	book.migrate_loadout(copy)
	verify(copy.equip.size() == 1 and copy.bag.size() == 1, "Return duplicate gear to the backpack")
	verify(not book.duplicate_category({"gear1":"718"}, {"type":11}, "gear2"), "Rings may repeat")
	var stone: Dictionary = book.class_kits.Primalist.Elemental[1]
	verify((await Kit.cast(book, actor, stone, [actor])).contains("trainer"), "Unlearned abilities must be unusable")

	actor.hp = 2
	Kit.state(actor).pool = 1
	book.encounter = {"entries": [{"id": actor.identity}], "turn": 0, "round": 1, "spent": 1}
	verify(not (await book.use_consumable(pack_index(actor, "117"))) and actor.hp == 2, "Food requires all three AP in an encounter")
	book.encounter.spent = 0
	verify((await book.use_consumable(pack_index(actor, "117"))) and actor.hp == 4 and book.encounter.spent == 3, "Food restores converted HP for three AP")
	book.encounter.spent = 0
	verify((await book.use_consumable(pack_index(actor, "159"))) and Kit.state(actor).pool == 3 and book.encounter.spent == 3, "Drink restores converted Mana for three AP")
	var feast := book.Equipment.supply(book.items["43015"])
	verify(feast.get("kind") == "rejuvenate" and feast.get("ap") == 3 and feast.get("amount", 0) > 0 and feast.get("mana", 0) > 0,
		"Scripted Fish Feast must restore health and mana for three AP")
	verify(book.Equipment.supply(book.items["22826"]).get("kind") == "conceal", "Sneaking Potion must grant its next-check effect")
	book.receive(actor.bag, "wa-scroll-frost", 1)
	book.encounter = {}
	var normal := Kit.movement(actor)
	verify(await book.use_consumable(pack_index(actor, "wa-scroll-frost")), "Frost Snare needs no character selection")
	verify(Kit.movement(actor)==normal and not Kit.active(actor).has("supply_snare") and pack_index(actor,"wa-scroll-frost")==-1, "External snare consumes the scroll without slowing the caster")
	book.receive(actor.bag, "954", 1)
	var strength := book.effective_stat(actor, "Strength")
	verify(await book.use_consumable(pack_index(actor, "954")), "Strength scroll must work out of combat")
	verify(book.effective_stat(actor, "Strength") == strength and Kit.d20_bonus(actor, "Agility") == 0,
		"Scrolls must preserve the stat and ignore unrelated rolls")
	verify(Kit.d20_bonus(actor, "Athletics") == 1 and Kit.d20_bonus(actor, "Strength") == 0,
		"Only the next associated d20 roll gains the bonus")
	var tooltip: String = hub.item_tooltip(book.items["2362"])
	verify(not tooltip.contains("WoW stats") and tooltip.contains("Off hand") and tooltip.contains("Purchase price"),
		"Item descriptions must use tabletop rules and keep prices")
	book.save()
	var reopened := Chronicle.new()
	reopened.load_catalog()
	reopened.restore()
	verify(reopened.ability_known(reopened.hero(), "earthbind"), "A trained ability must persist")
	if failures == 0:
		print("Verified progression, trainer prices, off-hand migration, food, drink, and one-use scrolls.")
	quit(1 if failures else 0)

func pack_index(actor: Dictionary, id: String) -> int:
	return actor.bag.find_custom(func(stack: Dictionary) -> bool: return stack.id == id)

func verify(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
