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
	book.create_hero("Tala", "Alliance", book.origins.Alliance[0], mage,
		{"Strength": 1, "Intellect": 2, "Spirit": 1, "Agility": 0}, "9")
	var actor: Dictionary = book.hero()
	hub.go("Pack")
	await settle()
	verify(hub.find_child("DockWorld", true, false).get_meta("faction") == "Alliance", "Alliance should use the blue banner sheet")
	verify(book.bag_capacity(actor) == 16 and hub.find_children("BagCell*", "", true, false).size() == 16, "The backpack must have sixteen slots")
	verify(hub.find_children("BagTab*", "", true, false).size() == 5, "The bag row must contain five containers")
	var first: String = actor.bag[0].id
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
	hub.go("Spells")
	await settle()
	verify(find_text(hub, "Fireball") and find_text(hub, "Frostbolt") and not find_text(hub, "Polymorph"), "Spellbook did not filter by class and progression")
	book.journal["783"] = {"state": "Completed", "progress": [], "zone": "9"}
	book.accept("7")
	hub.go("World")
	await settle()
	var regions: Node = hub.find_child("UnexploredRegionList", true, false)
	verify(is_instance_valid(regions) and regions.get_child_count() > 0 and not find_text(regions, "Kobold Camp Cleanup") and not find_text(regions, "Northshire Abbey"), "World map must omit quest and discovered-region entries")
	hub.go("Journal")
	await settle()
	verify(find_text(hub, "Kobold Camp Cleanup") and find_text(hub, "Open zone map"), "Quest maps must show accepted quests with map links")
	book.create_hero("Graka", "Horde", book.origins.Horde[0], book.origins.classes[0],
		{"Strength": 2, "Intellect": 0, "Spirit": 0, "Agility": 2}, "363")
	hub.select_hero(book.active)
	await settle()
	verify(hub.find_child("DockWorld", true, false).get_meta("faction") == "Horde", "Horde selection should switch the dock to red")
	hub.select_hero(0)
	await settle()
	verify(hub.find_child("DockWorld", true, false).get_meta("faction") == "Alliance", "Switching back should restore the blue dock")
	hub.go("Settings")
	hub.finish_update_check(HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({"tag_name": "v0.7.0", "assets": [{"name": "Warcraft-Adventures-0.7.0-Windows.exe"}]}).to_utf8_buffer())
	await settle()
	verify(hub.update_link.ends_with("/v0.7.0/Warcraft-Adventures-0.7.0-Windows.exe") and find_text(hub, "Version 0.7.0 is available"), "Settings must offer the matching download for an available update")
	print("Checked faction banners, separate map panels, known spells, live item tooltips, mouse and touch moves, expandable bags, and saved positions.")
	quit(1 if failed else 0)
