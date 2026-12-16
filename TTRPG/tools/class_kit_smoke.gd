extends SceneTree

const Kit = preload("res://scripts/class_kit.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, note: String) -> void:
	if not ok:
		failed = true
		push_error(note)

func recruit(book: Chronicle, job: String) -> Dictionary:
	var roles: Array = book.origins.classes
	var role: Array = roles.filter(func(entry): return entry[0] == job)[0]
	(await book.create_hero(job, "Alliance", book.origins.Alliance[0], role,
		{"Strength": 6, "Spirit": 5, "Intellect": 1, "Agility": 5}, "9"))
	var actor := book.hero()
	actor.starter_class_points = 0
	for group: Array in book.class_kits[job].values():
		for ability: Dictionary in group:
			if not book.ability_known(actor, ability.id):
				actor.known_abilities.append(ability.id)
	return actor

func spell(book: Chronicle, actor: Dictionary, id: String) -> Dictionary:
	for group: Array in book.class_kits[actor["class"]].values():
		for entry: Dictionary in group:
			if entry.id == id:
				if id not in actor.prepared:
					actor.prepared.append(id)
				return entry
	return {}

func run() -> void:
	var hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	var book: Chronicle = hub.book
	var paladin := (await recruit(book, "Paladin"))
	var primalist := (await recruit(book, "Primalist"))
	var bard := (await recruit(book, "Bard"))
	var enemy := (await recruit(book, "Warrior"))
	enemy.kind = "Opponent"
	Kit.change_specialization(book, primalist, "Elemental")
	await Kit.cast(book, primalist, spell(book, primalist, "earth_shield"), [paladin])
	expect(Kit.state(primalist).pool == 9, "Earth Shield uses 1 Mana.")
	expect(book.armor_pool(paladin).flat == 5, "The recipient must get the caster’s Spirit.")
	expect(Kit.active(paladin).earth_shield.charges == 3, "Armor preview spends no shield charges.")
	hub.tabletop.incoming = 5
	var start_hp := int(paladin.hp)
	for index in range(3):
		await hub.tabletop.take_hit(paladin, "Armor")
		expect(int(paladin.hp) == start_hp, "Earth Shield must absorb each of the three resolved defenses.")
	expect(not Kit.active(paladin).has("earth_shield") and book.armor_pool(paladin).flat == 0, "Earth Shield must expire exactly after its third defense.")
	Kit.change_specialization(book, paladin, "Guardian")
	await Kit.cast(book, paladin, spell(book, paladin, "justice"), [])
	await Kit.cast(book, paladin, spell(book, paladin, "sanctuary"), [paladin])
	expect(book.armor_pool(paladin).formula == "d4 + 5", "Seal and blessing must both contribute to the armor pool.")
	await hub.tabletop.take_hit(paladin, "Armor")
	expect(book.armor_pool(paladin).formula == "d4", "A spent Blessing must leave the Seal intact.")
	await Kit.cast(book, paladin, spell(book, paladin, "might"), [bard])
	expect(Kit.d20_bonus(bard, "Spirit") == 0 and Kit.d20_bonus(bard, "Strength") == 5 and Kit.d20_bonus(bard, "Strength") == 0,
		"Blessing of Might must be consumed only by the next Strength roll.")
	await Kit.cast(book, primalist, spell(book, primalist, "fire_elemental"), [])
	expect(Kit.state(primalist).elemental.hp == 15 and Kit.action_limit(primalist) == 4, "An elemental must have its micro stats and share 4 AP.")
	book.encounter = {"entries":[{"id":primalist.identity}],"turn":0,"spent":0,"pet_spent":0}
	Kit.spend_ap(book, 3)
	expect(not Kit.ap_error(book, primalist, 1).is_empty() and Kit.ap_error(book, primalist, 1, true).is_empty(),
		"The owner may spend 3 AP and leave the fourth for the elemental.")
	await Kit.companion_action(book, primalist, 0, [enemy])
	expect(book.encounter.spent == 4 and book.encounter.pet_spent == 1, "Elemental actions must spend shared AP without Mana.")
	book.encounter = {}
	await Kit.cast(book, primalist, spell(book, primalist, "earthbind"), [enemy])
	expect(not Kit.pet_active(primalist) and Kit.movement(enemy) == int(enemy.move) - 10, "A stationary totem must replace the elemental and slow selected enemies.")
	await Kit.tick(book, 3)
	expect(Kit.movement(enemy) == int(enemy.move), "Timed slows must expire.")
	for count in range(7):
		await Kit.cast(book, bard, spell(book, bard, "ballad"), [])
	expect(Kit.state(bard).pool == 5 and Kit.scale_die(bard) == 4, "Bard Inspire caps at five dice and scales to d4.")
	await Kit.cast(book, bard, spell(book, bard, "travel"), [paladin], "", 3)
	expect(Kit.movement(paladin) == int(paladin.move) + 15 and Kit.state(bard).pool == 2, "Song of Travel must spend the chosen number of Inspire dice.")
	book.save()
	var reopened := Chronicle.new()
	reopened.load_catalog()
	reopened.restore()
	expect(Kit.state(reopened.actor_by_id(bard.identity)).pool == 2 and Kit.movement(reopened.actor_by_id(paladin.identity)) == int(paladin.move) + 15,
		"Class resources and timed effects must survive reload.")
	hub.select_hero(1)
	await Kit.cast(book, primalist, spell(book, primalist, "fire_elemental"), [])
	hub.go("Spells")
	for frame in range(4):
		await process_frame
	expect(hub.find_child("ClassResource", true, false) != null and hub.find_child("ElementalCompanion", true, false) != null,
		"Mana and the elemental microstat block must appear above the spells.")
	for groups: Dictionary in book.class_kits.values():
		for group: Array in groups.values():
			for ability: Dictionary in group:
				expect(ResourceLoader.exists(hub.spell_art(paladin, ability)), ability.name + " needs its supplied icon.")
	if not failed:
		print("Verified class resources, three Earth Shield defenses, expiring blessings, AP, summons, timings, movement, saves, and all ability icons.")
	quit(1 if failed else 0)
