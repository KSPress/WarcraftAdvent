extends RefCounted

const Equipment = preload("res://scripts/equipment_rules.gd")
const Depth = preload("res://scripts/faction_depth.gdshader")
const MENU_ART := "res://assets/ui/adventure-menu.png"
const CARD_ART := "res://assets/ui/faction-cards.jpg"
const FACTIONS := ["Alliance", "Horde"]
const CAPITALS := ["Stormwind City", "Orgrimmar"]
const LEADERS := ["King Varian Wrynn", "Warchief Thrall"]
const CARD_REGIONS := [Rect2(40, 38, 535, 780), Rect2(621, 40, 538, 778)]

var ui: Control
var focused := ""
var exited := false

func _init(hub: Control) -> void:
	ui = hub

func menu(parent: Control) -> void:
	if exited:
		var center := CenterContainer.new()
		parent.add_child(center)
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var card: VBoxContainer = ui.wood(center, 24)
		ui.picture(card, "res://assets/title.png", Vector2(260, 100))
		ui.text(card, "Your chronicle is saved.", 18, ui.CREAM)
		ui.action(card, "Return to menu", func() -> void:
			exited = false
			ui.refresh(), true)
		return
	var backdrop: TextureRect = ui.picture(parent, "res://assets/ui/planks.jpg", Vector2.ZERO, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.modulate = Color("#9a7654")
	var aspect := AspectRatioContainer.new()
	aspect.ratio = 1.0
	parent.add_child(aspect)
	aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var face := Control.new()
	aspect.add_child(face)
	var art: TextureRect = ui.picture(face, MENU_ART, Vector2.ZERO, TextureRect.STRETCH_SCALE)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.accessibility_name = "Warcraft Adventures"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_button(face, "The World", "MenuWorld", Rect2(0.084, 0.404, 0.824, 0.175), open_roster)
	menu_button(face, "Settings", "MenuSettings", Rect2(0.163, 0.598, 0.653, 0.139), ui.go.bind("Settings"))
	menu_button(face, "Exit", "MenuExit", Rect2(0.171, 0.750, 0.639, 0.138), exit_game)

func menu_button(parent: Control, label: String, node_name: String, bounds: Rect2, callback: Callable) -> void:
	var button := Button.new()
	button.name = node_name
	button.accessibility_name = label
	button.tooltip_text = label
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover", ui.box(Color("#fff9df22"), Color("#f9ca68"), 12, 2, 0))
	button.add_theme_stylebox_override("pressed", ui.box(Color("#28170c35"), Color("#ffe193"), 12, 2, 0))
	button.add_theme_stylebox_override("focus", ui.box(Color.TRANSPARENT, Color("#ffe193"), 12, 2, 0))
	parent.add_child(button)
	position_card(button, bounds)
	button.pressed.connect(callback)

func position_card(control: Control, bounds: Rect2) -> void:
	control.anchor_left = bounds.position.x
	control.anchor_top = bounds.position.y
	control.anchor_right = bounds.end.x
	control.anchor_bottom = bounds.end.y

func exit_game() -> void:
	ui.book.save()
	if OS.has_feature("web"):
		exited = true
		ui.refresh()
	else:
		ui.get_tree().quit()

func open_roster() -> void:
	var hero: Dictionary = ui.book.hero()
	focused = str(hero.get("identity", "")) if hero.get("kind", "") == "Hero" else ""
	ui.reference_page = 0
	ui.go("Characters")

func roster_members() -> Array:
	return ui.book.party.filter(func(actor: Dictionary) -> bool: return actor.get("kind", "") == "Hero")

func selected_member() -> Dictionary:
	var roster := roster_members()
	for actor: Dictionary in roster:
		if actor.identity == focused:
			return actor
	return {} if roster.is_empty() else roster[0]

func choose_member(identity: String) -> void:
	focused = identity
	ui.reference_page = 0
	ui.refresh(true)

func entered() -> void:
	var member := selected_member()
	if member.is_empty():
		return
	var index: int = ui.book.party.find(member)
	if index < 0:
		return
	ui.select_hero(index, true)

func roster(parent: VBoxContainer) -> void:
	var top: HFlowContainer = ui.flow(parent, 8)
	ui.action(top, "‹ Game menu", ui.go.bind("Tavern"))
	ui.text(top, "Select a character", 30, ui.GOLD, true)
	var split: Array = ui.half(parent, true)
	var member := selected_member()
	var stage: VBoxContainer = ui.wood(split[0], 12, 0.76)
	if member.is_empty():
		var scene: TextureRect = ui.picture(stage, "res://assets/maps/world.webp", Vector2(0, 260 if ui.wide else 210), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		scene.modulate = Color("#9e7a51")
		ui.text(stage, "Your chronicle has no characters yet.", 19, ui.SOFT)
	else:
		var faction: String = member.faction
		var height := clampi(int(ui.size.y) - 295, 195, 475) if ui.wide else clampi(int(ui.size.y * 0.38), 175, 390)
		ui.character_reference(stage, member.get("references", []), ui.portrait_path(member.portrait, member.get("gender", "male")),
			ui.faction_accent(faction), height, member.race)
		var references: int = member.get("references", []).size()
		if references > 1:
			var photos: HFlowContainer = ui.flow(stage, 4)
			ui.action(photos, "‹", ui.change_reference.bind(-1, references)).accessibility_name = "Previous reference photo"
			ui.action(photos, "›", ui.change_reference.bind(1, references)).accessibility_name = "Next reference photo"
		ui.text(stage, member.name, 34, ui.GOLD, true)
		ui.text(stage, "%s %s · %s" % [member.race, member["class"], faction], 17, ui.CREAM)
		var zone: String = ui.zone_name(ui.book.character_zone(member))
		var points := Equipment.total_points(member)
		var summary: Label = ui.text(stage, "%s  ·  ◆ %d" % [zone, points], 15, ui.SOFT)
		summary.accessibility_name = "%s, %d total stat points" % [zone, points]
	var directory: VBoxContainer = ui.wood(split[1], 10, 0.76)
	ui.text(directory, "Your characters", 23, ui.GOLD, true)
	var list := ScrollContainer.new()
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.follow_focus = true
	list.custom_minimum_size.y = clampf(ui.size.y - 205, 145, 484) if ui.wide else clampf(ui.size.y * 0.30, 130, 300)
	directory.add_child(list)
	var rows: VBoxContainer = ui.column(list, 5)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for actor: Dictionary in roster_members():
		var selected: bool = not member.is_empty() and actor.identity == member.identity
		var zone: String = ui.zone_name(ui.book.character_zone(actor))
		var points := Equipment.total_points(actor)
		var button: Button = ui.action(rows, "%s\n%s %s · %s\n%s  ·  ◆ %d" % [
			actor.name, actor.race, actor["class"], actor.faction, zone, points],
			choose_member.bind(actor.identity), selected)
		button.add_theme_font_size_override("font_size", 16)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 74
		button.icon = ui.race_badge(ui.portrait_path(actor.portrait, actor.get("gender", "male")))
		button.accessibility_name = "Select %s, %s %s, %s, %s, %d total stat points" % [
			actor.name, actor.race, actor["class"], actor.faction, zone, points]

func roster_actions(parent: VBoxContainer) -> void:
	var panel: VBoxContainer = ui.wood(parent, 6)
	var buttons: HBoxContainer = ui.row(panel, 8)
	var enter: Button = ui.action(buttons, "Enter the World", entered, true)
	enter.name = "EnterSelectedCharacter"
	enter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enter.disabled = selected_member().is_empty()
	var create: Button = ui.action(buttons, "Create a Character", ui.begin_creation, true)
	create.name = "CreateCharacter"
	create.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var glow := create.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	glow.tween_property(create, "self_modulate", Color("#ffd986"), 0.95)
	glow.tween_property(create, "self_modulate", Color.WHITE, 0.95)

func faction(parent: VBoxContainer) -> void:
	var index: int = ui.preview_index if ui.preview_index in [0, 1] else int(ui.draft_faction == "Horde")
	var top: HFlowContainer = ui.flow(parent, 8)
	ui.action(top, "‹ Characters", ui.go.bind("Characters"))
	ui.text(top, "Choose your faction", 30, ui.GOLD, true)
	var split: Array = ui.half(parent, true)
	var frame: VBoxContainer = ui.wood(split[0], 10)
	var deck := Control.new()
	deck.name = "FactionDeck"
	deck.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck.mouse_filter = Control.MOUSE_FILTER_STOP
	deck.custom_minimum_size.y = clampf(ui.size.y * 0.53, 230, 420) if ui.wide else 270
	frame.add_child(deck)
	var other := 1 - index
	var rear_start := 0.49 if index == 0 else 0.035
	var front_start := 0.13 if index == 0 else 0.35
	put_card(deck, other, Rect2(rear_start, 0.10, 0.46, 0.83), true)
	var front := put_card(deck, index, Rect2(front_start, 0.01, 0.51, 0.98), false)
	front.modulate.a = 0.70
	front.create_tween().tween_property(front, "modulate:a", 1.0, 0.23)
	var origin := [Vector2.ZERO]
	var held := [false]
	deck.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event.button_index != MOUSE_BUTTON_LEFT or event.device == InputEvent.DEVICE_ID_EMULATION):
			return
		if event is InputEventScreenTouch or event is InputEventMouseButton:
			if event.pressed:
				origin[0] = event.position
				held[0] = true
			elif held[0]:
				held[0] = false
				var slide: Vector2 = event.position - origin[0]
				var x: float = event.position.x / deck.size.x
				if absf(slide.x) > 38 and absf(slide.x) > absf(slide.y) or slide.length() < 18 and (x > 0.65 if index == 0 else x < 0.32):
					ui.preview_origin(other))
	var selectors: HBoxContainer = ui.row(frame, 5)
	for side in range(FACTIONS.size()):
		var selector: Button = ui.action(selectors, FACTIONS[side], ui.preview_origin.bind(side), index == side)
		selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var details: VBoxContainer = ui.paper(split[1], 15)
	ui.text(details, FACTIONS[index], 35, ui.INK, true)
	ui.text(details, "Capital · " + CAPITALS[index], 16, ui.INK)
	ui.text(details, "Leader · " + LEADERS[index], 16, ui.INK)
	ui.rule(details, ui.INK)
	ui.text(details, ui.FACTION_LORE[FACTIONS[index]], 16, ui.INK)
	var next: Button = ui.action(details, "Continue  →", ui.choose_faction.bind(FACTIONS[index]), true)
	next.name = "ConfirmFaction"
	next.accessibility_name = "Continue with " + FACTIONS[index]

func put_card(deck: Control, index: int, bounds: Rect2, behind: bool) -> TextureRect:
	var photo: TextureRect = ui.picture(deck, "", Vector2.ZERO, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	var cropped := AtlasTexture.new()
	cropped.atlas = ui.texture(CARD_ART)
	cropped.region = CARD_REGIONS[index]
	cropped.filter_clip = true
	photo.texture = cropped
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	position_card(photo, bounds)
	if behind:
		var depth := ShaderMaterial.new()
		depth.shader = Depth
		photo.material = depth
	return photo

