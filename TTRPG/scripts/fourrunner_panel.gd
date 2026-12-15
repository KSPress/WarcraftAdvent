extends RefCounted

const Rules = preload("res://scripts/four_rules.gd")
const Kit = preload("res://scripts/class_kit.gd")
const Racials = preload("res://scripts/racial_abilities.gd")
const Equipment = preload("res://scripts/equipment_rules.gd")
const Exchange = preload("res://scripts/four_exchange.gd")
const CATEGORIES = ["All"] + Rules.CATEGORIES
const RULEBOOK = {
	"Creation and advancement": ["Allocate four points plus one racial point. The GM can award up to 20 more, usually one or two per session. Stop at 10 per attribute and 25 total. Health equals your racial die maximum plus all attributes plus Strength again.",
		"Spend milestone points on different stats in succession. Backgrounds provide proficiencies, a gear kit, and a silver roll. Humans can choose a second background.",
		"Roll twice and keep the higher die for a proficient skill. A signature skill grants advantage once per rest. Ordinary checks use d20 plus one stat without a separate proficiency bonus."],
	"Combat": ["The weapon dice are the attack. Roll each weapon die again whenever it lands on its maximum. A critical bypasses dodge and armor. Only heroic or named combatants can crit; resolve minions individually.",
		"Defend using armor or dodge, once per hit. Armor sums the reduction dice from all equipped pieces. Dodge succeeds when your d20 lands within incoming damage ± Agility, bounded by 1 and 20.",
		"Melee is adjacent. A thrown melee weapon uses its own dice and must be retrieved. Compare short, medium, and long ranged weapons as the encounter calls for them."],
	"Turns and recovery": ["Heroes normally have three action points. A downed combatant has one action for a death save. Above 10 succeeds. Three successes stabilize at 1 health. Three failures mark the character as fallen. The table decides what happens next. A hit while down counts as a failure.",
		"A rest heals with your racial die and resets signature use. Full treatment is a dedicated healing tool.",
		"The opener rolls Agility if one side initiates; that side acts first. When both sides square off, everyone rolls. Companions follow their handlers."],
	"Training and inventory": ["Train with a class trainer for the listed price. Add both class attributes to find your capacity, up to 15. At 5 choose a specialization and gain its keystone. Ordinary techniques are open across lanes. At 15 train your exclusive capstone. After a Rest, prepare learned techniques in your Spellbook and confirm your choices. Wear five different gear categories. Rings may repeat. A two-handed weapon uses both hands unless Titan’s Grip is prepared.",
		"The backpack has sixteen slots. Equip up to four bags to add their listed slots. Each item stack takes one slot. Transfer gear only when the recipient can carry it.",
		"Damage types are Physical, Arcane, Storm, and Frost. Apply situational effects and weaknesses at the table."],

}

var ui: Control
var book: RefCounted
var page := "Sheet"
var roll_mode := 0
var stat_choice := 0
var incoming := 10
var incoming_critical := false
var incoming_attacker := ""
var incoming_melee := true
var last_defense := {}
var search := ""
var category := 0
var source := 1
var catalog_group := "All item groups"
var catalog_type := "All subtypes"
var gate_filter := "Any requirement"
var point_limit := 25
var library_page := 0
var selected_id := ""
var editing := false
var at_trainer := false
var trainer_zone := ""
var archive_source := ""

func _init(hub: Control, campaign: RefCounted) -> void:
	ui = hub
	book = campaign

func refresh(keep: bool = true) -> void:
	ui.refresh(keep)

func control_number(parent: Node, label: String, n: int, minimum: int, maximum: int, apply: Callable) -> SpinBox:
	if not label.is_empty():
		ui.text(parent, label, 13, ui.SOFT)
	var field := SpinBox.new()
	field.min_value = minimum
	field.max_value = maximum
	field.value = n
	field.custom_minimum_size.y = 44
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.get_line_edit().virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	parent.add_child(field)
	field.value_changed.connect(func(value: float) -> void: apply.call(int(value)))
	return field

func setting(parent: Node, label: String, record: Dictionary, key: String, minimum: int, maximum: int) -> void:
	control_number(parent, label, int(record.get(key, 0)), minimum, maximum, func(value: int) -> void:
		record[key] = value
		book.save())

func entry(parent: Node, label: String, record: Dictionary, key: String) -> void:
	ui.text(parent, label, 13, ui.SOFT)
	var field: LineEdit = ui.field(parent, label, str(record.get(key, "")), 140)
	field.text_changed.connect(func(value: String) -> void:
		record[key] = value
		book.save())

func notes_field(parent: Node, label: String, record: Dictionary, key: String) -> void:
	ui.text(parent, label, 18, ui.GOLD, true)
	var memo := TextEdit.new()
	memo.placeholder_text = "Write a note…"
	memo.text = str(record.get(key, ""))
	memo.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	memo.custom_minimum_size.y = 90
	parent.add_child(memo)
	memo.text_changed.connect(func() -> void:
		record[key] = memo.text
		book.save())

func select_page(which: String) -> void:
	page = which
	editing = false
	refresh(false)

func render(parent: VBoxContainer) -> void:
	var header: VBoxContainer = ui.wood(parent, 12)
	ui.heading(header, "FourRunner")
	var nav: HFlowContainer = ui.flow(header, 5)
	for section in ["Sheet", "Roster", "Rules", "Archive"]:
		ui.action(nav, section, select_page.bind(section), page == section)
	match page:
		"Roster": roster(parent)
		"Rules": rulebook(parent)
		"Archive": archive(parent)
		_: sheet(parent)

func roster(parent: VBoxContainer) -> void:
	var regions: Array = ui.half(parent)
	var crew: VBoxContainer = ui.wood(regions[0])
	ui.heading(crew, "Adventurers")
	ui.action(crew, "Create a hero", ui.begin_creation, true)
	for index in range(book.party.size()):
		var actor: Dictionary = book.party[index]
		var plate: VBoxContainer = ui.wood(crew, 10)
		var name: Button = ui.action(plate, "%s · %s" % [actor.name, actor["class"]], select_actor.bind(index), index == book.active)
		name.icon = ui.race_badge(ui.portrait_path(actor.portrait, actor.get("gender", "male")))
		name.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var line: HFlowContainer = ui.flow(plate, 4)
		ui.text(line, "%d / %d HP" % [actor.hp, book.max_health(actor)], 15, ui.GOLD)
		ui.action(line, "− HP", adjust_actor.bind(actor, -1))
		ui.action(line, "+ HP", adjust_actor.bind(actor, 1))
		ui.select_option(line, ["Male address", "Female address"], int(actor.get("gender", "male") == "female"), func(index: int) -> void:
			actor.gender = "female" if index == 1 else "male"
			book.save())
		ui.action(line, "Remove", confirm.bind("Remove %s from the roster?" % actor.name, remove_actor.bind(index)))
	var new: VBoxContainer = ui.wood(regions[1])
	ui.heading(new, "Companions & opponents")
	var types := ["Beast", "Construct", "Custom", "Opponent"]
	var kind: OptionButton = ui.select_option(new, types, 0, func(_n: int) -> void: pass)
	var name: LineEdit = ui.field(new, "Name", "")
	var owners := ["Independent"]
	var actor_ids := [""]
	for actor: Dictionary in book.party:
		if actor.kind == "Hero":
			owners.append(actor.name)
			actor_ids.append(actor.identity)
	var owner: OptionButton = ui.select_option(new, owners, 0, func(_n: int) -> void: pass)
	ui.action(new, "Add to roster", func() -> void:
		var chosen: String = types[kind.selected]
		book.add_companion(name.text.strip_edges() if not name.text.strip_edges().is_empty() else chosen, chosen, "" if chosen == "Opponent" else actor_ids[owner.selected])
		if chosen == "Opponent":
			book.hero().heroic = false
			book.save()
		select_page("Sheet"), true)
	var notes := {"body": book.notes}
	var memo := TextEdit.new()
	memo.placeholder_text = "Session notes"
	memo.text = notes.body
	memo.custom_minimum_size.y = 105
	memo.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	new.add_child(memo)
	memo.text_changed.connect(func() -> void:
		book.notes = memo.text
		book.save())
	turn_tracker(new)

func select_actor(index: int) -> void:
	ui.select_hero(index)
	page = "Sheet"

func remove_actor(index: int) -> void:
	book.remove_actor(index)
	refresh()

