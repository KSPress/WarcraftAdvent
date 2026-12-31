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

# Keep creation controls on the same painted frames as the inventory and spellbook.
var skin: Theme

func rim(key: String, edge: int, pad: int, tint := Color.WHITE) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = ui.panes.art(key)
	style.modulate_color = tint
	for side in range(4):
		style.set_texture_margin(side, edge)
		style.set_content_margin(side, pad)
	return style

func dress(parent: Control) -> void:
	ui.panes.load_art()
	if not skin:
		skin = ui.theme.duplicate()
		for kind in ["Button", "OptionButton", "LineEdit", "TextEdit"]:
			skin.set_stylebox("normal", kind, rim("slot", 10, 9))
			skin.set_stylebox("hover", kind, rim("slot", 10, 9, Color(1.4,1.28,1.12)))
			skin.set_stylebox("pressed", kind, rim("slot", 10, 9, Color(1.5,.78,1.2)))
			skin.set_stylebox("disabled", kind, rim("slot", 10, 9, Color(.60,.60,.66)))
			var focus := rim("frame", 9, 0)
			focus.draw_center = false
			skin.set_stylebox("focus", kind, focus)
			skin.set_color("font_hover_color", kind, ui.panes.GOLD)
			skin.set_color("font_pressed_color", kind, ui.panes.GOLD)
		skin.set_stylebox("chosen","Button",rim("slot",10,9,Color(1.8,.82,1.35)))
		skin.set_constant("outline_size", "Button", 3)
		skin.set_color("font_outline_color", "Button", Color("#160b09"))
	parent.theme = skin

func panel(parent: Node, pad := 14, paper := false) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := rim("paper" if paper else "slot", 21 if paper else 11, pad)
	style.draw_center = false
	frame.add_theme_stylebox_override("panel", style)
	parent.add_child(frame)
	frame.draw.connect(func():
		var inset := 8 if paper else 4
		var rect := Rect2(Vector2.ONE*inset,frame.size-Vector2.ONE*inset*2)
		if not rect.has_area(): return
		if paper:
			frame.draw_texture_rect(ui.parchment,rect,false,Color("#ffc885"))
		else:
			frame.draw_rect(rect,Color("#170f22f5"))
		style.draw(frame.get_canvas_item(),Rect2(Vector2.ZERO,frame.size)))
	return ui.column(frame, 9)

func banner(parent: VBoxContainer, title: String, back: String, callback: Callable, faction_name := "") -> void:
	var head := ui.row(parent, 7) as HBoxContainer
	var leave: Button = ui.action(head,back,callback)
	leave.add_theme_font_size_override("font_size", 14)
	var label: Label = ui.text(head,title,25 if ui.middle else 20,ui.panes.GOLD,true)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_constant_override("outline_size", 4)
	var badge: TextureRect = ui.picture(head,"",Vector2(42,42))
	badge.texture = ui.panes.art(faction_name+" Hex Icon" if faction_name in FACTIONS else "Menu Icon")
	var rail: TextureRect = ui.picture(parent,"",Vector2(0,16))
	rail.texture = ui.panes.art("rail")

func creation_header(parent: VBoxContainer) -> void:
	var steps := ["Faction", "Race", "Class", "Stats", "Finish"]
	var header := panel(parent, 9)
	header.add_theme_constant_override("separation", 3)
	var index: int = ui.stage
	var side: String = ui.draft_faction
	if index == 0:
		side = FACTIONS[ui.preview_index] if ui.preview_index in [0,1] else ("Horde" if side == "Horde" else "Alliance")
	banner(header, "Create a character", "‹ Back", ui.creation_step.bind(index-1) if index else ui.go.bind("Characters"), side)
	var trail: HBoxContainer = ui.row(header, 3)
	trail.name = "CreationSteps"
	for i in range(steps.size()):
		var step: Button = ui.action(trail, steps[i], ui.creation_step.bind(i))
		step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		step.custom_minimum_size.y = 40
		step.add_theme_font_size_override("font_size", 12 if ui.size.x < 430 else 15)
		step.disabled = i >= index
		for state in ["normal","pressed","hover","disabled"]:
			var tint := Color("#ffffff") if state == "normal" else Color(1.4,1.25,1.0)
			if state == "disabled": tint = Color(1.7,.84,1.25) if i == index else Color(.54,.54,.58)
			step.add_theme_stylebox_override(state,rim("slot",8,3,tint))
		if i == index:
			step.add_theme_color_override("font_disabled_color", ui.panes.GOLD)
			step.accessibility_name = steps[i] + ", current step"

