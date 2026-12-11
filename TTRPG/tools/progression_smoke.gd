extends SceneTree

const Kit := preload("res://scripts/class_kit.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var hub := (load("res://hub.tscn") as PackedScene).instantiate()
	root.add_child(hub)
	var book: Chronicle = hub.book
	var job: Array = book.origins.classes.filter(func(entry: Array) -> bool: return entry[0] == "Primalist")[0]
	var stats := {"Strength": 1, "Spirit": 2, "Intellect": 1, "Agility": 0}
	await book.create_hero("Runa", "Alliance", book.origins.Alliance[0], job, stats, "9", [], "", "female", [], {"kit": 0})
	var actor := book.hero()
	verify(actor.known_abilities == ["lightning_bolt", "healing_wave"], "Only two Primalist spells belong in the starting book")
	verify(not Kit.change_specialization(book, actor, "Elemental"), "Starting stats must not unlock specialization")
	actor.stats[actor.primary] += 4
	verify(not Kit.change_specialization(book, actor, "Elemental"), "Four earned points must leave specialization locked")
	actor.stats[actor.secondary] += 1
	verify(Kit.change_specialization(book, actor, "Elemental"), "Five earned points across the class stats must unlock specialization")
	var shields: int = pack_index(actor, "2362")
	verify(shields >= 0 and not book.equip(shields, "gear1") and book.equip(shields, "off"), "A starter shield must fit only the off hand")
	verify(book.armor_pool(actor).formula == "d6", "An off-hand shield must provide its normal armor reduction")
	actor.equip = {"gear2": "2362"}
	book.migrate_loadout(actor)
	verify(actor.equip.get("off") == "2362" and not actor.equip.has("gear2"), "Legacy flexible shields must migrate without duplicating")
	var npc: Dictionary = book.zone_data("9").npcs.filter(func(entry: Dictionary) -> bool: return book.trainer_for(actor, entry))[0]
	var price := book.ability_cost(actor, "earthbind")
	verify(price > 0, "Use the local trainer’s spell price")
	actor.coin = price - 1
	verify(not book.learn_ability("earthbind", npc, "9"), "Unaffordable training must fail")
	actor.coin = price + 70
	verify(not book.learn_ability("earthbind", npc, "12") and book.learn_ability("earthbind", npc, "9"), "Only the current region’s trainer may teach")
	verify(actor.coin == 70 and not book.learn_ability("earthbind", npc, "9") and actor.coin == 70, "Training must be paid once")
	var stone: Dictionary = book.class_kits.Primalist.Elemental[1]
	verify((await Kit.cast(book, actor, stone, [actor])).contains("trainer"), "Unlearned abilities must be unusable")

	await book.create_hero("Target", "Alliance", book.origins.Alliance[0], job, stats, "9")
	var enemy := book.hero()
	enemy.kind = "Opponent"
	book.active = 0
	actor.hp = 2
	Kit.state(actor).pool = 1
	book.encounter = {"entries": [{"id": actor.identity}, {"id": enemy.identity}], "turn": 0, "round": 1, "spent": 1}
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
	var normal := Kit.movement(enemy)
	verify(await book.use_consumable(pack_index(actor, "wa-scroll-frost"), [enemy]), "Frost Snare must be usable without a damage roll")
	verify(Kit.movement(enemy) == normal, "Frost Snare waits for the enemy’s next turn")
	await book.next_turn()
	verify(Kit.movement(enemy) == normal / 2, "Frost Snare halves that turn’s movement")
	await book.next_turn()
	verify(Kit.movement(enemy) == normal, "Frost Snare clears when that turn ends")
	book.encounter = {}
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