func confirm(prompt: String, done: Callable) -> void:
	var box := ConfirmationDialog.new()
	box.title = "Warcraft Adventures"
	box.dialog_text = prompt
	box.dialog_autowrap = true
	box.confirmed.connect(done)
	box.confirmed.connect(box.queue_free)
	box.canceled.connect(box.queue_free)
	ui.add_child(box)
	box.popup_centered(Vector2i(mini(int(ui.size.x) - 28, 465), 130))

func sheet(parent: VBoxContainer) -> void:
	var actor: Dictionary = book.hero()
	if actor.is_empty():
		ui.action(ui.wood(parent), "Create a hero", ui.begin_creation, true)
		return
	var sides: Array = ui.half(parent)
	var character: VBoxContainer = ui.wood(sides[0])
	var title: HBoxContainer = ui.row(character)
	var guise := Racials.appearance(actor)
	ui.picture(title, "", Vector2(52, 52)).texture = ui.race_badge(ui.portrait_path(guise.get("portrait", actor.portrait), guise.get("gender", actor.get("gender", "male"))))
	ui.picture(title, "res://assets/crests/%s.webp" % actor.crest, Vector2(76, 76))
	ui.heading(ui.column(title, 2), actor.name, "%s  ·  %s  ·  %d ft" % [actor.race, actor["class"], Kit.movement(actor)])
	ui.text(character, "%s  ·  %d / 25 attributes  ·  %d / 15 mastery" % [actor.faction, Equipment.total_points(actor), mini(15, book.class_stat_total(actor))], 14, ui.SOFT)
	ui.class_status(character, actor)
	if book.table_mode:
		var conditions: HFlowContainer = ui.flow(character, 4)
		for condition in ["poison", "bleeding", "curse"]:
			var marked := Kit.active(actor).has(condition)
			var toggle: Button = ui.action(conditions, str(condition).capitalize(), toggle_condition.bind(actor, condition), marked)
			toggle.tooltip_text = "Clear condition" if marked else "Mark condition"
	var names: Array = []
	for member: Dictionary in book.party:
		names.append(member.name)
	ui.select_option(character, names, book.active, select_actor)
	health(character, actor)
	ui.shortcuts(character, actor)
	checks(character, actor)
	racial_actions(character, actor)
	defenses(character, actor)
	var equipped: VBoxContainer = ui.wood(sides[0])
	equipped_actions(equipped, actor)
	var details: VBoxContainer = ui.wood(sides[1])
	ui.text(details, "Identity & signature", 25, ui.GOLD, true)
	entry(details, "Name", actor, "name")
	if Racials.entries(book, actor.race).is_empty():
		ui.text(details, actor.feature, 14, ui.SOFT)
	entry(details, "Signature skill", actor, "signature")
	entry(details, "Signature notes", actor, "signature_notes")
	ui.dice_action(details, "Roll signature with advantage", signature_roll.bind(actor), true).disabled = actor.signature_used
	backgrounds(details, actor)
	notes_field(details, "Backstory & character notes", actor, "actor_notes")
	var training: VBoxContainer = ui.wood(sides[1])
	progression(training, actor)
	if actor.kind != "Hero" and ui.book.table_mode:
		custom_actor(training, actor)
	var history: VBoxContainer = ui.wood(parent)
	history_panel(history)
	turn_tracker(ui.wood(parent))

func toggle_condition(actor: Dictionary, condition: String) -> void:
	if not Kit.active(actor).erase(condition):
		Kit.effect(actor, condition, condition.capitalize(), {})
	book.save()
	refresh()

func health(parent: VBoxContainer, actor: Dictionary) -> void:
	var max_health: int = book.max_health(actor)
	var line: HFlowContainer = ui.flow(parent, 5)
	ui.text(line, "%d / %d health" % [actor.hp, max_health], 20, ui.GOLD, true)
	ui.action(line, "− HP", adjust_actor.bind(actor, -1))
	ui.action(line, "+ HP", adjust_actor.bind(actor, 1))
	ui.dice_action(line, "Rest d%d" % actor.healing_die, rest.bind(actor), true).disabled = actor.healing_die < 2 or actor.door.failures >= 3 or not book.encounter.is_empty()

	ui.action(line, "Full treatment", adjust_actor.bind(actor, max_health)).disabled = actor.door.failures >= 3
	var hp := ProgressBar.new()
	hp.max_value = maxi(1, max_health)
	hp.value = actor.hp
	hp.show_percentage = false
	hp.custom_minimum_size.y = 12
	hp.add_theme_stylebox_override("background", ui.box(Color("#351a12"), Color("#805b34"), 5, 1, 0))
	hp.add_theme_stylebox_override("fill", ui.box(Color("#a64237") if actor.hp < max_health / 3.0 else Color("#598147"), ui.GOLD, 5, 1, 0))
	parent.add_child(hp)
	if actor.door.active:
		var down: VBoxContainer = ui.wood(parent, 10)
		ui.text(down, "Fallen" if actor.door.failures >= 3 else "Death’s Door · 1 action", 20, Color("#ffc1ae"), true)
		ui.text(down, "%d / 3 successes   ·   %d / 3 failures" % [actor.door.successes, actor.door.failures], 15, ui.CREAM)
		var moves: HFlowContainer = ui.flow(down)
		ui.dice_action(moves, "Death save", death_roll.bind(actor), true).disabled = actor.door.failures >= 3
		ui.action(moves, "Stabilize", stabilize.bind(actor)).disabled = actor.door.failures >= 3
		if actor.door.failures >= 3:
			ui.text(down, "Decide what happened at the table. Resume play to clear the saves and return at 1 health.", 14, ui.SOFT)
			ui.action(moves, "Resume play", resume_fallen.bind(actor), true)

func resume_fallen(actor: Dictionary) -> void:
	if int(actor.door.failures) < 3:
		return
	actor.door = Rules.empty_door()
	actor.hp = 1
	report("%s resumes play at 1 health." % actor.name)

func adjust_actor(actor: Dictionary, amount: int) -> void:
	Rules.adjust_hp(actor, amount, book.max_health(actor))
	book.save()
	refresh()

func rest(actor: Dictionary) -> void:
	if not book.encounter.is_empty():
		return
	var result := (await Kit.rest(book, actor))
	Racials.reset(book, actor, "rest")
	actor.preparing = true
	Racials.state(actor).erase("last_check")
	for id in ["racial_stone", "racial_darkflight", "racial_fury"]:
		Kit.active(actor).erase(id)
	book.expire_supplies(actor)
	var before := int(actor.hp)
	Rules.adjust_hp(actor, result, book.max_health(actor))
	actor.signature_used = false
	report("%s · %s · Health Dice %d, restores %d health" % [actor.name, "Rest · Prepare abilities in the Spellbook", result, int(actor.hp) - before])

func death_roll(actor: Dictionary) -> void:
	if actor.door.failures >= 3:
		return
	if not book.encounter.is_empty():
		if book.turn_actor().get("identity", "") != actor.identity or int(book.encounter.spent) > 0:
			book.notice = "A death save uses this combatant’s one action on their turn."
			refresh()
			return
		book.encounter.spent = 1
	var raw: int = (await book.rules.check(0)).raw
	report("%s · Death’s Door d20 (%d) · %s" % [actor.name, raw, Rules.death_save(actor, raw)])

func stabilize(actor: Dictionary) -> void:
	Rules.stabilize(actor)
	book.save()
	refresh()

func checks(parent: VBoxContainer, actor: Dictionary) -> void:
	ui.text(parent, "Checks & dice", 23, ui.GOLD, true)
	ui.text(parent, "Hold a roll to choose advantage or disadvantage.", 14, ui.SOFT)
	var choices: HBoxContainer = ui.row(parent, 5)
	ui.select_option(choices, Rules.ROLLS, roll_mode, func(index: int) -> void: roll_mode = index)
	ui.select_option(choices, Rules.STATS, stat_choice, func(index: int) -> void: stat_choice = index)
	var checks_row: HFlowContainer = ui.flow(parent, 5)
	for stat: String in Rules.STATS:
		ui.dice_action(checks_row, "%s %+d" % [stat, book.effective_stat(actor, stat)], stat_roll.bind(actor, stat))
	for skill: String in Rules.SKILL_STATS:
		if proficient(actor, skill) or skill == "Arcana":
			var suffix := " · Adv" if proficient(actor, skill) else ""
			ui.dice_action(checks_row, "%s %+d%s" % [skill, book.effective_stat(actor, skill), suffix], stat_roll.bind(actor, skill))
	ui.dice_action(checks_row, "Initiative", stat_roll.bind(actor, "Agility", "Initiative"), true)
	var dice: HFlowContainer = ui.flow(parent, 4)
	for die: int in Rules.DICE:
		ui.dice_action(dice, "d%d" % die, plain_die.bind(die))