func menu(parent: Control) -> void:
	dress(parent)
	if exited:
		var center := CenterContainer.new()
		parent.add_child(center)
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var card: VBoxContainer = panel(center, 24)
		ui.picture(card, "res://assets/title.png", Vector2(260, 100))
		ui.text(card, "Your chronicle is saved.", 18, ui.CREAM)
		ui.action(card, "Return to menu", func() -> void:
			exited = false
			ui.refresh(), true)
		return
	var backdrop: TextureRect = ui.picture(parent, "res://assets/ui/main-menu-backdrop.webp", Vector2.ZERO, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	backdrop.name = "MenuBackdrop"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color("#130b2282")
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var board := Panel.new()
	board.name = "MenuPane"
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_theme_stylebox_override("panel",ui.box(Color("#170f22f5"),Color("#351c14"),12,1,0))
	parent.add_child(board)
	var border := NinePatchRect.new()
	border.texture = ui.panes.art("map")
	border.draw_center = false
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in range(4): border.set_patch_margin(side, 35)
	board.add_child(border)
	border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rail: TextureRect = ui.picture(parent,"",Vector2.ZERO)
	rail.texture = ui.panes.art("rail")
	var crests: Array[TextureRect] = []
	for faction_name in FACTIONS:
		var badge: TextureRect = ui.picture(parent,"",Vector2.ZERO)
		badge.texture = ui.panes.art(faction_name+" Hex Icon")
		crests.append(badge)
	var title: TextureRect = ui.picture(parent,"res://assets/title.png",Vector2.ZERO)
	title.name = "MenuTitle"
	title.accessibility_name = "Warcraft Adventures"
	var world := menu_button(parent,"The World","MenuWorld","world",open_roster)
	var settings := menu_button(parent,"Settings","MenuSettings","settings",ui.go.bind("Settings"))
	var leave := menu_button(parent,"Exit","MenuExit","exit",exit_game)
	var online: Button = ui.action(parent,"Online party",ui.go.bind("Online"))
	online.name = "MenuOnline"
	online.icon = ui.panes.art("World Map Icon")
	online.add_theme_constant_override("icon_max_width",24)
	online.add_theme_font_override("font",ui.display_font)
	online.add_theme_color_override("font_color",ui.panes.GOLD)
	var layout := func():
		var dim := parent.size
		var split := dim.x > dim.y * 1.65
		var w := minf(536, minf(dim.x*(.48 if split else .92), dim.y*(1.22 if split else .76)))
		var h := minf(dim.y-24, maxf(234,w*.80))
		var cx := dim.x*(.73 if split else .50)
		var logo := minf(dim.x*(.43 if split else .94),minf(640,dim.y*(.92 if split else .62)))
		title.size = Vector2(logo,logo*title.texture.get_height()/title.texture.get_width())
		var gap := clampf(dim.y*.045,14,42)
		var top := (dim.y-h)*.5 if split else (dim.y-title.size.y-h-gap)*.5+title.size.y+gap
		title.position = Vector2(dim.x*.245,(dim.y-title.size.y)*.5) if split else Vector2(dim.x*.5,top-gap-title.size.y)
		title.position.x -= logo*.5
		board.size = Vector2(w,h)
		board.position = Vector2(cx-w*.5,top)
		rail.size = Vector2(w*.72,h*.12)
		rail.position = Vector2(cx-w*.36,top+h*.065)
		for i in range(2):
			var side := minf(w*.17,h*.22)
			crests[i].size = Vector2.ONE*side
			crests[i].position = Vector2(cx+w*(.365 if i else -.365),top+h*.115)-crests[i].size*.5
		world.size = Vector2(w*.92,h*.305)
		world.position = Vector2(cx-world.size.x*.5,top+h*.21)
		online.size = Vector2(w*.72, maxf(44,h*.152))
		online.position = Vector2(cx-online.size.x*.5,top+h*.54)
		online.add_theme_font_size_override("font_size",clampi(int(w*.053),17,26))
		for i in range(2):
			var button: Button = [settings,leave][i]
			button.size = Vector2(w*.415,maxf(44,h*.16))
			button.position = Vector2(cx+w*(.225 if i else -.225),top+h*.85)-button.size*.5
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
	banner(parent,"Select a character","‹ Menu",ui.go.bind("Tavern"))
	var split: Array = ui.half(parent, true)
	var member := selected_member()
	var stage: VBoxContainer = panel(split[0], 12)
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
	var directory: VBoxContainer = panel(split[1], 10)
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
	var footer := panel(parent, 8)
	var buttons: BoxContainer = ui.column(footer, 6) if ui.size.x < 360 else ui.row(footer, 8)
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
	var split: Array = ui.half(parent, true)
	var frame: VBoxContainer = panel(split[0], 10)
	ui.text(frame,"Choose your faction",23,ui.panes.GOLD,true)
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
	var details: VBoxContainer = panel(split[1], 16, true)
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

