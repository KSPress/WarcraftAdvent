extends SceneTree

var failed := false

func _initialize() -> void:
	run.call_deferred()

func expect(condition: bool, description: String) -> void:
	if not condition:
		failed = true
		push_error(description)

func settle() -> void:
	for frame in range(5):
		await process_frame

func run() -> void:
	root.size = Vector2i(440, 820)
	var hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	await settle()
	var book: Chronicle = hub.book
	(await book.create_hero("Test Hero", "Alliance", book.origins.Alliance[0], book.origins.classes[0],
		{"Strength": 3, "Intellect": 0, "Spirit": 1, "Agility": 0}, "9"))
	var actor := book.hero()
	hub.tabletop.incoming = 20
	actor.hp = 0
	actor.door = {"active": true, "successes": 0, "failures": 2}
	await hub.tabletop.preview_dodge(actor)
	expect(actor.door.failures == 2 and actor.hp == 0, "Dodge previews must not change health or saves")
	await hub.tabletop.take_hit(actor, "None")
	expect(actor.door.failures == 3 and hub.tabletop.can_undo_defense(actor), "A fallen character must be able to undo the hit")
	hub.tabletop.undo_defense(actor)
	actor = book.hero()
	expect(actor.door.failures == 2 and actor.hp == 0, "Undo must restore the pre-hit state")
	await hub.tabletop.take_hit(actor, "None")
	hub.tabletop.resume_fallen(actor)
	expect(actor.hp == 1 and not actor.door.active and actor.door.failures == 0, "A fallen character must be able to resume play")

	hub.open_zone("9", "Journal")
	var marshal: Dictionary = book.zone_data("9").npcs.filter(func(npc: Dictionary): return int(npc.id) == 197)[0]
	book.journal["7"] = {"state": "Active", "progress": [0], "zone": "9", "giver": "Marshal McBride"}
	hub.open_contact(marshal)
	await settle()
	expect(hub.quest_display_status("7") == "Active" and hub.quest_giver(book.quests["7"]) == "Marshal McBride",
		"An incomplete quest must keep its issuer and in-progress status")
	var marks: Array = hub.find_children("*", "Label", true, false)
	expect(marks.any(func(label: Label): return label.text == "?" and label.tooltip_text == "In progress"),
		"The NPC list needs a silver question mark while a quest is unfinished")
	book.journal["7"].progress[0] = 8
	expect(hub.contact_quest_marker(marshal) == "?" and hub.quest_display_status("7") == "Ready",
		"Complete objectives must show a turn-in question mark")
	book.journal["21"] = {"state": "Ready", "progress": [8], "zone": "9"}
	hub.open_quest("21")
	await settle()
	var voice := hub.find_child("QuestVoice", true, false) as Button
	expect(voice != null and voice.icon != null, "Quest dialogue must expose a speaker button")
	var reward_title: String = book.items[book.reward_item_key(book.quests["21"].choices[0][0])].name
	var candidates := hub.find_children("QuestReward*", "Button", true, false)
	var reward := candidates.filter(func(button: Button): return button.text.begins_with(reward_title + " ×")).front() as Button
	expect(reward != null, "Choice rewards must be inspectable")
	var press := InputEventScreenTouch.new()
	press.pressed = true
	press.position = Vector2(12, 10)
	reward.gui_input.emit(press)
	await create_timer(0.45).timeout
	expect(hub.find_child("ItemDetailsTooltip", true, false) != null, "Holding a reward must show the shared item tooltip")
	reward.pressed.emit()
	expect(hub.reward_choice == -1, "Holding a reward must not select it")
	reward.pressed.emit()
	expect(hub.reward_choice == 0, "Tapping a choice reward must still select it")
	if not failed:
		print("Verified dodge preview and undo, recovery after three failures, quest speaker markers, and hold-to-inspect rewards.")
	quit(1 if failed else 0)
