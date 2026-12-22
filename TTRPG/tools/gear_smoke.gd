extends SceneTree

const Equipment := preload("res://scripts/equipment_rules.gd")
var failures := 0
var draws := []
var forced := []

func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures < 10: push_error(message)

func draw(die: int, copies: int) -> Array:
	draws.append([die, copies])
	if forced: return forced.pop_front()
	var faces := []
	for i in range(copies): faces.append(mini(i + 1, die - 1))
	return faces

func run() -> void:
	var hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	var book: Chronicle = hub.book
	var counts := [0, 0, 0, 0]
	var builds := {}
	for item: Dictionary in book.items.values():
		verify(int(item.get("quality", 1)) <= 4, item.name)
		if not item.has("gear_level"): continue
		var level := int(item.gear_level)
		var gates: Dictionary = item.gates
		var band := 0 if level <= 10 else 1 if level < 60 else 2 if level == 60 else 3
		counts[band] += 1
		verify(gates.size() == [0, 1, 1, 2][band], item.name)
		verify(item.points_required <= 25 and book.item_gate({"stats":gates}, item).is_empty(), item.name)
		for stat in gates:
			verify(gates[stat] in range(1, 11), item.name)
		if level >= 60: verify(10 in gates.values(), item.name)
		if Equipment.is_weapon(item):
			var dice := book.item_dice(item)
			verify(dice.x in FourRules.DICE and dice.x * dice.y <= 20, item.name)
			builds[dice] = true
	print("Gear by band (free, 11-59, 60, 61-80) ", counts, " weapon profiles ", builds.keys())
	verify(builds.has(Vector2i(10,2)) and builds.has(Vector2i(20,1)), "Missing endgame dice")
	for kits in book.STARTER_KITS.values():
		for kit in kits:
			for id in kit[1]:
				verify(book.item_gate({"stats":{}},book.items[id]).is_empty(), id)
	for pair in [[0,"Strength"],[1,"Strength"],[4,"Strength"],[5,"Strength"],[6,"Agility"],[7,"Agility"],[8,"Agility"],[15,"Agility"],[2,"Agility"],[10,"Spirit"],[19,"Intellect"]]:
		var blade := {"type":13,"class":2,"subclass":pair[0],"required_level":60}
		Equipment.tune_warcraft(blade)
		verify(blade.gates.has(pair[1]), str(pair))
	for pair in [[1,"Spirit"],[1,"Intellect"],[2,"Agility"],[3,"Strength"],[4,"Strength"]]:
		var chest := {"type":5,"class":4,"subclass":pair[0],"bonus":pair[1],"required_level":60}
		Equipment.tune_warcraft(chest)
		verify(chest.gates.has(pair[1]), str(pair))
	book.rules.throw_faces = draw
	book.rules.play_weapon_critical = Callable()
	var actor := {"stats":{}, "equip":{"off":"shield"}}
	for q in range(8):
		var copies := clampi(q, 1, 4)
		var gear := book.normalize_item({"name":"Test", "quality":q, "category":"Melee", "die":6})
		verify(gear.quality == mini(q, 4), "Imported rarity "+str(q))
		if q >= 4:
			verify(hub.item_tooltip(gear).contains("Epic") and hub.item_tooltip(gear).contains("3 ADV"), "Epic tooltip")
			verify(hub.item_color(gear, true) == Color("#ce96ff"), "Epic color")
		book.items.shield = {"type":14,"armor_die":10,"quality":q,"name":"Shield"}
		var guard = await book.roll_reduction(actor)
		verify(guard.total == copies and draws.back() == [10,copies], "Shield quality "+str(q))
		var swing = await book.weapon_damage(actor, {"type":17,"damage":10,"diceCount":2,"quality":q})
		verify(draws.back() == [10,2*copies] and swing.total == (3*copies - (1 if copies == 1 else 0)), "Weapon quality "+str(q))
	forced = [[1,10,3,7,1,2],[2,3,5]]
	var crit = await book.weapon_damage(actor, {"type":17,"damage":10,"diceCount":2,"quality":3})
	verify(crit.crit and crit.total == 22 and crit.groups == [[10,5],[7]], "Rare exploding pair")
	book.rules.mode_override = 2
	forced = [[1,1]]
	var miss = await book.weapon_damage(actor, {"damage":20,"quality":3})
	verify(miss.fumble and miss.total == 0 and draws.back() == [20,2], "DIS offsets ADV")
	print("Gear audit failures ", failures)
	quit(1 if failures else 0)