func roll_text(result: Dictionary) -> String:
	var values := PackedStringArray()
	for die in result.rolls:
		values.append(str(die))
	return " / ".join(values)

func racial_actions(parent: VBoxContainer, actor: Dictionary) -> void:
	var abilities := Racials.entries(book, actor.race)
	if abilities.is_empty():
		return
	ui.text(parent, "Racial abilities", 23, ui.GOLD, true)
	var appearance := Racials.appearance(actor)
	if not appearance.is_empty():
		ui.text(parent, "Appearance · " + str(appearance.get("name", "Human visage")), 14, ui.SOFT)
	if actor.race == "Blood Elf" and (Kit.resource(actor) != "Mana" or Kit.resource_max(actor) == 0):
		ui.text(parent, "Racial Mana · %d / 10" % int(Racials.state(actor).get("mana", 0)), 14, ui.SOFT)
	for ability: Array in abilities:
		var card: VBoxContainer = ui.wood(parent, 8)
		ui.racial_ability_card(card, ability, ui.CREAM)
		var error := Racials.problem(book, actor, ability)
		var button: Button = ui.action(card, "Use " + str(ability[1]) if error.is_empty() else error, racial_picker.bind(actor, ability), true)
		button.disabled = not error.is_empty()
		ui.pin_button(card, actor, "race:" + str(ability[0]))
	if book.encounter.is_empty() and Kit.active(actor).keys().any(func(id: String) -> bool: return id in ["racial_stone", "racial_darkflight", "racial_fury"]):
		ui.dice_action(parent, "Advance 30 seconds", advance_racial_time)

func advance_racial_time() -> void:
	await Kit.tick(book, 5)
	book.save()
	refresh()

func racial_picker(actor: Dictionary, ability: Array) -> void:
	var id: String = ability[0]
	var choices: Array = {
		"escape_artist": ["Dodge Window", "Escape restraint"],
		"green_swindle": ["Deception", "Sleight of Hand"],
		"giants_blood": ["Grapple", "Shove", "Lift", "Break an object"],
		"shadow_meld": ["Stationary"],
		"calm_wolf": ["Change visage", "Provoked"],
	}.get(id, [])
	var candidates: Array = []
	if id in ["haymaker", "war_stomp"]:
		candidates = book.party.filter(func(target: Dictionary) -> bool: return Kit.is_enemy(actor, target) and int(target.hp) > 0)
	elif id == "mana_thirst":
		candidates = book.party.filter(func(target: Dictionary) -> bool: return not is_same(actor, target) and int(target.hp) > 0 and Kit.resource(target) == "Mana" and Kit.resource_max(target) > 0)
	elif id in ["forsaken_will", "skinwalker"]:
		candidates = book.party.filter(func(target: Dictionary) -> bool: return not is_same(actor, target) and Racials.corpse(target, id == "skinwalker"))
	var needs_target := id in ["haymaker", "mana_thirst", "war_stomp", "forsaken_will", "skinwalker"]
	if needs_target and candidates.is_empty():
		book.notice = "Add an eligible corpse to the roster." if id in ["forsaken_will", "skinwalker"] else "Add an eligible living target to the roster."
		refresh()
		return
	var confirms := id in ["endurance", "dead_endurance", "shadow_meld", "skinwalker", "war_stomp"]
	if not needs_target and choices.is_empty() and not confirms:
		await ui.run_dice_action(resolve_racial.bind(actor, ability, "", []))
		return
	var popup := ConfirmationDialog.new()
	popup.title = ability[1]
	popup.ok_button_text = "Use ability"
	var panel: VBoxContainer = ui.column(popup, 6)
	var selected: Array = []
	var option := [""]
	if id in ["endurance", "dead_endurance"]:
		var last: Dictionary = Racials.state(actor).last_check
		ui.text(panel, "Confirm that your last check failed. %s · total %d" % [last.label, last.total], 15)
	if id == "shadow_meld":
		ui.text(panel, "Confirm that you are completely stationary.", 15)
	if id == "skinwalker":
		ui.text(panel, "Confirm 12 hours of downtime and the destruction of your previous body.", 15)
	if not choices.is_empty():
		option[0] = choices[0]
		if choices.size() > 1:
			ui.select_option(panel, choices, 0, func(index: int) -> void: option[0] = choices[index])
	if id == "war_stomp":
		ui.text(panel, "Select every opponent within %d ft." % (5 * Racials.score(book, actor)), 15)
		var list := ScrollContainer.new()
		list.custom_minimum_size.y = mini(210, candidates.size() * 36)
		panel.add_child(list)
		var targets: VBoxContainer = ui.column(list, 3)
		for foe: Dictionary in candidates:
			var choice := CheckBox.new()
			choice.text = foe.name
			targets.add_child(choice)
			choice.toggled.connect(func(on: bool) -> void:
				if on:
					selected.append(foe)
				else:
					selected.erase(foe))
	elif needs_target:
		selected.append(candidates[0])
		ui.select_option(panel, candidates.map(func(target: Dictionary) -> String: return target.name), 0,
			func(index: int) -> void: selected[0] = candidates[index])
	popup.confirmed.connect(func() -> void:
		popup.queue_free()
		ui.run_dice_action(resolve_racial.bind(actor, ability, option[0], selected)))
	popup.canceled.connect(popup.queue_free)
	ui.add_child(popup)
	popup.popup_centered(Vector2i(mini(int(ui.size.x) - 26, 430), 130))

func resolve_racial(actor: Dictionary, ability: Array, choice: String, targets: Array) -> void:
	book.notice = await Racials.use_ability(book, actor, ability, choice, targets)
	refresh()

func proficient(actor: Dictionary, skill: String) -> bool:
	if not Rules.SKILL_STATS.has(skill):
		return false
	if actor.get("racial_skill", "") == skill:
		return true
	for origin in actor.backgrounds:
		if skill.to_lower() in str(origin.get("proficiency", "")).to_lower().split(" and "):
			return true
	return false

func stat_roll(actor: Dictionary, stat: String, label: String = "", mode: int = -1) -> void:
	var modifier: int = book.effective_stat(actor, stat) + Kit.d20_bonus(actor, Rules.SKILL_STATS.get(stat, stat))
	var selected := Kit.roll_mode_for(actor, stat if label.is_empty() else label, roll_mode if mode < 0 else mode)
	if selected == 0 and proficient(actor, stat):
		selected = 1
	var actual_mode: int = book.rules.mode_override if book.rules.mode_override >= 0 else selected
	var result: Dictionary = await book.rules.check(modifier, selected)
	Racials.remember_check(actor, stat if label.is_empty() else label, modifier, actual_mode, result)
	report("%s · %s · d20 (%s) %+d = %d" % [actor.name, stat if label.is_empty() else label, roll_text(result), modifier, result.total], result)

func signature_roll(actor: Dictionary) -> void:
	if actor.signature_used or actor.signature.strip_edges().is_empty():
		book.notice = "Name your signature skill before using it."
		refresh()
		return
	actor.signature_used = true
	await stat_roll(actor, Rules.STATS[stat_choice], actor.signature, 1)

func plain_die(die: int) -> void:
	var result: Dictionary = (await book.rules.check(0, 0, die))
	var faces := " (%s)" % roll_text(result) if result.rolls.size() > 1 else ""
	report("d%d%s = %d" % [die, faces, result.total], result)

