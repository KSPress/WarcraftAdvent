extends RefCounted

const Equipment = preload("res://scripts/equipment_rules.gd")
const Depth = preload("res://scripts/faction_depth.gdshader")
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
	var backdrop: TextureRect = ui.picture(parent, "res://assets/ui/main-menu-backdrop.webp", Vector2.ZERO, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	backdrop.name = "MenuBackdrop"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title: TextureRect = ui.picture(parent, "res://assets/title.png", Vector2.ZERO)
	title.name = "MenuTitle"
	title.accessibility_name = "Warcraft Adventures"
	var buttons: Array[Button] = [
		menu_button(parent, "The World", "MenuWorld", "world", open_roster),
		menu_button(parent, "Settings", "MenuSettings", "settings", ui.go.bind("Settings")),
		menu_button(parent, "Exit", "MenuExit", "exit", exit_game),
	]
	var title_ratio := float(title.texture.get_height()) / title.texture.get_width()
	var button_ratios: Array[Vector2] = []
	var composition_height := title_ratio
	for index in range(buttons.size()):
		var art := buttons[index].get_child(0) as TextureRect
		var width_ratio := 0.98 if index == 0 else 0.80
		var height_ratio := width_ratio * art.texture.get_height() / art.texture.get_width()
		button_ratios.append(Vector2(width_ratio, height_ratio))
		composition_height += height_ratio
	var layout := func() -> void:
		var inset := maxf(8.0, parent.size.y * 0.025)
		var fit_height := maxf(1.0, (parent.size.y - inset * 2.0 - 45.0) / composition_height)
		var width := minf(810.0, minf(parent.size.x * 0.90, fit_height))
		var gap := clampf(width * 0.018, 6.0, 15.0)
		title.size = Vector2(width, width * title_ratio)
		title.position = Vector2((parent.size.x - width) * 0.5, inset)
		var stack_height := gap * 2.0
		for index in range(buttons.size()):
			var button := buttons[index]
			button.size = button_ratios[index] * width
			stack_height += button.size.y
		var below_title := title.position.y + title.size.y + gap
		var top := below_title + maxf(0.0, (parent.size.y - inset - below_title - stack_height) * 0.39)
		for button in buttons:
			button.position = Vector2((parent.size.x - button.size.x) * 0.5, top)
			top += button.size.y + gap
	parent.resized.connect(layout)
	layout.call()

func menu_button(parent: Control, label: String, node_name: String, art_name: String, callback: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.accessibility_name = label
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	parent.add_child(button)
	var art: TextureRect = ui.picture(button, "res://assets/ui/main-menu-%s.webp" % art_name, Vector2.ZERO)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.resized.connect(func() -> void: art.pivot_offset = art.size * 0.5)
	button.focus_entered.connect(func() -> void: art.modulate = Color(1.09, 1.09, 1.09))
	button.focus_exited.connect(func() -> void: art.modulate = Color.WHITE)
	var motion: Array[Tween] = [null]
	var resize_art := func(target: Vector2, duration: float) -> void:
		if motion[0] and motion[0].is_valid():
			motion[0].kill()
		motion[0] = button.create_tween()
		motion[0].tween_property(art, "scale", target, duration).set_trans(Tween.TRANS_QUAD)
	button.button_down.connect(func() -> void:
		if not parent.has_meta("menu_transition"):
			resize_art.call(Vector2.ONE * 0.945, 0.08))
	button.button_up.connect(func() -> void:
		if not parent.has_meta("menu_transition"):
			resize_art.call(Vector2.ONE, 0.10))
	button.pressed.connect(func() -> void:
		if parent.has_meta("menu_transition"):
			return
		parent.set_meta("menu_transition", true)
		resize_art.call(Vector2.ONE * 0.945, 0.045)
		motion[0].tween_property(art, "scale", Vector2.ONE * 1.045, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		motion[0].tween_property(art, "scale", Vector2.ONE, 0.07).set_trans(Tween.TRANS_SINE)
		motion[0].tween_callback(callback))
	return button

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
	var member: Dictionary = ui.book.actor_by_id(identity)
	if member.get("kind", "") != "Hero":
		return
	focused = identity
	ui.select_hero(ui.book.party.find(member), true)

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
		var guise: Dictionary = ui.Racials.appearance(member)
		var images: Array = guise.get("references", member.get("references", []))
		ui.character_reference(stage, images, ui.portrait_path(guise.get("portrait", member.portrait), guise.get("gender", member.get("gender", "male"))),
			ui.faction_accent(faction), height, guise.get("race", member.race))
		var references := images.size()
		if references > 1:
			var photos: HFlowContainer = ui.flow(stage, 4)
			ui.action(photos, "‹", ui.change_reference.bind(-1, references)).accessibility_name = "Previous reference photo"
			ui.action(photos, "›", ui.change_reference.bind(1, references)).accessibility_name = "Next reference photo"
		ui.text(stage, member.name, 34, ui.book.class_color(member), true)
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
		button.add_theme_color_override("font_color",ui.book.class_color(actor))
		button.add_theme_font_size_override("font_size", 16)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 74
		button.icon = ui.race_badge(ui.portrait_path(actor.portrait, actor.get("gender", "male")))
		button.accessibility_name = "Select %s, %s %s, %s, %s, %d total stat points" % [
			actor.name, actor.race, actor["class"], actor.faction, zone, points]

func roster_actions(parent: VBoxContainer) -> void:
	var panel: VBoxContainer = ui.wood(parent, 6)
	var buttons: BoxContainer = ui.column(panel, 6) if ui.size.x < 360 else ui.row(panel, 8)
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
	var next: Button = ui.action(details, "Continue", ui.choose_faction.bind(FACTIONS[index]), true)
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

