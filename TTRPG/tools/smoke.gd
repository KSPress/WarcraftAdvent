extends SceneTree

const HubScene = preload("res://hub.tscn")
const ChronicleScript = preload("res://scripts/chronicle.gd")

var hub: Control
var failed := false

func _initialize() -> void:
	run.call_deferred()

func expect(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)

func ready_ui() -> void:
	await process_frame
	await process_frame
	await process_frame

func run() -> void:
	hub = HubScene.instantiate()
	root.add_child(hub)
	await ready_ui()
	var chronicle: RefCounted = hub.book
	expect(chronicle.quests.size() >= 7000, "Quest catalog is missing")
	expect(chronicle.items.size() >= 10000, "Item catalog is missing")
	expect(chronicle.racial_lore.get("Human", "").length() > 35, "Client race backstory is missing")
	if not chronicle.party.is_empty() or FileAccess.file_exists(ChronicleScript.SAVE):
		push_error("Run this smoke test with an isolated, empty user-data directory")
		quit(1)
		return
	hub.begin_creation()
	await ready_ui()
	hub.choose_faction("Alliance")
	await ready_ui()
	hub.read_backstory("Human", chronicle.racial_lore.Human)
	await ready_ui()
	for child in hub.get_children():
		if child is AcceptDialog:
			child.queue_free()
	hub.choose_race(chronicle.origins.Alliance[0])
	await ready_ui()
	hub.choose_class(chronicle.origins.classes[0])
	await ready_ui()
	hub.scores = {"Strength": 2, "Intellect": 0, "Spirit": 0, "Agility": 1}
	hub.creation_step(4)
	await ready_ui()
	hub.draft_name = "Test Marshal"
	hub.draft_racial_skill = "Perception"
	hub.create_from_draft()
	await ready_ui()
	expect(chronicle.hero().name == "Test Marshal", "Created hero missing")
	expect(chronicle.hero().stats.Spirit == 1 and chronicle.hero().stats.Strength == 2, "Human Spirit bonus missing")
	expect(chronicle.location == "9", "Alliance starter zone missing")
	var marshal: Dictionary
	var deputy: Dictionary
	for npc: Dictionary in chronicle.zone_data("9").npcs:
		if int(npc.id) == 197:
			marshal = npc
		if npc.start.has(783.0):
			deputy = npc
	expect(not marshal.is_empty() and marshal.start.has(7.0), "McBride has no opening quest")
	hub.open_contact(marshal)
	await ready_ui()
	expect(not chronicle.accept("7"), "The chain allowed Kobold Camp Cleanup before A Threat Within")
	hub.open_contact(deputy)
	hub.open_quest("783")
	hub.accept_quest()
	hub.ready_quest()
	expect(not chronicle.accept("7"), "Ready prerequisite unlocked a quest before rewards")
	hub.finish_quest()
	expect(chronicle.quest_state(783) == "Ready", "A Threat Within could be turned in at the wrong NPC")
	hub.open_contact(marshal)
	hub.open_quest("783")
	hub.finish_quest()
	expect(chronicle.quest_state(783) == "Completed", "The opening hand-off failed")
	var previous_coin: int = int(chronicle.hero().coin)
	hub.open_quest("7")
	await ready_ui()
	expect(hub.quest_audio("7-accept") is AudioStreamMP3, "McBride VoiceOver audio missing")
	expect(hub.voice_archive != null, "The portable VoiceOver archive did not open")
	hub.toggle_voice("7-accept")
	await ready_ui()
	expect(hub.audio.playing, "VoiceOver did not start")
	hub.toggle_voice("7-accept")
	hub.accept_quest()
	await ready_ui()
	expect(chronicle.journal["7"].state == "Active", "Accepted quest state missing")
	var target: int = int(chronicle.quests["7"].objectives[0][1])
	for index in range(target):
		hub.progress_quest(0, 1)
	await ready_ui()
	hub.ready_quest()
	await ready_ui()
	hub.finish_quest()
	await ready_ui()
	expect(chronicle.journal["7"].state == "Completed", "Turn-in was not recorded")
	expect(chronicle.hero().coin == previous_coin + int(chronicle.quests["7"].money), "Coin reward was not granted")
	expect(hub.playing == "7-complete", "Completion dialogue failed to start after reward")
	expect(chronicle.quest_block("15").is_empty() and not chronicle.quest_block("21").is_empty(), "The next quest and later steps did not respect the chain")
	expect(not chronicle.accept("3102"), "A Warrior could accept a Rogue offer")
	chronicle.hero().gender = "female"
	expect(hub.voice_clip(chronicle.quests["3102"], "complete") == "f-3102-complete", "Gendered VoiceOver variant was not resolved")
	expect(ChronicleScript.dialogue("$g sir:ma’am;", chronicle.hero()) == "ma’am", "Quest dialogue did not use the selected address")
	expect(chronicle.zones["3537"].continent == 571 and not chronicle.zones["3537"].map.is_empty(), "Borean Tundra map was not imported")
	expect(not chronicle.accept("11613"), "Northrend quest opened before its alternative predecessors")
	chronicle.journal["11662"] = {"state": "Completed", "progress": [], "zone": "3537"}
	expect(chronicle.quest_block("11613").is_empty(), "Northrend alternative predecessor failed to unlock its follow-up")
	expect(hub.quest_audio("11613-complete") is AudioStreamMP3, "Northrend turn-in audio was not bundled")
	var all_hunts: Array = chronicle.quests["247"].quest_conditions
	chronicle.journal["2"] = {"state": "Completed"}
	expect(not chronicle.quest_condition_branch(all_hunts), "A condition requiring several quests accepted only one")
	chronicle.journal["23"] = {"state": "Completed"}
	chronicle.journal["24"] = {"state": "Completed"}
	expect(chronicle.quest_condition_branch(all_hunts), "The source condition did not unlock after all prerequisites")
	expect(not chronicle.finish("7", -1), "A completed quest paid twice")
	hub.go("Pack")
	await ready_ui()
	hub.select_stack(0)
	await ready_ui()
	hub.equip_item("main")
	await ready_ui()
	expect(not chronicle.hero().equip.is_empty(), "Weapon was not equipped")
	hub.go("Party")
	await ready_ui()
	hub.tabletop.stat_roll(chronicle.hero(), "Agility", "", 1)
	await ready_ui()
	expect(str(chronicle.roll_log[0].text).contains("Agility"), "Agility roll missing")
	hub.toggle_mode()
	expect(chronicle.met.has("197"), "Met contact was not persisted")
	var restored := ChronicleScript.new()
	restored.restore()
	expect(restored.party.size() == 1 and restored.journal.get("7", {}).get("state") == "Completed", "Local save failed to round-trip")
	var horde := ChronicleScript.new()
	horde.load_catalog()
	(await horde.create_hero("Test Tracker", "Horde", horde.origins.Horde[0], horde.origins.classes[3], {
		"Strength": 3, "Intellect": 1, "Spirit": 1, "Agility": 4
	}, "363"))
	expect(horde.location == "363", "Horde did not arrive in the Valley of Trials")
	if not horde.quest_block("788").is_empty():
		for predecessor in horde.quests["788"].requirements:
			horde.journal[str(absi(int(predecessor)))] = {"state": "Completed", "progress": [], "zone": "363"}
	expect(horde.accept("788"), "Horde starter quest was unavailable")
	for index in range(horde.quests["788"].objectives.size()):
		horde.journal["788"].progress[index] = horde.quests["788"].objectives[index][1]
	horde.journal["788"].state = "Ready"
	horde.quests["788"].money = 125
	var before_reward: int = horde.hero().coin
	expect(not horde.finish("788", -1), "Choice rewards can be skipped")
	expect(horde.hero().coin == before_reward, "Invalid reward selection granted money")
	expect(horde.finish("788", 0), "Selected item reward was not delivered")
	var reward_id := str(int(horde.quests["788"].choices[0][0]))
	expect(horde.hero().bag.any(func(stack: Dictionary) -> bool: return stack.id == reward_id),
		"Rewarded gear was missing from the backpack")
	expect(horde.hero().coin == before_reward + 125, "The selected item and quest currency must arrive together")
	expect(not horde.finish("788", 0) and horde.hero().coin == before_reward + 125,
		"Repeating hand-in must not grant the reward twice")
	var member := horde.hero()
	var initial_slots := horde.bag_capacity(member)
	horde.receive(member.bag, "4496", 1)
	expect(horde.equip(member.bag.size() - 1, "bag1"), "Pouch could not be equipped")
	expect(horde.bag_capacity(member) == initial_slots + 6, "Pouch did not expand capacity")
	expect(horde.unequip("bag1"), "Pouch could not be unequipped")
	var count: int = member.bag.size()
	horde.receive(member.bag, "117", 1)
	expect(member.bag.size() == count, "Matching food did not stack")
	print("Smoke checked both faction starts, McBride’s audio, chosen rewards, equipment, bag capacity, stacking, Agility rolls, and save reload.")
	quit(1 if failed else 0)