func defenses(parent: VBoxContainer, actor: Dictionary) -> void:
	ui.text(parent, "Defend against a hit", 23, ui.GOLD, true)
	var armor: Dictionary = book.armor_pool(actor, book.actor_by_id(incoming_attacker))
	var summary: HFlowContainer = ui.flow(parent, 8)
	var total: Label = ui.text(summary, "Armor total  ·  " + str(armor.formula), 18, ui.CREAM, true)
	total.name = "ArmorTotal"
	total.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	total.size_flags_vertical = Control.SIZE_FILL
	if not armor.sources.is_empty():
		ui.action(summary, "Armor details", armor_details.bind(armor))
	var incoming_line: HBoxContainer = ui.row(parent)
	var damage: SpinBox = control_number(incoming_line, "", incoming, 1, 10000, func(value: int) -> void: incoming = value)
	var band: Label = ui.text(incoming_line, "", 14, ui.SOFT)
	var strip := Control.new()
	strip.custom_minimum_size.y = 22
	strip.tooltip_text = "The 20 faces of the dodge die, with successful faces highlighted."
	parent.add_child(strip)
	strip.draw.connect(func() -> void:
		var limits := Racials.dodge_window(actor, book.effective_stat(actor, "Agility"), incoming)
		var step := strip.size.x / 20.0
		for index in range(20):
			var within := index + 1 >= limits.x and index + 1 <= limits.y
			var at := Vector2((float(index) + 0.5) * step, 11)
			strip.draw_circle(at, minf(6.5, step * 0.39), ui.GOLD if within else Color("#684624"))
			strip.draw_circle(at, minf(4.5, step * 0.28), ui.GREEN if within else Color("#27180f")))
	var set_band := func() -> void:
		var limits := Racials.dodge_window(actor, book.effective_stat(actor, "Agility"), incoming)
		band.text = "Dodge %d–%d" % [limits.x, limits.y]
		strip.queue_redraw()
	band.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	damage.value_changed.connect(func(_n: float) -> void: set_band.call())
	set_band.call()
	var crit := CheckButton.new()
	crit.text = "Incoming critical"
	crit.button_pressed = incoming_critical
	parent.add_child(crit)
	crit.toggled.connect(func(value: bool) -> void: incoming_critical = value)
	var attackers: Array = book.party.filter(func(other: Dictionary) -> bool: return Kit.is_enemy(actor, other))
	if not attackers.is_empty():
		var names := ["Unknown attacker"] + attackers.map(func(other): return other.name)
		var ids := [""] + attackers.map(func(other): return other.identity)
		ui.select_option(parent, names, maxi(0, ids.find(incoming_attacker)), func(index: int) -> void:
			incoming_attacker = ids[index]
			refresh())
		var melee := CheckButton.new()
		melee.text = "Melee hit"
		melee.button_pressed = incoming_melee
		parent.add_child(melee)
		melee.toggled.connect(func(value: bool) -> void: incoming_melee = value)
	var actions: HFlowContainer = ui.flow(parent, 5)
	var fallen: bool = actor.door.failures >= 3
	ui.dice_action(actions, "Preview dodge", preview_dodge.bind(actor))
	ui.dice_action(actions, "Roll dodge & apply hit", take_hit.bind(actor, "Dodge"), true).disabled = fallen
	ui.dice_action(actions, "Apply armor reduction" if armor.dice.is_empty() else "Roll Armor", take_hit.bind(actor, "Armor")).disabled = fallen or armor.formula == "0"
	ui.action(actions, "Take full hit", take_hit.bind(actor, "None")).disabled = fallen
	if can_undo_defense(actor):
		ui.action(actions, "Undo last hit", undo_defense.bind(actor))

func preview_dodge(actor: Dictionary) -> void:
	var band := Racials.dodge_window(actor, book.effective_stat(actor, "Agility"), incoming)
	var roll: Dictionary = (await book.rules.check(0, roll_mode))
	var raw := int(roll.raw) + Kit.dodge_bonus(actor, book.actor_by_id(incoming_attacker), false)
	var verdict := "critical bypass" if incoming_critical else "would dodge" if raw >= band.x and raw <= band.y else "would be hit"
	book.notice = "Dodge preview · %d vs %d–%d · %s" % [raw, band.x, band.y, verdict]
	refresh()

func can_undo_defense(actor: Dictionary) -> bool:
	return last_defense.get("actor") == actor.identity and book.party == last_defense.get("after") and book.roll_log == last_defense.get("log")

func undo_defense(actor: Dictionary) -> void:
	if not can_undo_defense(actor):
		return
	book.party = last_defense.before
	book.roll_log = last_defense.previous_log
	last_defense.clear()
	book.notice = "Last hit undone."
	book.save()
	refresh()

func armor_details(armor: Dictionary) -> void:
	var details := AcceptDialog.new()
	details.title = "Armor total  ·  " + str(armor.formula)
	details.dialog_text = "\n".join(armor.sources)
	details.dialog_autowrap = true
	details.confirmed.connect(details.queue_free)
	details.canceled.connect(details.queue_free)
	ui.add_child(details)
	details.popup_centered(Vector2i(mini(int(ui.size.x) - 28, 395), 140))

func take_hit(actor: Dictionary, defense: String) -> void:
	if int(actor.door.failures) >= 3:
		return
	var before: Array = book.party.duplicate(true)
	var previous_log: Array = book.roll_log.duplicate(true)
	Racials.provoke(actor)
	var applied := incoming
	var attacker: Dictionary = book.actor_by_id(incoming_attacker)
	var result_text := "unmitigated"
	var dodged := false
	if incoming_critical:
		result_text = "critical bypass"
	elif defense == "Dodge":
		var band := Racials.dodge_window(actor, book.effective_stat(actor, "Agility"), incoming)
		var raw: int = (await book.rules.check(0, roll_mode)).raw + Kit.dodge_bonus(actor, attacker)
		Kit.active(actor).erase("racial_dodge")
		Kit.consume_defense(actor, false)
		if raw >= band.x and raw <= band.y:
			dodged = true
			applied = 0
		result_text = "dodge %d vs %d–%d" % [raw, band.x, band.y]
	elif defense == "Armor":
		var armor := (await roll_armor(actor, attacker))
		Kit.consume_defense(actor, true)
		actor.temporary.erase("decoy")
		applied = maxi(0, applied - maxi(0, int(armor.total)))
		result_text = "armor %s" % armor.text
	if actor.get("class") == "Rogue" and dodged and incoming_melee and not attacker.is_empty():
		Kit.effect(actor, "riposte_ready", "Riposte ready", {"enemy": attacker.identity})
	if actor.get("class") == "Bard" and applied < incoming:
		Kit.state(actor).react = true
	if not dodged:
		var resolved := Kit.deal(book, actor, applied, attacker, true)
		if defense != "Armor" or incoming_critical:
			Kit.consume_charge(actor, "twirl")
		applied = resolved
	if not dodged:
		Kit.hit_received(book, actor, attacker, incoming_melee, applied)
	report("%s takes %d / %d · %s" % [actor.name, applied, incoming, result_text])
	last_defense = {"actor": actor.identity, "before": before, "after": book.party.duplicate(true),
		"previous_log": previous_log, "log": book.roll_log.duplicate(true)}

func roll_armor(actor: Dictionary, attacker: Dictionary = {}) -> Dictionary:
	var pool: Dictionary = book.armor_pool(actor, attacker)
	var total: int = pool.flat
	var rolls := PackedStringArray()
	var sides: Array = pool.dice.keys()
	sides.sort()
	sides.reverse()
	for die: int in sides:
		for index in range(int(pool.dice[die])):
			var amount: int = (await book.rules.dice_roll(die)).total
			rolls.append(str(amount))
			total += amount
	if int(pool.flat) > 0:
		rolls.append(str(pool.flat))
	var detail := " (%s = %d)" % [" + ".join(rolls), total] if not pool.dice.is_empty() else ""
	return {"total": total, "text": pool.formula + detail}

func equipped_actions(parent: VBoxContainer, actor: Dictionary) -> void:
	ui.text(parent, "Readied gear & abilities", 24, ui.GOLD, true)
	var line: HFlowContainer = ui.flow(parent)
	var unarmed := {"name": "Unarmed", "damage": 4}
	if actor.get("class") in ["Mage", "Warrior", "Druid", "Rogue"]:
		ui.dice_action(line, "Unarmed d4", ui.class_weapon_picker.bind(actor, unarmed), true)
	else:
		ui.dice_action(line, "Unarmed d4", roll_item.bind(actor, unarmed, ""), true)
	if Kit.natural_weapon(actor):
		var claws := Kit.natural_profile(actor)
		ui.dice_action(line, claws.name + " · d6", ui.class_weapon_picker.bind(actor, claws), true)
	for slot in actor.equip:
		var id: String = actor.equip[slot]
		var details: Dictionary = book.items.get(id, {})
		if int(details.get("damage", 0)) > 0:
			var action_row: HFlowContainer = ui.flow(parent, 5)
			ui.text(action_row, "d%d" % book.item_dice(details, actor).x, 16, ui.GOLD)
			if Kit.resource_max(actor) > 0 and (int(details.get("type", 0)) in [13, 17, 21, 22] or actor.get("class") in ["Mage", "Warrior", "Druid", "Rogue"]):
				ui.dice_action(action_row, details.name, ui.class_weapon_picker.bind(actor, details))
			else:
				ui.dice_action(action_row, details.name, roll_item.bind(actor, details, id))
			if int(details.get("type", 0)) in [13, 17, 21, 22]:
				ui.dice_action(action_row, "Throw", throw_weapon.bind(actor, details, slot))
	for stack: Dictionary in actor.bag:
		var item: Dictionary = book.items.get(stack.id, {})
		if item.get("category") in ["Spell", "Engineering", "Skill"]:
			power_row(parent, actor, item, stack.id)

