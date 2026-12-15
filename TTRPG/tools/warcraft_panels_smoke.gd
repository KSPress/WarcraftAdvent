extends SceneTree

var hub
var failed := false

func _initialize() -> void:
	run.call_deferred()

func verify(value: bool, message: String) -> void:
	if not value:
		failed = true
		push_error(message)

func settle() -> void:
	for _frame in range(5):
		await process_frame

func center(name: String) -> Vector2:
	var button: Control = hub.find_child(name, true, false)
	return button.get_global_rect().get_center()

func pointer(at: Vector2, down: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = button
	event.pressed = down
	root.push_input(event)

func motion(from: Vector2, to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = to
	event.global_position = to
	event.relative = to - from
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event)

func touch(at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.index = 0
	event.pressed = down
	root.push_input(event)

func touch_motion(from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = to
	event.index = 0
	event.relative = to - from
	root.push_input(event)

func find_text(node: Node, value: String) -> bool:
	if (node is Label or node is Button) and node.text.contains(value):
		return true
	for child in node.get_children():
		if find_text(child, value):
			return true
	return false

func run() -> void:
	root.size = Vector2i(1260, 820)
	hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	var book: RefCounted = hub.book
	if not book.party.is_empty():
		push_error("Use a fresh profile.")
		quit(1)
		return
	var mage: Array = []
	for job: Array in book.origins.classes:
		if job[0] == "Mage":
			mage = job
	(await book.create_hero("Tala", "Alliance", book.origins.Alliance[0], mage,
		{"Strength": 1, "Intellect": 2, "Spirit": 1, "Agility": 0}, "9"))
	var actor: Dictionary = book.hero()
	hub.go("Pack")
	await settle()
	verify(hub.find_child("DockJournal", true, false).get_meta("faction") == "Alliance", "Alliance should use the blue banner sheet")
	verify(book.bag_capacity(actor) == 16 and hub.find_children("BagCell*", "", true, false).size() == 16, "The backpack must have sixteen slots")
	verify(hub.find_children("BagTab*", "", true, false).size() == 5, "The bag row must contain five containers")
	var first: String = actor.bag[0].id
	hub.scroll.scroll_vertical = int(center("BagCell0").y - 260)
	await settle()
	hub.select_stack(0)
	await settle()
	var caption: Label = hub.find_children("*","Label",true,false).filter(func(node): return node.text == book.items[first].name)[0]
	verify(absf(caption.global_position.y - center("BagTab0").y) < 100, "Wide item details must line up with the backpack")
	var at := center("BagCell0")
	var end := center("BagCell7")
	pointer(at, true, MOUSE_BUTTON_RIGHT)
	pointer(at, false, MOUSE_BUTTON_RIGHT)
	await settle()
	var menu := hub.get_node_or_null("BagActions") as PopupMenu
	verify(is_instance_valid(menu) and menu.visible and menu.get_item_text(0) == "Inspect", "Right-click must offer inventory actions")
	if is_instance_valid(menu):
		menu.hide()
	await settle()
	var tap_at := center("BagCell0")
	touch(tap_at, true)
	touch(tap_at, false)
	await settle()
	tap_at = center("BagCell0")
	touch(tap_at, true)
	touch(tap_at, false)
	await settle()
	menu = hub.get_node_or_null("BagActions") as PopupMenu
	verify(is_instance_valid(menu) and menu.visible, "Double tap must offer inventory actions")
	if is_instance_valid(menu):
		menu.hide()
	await settle()
	verify(hub.find_child("PackWallet", true, false).get_child_count() == 3, "The wallet must display three denominations")
	verify(not hub.tabletop.is_warcraft_library_item("seed-233", {"name": "Old equipment"}), "FourRunner gear must be omitted")
	verify(not hub.tabletop.is_warcraft_library_item("123", {"name": "QA: TEST-item"}), "The Library must omit the word test regardless of case")
	verify(hub.tabletop.is_warcraft_library_item("123", {"name": "Contest Prize"}), "The Library must keep words that merely contain test")
	motion(at, at)
	await create_timer(0.25).timeout
	verify(is_instance_valid(hub.bag_input.tooltip), "Hover should open expanded item details")
	pointer(at, true)
	motion(at, end)
	pointer(end, false)
	await settle()
	var moved: int = book.stack_at(actor, 7)
	verify(moved >= 0 and actor.bag[moved].id == first, "Mouse drag must move the stack to a specific slot")
	var to := center("BagCell6")
	touch(end, true)
	await create_timer(0.41).timeout
	verify(is_instance_valid(hub.bag_input.tooltip), "Touch hold should open expanded item details")
	touch_motion(end, to)
	touch(to, false)
	await settle()
	moved = book.stack_at(actor, 6)
	verify(moved >= 0 and actor.bag[moved].id == first, "Touch hold and drag must move the stack")
	book.receive(actor.bag, "4496", 1)
	book.save()
	var purse: int = actor.bag.size() - 1
	hub.drop_on_bag_tab(purse, 1)
	await settle()
	verify(actor.equip.get("bag1") == "4496" and book.bag_capacity(actor) == 22 and hub.backpack_index == 1, "Equipped bags should add their own slots")
	verify(hub.find_children("BagCell*", "", true, false).size() == 6, "The pouch panel should show six cells")
	var source: int = book.stack_at(actor, 6)
	hub.drop_bag_stack(source, 256 + 2)
	await settle()
	var snapshot: Dictionary = book.snapshot().duplicate(true)
	book.apply_snapshot(snapshot)
	actor = book.hero()
	verify(book.stack_at(actor, 258) >= 0, "Cross-bag positions must survive restore")
	var equipment = book.Equipment
	var mail: Dictionary = book.items["14727"]
	var ring: Dictionary = book.items["19990"]
	verify(equipment.slots_for(mail) == equipment.FLEX_SLOTS and equipment.slots_for(ring) == equipment.FLEX_SLOTS, "Armor and accessories must share five slots")
	verify(not equipment.restriction(actor, mail).is_empty(), "A mage must not wear mail")
	verify(not equipment.restriction({"class": "Bard"}, mail).is_empty() and equipment.restriction({"class": "Bard"}, book.items["5199"]).is_empty(), "Bards must be limited to Leather")
	verify(not equipment.restriction({"class": "Psion"}, book.items["5199"]).is_empty(), "Psions must be Cloth only")
	verify(equipment.restriction({"class": "Warrior"}, mail).is_empty() and equipment.reduction(mail).y == 4, "Warriors can use mail with a tabletop armor die")
	book.receive(actor.bag, "19990", 1)
	var trinket: int = actor.bag.find_custom(func(stack: Dictionary) -> bool: return stack.id == "19990")
	verify(book.equip(trinket, "gear5"), "A mage must be able to use a trinket in the fifth gear slot")
	book.receive(actor.bag, "3012", 2)
	var scroll_index: int = actor.bag.find_custom(func(stack: Dictionary) -> bool: return stack.id == "3012")
	var agility: int = book.effective_stat(actor, "Agility")
	verify((await book.use_consumable(scroll_index)) and book.effective_stat(actor, "Agility") == agility, "Scrolls must leave the underlying stat unchanged")
	verify(not (await book.use_consumable(scroll_index)) and int(actor.bag[scroll_index].qty) == 1, "A duplicate buff must not consume an item")
	verify(book.ClassKit.d20_bonus(actor, "Stealth") == 1 and book.ClassKit.d20_bonus(actor, "Agility") == 0, "The matching d20 check must spend the scroll bonus")
	var maximum: int = book.max_health(actor)
	actor.hp = maximum - 5
	book.receive(actor.bag, "117", 1)
	var food: int = actor.bag.find_custom(func(stack: Dictionary) -> bool: return stack.id == "117")
	verify((await book.use_consumable(food)) and int(actor.hp) > maximum - 5 and int(actor.hp) <= maximum, "Food must restore bounded health")
	verify(equipment.supply(book.items["4358"]).kind == "explosive", "Engineering explosives must have a defined effect")
	var advanced: Dictionary = actor.duplicate(true)
	advanced.stats = {"Strength": 8, "Intellect": 5, "Spirit": 4, "Agility": 3}
	verify(book.max_health(advanced) >= 30 and book.max_health(advanced) <= 50, "Fully trained player health must stay in the tabletop range")
	advanced.kind = "Opponent"
	advanced.boss_health = 130
	verify(book.max_health(advanced) == 100, "Boss health must cap at 100")
	hub.go("Pack")
	hub.set_inventory_mode("Backpack")
	await settle()
	verify(hub.find_children("Equipmentgear*", "Button", true, false).size() == 5, "Equipment must present exactly five flexible gear slots")
	hub.go("Spells")
	await settle()
	verify(find_text(hub, "Fireball") and find_text(hub, "Frostbolt") and not find_text(hub, "Polymorph"), "Spellbook did not filter by class and progression")
	book.journal["783"] = {"state": "Completed", "progress": [], "zone": "9"}
	book.accept("7")
	hub.go("World")
	await settle()
	var world = hub.find_child("InteractiveMap", true, false)
	verify(world != null and world.destinations.size() == 6 and not find_text(hub, "Kobold Camp Cleanup"), "The world map should have six continent targets without a quest list")
	var eastern: Dictionary = world.destinations.filter(func(target: Dictionary) -> bool: return target.id == "0")[0]
	var at_continent: Vector2 = world.global_position + world.map_rect().position + world.map_rect().size * eastern.uv
	pointer(at_continent, true)
	pointer(at_continent, false)
	await settle()
	world = hub.find_child("InteractiveMap", true, false)
	var elwynn: Dictionary = world.destinations.filter(func(target: Dictionary) -> bool: return target.id == "12")[0]
	var at_region: Vector2 = world.global_position + world.map_rect().position + world.map_rect().size * elwynn.uv
	touch(at_region, true)
	touch(at_region, false)
	await settle()
	verify(hub.world_zone == "12" and find_text(hub, "Mark region"), "Selecting Elwynn should open its local map")
	hub.mark_world_zone()
	verify(book.marked_regions.has("12") and book.location == "9", "Marking Elwynn should open access without moving the party")
	book.journal["11613"] = {"state": "Active", "progress": [], "zone": "3537"}
	hub.go("Log")
	await settle()
	verify(find_text(hub, "Kobold Camp Cleanup") and find_text(hub, "Elwynn Forest") and find_text(hub, "Northshire Abbey"), "Quest maps must keep quests from older locations beside newly marked regions")
	var prior: Dictionary = book.snapshot().duplicate(true)
	book.apply_snapshot(prior)
	verify(book.marked_regions.has("12") and book.quest_state("7") == "Active", "Marked regions and quests must survive reloading")
	verify(not book.quests.has("172") and not book.quests.has("7905") and book.quests.has("7"), "Holiday quests must be removed and the Northshire quest must remain")
	verify(book.abandon_quest("7") and book.quest_state("7").is_empty() and book.quest_state("11613") == "Active", "Abandon should remove only the selected quest")
	(await book.create_hero("Graka", "Horde", book.origins.Horde[0], book.origins.classes[0],
		{"Strength": 2, "Intellect": 0, "Spirit": 0, "Agility": 2}, "363"))
	hub.select_hero(book.active)
	await settle()
	verify(hub.find_child("DockJournal", true, false).get_meta("faction") == "Horde", "Horde selection should switch the dock to red")
	hub.select_hero(0)
	await settle()
	verify(hub.find_child("DockJournal", true, false).get_meta("faction") == "Alliance", "Switching back should restore the blue dock")
	hub.go("Settings")
	hub.finish_update_check(HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({"tag_name": "v99.0.0", "assets": [{"name": "Warcraft-Adventures-99.0.0-Windows.exe"}]}).to_utf8_buffer())
	await settle()
	verify(hub.update_link.ends_with("/v99.0.0/Warcraft-Adventures-99.0.0-Windows.exe") and find_text(hub, "Version 99.0.0 is available"), "Settings must offer the matching download for an available update")
	print("Checked faction banners, separate map panels, known spells, live item tooltips, mouse and touch moves, expandable bags, and saved positions.")
	quit(1 if failed else 0)
