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
	book.create_hero("Test hero", "Alliance", book.origins.Alliance[0], role, stats, "9")
	var actor: Dictionary = book.hero()
	var item := {"name": "Level-six blade", "type": 13, "class": 2, "subclass": 7, "requirements": ["WoW level 6"]}
	Equipment.tune_warcraft(item)
	Equipment.tune_requirements(item)
	verify(item.points_required == 3, "WoW level six must require three total points")
	item.requirements = ["WoW level 7"]
	Equipment.tune_requirements(item)
	verify(item.points_required == 4, "Odd levels must round up")
	verify(book.item_gate(actor, item).contains("4 total"), "Three points must not satisfy a four-point gate")
	actor.stats.Agility = 1
	verify(book.item_gate(actor, item).is_empty(), "Four points should satisfy level seven and its weapon stat")
	actor.stats.Strength = 0
	actor.stats.Agility = 2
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
	book.create_hero("Ally", "Alliance", book.origins.Alliance[0], role, stats, "9")
	var ally: Dictionary = book.hero()
	book.active = 0
	actor.hp = 3
	ally.hp = 4
	verify(book.use_consumable(0, [actor, ally]), "Splash potion should affect two targets")
	verify(actor.hp == 7 and ally.hp == 8 and actor.bag.is_empty(), "One splash potion should heal both targets and be consumed once")
	actor.bag.clear()
	var eligible: String = ""
	for id in book.quests:
		if not book.bonus_quest_supply(id, actor).is_empty():
			eligible = id
			break
	verify(not eligible.is_empty(), "Quest bonus must be available")
	if not eligible.is_empty():
		var payout := book.bonus_quest_supply(eligible, actor)
		verify(book.items.has(payout) and payout == book.bonus_quest_supply(eligible, actor), "Quest bonus must be stable and resolve to a catalog item")
		var quest: Dictionary = book.quests[eligible]
		quest.objectives = [["Explore", 1]]
		quest.choices = [[118, 1], [2455, 1]]
		quest.rewards = [[159, 1]]
		quest.money = 73
		quest.cost = 0
		book.journal[eligible] = {"state": "Ready", "progress": [1]}
		var coins: int = actor.coin
		verify(book.finish(eligible, 1), "Quest must turn in with its original rewards and bonus")
		verify(actor.coin == coins + 73 and book.journal[eligible].reward_items.size() == 3 
			and book.journal[eligible].bonus_supply == payout, "Turn-in must record its selected item, coin, guaranteed item, and bonus")
		verify(not book.finish(eligible, 1), "The random reward must not be granted twice")
	verify(hub.tabletop.point_limit == 50, "All catalog items must be browseable, including source levels beyond 80")
	hub.inventory_mode = "Library"
	hub.tabletop.catalog_group = "Mounts"
	hub.tabletop.catalog_type = "Dungeon & raid mounts"
	hub.go("Pack")
	await process_frame
	verify(hub.tabletop.matches_item_filters(book.items["32768"], actor), "Dungeon mount filter must include Raven Lord")
	verify(not hub.tabletop.matches_item_filters(book.items["wa-mount-13819"], actor), "Dungeon mount filter must exclude the class Warhorse")
	if failures == 0:
		print("Verified item gates, library facets, mount provenance, bag capacity, splash targets, and stable quest bonuses.")
	quit(1 if failures else 0)