func power_row(parent: Node, actor: Dictionary, item: Dictionary, id: String) -> void:
	var line: HFlowContainer = ui.flow(parent, 5)
	var requirement := int(item.get("statReq", 0))
	ui.dice_action(line, item.name, roll_item.bind(actor, item, id)).disabled = book.effective_stat(actor, item.stat) < requirement
	var description := Rules.formula(item.get("description", ""), book.effective_stat(actor, item.stat))
	ui.text(parent, description, 13, ui.SOFT)

func roll_item(actor: Dictionary, item: Dictionary, id: String) -> void:
	if not id.is_empty() and not book.Equipment.supply(item).is_empty() and actor == book.hero():
		var stack: int = actor.bag.find_custom(func(entry: Dictionary) -> bool: return entry.id == id)
		if stack >= 0:
			await ui.use_supply_at(stack)
			return
	var stat: String = item.get("stat", "Strength")
	var gate: String = book.item_gate(actor, item) if actor.has("equip") else ""
	if not gate.is_empty():
		book.notice = gate
		refresh()
		return
	var die: Vector2i = book.item_dice(item, actor)
	if die.x < 2:
		var level: int = book.effective_stat(actor, stat)
		report("%s · %s. %s%s" % [actor.name, item.name, Rules.formula(item.get("description", ""), level + Kit.spell_outcome(book, actor)), Kit.finish_spell(book)])
		return
	var reduction := int(item.get("armor", 0)) > 0
	var healing: bool = str(item.get("description", "")).to_lower().contains("heals ")
	var explosive: bool = not reduction and not healing and not book.Equipment.is_weapon(item)
	var result: Dictionary = (await book.rules.dice_roll(die.x, die.y, explosive, actor.get("heroic", true), item.get("noFumble", false), item.get("alwaysCrit", false)))
	var base := int(result.total) + Kit.spell_outcome(book, actor)
	result.total = base if reduction or healing else Racials.outgoing(book, actor, base)
	report("%s · %s · %dd%d (%s) = %d%s%s" % [actor.name, item.name, die.y, die.x, Rules.dice_text(result.groups), result.total,
		" reduction" if reduction else " healing" if healing else " " + str(item.get("damageType", "Physical")), Kit.finish_spell(book)], result)

func throw_weapon(actor: Dictionary, weapon: Dictionary, slot: String) -> void:
	var mode: int = book.rules.mode_override
	var resolve_throw := func() -> void:
		var gate: String = book.item_gate(actor, weapon)
		if not gate.is_empty():
			book.notice = gate
			refresh()
			return
		actor.equip.erase(slot)
		actor.hp = mini(int(actor.hp), book.max_health(actor))
		await roll_item(actor, weapon, "")
	confirm("Throw %s? The weapon leaves your equipment until retrieved." % weapon.name, func() -> void:
		ui.run_dice_action(resolve_throw, mode))

func history_panel(parent: VBoxContainer) -> void:
	var actions: HFlowContainer = ui.flow(parent, 5)
	ui.text(actions, "Roll history", 22, ui.GOLD, true)
	ui.action(actions, "Clear", func() -> void:
		book.roll_log.clear()
		book.save()
		refresh())
	if book.roll_log.is_empty():
		ui.text(parent, "Rolls appear here.", 14, ui.SOFT)
	for index in range(mini(book.roll_log.size(), 8)):
		var row: Dictionary = book.roll_log[index]
		var prefix := "Critical · " if row.crit else "Fumble · " if row.fumble else ""
		ui.text(parent, prefix + str(row.text), 14, ui.BLUE if row.crit else Color("#ffac98") if row.fumble else ui.CREAM)

func report(message: String, result: Dictionary = {}) -> void:
	book.log_roll(message, result)
	book.notice = ("Critical · " if result.get("crit", false) else "Fumble · " if result.get("fumble", false) else "") + message
	refresh()

func backgrounds(parent: VBoxContainer, actor: Dictionary) -> void:
	ui.text(parent, "Backgrounds", 20, ui.GOLD, true)
	var labels: Array = ["Choose a background"]
	for row: Array in Rules.BACKGROUNDS:
		labels.append(row[0])
	for slot in range(2 if actor.race == "Human" else 1):
		var background: Dictionary = actor.backgrounds[slot]
		var selected := maxi(0, labels.find("Custom" if background.get("custom", false) else background.get("name", "")))
		if slot == 1:
			ui.text(parent, "Human second background", 14, ui.SOFT)
		ui.select_option(parent, labels, selected, func(index: int) -> void:
			if index > 0:
				await book.choose_background(actor, slot, index - 1)
				refresh())
		if background.get("custom", false):
			entry(parent, "Background name", background, "name")
			entry(parent, "Proficiency", background, "proficiency")
			if slot not in actor.background_paid:
				setting(parent, "Starting silver dice (d6)", background, "dice", 0, 12)
				ui.dice_action(parent, "Roll starting silver", func() -> void:
					await book.grant_background(actor, slot)
					refresh())
		elif not background.is_empty():
			ui.text(parent, background.proficiency, 14, ui.SOFT)
			if background.kit.size() > 0:
				ui.text(parent, "Kit · " + ", ".join(background.kit), 13, ui.SOFT)

func progression(parent: VBoxContainer, actor: Dictionary) -> void:
	ui.text(parent, "Advancement & purse", 23, ui.GOLD, true)
	if actor.has("legacy_stats"):
		ui.text(parent, "Before the 25-point revision · " + str(actor.legacy_stats), 14, ui.SOFT)
	ui.text(parent, "%d unspent milestones   ·   %s" % [actor.milestones, book.coin_text(actor.coin)], 15, ui.SOFT)
	var line: HFlowContainer = ui.flow(parent, 5)
	if book.table_mode:
		ui.action(line, "Award milestone", func() -> void:
			book.grant_milestone()
			refresh(), true).disabled = Equipment.total_points(actor) + int(actor.milestones) >= 25
	for stat: String in Rules.STATS:
		var button: Button = ui.action(line, "+1 " + stat, func() -> void:
			book.train(stat)
			refresh())
		button.disabled = not book.can_train(actor, stat)
	var money: HBoxContainer = ui.row(parent, 5)
	var amount: SpinBox = control_number(money, "", 1, 1, 10000000, func(_value: int) -> void: pass)
	ui.action(money, "+ Copper", change_coin.bind(actor, amount, 1))
	ui.action(money, "− Copper", change_coin.bind(actor, amount, -1))

func change_coin(actor: Dictionary, field: SpinBox, direction: int) -> void:
	actor.coin = maxi(0, int(actor.coin) + direction * int(field.value))
	book.save()
	refresh()

