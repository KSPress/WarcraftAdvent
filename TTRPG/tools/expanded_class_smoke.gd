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
	var role: Array = book.origins.classes.filter(func(entry): return entry[0] == job)[0]
	(await book.create_hero(job, "Alliance", book.origins.Alliance[0], role,
		{"Strength": 6, "Spirit": 5, "Intellect": 5, "Agility": 5}, "9"))
	var actor := book.hero()
	actor.starter_class_points = 0
	for group: Array in book.class_kits[job].values():
		for ability: Dictionary in group:
			if not book.ability_known(actor, ability.id):
				actor.known_abilities.append(ability.id)
	return actor

func use(book: Chronicle, actor: Dictionary, id: String, targets: Array = [], option: String = "", points: int = 1) -> String:
	for group: String in book.class_kits[actor["class"]]:
		for spell: Dictionary in book.class_kits[actor["class"]][group]:
			if spell.id == id:
				if id not in actor.prepared:
					actor.prepared.append(id)
				if group != "Shared":
					Kit.state(actor).spec = group
				return (await Kit.cast(book, actor, spell, targets, option, points))
	return "Ability missing"

func run() -> void:
	var hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	var book: Chronicle = hub.book
	var mage := (await recruit(book, "Mage"))
	var warrior := (await recruit(book, "Warrior"))
	var druid := (await recruit(book, "Druid"))
	var rogue := (await recruit(book, "Rogue"))
	var enemy := (await recruit(book, "Paladin"))
	enemy.kind = "Opponent"
	enemy.boss_health = 100
	enemy.hp = 100
	for actor: Dictionary in [mage, warrior, druid, rogue]:
		var groups: Dictionary = book.class_kits[actor["class"]]
		expect(groups.size() == 4, "Missing specialization group")
		for abilities: Array in groups.values():
			expect(abilities.size() == (5 if abilities == groups.Shared else 10), "Expected five universal and ten lane abilities")
			for spell: Dictionary in abilities:
				expect(ResourceLoader.exists(hub.spell_art(actor, spell)), "Missing ability icon: " + spell.name)
	expect(Kit.state(mage).pool == 10 and Kit.state(druid).pool == 10 and Kit.state(warrior).pool == 0 and Kit.state(rogue).pool == 0, "Incorrect starting pools")
	use(book, mage, "arcane_intellect", [warrior])
	expect(Kit.d20_bonus(warrior, "Strength") == 0 and Kit.d20_bonus(warrior, "Intellect") == 5
		and Kit.d20_bonus(warrior, "Intellect") == 0, "Arcane Intellect must apply only once to Intellect")
	use(book, mage, "frost_armor", [druid])
	expect(book.armor_pool(druid).flat == 5 and book.armor_pool(druid).flat == 5, "Frost Armor preview must preserve charge")
	hub.tabletop.incoming = 3
	await hub.tabletop.take_hit(druid, "Armor")
	expect(not Kit.active(druid).has("frost_armor"), "Frost Armor must expire on first resolved Armor roll")
	use(book, mage, "ice_barrier")
	var health: int = mage.hp
	expect(Kit.deal(book, mage, 4) == 0 and mage.hp == health and Kit.active(mage).ice_barrier.absorb == 4, "Ice Barrier must retain unspent absorption")
	use(book, mage, "ice_block")
	expect(Kit.deal(book, mage, 50) == 0 and Kit.action_limit(mage) == 0, "Ice Block must prevent damage and actions")
	await Kit.tick(book, 1)
	expect(not Kit.disabled(mage), "Ice Block must clear outside combat")
	use(book, mage, "conjure_refreshment", [rogue, warrior])
	var mana: int = Kit.state(mage).pool
	use(book, mage, "conjure_refreshment", [warrior])
	expect(Kit.state(mage).pool == mana and Kit.active(rogue).has("refreshment"), "Refreshment must be limited to once per rest")
	await Kit.rest(book, mage)
	expect(Kit.state(mage).pool == 10, "Mage Mana should refill after rest")
	var axe := "test-class-axe"
	book.items[axe] = {"name":"Test Axe", "damage":8, "type":17, "stat":"Strength", "stack":1}
	warrior.equip.main = axe
	warrior.bag.clear()
	book.receive(warrior.bag, axe, 1)
	book.active = 1
	warrior.stats.Strength = 10
	Kit.state(warrior).spec = "Fury"
	warrior.prepared.append("titans_grip")
	expect(Kit.change_specialization(book, warrior, "Fury") and book.equip(0, "off"), "Titan’s Grip should allow a two-hander in the off hand")
	expect(warrior.equip.main == axe and warrior.equip.off == axe, "Both two-handed weapons must remain equipped")
	warrior.stats.Strength = 10
	use(book, warrior, "berserker_stance")
	await Kit.weapon_action(book, warrior, book.items[axe], [enemy])
	expect(Kit.state(warrior).pool == 2, "Berserker Stance grants two Rage per successful ordinary weapon hit")
	use(book, warrior, "heroic_strike", [enemy])
	expect(Kit.state(warrior).pool == 0, "A Rage spender must not generate Rage")
	expect(Kit.change_specialization(book, warrior, "Protection") and not warrior.equip.has("off") and warrior.bag.any(func(stack): return stack.id == axe), "Leaving Fury must safely transfer the illegal weapon into the pack")
	use(book, warrior, "protective_stance")
	expect(book.armor_pool(warrior).flat == 10, "Protective Stance must add Strength to Armor")
	use(book, druid, "cat_form")
	expect(Kit.natural_weapon(druid) and Kit.movement(druid) == int(druid.move) + 10, "Cat Form must grant claws and movement")
	use(book, druid, "bear_form")
	expect(Kit.active_form(druid) == "bear_form" and Kit.movement(druid) == int(druid.move) and book.armor_pool(druid).flat == 5,
		"Bear Form must replace Cat Form and add Agility Armor")
	druid.stats.Spirit = 5
	druid.stats.Agility = 5
	expect(Kit.travel_choices(book, druid) == ["Terrestrial", "Aquatic"], "Travel Form tests the higher score, not the combined score")
	druid.stats.Spirit = 10
	expect(Kit.travel_choices(book, druid).has("Flight"), "Flight should unlock at one attribute of 10")
	druid.stats.Spirit = 5
	use(book, druid, "rejuvenation", [rogue])
	use(book, druid, "swiftmend", [rogue])
	expect(not Kit.active(rogue).has("rejuvenation"), "Swiftmend must consume the recurring heal")
	var thresholds := {0:1, 4:1, 5:4, 9:4, 10:6, 14:6, 15:8, 19:8, 20:10}
	for score: int in thresholds:
		rogue.stats.Agility = score
		expect(Kit.scale_die(rogue) == thresholds[score], "Combo Point scaling incorrect at %d" % score)
	Kit.adjust_resource(rogue, 12)
	expect(Kit.state(rogue).pool == 5, "Combo Points must cap at five")
	# Isolate the Combo Point test from random weapon misses and exploding rolls.
	book.rules.throw_faces = func(sides,count):
		var result = []
		for i in range(count): result.append(mini(10,sides-1))
		return result
	use(book, rogue, "eviscerate", [enemy], "", 2)
	expect(Kit.state(rogue).pool == 3, "Spend only the selected Combo Points on hit")
	rogue.stats.Agility = -20
	use(book, rogue, "eviscerate", [enemy], "", 2)
	expect(Kit.state(rogue).pool == 3, "A missed weapon attack should preserve points")
	book.rules.throw_faces = Callable()
	rogue.stats.Agility = 20
	await book.start_encounter("Party", warrior.identity, false)
	expect(Kit.state(rogue).pool == 0 and Kit.action_limit(warrior) == 3, "Combat starts with empty Combo Points and three Warrior AP")
	book.encounter = {}
	book.active = 3
	Kit.adjust_resource(rogue, 4)
	book.save()
	var restored := Chronicle.new()
	restored.load_catalog()
	restored.restore()
	expect(Kit.state(restored.actor_by_id(rogue.identity)).pool == 4, "Combo Points should survive a mid-session save and load")
	hub.select_hero(3)
	hub.go("Spells")
	for frame in range(4):
		await process_frame
	var header = hub.find_child("ClassResource", true, false)
	expect(header != null and header.text.contains("Combo Points 4 / 5"), "The Spellbook should show the Combo Point resource")
	if not failed:
		print("Verified four full class kits, 80 icons, spell charges, forms and travel thresholds, Rage, Titan’s Grip, and selective Combo Points.")
	quit(1 if failed else 0)

