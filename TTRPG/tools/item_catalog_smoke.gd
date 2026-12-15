extends SceneTree

const Kit = preload("res://scripts/class_kit.gd")
const Equipment = preload("res://scripts/equipment_rules.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func verify(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func run() -> void:
	var hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	var book: Chronicle = hub.book
	var role: Array = book.origins.classes[0]
	var stats := {"Strength": 1, "Intellect": 1, "Spirit": 1, "Agility": 0}
	await book.create_hero("Test hero", "Alliance", book.origins.Alliance[0], role, stats, "9")
	var actor: Dictionary = book.hero()
	var item := {"name": "Level-six blade", "type": 13, "class": 2, "subclass": 7, "requirements": ["WoW level 6"]}
	Equipment.tune_warcraft(item)
	Equipment.tune_requirements(item)
	verify(item.points_required == 7, "Level six maps to two milestones above creation")
	item.requirements = ["WoW level 7"]
	Equipment.tune_requirements(item)
	verify(item.points_required == 7, "Levels in the same band share a gate")
	verify(book.item_gate(actor, item).contains("7 total"), "Three points must not satisfy a seven-point gate")
	actor.stats.Agility = 4
	verify(book.item_gate(actor, item).is_empty(), "Seven points should satisfy level seven and its weapon stat")
	actor.stats.Strength = 0
	actor.stats.Agility = 5
	verify(book.item_gate(actor, item).contains("Strength 1"), "Specific weapon attribute must also be checked")
	verify("One-Hand Swords" in Equipment.catalog_types(item), "Weapon subclass must be filterable")
	verify("Renown mounts" in Equipment.catalog_types(book.items.get("43958", {})) or book.items.values().any(func(entry): return "Renown mounts" in entry.get("mount_tags", [])), "Renown source metadata is missing")
	verify("Dungeon & raid mounts" in Equipment.catalog_types(book.items["32768"]), "Raven Lord must be a dungeon mount")
	verify("Class mounts" in Equipment.catalog_types(book.items["wa-mount-13819"]), "Class mount spells must be browseable")
	verify(Equipment.catalog_group(book.items["wa-rope"]) == "Travel Gear", "Rope must be in the travel catalog")
	verify("Splash Potions" in Equipment.catalog_types(book.items["wa-splash-healing"]), "Splash Potions must be filterable")
	actor.bag.clear()
	book.receive(actor.bag, "4238", 1)
	verify(book.equip(0, "bag1"), "Linen Bag must be equippable")
	verify(book.bag_capacity(actor) == 22 and book.container_size(actor, 1) == 6, "Equipped bag should increase capacity by six")
	for index in range(17):
		book.receive(actor.bag, "wa-rope", 1)
	verify(not book.unequip("bag1") and book.bag_capacity(actor) == 22, "Removing an occupied bag must not overflow storage")
	verify(actor.bag.size() == 17 and actor.equip.bag1 == "4238", "Failed removal must preserve gear")
	actor.bag.clear()
	book.receive(actor.bag, "wa-splash-healing", 1)
	await book.create_hero("Ally", "Alliance", book.origins.Alliance[0], role, stats, "9")
	var ally: Dictionary = book.hero()
	book.active = 0
	actor.hp = 3
	ally.hp = 4
	verify((await book.use_consumable(0, [actor, ally])), "Splash potion should affect two targets")
	verify(actor.hp == 7 and ally.hp == 8 and actor.bag.is_empty(), "One splash potion should heal both targets and be consumed once")
	actor.bag.clear()
	var assignments := Chronicle.load_json("res://data/quest_supplies.json")
	verify(not assignments.is_empty(), "Fixed quest rewards must be loaded")
	if not assignments.is_empty():
		var id: String = assignments.keys()[0]
		var fixed: Array = assignments[id][0]
		var quest: Dictionary = book.quests[id]
		verify(quest.rewards.has(fixed), "Fixed supply must appear in the quest's ordinary rewards")
		verify(book.items.has(book.reward_item_key(fixed[0])), "Fixed supply must exist in the item catalog")
		quest.objectives = [["Explore", 1]]
		quest.choices = [[118, 1], [2455, 1]]
		quest.rewards = [[159, 1], fixed]
		quest.money = 73
		quest.cost = 0
		book.journal[id] = {"state": "Ready", "progress": [1]}
		var coins: int = actor.coin
		verify(book.finish(id, 1), "Quest must turn in with its selected and fixed rewards")
		var paid: Array = book.journal[id].reward_items
		verify(actor.coin == coins + 73 and paid == [[159, 1], fixed, [2455, 1]],
			"Turn-in must record exactly its listed items and coin")
		verify(not book.finish(id, 1), "Fixed rewards must be granted once")
	var unchanged := "990099"
	book.quests[unchanged] = {"rewards": [], "choices": [], "objectives": [["Explore", 1]], "money": 0}
	book.journal[unchanged] = {"state": "Ready", "progress": [1]}
	verify(book.finish(unchanged, -1) and book.journal[unchanged].reward_items.is_empty(),
		"Quest without a listed supply cannot get a random payout")
	verify(hub.tabletop.point_limit == 25, "All catalog items must be browseable, including source levels beyond 80")
	hub.inventory_mode = "Library"
	hub.tabletop.catalog_group = "Mounts"
	hub.tabletop.catalog_type = "Dungeon & raid mounts"
	hub.go("Pack")
	await process_frame
	verify(hub.tabletop.matches_item_filters(book.items["32768"], actor), "Dungeon mount filter must include Raven Lord")
	verify(not hub.tabletop.matches_item_filters(book.items["wa-mount-13819"], actor), "Dungeon mount filter must exclude the class Warhorse")
	if failures == 0:
		print("Verified item gates, library facets, mount provenance, bag capacity, splash targets, and fixed quest rewards.")
	quit(1 if failures else 0)

