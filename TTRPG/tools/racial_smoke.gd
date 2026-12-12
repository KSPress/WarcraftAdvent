extends SceneTree

const Racial := preload("res://scripts/racial_abilities.gd")
const Kit := preload("res://scripts/class_kit.gd")
var faults := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var hub := (load("res://hub.tscn") as PackedScene).instantiate()
	root.add_child(hub)
	var book: Chronicle = hub.book
	var supplied := ["forsaken_will", "mana_thirst", "war_stomp", "wintermoore_grit", "calm_wolf", "giants_blood", "green_swindle", "skinwalker"]
	var count := 0
	for roster: String in ["Alliance", "Horde"]:
		for race: Array in book.origins[roster]:
			for ability: Array in Racial.entries(book, race[0]):
				expect(ResourceLoader.exists(hub.icon_path(ability[2])), "Missing icon for " + str(ability[1]))
				if ability[0] in supplied:
					expect(ability[2] == "wa_racial_" + str(ability[0]), "Incorrect supplied icon for " + str(ability[1]))
				count += 1
	expect(count == 18, "Expected all 18 racial abilities")
	expect(str(hub.creation_race_preview(book.origins.Alliance[0])[4]).is_empty(), "The preview must use the new racial cards without legacy traits")
	book.rules.throw_faces = func(_die: int, dice: int) -> Array:
		var pool := []
		pool.resize(dice)
		pool.fill(12)
		return pool
	var human := await recruit(book, "Human")
	var dwarf := await recruit(book, "Dwarf")
	var orc := await recruit(book, "Orc")
	var worgen := await recruit(book, "Worgen")
	var tauren := await recruit(book, "Tauren")
	var gnome := await recruit(book, "Gnome")
	var forgotten := await recruit(book, "Forgotten")
	var elf := await recruit(book, "High Elf", "Mage")
	var forsaken := await recruit(book, "Forsaken")
	var corpse := await recruit(book, "Human")
	corpse.hp = 0
	corpse.kind = "Opponent"
	var enemy := await recruit(book, "Human", "Mage")
	enemy.kind = "Opponent"
	Racial.remember_check(human, "Strength", 1, 0, {"crit": false, "total": 2})
	expect((await activate(book, human, "endurance")).contains("= 13"), "Endurance must reroll with the original modifier")
	Racial.reset(book, human, "rest")
	expect(Racial.state(human).used.has("endurance"), "Short rest must not restore Endurance")
	Racial.reset(book, human, "long")
	expect(not Racial.state(human).used.has("endurance"), "Long rest must restore Endurance")
	await activate(book, dwarf, "stone_form")
	await activate(book, orc, "blood_fury")
	expect(Kit.deal(book, dwarf, 5, orc, true) == 5, "Stone Form and Blood Fury must offset each other")
	await Kit.tick(book, 5)
	expect(Kit.deal(book, dwarf, 5, orc, true) == 1, "Blood Fury expires before Stone Form")
	await Kit.tick(book, 5)
	expect(not Kit.active(dwarf).has("racial_stone"), "Stone Form expires after 10 rounds")
	await activate(book, worgen, "calm_wolf")
	expect(Racial.appearance(worgen).get("race") == "Human", "Calm the Wolf must apply the human visage")
	await book.start_encounter("Party", tauren.identity, false)
	expect(Racial.appearance(worgen).is_empty(), "Combat must restore the Worgen form")
	expect((await activate(book, tauren, "war_stomp", "", [enemy])).contains("20 ft") and book.encounter.spent == 1,
		"War Stomp must spend one AP and scale its radius")
	Kit.begin_turn(book, enemy)
	expect(book.encounter.class_ap_loss == 1, "War Stomp must cost the enemy one AP on its next turn")
	book.encounter = {"entries": [{"id": gnome.identity}], "turn": 0, "round": 1, "spent": 0}
	await activate(book, gnome, "escape_artist", "Dodge Window")
	expect(Racial.dodge_window(gnome, 2, 10) == Vector2i(6, 14), "Escape Artist must widen the Dodge Window")
	book.encounter = {}
	var skin := await activate(book, forgotten, "skinwalker", "", [corpse])
	expect(skin.contains("12 hours") and Racial.appearance(forgotten).get("race") == "Human" and corpse.corpse_used,
		"Skinwalker must transfer appearance and use the corpse once")
	expect((await activate(book, forsaken, "forsaken_will", "", [corpse])).contains("corpse"), "A used corpse must be unavailable")
	await activate(book, elf, "arcane_affinity")
	var fireball: Dictionary = book.class_kits.Mage.Shared[0]
	var result := await Kit.cast(book, elf, fireball, [enemy])
	expect(result.contains("Arcane Affinity +4") and not Kit.active(elf).has("racial_arcane") and book.racial_spell.is_empty(),
		"Arcane Affinity must apply to one successful cast")
	book.save()
	var copy := Chronicle.new()
	copy.load_catalog()
	copy.restore()
	expect(Racial.appearance(copy.actor_by_id(forgotten.identity)).get("race") == "Human", "The new visage must survive saving and loading")
	if faults == 0:
		print("Verified 18 racial icons, uses, timed effects, combat, appearance, and save migration.")
	quit(1 if faults else 0)

func recruit(book: Chronicle, race: String, job: String = "Warrior") -> Dictionary:
	for faction in ["Alliance", "Horde"]:
		for origin: Array in book.origins[faction]:
			if origin[0] == race:
				var role: Array = book.origins.classes.filter(func(entry: Array) -> bool: return entry[0] == job)[0]
				await book.create_hero(race, faction, origin, role, {"Strength": 4, "Agility": 2, "Intellect": 3, "Spirit": 1}, "9")
				return book.hero()
	return {}

func activate(book: Chronicle, actor: Dictionary, id: String, choice: String = "", targets: Array = []) -> String:
	for ability: Array in Racial.entries(book, actor.race):
		if ability[0] == id:
			return await Racial.use_ability(book, actor, ability, choice, targets)
	return ""

func expect(check: bool, message: String) -> void:
	if not check:
		faults += 1
		push_error(message)