func custom_actor(parent: VBoxContainer, actor: Dictionary) -> void:
	ui.rule(parent)
	ui.text(parent, "Creature setup", 22, ui.GOLD, true)
	entry(parent, "Ancestry name", actor, "race")
	entry(parent, "Ancestry feature", actor, "feature")
	setting(parent, "Movement in feet", actor, "move", 0, 500)
	setting(parent, "Racial healing die", actor, "healing_die", 0, 20)
	if actor.kind == "Opponent":
		control_number(parent, "Maximum HP (0 = automatic)", actor.boss_health, 0, 100, func(value: int) -> void:
			var healthy: bool = int(actor.hp) == book.max_health(actor)
			actor.boss_health = value
			var maximum: int = book.max_health(actor)
			actor.hp = maximum if healthy else mini(int(actor.hp), maximum)
			book.save())
	control_number(parent, "Racial health bonus", actor.ancestry_hp, 0, 100, func(value: int) -> void:
		var change := value - int(actor.ancestry_hp)
		actor.ancestry_hp = value
		if actor.hp > 0:
			Rules.adjust_hp(actor, change, book.max_health(actor))
		book.save())
	var heroic := CheckButton.new()
	heroic.text = "Named / heroic combatant"
	heroic.button_pressed = actor.heroic
	parent.add_child(heroic)
	heroic.toggled.connect(func(value: bool) -> void:
		actor.heroic = value
		book.save())
	for stat: String in Rules.STATS:
		control_number(parent, stat, actor.stats[stat], 0, book.stat_ceiling(actor, stat), func(value: int) -> void:
			var ceiling: int = book.training_budget(actor)
			for other in Rules.STATS:
				if other != stat:
					ceiling -= int(actor.stats[other])
			var changed := mini(value, maxi(0, ceiling))
			actor.stats[stat] = changed
			actor.hp = mini(int(actor.hp), book.max_health(actor))
			book.save())

func turn_tracker(parent: VBoxContainer) -> void:
	ui.text(parent, "Initiative & turns", 23, ui.GOLD, true)
	if book.party.is_empty():
		ui.text(parent, "Add combatants to begin.", 14, ui.SOFT)
		return
	if book.encounter.is_empty():
		var starts: HFlowContainer = ui.flow(parent, 5)
		ui.dice_action(starts, "Active combatant opens", start_combat.bind(false), true)
		ui.dice_action(starts, "Both sides roll", start_combat.bind(true))
		return
	var actor: Dictionary = book.turn_actor()
	var encounter: Dictionary = book.encounter
	if actor.is_empty():
		ui.action(parent, "Clear encounter", finish_combat)
		return
	var actions := maxi(0, Kit.action_limit(actor) - int(encounter.get("class_ap_loss", 0)))
	ui.text(parent, "Round %d · %s · %d of %d actions left" % [encounter.round, actor.name, maxi(0, actions - int(encounter.spent)), actions], 17, ui.GOLD)
	var steps: HFlowContainer = ui.flow(parent, 5)
	ui.action(steps, "Spend an action", spend_action).disabled = not Kit.ap_error(book, actor, 1).is_empty()
	ui.dice_action(steps, "Next turn", next_turn, true)
	ui.action(steps, "End encounter", finish_combat)
	var order := PackedStringArray()
	for token: Dictionary in encounter.entries:
		var member: Dictionary = book.actor_by_id(token.id)
		if not member.is_empty():
			order.append(member.name + (" (%d)" % token.initiative if token.initiative >= 0 else ""))
	ui.text(parent, "  /  ".join(order), 14, ui.SOFT)

func start_combat(groups: bool) -> void:
	var actor: Dictionary = book.hero()
	await book.start_encounter("Opponents" if actor.kind == "Opponent" else "Party", actor.identity, groups)
	refresh()

func next_turn() -> void:
	await book.next_turn()
	refresh()

func spend_action() -> void:
	var actor: Dictionary = book.turn_actor()
	if not Kit.ap_error(book, actor, 1).is_empty():
		return
	Kit.spend_ap(book, 1)
	book.save()
	refresh()

func finish_combat() -> void:
	for actor: Dictionary in book.party:
		Kit.combat_reset(actor, true)
		Racials.reset(book, actor, "combat")
	book.encounter = {}
	book.save()
	refresh()

func rulebook(parent: VBoxContainer) -> void:
	for title in RULEBOOK:
		var parchment: VBoxContainer = ui.paper(parent)
		ui.text(parchment, title, 26, ui.INK, true)
		for line: String in RULEBOOK[title]:
			ui.text(parchment, line, 15, ui.INK)

func open_training() -> void:
	at_trainer = true
	trainer_zone = ui.zone_id
	ui.go("Pack")
	ui.inventory_mode = "Training"
	category = CATEGORIES.find("Skill")
	library_page = 0
	selected_id = ""
	editing = false

func library(parent: VBoxContainer, actor: Dictionary) -> void:
	var sections: Array = ui.half(parent)
	var directory: VBoxContainer = ui.wood(sections[0])
	var training: bool = ui.inventory_mode == "Training"
	at_trainer = training and book.location == trainer_zone
	ui.text(directory, "Trainer" if training else "Warcraft item library", 24, ui.GOLD, true)
	if training:
		ui.text(directory, "At a trainer · 100 silver per skill tier", 14, ui.SOFT)
	var sources: HFlowContainer = ui.flow(directory)
	if not training:
		ui.select_option(sources, ["Warcraft items", "Carried Warcraft items"], maxi(0, source - 1), func(index: int) -> void:
			source = index + 1
			selected_id = ""
			library_page = 0
			refresh())
	if training:
		ui.select_option(sources, CATEGORIES, category, func(index: int) -> void:
			category = index
			library_page = 0
			refresh())
	else:
		var groups := ["All item groups", "Mounts", "Companions", "Profession Tools", "Travel Gear"] + Equipment.ITEM_GROUPS
		catalog_picker(sources, groups, catalog_group, func(value: String) -> void:
			catalog_group = value
			catalog_type = "All subtypes")
		var subtypes := filter_types()
		if subtypes.size() > 1:
			catalog_picker(sources, subtypes, catalog_type, func(value: String) -> void: catalog_type = value)
		var conditions: HFlowContainer = ui.flow(directory, 5)
		catalog_picker(conditions, ["Any requirement", "Usable by this character", "No point requirement",
			"Strength", "Intellect", "Spirit", "Agility"], gate_filter, func(value: String) -> void: gate_filter = value)
		ui.text(conditions, "Maximum required points", 14, ui.SOFT)
		var limit := SpinBox.new()
		limit.min_value = 0
		limit.max_value = 25
		limit.value = point_limit
		limit.custom_minimum_size.x = 76
		conditions.add_child(limit)
		limit.value_changed.connect(func(value: float) -> void:
			point_limit = int(value)
			library_page = 0
			fill_library(results, actor))
	var find: LineEdit = ui.field(directory, "Search names", search)
	find.text_changed.connect(func(value: String) -> void:
		search = value
		library_page = 0
		fill_library(results, actor))
	var results_card: VBoxContainer = ui.column(directory, 4)
	results = results_card
	fill_library(results_card, actor)
	var detail: VBoxContainer = ui.wood(sections[1])
	if training and editing:
		item_editor(detail, selected_id)
	elif book.items.has(selected_id) and (training or is_warcraft_library_item(selected_id, book.items[selected_id])):
		library_details(detail, actor, selected_id)
	else:
		ui.text(detail, "Select an entry to inspect its rolls, requirements, and effects.", 16, ui.SOFT)

func catalog_picker(parent: Container, options: Array, current: String, callback: Callable) -> void:
	ui.select_option(parent, options, maxi(0, options.find(current)), func(index: int) -> void:
		callback.call(options[index])
		library_page = 0
		selected_id = ""
		refresh())

func filter_types() -> Array:
	var options := ["All subtypes"]
	match catalog_group:
		"Gear":
			options += ["Cloth", "Leather", "Mail", "Plate"] + Equipment.GEAR_TYPES.filter(func(label): return not label.is_empty())
		"Weapons": options += Equipment.WEAPON_TYPES
		"Bags": options += Equipment.BAG_TYPES
		"Consumables": options += ["Drinking Potions", "Splash Potions"] + Equipment.CONSUMABLE_TYPES.slice(0, 8)
		"Recipes": options += Equipment.RECIPE_TYPES
		"Trade Goods": options += Equipment.TRADE_TYPES.slice(0, 11) + Equipment.TRADE_TYPES.slice(12)
		"Mounts": options += Equipment.MOUNT_TYPES
	return options

func matches_item_filters(item: Dictionary, actor: Dictionary) -> bool:
	var group := Equipment.catalog_group(item)
	var profession_tool := catalog_group == "Profession Tools" and group == "Weapons" and int(item.get("subclass", -1)) in [14, 20]
	if catalog_group != "All item groups" and catalog_group != group and not profession_tool:
		return false
	if catalog_type != "All subtypes" and not catalog_type in Equipment.catalog_types(item):
		return false
	if int(item.get("points_required", 0)) > point_limit:
		return false
	match gate_filter:
		"Usable by this character":
			return book.item_gate(actor, item).is_empty() and Equipment.restriction(actor, item).is_empty()
		"No point requirement": return int(item.get("points_required", 0)) == 0 and int(item.get("statReq", 0)) == 0
		"Strength", "Intellect", "Spirit", "Agility":
			return item.get("gate_stat", "") == gate_filter or int(item.get("statReq", 0)) > 0 and item.get("stat", "") == gate_filter
	return true

