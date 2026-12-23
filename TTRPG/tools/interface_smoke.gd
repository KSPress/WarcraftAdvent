extends SceneTree

var hub: Control
var failed := false

func _initialize() -> void:
	run.call_deferred()

func expect(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)

func settle() -> void:
	for index in range(4):
		await process_frame

func mouse_button(at: Vector2, kind: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = kind
	event.pressed = down
	root.push_input(event)

func mouse_drag(from: Vector2, to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = to
	event.global_position = to
	event.relative = to - from
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event)

func touch(at: Vector2, finger: int, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.index = finger
	event.pressed = down
	root.push_input(event)

func touch_drag(from: Vector2, to: Vector2, finger: int) -> void:
	var event := InputEventScreenDrag.new()
	event.position = to
	event.index = finger
	event.relative = to - from
	root.push_input(event)

func find_label(where: Node, value: String) -> bool:
	if where is TextureRect and where.texture != null and where.accessibility_name == value:
		return true
	if (where is Label or where is Button) and where.text.contains(value):
		return true
	for child in where.get_children():
		if find_label(child, value):
			return true
	return false

func run() -> void:
	root.size = Vector2i(1260, 820)
	hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	if not hub.book.party.is_empty():
		push_error("Run the interface test against a fresh user directory")
		quit(1)
		return
	await settle()
	hub.begin_creation()
	hub.choose_faction("Alliance")
	await settle()
	var reference := hub.find_child("RaceReferenceArt", true, false) as TextureRect
	expect(reference != null and reference.texture.resource_path.ends_with("/1-1.png"), "Human must begin with the first Stormwind example")
	var backdrop := hub.find_child("RaceBackdrop", true, false) as TextureRect
	expect(backdrop != null and backdrop.texture.resource_path.ends_with("/human.webp") and backdrop.material is ShaderMaterial, "Human art needs a softly blurred Human backdrop")
	var female_selector := hub.find_child("PortraitFemale", true, false) as Button
	expect(female_selector != null, "The Female portrait control must be present at the top")
	female_selector.pressed.emit()
	await settle()
	expect(hub.draft_gender == "female" and hub.portrait_path("human", hub.draft_gender).ends_with("/femalehuman.webp"), "The top selector must switch the draft portrait")
	reference = hub.find_child("RaceReferenceArt", true, false) as TextureRect
	var next := hub.find_child("NextRaceReference", true, false) as Button
	if next != null:
		var at := next.get_global_rect().get_center()
		mouse_button(at, MOUSE_BUTTON_LEFT, true)
		mouse_button(at, MOUSE_BUTTON_LEFT, false)
	expect(reference.texture.resource_path.ends_with("/1-2.png"), "Next arrow must show the second Stormwind figure")
	if reference != null:
		var at := reference.get_global_rect().get_center()
		touch(at, 0, true)
		touch_drag(at, at - Vector2(80, 0), 0)
		touch(at - Vector2(80, 0), 0, false)
	expect(reference.texture.resource_path.ends_with("/1-3.png"), "A left swipe must show the third Stormwind figure")
	root.size = Vector2i(412, 844)
	await settle()
	reference = hub.find_child("RaceReferenceArt", true, false) as TextureRect
	expect(reference.texture.resource_path.ends_with("/1-3.png"), "The carousel page must survive orientation changes")
	var choices := hub.find_child("OriginChoices", true, false)
	for index in range(8):
		expect(choices.get_child(index).accessibility_name == "Preview " + ["Human", "Kul Tiran", "Worgen", "High Elf", "Night Elf", "Dwarf", "Gnome", "Taunka"][index], "Alliance roster order must match the approved list")
	choices.get_child(1).pressed.emit()
	await settle()
	reference = hub.find_child("RaceReferenceArt", true, false) as TextureRect
	expect(reference.texture.resource_path.ends_with("/2-1.png") and find_label(hub, "+1 Strength"), "Kul Tiran must show its reference figures and Strength bonus")
	hub.find_child("OriginChoices", true, false).get_child(2).pressed.emit()
	await settle()
	reference = hub.find_child("RaceReferenceArt", true, false) as TextureRect
	expect(reference.texture.resource_path.ends_with("/3-1.png") and find_label(hub, "+1 Agility") and find_label(hub, "Darkflight") and find_label(hub, "Calm the Wolf"), "Worgen must show Gilneas figures and its Agility bonus and active racials")
	hub.choose_faction("Horde")
	await settle()
	expect(find_label(hub, "Blood Elf") and find_label(hub, "Goblin"), "Blood Elf and Goblin must both be available")
	expect(hub.find_child("OriginChoices", true, false).get_child_count() == 8, "Horde must show eight primary choices")
	choices = hub.find_child("OriginChoices", true, false)
	for index in range(8):
		expect(choices.get_child(index).accessibility_name == "Preview " + ["Orc", "Troll", "Tauren", "Forsaken", "Forgotten", "Blood Elf", "Goblin", "Vrykul"][index], "Horde roster order must match the approved list")
	for key in ["kultiran", "worgen", "darkirondwarf", "highelf", "zandalaritroll", "forgotten", "goblin"]:
		var male: String = hub.portrait_path(key)
		var female: String = hub.portrait_path(key, "female")
		expect(male != female and male.begins_with("res://assets/races/") and female.begins_with("res://assets/races/") and ResourceLoader.exists(male) and ResourceLoader.exists(female), "Both supplied icons must resolve for " + key)
	for faction in ["Alliance", "Horde"]:
		for race: Array in hub.book.origins[faction]:
			var art: TextureRect = hub.add_race_backdrop(hub, race[0], "TestBackdrop")
			expect(art != null and art.texture != null, "Every playable race needs a backdrop")
			if art:
				var filtered: Texture2D = art.material.get_shader_parameter("filtered_scene")
				expect(filtered != null and maxi(filtered.get_width(),filtered.get_height())==64, "Consistent 50% blur for "+race[0])
				art.free()
	hub.preview_origin(1)
	await settle()
	expect(find_label(hub, "Darkspear"), "Trolls must open their own first image")
	root.size = Vector2i(1260, 820)
	hub.choose_faction("Alliance")
	await settle()
	expect(hub.find_child("OriginChoices", true, false).get_child_count() == 8, "Alliance must show eight primary choices")
	hub.preview_origin(5)
	await settle()
	expect(hub.draft_race.is_empty() and find_label(hub, "+1 Strength"), "The Dwarf preview should update before confirmation")
	var photo := Image.create_empty(1200, 600, false, Image.FORMAT_RGBA8)
	photo.fill(Color.BROWN)
	var encoded: String = hub.CharacterReference.encode(photo.save_png_to_buffer())
	expect(not encoded.is_empty() and hub.reference_picker.preview(encoded).get_size() == Vector2(768, 384),
		"Character references should use a resized, aspect-preserving offline copy")
	expect(hub.CharacterReference.encode("bad file".to_utf8_buffer()).is_empty(), "Invalid image data must be rejected")
	hub.draft_references.append(encoded)
	hub.choose_race(hub.book.origins.Alliance[5])
	hub.choose_class(hub.book.origins.classes[0])
	hub.scores = {"Strength": 2, "Intellect": 1, "Spirit": 0, "Agility": 1}
	hub.creation_step(4)
	await settle()
	hub.draft_zone = "9"
	hub.draft_name = "Map Tester"
	hub.draft_racial_skill = "Athletics"
	await hub.create_from_draft()
	var reopened := Chronicle.new()
	reopened.load_catalog()
	reopened.restore()
	expect(reopened.hero().get("references", []) == [encoded], "The selected reference must survive save and restore")
	expect(reopened.hero().gender == "female", "The portrait selection must be saved with the character")
	for old_race in ["Darkspear", "Undead", "Dark Iron Dwarf", "Zandalari Troll"]:
		var prior: Dictionary = hub.book.hero().duplicate(true)
		prior.race = old_race
		var old_stats: Dictionary = prior.stats.duplicate()
		hub.book.setup_actor(prior)
		expect(prior.race == Chronicle.SAVED_RACE_NAMES[old_race] and prior.stats == old_stats and prior.references == [encoded], "Legacy race rename must preserve saved character data")
	hub.book.journal["783"] = {"state": "Completed", "progress": [], "zone": "9"}
	hub.book.accept("7")
	hub.open_zone("9")
	hub.panes.detailed = true
	await settle()
	expect(find_label(hub, "Kobold Camp Cleanup"), "Zone is missing its active quest")
	var map = hub.find_child("InteractiveMap", true, false)
	var middle: Vector2 = map.get_global_rect().get_center()
	for tick in range(3):
		mouse_button(middle, MOUSE_BUTTON_WHEEL_UP, true)
	expect(map.zoom > 1.4, "Mouse wheel did not zoom the map")
	expect(hub.scroll.scroll_vertical == 0, "Map wheel scrolled the page")
	var center_before: Vector2 = map.center_uv
	mouse_button(middle, MOUSE_BUTTON_LEFT, true)
	mouse_drag(middle, middle + Vector2(60, 30))
	mouse_button(middle + Vector2(60, 30), MOUSE_BUTTON_LEFT, false)
	expect(not map.center_uv.is_equal_approx(center_before), "Mouse drag did not pan the map")
	expect(hub.contact.is_empty(), "Dragging opened a pin")
	map.fit_map()
	var a := middle - Vector2(35, 0)
	var b := middle + Vector2(35, 0)
	touch(a, 0, true)
	touch(b, 1, true)
	touch_drag(a, a - Vector2(35, 0), 0)
	touch_drag(b, b + Vector2(35, 0), 1)
	touch(a - Vector2(35, 0), 0, false)
	touch(b + Vector2(35, 0), 1, false)
	expect(map.zoom > 1.9, "Pinch gesture did not enlarge the map")
	center_before = map.center_uv
	touch(middle, 0, true)
	touch_drag(middle, middle + Vector2(55, 25), 0)
	touch(middle + Vector2(55, 25), 0, false)
	expect(not map.center_uv.is_equal_approx(center_before), "Finger drag did not pan the map")
	var old_zoom: float = map.zoom
	hub.go("Pack")
	await settle()
	hub.go("Atlas")
	hub.panes.detailed = true
	await settle()
	map = hub.find_child("InteractiveMap", true, false)
	expect(map != null and is_equal_approx(map.zoom, old_zoom), "Map view did not survive a panel switch")
	map.fit_map()
	var pin: Dictionary = map.pins.filter(func(p): return int(p.contact.id)==197)[0]
	map.change_zoom(25,map.size/2)
	map.center_uv = pin.uv
	map._update_view()
	await settle()
	var at: Vector2 = map.global_position + map.map_rect().position + map.map_rect().size * pin.uv
	touch(at, 0, true)
	touch(at, 0, false)
	await settle()
	expect(hub.contact.get("name") == "Marshal McBride", "Tapping the map pin did not open McBride")
	hub.open_zone("9")
	hub.panes.detailed = true
	root.size = Vector2i(412, 844)
	await settle()
	expect(not hub.wide and find_label(hub, "Quest givers & journal"), "Portrait atlas did not retain the quest journal")
	var alliance: Array = hub.book.origins.Alliance
	for race_name in ["Kul Tiran", "Worgen"]:
		hub.begin_creation()
		hub.choose_faction("Alliance")
		var race: Array = alliance.filter(func(origin: Array) -> bool: return origin[0] == race_name)[0]
		hub.choose_race(race)
		hub.choose_class(hub.book.origins.classes[0])
		hub.scores = {"Strength": 1, "Intellect": 1, "Spirit": 1, "Agility": 1}
		hub.draft_name = "Racial Test " + race_name
		hub.draft_zone = "9"
		hub.draft_racial_skill = hub.book.racial_skills(race)[0]
		hub.creation_step(4)
		await hub.create_from_draft()
		var hero: Dictionary = hub.book.hero()
		expect(hero.race == race_name and hero.stats[race[2]] == 2, "The selected subrace must persist with its racial stat")
		await settle()
	print("Checked race galleries, arrow clicks, swipes, portrait rotation, Blood Elf availability, quest maps, pinch, and map pins.")
	quit(1 if failed else 0)
