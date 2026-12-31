extends SceneTree

const Equipment = preload("res://scripts/equipment_rules.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func verify(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func settle() -> void:
	for frame in range(4):
		await process_frame

func verify_no_purple_rail(hub: Control) -> void:
	var rail: Texture2D = hub.panes.art("rail")
	for image in hub.find_children("*", "TextureRect", true, false):
		verify(image.texture != rail, "Decorative purple rail must not appear in the menu, creation header, or spellbook")

func verify_backdrop(hub: Control, race: String) -> void:
	var backdrop := hub.find_child("ScreenRaceBackdrop", true, false) as TextureRect
	verify(backdrop != null and backdrop.get_parent() == hub.surface
		and backdrop.texture.resource_path.ends_with("/" + race + ".webp")
		and hub.SCREEN_RACE_BLUR == 0.50
		and backdrop.material.get_shader_parameter("filtered_scene").get_width() == 64,
		"The selected race must set the full-screen backdrop at 50% blur")

func run() -> void:
	root.size = Vector2i(1180, 780)
	var hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	await settle()
	verify_no_purple_rail(hub)
	var board := hub.find_child("MenuPane", true, false) as Panel
	var outline := board.get_child(0) as NinePatchRect
	verify(outline.texture == hub.panes.art("slot"), "Menu pane must use the gold slot frame")
	var book: Chronicle = hub.book
	var human: Array = book.origins.Alliance[0]
	var kul_tiran: Array = book.origins.Alliance[1]
	var vrykul: Array = book.origins.Horde[7]
	verify(book.race_classes(human).size() == 9 and not book.origins.classes[8] in book.race_classes(human),
		"Humans must not have access to Druid")
	verify(book.race_classes(kul_tiran).size() == book.origins.classes.size(),
		"Kul Tirans must have access to every class")
	verify("Athletics" in book.racial_skills(kul_tiran) and not "Arcana" in book.racial_skills(kul_tiran)
		and "Perception" in book.racial_skills(vrykul), "Racial training must match the listed stat family")
	var world = hub.find_child("MenuWorld", true, false)
	verify(world != null and hub.find_child("MenuSettings", true, false) != null
		and hub.find_child("MenuExit", true, false) != null, "The menu artwork must expose all three actions")
	var title: TextureRect = hub.find_child("MenuTitle", true, false)
	verify(title.position.y >= 0 and title.get_rect().end.y < world.position.y,
		"The title must be above the independently animated menu buttons")
	verify(world.get_theme_stylebox("hover") is StyleBoxEmpty,
		"Menu artwork must have no hover rectangle")
	var leave: Button = hub.find_child("MenuExit", true, false)
	verify(leave.get_rect().end.y < hub.size.y,
		"The last menu button must fit on screen")
	verify(book.origins.classes[2][3] == "Spirit", "Death Knights must use Spirit as their secondary stat")
	var death_knight := {"class": "Death Knight", "secondary": "Intellect", "hp": 10, "stats": {}, "bag": [], "equip": {}}
	book.setup_actor(death_knight)
	verify(death_knight.secondary == "Spirit", "Existing Death Knight sheets must use Spirit")
	for faction in ["Alliance", "Horde"]:
		for race: Array in book.origins[faction]:
			verify(not str(book.racial_lore.get(race[0], "")).is_empty(), "Missing client lore for " + str(race[0]))
	for race in ["taunka", "vrykul"]:
		for gender in ["male", "female"]:
			verify(hub.portrait_path(race, gender) == "res://assets/races/%s-%s.webp" % [race, gender],
				"Missing client portrait for %s %s" % [race, gender])
	verify(str(book.racial_lore.Taunka).contains("Windermore Clan") and str(book.racial_lore.Taunka).contains("Alliance protection"),
		"Taunka lore must use the Windermore Clan's Alliance story")
	verify(str(book.racial_lore.Vrykul).contains("Saurfang") and str(book.racial_lore.Vrykul).contains("sacrifice their kin"),
		"Vrykul lore must use the exiles' rescue story")
	for id: String in ["17-1", "17-3", "17-4", "17-5", "18-1", "18-2", "18-3", "18-4"]:
		var cutout := load("res://assets/race-portraits/%s-cutout.webp" % id) as Texture2D
		verify(cutout != null and cutout.get_image().detect_alpha() != Image.ALPHA_NONE,
			"The reference cutout must have transparency for " + id)
	verify(hub.find_child("MenuOnline",true,false) != null, "Menu must offer party access")
	for bounds in [Vector2i(320,568),Vector2i(568,320),Vector2i(844,390),Vector2i(1180,780)]:
		root.size = bounds
		await settle()
		var regions: Array[Rect2] = []
		for key in ["MenuTitle","MenuWorld","MenuSettings","MenuExit","MenuOnline"]:
			var control: Control = hub.find_child(key,true,false)
			var rect := control.get_global_rect()
			verify(Rect2(Vector2.ZERO,bounds).encloses(rect), key + " must fit " + str(bounds))
			for previous in regions:
				verify(not rect.intersects(previous), key + " overlaps another action at " + str(bounds))
			regions.append(rect)
	world = hub.find_child("MenuWorld",true,false)
	world.pressed.emit()
	await create_timer(0.30).timeout
	await settle()
	verify(hub.tab == "Characters" and hub.find_child("EnterSelectedCharacter", true, false).disabled,
		"The World opens the empty roster and disables Enter")
	verify_no_purple_rail(hub)
	hub.find_child("CreateCharacter", true, false).pressed.emit()
	await settle()
	verify_no_purple_rail(hub)
	var trail = hub.find_child("CreationSteps", true, false)
	verify(trail != null and trail.get_child_count() == 5 and trail.get_child(4).disabled, "Faction starts the five-step trail")
	var deck = hub.find_child("FactionDeck", true, false)
	verify(deck != null and hub.find_child("ConfirmFaction", true, false).accessibility_name.contains("Alliance"),
		"Creation must open with two selectable faction cards")
	var down := InputEventScreenTouch.new()
	down.pressed = true
	down.position = Vector2(125, 110)
	deck.gui_input.emit(down)
	var up := InputEventScreenTouch.new()
	up.position = Vector2(55, 110)
	deck.gui_input.emit(up)
	await settle()
	var confirm = hub.find_child("ConfirmFaction", true, false)
	verify(confirm.accessibility_name.contains("Horde"), "A horizontal swipe must select the other faction")
	confirm.pressed.emit()
	await settle()
	verify(hub.draft_faction == "Horde" and hub.find_child("OriginChoices", true, false).get_child_count() == 8,
		"Confirm opens the races from the selected faction")
	verify_backdrop(hub, "orc")
	var genders := hub.find_child("RaceGender", true, false) as HBoxContainer
	var male := genders.get_child(0) as Button
	var female := genders.get_child(1) as Button
	var heading := genders.get_parent().get_child(genders.get_index() + 1) as Label
	verify(heading.text == "Choose your race" and male.button_pressed and not female.button_pressed
		and male.icon.resource_path.ends_with("/character-male.png")
		and female.icon.resource_path.ends_with("/character-female.png"), "Gender artwork must sit above the race heading")
	female.pressed.emit()
	await settle()
	verify(hub.find_child("PortraitFemale", true, false).button_pressed, "The selected gender must stay highlighted")
	hub.find_child("OriginChoices", true, false).get_child(1).pressed.emit()
	await settle()
	verify_backdrop(hub, "darkspear")
	hub.choose_race(book.origins.Horde[0])
	hub.choose_class(book.origins.classes[0])
	hub.scores.Strength = 4
	await settle()
	var crest := hub.find_child("MedallionCrest", true, false) as TextureRect
	var cropped := crest.texture as AtlasTexture
	verify(crest.size.y > 90 and cropped.region.size.y < cropped.atlas.get_height(),
		"The class crest must fill its medallion after transparent margins are trimmed")
	hub.creation_step(4)
	await settle()
	root.size = Vector2i(412, 844)
	await settle()
	verify_no_purple_rail(hub)
	var picker = hub.find_child("ClassOrigin", true, false)
	verify(picker != null and picker.item_count == 4 and hub.find_child("CharacterBackstory", true, false) != null,
		"Portrait creation must offer three class origins, Custom, and a backstory field")
	picker.select(1)
	picker.item_selected.emit(1)
	var image := Image.create_empty(120, 160, false, Image.FORMAT_RGB8)
	image.fill(Color.CORNFLOWER_BLUE)
	var photo: String = hub.CharacterReference.encode(image.save_png_to_buffer())
	hub.draft_references = [photo]
	hub.draft_name = "Korga"
	hub.draft_backstory = "A smith from the Valley of Trials."
	hub.draft_racial_skill = "Athletics"
	hub.create_from_draft()
	await settle()
	var first := book.hero()
	verify(first.actor_notes == "A smith from the Valley of Trials." and first.references == [photo]
		and book.character_zone(first) == "363", "A created character must keep their backstory, photo, and starting zone")
	verify(first.racial_skill == "Athletics" and book.effective_stat(first, "Athletics") == book.effective_stat(first, "Strength") and hub.tabletop.proficient(first, "Athletics"),
		"Ancestry training grants proficiency without adding a point")
	verify(first.bag.any(func(stack: Dictionary) -> bool: return stack.id == "1194")
		and not first.bag.any(func(stack: Dictionary) -> bool: return stack.id == "25"), "Only the chosen Gladiator origin equipment should be granted")
	(await book.create_hero("Tessa", "Alliance", book.origins.Alliance[0], book.origins.classes[7],
		{"Strength": 0, "Intellect": 3, "Spirit": 1, "Agility": 0}, "1519"))
	book.add_companion("Wolf", "Beast", first.identity)
	hub.front.open_roster()
	hub.front.choose_member(first.identity)
	await settle()
	verify(hub.tab == "Party" and book.hero().name == "Korga" and book.location == "363", "Roster tap opens Korga in the saved zone")
	hub.front.open_roster()
	await settle()
	verify_backdrop(hub, "orc")
	var labels := hub.find_children("*", "Button", true, false)
	verify(labels.any(func(button: Button) -> bool: return button.text.begins_with("Korga\nOrc ") and button.text.contains("◆")),
		"Roster entries must show the race and a diamond beside the total")
	hub.front.choose_member(book.party[1].identity)
	await settle()
	verify(hub.tab == "Party" and book.hero().name == "Tessa" and book.location == "1519", "Roster tap opens Tessa in the saved zone")
	hub.front.open_roster()
	await settle()
	verify_backdrop(hub, "human")
	hub.front.choose_member(first.identity)
	await settle()
	verify(hub.tab == "Party" and book.hero().name == "Korga" and book.location == "363", "Roster tap opens Korga in the saved zone")
	hub.front.open_roster()
	await settle()
	var reference = hub.find_child("CharacterReferencePhoto", true, false)
	verify(reference != null and reference.texture.get_size() == Vector2(120, 160),
		"The roster must display the selected character's uploaded image")
	verify(hub.front.roster_members().size() == 2, "Companions must stay out of the player character list")
	hub.find_child("EnterSelectedCharacter", true, false).pressed.emit()
	await settle()
	verify(book.hero().name == "Korga" and book.location == "363", "Enter must restore the chosen hero's saved location")
	hub.go("Spells")
	await settle()
	verify_no_purple_rail(hub)
	book.travel("14")
	var revived := Chronicle.new()
	revived.load_catalog()
	revived.restore()
	verify(revived.hero().actor_notes == first.actor_notes and revived.character_zone(revived.hero()) == "14"
		and revived.character_zone(revived.party[1]) == "1519", "Backstories and per-character locations must round-trip")
	var prior := book.snapshot().duplicate(true)
	for actor: Dictionary in prior.party:
		actor.erase("current_zone")
	revived.apply_snapshot(prior)
	verify(revived.character_zone(revived.party[0]) == "14" and revived.character_zone(revived.party[1]) == "14",
		"Older saves must use their recorded party location")
	for job: Array in book.origins.classes:
		for kit: Array in book.starter_kits(job[0]):
			for item: String in kit[1]:
				verify(book.items.has(item), "Missing starter-kit item " + item)
	if failures == 0:
		print("Verified menu actions, faction swipe, portrait creation, kit choice, saved backstory, saved photo, and per-character locations.")
	quit(1 if failures else 0)