var results: VBoxContainer
var test_word := RegEx.create_from_string(r"(?i)(?<![\p{L}\p{N}])test(?![\p{L}\p{N}])")

func is_warcraft_library_item(id: String, item: Dictionary) -> bool:
	return (id.is_valid_int() or id.begins_with("wa-")) and not item.is_empty() and test_word.search(str(item.name)) == null

func fill_library(output: VBoxContainer, actor: Dictionary) -> void:
	ui.clear_group(output)
	var ids: Array = []
	var training: bool = ui.inventory_mode == "Training"
	if training:
		ids = book.seed_items.keys() + book.imported_items.keys()
	elif source == 2:
		for stack: Dictionary in actor.bag:
			if stack.id not in ids:
				ids.append(stack.id)
		for id in actor.get("equip", {}).values():
			if id not in ids:
				ids.append(id)
	else:
		ids = book.items.keys()
	var filtered := {}
	var term := search.strip_edges().to_lower()
	for id: String in ids:
		var item: Dictionary = book.items.get(id, {})
		if item.is_empty() or (not training and not is_warcraft_library_item(id, item)) or (training and item_category(item) != "Skill"):
			continue
		if training and category > 0 and item_category(item) != CATEGORIES[category]:
			continue
		if not training and not matches_item_filters(item, actor):
			continue
		if not term.is_empty() and not str(item.name).to_lower().contains(term):
			continue
		var key: String = item.name
		if training:
			for tier in ["Poor", "Standard", "Excellent", "Custom"]:
				if key.ends_with(" (" + tier + ")"):
					key = key.trim_suffix(" (" + tier + ")")
					break
		else:
			key += "  ·  " + id if filtered.has(key) else ""
		if not filtered.has(key):
			filtered[key] = []
		filtered[key].append(id)
	var keys := filtered.keys()
	keys.sort_custom(func(a: String, b: String) -> bool:
		var x: int = int(book.items[filtered[a][0]].get("points_required", book.items[filtered[a][0]].get("statReq", 0)))
		var y: int = int(book.items[filtered[b][0]].get("points_required", book.items[filtered[b][0]].get("statReq", 0)))
		return x < y if x != y else a.naturalnocasecmp_to(b) < 0)
	const PAGE_LENGTH = 12
	var last := maxi(0, ceili(float(keys.size()) / PAGE_LENGTH) - 1)
	library_page = mini(last, library_page)
	for key in keys.slice(library_page * PAGE_LENGTH, (library_page + 1) * PAGE_LENGTH):
		var variants: Array = filtered[key]
		var base: String = variants[0]
		for variant: String in variants:
			if book.items[variant].name.ends_with(" (Standard)") or variant == selected_id:
				base = variant
				if variant == selected_id:
					break
		var row: HBoxContainer = ui.row(output, 4)
		var button: Button = ui.action(row, key, inspect_item.bind(base), selected_id in variants)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if variants.size() > 1:
			var names: Array = []
			for id: String in variants:
				names.append(book.items[id].name.trim_prefix(key + " (").trim_suffix(")"))
			var pick: OptionButton = ui.select_option(row, names, variants.find(base), func(index: int) -> void:
				inspect_item(variants[index]))
			pick.size_flags_horizontal = Control.SIZE_SHRINK_END
			pick.custom_minimum_size.x = 88
	if keys.is_empty():
		ui.text(output, "No matching entries.", 14, ui.SOFT)
	if not training:
		ui.text(output, "%s matching items" % keys.size(), 13, ui.SOFT)
	var pages: HFlowContainer = ui.flow(output, 5)
	ui.action(pages, "Previous", change_library_page.bind(-1)).disabled = library_page <= 0
	ui.text(pages, "%d / %d" % [library_page + 1, last + 1], 14, ui.GOLD)
	ui.action(pages, "Next", change_library_page.bind(1)).disabled = library_page >= last

func item_category(item: Dictionary) -> String:
	if item.has("catalog_group"):
		return item.category
	if item.has("points_required"):
		return Equipment.catalog_group(item)
	if item.has("category"):
		return item.category
	if int(item.get("damage", 0)) > 0:
		return "Ranged" if int(item.get("type", 0)) in [15, 25, 26, 28] else "Melee"
	return "Armor" if int(item.get("armor", 0)) > 0 else "Gear"

func change_library_page(by: int) -> void:
	library_page += by
	refresh()

func inspect_item(id: String) -> void:
	selected_id = id
	editing = false
	refresh()

func library_details(parent: VBoxContainer, actor: Dictionary, id: String) -> void:
	var item: Dictionary = book.items[id]
	var cap: String = item.get("damageType", "Physical")
	var category_name := item_category(item)
	var stat: String = item.get("stat", "Agility" if category_name == "Ranged" else "Strength")
	var score: int = book.effective_stat(actor, stat)
	var dice: Vector2i = book.item_dice(item, actor)
	ui.text(parent, item.name, 25, ui.GOLD, true)
	if not is_warcraft_library_item(id, item):
		ui.text(parent, category_name + (" · " + item.alignment if item.has("alignment") else ""), 14, ui.SOFT)
	if item.has("handedness") and not str(item.handedness).is_empty():
		ui.text(parent, "Two-handed" if item.handedness == "two" else "One-handed", 14, ui.SOFT)
	if dice.x > 1:
		ui.text(parent, "%dd%d · %s" % [dice.y, dice.x, "Reduction" if int(item.get("armor", 0)) else cap], 16, ui.CREAM)
	var gate: String = book.item_gate(actor, item)
	if is_warcraft_library_item(id, item):
		ui.text(parent, "\n".join(str(ui.item_tooltip(item)).split("\n").slice(1)), 15, ui.CREAM)
	else:
		if int(item.get("statReq", 0)):
			ui.text(parent, "Requires %s %d" % [stat, item.statReq], 14, ui.GREEN if gate.is_empty() else Color("#ffae94"))
		ui.text(parent, Rules.formula(item.get("description", ""), score), 15, ui.CREAM)
	var actions: HFlowContainer = ui.flow(parent, 5)
	var owned: bool = actor.get("equip", {}).values().has(id) or actor.bag.any(func(stack: Dictionary) -> bool: return stack.id == id)
	ui.dice_action(actions, "Roll" if dice.x > 1 else "Use", roll_item.bind(actor, item, id), true).disabled = not owned or not gate.is_empty()
	if category_name == "Skill" and not owned:
		ui.action(actions, "Learn at trainer", supply.bind(actor, id, true)).disabled = not at_trainer or score < int(item.get("statReq", 0))
	if book.table_mode:
		ui.action(actions, "Grant item", supply.bind(actor, id, false))
	if item.get("hasCrystal", false):
		ui.text(parent, "Rune socket", 16, ui.GOLD, true)
		var runes: HFlowContainer = ui.flow(parent, 5)
		for index in range(Rules.RUNES.size()):
			var color_button: Button = ui.action(runes, Rules.RUNES[index], recolor.bind(id, Rules.RUNES[index]), str(item.get("crystal", "")).nocasecmp_to(Rules.RUNES[index]) == 0)
			color_button.add_theme_color_override("font_color", Color(Rules.RUNE_COLORS[index]))
			color_button.disabled = not owned
	if book.table_mode and not is_warcraft_library_item(id, item):
		ui.action(actions, "Edit entry", edit_entry.bind(id))
		if id.begins_with("fr-custom-"):
			ui.action(actions, "Delete entry", confirm.bind("Delete this library entry?", func() -> void:
				if book.erase_item(id):
					selected_id = ""
				refresh()))

func supply(actor: Dictionary, id: String, training: bool) -> void:
	book.add_library_item(actor, id, training, at_trainer and book.location == trainer_zone)
	refresh()

func recolor(id: String, color: String) -> void:
	var item: Dictionary = book.items[id].duplicate(true)
	item.crystal = color.to_lower()
	book.store_item(id, item)
	refresh()

func edit_entry(id: String) -> void:
	selected_id = id
	editing = true
	refresh()

func item_editor(parent: VBoxContainer, id: String) -> void:
	ui.text(parent, "Custom entry" if id.is_empty() else "Edit entry", 24, ui.GOLD, true)
	var draft: Dictionary = book.items.get(id, {}).duplicate(true)
	var name: LineEdit = ui.field(parent, "Name", draft.get("name", ""))
	var choices: HBoxContainer = ui.row(parent)
	var kind: OptionButton = ui.select_option(choices, Rules.CATEGORIES, maxi(0, Rules.CATEGORIES.find(draft.get("category", "Gear"))), func(_x: int) -> void: pass)
	var stat: OptionButton = ui.select_option(choices, Rules.STATS, maxi(0, Rules.STATS.find(draft.get("stat", "Strength"))), func(_x: int) -> void: pass)
	var fields := {}
	for field: Array in [["statReq", "Stat gate", 0, 10], ["die", "Die sides (0 for none)", 0, 20], ["diceCount", "Number of dice", 1, 24]]:
		fields[field[0]] = control_number(parent, field[1], int(draft.get(field[0], field[2])), 0, field[3], func(_x: int) -> void: pass)
	var modes: HBoxContainer = ui.row(parent)
	var type: OptionButton = ui.select_option(modes, ["Damage", "Reduction"], 1 if draft.get("dieType") == "reduction" else 0, func(_x: int) -> void: pass)
	var grip: OptionButton = ui.select_option(modes, ["No grip", "One-handed", "Two-handed"], ["", "one", "two"].find(draft.get("handedness", "")), func(_x: int) -> void: pass)
	var damage: OptionButton = ui.select_option(parent, Rules.DAMAGE_TYPES, maxi(0, Rules.DAMAGE_TYPES.find(draft.get("damageType", "Physical"))), func(_x: int) -> void: pass)
	var desc := TextEdit.new()
	desc.text = draft.get("description", "")
	desc.placeholder_text = "Effect text and stat formulas"
	desc.custom_minimum_size.y = 96
	parent.add_child(desc)
	ui.action(parent, "Save entry", func() -> void:
		if name.text.strip_edges().is_empty():
			return
		for key in fields:
			draft[key] = int(fields[key].value)
		var derived := ["type", "class", "armor", "damage"]
		for field in derived:
			draft.erase(field)
		draft.name = name.text.strip_edges()
		draft.description = desc.text
		draft.category = Rules.CATEGORIES[kind.selected]
		draft.stat = Rules.STATS[stat.selected]
		draft.dieType = "damage" if type.selected == 0 else "reduction"
		draft.handedness = ["", "one", "two"][grip.selected]
		draft.damageType = Rules.DAMAGE_TYPES[damage.selected]
		var key: String = id if not id.is_empty() else book.make_id("fr-custom")
		book.store_item(key, draft)
		inspect_item(key), true)
	ui.action(parent, "Cancel", inspect_item.bind(id))

func transfer_picker(parent: Node, actor: Dictionary, index: int, slot: String = "") -> void:
	var targets: Array = book.transfers(actor)
	if targets.is_empty():
		return
	var labels: Array = ["Choose a recipient"]
	for destination: Dictionary in targets:
		labels.append(destination.name)
	var flow: HBoxContainer = ui.row(parent, 6)
	var select: OptionButton = ui.select_option(flow, labels, 0, func(_index: int) -> void: pass)
	ui.action(flow, "Transfer", func() -> void:
		if select.selected <= 0:
			return
		var quantity := 1 if not slot.is_empty() else int(actor.bag[index].qty)
		if book.transfer(actor, index, targets[select.selected - 1], quantity, slot):
			ui.selected_stack = -1
			ui.selected_slot = ""
		refresh())

func archive(parent: VBoxContainer) -> void:
	var records: VBoxContainer = ui.wood(parent)
	ui.heading(records, "Campaign archive", "Export your party, quests, and gear. Import a Warcraft Adventures archive or a FourRunner tracker export.")
	var options: HFlowContainer = ui.flow(records, 5)
	ui.action(options, "Copy archive", func() -> void:
		DisplayServer.clipboard_set(Exchange.markdown(book))
		book.notice = "Campaign copied to the clipboard."
		refresh(), true)
	ui.action(options, "Save Markdown file", save_archive)
	var field := TextEdit.new()
	field.placeholder_text = "Paste Markdown or JSON, or open an export file."
	field.text = archive_source
	field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	field.custom_minimum_size.y = 180
	records.add_child(field)
	field.text_changed.connect(func() -> void: archive_source = field.text)
	var imports: HFlowContainer = ui.flow(records, 5)
	ui.action(imports, "Open file", read_archive_file)
	ui.action(imports, "Import campaign", import_archive, true)

func save_archive() -> void:
	var data := Exchange.markdown(book)
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(data.to_utf8_buffer(), "Warcraft Adventures.md", "text/markdown")
		return
	var chooser := FileDialog.new()
	chooser.title = "Save campaign archive"
	chooser.access = FileDialog.ACCESS_FILESYSTEM
	chooser.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	chooser.filters = PackedStringArray(["*.md ; Markdown archive"])
	chooser.current_file = "Warcraft Adventures.md"
	ui.add_child(chooser)
	chooser.file_selected.connect(func(path: String) -> void:
		var file := FileAccess.open(path, FileAccess.WRITE)
		book.notice = "Campaign exported." if file else "The archive could not be written."
		if file:
			file.store_string(data)
		chooser.queue_free()
		refresh())
	chooser.canceled.connect(chooser.queue_free)
	chooser.popup_centered_ratio(0.82)

func read_archive_file() -> void:
	if OS.has_feature("web"):
		var window := JavaScriptBridge.get_interface("window")
		var doc = window.document
		var dialog = doc.createElement("dialog")
		dialog.setAttribute("aria-label", "Open campaign archive")
		dialog.style.cssText = "color:#fff1d2;background:#321d12;border:2px solid #c69451;border-radius:8px;padding:22px;max-width:85vw;font:16px system-ui"
		var label = doc.createElement("label")
		label.textContent = "Choose a Warcraft Adventures or FourRunner archive"
		dialog.appendChild(label)
		var picker = window.document.createElement("input")
		picker.type = "file"
		picker.accept = ".md,.json,.txt"
		picker.style.cssText = "display:block;max-width:100%;margin:16px 0;color:inherit"
		label.appendChild(picker)
		var close = doc.createElement("button")
		close.textContent = "Cancel"
		dialog.appendChild(close)
		web_reader = JavaScriptBridge.create_callback(func(_args: Array) -> void:
			var files = picker.files
			if files.length > 0:
				var reader = JavaScriptBridge.create_object("FileReader")
				web_reader = JavaScriptBridge.create_callback(func(_complete: Array) -> void:
					archive_source = str(reader.result)
					refresh())
				reader.onload = web_reader
				reader.readAsText(files.item(0))
				dialog.close()
				dialog.remove())
		web_cancel = JavaScriptBridge.create_callback(func(_args: Array) -> void:
			dialog.close()
			dialog.remove())
		picker.onchange = web_reader
		close.onclick = web_cancel
		dialog.oncancel = web_cancel
		doc.body.appendChild(dialog)
		dialog.showModal()
		return
	var chooser := FileDialog.new()
	chooser.title = "Open campaign archive"
	chooser.access = FileDialog.ACCESS_FILESYSTEM
	chooser.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	chooser.filters = PackedStringArray(["*.md,*.json,*.txt ; Campaign exports"])
	ui.add_child(chooser)
	chooser.file_selected.connect(func(path: String) -> void:
		archive_source = FileAccess.get_file_as_string(path)
		chooser.queue_free()
		refresh())
	chooser.canceled.connect(chooser.queue_free)
	chooser.popup_centered_ratio(0.82)

var web_reader: JavaScriptObject
var web_cancel: JavaScriptObject

func import_archive() -> void:
	var data := Exchange.read(archive_source)
	if data.get("format") == "warcraft-adventures":
		if int(data.get("version", 0)) != 1 or not data.get("campaign") is Dictionary or not Exchange.valid_campaign(data.campaign):
			book.notice = "The campaign archive is incomplete or uses an unsupported version."
			refresh()
			return
		confirm("Replace this campaign with the archive?", func() -> void:
			book.apply_snapshot(data.campaign)
			book.save()
			book.notice = "Campaign restored."
			archive_source = ""
			refresh())
	elif Exchange.import_legacy(book, data):
		archive_source = ""
		refresh()
	else:
		book.notice = "Choose a Warcraft Adventures archive or a FourRunner tracker export."
		refresh()
