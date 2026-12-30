extends "res://scripts/tavern_ui.gd"

const FrontDoor = preload("res://scripts/front_door.gd")
const ChronicleScript = preload("res://scripts/chronicle.gd")
const MapView = preload("res://scripts/map_view.gd")
const WorldAtlas = preload("res://scripts/world_atlas.gd")
const Kit = preload("res://scripts/class_kit.gd")
const Racials = preload("res://scripts/racial_abilities.gd")
const OnlineChronicle = preload("res://scripts/online_chronicle.gd")
const Equipment = preload("res://scripts/equipment_rules.gd")
const RunnerPanel = preload("res://scripts/fourrunner_panel.gd")
const Rules = preload("res://scripts/four_rules.gd")
const BagInteraction = preload("res://scripts/bag_interaction.gd")
const RaceReferenceArt = preload("res://scripts/race_reference_art.gd")
const RaceBackdrop = preload("res://scripts/race_backdrop.gdshader")
const SCREEN_RACE_BLUR := 0.50
var backdrop_cache := {}
const CharacterReference = preload("res://scripts/character_reference.gd")
const DockKey = preload("res://scripts/dock_key.gdshader")
const DiceTray = preload("res://scripts/dice_tray.gd")
const DiceInput = preload("res://scripts/dice_input.gd")
const DICE_PREFERENCES := "user://dice_preferences.cfg"
const DICE_PALETTES := {
	"Alliance": [Color("#284eae"), Color("#ffd76d")],
	"Horde": [Color("#b22f41"), Color("#d3dce4")],
}
const DICE_PALETTE_OPTIONS := ["Faction colors", "Alliance", "Horde", "Custom"]
const TABS = [["Menu", "Menu"], ["Journal", "Map & Log"], ["Party", "Character"], ["Pack", "Pack"], ["Spells", "Spellbook"]]
const BANNER_REGIONS = {
	"Alliance": [Rect2(23, 3, 460, 634), Rect2(522, 29, 368, 602), Rect2(927, 50, 371, 581), Rect2(1313, 13, 450, 621), Rect2(1758, 62, 386, 570)],
	"Horde": [Rect2(10, 16, 487, 676), Rect2(518, 48, 380, 637), Rect2(898, 77, 454, 605), Rect2(1347, 39, 415, 650), Rect2(1767, 83, 359, 597)],
}
const STAT_ICONS = ["inv_gauntlets_04", "inv_misc_book_09", "spell_holy_holybolt", "ability_rogue_sprint"]
const RACE_REFERENCES := {
	"Human": [[1, "Stormwind"]],
	"Kul Tiran": [[2, "Kul Tiras"]],
	"Worgen": [[3, "Gilneas"]],
	"Dwarf": [[4, "Ironforge"]],
	"Dark Iron": [[5, "Dark Iron"]],
	"Gnome": [[6, "Gnome"]],
	"Night Elf": [[7, "Night Elf"]],
	"High Elf": [[8, "High Elf"]],
	"Orc": [[9, "Orc"]],
	"Darkspear": [[10, "Darkspear"]],
	"Troll": [[10, "Darkspear"]],
	"Zandalari": [[11, "Zandalari"]],
	"Forgotten": [[12, "Forgotten"]],
	"Forsaken": [[13, "Forsaken"]],
	"Tauren": [[14, "Tauren"]],
	"Goblin": [[16, "Goblin"]],
	"Taunka": [[17, "Taunka"]],
	"Vrykul": [[18, "Vrykul"]],
}
const HOME_ZONES = {"Alliance": ["9", "12", "132", "141", "1519"], "Horde": ["363", "14", "154", "215", "3430", "1637"]}
const FACTION_LORE := {
	"Alliance": "Kingdoms and peoples bound by mutual defense. From Stormwind to the forests of Kalimdor, they send soldiers, scholars, and explorers to protect their homes.",
	"Horde": "Peoples united by survival and sworn loyalty. From Orgrimmar, they defend the homes they fought to build and make room for those who seek allies."
}
const STAT_HELP = {
	"Strength": "Health, melee, armor, and carrying",
	"Intellect": "Arcane magic, invention, and knowledge",
	"Spirit": "Healing, faith, and presence",
	"Agility": "Dodge, ranged attacks, and stealth"
}


var book := ChronicleScript.new()
var online := OnlineChronicle.new()
var online_login_name := ""
var online_host_input := ""
var party_name := ""
var party_invite := ""
var tabletop: RefCounted
var front: RefCounted
var draft_backstory := ""
var draft_kit := 0
var draft_origin := 0
var draft_origin_package := 0
var draft_origin_abilities: Array = ["", ""]
var draft_origin_name := ""
var draft_backgrounds := [-1, -1]
var draft_signature := ""
var draft_racial_skill := ""
var reference_picker := CharacterReference.new()
var draft_references: Array = []
var draft_generation := 0
var reference_page := 0
var tab := "Tavern"
var stage := -1
var preview_index := -1
var race_reference_page := 0
var show_race_examples := false
var draft_faction := ""
var draft_race: Array = []
var draft_class: Array = []
var draft_name := ""
var draft_gender := "male"
var draft_zone := ""
var draft_bonus := "Strength"
var scores := {}
var zone_id := ""
var zone_return := "Atlas"
var contact := {}
var quest_id := ""
var voice_archive: ZIPReader
var reward_choice := -1
var journal_filter := "Open"
var world_zone := ""
var world_continent := -1
var backpack_index := 0
var moving_stack := -1
var bag_input: Node
var dock_atlases := {}
var atlas_query := ""
var contact_query := ""
var contact_filter := "All contacts"
var contact_options := false
var zone_panel := "Quests"
var map_positions := {}
var selected_stack := -1
var selected_slot := ""
var inventory_mode := "Backpack"
var gallery := ""
var root: VBoxContainer
var surface: Control
var scroll: ScrollContainer
var toast: Label
var audio: AudioStreamPlayer
var sound_effects = preload("res://scripts/game_sound_effects.gd").new()
var voice_request: HTTPRequest
var dice_tray: Control
var dice_input: Node
var dice_action_active := false
var dice_palette := "Faction colors"
var custom_dice_colors: Array[Color] = [DICE_PALETTES.Alliance[0], DICE_PALETTES.Alliance[1]]
var settings_section := "General"
var medallion_art := {}
var playing := ""
var wide := true
var middle := true
var short_window := false
var layout_pending := false

var zone_scroll := 0
var atlas_results: VBoxContainer
var contact_results: VBoxContainer

func _ready() -> void:
	scale_for_device()
	init_style()
	bag_input = BagInteraction.new()
	bag_input.ui = self
	add_child(bag_input)
	panes.ui = self
	book.load_catalog()
	book.restore()
	reference_page = int(book.hero().get("portrait_page",0))
	dice_tray = DiceTray.new()
	dice_tray.name = "DiceTray"
	dice_tray.ui = self
	add_child(dice_tray)
	dice_input = DiceInput.new()
	dice_input.ui = self
	add_child(dice_input)
	load_dice_preferences()
	if DisplayServer.get_name() != "headless":
		book.rules.throw_faces = dice_tray.throw_faces
		book.rules.play_d20_critical = dice_tray.play_critical
		book.rules.play_weapon_critical = dice_tray.play_bursts
		book.rules.rolled.connect(dice_tray.record)
	tabletop = RunnerPanel.new(self, book)
	front = FrontDoor.new(self)
	online.book = book
	online.changed.connect(online_changed)
	add_child(online)
	audio = AudioStreamPlayer.new()
	add_child(audio)
	audio.finished.connect(_audio_finished)
	sound_effects.name = "GameSoundEffects"
	add_child(sound_effects)
	sound_effects.apply_settings(book.effects_enabled,book.effects_volume)
	sound_effects.register_buttons(self)
	book.gameplay_effect.connect(sound_effects.gameplay_effect)
	if OS.has_feature("hosted_preview"):
		voice_request = HTTPRequest.new()
		voice_request.timeout = 15
		voice_request.body_size_limit = 8 * 1024 * 1024
		add_child(voice_request)
		voice_request.request_completed.connect(hosted_voice_loaded)
	get_viewport().size_changed.connect(_resize)
	_build()

func dice_action(parent: Node, title: String, call: Callable, primary: bool = false, icon_path: String = "") -> Button:
	var button := action(parent, title, Callable(), primary, icon_path)
	dice_input.bind_button(button, call)
	return button

func run_dice_action(call: Callable, mode: int = -1) -> void:
	if dice_action_active or dice_tray.rolling:
		return
	dice_action_active = true
	if dice_tray.visible: dice_tray.dismiss()
	book.rules.mode_override = mode
	var previous = book.roll_log.front() if book.roll_log else null
	await call.call()
	if dice_tray.visible and book.roll_log and not is_same(previous, book.roll_log.front()):
		dice_tray.summary(book.roll_log.front().text)
	book.rules.mode_override = -1
	dice_action_active = false

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_Z and event.is_command_or_control_pressed() and not event.shift_pressed:
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit: return
		if stage<0 and tab in ["Party","Pack","Atlas","Spells","Log","Journal","World"] and book.hero():
			get_viewport().set_input_as_handled()
			panes.undo_last()
			return
	if dice_action_active or (is_instance_valid(dice_tray) and dice_tray.rolling):
		if event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey or event is InputEventJoypadButton:
			get_viewport().set_input_as_handled()

func allow_content_drag(node: Node) -> void:
	# Leave specialized gestures and text editing to their own controls.
	if node.has_meta("own_pointer_drag") or node is LineEdit or node is TextEdit or node is ScrollBar:
		return
	if node is Control and not node is ScrollContainer and node.get_script() == null and node.mouse_filter == MOUSE_FILTER_STOP:
		node.mouse_filter = MOUSE_FILTER_PASS
	if node is OptionButton:
		node.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	for child in node.get_children():
		allow_content_drag(child)

func scale_for_device() -> void:
	var window := get_window()
	var target := window.size
	if OS.has_feature("web"):
		var ratio := float(JavaScriptBridge.eval("window.devicePixelRatio || 1"))
		target = Vector2i(Vector2(window.size) / maxf(1.0, ratio))
	elif OS.has_feature("mobile"):
		var density := clampf(DisplayServer.screen_get_dpi() / 160.0, 1.0, 4.0)
		density = minf(density, minf(window.size.x, window.size.y) / 350.0)
		target = Vector2i(Vector2(window.size) / maxf(1.0, density))
	else:
		return
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	if window.content_scale_size != target and target.x > 0 and target.y > 0:
		window.content_scale_size = target

func landscape_layout() -> bool:
	return size.x >= 870 or (size.x >= 752 and size.x > size.y * 1.25)

func _resize() -> void:
	scale_for_device()
	if stage == 4 and OS.has_feature("web"):
		var editor := get_viewport().gui_get_focus_owner()
		if editor is LineEdit or editor is TextEdit:
			if not editor.focus_exited.is_connected(_resize):
				editor.focus_exited.connect(_resize, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
			return
	if tab != "Characters" and wide == landscape_layout() and middle == (size.x >= 620) and short_window == (size.x >= 620 and size.y < 530):
		return
	if not layout_pending:
		layout_pending = true
		_build.call_deferred()

func refresh(keep_scroll: bool = false) -> void:
	if is_instance_valid(sound_effects) and sound_effects.is_inside_tree():
		sound_effects.apply_settings(book.effects_enabled,book.effects_volume)
	if layout_pending:
		return
	layout_pending = true
	zone_scroll = scroll.scroll_vertical if keep_scroll and is_instance_valid(scroll) else 0
	_build.call_deferred()

func game_menu() -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	var viewport_scroll := ScrollContainer.new()
	viewport_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	popup.add_child(viewport_scroll)
	var panel := wood(viewport_scroll, 14)
	panel.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
	heading(panel, "Game Menu")
	action(panel, "Return to game", popup.hide, true)
	for entry in [["Settings", "Settings"], ["Game Rules", "Rules"], ["Party", "Roster"], ["Archive", "Archive"], ["Online", "Online"], ["Characters", "Characters"], ["Main Menu", "Tavern"]]:
		action(panel, entry[0], func() -> void:
			popup.hide()
			if entry[1] in ["Rules", "Roster", "Archive"]:
				go("Party")
				tabletop.select_page(entry[1])
			else:
				go(entry[1]))
	popup.popup_hide.connect(popup.queue_free)
	popup.popup_centered(Vector2i(mini(330, int(size.x) - 28), mini(480, int(size.y) - 24)))

var panes = preload("res://scripts/panes.gd").new()

func go(destination: String) -> void:
	services.reset()
	panes.reset()
	if destination == "Pack":
		inventory_mode = "Backpack"
		selected_slot = ""
		selected_stack = -1
	if destination == "Menu":
		game_menu()
		return
	if destination == "Party":
		tabletop.page = "Sheet"
	if destination == "Journal" and book.zones.has(book.location):
		open_zone(book.location, "Journal")
		return
	tab = destination
	stage = -1
	quest_id = ""
	contact = {}
	gallery = ""
	book.notice = ""
	refresh()

func _build() -> void:
	layout_pending = false
	apply_dice_palette()
	bag_input.reset()
	wide = landscape_layout()
	middle = size.x >= 620
	short_window = middle and size.y < 530
	if is_instance_valid(surface):
		remove_child(surface)
		surface.queue_free()
	var background := Control.new()
	surface = background
	add_child(background)
	move_child(dice_tray, -1)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if tab == "Tavern" and stage < 0:
		scroll = null
		front.menu(background)
		return
	var foyer := tab == "Characters" or stage >= 0
	var planks := "res://assets/ui/planks.jpg" if ResourceLoader.exists("res://assets/ui/planks.jpg") else "res://assets/oak.webp"
	var scene := add_race_backdrop(background, screen_race(), "ScreenRaceBackdrop")
	if scene:
		var blur: ShaderMaterial = scene.material
		blur.set_shader_parameter("brightness", 1.0)
	else:
		var woodgrain := picture(background, planks, Vector2.ZERO, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		woodgrain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color("#13090671")
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not foyer and quest_id.is_empty() and panes.build(self,background):
		if dice_tray.visible: dice_tray.fit.call_deferred()
		scroll = null
		zone_scroll = 0
		return
	var safe := margin(background, 16 if middle else 8)
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout: Container = row(safe, 10) if short_window and not foyer else safe
	if short_window and not foyer:
		make_navigation(layout, true)
	root = column(layout, 7)
	var shell := root
	var talking := not contact.is_empty() and tab == "Atlas" and gallery.is_empty()
	if talking:
		root = dialogue_window(shell)
		if services.active():
			services.render(self, root)
			root = shell
			make_footer()
			return
	elif not foyer:
		make_header()
		if panes.detailed and tab in ["Spells","Atlas","Pack"]:
			action(root,"Return to "+str({"Party":"character","Pack":"inventory","Atlas":"map","Spells":"spellbook"}[tab]),go.bind("Journal" if tab=="Atlas" else tab))
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	scroll.add_theme_constant_override("scroll_deadzone", 12)
	root.add_child(scroll)
	var padding := margin(scroll, 4)
	padding.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var content := column(padding, 16)
	if not quest_id.is_empty():
		quest_page(content)
	elif stage >= 0:
		creation(content)
	else:
		match tab:
			"Characters": front.roster(content)
			"World": world_screen(content)
			"Spells": spells_screen(content)
			"Atlas": atlas(content)
			"Journal", "Log": journal(content)
			"Pack": inventory(content)
			"Settings": app_settings(content)
			"Online": online_screen(content)
			"Party": tabletop.render(content)
			_: front.roster(content)
	root = shell
	allow_content_drag(padding)
	if tab == "Pack" and inventory_mode == "Backpack" and stage < 0 and quest_id.is_empty() and not book.hero().is_empty():
		pack_wallet(root, int(book.hero().coin))
	if tab == "Characters" and stage < 0:
		front.roster_actions(root)
	elif not foyer:
		make_footer()
		if not short_window:
			make_navigation(root, false)
	if zone_scroll:
		scroll.set_deferred("scroll_vertical", zone_scroll)
	zone_scroll = 0

func make_header() -> void:
	var brand := row(root, 7)
	var home_button := TextureButton.new()
	home_button.texture_normal = texture("res://assets/emblem.png")
	home_button.ignore_texture_size = true
	home_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	home_button.custom_minimum_size = Vector2(41, 37)
	home_button.tooltip_text = "Return to the game menu"
	home_button.accessibility_name = "Game menu"
	home_button.pressed.connect(game_menu)
	brand.add_child(home_button)
	var name := text(brand, "Warcraft Adventures", 22 if short_window or not middle else 26, GOLD, true)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wide and not short_window:
		action(brand, "Online", go.bind("Online"), tab == "Online")
	var preferences := action(brand, "Settings", go.bind("Settings"), tab == "Settings")
	preferences.size_flags_horizontal = SIZE_SHRINK_END

func dock_banner(faction: String, index: int) -> Texture2D:
	var palette := "Horde" if faction == "Horde" else "Alliance"
	var key := palette + str(index)
	if not dock_atlases.has(key):
		var atlas := AtlasTexture.new()
		atlas.atlas = texture("res://assets/ui/%s-dock.png" % palette.to_lower())
		atlas.region = BANNER_REGIONS[palette][index]
		atlas.filter_clip = true
		dock_atlases[key] = atlas
	return dock_atlases[key]

func make_navigation(parent: Container, sideways: bool) -> void:
	var frame := wood(parent, 4)
	var base: Control = frame.get_parent()
	if sideways:
		base.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		base.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		base.custom_minimum_size.x = 73
	var buttons: BoxContainer = frame if sideways else row(frame, 4)
	buttons.add_theme_constant_override("separation", 2 if sideways else 4)
	var member := book.hero()
	var faction: String = member.get("faction", "Alliance")
	panes.ui = self
	panes.load_art()
	for index in range(TABS.size()):
		var destination: String = TABS[index][0]
		var label_name: String = TABS[index][1]
		var current := tab == destination or (tab in ["Atlas", "World", "Log"] and destination == "Journal")
		var button := action(buttons, "", go.bind(destination), current)
		button.name = "Dock" + destination
		button.set_meta("faction", "Horde" if faction == "Horde" else "Alliance")
		button.tooltip_text = label_name
		button.accessibility_name = label_name
		button.custom_minimum_size = Vector2(56, 61 if sideways else 89)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.add_theme_stylebox_override("normal", box(Color("#21170edd"), GOLD.darkened(0.22), 6, 2, 0) if current else StyleBoxEmpty.new())
		button.add_theme_stylebox_override("hover", box(Color("#463018d7"), GOLD, 6, 1, 0))
		var stack := VBoxContainer.new()
		button.add_child(stack)
		stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stack.mouse_filter = MOUSE_FILTER_IGNORE
		stack.add_theme_constant_override("separation", 1)
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		var image := TextureRect.new()
		var job: String = member.get("class","")
		var badge := ("Rouge" if job == "Rogue" else job)+" Icon"
		image.texture = panes.class_badge(badge) if index == 2 else panes.art(["Menu Icon","World Map Icon",badge,"Inventory Icon","Spellbook Icon"][index])
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size = Vector2(52, 51) if sideways and index == 2 else Vector2(38, 35) if sideways else Vector2(56, 70) if index == 2 else Vector2(44, 52)
		image.mouse_filter = MOUSE_FILTER_IGNORE
		stack.add_child(image)
		var label := text(stack, label_name, 10 if sideways or not middle else 13, GOLD if current else CREAM)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = MOUSE_FILTER_IGNORE

func make_footer() -> void:
	var footer := row(root)
	var message := book.notice
	if message.is_empty():
		message = "Offline table" if book.hero().is_empty() else "●  %s   /   %s" % [book.hero().name, zone_name(book.location)]
	toast = text(footer, message, 13, book.class_color(book.hero()) if book.notice.is_empty() and book.hero() else SOFT)
	toast.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toast.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if middle:
		text(footer, "Game Master view" if book.table_mode else "Player view", 13, SOFT)

func zone_name(id: String) -> String:
	return book.zones.get(id, {}).get("name", "Azeroth")

func half(parent: Node, uneven: bool = false) -> Array:
	var split: BoxContainer = row(parent, 16) if wide else column(parent, 16)
	var left := column(split)
	var right := column(split)
	if wide and uneven:
		left.size_flags_stretch_ratio = 1.45
	return [left, right]

func heading(parent: Node, title: String, description: String = "", tint: Color = GOLD) -> void:
	text(parent, title, 35 if middle and not short_window else 28, tint, true)
	if not description.is_empty():
		text(parent, description, 15, SOFT)

const RELEASE_REPO := "https://github.com/KSPress/WarcraftAdvent/releases"
const RELEASE_API := "https://api.github.com/repos/KSPress/WarcraftAdvent/releases/latest"
var update_message := ""
var update_link := ""
var update_checking := false

func app_settings(parent: VBoxContainer) -> void:
	var panel := wood(parent)
	heading(panel, "Settings")
	var sections := flow(panel, 5)
	for section in ["General", "Dice", "Credits"]:
		action(sections, section, settings_page.bind(section), section == settings_section)
	match settings_section:
		"Dice": dice_settings(parent)
		"Credits": credits_settings(parent)
		_: general_settings(parent)

func settings_page(section: String) -> void:
	settings_section = section
	refresh()

func general_settings(parent: VBoxContainer) -> void:
	var panel := wood(parent)
	var toggles := flow(panel)
	action(toggles, "Account & online party", go.bind("Online"))
	action(toggles, "VoiceOver: %s" % ("On" if book.audio_enabled else "Off"), toggle_audio)
	action(toggles,"Sound effects: %s"%("On" if book.effects_enabled else "Off"),toggle_effects)
	var volume_row := row(panel,6)
	var volume_label := text(volume_row,"Effects volume: %d%%"%roundi(book.effects_volume*100.0),15,SOFT)
	var slider := HSlider.new()
	slider.name = "EffectsVolume"
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.value = book.effects_volume*100.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_row.add_child(slider)
	slider.value_changed.connect(func(value: float):
		book.effects_volume = value/100.0
		volume_label.text = "Effects volume: %d%%"%roundi(value)
		sound_effects.apply_settings(book.effects_enabled,book.effects_volume)
		book.save())
	action(toggles, "Switch to %s view" % ("Player" if book.table_mode else "Game Master"), toggle_mode)
	var updates := wood(parent)
	heading(updates, "App updates", "Installed version %s" % ProjectSettings.get_setting("application/config/version"))
	var controls := flow(updates)
	action(controls, "Checking…" if update_checking else "Check for updates", check_app_update, true).disabled = update_checking
	if not update_link.is_empty():
		action(controls, "Open update download", func() -> void: OS.shell_open(update_link), true)
	action(controls, "GitHub releases", func() -> void: OS.shell_open(RELEASE_REPO))
	if not update_message.is_empty():
		text(updates, update_message, 15, SOFT)

func dice_settings(parent: VBoxContainer) -> void:
	var panel := wood(parent)
	heading(panel, "Dice")
	text(panel, "Palette", 16, CREAM)
	select_option(panel, DICE_PALETTE_OPTIONS, DICE_PALETTE_OPTIONS.find(dice_palette), func(index: int) -> void:
		dice_palette = DICE_PALETTE_OPTIONS[index]
		apply_dice_palette()
		save_dice_preferences()
		refresh(true))
	for option in ["Dice color", "Number color"]:
		var line := row(panel)
		var title := text(line, option, 16, CREAM)
		title.custom_minimum_size.x = 113
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var color := ColorPickerButton.new()
		color.accessibility_name = option
		color.edit_alpha = false
		color.color = dice_tray.shell if option == "Dice color" else dice_tray.ink
		color.custom_minimum_size = Vector2(70, 44)
		line.add_child(color)
		color.color_changed.connect(change_dice_color.bind(option == "Dice color"))
		color.popup_closed.connect(func() -> void:
			save_dice_preferences()
			refresh(true))
	text(panel, "Finish", 16, CREAM)
	select_option(panel, ["Matte", "Satin", "Polished"], dice_tray.finish, func(index: int) -> void:
		dice_tray.finish = index
		save_dice_preferences())
	var animate := CheckButton.new()
	animate.text = "Animate rolls"
	animate.button_pressed = dice_tray.motion
	panel.add_child(animate)
	animate.toggled.connect(func(enabled: bool) -> void:
		dice_tray.motion = enabled
		save_dice_preferences())
	action(flow(panel), "Preview dice", run_dice_action.bind(dice_tray.show_preview), true)

func change_dice_color(color: Color, shell: bool) -> void:
	if dice_palette != "Custom":
		custom_dice_colors.assign([dice_tray.shell, dice_tray.ink])
	dice_palette = "Custom"
	custom_dice_colors[0 if shell else 1] = color
	apply_dice_palette()

func apply_dice_palette() -> void:
	var player := book.hero()
	if not str(player.get("owner", "")).is_empty():
		player = book.actor_by_id(str(player.owner))
	dice_tray.horde = str(player.get("faction", "Alliance")) == "Horde"
	var palette := str(player.get("faction", "Alliance")) if dice_palette == "Faction colors" else dice_palette
	var colors: Array = custom_dice_colors if palette == "Custom" else DICE_PALETTES.get(palette, DICE_PALETTES.Alliance)
	dice_tray.shell = colors[0]
	dice_tray.ink = colors[1]

func load_dice_preferences() -> void:
	var data := ConfigFile.new()
	data.load(DICE_PREFERENCES)
	var profile := book.save_path.sha256_text()
	var stored := str(data.get_value(profile, "palette", "Faction colors"))
	dice_palette = stored if stored in DICE_PALETTE_OPTIONS else "Faction colors"
	custom_dice_colors.assign([
		Color.from_string(str(data.get_value(profile, "shell", "")), DICE_PALETTES.Alliance[0]),
		Color.from_string(str(data.get_value(profile, "ink", "")), DICE_PALETTES.Alliance[1]),
	])
	dice_tray.finish = clampi(int(data.get_value(profile, "finish", 1)), 0, 2)
	dice_tray.motion = bool(data.get_value(profile, "animate", true))
	apply_dice_palette()

func save_dice_preferences() -> void:
	var data := ConfigFile.new()
	data.load(DICE_PREFERENCES)
	var profile := book.save_path.sha256_text()
	data.set_value(profile, "palette", dice_palette)
	data.set_value(profile, "shell", custom_dice_colors[0].to_html(false))
	data.set_value(profile, "ink", custom_dice_colors[1].to_html(false))
	data.set_value(profile, "finish", dice_tray.finish)
	data.set_value(profile, "animate", dice_tray.motion)
	if data.save(DICE_PREFERENCES) != OK:
		book.notice = "Dice preferences could not be saved."

func credits_settings(parent: VBoxContainer) -> void:
	var panel := wood(parent)
	heading(panel, "Credits")
	text(panel, "Dice Set by keatura", 20, GOLD, true)
	text(panel, "Licensed under Creative Commons Attribution 4.0 International. Adapted with tinted patterns and numbered faces.", 15, CREAM)
	var links := flow(panel, 6)
	action(links, "Dice Set on Sketchfab", func() -> void: OS.shell_open("https://skfb.ly/pOuAC"))
	action(links, "CC BY 4.0 license", func() -> void: OS.shell_open("https://creativecommons.org/licenses/by/4.0/"))
	text(panel, "Noto Sans Symbols 2 · SIL Open Font License 1.1", 14, SOFT)
	text(panel, "Game design inspirations", 20, GOLD, true)
	text(panel, "Mausritter, Knave 2e, D&D 5.5e, and World of Warcraft.", 16, CREAM)

func online_changed(profile_changed: bool) -> void:
	if profile_changed:
		load_dice_preferences()
		stage = -1
		quest_id = ""
		contact = {}
		zone_id = ""
		world_zone = ""
		selected_stack = -1
		selected_slot = ""
		backpack_index = 0
		tabletop = RunnerPanel.new(self, book)
	if profile_changed or tab == "Online":
		refresh(true)

func online_screen(parent: VBoxContainer) -> void:
	online.refresh_when_idle = online.busy
	var panel := wood(parent)
	heading(panel, "Online chronicle")
	if not online.status.is_empty():
		text(panel, online.status, 15, SOFT)
	if online.token.is_empty():
		var host := field(panel, "Game server URL", online.endpoint if online_host_input.is_empty() else online_host_input, 240)
		host.text_changed.connect(func(value: String) -> void: online_host_input = value)
		var name := field(panel, "Username", online_login_name, 24)
		name.text_changed.connect(func(value: String) -> void: online_login_name = value)
		var password := field(panel, "Password (12 or more characters)", "", 128)
		password.secret = true
		var controls := flow(panel, 6)
		for signing_up: bool in [false, true]:
			action(controls, "Create account" if signing_up else "Sign in", func() -> void:
				var secret := password.text
				password.clear()
				online.login(host.text, name.text, secret, signing_up), not signing_up).disabled = online.busy
		if not online.cached_path.is_empty() and book.save_path != online.cached_path:
			action(controls, "Open cached account", online.open_cached)
		if book.save_path != ChronicleScript.SAVE:
			action(controls, "Open device chronicle", online.leave_account)
		return
	text(panel, online.username + (" · Connected" if online.online_now else " · Reconnecting"), 18, GOLD, true)
	var account_actions := flow(panel, 6)
	action(account_actions, "Play", go.bind("Party"), true)
	action(account_actions, "Sign out", online.leave_account)
	if online.allow_import and book.party.is_empty():
		action(account_actions, "Copy device chronicle to account", online.import_local)
	if online.conflict:
		action(account_actions, "Keep this device’s copy", online.resolve_conflict.bind(true)).disabled = online.trade_conflict
		action(account_actions, "Load cloud copy", online.resolve_conflict.bind(false))
	if not book.party.is_empty():
		var hero_names: Array = book.party.map(func(actor): return str(actor.name)+" · "+str(actor["class"]))
		text(panel,"Active character",14,GOLD)
		select_option(panel,hero_names,book.active,func(index: int): select_hero(index, true))
	var group := wood(parent)
	heading(group, "Online party")
	if online.party.is_empty():
		var party_entry := field(group, "Party name", party_name, 60)
		party_entry.text_changed.connect(func(value: String) -> void: party_name = value)
		action(group, "Create party", func() -> void:
			online.change_party("party", HTTPClient.METHOD_POST, {"name": party_entry.text}), true)
		var invite := field(group, "Invite code", party_invite, 32)
		invite.text_changed.connect(func(value: String) -> void: party_invite = value)
		action(group, "Join party", func() -> void:
			online.change_party("party/join", HTTPClient.METHOD_POST, {"invite": invite.text}))
		return
	text(group, online.party.name, 21, GOLD, true)
	if not str(online.party.invite).is_empty():
		var code := field(group, "Party invite code", online.party.invite, 32)
		code.editable = false
		code.accessibility_name = "Party invite code"
		action(group, "Copy invite code", func() -> void: DisplayServer.clipboard_set(online.party.invite))
	for member: Dictionary in online.party.members:
		var character: Dictionary = member.get("character", {})
		var details := column(group, 2)
		text(details, "%s · %s" % [member.username, "Online" if member.online else "Offline"], 15, GREEN if member.online else SOFT, true)
		if not character.is_empty():
			text(details, "%s · %s %s" % [character.name, character.race, character["class"]], 14, CREAM)
	action(group, "Leave party", online.change_party.bind("party", HTTPClient.METHOD_DELETE, {}))
	var trades := wood(parent)
	heading(trades,"Party trades")
	action(trades,"Make a trade offer",open_online_trade.bind(-1),true).disabled = online.busy or online.conflict or not online.online_now or book.hero().get("bag",[]).is_empty() or online.trade_targets().is_empty()
	var offers: Array = online.party.get("trades",[])
	if offers.is_empty():
		text(trades,"No trade offers.",15,SOFT)
	for trade: Dictionary in offers:
		var details := column(trades,4)
		text(details,"%s × %s" % [trade.qty,trade.name],18,GOLD,true)
		text(details,("From "+str(trade.sender)) if trade.incoming else ("To "+str(trade.receiver)),15,CREAM)
		text(details,("Gift" if int(trade.price)==0 else ChronicleScript.item_price(int(trade.price)))+" · "+str(trade.status).capitalize(),14,SOFT)
		if trade.status=="pending":
			var choices := flow(details,6)
			var blocked := online.busy or online.conflict or not online.online_now
			var tid := str(trade.id)
			if trade.incoming:
				var receiver := book.actor_by_id(str(trade.to_hero))
				var wrong_hero := receiver.is_empty() or not is_same(book.hero(), receiver)
				if not receiver.is_empty():
					text(details, "For " + str(receiver.name), 15, GOLD)
				action(choices,"Accept",online.respond_trade.bind(tid,"accept"),true).disabled = blocked or wrong_hero
				action(choices,"Decline",online.respond_trade.bind(tid,"decline")).disabled = blocked
				if receiver.is_empty():
					text(details, "Recipient character unavailable.", 14, SOFT)
				elif wrong_hero:
					action(details, "Switch to " + str(receiver.name), select_hero.bind(book.party.find(receiver))).disabled = blocked
			else:
				action(choices,"Cancel offer",online.respond_trade.bind(tid,"cancel")).disabled = blocked

func open_online_trade(preselected: int = -1) -> void:
	open_party_trade(preselected, true)

func online_item(id: String) -> bool:
	return book.items.has(id) and not book.imported_items.has(id) and not book.item_overrides.has(id)

func fit_trade_dialog(dialog: ConfirmationDialog) -> void:
	var bounds := Vector2i(size)
	dialog.size = Vector2i(mini(400, bounds.x - 24), mini(540, bounds.y - 80))
	dialog.position = (bounds - dialog.size) / 2

func open_party_trade(preselected: int = -1, online_only: bool = false) -> void:
	var actor := book.hero()
	if actor.is_empty() or (preselected >= 0 and bag_stack(preselected).is_empty()):
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Party trade"
	dialog.dialog_hide_on_ok = false
	dialog.get_ok_button().hide()
	dialog.canceled.connect(dialog.queue_free)
	var viewport := ScrollContainer.new()
	viewport.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	viewport.follow_focus = true
	dialog.add_child(viewport)
	var directory := column(viewport, 6)
	text(directory, "Trade from " + str(actor.name), 18, GOLD, true)
	var targets: Array = []
	if not online_only:
		for member: Dictionary in bag_trade_targets(actor):
			targets.append({"local":member, "character":member})
	var available: bool = not online.token.is_empty() and online.online_now and not online.conflict and actor.get("kind","Hero") == "Hero"
	var remote: Array = online.trade_targets() if available else []
	targets.append_array(remote)
	var empty: bool = actor.bag.is_empty()
	var fixed_stack := bag_stack(preselected)
	var restricted: bool = not online_item(str(fixed_stack.id)) if preselected >= 0 else not actor.bag.any(func(stack): return online_item(stack.id))
	if empty:
		text(directory, "Your backpack is empty.", 15, SOFT)
	elif restricted:
		text(directory, "Custom or modified items can only be sent to local characters.", 15, SOFT)
	elif not targets.is_empty():
		text(directory, "Choose a recipient", 15, SOFT)
	for target: Dictionary in targets:
		var local := target.has("local")
		var owner := "Local" if local else str(target.username) + (" · Online" if target.online else " · Offline")
		var label := "%s · %s\n%s" % [target.character.name, target.character.get("class",""), owner]
		var choose := action(directory, label, show_trade_form.bind(dialog, directory, actor, target, label, preselected, fixed_stack))
		choose.disabled = empty or (restricted and not local)
	if targets.is_empty():
		text(directory, "No other characters available. Create another character or join a party with another player.", 15, SOFT)
	if remote.is_empty():
		action(directory, "Online party", func():
			dialog.queue_free()
			go("Online"))
	add_child(dialog)
	dialog.popup_centered(Vector2i(1,1))
	fit_trade_dialog(dialog)
	var resize_trade := fit_trade_dialog.bind(dialog)
	resized.connect(resize_trade)
	dialog.tree_exiting.connect(func(): resized.disconnect(resize_trade))

func show_trade_form(dialog: ConfirmationDialog, directory: VBoxContainer, actor: Dictionary, target: Dictionary, label: String, preselected: int, fixed_stack: Dictionary) -> void:
	if not is_same(book.hero(), actor) or (preselected >= 0 and not is_same(bag_stack(preselected), fixed_stack)):
		dialog.queue_free()
		book.notice = "Your character or backpack changed. Reopen Trading."
		refresh(true)
		return
	var local := target.has("local")
	var indices: Array = []
	var names: Array = []
	for index in actor.bag.size():
		var stack: Dictionary = actor.bag[index]
		if not book.items.has(stack.id) or (not local and not online_item(stack.id)):
			continue
		indices.append(index)
		names.append("%s × %s" % [stack.qty,book.items[stack.id].name])
	var selected := indices.find(preselected) if preselected >= 0 else 0
	if names.is_empty() or selected < 0:
		text(directory, "No eligible items. Online offers require unmodified catalogue items.", 15, SOFT)
		return
	var stacks: Array = indices.map(func(i): return actor.bag[i])
	var ids: Array = stacks.map(func(stack): return stack.id)
	directory.hide()
	var viewport := directory.get_parent() as ScrollContainer
	viewport.scroll_vertical = 0
	var form := column(viewport, 6)
	text(form, "To " + label, 17, GOLD, true)
	action(form, "Change recipient", func():
		dialog.get_ok_button().hide()
		form.hide()
		form.queue_free()
		directory.show()
		viewport.scroll_vertical = 0)
	text(form, "Item", 14, GOLD)
	var picker := select_option(form, names, selected, func(_choice: int): pass)
	var full_name := text(form, names[selected], 14, SOFT)
	var fit_name := func():
		var font := picker.get_theme_font("font")
		full_name.visible = font.get_string_size(full_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, picker.get_theme_font_size("font_size")).x > picker.size.x - 48
	picker.resized.connect(fit_name)
	text(form, "Quantity", 14, GOLD)
	var amount := SpinBox.new()
	amount.min_value = 1
	amount.max_value = int(stacks[selected].qty)
	amount.value = 1
	form.add_child(amount)
	picker.item_selected.connect(func(index: int):
		full_name.text = names[index]
		fit_name.call()
		amount.max_value = int(stacks[index].qty)
		amount.value = 1)
	var payment := SpinBox.new()
	if not local:
		text(form, "Requested copper (0 = gift)", 14, GOLD)
	payment.visible = not local
	payment.max_value = 2000000000
	form.add_child(payment)
	text(form, "Transfers immediately between local characters." if local else "Items and copper transfer when the recipient accepts.", 14, SOFT)
	var hint := text(form, "", 14, GOLD)
	hint.hide()
	hint.minimum_size_changed.connect(func():
		if hint.visible: viewport.ensure_control_visible.call_deferred(hint))
	dialog.ok_button_text = "Send item" if local else "Send offer"
	dialog.get_ok_button().show()
	var submit := func():
		if not form.visible or dialog.is_queued_for_deletion():
			return
		hint.show()
		amount.apply()
		payment.apply()
		var choice := picker.selected
		var index: int = indices[choice]
		var stack := bag_stack(index)
		if not is_same(book.hero(), actor) or not is_same(stack, stacks[choice]) or stack.id != ids[choice] or int(stack.qty) < int(amount.value):
			hint.text = "Your character or backpack changed. Reopen Trading."
			return
		if local:
			if not is_same(book.actor_by_id(target.local.identity), target.local):
				hint.text = "This character is no longer available."
				return
			if not book.transfer(actor, index, target.local, int(amount.value)):
				hint.text = book.notice
				return
			selected_stack = -1
			dialog.queue_free()
			refresh(true)
		else:
			if online.busy:
				hint.text = "Sync in progress. Try again in a moment."
				return
			if online.token.is_empty() or online.conflict or not online.online_now or not online_item(stack.id):
				hint.text = "Check your connection, save and item before trading."
				return
			dialog.queue_free()
			online.offer_trade(target, str(actor.identity), str(stack.id), int(amount.value), int(payment.value))
			go("Online")
	dialog.confirmed.connect(submit)
	form.tree_exiting.connect(func(): dialog.confirmed.disconnect(submit))

func check_app_update() -> void:
	if update_checking:
		return
	var request := HTTPRequest.new()
	request.timeout = 12.0
	request.body_size_limit = 524288
	add_child(request)
	update_link = ""
	update_message = ""
	update_checking = true
	request.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		request.queue_free()
		finish_update_check(result, code, body))
	if request.request(RELEASE_API) != OK:
		request.queue_free()
		finish_update_check(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedByteArray())
	else:
		refresh(true)

func finish_update_check(result: int, code: int, body: PackedByteArray) -> void:
	update_checking = false
	update_message = "Update check unavailable. Try again when you’re online."
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		var release: Variant = JSON.parse_string(body.get_string_from_utf8())
		if release is Dictionary:
			var available: String = str(release.get("tag_name", "")).trim_prefix("v")
			var latest := numeric_version(available)
			if latest >= 0:
				var installed := numeric_version(str(ProjectSettings.get_setting("application/config/version")))
				if latest > installed:
					update_message = "Version %s is available." % available
					var suffix := "Android.apk" if OS.has_feature("android") else "Windows.exe" if OS.has_feature("windows") else "Web.zip"
					var filename := "Warcraft-Adventures-%s-%s" % [available, suffix]
					update_link = RELEASE_REPO + "/tag/v" + available
					for asset in release.get("assets", []):
						if asset is Dictionary and asset.get("name", "") == filename:
							update_link = RELEASE_REPO + "/download/v" + available + "/" + filename
							break
				else:
					update_message = "You’re up to date."
	refresh(true)

static func numeric_version(value: String) -> int:
	var parts := value.split(".")
	if parts.size() != 3:
		return -1
	var ranked := 0
	for part in parts:
		if not part.is_valid_int() or int(part) < 0 or int(part) > 9999:
			return -1
		ranked = ranked * 10000 + int(part)
	return ranked

func toggle_audio() -> void:
	book.audio_enabled = not book.audio_enabled
	if not book.audio_enabled:
		audio.stop()
		playing = ""
	book.save()
	refresh(true)

func toggle_effects() -> void:
	book.effects_enabled = not book.effects_enabled
	sound_effects.apply_settings(book.effects_enabled,book.effects_volume)
	book.save()
	refresh(true)

func toggle_mode() -> void:
	book.table_mode = not book.table_mode
	book.save()
	refresh(true)

func begin_creation() -> void:
	tab = "Characters"
	stage = 0
	preview_index = -1
	draft_faction = "" if book.hero().is_empty() else book.party[0].faction
	draft_race = []
	draft_class = []
	draft_name = ""
	draft_backstory = ""
	draft_kit = 0
	reset_draft_origin()
	draft_gender = "male"
	draft_zone = ""
	draft_bonus = "Strength"
	scores = {"Strength": 0, "Intellect": 0, "Spirit": 0, "Agility": 0}
	draft_backgrounds = [-1, -1]
	draft_signature = ""
	draft_racial_skill = ""
	draft_references = []
	draft_generation += 1
	reference_page = 0
	show_race_examples = false
	refresh()

func creation(parent: VBoxContainer) -> void:
	if stage == 0:
		front.faction(parent)
		return
	var steps := ["Faction", "Race", "Class", "Stats", "Finish"]
	var header := wood(parent, 10)
	corner_trim(header.get_parent())
	var intro := row(header, 8)
	var title_box := column(intro, 0)
	text(title_box, "Create a character", 31 if middle else 26, GOLD, true)
	text(title_box, draft_faction + "  ·  " + steps[stage], 13, SOFT)
	action(intro, "Back" if stage > 0 else "Cancel", creation_step.bind(stage - 1) if stage > 0 else go.bind("Party"))
	var trail := row(header, 4)
	for index in range(steps.size()):
		var step := action(trail, steps[index], creation_step.bind(index), index == stage)
		step.size_flags_horizontal = SIZE_EXPAND_FILL
		step.custom_minimum_size.y = 34
		step.add_theme_font_size_override("font_size", 11 if not middle else 13)
		step.disabled = index >= stage
		if index == stage:
			step.add_theme_stylebox_override("disabled", plaque(Color("#c39650")))
	match stage:
		1, 2: origin_workbench(parent)
		3: creation_stats(parent)
		4: creation_departure(parent)

func race_attributes(parent: VBoxContainer, race: Array) -> void:
	var stats: Array = Rules.RACES.get(race[0],Rules.RACES.Custom)
	var line := row(parent,3)
	var side := 25 if size.x < 410 or (wide and size.x < 1280) else 32
	var die := int(stats[1])
	var health := picture(line,"",Vector2.ONE*side)
	health.texture = panes.crop("Uncommon Dice",3,2,panes.SIDES.find(die))
	health.tooltip_text = "d%d Health"%die
	text(line," | +1",14,INK)
	var bonus := picture(line,"",Vector2.ONE*side)
	bonus.texture = panes.art(race[2]+" Stat Icon")
	bonus.tooltip_text = "+1 "+str(race[2])
	text(line," | %d ft"%stats[2],14,INK)
	var speed := picture(line,"",Vector2.ONE*side)
	speed.texture = panes.art("Dodge Icon")
	speed.tooltip_text = "Movement speed"
	for icon in [health,bonus,speed]:
		icon.mouse_filter = MOUSE_FILTER_PASS
		icon.accessibility_name = icon.tooltip_text
	text(parent,"Proficiency in any skill" if race[5]=="Any" else "%s skill proficiency"%race[5],14,INK)

func preview_race_class(race: Array, index: int) -> void:
	choose_race(race)
	preview_origin(index)

# Center (fractions of trimmed width and height) and outer ring diameter
# (fraction of width). Keep protruding decorations outside the measured ring.
const CREST_RINGS := {
	"Warrior": Vector3(.495,.558,.943), "Hunter": Vector3(.412,.468,.797),
	"Death Knight": Vector3(.573,.464,.786), "Rogue": Vector3(.502,.431,.946),
	"Druid": Vector3(.477,.577,.781), "Paladin": Vector3(.473,.509,.889),
	"Primalist": Vector3(.428,.454,.811), "Bard": Vector3(.502,.436,.717),
	"Mage": Vector3(.500,.499,.959), "Psion": Vector3(.442,.496,.855),
	"Priest": Vector3(.474,.542,.902)
}

func fit_crest(cell: Button, pitch: float, large: bool) -> void:
	var badge: TextureRect = cell.get_child(0)
	var caption: Label = cell.get_child(1)
	var ring: Vector3 = CREST_RINGS.get(caption.text,Vector3(.5,.5,1))
	var diameter := floorf((pitch-21)*.70)
	var native := badge.texture.get_size()
	badge.size = native * (diameter/(native.x*ring.z))
	badge.position = Vector2(pitch*.5,(pitch-21)*.5)-badge.size*Vector2(ring.x,ring.y)
	cell.custom_minimum_size = Vector2.ONE*pitch
	caption.add_theme_font_size_override("font_size",clampi(int(pitch/6.8),10,16 if large else 14))

func crest_choices(parent: VBoxContainer, jobs: Array, selected := -1, race: Array = []) -> void:
	var large := selected >= 0
	var group := column(parent,4)
	group.name = "OriginChoices" if large else "AvailableClasses"
	var columns := 3 if large else 4
	group.add_theme_constant_override("separation",0)
	var at := 0
	while at < jobs.size():
		var count := mini(columns,jobs.size()-at)
		var band := row(group,0)
		band.alignment = BoxContainer.ALIGNMENT_CENTER
		for slot in range(count):
			var job: Array = jobs[at]
			var title: String = job[0]
			var cell := Button.new()
			band.add_child(cell)
			cell.flat = true
			cell.accessibility_name = "Preview "+title
			cell.tooltip_text = title
			cell.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			var badge := picture(cell,"",Vector2.ZERO)
			badge.texture = panes.class_badge(("Rouge" if title=="Rogue" else title)+" Icon")
			badge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			var caption := text(cell,title,14 if large else 12,GOLD if large else INK)
			caption.mouse_filter = MOUSE_FILTER_IGNORE
			caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			caption.offset_top = -27
			caption.autowrap_mode = TextServer.AUTOWRAP_OFF
			if large:
				cell.pressed.connect(preview_origin.bind(at))
				if at == selected:
					caption.add_theme_color_override("font_color",Color.WHITE)
					cell.flat = false
					cell.add_theme_stylebox_override("normal",box(Color("#ffbe4118"),GOLD,28,2,0))
			else:
				cell.pressed.connect(preview_race_class.bind(race,at))
			at += 1
		var resize_band := func():
			var limit := clampf((size.y-250.0)/ceilf(float(jobs.size())/columns),105,192) if large else 110.0
			var pitch := floorf(minf(limit,band.size.x/columns))
			if pitch < 24: return
			for cell in band.get_children():
				fit_crest(cell,pitch,large)
		band.resized.connect(resize_band)

func origin_workbench(parent: VBoxContainer) -> void:
	panes.load_art()
	var catalog: Array = []
	var available: Array = []
	var index := preview_index
	if stage == 1:
		available = book.origins.get(draft_faction, [])
		for race: Array in available:
			catalog.append(creation_race_preview(race))
		if index < 0:
			index = maxi(0, available.find(draft_race))
	else:
		available = book.race_classes(draft_race)
		for role: Array in available:
			catalog.append([role[0], "res://assets/crests/%s.webp" % role[1], "%s and %s · Up to %s armor" % [role[2], role[3], Equipment.armor_limit(role[0])], role[4]])
		if index < 0:
			index = maxi(0, available.find(draft_class))
	if catalog.is_empty():
		var empty := wood(parent)
		text(empty, "This character catalog is unavailable.", 15)
		return
	index = clampi(index, 0, catalog.size() - 1)
	var selected: Array = catalog[index]
	var race_key := str(selected[0]) if stage == 1 else ""
	var frame := wood(parent, 15 if middle else 10, 0.76)
	corner_trim(frame.get_parent())
	var workbench: BoxContainer = row(frame, 12) if wide else column(frame, 10)
	var picker := column(workbench, 7)
	if wide:
		picker.size_flags_stretch_ratio = 0.85
	if stage == 1:
		creation_gender(picker)
	text(picker, "Choose your race" if stage == 1 else "Choose your class", 23, GOLD, true)
	if stage == 2:
		picker.size_flags_stretch_ratio = 1.4
		if not wide: action(flow(picker,6),"Choose "+str(selected[0]),choose_class.bind(available[index]),true)
		crest_choices(picker,available,index)
	else:
		var grid := GridContainer.new()
		grid.columns = 2 if wide else 4
		grid.name = "OriginChoices"
		grid.add_theme_constant_override("h_separation", 5)
		grid.add_theme_constant_override("v_separation", 5)
		picker.add_child(grid)
		for option_index in range(catalog.size()):
			var option: Array = catalog[option_index]
			origin_tile(grid, option[0], option[1], index == option_index, preview_origin.bind(option_index))

	var gallery_column := column(workbench, 8) if stage == 1 else column(frame,8)
	gallery_column.size_flags_stretch_ratio = 1.2
	var accent := faction_accent(draft_faction)
	var has_examples := stage == 1 and RACE_REFERENCES.has(race_key)
	if has_examples and (draft_references.is_empty() or show_race_examples):
		race_reference_gallery(gallery_column, race_key)
	else:
		var fallback: String = portrait_path(draft_race[1], draft_gender) if stage == 2 else selected[1]
		var race: String = draft_race[0] if stage == 2 else race_key
		character_reference(gallery_column, draft_references, fallback, accent, 280 if wide else 200, race)
	reference_controls(gallery_column, draft_references, {})
	if has_examples and not draft_references.is_empty():
		action(gallery_column, "My photos" if show_race_examples else "Race examples", func() -> void:
			show_race_examples = not show_race_examples
			refresh(true))
	var preview := paper(workbench, 14 if wide else 12)
	preview.size_flags_stretch_ratio = 0.85
	var description := preview
	var compact := false
	if stage == 1 and RACE_LEADERS.has(race_key):
		var layout := row(preview,8)
		layout.name = "RaceIntroduction"
		description = column(layout,9)
		compact = (size.x < 1350 if wide else size.x < 480)
		var portrait := column(layout,4)
		portrait.size_flags_stretch_ratio = .85 if compact else .92
		portrait.alignment = BoxContainer.ALIGNMENT_CENTER
		var speaker: String = RACE_LEADERS[race_key]
		var leader := show_npc_art(portrait,speaker)
		leader.custom_minimum_size.y = 169 if compact else 295
		var caption := text(portrait,speaker,14,INK,true)
		var title := text(portrait,"Leader of the "+LEADER_PEOPLES[race_key],12,Color("#674221"))
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text(description, selected[0], 29 if wide else 25, INK, true)
	if stage == 1:
		race_attributes(description,available[index])
	elif not str(selected[2]).is_empty():
		text(description, selected[2], 14, INK)
	if compact: description = preview
	if stage == 1 and not str(selected[4]).is_empty():
		text(description, selected[4], 14, INK)
	if stage == 1:
		creation_racials(description, race_key)
		rule(preview,INK)
		text(preview,"Classes",19,INK,true)
		crest_choices(preview,book.race_classes(available[index]),-1,available[index])
	if stage == 2:
		action(flow(preview, 6), "Choose " + str(selected[0]), choose_class.bind(available[index]), true)
	rule(preview, INK)
	var lore: String = book.racial_lore.get(race_key, "") if stage == 1 else book.class_lore.get(selected[0], "")
	if not lore.is_empty():
		var lore_heading := "Warcraft client lore"
		if race_key in ["Taunka", "Vrykul"]:
			lore_heading = "Warcraft Adventures lore"
		elif selected[0] == "Primalist":
			lore_heading = "Warcraft lore · Shaman"
		text(preview, lore_heading, 16, INK, true)
	text(preview, (lore if not lore.is_empty() else str(selected[3])).replace("|n", "\n"), 15, INK)
	if stage == 2 and not draft_race.is_empty():
		rule(preview, INK)
		var kit: Dictionary = book.class_kits.get(selected[0], {})
		var resource_actor := {"class": selected[0]}
		if Kit.resource_max(resource_actor) > 0:
			text(preview, "%s · %d maximum" % [Kit.resource(resource_actor), Kit.resource_max(resource_actor)], 15, INK)
		if not kit.is_empty():
			var specs := kit.keys()
			specs.erase("Shared")
			text(preview, "Specializations · " + ", ".join(specs), 14, INK)
		text(preview, draft_race[0], 19, INK, true)
		race_attributes(preview,draft_race)
		creation_racials(preview, draft_race[0])
	if stage == 1:
		action(flow(preview, 6), "Choose " + str(selected[0]), choose_race.bind(available[index]), true)

func preview_origin(index: int) -> void:
	if index != preview_index:
		race_reference_page = 0
	preview_index = index
	refresh(true)

func creation_racials(parent: VBoxContainer, race: String) -> void:
	var abilities := Racials.entries(book, race)
	if abilities.is_empty():
		return
	text(parent, "Racial abilities", 19, INK, true)
	for ability: Array in abilities:
		racial_ability_card(parent, ability, INK)

func racial_ability_card(parent: VBoxContainer, ability: Array, tint: Color, used: bool = false) -> void:
	var line := row(parent, 7)
	var image = picture(line, icon_path(ability[2]), Vector2(32, 32))
	if used: panes.shade(image)
	var title := column(line, 2)
	text(title, ability[1], 17, tint, true)
	text(title, Racials.schedule(ability), 13, tint)
	text(parent, ability[5], 14, tint)

func select_draft_gender(gender: String) -> void:
	draft_gender = gender
	refresh(true)

func creation_gender(parent: VBoxContainer) -> void:
	var portraits := row(parent, 5)
	portraits.name = "RaceGender"
	var group := ButtonGroup.new()
	for gender in ["male", "female"]:
		var label: String = gender.capitalize()
		var selector := action(portraits, "", select_draft_gender.bind(gender), false, "res://assets/ui/character-%s.png" % gender)
		selector.name = "Portrait" + label
		selector.accessibility_name = label + " portrait"
		selector.tooltip_text = label
		selector.custom_minimum_size = Vector2(52, 52)
		selector.add_theme_constant_override("icon_max_width", 44)
		selector.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		selector.toggle_mode = true
		selector.button_group = group
		selector.button_pressed = draft_gender == gender
		selector.add_theme_stylebox_override("normal", box(Color("#24150fe6"), Color("#755434"), 5, 1, 3))
		selector.add_theme_stylebox_override("hover", box(Color("#3a2518"), Color("#dca857"), 5, 2, 3))
		selector.add_theme_stylebox_override("pressed", box(Color("#493219"), Color("#ffdb89"), 5, 2, 3))

func creation_race_preview(race: Array) -> Array:
	var bonus := "+1 to a chosen stat" if race[2] == "Any" else "+1 " + str(race[2])
	var ancestry: Array = Rules.RACES.get(race[0], Rules.RACES.Custom)
	var choices := "Proficiency in any skill" if race[5] == "Any" else "Proficiency in a %s skill" % race[5]
	var feature: String = str(ancestry[3]) if Racials.entries(book, race[0]).is_empty() else ""
	return [race[0], portrait_path(race[1], draft_gender), "d%d Health  ·  %s\n%s  ·  %d ft" % [ancestry[1], bonus, choices, ancestry[2]], race[4], feature]

func origin_tile(parent: Container, label: String, path: String, selected: bool, callback: Callable) -> Button:
	var tile := action(parent, "", callback, selected)
	tile.tooltip_text = label
	tile.accessibility_name = "Preview " + label
	tile.size_flags_horizontal = SIZE_EXPAND_FILL
	tile.custom_minimum_size.y = (99 if wide and not short_window else 82) if stage == 2 else 83 if wide and not short_window else 66
	var contents := VBoxContainer.new()
	tile.add_child(contents)
	contents.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	contents.mouse_filter = MOUSE_FILTER_IGNORE
	contents.alignment = BoxContainer.ALIGNMENT_CENTER
	contents.add_theme_constant_override("separation", 2)
	var diameter := 47 if wide and not short_window else 35
	if stage == 2:
		diameter = 70 if wide and not short_window else 54
	var portrait := picture(contents, "" if stage == 1 else path, Vector2(diameter, diameter))
	if stage == 1:
		portrait.texture = race_badge(path)
	var caption := text(contents, label, 11 if not middle else 13)
	caption.mouse_filter = MOUSE_FILTER_IGNORE
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return tile

func screen_race() -> String:
	if stage == 1:
		var races: Array = book.origins.get(draft_faction, [])
		if not races.is_empty():
			var index := preview_index if preview_index >= 0 else races.find(draft_race)
			return str(races[clampi(index, 0, races.size() - 1)][0])
	elif stage >= 2 and not draft_race.is_empty():
		return str(draft_race[0])
	elif stage < 0 and tab in ["Party","Pack","Spells","Atlas","World","Log"]:
		return str(book.hero().get("race",""))
	elif stage < 0 and tab == "Characters":
		return str(front.selected_member().get("race", ""))
	return ""

func add_race_backdrop(parent: Control, race: String, layer_name: String) -> TextureRect:
	if race.is_empty():
		return null
	var art_name: String = {"Troll": "darkspear"}.get(race, race.to_snake_case())
	var path := "res://assets/race-backgrounds/%s.webp" % art_name
	if texture(path) == null:
		return null
	var backdrop := picture(parent, path, Vector2.ZERO, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	var blur := ShaderMaterial.new()
	blur.shader = RaceBackdrop
	# The cubic kernel has a two-texel radius, 32px at a 1024px reference at 50%.
	# Filter once per race, independent of window resolution and orientation.
	var radius := 64.0 * SCREEN_RACE_BLUR
	if not backdrop_cache.has(path):
		var image := backdrop.texture.get_image()
		if image.is_compressed(): image.decompress()
		var dims := Vector2(image.get_size())
		var reduced := (dims * (2.0 * 1024.0 / (radius * maxf(dims.x,dims.y)))).round()
		image.resize(int(reduced.x),int(reduced.y),Image.INTERPOLATE_TRILINEAR)
		image.clear_mipmaps()
		backdrop_cache[path] = ImageTexture.create_from_image(image)
	blur.set_shader_parameter("filtered_scene",backdrop_cache[path])
	backdrop.material = blur
	backdrop.name = layer_name
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return backdrop

func reference_stage(parent: Node, height: float, race: String) -> Control:
	var stage_surface := Control.new()
	stage_surface.custom_minimum_size.y = height
	stage_surface.clip_contents = true
	stage_surface.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(stage_surface)
	add_race_backdrop(stage_surface, race, "RaceBackdrop")
	return stage_surface

func race_reference_gallery(parent: VBoxContainer, race: String) -> void:
	var references: Array = []
	for sheet: Array in RACE_REFERENCES.get(race, []):
		var index := 1
		var extension := "webp" if int(sheet[0]) in [17, 18] else "png"
		var path := "res://assets/race-portraits/%d-%d.%s" % [sheet[0], index, extension]
		while has_art(path):
			var cutout := "res://assets/race-portraits/%d-%d-cutout.webp" % [sheet[0], index]
			references.append([cutout if has_art(cutout) else path, sheet[1]])
			index += 1
			path = "res://assets/race-portraits/%d-%d.%s" % [sheet[0], index, extension]
	if references.is_empty():
		return
	var gallery_frame := wood(parent, 8)
	var toolbar := row(gallery_frame, 6)
	var caption := text(toolbar, "", 16, GOLD, true)
	caption.size_flags_horizontal = SIZE_EXPAND_FILL
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var art := RaceReferenceArt.new()
	art.name = "RaceReferenceArt"
	var approximate_width := size.x * (0.55 if wide else 1.0) - (160 if short_window else 72)
	var stage_surface := reference_stage(gallery_frame, clampf(approximate_width * 9.0 / 16.0, 135, 170 if short_window else 330), race)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = MOUSE_FILTER_PASS if references.size() > 1 else MOUSE_FILTER_IGNORE
	stage_surface.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var strip := ScrollContainer.new()
	strip.name = "RaceExampleStrip"
	strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	gallery_frame.add_child(strip)
	var thumbnails := row(strip, 4)
	var thumbnail_buttons: Array[TextureButton] = []
	var show_page := func(offset: int) -> void:
		race_reference_page = posmod(race_reference_page + offset, references.size())
		var reference: Array = references[race_reference_page]
		var title: String = reference[1]
		caption.text = "%s  ·  %d / %d" % [title, race_reference_page + 1, references.size()] if references.size() > 1 else title
		art.texture = texture(reference[0])
		art.accessibility_name = "%s character reference" % title
		for index in range(thumbnail_buttons.size()):
			thumbnail_buttons[index].modulate = Color.WHITE if index == race_reference_page else Color("#ac9885")
		if not thumbnail_buttons.is_empty():
			strip.ensure_control_visible.call_deferred(thumbnail_buttons[race_reference_page])
	if references.size() > 1:
		var previous := action(toolbar, "‹", show_page.bind(-1))
		previous.name = "PreviousRaceReference"
		previous.accessibility_name = "Previous race reference"
		previous.tooltip_text = previous.accessibility_name
		var next := action(toolbar, "›", show_page.bind(1))
		next.name = "NextRaceReference"
		next.accessibility_name = "Next race reference"
		next.tooltip_text = next.accessibility_name
		for arrow in [previous, next]:
			arrow.custom_minimum_size = Vector2(44, 44)
			arrow.add_theme_font_size_override("font_size", 24)
		art.page_swiped.connect(show_page)
		for index in range(references.size()):
			var thumb := TextureButton.new()
			thumb.name = "RaceExample%d" % index
			thumb.texture_normal = texture(references[index][0])
			thumb.ignore_texture_size = true
			thumb.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
			thumb.custom_minimum_size = Vector2(49, 50)
			thumb.tooltip_text = "%s example %d" % [references[index][1], index + 1]
			thumb.accessibility_name = thumb.tooltip_text
			thumb.pressed.connect(func() -> void: show_page.call(index - race_reference_page))
			thumbnails.add_child(thumb)
			thumbnail_buttons.append(thumb)
	else:
		strip.hide()
	show_page.call(0)

func origin_medallion(parent: Container, path: String, accent: Color, diameter: float) -> void:
	var crest := Control.new()
	crest.custom_minimum_size = Vector2.ONE * diameter
	if parent is VBoxContainer:
		crest.size_flags_horizontal = SIZE_SHRINK_CENTER
	crest.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(crest)
	crest.draw.connect(func() -> void:
		var center := crest.size * 0.5
		var radius := diameter * 0.46
		crest.draw_circle(center + Vector2(0, 3), radius + 2, Color("#342111a9"))
		crest.draw_circle(center, radius, Color("#7d4a20"))
		crest.draw_circle(center, radius - 3, Color("#f2c87a"))
		crest.draw_circle(center, radius - 7, Color("#6d4525"))
		crest.draw_circle(center, radius - 10, accent.darkened(0.4))
		for index in range(8):
			var point := center + Vector2.from_angle(index * TAU / 8.0) * (radius - 6)
			crest.draw_circle(point, 2.4, Color("#fff0b3")))
	var portrait := picture(crest, "", Vector2.ZERO)
	portrait.name = "MedallionCrest"
	var art := crest_art(path)
	if art.is_empty():
		return
	portrait.texture = art.texture
	var fit: Vector2 = art.bounds * ((diameter * 0.46 - 10.0) / art.radius) * 0.5
	portrait.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	portrait.offset_left = -fit.x
	portrait.offset_top = -fit.y
	portrait.offset_right = fit.x
	portrait.offset_bottom = fit.y

func crest_art(path: String) -> Dictionary:
	if not medallion_art.has(path):
		var source := texture(path)
		if source == null:
			return {}
		var pixels := source.get_image()
		var bounds := pixels.get_used_rect()
		if not bounds.has_area():
			return {}
		var center := Vector2(bounds.get_center())
		var radius_squared := 1.0
		for y in range(bounds.position.y, bounds.end.y):
			for x in range(bounds.position.x, bounds.end.x):
				if pixels.get_pixel(x, y).a > 0.075:
					radius_squared = maxf(radius_squared, center.distance_squared_to(Vector2(x, y)))
		var cropped := AtlasTexture.new()
		cropped.atlas = source
		cropped.region = Rect2(bounds)
		cropped.filter_clip = true
		medallion_art[path] = {"texture": cropped, "radius": sqrt(radius_squared), "bounds": Vector2(bounds.size)}
	return medallion_art[path]

func creation_step(destination: int) -> void:
	preview_index = -1
	race_reference_page = 0
	stage = destination
	refresh()

func choose_faction(faction: String) -> void:
	if faction in ["Alliance","Horde"]: sound_effects.play_effect(faction.to_lower())
	if draft_faction != faction:
		draft_race = []
		draft_zone = ""
	draft_faction = faction
	creation_step(1)

func choose_race(race: Array) -> void:
	if draft_race != race:
		draft_racial_skill = ""
		if not draft_class in book.race_classes(race):
			draft_class = []
			draft_kit = 0
			reset_draft_origin()
	draft_race = race
	if draft_gender=="male" and race[0] in ["Human","Orc"]:
		sound_effects.play_effect(race[0].to_lower())
	creation_step(2)

func choose_class(job: Array) -> void:
	if not job in book.race_classes(draft_race):
		return
	if draft_class != job:
		draft_kit = 0
		reset_draft_origin()
	draft_class = job
	creation_step(3)

func remaining_points() -> int:
	var remaining := 4
	for val in scores.values():
		remaining -= int(val)
	return remaining

func adjust_stat(stat: String, delta: int) -> void:
	scores[stat] += delta
	if delta>0: sound_effects.play_effect("stat")
	refresh(true)

func creation_stats(parent: VBoxContainer) -> void:
	var sides := half(parent, true)
	var stat_card := wood(sides[0])
	corner_trim(stat_card.get_parent())
	var bonus: String = draft_bonus if draft_race[2] == "Any" else draft_race[2]
	heading(stat_card, "Assign your points", "%d points remaining  ·  Four choices + one racial point" % remaining_points())
	for stat in ChronicleScript.STATS:
		var line := row(stat_card, 5)
		picture(line, icon_path(STAT_ICONS[ChronicleScript.STATS.find(stat)]), Vector2(29, 29))
		var label := column(line, 2)
		text(label, stat, 20, GOLD, true)
		if middle:
			text(label, STAT_HELP[stat], 13, SOFT)
		var minus := action(line, "−", adjust_stat.bind(stat, -1))
		minus.custom_minimum_size.x = 44
		minus.disabled = scores[stat] <= 0
		var stat_label := text(line, "%s" % (str(scores[stat]) + (" +1" if stat == bonus else "")), 20, CREAM)
		stat_label.custom_minimum_size.x = 49
		stat_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var plus := action(line, "+", adjust_stat.bind(stat, 1))
		plus.custom_minimum_size.x = 44
		plus.disabled = remaining_points() == 0
	var skills: Array = ["Choose a skill"]
	skills.append_array(book.racial_skills(draft_race))
	text(stat_card, "Skill proficiency · advantage", 16, GOLD)
	var picker := select_option(stat_card, skills, maxi(0, skills.find(draft_racial_skill)), func(index: int) -> void:
		draft_racial_skill = skills[index] if index > 0 else ""
		refresh(true))
	picker.name = "AncestrySkill"
	var next := action(stat_card, "Choose a starting location", creation_step.bind(4), true)
	next.disabled = remaining_points() != 0 or draft_racial_skill.is_empty()
	var totals := paper(sides[1])
	var final_scores := scores.duplicate()
	final_scores[bonus] += 1
	origin_medallion(totals, "res://assets/crests/%s.webp" % draft_class[1], Color("#536da1") if draft_faction == "Alliance" else Color("#973b2a"), 144)
	text(totals, "%s %s" % [draft_race[0], draft_class[0]], 28, INK, true)
	text(totals, "Primary: %s\nSecondary: %s" % [draft_class[2], draft_class[3]], 16, INK)
	rule(totals, INK)
	var ancestry: Array = Rules.RACES.get(draft_race[0], Rules.RACES.Custom)
	text(totals, "%d starting health · d%d recovery" % [book.starting_health(final_scores, int(ancestry[0])), ancestry[1]], 18, INK, true)
	var investment := int(final_scores[draft_class[2]]) + int(final_scores[draft_class[3]])
	text(totals, "%d / 5 class points  ·  %s" % [investment, "Choose a specialization in the Spellbook" if investment == 5 else "Specialize at five"], 16, INK)
	text(totals, "Roll d20 and add the chosen stat for checks. Strength counts twice toward your starting health.", 15, INK)

func creation_departure(parent: VBoxContainer) -> void:
	var split := half(parent, true)
	var card := wood(split[0])
	corner_trim(card.get_parent())
	heading(card, "Ready to depart", "%s %s  ·  %s" % [draft_race[0], draft_class[0], draft_faction])
	text(card, "Your origin grants two basic class abilities and starting equipment.", 15, CREAM)
	var options: Array = HOME_ZONES[draft_faction].duplicate()
	if not book.party.is_empty() and not options.has(book.location):
		options.append(book.location)
	if draft_zone.is_empty() or not options.has(draft_zone):
		draft_zone = options[0]
	text(card, "Character name", 15, SOFT)
	var entry := field(card, "Name your character", draft_name, 36)
	entry.name = "CharacterName"
	entry.accessibility_name = "Character name"
	text(card, "Backstory", 15, SOFT)
	var story := TextEdit.new()
	story.name = "CharacterBackstory"
	story.accessibility_name = "Backstory"
	story.placeholder_text = "Where did your character come from?"
	story.custom_minimum_size.y = 104
	story.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	story.text = draft_backstory
	card.add_child(story)
	story.text_changed.connect(func() -> void: draft_backstory = story.text)
	story.focus_exited.connect(func() -> void: draft_backstory = story.text)
	text(card, "Starting location", 15, SOFT)
	var names := []
	for id in options:
		names.append(zone_name(id))
	var ticket := paper(split[1])
	character_reference(ticket, draft_references, portrait_path(draft_race[1], draft_gender), faction_accent(draft_faction), 230 if wide else 150, draft_race[0])
	reference_controls(ticket, draft_references, {})
	text(ticket, "Your first journey", 25, INK, true)
	var destination := text(ticket, zone_name(draft_zone), 19, INK)
	select_option(card, names, options.find(draft_zone), func(index: int) -> void:
		draft_zone = options[index]
		destination.text = zone_name(draft_zone))
	var origin_finish: Array = [null]
	var update_finish := func() -> void:
		if is_instance_valid(origin_finish[0]):
			origin_finish[0].disabled = draft_name.strip_edges().is_empty() or book.resolve_origin(draft_class[0], draft_origin_selection()).is_empty()
	class_origin_picker(card, update_finish)
	var background_names: Array = ["Choose later"]
	for background: Array in Rules.BACKGROUNDS:
		background_names.append(background[0])
	for index in range(2 if draft_race[0] == "Human" else 1):
		var slot := index
		text(card, "Background" if index == 0 else "Second background", 14, SOFT)
		select_option(card, background_names, draft_backgrounds[slot] + 1, func(value: int) -> void:
			draft_backgrounds[slot] = value - 1)
	text(card, "Signature skill", 14, SOFT)
	var signature := field(card, "Name a signature skill", draft_signature, 100)
	signature.name = "CharacterSignature"
	signature.accessibility_name = "Signature skill"
	signature.text_changed.connect(func(value: String) -> void: draft_signature = value)
	var submit := func() -> void:
		draft_name = entry.text
		draft_backstory = story.text
		draft_signature = signature.text
		await create_from_draft()
	var finish := action(card, "Create character", submit, true)
	origin_finish[0] = finish
	update_finish.call()
	entry.text_changed.connect(func(value: String) -> void:
		draft_name = value
		update_finish.call())
	entry.text_submitted.connect(func(_value: String) -> void:
		if not finish.disabled:
			submit.call())

func reset_draft_origin() -> void:
	draft_origin = 0
	draft_origin_package = 0
	draft_origin_abilities = ["", ""]
	draft_origin_name = ""

func draft_origin_selection() -> Dictionary:
	return {"choice":draft_origin, "package":draft_origin_package, "abilities":draft_origin_abilities.duplicate(), "name":draft_origin_name}

func class_origin_picker(card: VBoxContainer, changed: Callable) -> void:
	var options := book.origin_options(draft_class[0])
	if options.is_empty(): return
	var names: Array = options.map(func(option): return option.name)
	names.append("Custom")
	text(card, "Class Origin", 18, GOLD, true)
	var panel := column(card, 6)
	var picker := select_option(card, names, draft_origin, func(index: int) -> void:
		draft_origin = index
		draft_origin_package = 0
		draw_origin_details(panel, changed)
		changed.call())
	picker.name = "ClassOrigin"
	card.move_child(picker, panel.get_index())
	draw_origin_details(panel, changed)

func draw_origin_details(panel: VBoxContainer, changed: Callable) -> void:
	clear_group(panel)
	var job: String = draft_class[0]
	var options := book.origin_options(job)
	var custom := draft_origin == options.size()
	if custom:
		text(panel, "Choose any two different basic abilities.", 15, CREAM)
		var origin_name := field(panel,"Custom origin name (optional)",draft_origin_name,36)
		origin_name.name = "CustomOriginName"
		origin_name.text_changed.connect(func(value: String): draft_origin_name = value)
		var names: Array = [ "Choose an ability" ]
		for ability: Dictionary in book.origin_basics(job): names.append(ability.name)
		var selects: Array = []
		var progress := text(panel,"",14,GOLD)
		progress.name = "OriginAbilityCount"
		var sync := func() -> void:
			for slot in range(selects.size()):
				for i in range(1,names.size()):
					selects[slot].set_item_disabled(i,names[i] == draft_origin_abilities[1-slot])
			progress.text = "%d / 2 abilities selected" % draft_origin_abilities.filter(func(value): return value != "").size()
			changed.call()
		for slot in range(2):
			var choice := slot
			var select := select_option(panel,names,maxi(0,names.find(draft_origin_abilities[slot])),func(index: int):
				draft_origin_abilities[choice] = "" if index == 0 else names[index]
				sync.call())
			select.name = "OriginAbility%d" % (slot+1)
			selects.append(select)
		sync.call()
	else:
		var option: Dictionary = options[draft_origin]
		text(panel,option.description,14,SOFT)
		text(panel,"Learn: " + " · ".join(option.abilities),15,CREAM)
	var packages := book.origin_packages(job,draft_origin)
	if packages.is_empty(): return
	draft_origin_package = clampi(draft_origin_package,0,packages.size()-1)
	text(panel,"Starting equipment",14,SOFT)
	if packages.size() > 1:
		var package_picker := select_option(panel,packages.map(func(ids): return starter_gear_text(ids)),draft_origin_package,func(index: int):
			draft_origin_package = index
			changed.call())
		package_picker.name = "OriginEquipment"
	else:
		text(panel,starter_gear_text(packages[0]),14,CREAM)

func starter_gear_text(ids: Array) -> String:
	var names := PackedStringArray()
	for id: String in ids:
		if book.items.has(id):
			names.append(str(book.items[id].name))
	return " · ".join(names)

func create_from_draft() -> void:
	var trimmed := draft_name.strip_edges()
	if trimmed.is_empty() or stage != 4 or remaining_points() != 0:
		return
	if not draft_class in book.race_classes(draft_race) or not draft_racial_skill in book.racial_skills(draft_race):
		creation_step(3)
		return
	if book.resolve_origin(draft_class[0], draft_origin_selection()).is_empty(): return
	var final_scores := scores.duplicate()
	final_scores[draft_bonus if draft_race[2] == "Any" else draft_race[2]] += 1
	(await book.create_hero(trimmed, draft_faction, draft_race, draft_class, final_scores, draft_zone, draft_backgrounds.slice(0, 2 if draft_race[0] == "Human" else 1), draft_signature, draft_gender, draft_references,
		{"backstory": draft_backstory.left(4000), "origin": draft_origin_selection(), "racial_skill": draft_racial_skill}))
	stage = -1
	go("Party")


func atlas(parent: VBoxContainer) -> void:
	if not zone_id.is_empty():
		zone_screen(parent)
		return
	var top := wood(parent, 12)
	heading(top, "Atlas of Azeroth", "Choose a zone to open its map, contacts, and quest board.")
	if not gallery.is_empty():
		var title := {"world": "Azeroth", "easternkingdoms": "Eastern Kingdoms", "kalimdor": "Kalimdor", "northrend": "Northrend"}
		text(top, title.get(gallery, "Illustrated map"), 23, GOLD, true)
		show_map(top, gallery, [])
		action(top, "Close map", func() -> void:
			gallery = ""
			refresh())
		return
	var split := half(parent, true)
	var world := wood(split[0], 12)
	show_map(world, "world", [])
	var views := flow(world)
	action(views, "World map", open_gallery.bind("world"))
	action(views, "Eastern Kingdoms", open_gallery.bind("easternkingdoms"))
	action(views, "Kalimdor", open_gallery.bind("kalimdor"))
	action(views, "Northrend", open_gallery.bind("northrend"))
	var directory := wood(split[1], 12)
	text(directory, "Zone directory", 25, GOLD, true)
	var find := field(directory, "Search for a zone", atlas_query)
	var results_scroll := ScrollContainer.new()
	results_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	results_scroll.custom_minimum_size.y = 332 if wide else 300
	directory.add_child(results_scroll)
	atlas_results = column(results_scroll, 5)
	find.text_changed.connect(func(value: String) -> void:
		atlas_query = value
		fill_atlas())
	fill_atlas()

func fill_atlas() -> void:
	clear_group(atlas_results)
	var ids := book.zones.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		return zone_name(a).naturalnocasecmp_to(zone_name(b)) < 0)
	var featured := ["9", "363", "12", "14", "132", "154"]
	if atlas_query.strip_edges().is_empty():
		for id in featured:
			ids.erase(id)
		ids = featured + ids
	var found := 0
	for id in ids:
		var zone: Dictionary = book.zones.get(id, {})
		if zone.is_empty() or zone.name.length() < 2 or (not atlas_query.strip_edges().is_empty() and not zone.name.to_lower().contains(atlas_query.strip_edges().to_lower())):
			continue
		if not zone.get("npcs", 0) and not zone.get("quests", 0) and str(zone.get("map", "")).is_empty():
			continue
		var button := action(atlas_results, "%s   ·   %d quests" % [zone.name, zone.quests], open_zone.bind(id), book.location == id)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		found += 1
	if not found:
		text(atlas_results, "No zones match your search.", 15, SOFT)

func open_gallery(which: String) -> void:
	gallery = which
	refresh()

func open_zone(id: String, return_to: String = "Atlas") -> void:
	services.reset()
	if not book.zones.has(id):
		return
	panes.reset()
	tab = "Atlas"
	zone_return = return_to
	stage = -1
	gallery = ""
	zone_id = id
	quest_id = ""
	contact = {}
	contact_query = ""
	contact_filter = "All contacts"
	zone_panel = "Quests"
	book.notice = ""
	refresh()

func back_to_atlas() -> void:
	zone_id = ""
	contact = {}
	go(zone_return)

func local_region(id: String) -> bool:
	return WorldAtlas.region(book.location) == WorldAtlas.region(id)

func visible_contact(npc: Dictionary) -> bool:
	return local_region(world_zone if tab=="World" else zone_id) or book.table_mode or book.met.has(str(int(npc.id))) or ((book.location == zone_id or book.marked_regions.has(zone_id)) and contact_quest_marker(npc) != "")

func contact_quest_marker(npc: Dictionary) -> String:
	if npc.end.any(func(id: Variant) -> bool: return quest_display_status(str(int(id))) == "Ready"):
		return "?"
	if npc.start.any(func(id: Variant) -> bool: return book.quest_block(str(int(id))).is_empty()):
		return "!"
	if npc.end.any(func(id: Variant) -> bool: return book.quest_state(id) == "Active"):
		return "silver"
	return ""

func quest_display_status(id: String) -> String:
	var status := book.quest_state(id)
	if status == "Active" and book.objectives_met(id):
		return "Ready"
	return status if not status.is_empty() else "Available"

func zone_screen(parent: VBoxContainer) -> void:
	var zone: Dictionary = book.zones[zone_id]
	var data := book.zone_data(zone_id)
	if not contact.is_empty():
		contact_screen(parent)
		return
	var header := wood(parent, 10)
	var strip := row(header, 9)
	var views := flow(header, 4)
	action(views, "Quest log", go.bind("Log"))
	action(views, "World map", go.bind("World"))
	if zone_return != "Journal":
		action(views, "‹ Atlas", back_to_atlas)
	var heading_box := column(strip, 2)
	text(heading_box, zone.name, 29 if middle else 23, GOLD, true)
	text(heading_box, WorldAtlas.continent_name(int(zone.continent)), 13, SOFT)
	if not book.hero().is_empty() and book.location != zone_id:
		action(strip if middle else header, "Travel here", travel_current, true)
	var split := half(parent, true)
	var chart := wood(split[0], 10)
	var npcs: Array = data.get("npcs", []).duplicate()
	if zone_id in ["9", "363"]:
		var guide := 197 if zone_id == "9" else 3143
		for index in range(npcs.size()):
			if int(npcs[index].id) == guide:
				npcs.push_front(npcs.pop_at(index))
				break
	var map_name := local_map_name(zone_id)
	var available_map := local_region(zone_id) or book.table_mode or book.visited.has(zone_id) or book.marked_regions.has(zone_id) or book.hero().is_empty()
	if not available_map:
		text(chart, "Visit this zone to unlock its map.", 16, SOFT)
	elif not map_name.is_empty():
		var pins := npcs
		show_map(chart, map_name, pins)
		
	else:
		show_map(chart, regional_map(int(zone.continent)), [], [], Callable(), region_focus(int(zone.continent), zone_id))
		text(chart, "Regional overview", 13, SOFT)
	if WorldAtlas.STARTERS.has(zone_id):
		var region := WorldAtlas.region(zone_id)
		action(chart,"‹ "+zone_name(region),open_zone.bind(region,"Journal"))
	for subzone: String in WorldAtlas.SUBREGIONS.get(zone_id, []):
		if book.zones.has(subzone):
			action(chart, zone_name(subzone), open_zone.bind(subzone, "Journal"))
	var list := wood(split[1], 10)
	var tabs := row(list, 4)
	var panels := ["Quests", "Contacts"]
	if book.table_mode:
		panels.append("Records")
	if zone_panel not in panels:
		zone_panel = "Quests"
	for panel: String in panels:
		var button := action(tabs, panel, show_zone_panel.bind(panel), zone_panel == panel)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 13)
	match zone_panel:
		"Contacts": zone_contacts(list, npcs)
		"Records": zone_quest_records(list, data.get("quests", []))
		_: active_zone_quests(list, npcs)

func show_zone_panel(panel: String) -> void:
	zone_panel = panel
	refresh(true)

func regional_map(continent: int) -> String:
	return WorldAtlas.continent_map(continent)

func local_map_name(id: String) -> String:
	var atlas: Dictionary = book.npc_locations.get(id,{})
	if atlas.get("survey",false): return "survey"
	if id in WorldAtlas.INSETS: return atlas.parent
	return "dalaran" if id == "4395" else str(book.zones.get(id, {}).get("map", ""))

func region_focus(continent: int, id: String) -> Vector2:
	return WorldAtlas.REGIONS.get(continent, {}).get(id, Vector2(-1, -1))

func active_quest_contacts(npcs: Array) -> Array:
	var contacts := []
	for npc: Dictionary in npcs:
		for entry in npc.start + npc.end:
			var progress: Dictionary = book.journal.get(str(int(entry)), {})
			if progress.get("state", "") in ["Active", "Ready"]:
				contacts.append(npc)
				break
	return contacts

func active_zone_quests(parent: VBoxContainer, npcs: Array) -> void:
	text(parent, "Quest givers & journal", 24, GOLD, true)
	var entries := zone_list(parent)
	text(entries, "Local quest contacts", 18, GOLD, true)
	for npc: Dictionary in npcs:
		if not visible_contact(npc):
			continue
		var marker := contact_quest_marker(npc)
		if not marker.is_empty():
			var button := action(entries, ("?" if marker == "silver" else marker) + "   " + npc.name, open_contact.bind(npc,true), marker == "?")
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			if marker == "silver":
				button.add_theme_color_override("font_color", Color("#bec5d4"))
				button.tooltip_text = "Quest in progress"
	text(entries, "Your quests here", 18, GOLD, true)
	var count := 0
	for id in book.journal:
		var record: Dictionary = book.journal[id]
		var quest: Dictionary = book.quests.get(id, {})
		if record.state not in ["Active", "Ready"] or quest.is_empty():
			continue
		if record.get("zone") != zone_id and not quest.get("zones", []).has(float(zone_id)):
			continue
		quest_link(entries, quest)
		count += 1
		if record.state == "Active" and not quest.objectives.is_empty():
			for index in range(quest.objectives.size()):
				var objective: Array = quest.objectives[index]
				text(entries, "%d / %d  %s" % [quest_progress_value(record, index), objective[1], objective[0]], 13, SOFT)
	if count == 0:
		text(entries, "Your party has no active quests here.", 14, SOFT)
		for npc: Dictionary in npcs:
			if visible_contact(npc) and not npc.start.is_empty() and int(npc.id) in [197, 3143]:
				action(entries, "Meet " + npc.name, open_contact.bind(npc), true)
				return
		action(entries, "Browse local contacts", show_zone_panel.bind("Contacts"))

func zone_contacts(list: VBoxContainer, npcs: Array) -> void:
	var header := row(list, 6)
	var title := text(header, "Local contacts", 23, GOLD, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	action(header, "Filter", func() -> void:
		contact_options = not contact_options
		refresh(true), contact_options)
	var find: LineEdit
	if contact_options:
		find = field(list, "Find a contact", contact_query)
		var filters := ["All contacts", "Quest givers", "Vendors", "Trainers", "Met"]
		if book.table_mode: filters.append("Visiting vendors")
		select_option(list, filters, filters.find(contact_filter), func(index: int) -> void:
			contact_filter = filters[index]
			fill_contacts(npcs))
	contact_results = zone_list(list)
	if is_instance_valid(find):
		find.text_changed.connect(func(value: String) -> void:
			contact_query = value
			fill_contacts(npcs))
	fill_contacts(npcs)

func zone_quest_records(parent: VBoxContainer, quests: Array) -> void:
	text(parent, "Zone quest records", 24, GOLD, true)
	var entries := zone_list(parent)
	if quests.is_empty():
		text(entries, "No quest records are assigned to this zone.", 14, SOFT)
	for id in quests:
		var quest: Dictionary = book.quests.get(str(int(id)), {})
		if not quest.is_empty():
			quest_link(entries, quest)

func zone_list(parent: Node) -> VBoxContainer:
	var results := ScrollContainer.new()
	results.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	results.custom_minimum_size.y = clampf(size.y * 0.43, 130, 395) if wide else 182
	parent.add_child(results)
	return column(results, 5)

func travel_current() -> void:
	book.travel(zone_id)
	book.notice = "Your party arrived in " + zone_name(zone_id) + "."
	refresh(true)

func clear_group(group: Node) -> void:
	for child in group.get_children():
		group.remove_child(child)
		child.queue_free()

func fill_contacts(npcs: Array) -> void:
	clear_group(contact_results)
	var found := 0
	if contact_filter == "Visiting vendors": npcs = book.visiting_merchants()
	for npc: Dictionary in npcs:
		if npc.has("teaches") and not book.trainer_for(book.hero(),npc): continue
		var school := book.trainer_school(book.hero(),npc,zone_id)
		if matching_roles(npc,"").is_empty() or (not contact_query.strip_edges().is_empty() and not (npc.name + " " + npc.role + " " + npc.get("vendor_type","") + " " + school).to_lower().contains(contact_query.strip_edges().to_lower())):
			continue
		match contact_filter:
			"Quest givers":
				if npc.start.is_empty() and npc.end.is_empty():
					continue
			"Vendors":
				if not services.is_vendor(npc):
					continue
			"Trainers":
				if not npc.role.contains("Trainer"):
					continue
			"Met":
				if not book.met.has(str(int(npc.id))):
					continue
		var label := ("!   " if not npc.start.is_empty() else "") + str(npc.name)
		var button := action(contact_results, label, open_contact.bind(npc), int(npc.id) == 197)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if NPC_ART.has(npc.name):
			button.icon = npc_face(npc.name)
			button.add_theme_constant_override("icon_max_width",48)
		if not school.is_empty():
			button.text += "  ·  " + school
			button.icon = services.school_icon(self,book.hero(),school)
		if npc.has("vendor_type"):
			button.text += "\n" + npc.vendor_type
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.tooltip_text = npc.role
		found += 1
	if not found:
		text(contact_results, "No matching contacts. The GM can reveal contacts from the zone directory.", 14, SOFT)

const MapRoles = preload("res://scripts/npc_map.gd")
var hidden_roles := {}

func matching_roles(npc: Dictionary, term: String) -> Array:
	if npc.name.begins_with("[DND]") or npc.name.begins_with("[PH]"): return []
	if not visible_contact(npc): return []
	var roles := MapRoles.roles(self,npc).filter(func(role): return not hidden_roles.has(role))
	if not term.strip_edges().is_empty():
		var search_text: String = " ".join([npc.name,npc.role,npc.get("vendor_type",""),book.trainer_school(book.hero(),npc,zone_id)," ".join(roles)])
		if search_text.findn(term.strip_edges())<0: return []
	return roles

func map_people(view, npcs: Array, term: String = "") -> void:
	var zone: String = world_zone if tab=="World" else zone_id
	var atlas: Dictionary = book.npc_locations.get(zone,{})
	var starter: Array = WorldAtlas.STARTERS.get(zone,[])
	view.pins.clear()
	for npc: Dictionary in npcs:
		var job := MapRoles.job(self,npc)
		if job!="" and job!=book.hero().get("class",""): continue
		var roles := matching_roles(npc,term)
		if roles.is_empty(): continue
		var key := book.reward_item_key(npc.id)
		var positions: Array = atlas.get("pins",{}).get(key,[])
		if positions.is_empty() and npc.pin.size()==2: positions = [npc.pin]
		if positions.is_empty(): continue
		var marker := ""
		if "Quests" in roles:
			marker = contact_quest_marker(npc)
			if marker.is_empty(): marker = "locked" if not npc.start.is_empty() else "silver"
		var group: String = roles[1] if roles.size()>1 and roles[0]=="Quests" else roles[0]
		var icon := MapRoles.icon(self,npc,group)
		var priority := 0 if marker=="?" else 1 if marker=="!" else 2 if group=="Class trainers" else 4 if group=="Other NPCs" else 3
		for pair in positions:
			var uv := Vector2(pair[0],pair[1])
			if not starter.is_empty():
				var area: Rect2 = starter[2]
				uv = (uv-area.position)/area.size
			view.pins.append({"uv":uv,"contact":npc,"marker":marker,"icon":icon,"group":group,"priority":priority})
	view.pins.sort_custom(func(a,b):return a.priority<b.priority)
	view.queue_redraw()

func choose_map_contact(people: Array) -> void:
	var popup := PopupPanel.new()
	popup.name = "NearbyContacts"
	add_child(popup)
	var view := ScrollContainer.new()
	view.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	popup.add_child(view)
	var list := wood(view,10)
	list.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
	text(list,"Nearby contacts",19,GOLD,true)
	for npc in people:
		var select := action(list,npc.name+"\n"+npc.get("vendor_type",npc.role),func():
			popup.hide()
			open_contact(npc))
		select.icon = services.portrait(self,npc)
		select.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		select.alignment = HORIZONTAL_ALIGNMENT_LEFT
		select.add_theme_constant_override("icon_max_width",40)
		select.add_theme_constant_override("h_separation",10)
		select.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		select.custom_minimum_size.y = 50
		select.add_theme_font_size_override("font_size",15)
	action(list,"Close",popup.hide)
	popup.popup_hide.connect(popup.queue_free)
	open_map_popup(popup,Vector2i(minf(410,get_viewport_rect().size.x-24),minf(get_viewport_rect().size.y*.72,130+people.size()*65)))

func map_filters(update: Callable) -> void:
	var popup := PopupPanel.new()
	popup.name = "MapFilters"
	add_child(popup)
	var box := wood(popup,10)
	var bar := row(box,5)
	var title := text(bar,"Map filters",20,GOLD,true)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	action(bar,"Done",popup.hide,true)
	var quick := row(box,5)
	var scroller := ScrollContainer.new()
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(scroller)
	var entries := column(scroller,2)
	scroller.follow_focus = true
	entries.size_flags_horizontal = SIZE_EXPAND_FILL
	var checks := {}
	for group in MapRoles.TYPES:
		var check := CheckBox.new()
		check.text = group
		check.custom_minimum_size.y = 39
		check.button_pressed = not hidden_roles.has(group)
		check.add_theme_font_override("font",reading_font)
		check.add_theme_font_size_override("font_size",16)
		check.add_theme_color_override("font_color",CREAM)
		check.add_theme_color_override("font_pressed_color",GOLD)
		entries.add_child(check)
		checks[group] = check
		check.toggled.connect(func(enabled):
			if enabled: hidden_roles.erase(group)
			else: hidden_roles[group] = true
			update.call())
	for preset in ["All","Quests","Vendors","Trainers"]:
		var option := action(quick,preset,func():
			hidden_roles.clear()
			for group in checks:
				var enabled: bool = preset=="All" or preset==group or (preset=="Vendors" and group in MapRoles.VENDORS) or (preset=="Trainers" and group in MapRoles.TRAINERS)
				checks[group].set_pressed_no_signal(enabled)
				if not enabled: hidden_roles[group] = true
			update.call())
		option.add_theme_font_size_override("font_size",13)
		option.custom_minimum_size.x = 0
		option.size_flags_horizontal = SIZE_EXPAND_FILL
	text(box,"Show NPCs with any checked role.",13,CREAM).autowrap_mode = TextServer.AUTOWRAP_OFF
	popup.popup_hide.connect(popup.queue_free)
	var bounds := Vector2i(minf(420,get_viewport_rect().size.x-16),minf(780,get_viewport_rect().size.y-42))
	open_map_popup(popup,bounds)

func open_map_popup(popup: PopupPanel, bounds: Vector2i) -> void:
	popup.popup_centered(bounds)
	# Scrollbars settle after the list has received its first layout pass.
	await get_tree().process_frame
	if is_instance_valid(popup) and popup.visible:
		popup.size = bounds
		popup.position = (Vector2i(get_viewport_rect().size)-bounds)/2

func show_map(parent: Node, map_name: String, npcs: Array, destinations: Array[Dictionary] = [], pick := Callable(), focus := Vector2(-1, -1)) -> void:
	var image_texture: Texture2D
	if map_name=="survey":
		var surface := GradientTexture2D.new()
		surface.width = 600
		surface.height = 400
		image_texture = surface
	else:
		image_texture = texture(WorldAtlas.art_path(map_name))
	if image_texture == null:
		return
	var current_area := world_zone if tab == "World" else zone_id
	var key := tab + ":" + map_name + ":" + current_area
	var view := MapView.new()
	view.name = "InteractiveMap"
	view.survey = map_name=="survey"
	var crop: Array = book.npc_locations.get(current_area,{}).get("crop",[]) if current_area in WorldAtlas.INSETS and map_name==local_map_name(current_area) else []
	if not crop.is_empty():
		var region := AtlasTexture.new()
		region.atlas = image_texture
		region.region = Rect2(Vector2(crop[0],crop[1])*image_texture.get_size(),Vector2(crop[2]-crop[0],crop[3]-crop[1])*image_texture.get_size())
		image_texture = region
	view.map_texture = image_texture
	view.pin_font = reading_font
	if map_name==local_map_name(current_area) and not parent.has_meta("dialogue_map") and tab in ["Atlas","World"]:
		for child in WorldAtlas.SUBREGIONS.get(current_area,[]):
			if not WorldAtlas.STARTERS.has(child): continue
			destinations = [{"id":child,"name":zone_name(child),"uv":WorldAtlas.STARTERS[child][1],"starter":true}]
			pick = preview_world_zone if tab=="World" else open_zone
	view.destinations = destinations
	var saved: Array = map_positions.get(key, [2.7, focus] if focus.x >= 0 else [1.0, Vector2(0.5, 0.5)])
	view.zoom = saved[0]
	view.center_uv = saved[1]
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.custom_minimum_size.y = clampf(size.y * (0.47 if wide else 0.32), 166.0, 480.0) if map_name != gallery else clampf(size.y * 0.60, 170.0, 670.0)
	if tab == "World":
		view.custom_minimum_size.y = clampf(size.y * (0.67 if wide else 0.53), 208.0, 640.0)
	if not npcs.is_empty() and not parent.has_meta("pane_map"):
		map_people(view,npcs)
	view.group_selected.connect(choose_map_contact)
	parent.add_child(view)
	view.pin_selected.connect(open_contact)
	if pick.is_valid():
		view.destination_selected.connect(pick)
	if parent.has_meta("pane_map"):
		view.custom_minimum_size = Vector2.ZERO
		view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		view.view_changed.connect(func(factor: float, center: Vector2): map_positions[key] = [factor,center])
		return
	var tools := row(parent, 5)
	if short_window:
		parent.move_child(tools, view.get_index())
	if not npcs.is_empty() and not parent.has_meta("dialogue_map"):
		action(tools,"Filter",func(): map_filters(func():
			map_people(view,npcs)
			if is_instance_valid(contact_results) and zone_panel=="Contacts": fill_contacts(npcs)))
	var zoom_out := action(tools, "−", func() -> void: view.change_zoom(1.0 / 1.3, view.size * 0.5))
	var zoom_in := action(tools, "+", func() -> void: view.change_zoom(1.3, view.size * 0.5))
	var reset := action(tools, "Fit", view.fit_map)
	zoom_out.tooltip_text = "Zoom out"
	zoom_in.tooltip_text = "Zoom in"
	reset.tooltip_text = "Fit the whole map"
	for tool in [zoom_out, zoom_in, reset]:
		tool.custom_minimum_size.x = 43
	var percent := text(tools, "%d%%" % roundi(view.zoom * 100), 13, GOLD)
	percent.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if not short_window:
		var instructions := text(tools, "Drag · Pinch or scroll" if wide else "Drag to move", 12, SOFT)
		instructions.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	view.view_changed.connect(func(factor: float, center: Vector2) -> void:
		map_positions[key] = [factor, center]
		percent.text = "%d%%" % roundi(factor * 100))
	var surface_frame: Control = parent.get_parent()
	if not parent.has_meta("dialogue_map"): corner_trim(surface_frame)

var services := preload("res://scripts/npc_services.gd").new()

func open_contact(npc: Dictionary, conversation_only := false) -> void:
	if tab == "World" and book.zones.has(world_zone):
		open_zone(world_zone,"World")
	services.reset()
	book.notice = ""
	if zone_id == book.location and not book.met.has(str(int(npc.id))):
		book.meet(npc)
	contact = npc
	quest_id = ""
	if not conversation_only and services.is_vendor(npc):
		services.mode = "Merchant"
		zone_scroll = 0
	refresh()

const LEADER_PEOPLES := {
	"Human":"Alliance", "Dwarf":"Dwarves", "Kul Tiran":"Kul Tirans",
	"Worgen":"Worgen", "High Elf":"High Elves", "Night Elf":"Night Elves",
	"Gnome":"Gnomes", "Taunka":"Taunka", "Orc":"Horde", "Troll":"Trolls",
	"Tauren":"Tauren", "Forsaken":"Forsaken", "Forgotten":"Forgotten",
	"Blood Elf":"Blood Elves", "Goblin":"Goblins", "Vrykul":"Vrykul"
}

const RACE_LEADERS := {
	"Dwarf": "King Magni Bronzebeard",
	"Human": "King Varian Wrynn",
	"Kul Tiran": "Lady Jaina Proudmoore",
	"Worgen": "Genn Greymane",
	"High Elf": "Vereesa Windrunner",
	"Night Elf": "Tyrande Whisperwind",
	"Gnome": "High Tinker Mekkatorque",
	"Taunka": "Chief Wintermoore",
	"Orc": "Thrall",
	"Troll": "Vol'jin",
	"Tauren": "Cairne Bloodhoof",
	"Forsaken": "Lady Sylvanas Windrunner",
	"Forgotten": "High Advent",
	"Blood Elf": "Lor'themar Theron",
	"Goblin": "Gazlowe",
	"Vrykul": "Gunthar the Red"
}

# Source and normalized square portrait within the full illustration.
const NPC_ART := {
	"Kaltunk": ["kaltunk", .425, .075, .258],
	"Gornek": ["npc-3143", .36, .06, .30],
	"King Varian Wrynn": ["leader-human", 0.435, 0.101, 0.19],
	"Lady Jaina Proudmoore": ["leader-kul-tiran", 0.423, 0.155, 0.17],
	"Genn Greymane": ["leader-worgen", 0.327, 0.112, 0.27],
	"Vereesa Windrunner": ["leader-high-elf", 0.462, 0.066, 0.192],
	"Tyrande Whisperwind": ["leader-night-elf", 0.405, 0.056, 0.205],
	"High Tinker Mekkatorque": ["leader-gnome", 0.3, 0.068, 0.395],
	"Chief Wintermoore": ["leader-taunka", 0.406, 0.296, 0.24],
	"Thrall": ["leader-orc", 0.419, 0.192, 0.204],
	"Vol'jin": ["leader-troll", 0.406, 0.218, 0.215],
	"Cairne Bloodhoof": ["leader-tauren", 0.314, 0.073, 0.27],
	"Lady Sylvanas Windrunner": ["leader-forsaken", 0.41, 0.087, 0.18],
	"High Advent": ["leader-forgotten", 0.461, 0.084, 0.157],
	"Lor'themar Theron": ["leader-blood-elf", 0.38, 0.077, 0.205],
	"Gazlowe": ["leader-goblin", 0.322, 0.085, 0.378],
	"Gunthar the Red": ["leader-vrykul", 0.435, 0.087, 0.202],
	"King Magni Bronzebeard": ["npc-2784", .43, .035, .25],
	"High Overlord Saurfang": ["npc-25256", .337, .08, .175]
}

func npc_face(speaker: String) -> Texture2D:
	var spec: Array = NPC_ART[speaker]
	var face := AtlasTexture.new()
	face.atlas = illustration_texture("res://data/%s.bin"%spec[0])
	var dim := face.atlas.get_size()
	face.region = Rect2(dim.x*spec[1],dim.y*spec[2],dim.x*spec[3],dim.x*spec[3])
	face.filter_clip = true
	return face

# Render the original JPEG over parchment, keying its warm paper color.
# Sample each reference independently so pale spell effects retain their color.
var leader_material: ShaderMaterial

func leader_key() -> ShaderMaterial:
	if leader_material == null:
		var shader := Shader.new()
		shader.code = """
shader_type canvas_item;
void fragment() {
	vec3 paper = texture(TEXTURE, vec2(0.012), 2.0).rgb;
	vec3 ink = COLOR.rgb - paper;
	float distance_from_paper = length(ink);
	float coverage = smoothstep(0.035, 0.135, distance_from_paper);
	COLOR.a *= coverage;
}
"""
		leader_material = ShaderMaterial.new()
		leader_material.shader = shader
	return leader_material

func show_npc_art(parent: Control, speaker: String) -> TextureRect:
	if not NPC_ART.has(speaker): return null
	var body := TextureRect.new()
	body.name = speaker
	body.texture = illustration_texture("res://data/%s.bin"%NPC_ART[speaker][0])
	if str(NPC_ART[speaker][0]).begins_with("leader-"): body.material = leader_key()
	body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	body.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	body.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	body.custom_minimum_size.y = clampf(size.y*.30,132,310)
	body.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(body)
	return body

func leave_dialogue() -> void:
	if services.active():
		services.reset()
		book.notice = ""
	elif quest_id.is_empty(): contact = {}
	quest_id = ""
	if not playing.is_empty():
		audio.stop()
		if voice_request: voice_request.cancel_request()
		playing = ""
	refresh()

func crimson(button: Button) -> void:
	for state in ["normal","hover","pressed"]:
		var fill: String = {"normal":"#771712","hover":"#a72518","pressed":"#490d09"}[state]
		button.add_theme_stylebox_override(state,box(Color(fill),Color("#bc965a"),5,2,7))
	button.add_theme_color_override("font_color",GOLD)

func dialogue_window(shell: VBoxContainer) -> VBoxContainer:
	var layout: BoxContainer = row(shell,10) if wide else column(shell,5)
	layout.size_flags_vertical = SIZE_EXPAND_FILL
	if not services.active() and not short_window and size.y >= 610:
		var stage_area := column(layout,0)
		if quest_id.is_empty() and NPC_ART.has(contact.name):
			var figure := show_npc_art(stage_area,contact.name)
			figure.custom_minimum_size.y = minf(310,size.y*.255)
			figure.size_flags_vertical = SIZE_EXPAND_FILL
		else:
			var key := local_map_name(zone_id)
			if key.is_empty(): key = regional_map(int(book.zones[zone_id].continent))
			stage_area.set_meta("dialogue_map",true)
			show_map(stage_area,key,book.zone_data(zone_id).npcs)
			if stage_area.get_child_count():
				var map := stage_area.get_child(0)
				map.custom_minimum_size.y = minf(270,size.y*.21)
				map.size_flags_vertical = SIZE_EXPAND_FILL
	var frame := PanelContainer.new()
	frame.name = "ServiceWindow" if services.active() else "QuestWindow"
	if services.active() and size.x > 760:
		var gutter := margin(layout, 0)
		gutter.size_flags_horizontal = SIZE_EXPAND_FILL
		gutter.size_flags_vertical = SIZE_EXPAND_FILL
		var inset := maxi(0, int((size.x - (900 if short_window else 740)) / 2))
		for side in ["margin_left", "margin_right"]: gutter.add_theme_constant_override(side,inset)
		gutter.add_child(frame)
	frame.size_flags_horizontal = SIZE_EXPAND_FILL
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel",box(Color("#211d1b"),Color("#918675"),9,3,6))
	if not frame.get_parent(): layout.add_child(frame)
	var inside := column(frame,3)
	var strip := row(inside,6)
	var circle := PanelContainer.new()
	circle.custom_minimum_size = Vector2.ONE*(46 if short_window else 68)
	circle.add_theme_stylebox_override("panel",box(Color("#141316"),Color("#c4a568"),40,3,3))
	strip.add_child(circle)
	var mask := Panel.new()
	mask.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	mask.add_theme_stylebox_override("panel",box(Color("#181721"),Color.TRANSPARENT,40,0,0))
	circle.add_child(mask)
	panes.load_art()
	var portrait := picture(mask,"",Vector2.ZERO)
	portrait.texture = services.portrait(self,contact)
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var names := column(strip,0)
	if services.active():
		var plate := PanelContainer.new()
		strip.add_child(plate)
		strip.move_child(plate,1)
		plate.size_flags_horizontal = SIZE_EXPAND_FILL
		plate.size_flags_vertical = SIZE_SHRINK_CENTER
		plate.add_theme_stylebox_override("panel",box(Color("#121113"),Color("#766958"),6,2,5))
		names.reparent(plate,false)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	text(names,contact.name,18,GOLD if services.active() else CREAM).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if contact.has("vendor_type"):
		text(names,contact.vendor_type,14,GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	elif not short_window:
		text(names,zone_name(zone_id),13,GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var close := action(strip,"X",leave_dialogue)
	close.custom_minimum_size.x = 44
	close.size_flags_vertical = SIZE_SHRINK_CENTER
	close.accessibility_name = "Back to conversation" if quest_id!="" or services.active() else "Close conversation"
	crimson(close)
	return inside

func contact_screen(parent: VBoxContainer) -> void:
	var conversation := paper(parent,14)
	conversation.add_theme_constant_override("separation",7)
	if not book.hero().is_empty() and book.location != zone_id:
		action(conversation, "Travel to " + zone_name(zone_id), travel_current, true)
	text(conversation, contact.role, 18, INK,true)
	if short_window or size.y < 610: show_npc_art(conversation,contact.name)
	# The catalog joins alternative gossip records with blank lines.
	var greeting := str(contact.get("greeting","")).strip_edges().get_slice("\n\n",0)
	if greeting.is_empty():
		greeting = "Greetings, $n." # npc_text 68
	text(conversation, ChronicleScript.dialogue(greeting, book.hero()), 17, INK)
	services.links(self, conversation)
	var board := conversation
	rule(board,INK)
	text(board, "Discuss a quest", 22, INK, true)
	var count := 0
	var listed := {}
	for id in contact.start + contact.end:
		if listed.has(id):
			continue
		listed[id] = true
		var quest: Dictionary = book.quests.get(str(int(id)), {})
		var status := book.quest_state(id)
		if quest.is_empty() or status == "Completed":
			continue
		if status.is_empty() and (not contact.start.has(id) or not can_see_quest(quest)):
			continue
		quest_link(board, quest)
		count += 1
	if not count:
		text(board, "No quests available from this contact.", 15, INK)

func can_see_quest(quest: Dictionary) -> bool:
	var id := str(int(quest.id))
	return book.journal.has(id) or (book.hero().is_empty() and not quest.get("disabled", false)) or book.quest_block(id).is_empty()

func quest_link(parent: Node, quest: Dictionary) -> void:
	var id := str(int(quest.id))
	var status := quest_display_status(id)
	var marker: String = {"Available": "!", "Ready": "?", "Active": "?", "Completed": "✓"}.get(status, "")
	var line := row(parent, 6)
	var status_mark := text(line, marker, 24, Color("#bec5d4") if status == "Active" else GOLD, true)
	if not contact.is_empty(): status_mark.add_theme_color_override("font_outline_color",INK)
	if not contact.is_empty(): status_mark.add_theme_constant_override("outline_size",4)
	status_mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_mark.tooltip_text = {"Active": "In progress", "Ready": "Ready to turn in"}.get(status, status)
	status_mark.mouse_filter = Control.MOUSE_FILTER_PASS
	var title: String = quest.title
	if contact.is_empty():
		var giver := quest_giver(quest)
		if not giver.is_empty():
			title += "\nFrom " + giver
	var button := action(line, title, open_quest.bind(id), status == "Ready")
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.accessibility_name = quest.title + ", " + status_mark.tooltip_text
	quest_voice_button(line, quest, quest_phase(quest, status))

func quest_giver(quest: Dictionary) -> String:
	var record: Dictionary = book.journal.get(str(int(quest.id)), {})
	return str(record.get("giver", first_contact_name(quest.get("from", []))))

func first_contact_name(contacts: Array) -> String:
	return "" if contacts.is_empty() else str(contacts[0])

func quest_phase(quest: Dictionary, status: String) -> String:
	if status == "Available":
		return "accept"
	if status == "Completed" or (status == "Ready" and at_quest_contact(quest, "end")):
		return "complete"
	return "progress"

func quest_voice_button(parent: Node, quest: Dictionary, phase: String) -> bool:
	var clip := voice_clip(quest, phase)
	var label := "Play quest voice"
	if clip.is_empty() and phase != "accept":
		clip = voice_clip(quest, "accept")
		label = "Play original offer"
	if clip.is_empty():
		return false
	if playing == clip:
		label = "Stop quest voice"
	var button := action(parent, "", toggle_voice.bind(clip), playing == clip, "res://assets/ui/quest-speaker.svg")
	button.name = "QuestVoice"
	button.custom_minimum_size = Vector2(46, 44)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.accessibility_name = label
	button.tooltip_text = label
	button.disabled = not book.audio_enabled
	return true

func journal(parent: VBoxContainer) -> void:
	var header := wood(parent)
	heading(header, "Quest log")
	action(header, "World map", go.bind("World"))
	var filters := flow(header)
	if book.zones.has(book.location):
		action(filters, "Local map · " + zone_name(book.location), open_zone.bind(book.location, "Journal"), true)
	for status in ["Open", "Active", "Ready", "Completed"]:
		action(filters, status, set_journal_filter.bind(status), journal_filter == status)
	var groups := {}
	if journal_filter == "Open":
		for id: String in book.marked_regions:
			if book.zones.has(id):
				groups[id] = []
	for id: String in book.journal:
		if not book.quests.has(id):
			continue
		var record: Dictionary = book.journal[id]
		if (journal_filter == "Open" and record.state not in ["Active", "Ready"]) or (journal_filter != "Open" and record.state != journal_filter):
			continue
		var zone: String = record.get("zone", "")
		if not book.zones.has(zone):
			var quest_zones: Array = book.quests[id].get("zones", [])
			zone = str(int(quest_zones[0])) if not quest_zones.is_empty() else ""
		if not groups.has(zone):
			groups[zone] = []
		groups[zone].append(id)
	if groups.is_empty():
		text(header, "There are no quests with this status.", 14, SOFT)
		action(header, "Open World Map", go.bind("World"))
		return
	var ordered := groups.keys()
	ordered.sort_custom(func(a: String, b: String) -> bool: return zone_name(a).naturalnocasecmp_to(zone_name(b)) < 0)
	var layout := half(parent, true)
	var first: String = ordered[0]
	var map_name := local_map_name(first)
	var continent := int(book.zones.get(first, {}).get("continent", -1))
	var chart := wood(layout[0], 10)
	text(chart, zone_name(first), 26, GOLD, true)
	if map_name.is_empty():
		show_map(chart, regional_map(continent), [], [], Callable(), region_focus(continent, first))
	else:
		show_map(chart, map_name, [])
	if book.zones.has(first):
		action(chart, "Open " + zone_name(first), open_zone.bind(first, "Journal"), true)
	for zone: String in ordered:
		var section := wood(layout[1])
		text(section, zone_name(zone), 24, GOLD, true)
		if book.zones.has(zone):
			action(section, "Open zone map", open_zone.bind(zone, "Journal"), true)
		if groups[zone].is_empty():
			text(section, "No active quests in this region.", 14, SOFT)
		for id: String in groups[zone]:
			quest_link(section, book.quests[id])

func set_journal_filter(value: String) -> void:
	journal_filter = value
	refresh()

func open_quest(id: String) -> void:
	if not book.quests.has(id):
		return
	if quest_id != id and not playing.is_empty():
		audio.stop()
		if voice_request:
			voice_request.cancel_request()
		playing = ""
	quest_id = id
	reward_choice = -1
	refresh()

func at_quest_contact(quest: Dictionary, relation: String) -> bool:
	if contact.is_empty() or book.location != zone_id:
		return false
	return contact.get(relation, []).has(float(quest.id)) or contact.get(relation, []).has(int(quest.id))

func return_to_quest_contact(quest: Dictionary, relation: String) -> void:
	for npc: Dictionary in book.zone_data(book.location).get("npcs", []):
		if npc.get(relation, []).has(quest.id):
			open_zone(book.location, "Journal")
			open_contact(npc,true)
			return
	for area in quest.get("zones", []):
		var id := str(int(area))
		for npc: Dictionary in book.zone_data(id).get("npcs", []):
			if npc.get(relation, []).has(quest.id):
				open_zone(id, "Journal")
				open_contact(npc,true)
				return
	open_zone(book.location, "Journal")

func quest_page(parent: VBoxContainer) -> void:
	var quest: Dictionary = book.quests[quest_id]
	var entry: Dictionary = book.journal.get(quest_id, {})
	var status: String = entry.get("state", "Available")
	var display := quest_display_status(quest_id)
	var phase := quest_phase(quest, display)
	var letter := paper(parent,15)
	if contact.is_empty():
		var speaker: String = entry.get("completion_speaker", quest_giver(quest) if phase == "accept" else first_contact_name(quest.to))
		var nav := row(letter)
		action(nav,"‹ Journal",leave_dialogue)
		if NPC_ART.has(speaker):
			picture(nav,"",Vector2(46,46)).texture = npc_face(speaker)
		text(column(nav),speaker,16,INK)
	var heading_row := row(letter,5)
	text(column(heading_row),quest.title,25,INK,true)
	quest_voice_button(heading_row,quest,phase)
	if status != "Available": text(letter,display,14,INK)
	var source: String = quest.get({"accept": "dialogue", "progress": "progress", "complete": "finish"}[phase], "")
	if source.is_empty() and phase == "accept":
		source = quest.brief
	text(letter, ChronicleScript.dialogue(source, book.hero()), 17, INK)
	var board := letter
	rule(board,INK)
	text(board,"Quest Objectives",22,INK,true)
	if not str(quest.brief).is_empty() and source != quest.brief:
		text(board, ChronicleScript.dialogue(quest.brief, book.hero()), 15,INK)
	var giver := quest_giver(quest)
	if not giver.is_empty():
		text(board, "Given by " + giver, 14, INK)
	if not quest.to.is_empty():
		text(board, "Return to " + " / ".join(quest.to), 14, INK)
	if not entry.is_empty():
		for index in range(quest.objectives.size()):
			var objective: Array = quest.objectives[index]
			var counts := row(board, 5)
			var label := text(counts, "%s\n%d / %d" % [objective[0], quest_progress_value(entry, index), objective[1]], 14, INK)
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if status == "Active":
				var minus := action(counts, "−", progress_quest.bind(index, -1))
				minus.custom_minimum_size.x = 44
				minus.disabled = quest_progress_value(entry, index) <= 0
				var plus := action(counts, "+", progress_quest.bind(index, 1))
				plus.custom_minimum_size.x = 44
				plus.disabled = quest_progress_value(entry, index) >= int(objective[1])
	rule(board, INK)
	text(board, "Rewards", 26, INK, true)
	if not quest.rewards.is_empty() or not quest.choices.is_empty():
		text(board, "Hold a reward to view item details.", 13, INK)
	var rewards: Array = entry.get("reward_items", quest.rewards) if status == "Completed" else quest.rewards
	for reward in rewards:
		reward_line(board, reward, -1)
	if status != "Completed" and not quest.choices.is_empty():
		text(board, "Choose one reward at turn-in", 14, INK)
		for index in range(quest.choices.size()):
			reward_line(board, quest.choices[index], index)
	var copper := int(entry.get("reward_copper", quest.money)) if status == "Completed" else int(quest.money)
	if copper > 0:
		text(board,"You will receive",14,INK)
		var coins := row(board,4)
		for i in range(3):
			var amount := int([copper/10000,copper/100%100,copper%100][i])
			if amount:
				text(coins,str(amount),15,INK)
				picture(coins,"res://assets/ui/coin-%s.png"%["gold","silver","copper"][i],Vector2(16,16))
	if status != "Completed" and int(quest.cost) > 0:
		text(board, "Turn-in cost: " + ChronicleScript.coin_text(quest.cost), 15, INK)
	if rewards.is_empty() and (status == "Completed" or quest.choices.is_empty()) and copper == 0:
		text(board, "No item or coin reward listed.", 14, INK)
	var controls := wood(parent,6) if status != "Available" and size.y < 720 else column(root,3) if not contact.is_empty() else wood(root,6)
	quest_actions(controls, quest, entry, status)

func quest_actions(board: VBoxContainer, quest: Dictionary, entry: Dictionary, status: String) -> void:
	match status:
		"Available":
			var blocked := book.quest_block(quest_id)
			if not blocked.is_empty():
				text(board, blocked, 14, SOFT)
			elif not contact.is_empty() and book.location != zone_id:
				action(board, "Travel to " + zone_name(zone_id), travel_current, true)
			elif not at_quest_contact(quest, "start") and not book.has_quest_offer_item(quest):
				action(board, "Find quest giver", return_to_quest_contact.bind(quest, "start"), true)
			else:
				var options := row(board)
				var accept := action(options,"Accept",accept_quest,true)
				accept.custom_minimum_size.x = 100
				crimson(accept)
				column(options)
				var decline := action(options,"Decline",leave_dialogue)
				decline.custom_minimum_size.x = 100
				crimson(decline)
		"Active":
			var ready := action(board, "Mark ready for turn-in", ready_quest, true)
			ready.disabled = not book.objectives_met(quest_id)
		"Ready":
			if wide and not short_window and not book.hero().is_empty():
				text(board, "Reward recipient: " + book.hero().name, 14, SOFT)
			if not contact.is_empty() and book.location != zone_id:
				action(board, "Travel to " + zone_name(zone_id), travel_current, true)
			elif at_quest_contact(quest, "end") or (quest.get("end_contacts", []).is_empty() and quest.get("to", []).is_empty()):
				action(board, "Complete quest", finish_quest, true).disabled = not quest.choices.is_empty() and reward_choice < 0
			else:
				action(board, "Find turn-in contact", return_to_quest_contact.bind(quest, "end"), true)
			action(board, "Return to objectives", func() -> void:
				book.journal[quest_id].state = "Active"
				book.save()
				refresh(true))
		"Completed":
			text(board, "Turned in by %s." % entry.get("recipient", "the party"), 14, GREEN)
			var next_id := str(int(quest.get("next", 0)))
			if book.quests.has(next_id) and book.quest_block(next_id).is_empty():
				var next_quest: Dictionary = book.quests[next_id]
				action(board, "Next quest · " + next_quest.title, open_quest.bind(next_id), true)
	if status in ["Active", "Ready"]:
		action(board, "Abandon quest", confirm_abandon_quest.bind(quest_id, quest.title))

func confirm_abandon_quest(id: String, title: String) -> void:
	var prompt := ConfirmationDialog.new()
	prompt.title = "Abandon quest"
	prompt.dialog_text = "Abandon %s? The party will lose its progress." % title
	prompt.ok_button_text = "Abandon quest"
	prompt.confirmed.connect(func() -> void:
		if book.abandon_quest(id):
			quest_id = ""
			audio.stop()
			playing = ""
			refresh(true))
	prompt.confirmed.connect(prompt.queue_free)
	prompt.canceled.connect(prompt.queue_free)
	add_child(prompt)
	prompt.popup_centered()

func reward_line(parent: Node, reward: Array, index: int) -> void:
	var id := str(book.reward_item_key(reward[0]))
	var item: Dictionary = book.items.get(id, {})
	if item.is_empty():
		return
	var title := "%s ×%d" % [item.name, reward[1]]
	var selectable: bool = index >= 0 and book.journal.get(quest_id, {}).get("state", "") == "Ready"
	var button := action(parent, title, Callable(), selectable and reward_choice == index, icon_path(item.icon))
	button.name = "QuestReward"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	bind_item_tip(button,item)
	button.add_theme_color_override("font_color", item_color(item, true))
	var inspect := func() -> void: bag_input.show_item_tooltip(item, button.get_global_rect().end)
	bag_input.register_reward(button, item, choose_reward.bind(index) if selectable else inspect)

func choose_reward(index: int) -> void:
	reward_choice = index
	refresh(true)

func voice_clip(quest: Dictionary, phase: String) -> String:
	var variants: Dictionary = quest.get("voices", {}).get(phase, {})
	if variants.is_empty():
		return "%d-%s" % [int(quest.id), phase] if phase in quest.get("voice", []) else ""
	var disputed: Dictionary = book.voice_review.get(str(int(quest.id)), {})
	if phase == "complete":
		var recorded: String = book.journal.get(str(int(quest.id)), {}).get("completion_voice", "")
		if variants.values().has(recorded) and not disputed.has(recorded):
			return recorded
	var speaker: String = contact.get("voice_model", "")
	var address: String = book.hero().get("gender", "male")
	var address_key := "f" if address == "female" else "m"
	for key in [speaker, address_key, "default"]:
		var clip: String = variants.get(key, "")
		if not clip.is_empty() and not disputed.has(clip):
			return clip
	return ""

func toggle_voice(clip: String) -> void:
	if not book.audio_enabled:
		return
	if playing == clip:
		audio.stop()
		if voice_request:
			voice_request.cancel_request()
		playing = ""
	else:
		if not play_clip(clip):
			book.notice = "This voice recording could not be loaded."
	refresh(true)

func play_clip(clip: String) -> bool:
	if clip.is_empty() or not book.audio_enabled:
		return false
	var recording := quest_audio(clip)
	if recording == null:
		if not voice_request:
			return false
		voice_request.cancel_request()
		var origin: String = JavaScriptBridge.eval("window.location.origin")
		if voice_request.request(origin + "/quest-voice/" + clip.uri_encode() + ".mp3") != OK:
			return false
		audio.stop()
		playing = clip
		return true
	audio.stream = recording
	audio.play()
	playing = clip
	return true

func hosted_voice_loaded(result: int, response: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if playing.is_empty():
		return
	var recording := AudioStreamMP3.load_from_buffer(body) if result == HTTPRequest.RESULT_SUCCESS and response == 200 else null
	if recording:
		audio.stream = recording
		audio.play()
	else:
		playing = ""
		book.notice = "This voice recording could not be loaded."
		refresh(true)

func quest_audio(clip: String) -> AudioStream:
	if voice_archive == null and FileAccess.file_exists("res://assets/quest_voice.zip"):
		var archive := ZIPReader.new()
		if archive.open("res://assets/quest_voice.zip") == OK:
			voice_archive = archive
	if voice_archive != null and voice_archive.file_exists(clip + ".mp3"):
		return AudioStreamMP3.load_from_buffer(voice_archive.read_file(clip + ".mp3"))
	var path := "res://assets/voice/%s.mp3" % clip
	return load(path) as AudioStream if ResourceLoader.exists(path) else null

func _audio_finished() -> void:
	playing = ""
	if not quest_id.is_empty():
		refresh(true)

func quest_progress_value(entry: Dictionary, index: int) -> int:
	var values: Array = entry.get("progress", [])
	return int(values[index]) if index < values.size() else 0

func progress_quest(index: int, delta: int) -> void:
	var maximum: int = int(book.quests[quest_id].objectives[index][1])
	var entry: Dictionary = book.journal[quest_id]
	while index >= entry.progress.size():
		entry.progress.append(0)
	entry.progress[index] = clampi(quest_progress_value(entry, index) + delta, 0, maximum)
	book.save()
	refresh(true)

func accept_quest() -> void:
	var quest: Dictionary = book.quests[quest_id]
	if (at_quest_contact(quest, "start") or book.has_quest_offer_item(quest)) and book.accept(quest_id):
		if at_quest_contact(quest, "start"):
			book.meet(contact)
			book.journal[quest_id].giver = contact.name
			book.save()
		book.notice = "Quest added to the party journal."
	refresh(true)

func ready_quest() -> void:
	if not book.objectives_met(quest_id):
		return
	book.journal[quest_id].state = "Ready"
	book.save()
	refresh(true)

func finish_quest() -> void:
	var quest: Dictionary = book.quests[quest_id]
	if not at_quest_contact(quest, "end") and not quest.get("to", []).is_empty():
		return
	var clip := voice_clip(quest, "complete")
	if book.finish(quest_id, reward_choice, clip, contact.get("name", "")):
		var receipt: Dictionary = book.journal[quest_id]
		var earned := PackedStringArray()
		for item: Array in receipt.reward_items:
			earned.append("%s ×%d" % [book.items[book.reward_item_key(item[0])].name, int(item[1])])
		if int(receipt.reward_copper) != 0:
			earned.append(("Paid " if int(receipt.reward_copper) < 0 else "") + ChronicleScript.coin_text(absi(int(receipt.reward_copper))))
		book.notice = "Quest completed." if earned.is_empty() else "Quest complete · " + " · ".join(earned)
		audio.stop()
		playing = ""
		play_clip(clip)
	refresh(true)

func inventory(parent: VBoxContainer) -> void:
	var header := wood(parent)
	var member := book.hero()
	heading(header, "Equipment & backpack")
	if member.is_empty():
		action(header, "Create a hero", begin_creation, true)
		return
	var modes := row(header, 5)
	for mode in ["Backpack", "Collections", "Library"]:
		var tab_button := action(modes, "Gear & bags" if mode == "Backpack" else mode, set_inventory_mode.bind(mode), inventory_mode == mode)
		tab_button.size_flags_horizontal = SIZE_EXPAND_FILL
		tab_button.add_theme_font_size_override("font_size", 12 if not middle else 15)
	text(header, "%s  ·  %d / %d slots" % [member.name, book.slot_use(member.bag), book.bag_capacity(member)], 15, book.class_color(member))
	if inventory_mode in ["Library", "Training"]:
		tabletop.library(parent, member)
		return
	if book.slot_use(member.bag, member.equip) > book.bag_capacity(member):
		text(header, "Over capacity. Transfer or drop gear to make room.", 14, Color("#ffc1a8"))
	if inventory_mode == "Collections":
		collections_panel(wood(parent), member)
		return
	var split := half(parent, true)
	var outfit := wood(split[0])
	equipment_panel(outfit, member)
	bag_panel(wood(split[0]), member)
	if wide and selected_stack >= 0:
		var spacer := Control.new()
		var frame: Control = outfit.get_parent()
		frame.resized.connect(func() -> void:
			if is_instance_valid(spacer):
				spacer.custom_minimum_size.y = frame.size.y)
		split[1].add_child(spacer)
	var info := paper(split[1])
	if wide and selected_stack < 0 and selected_slot.is_empty():
		text(info, "Equipment rules", 23, INK, true)
		text(info, "Wear up to five pieces. Only rings can repeat. A shield occupies your off hand. A two-handed weapon uses both hands unless Titan’s Grip is prepared.", 16, INK)
		rule(info, INK)
	if selected_stack >= 0 and selected_stack < member.bag.size() and inventory_mode == "Backpack":
		var stack: Dictionary = member.bag[selected_stack]
		var item: Dictionary = book.items[stack.id]
		item_details(info, item, int(stack.qty))
		var buttons := flow(info)
		action(buttons, "Cancel move" if moving_stack == selected_stack else "Move stack", arm_stack_move.bind(selected_stack), moving_stack == selected_stack)
		var restriction := Equipment.restriction(member, item)
		for slot in book.gear_slots(member, item):
			var verb := "Replace" if member.equip.has(slot) else "Equip"
			action(buttons, "%s %s" % [verb, ChronicleScript.SLOT_NAMES[slot]], equip_item.bind(slot), true).disabled = not restriction.is_empty() or book.duplicate_category(member.equip, item, slot)
		if stack.id == "6948":
			action(buttons, "Hearth to camp", hearth_home, true)
		if not Equipment.supply(item).is_empty():
			dice_action(buttons, "Use one", use_supply, true)
			pin_button(buttons, member, "item:" + str(stack.id))
		if int(item.get("collection", 0)):
			action(buttons, "Learn", learn_collectible, true)
		if book.sale_price(item,{"id":item.shop_id} if item.has("shop_id") else {}) > 0:
			action(buttons, "Sell for " + ChronicleScript.item_price(book.sale_price(item,{"id":item.shop_id} if item.has("shop_id") else {})), sell_supply)
		action(buttons, "Destroy one", confirm_discard)
		if int(item.get("damage", 0)) > 0 or int(item.get("armor", 0)) > 0 or item.get("category", "") in ["Spell", "Skill", "Engineering"]:
			dice_action(buttons, "Roll or use", tabletop.roll_item.bind(member, item, stack.id))
		tabletop.transfer_picker(info, member, selected_stack)
	elif not selected_slot.is_empty() and member.equip.has(selected_slot) and inventory_mode == "Backpack":
		item_details(info, book.items[member.equip[selected_slot]], 1)
		action(info, "Unequip " + ChronicleScript.SLOT_NAMES[selected_slot], unequip_item, true)
		tabletop.transfer_picker(info, member, -1, selected_slot)
	elif not selected_slot.is_empty() and inventory_mode == "Backpack":
		text(info, ChronicleScript.SLOT_NAMES[selected_slot], 24, INK, true)
		var matches := 0
		for index in range(member.bag.size()):
			var item: Dictionary = book.items.get(member.bag[index].id, {})
			if book.duplicate_category(member.equip, item, selected_slot) or not book.gear_slots(member, item).has(selected_slot) or not Equipment.restriction(member, item).is_empty():
				continue
			var equip_button := action(info, "Equip " + item.name, equip_from_sheet.bind(index, selected_slot), true, icon_path(item.icon))
			bind_item_tip(equip_button,item)
			matches += 1
		if matches == 0:
			text(info, "No eligible items in your bags.", 15, INK)
	else:
		text(info, "Item details", 28, INK, true)
		text(info, "Select an item to see its quality, tabletop effects, and actions.", 16, INK)
	if book.table_mode:
		loot_panel(wood(parent), member)

func set_inventory_mode(value: String) -> void:
	if inventory_mode == "Training":
		tabletop.category = 0
		tabletop.selected_id = ""
	inventory_mode = value
	moving_stack = -1
	selected_slot = ""
	selected_stack = -1
	refresh()

func item_color(item: Dictionary, dark_background: bool) -> Color:
	var quality := Equipment.quality(item)
	if dark_background:
		return Color(ChronicleScript.RARITY_COLORS[quality])
	return Color(["#654a3d", "#452c1a", "#275e27", "#114e85", "#65348a"][quality])

func item_art(item: Dictionary) -> Texture2D:
	return illustration_texture(item.get("illustration",""))

const FINISH_SHADER = preload("res://scripts/gear_finish.gdshader")
const METALS := {
	"iron":"676361", "dark_iron":"433f40", "steel":"84929d", "silver":"adb4b6",
	"bronze":"a8763e", "copper":"b36443", "rust":"814934",
	"stone":"80796b", "flint":"514e54",
}
const TRIM := {"red":"91443d", "blue":"405975", "ochre":"ba9247", "ice":"6996ad", "amber":"a96b37", "slate":"675b79", "olive":"566238", "charcoal":"312b2b"}
# Midtone and sunlit grain. Keep these separate from the metal palettes.
const WOODS := {
	"walnut":["583727","bd8e64"], "ash":["ac9071","fff1d3"],
	"cherry":["903e27","f4ae79"], "ebony":["272122","948376"],
	"mossy_oak":["53532c","b6b773"], "smoked_oak":["463427","967250"],
	"mahogany":["693122","c78153"], "bloodwood":["762e22","df8a62"],
	"maple":["ba8551","ffe2a1"], "yew":["9e5b2d","f6c078"],
}
var finish_materials := {}

func style_item_art(view: TextureRect, item: Dictionary) -> void:
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var finish: String = item.get("finish","")
	if finish.is_empty():
		view.material = null
		return
	var model: String = item.finish_model
	var key := model + ":" + finish
	if not finish_materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = FINISH_SHADER
		var parts := finish.split(" ")
		var timber: Array = WOODS[parts[0]]
		material.set_shader_parameter("model", -1 if model=="wa-crude-dagger" else int(model))
		material.set_shader_parameter("body",Color(timber[0]))
		material.set_shader_parameter("grain",Color(timber[1]))
		material.set_shader_parameter("mossy",parts[0]=="mossy_oak")
		if parts.size()>1:
			material.set_shader_parameter("metal",Color(METALS[parts[1]]))
		if parts.size()>2:
			material.set_shader_parameter("accent",Color(TRIM[parts[2]]))
		finish_materials[key] = material
	view.material = finish_materials[key]

func illustration_texture(path: String) -> Texture2D:
	if path.is_empty(): return null
	if not art.has(path):
		var source := Image.new()
		art[path] = null
		var bytes := FileAccess.get_file_as_bytes(path)
		var result := source.load_jpg_from_buffer(bytes) if path.begins_with("res://data/leader-") else source.load_png_from_buffer(bytes)
		if result == OK:
			var bounds := source.get_used_rect()
			if bounds.has_area():
				var texture_image := source.get_region(bounds)
				texture_image.generate_mipmaps()
				art[path] = ImageTexture.create_from_image(texture_image)
	return art[path]

func show_item_art(parent: Control, item: Dictionary) -> float:
	var illustration := item_art(item)
	if not illustration: return 0
	var preview := TextureRect.new()
	preview.name = "ItemIllustration"
	preview.texture = illustration
	style_item_art(preview,item)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.custom_minimum_size.y = clampf(size.y*.14,54,108)
	preview.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(preview)
	return preview.custom_minimum_size.y

func bind_item_tip(control: Control, item: Dictionary) -> void:
	if not item.has("illustration"):
		control.tooltip_text = item_tooltip(item)
		return
	control.mouse_entered.connect(func():
		bag_input.show_item_tooltip(item,control.get_global_rect().end))
	control.mouse_exited.connect(bag_input.hide_tooltip)
	control.tree_exiting.connect(bag_input.hide_tooltip)

func item_tooltip(item: Dictionary, prices := true) -> String:
	var lines: PackedStringArray = [item.name, ChronicleScript.RARITY[Equipment.quality(item)]]
	var type_name: String = tabletop.item_category(item)
	var types := PackedStringArray(Equipment.catalog_types(item))
	if not types.is_empty():
		type_name += " · " + ", ".join(types)
	lines.append(type_name + ("  ·  " + str(item.damageType) if item.has("damageType") and int(item.damage) else ""))
	var slots := book.gear_slots(book.hero(), item)
	if slots == Equipment.FLEX_SLOTS:
		lines.append("Fits any of the five gear slots")
	elif not slots.is_empty():
		var names := PackedStringArray()
		for slot: String in slots:
			names.append(ChronicleScript.SLOT_NAMES[slot])
		lines.append("Fits " + " / ".join(names))
	var actor := book.hero()
	var dice := book.item_dice(item, actor)
	if int(item.damage):
		lines.append("Attack %dd%d%s" % [dice.y, dice.x, Equipment.adv_label(item) if Equipment.is_weapon(item) else " · exploding"])
	var armor := Equipment.reduction(item)
	if armor.x > 0 or armor.z > 0:
		lines.append("Damage reduction · " + Equipment.reduction_text(armor) + (Equipment.adv_label(item) if armor.z else ""))
	if int(item.get("arcana_bonus", 0)) > 0:
		lines.append("+%d Arcana while equipped" % int(item.arcana_bonus))
	if int(item.get("health_bonus", 0)) > 0:
		lines.append("+%d maximum HP while equipped" % item.health_bonus)
	if not actor.is_empty():
		var restriction := Equipment.restriction(actor, item)
		if not restriction.is_empty():
			lines.append(restriction)
	var effect := Equipment.supply_description(Equipment.supply(item))
	if not effect.is_empty():
		lines.append(effect)
	if not str(item.bonus).is_empty():
		lines.append("+1 " + str(item.bonus) + " while equipped")
	if int(item.bag):
		lines.append("%d additional item slots" % item.bag)
	if int(item.get("collection", 0)) == 5:
		lines.append("Learn to add this mount to Collections.")
	elif int(item.get("collection", 0)) == 2:
		lines.append("Learn to add this companion to Collections.")
	if int(item.get("stack", 1)) > 1:
		lines.append("Stack limit %d" % item.stack)
	var requirements := Equipment.requirement_text(item)
	var reputation: Array = item.get("reputation", [])
	if not reputation.is_empty():
		requirements.append("%s with %s to purchase" % [reputation[1], reputation[0]])
	if not requirements.is_empty():
		lines.append("Requires " + " · ".join(requirements))
	if not item.get("locations", []).is_empty():
		lines.append("Drops in " + ", ".join(item.locations))
	if not item.get("vendors", []).is_empty():
		lines.append("Sold by " + ", ".join(item.vendors))
	if not str(item.description).is_empty() and not (item.has("item_level") and int(item.get("class", -1)) == 0):
		var score := book.effective_stat(actor, item.get("stat", "Strength")) if not actor.is_empty() else 0
		lines.append(Rules.formula(item.description, score))
	if not prices: return "\n".join(lines)
	var purchase := int(item.get("offer_price",item.get("buy",0)))
	var quantity := int(item.get("buy_count",1))
	if purchase > 0:
		lines.append(("Price for %d " % quantity if quantity > 1 else "Purchase price ") + ChronicleScript.item_price(purchase))
	if item.get("offer_payment",""): lines.append("Requires " + item.offer_payment)
	if book.sale_price(item,{"id":item.shop_id} if item.has("shop_id") else {}) > 0:
		lines.append("Vendor value " + ChronicleScript.item_price(book.sale_price(item,{"id":item.shop_id} if item.has("shop_id") else {})))
	return "\n".join(lines)

func item_details(parent: Node, item: Dictionary, quantity: int) -> void:
	var head := row(parent)
	picture(head, icon_path(item.icon), Vector2(56, 56))
	var titles := column(head, 3)
	text(titles, item.name, 24, item_color(item, false), true)
	text(titles, "%s  ·  ×%d" % [ChronicleScript.RARITY[Equipment.quality(item)], quantity], 14, INK)
	show_item_art(parent,item)
	var lines := item_tooltip(item,false).split("\n")
	if lines.size() > 2:
		text(parent, "\n".join(lines.slice(2)), 15, INK)
	var purchase_label := "Price for %d" % int(item.buy_count) if item.get("buy_count",1)>1 else "Purchase price"
	for price in [[purchase_label,int(item.get("buy",0))],["Vendor value",book.sale_price(item,{"id":item.shop_id} if item.has("shop_id") else {})]]:
		var total := int(price[1])
		if total <= 0: continue
		var coins := row(parent,4)
		text(coins,price[0],14,INK).custom_minimum_size.x = 105
		for i in range(3):
			text(coins,str([total/10000,total/100%100,total%100][i]),14,INK)
			picture(coins,"res://assets/ui/coin-%s.png"%["gold","silver","copper"][i],Vector2(16,16))
	var quest_key := str(int(item.get("starts_quest", 0)))
	if book.quests.has(quest_key) and not book.journal.has(quest_key):
		action(parent, "Read quest offer", open_quest.bind(quest_key), true)

func bag_panel(parent: Node, member: Dictionary) -> void:
	book.place_bag_stacks(member)
	var pockets := row(parent, 4)
	for container in range(5):
		var worn: Dictionary = {} if container == 0 else book.items.get(member.equip.get(ChronicleScript.BAG_KEYS[container - 1], ""), {})
		var label: String = "Backpack" if container == 0 else worn.get("name", "Empty bag slot %d" % container)
		var path: String = "res://assets/backpack.png" if container == 0 else icon_path(worn.get("icon", "inv_misc_bag_07"))
		var cap := book.container_size(member, container)
		var selector := action(pockets, "", select_bag_container.bind(container), backpack_index == container, path)
		selector.name = "BagTab%d" % container
		selector.size_flags_horizontal = SIZE_EXPAND_FILL
		selector.custom_minimum_size = Vector2(43, 47)
		selector.accessibility_name = "%s · %d slots" % [label, cap]
		selector.tooltip_text = selector.accessibility_name
		if cap == 0 and backpack_index != container:
			selector.modulate = Color("#a69282")
		bag_input.register_container(selector, container)

	var title := row(parent)
	var equipped: Dictionary = {} if backpack_index == 0 else book.items.get(member.equip.get(ChronicleScript.BAG_KEYS[backpack_index - 1], ""), {})
	var bag_name: String = "Backpack" if backpack_index == 0 else equipped.get("name", "Bag slot %d" % backpack_index)
	var capacity := book.container_size(member, backpack_index)
	var label := text(title, bag_name, 25, GOLD, true)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	var count := 0
	for stack: Dictionary in member.bag:
		var slot := int(stack.get("slot", -1))
		if slot >= 0 and slot / ChronicleScript.BAG_STRIDE == backpack_index:
			count += 1
	var counter := text(title, "%d / %d" % [count, capacity], 14, SOFT)
	counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if capacity == 0:
		text(parent, "Equip a bag here to unlock its slots.", 15, SOFT)
		return
	text(parent, "Choose a destination slot." if moving_stack >= 0 else "Right-click or double-tap for actions. Drag to move.", 13, SOFT)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	parent.add_child(grid)
	for index in range(capacity):
		var address := book.container_address(backpack_index, index)
		bag_cell(grid, member, book.stack_at(member, address), address)
	if backpack_index == 0:
		var overflow: Array[int] = []
		for index in range(member.bag.size()):
			if int(member.bag[index].get("slot", -1)) < 0:
				overflow.append(index)
		if not overflow.is_empty():
			text(parent, "Overflow", 19, GOLD, true)
			var extra := flow(parent, 4)
			for index in overflow:
				bag_cell(extra, member, index, -1)
func pack_wallet(parent: Node, copper: int) -> void:
	var money := row(parent, 8)
	money.name = "PackWallet"
	money.size_flags_horizontal = SIZE_SHRINK_END
	money.alignment = BoxContainer.ALIGNMENT_END
	var balances := [copper / 10000, (copper / 100) % 100, copper % 100]
	var metals := ["Gold", "Silver", "Copper"]
	for index in range(metals.size()):
		var denomination := row(money, 3)
		var amount := text(denomination, str(balances[index]), 16, GOLD)
		amount.accessibility_name = "%s %s" % [balances[index], metals[index]]
		picture(denomination, "res://assets/ui/coin-%s.png" % metals[index].to_lower(), Vector2(17, 17))

func bag_cell(parent: Node, member: Dictionary, index: int, address: int) -> void:
	var stack: Dictionary = {} if index < 0 else member.bag[index]
	var item: Dictionary = book.items.get(stack.get("id", ""), {})
	var label := str(stack.qty) if not stack.is_empty() and stack.qty > 1 else ""
	var cell := action(parent, "", tap_bag_slot.bind(index, address), index == selected_stack and index >= 0)
	if not item.is_empty():
		var image := picture(cell, icon_path(item.icon), Vector2.ZERO)
		image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
		image.mouse_filter = MOUSE_FILTER_IGNORE
		if label != "":
			var count := text(cell, label, 14, CREAM)
			count.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
			count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			count.add_theme_constant_override("outline_size", 4)
			count.mouse_filter = MOUSE_FILTER_IGNORE
	cell.name = "BagCell%d" % address if address >= 0 else "Overflow%d" % index
	cell.accessibility_name = "Empty backpack slot" if item.is_empty() else item.name
	cell.custom_minimum_size = Vector2(57, 57)
	var border := Color("#876244") if item.is_empty() else item_color(item, true) if int(item.quality) > 1 else Color("#ac8051")
	cell.add_theme_stylebox_override("normal", box(Color("#2d1b13"), GOLD if (index == moving_stack or index == selected_stack) and index >= 0 else border, 5, 2, 4))
	bag_input.register_slot(cell, index, address)

func select_bag_container(container: int) -> void:
	backpack_index = container
	if moving_stack < 0:
		selected_stack = -1
	refresh(true)

func tap_bag_slot(index: int, address: int) -> void:
	if moving_stack >= 0:
		if moving_stack == index:
			arm_stack_move(index)
		elif address >= 0:
			drop_bag_stack(moving_stack, address)
		return
	if index >= 0:
		select_stack(index)

func arm_stack_move(index: int) -> void:
	moving_stack = -1 if moving_stack == index else index
	refresh(true)

func drop_on_bag_tab(index: int, container: int) -> void:
	var member := book.hero()
	if member.is_empty() or index < 0 or index >= member.bag.size():
		return
	if container > 0 and book.container_size(member, container) == 0:
		var item: Dictionary = book.items.get(member.bag[index].id, {})
		if int(item.get("bag", 0)) > 0 and book.equip(index, ChronicleScript.BAG_KEYS[container - 1]):
			backpack_index = container
			selected_stack = -1
			moving_stack = -1
			refresh(true)
		return
	drop_bag_stack(index, book.free_address(member, container))

func drop_bag_stack(index: int, address: int) -> void:
	var member := book.hero()
	if member.is_empty():
		return
	if address < 0:
		book.notice = "That bag has no empty slots."
	elif book.move_stack(member, index, address):
		backpack_index = address / ChronicleScript.BAG_STRIDE
		selected_stack = book.stack_at(member, address)
	moving_stack = -1
	refresh(true)

func faction_accent(faction: String) -> Color:
	return BLUE if faction == "Alliance" else Color("#db7655")

func character_reference(parent: Node, references: Array, fallback: String, accent: Color, height: int, race: String = "") -> void:
	var stage_frame := PanelContainer.new()
	stage_frame.add_theme_stylebox_override("panel", box(Color("#211810"), accent.darkened(0.38), 12, 2, 8))
	stage_frame.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(stage_frame)
	var stage_body := column(stage_frame, 4)
	var stage_surface := reference_stage(stage_body, height, race)
	var photo := picture(stage_surface, fallback if race.is_empty() else "", Vector2.ZERO)
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	photo.name = "CharacterReferencePhoto"
	if references.is_empty():
		photo.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		if not race.is_empty():
			photo.texture = race_badge(fallback)
	else:
		photo.texture = reference_picker.preview(str(references[clampi(reference_page, 0, references.size() - 1)]))
	var caption := text(stage_body, "Character reference" if references.is_empty() else "%d / %d" % [clampi(reference_page + 1, 1, references.size()), references.size()], 13, SOFT)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func reference_controls(parent: Node, references: Array, member: Dictionary) -> void:
	var controls := flow(parent, 5)
	if references.size() > 1 and (not show_race_examples or not member.is_empty() or stage != 1):
		action(controls, "‹", change_reference.bind(-1, references.size())).accessibility_name = "Previous character photo"
		action(controls, "›", change_reference.bind(1, references.size())).accessibility_name = "Next character photo"
	var add_photo := action(controls, "Add photo", choose_reference.bind(member))
	add_photo.name = "AddCharacterPhoto"
	add_photo.disabled = references.size() >= CharacterReference.LIMIT
	add_photo.tooltip_text = "PNG, JPG, or WebP · Up to three photos per hero"
	if not references.is_empty():
		action(controls, "Remove photo", remove_reference.bind(member))

func change_reference(delta: int, count: int) -> void:
	reference_page = posmod(reference_page + delta, count)
	refresh(true)

func choose_reference(member: Dictionary, from_frame: bool = false, replace_photo: bool = false) -> void:
	var generation := draft_generation
	var replace_index := int(member.get("portrait_page",0))
	reference_picker.pick(self, func(bytes: PackedByteArray, error: String) -> void:
		if member.is_empty() and (stage < 0 or draft_generation != generation):
			return
		if not member.is_empty() and not book.party.any(func(hero: Dictionary) -> bool: return is_same(hero, member)):
			return
		var references: Array = member.get("references", []) if not member.is_empty() else draft_references
		if not error.is_empty():
			show_reference_error(error)
			return
		if replace_photo and (member.is_empty() or replace_index < 0 or replace_index >= references.size()):
			return
		if references.size() >= CharacterReference.LIMIT and not replace_photo:
			return
		var encoded := CharacterReference.encode(bytes)
		if encoded.is_empty():
			show_reference_error("Choose a readable PNG, JPG, or WebP image.")
			return
		if replace_photo:
			references[replace_index] = encoded
			reference_page = replace_index
			for key in ["portrait_focus","portrait_magnification"]:
				member.get(key,{}).erase(str(replace_index))
		else:
			references.append(encoded)
			reference_page = references.size() - 1
		if from_frame: member.portrait_page = reference_page
		show_race_examples = false
		if not member.is_empty():
			member.references = references
			book.save()
		refresh(true))

func remove_reference(member: Dictionary) -> void:
	var references: Array = member.get("references", []) if not member.is_empty() else draft_references
	if references.is_empty():
		return
	var removed := clampi(reference_page,0,references.size()-1)
	references.remove_at(removed)
	for key in ["portrait_focus","portrait_magnification"]:
		if member.has(key):
			var stored: Dictionary = member[key]
			stored.erase(str(removed))
			for i in range(removed+1,references.size()+1):
				if stored.has(str(i)): stored[str(i-1)] = stored[str(i)]
				stored.erase(str(i))
	if not member.is_empty(): member.portrait_page = mini(removed,maxi(0,references.size()-1))
	reference_page = clampi(reference_page, 0, maxi(0, references.size() - 1))
	if not member.is_empty():
		book.save()
	refresh(true)

func show_reference_error(message: String) -> void:
	book.notice = message
	refresh(true)

func equipment_panel(parent: Node, member: Dictionary) -> void:
	var identity := row(parent, 9)
	picture(identity, "res://assets/crests/%s.webp" % member.crest, Vector2(88, 88) if middle else Vector2(72, 72))
	var info := column(identity, 4)
	heading(info, member.name, "%s · Up to %s armor" % [member["class"], Equipment.armor_limit(member["class"])],book.class_color(member))
	var armor := book.armor_pool(member)
	var total := text(info, "Armor total  ·  " + str(armor.formula), 14, SOFT)
	total.mouse_filter = MOUSE_FILTER_PASS
	total.tooltip_text = "\n".join(armor.sources)
	var display := row(parent, 6)
	var left := column(display, 5)
	var middle_panel := column(display, 5)
	var right := column(display, 5)
	left.size_flags_horizontal = SIZE_SHRINK_CENTER
	right.size_flags_horizontal = SIZE_SHRINK_CENTER
	for slot: String in Equipment.FLEX_SLOTS.slice(0, 3):
		equipment_tile(left, member, slot)
	for slot: String in Equipment.FLEX_SLOTS.slice(3):
		equipment_tile(right, member, slot)
	var references: Array = member.get("references", [])
	var guise := Racials.appearance(member)
	character_reference(middle_panel, guise.get("references", references), portrait_path(guise.get("portrait", member.portrait), guise.get("gender", member.get("gender", "male"))),
		faction_accent(member.faction), 300 if wide else 210, guise.get("race", member.race))
	var weapons := row(parent, 6)
	weapons.alignment = BoxContainer.ALIGNMENT_CENTER
	for slot: String in Equipment.WEAPON_SLOTS:
		equipment_tile(weapons, member, slot)
	reference_controls(parent, references, member)
	var bags := flow(parent, 5)
	for slot: String in Equipment.BAG_SLOTS:
		if member.equip.has(slot):
			var item: Dictionary = book.items.get(member.equip[slot], {})
			if not item.is_empty():
				var bag_button := action(bags, item.name, select_equip.bind(slot), selected_slot == slot, icon_path(item.get("icon", "")))
				bag_input.register_worn_hover(bag_button,slot)

func equipment_tile(parent: Container, member: Dictionary, slot: String) -> void:
	var item: Dictionary = book.items.get(member.equip.get(slot, ""), {})
	var caption: String = ChronicleScript.SLOT_NAMES[slot]
	var button := action(parent, "", select_equip.bind(slot), selected_slot == slot)
	button.name = "Equipment" + slot
	button.accessibility_name = "%s · %s" % [caption, item.get("name", "Empty")]
	if item.is_empty(): button.tooltip_text = caption + " · Empty"
	else: bag_input.register_worn_hover(button,slot)
	button.custom_minimum_size = Vector2(72, 83) if middle else Vector2(51, 68)
	var art_box := column(button, 1)
	art_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
	art_box.mouse_filter = MOUSE_FILTER_IGNORE
	art_box.alignment = BoxContainer.ALIGNMENT_CENTER
	var glyphs := {"main": "inv_sword_04", "off": "inv_shield_04", "ranged": "inv_weapon_bow_07"}
	var art_path := icon_path(item.get("icon", "") if not item.is_empty() else glyphs.get(slot, "inv_misc_gem_01"))
	var tile_icon := picture(art_box, art_path, Vector2(0, 46 if middle else 35))
	tile_icon.name = "EquipmentIcon"
	if item.is_empty():
		tile_icon.modulate = Color("#907354")
	var title := text(art_box, caption, 12 if middle else 10, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = MOUSE_FILTER_IGNORE

var collection_mount_type := "All mounts"

func collections_panel(parent: Node, member: Dictionary) -> void:
	text(parent, "Discovered items · %d" % member.discoveries.size(), 21, GOLD, true)
	var history := flow(parent)
	for key in member.discoveries:
		if book.items.has(key):
			var found: Dictionary = book.items[key]
			var art := picture(history, icon_path(found.icon), Vector2(38, 38))
			art.mouse_filter = MOUSE_FILTER_PASS
			bind_item_tip(art,found)
	var filters: Array = ["All mounts"] + Equipment.MOUNT_TYPES
	select_option(parent, filters, filters.find(collection_mount_type), func(index: int) -> void:
		collection_mount_type = filters[index]
		refresh(true))
	for group in ["mounts", "pets"]:
		text(parent, "Mounts" if group == "mounts" else "Companions", 25, GOLD, true)
		if member.get(group, []).is_empty():
			text(parent, "Your collection is empty.", 14, SOFT)
		var visible_count := 0
		for id in member.get(group, []):
			var item: Dictionary = book.items.get(id, {})
			if not item.is_empty() and (group != "mounts" or collection_mount_type == "All mounts" or collection_mount_type in Equipment.catalog_types(item)):
				var line := row(parent)
				picture(line, icon_path(item.icon), Vector2(36, 36))
				text(line, item.name, 16, item_color(item, true))
				visible_count += 1
		if visible_count == 0 and not member.get(group, []).is_empty():
			text(parent, "No mounts match this filter.", 14, SOFT)
	if book.table_mode:
		reputation_controls(parent, member)

func reputation_controls(parent: Node, member: Dictionary) -> void:
	var factions: Array = book.mount_factions.duplicate()
	if factions.is_empty():
		return
	text(parent, "Record faction Renown", 18, GOLD)
	var controls := flow(parent)
	var choice := select_option(controls, factions, 0, func(_index: int) -> void: pass)
	var rank := select_option(controls, Equipment.REPUTATION_RANKS, 3, func(_index: int) -> void: pass)
	var update := func() -> void: rank.select(int(member.get("reputation", {}).get(factions[choice.selected], 3)))
	choice.item_selected.connect(func(_index: int) -> void: update.call())
	update.call()
	action(controls, "Set rank", func() -> void:
		if not member.has("reputation"):
			member.reputation = {}
		member.reputation[factions[choice.selected]] = rank.selected
		book.notice = "%s · %s" % [factions[choice.selected], Equipment.REPUTATION_RANKS[rank.selected]]
		book.save()
		refresh(true))

func loot_panel(parent: Node, member: Dictionary) -> void:
	text(parent, "Game Master loot", 24, GOLD, true)
	var lookup := field(parent, "Search the item catalog (2 or more characters)", "")
	var results := column(parent, 5)
	lookup.text_changed.connect(func(query: String) -> void:
		clear_group(results)
		var needle := query.strip_edges().to_lower()
		if needle.length() < 2:
			return
		var count := 0
		for id in book.items:
			var item: Dictionary = book.items[id]
			if not item.name.to_lower().contains(needle):
				continue
			var button := action(results, "Give " + item.name, give_loot.bind(id), false, icon_path(item.icon))
			bind_item_tip(button,item)
			count += 1
			if count == 12:
				break
		if count == 0:
			text(results, "No matching items.", 14, SOFT))
	var coins := row(parent)
	var amount := SpinBox.new()
	amount.max_value = 10000000
	amount.custom_minimum_size = Vector2(115, 44)
	coins.add_child(amount)
	action(coins, "Grant copper", func() -> void:
		member.coin += int(amount.value)
		book.save()
		book.notice = "Party treasure recorded."
		refresh(true))

func give_loot(id: String) -> void:
	var member := book.hero()
	var bag: Array = member.bag.duplicate(true)
	book.receive(bag, id, 1)
	if book.slot_use(bag, member.equip) > book.bag_capacity(member):
		book.notice = "Your backpack is full."
	else:
		member.bag = bag
		book.notice = book.items[id].name + " added to the backpack."
		book.save()
	refresh(true)

func select_stack(index: int) -> void:
	selected_slot = ""
	selected_stack = index
	refresh(true)

func bag_stack(index: int) -> Dictionary:
	var actor := book.hero()
	if actor.is_empty() or index < 0 or index >= actor.bag.size():
		return {}
	return actor.bag[index]

func open_bag_actions(index: int, anchor: Vector2) -> void:
	var stack := bag_stack(index)
	if tab not in ["Pack","Party"] or (tab=="Pack" and inventory_mode!="Backpack") or stack.is_empty():
		return
	var item: Dictionary = book.items.get(stack.id, {})
	if item.is_empty():
		return
	var previous := get_node_or_null("BagActions")
	if previous != null:
		return
	moving_stack = -1
	var menu := PopupMenu.new()
	menu.name = "BagActions"
	menu.add_theme_stylebox_override("panel", box(Color("#2a180ff5"), GOLD, 6, 2, 7))
	menu.add_theme_constant_override("v_separation", 10)
	menu.add_theme_font_size_override("font_size", 17)
	var handlers: Array[Callable] = [inspect_bag_item.bind(index), trade_bag_item.bind(index), sell_supply, confirm_discard]
	menu.add_item("Inspect", 0)
	menu.add_item("Mark Active", handlers.size())
	handlers.append(panes.assign.bind("item:"+str(stack.id)))
	menu.add_item("Trade to party member", 1)
	var vendor_value := book.sale_price(item,{"id":item.shop_id} if item.has("shop_id") else {})
	menu.add_item("Sell for " + ChronicleScript.item_price(vendor_value) if vendor_value > 0 else "Sell · No vendor value", 2)
	menu.set_item_disabled(menu.get_item_index(2), vendor_value <= 0)
	for slot: String in book.gear_slots(book.hero(), item):
		menu.add_item("Equip · " + ChronicleScript.SLOT_NAMES[slot], handlers.size())
		menu.set_item_disabled(menu.item_count - 1, not Equipment.restriction(book.hero(), item).is_empty())
		handlers.append(equip_item.bind(slot))
	if int(item.get("collection", 0)):
		menu.add_item("Learn collectible", handlers.size())
		handlers.append(learn_collectible)
	elif not Equipment.supply(item).is_empty():
		menu.add_item("Consume one", handlers.size())
		handlers.append(use_supply)
	menu.add_separator()
	menu.add_item("Destroy one", 3)
	var owner: String = book.hero().identity
	menu.id_pressed.connect(func(id: int) -> void:
		if book.hero().get("identity") == owner and is_same(bag_stack(index), stack):
			selected_stack = index
			handlers[id].call_deferred())
	menu.popup_hide.connect(menu.queue_free)
	add_child(menu)
	var bottom := get_viewport().get_visible_rect().size
	var dimensions := Vector2i(270, menu.get_contents_minimum_size().y)
	var origin := Vector2i(clampf(anchor.x, 4, maxf(4, bottom.x - dimensions.x - 4)),
		clampf(anchor.y, 4, maxf(4, bottom.y - dimensions.y - 4)))
	menu.popup(Rect2i(origin, dimensions))

func inspect_bag_item(index: int) -> void:
	var stack := bag_stack(index)
	if stack.is_empty():
		return
	var dialog := AcceptDialog.new()
	dialog.title = "Inspect item"
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dialog.add_child(scroll)
	var info := paper(scroll,12)
	item_details(info, book.items[stack.id], int(stack.qty))
	var width := mini(int(size.x)-28,430)
	var height := mini(int(size.y)-88,505 if book.items[stack.id].has("illustration") else 385)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(width,height))

func bag_trade_targets(actor: Dictionary) -> Array:
	return book.transfers(actor).filter(func(target: Dictionary) -> bool: return target.get("kind", "Hero") != "Opponent")

func trade_bag_item(index: int) -> void:
	open_party_trade(index)

func select_equip(slot: String) -> void:
	selected_stack = -1
	selected_slot = slot
	refresh(true)

func equip_from_sheet(index: int, slot: String) -> void:
	selected_stack = index
	equip_item(slot)

func equip_item(slot: String) -> void:
	if book.equip(selected_stack, slot):
		selected_stack = -1
		var bag_index := ChronicleScript.BAG_KEYS.find(slot)
		if bag_index >= 0:
			backpack_index = bag_index + 1
			inventory_mode = "Backpack"
			book.notice = "Bag equipped · %d total slots." % book.bag_capacity(book.hero())
		else:
			selected_slot = slot
			inventory_mode = "Backpack"
			book.notice = "Equipment changed."
	refresh(true)

func unequip_item() -> void:
	if book.unequip(selected_slot):
		selected_slot = ""
		book.notice = "Item returned to the backpack."
	refresh(true)

func sell_supply() -> void:
	if book.sell_stack_item(selected_stack):
		selected_stack = -1
	refresh(true)

func hearth_home() -> void:
	var destination: String = book.hero().get("hearth", book.location)
	book.travel(destination)
	open_zone(destination)

func confirm_discard() -> void:
	var index := selected_stack
	var stack := bag_stack(index)
	if stack.is_empty():
		return
	var item: Dictionary = book.items[stack.id]
	var dialog := ConfirmationDialog.new()
	dialog.title = "Destroy item"
	dialog.dialog_text = "Destroy one %s?" % item.name
	dialog.ok_button_text = "Destroy"
	dialog.confirmed.connect(func() -> void:
		if is_same(bag_stack(index), stack):
			selected_stack = index
			remove_supply("Destroyed one " + item.name + "."))
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()

func use_supply() -> void:
	await use_supply_at(selected_stack)

func use_supply_at(index: int) -> void:
	var stack := bag_stack(index)
	if stack.is_empty():
		return
	if await book.use_consumable(index):
		selected_stack = -1
	refresh(true)

func learn_collectible() -> void:
	var member := book.hero()
	var id: String = member.bag[selected_stack].id
	var item: Dictionary = book.items[id]
	var gate: String = book.item_gate(member, item)
	if not gate.is_empty():
		book.notice = gate
		refresh(true)
		return
	var group := "mounts" if int(item.collection) == 5 else "pets"
	if member[group].has(id):
		book.notice = "You already know this collectible."
		refresh(true)
		return
	member[group].append(id)
	remove_supply("Collected " + item.name + ".")

func remove_supply(message: String) -> void:
	book.remove(book.hero().bag, selected_stack)
	selected_stack = -1
	book.notice = message
	book.save()
	refresh(true)

func select_hero(index: int, enter_world: bool = false) -> void:
	if index < 0 or index >= book.party.size():
		return
	backpack_index = 0
	moving_stack = -1
	spell_lane = "Shared"
	book.active = index
	reference_page = int(book.hero().get("portrait_page",0))
	selected_stack = -1
	selected_slot = ""
	if book.hero().get("kind", "") == "Hero":
		book.travel(book.character_zone(book.hero()))
	else:
		book.save()
	if enter_world:
		go("Party")
	else:
		refresh(true)



func world_screen(parent: VBoxContainer) -> void:
	var chart := wood(parent, 10)
	var nav := flow(chart, 6)
	action(nav, "Local map", go.bind("Journal"))
	action(nav, "Quest log", go.bind("Log"))
	if world_continent >= 0:
		action(nav, "‹ Azeroth", open_world_continent.bind("-1"))
	if not world_zone.is_empty():
		action(nav, "‹ " + WorldAtlas.continent_name(world_continent), open_world_continent.bind(str(world_continent)))
	var destinations: Array[Dictionary] = []
	if world_continent < 0:
		heading(chart, "Azeroth", "Choose a continent on the map.")
		for id: int in WorldAtlas.CONTINENTS:
			var continent: Array = WorldAtlas.CONTINENTS[id]
			var area: Rect2 = continent[2]
			destinations.append({"id": str(id), "name": continent[0], "area": area, "uv": area.get_center()})
		show_map(chart, "world", [], destinations, open_world_continent)
		return
	if world_zone.is_empty():
		heading(chart, WorldAtlas.continent_name(world_continent), "Choose a region on the map.")
		for id: String in WorldAtlas.REGIONS.get(world_continent, {}):
			if book.zones.has(id):
				destinations.append({"id": id, "name": zone_name(id), "uv": region_focus(world_continent, id), "marked": book.marked_regions.has(id)})
		show_map(chart, regional_map(world_continent), [], destinations, preview_world_zone)
		return
	var place := local_map_name(world_zone)
	var marked: bool = book.marked_regions.has(world_zone)
	var subtitle := "Added to Quest Maps" if marked else ""
	if world_zone in ["90011","90019"]:
		subtitle = "Specialization trainers" + (" · Added to Quest Maps" if marked else "")
	elif WorldAtlas.EXTRA_ZONES.has(world_zone):
		subtitle = "Map only · No imported quests" + (" · Added to Quest Maps" if marked else "")
	heading(chart, zone_name(world_zone), subtitle)
	var actions := flow(chart, 6)
	if marked:
		action(actions, "Open in Quest Maps", open_zone.bind(world_zone, "Journal"), true)
	else:
		action(actions, "Mark region", mark_world_zone, true)
	if WorldAtlas.STARTERS.has(world_zone):
		var region := WorldAtlas.region(world_zone)
		action(actions,"‹ "+zone_name(region),preview_world_zone.bind(region))
	for child: String in WorldAtlas.SUBREGIONS.get(world_zone, []):
		if book.zones.has(child):
			action(actions, zone_name(child), preview_world_zone.bind(child))
	if place.is_empty():
		show_map(chart, regional_map(world_continent), [], [], Callable(), region_focus(world_continent, world_zone))
	else:
		show_map(chart, place, book.zone_data(world_zone).get("npcs",[]) if marked or book.table_mode or book.visited.has(world_zone) else [])

func open_world_continent(id: String) -> void:
	world_continent = int(id)
	world_zone = ""
	refresh()

func preview_world_zone(id: String) -> void:
	if book.zones.has(id):
		world_zone = id
		refresh()

func mark_world_zone() -> void:
	book.mark_region(world_zone)
	refresh(true)



func spells_screen(parent: VBoxContainer) -> void:
	var header := wood(parent, 11)
	var actor := book.hero()
	if actor.is_empty():
		heading(header, "Spellbook")
		action(header, "Create a character", begin_creation, true)
		return
	var character_class: String = actor.get("class", "")
	var stat: String = actor.get("primary", "Intellect")
	var score := int(actor.stats.get(stat, 0))
	var header_title := row(header)
	picture(header_title, "res://assets/crests/%s.webp" % actor.get("crest", "mage"), Vector2(96, 96) if middle else Vector2(78, 78))
	heading(column(header_title, 3), character_class + " spellbook", "%s  ·  %s %d" % [actor.name, stat, score])
	class_status(header, actor)
	companion_status(header, actor)
	class_spellbook(parent, header, actor, book.spellbook_groups(actor))

var spell_lane := "Shared"

func set_specialty(actor: Dictionary, lane: String) -> void:
	if services.active() and (book.location != zone_id or lane != book.trainer_school(actor, contact, zone_id)): return
	if not Kit.state(actor).spec.is_empty() and (zone_id != book.location or not book.trainer_for(actor, contact)):
		return
	if book.encounter.is_empty() and Kit.change_specialization(book, actor, lane):
		spell_lane = lane
		book.save()
	refresh(true)

func pin_button(parent: Node, actor: Dictionary, key: String) -> void:
	action(parent, "Edit hotbar" if key in actor.shortcuts else "Assign to hotbar", panes.assign.bind(key))

func spell_art(actor: Dictionary, spell: Dictionary) -> String:
	if spell.has("client_icon"): return icon_path(spell.client_icon)
	if spell.has("profile"):
		var icons := {"ward": "inv_shield_04", "strike": "ability_rogue_ambush", "snare": "spell_frost_frostnova", "dash": "ability_rogue_sprint", "heal": "spell_holy_holybolt"}
		var art := icon_path(icons[spell.profile])
		if has_art(art):
			return art
	if spell.has("icon"):
		var path := icon_path(spell.icon) if spell.has("legacy") else "res://assets/class-kits/%s.webp" % spell.icon
		if has_art(path):
			return path
	return "res://assets/crests/%s.webp" % actor.crest

func use_prepared(actor: Dictionary, spell: Dictionary) -> void:
	if not book.can_cast_prepared(actor, spell.id):
		book.notice = "Finish preparing your toolkit in the Spellbook."
		refresh(true)
		return
	if spell.get("manual_origin",false):
		book.notice = spell.name + ": " + spell.description
		refresh(true)
		return
	if spell.has("legacy"):
		await use_class_spell(actor, spell)
	else:
		await class_options(actor, spell)

func shortcuts(parent: Node, actor: Dictionary) -> void:
	var strip := flow(parent, 5)
	for key: String in actor.shortcuts:
		if key.is_empty(): continue
		var id := key.get_slice(":", 1)
		var button: Button
		match key.get_slice(":", 0):
			"spell":
				var group := book.ability_group(actor, id)
				if not group.is_empty():
					var source: Array = book.class_kits[actor["class"]][group]
					var spell: Dictionary = source.filter(func(v): return v.id == id)[0]
					button = dice_action(strip, spell.name, use_prepared.bind(actor, spell), true, spell_art(actor, spell))
					button.disabled = Kit.cooling(actor,id) or not book.can_cast_prepared(actor,id)
			"item":
				if book.items.has(id):
					var item: Dictionary = book.items[id]
					var index: int = actor.bag.find_custom(func(stack): return stack.id == id)
					button = dice_action(strip, item.name, use_supply_at.bind(index), true, icon_path(item.icon))
					button.disabled = index < 0
			"race":
				for entry in Racials.entries(book, actor.race):
					if entry[0] == id:
						button = action(strip, entry[1], tabletop.racial_picker.bind(actor, entry), true, icon_path(entry[2]))
						button.disabled = not Racials.problem(book, actor, entry).is_empty()
		action(strip, "×", remove_shortcut.bind(actor, key)).tooltip_text = "Remove shortcut"
	if actor.shortcuts.count("") == actor.shortcuts.size():
		action(strip, "Pin abilities", go.bind("Spells"))
		action(strip, "Pin supplies", go.bind("Pack"))
	if actor.get("preparing", false):
		action(strip, "Prepare toolkit", go.bind("Spells"), true)

func remove_shortcut(actor: Dictionary, key: String) -> void:
	if key in actor.shortcuts: actor.shortcuts[actor.shortcuts.find(key)] = ""
	book.save()
	refresh(true)

func training_label(actor: Dictionary, id: Variant) -> String:
	var price := book.ability_cost(actor, id)
	return "Class trainer · " + ChronicleScript.coin_text(price) if price > 0 else "Learn from a class trainer"

func class_status(parent: VBoxContainer, actor: Dictionary) -> void:
	var maximum := Kit.resource_max(actor)
	if maximum > 0:
		var data := Kit.state(actor)
		var resource_row := flow(parent, 5)
		var name := "Inspire dice" if Kit.resource(actor) == "Inspire" else Kit.resource(actor)
		var die := Kit.scale_die(actor)
		var suffix := " · %s each" % ("1" if die == 1 else "d%d" % die) if Kit.resource(actor) in ["Inspire", "Combo Points"] else ""
		var label := text(resource_row, "%s %d / %d%s" % [name, int(data.pool), maximum, suffix], 20, GOLD, true)
		label.name = "ClassResource"
		var pips := ""
		for index in range(maximum):
			pips += "◆" if index < int(data.pool) else "◇"
		text(resource_row, pips, 16, BLUE if Kit.resource(actor) == "Mana" else GOLD)
		for delta in [-1,1]:
			action(resource_row,"−" if delta<0 else "+",func():
				Kit.adjust_resource(actor,delta)
				book.save()
				refresh(true))
		if not str(data.seal).is_empty():
			text(parent, "Seal of " + str(Kit.SEALS.get(data.seal, "")), 15, SOFT)
		if not str(data.totem).is_empty() and data.totem == "earthbind":
			text(parent, "Earthbind Totem · %d rounds" % int(data.get("totem_rounds", 0)), 15, SOFT)
	var effects := Kit.active(actor)
	for key in effects.keys():
		var entry: Dictionary = effects[key]
		var details := str(entry.label)
		if entry.has("armor"):
			details += " · %+d Armor" % int(entry.armor)
		if entry.has("absorb"):
			details += " · %d absorption left" % int(entry.absorb)
		if entry.has("charges"):
			details += " · %d uses" % int(entry.charges)
		if entry.has("rounds"):
			details += " · %d rounds" % int(entry.rounds)
		if not str(entry.get("focus", "")).is_empty():
			details += " · Focus " + entry.focus
		if entry.has("notice"):
			details += " · " + str(entry.notice)
		var effect_row := flow(parent)
		text(effect_row, details, 14, SOFT)
		action(effect_row,"End",func():
			effects.erase(key)
			actor.hp = mini(actor.hp,book.max_health(actor))
			book.save()
			refresh(true))

func companion_status(parent: VBoxContainer, actor: Dictionary) -> void:
	for member: Dictionary in book.party:
		if member.get("owner", "") == actor.identity:
			text(parent, "%s · %d/%d HP · %d ft · Armor %s · Agility %d" % [
				member.name, member.hp, book.max_health(member), Kit.movement(member),
				book.armor_pool(member).formula, book.effective_stat(member, "Agility")], 15, GOLD)
	if not Kit.pet_active(actor):
		return
	var pet: Dictionary = Kit.state(actor).elemental
	var line := row(parent, 8)
	picture(line, "res://assets/class-kits/kit_%s.webp" % pet.id, Vector2(42, 42))
	var caption := column(line, 3)
	var title := text(caption, pet.name, 22, GOLD, true)
	title.name = "ElementalCompanion"
	var defense := "Armor d%d" % Kit.pet_armor_die(pet) if pet.id == "earth_elemental" else "Dodge ±%d" % int(pet.stat)
	text(caption, "%d/%d HP · %d ft · %s · %d rounds" % [pet.hp, pet.max_hp, pet.move, defense, pet.rounds], 15, SOFT)
	var controls := flow(parent, 5)
	var names: Array = Kit.ELEMENTALS[pet.id]
	var icons: Array = {"fire_elemental": ["spell_fire_firebolt02", "spell_fire_immolation"],
		"earth_elemental": ["inv_elemental_primal_earth", "spell_nature_stoneclawtotem"],
		"water_elemental": ["spell_frost_frostbolt02", "spell_frost_summonwaterelemental"]}[pet.id]
	var first := {"name": names[3], "id": "elemental_action", "target": "enemy", "index": 0}
	var second := {"name": names[4], "id": "elemental_action", "target": "ally" if pet.id == "water_elemental" else "enemies" if pet.id == "fire_elemental" else "enemy", "index": 1}
	for spell: Dictionary in [first, second]:
		dice_action(controls, "%s · 1 AP" % spell.name, class_options.bind(actor, spell), false, icon_path(icons[int(spell.index)]))
	dice_action(controls, "Resolve hit on elemental", elemental_defense.bind(actor))
	action(controls, "Dismiss", func() -> void:
		Kit.remove_totem(book, actor)
		book.save()
		refresh(true))

func elemental_defense(actor: Dictionary) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Hit on " + str(Kit.state(actor).elemental.name)
	dialog.ok_button_text = "Resolve"
	var controls := column(dialog, 8)
	text(controls, "Incoming damage", 15)
	var value := SpinBox.new()
	value.min_value = 1
	value.max_value = 1000
	value.value = 5
	controls.add_child(value)
	var defend := CheckButton.new()
	defend.text = "Use elemental defense"
	defend.button_pressed = true
	controls.add_child(defend)
	var mode: int = book.rules.mode_override
	dialog.confirmed.connect(func() -> void:
		var damage := int(value.value)
		var use_defense := defend.button_pressed
		dialog.queue_free()
		run_dice_action(func() -> void:
			book.notice = (await Kit.defend_pet(book, actor, damage, use_defense))
			refresh(true), mode))
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(mini(int(size.x) - 28, 390), 210))

func class_spellbook(parent: VBoxContainer, header: VBoxContainer, actor: Dictionary, groups: Dictionary) -> void:
	var data := Kit.state(actor)
	var specializations := groups.keys()
	specializations.erase("Shared")
	var points := book.class_stat_total(actor)
	var capacity := book.class_capacity(actor)
	text(header, "%s + %s  ·  %d class points  ·  %s" % [actor.primary, actor.secondary, points, "Mastered" if points >= 15 else "Mastery at 15"], 15, SOFT)
	var preparing: bool = actor.get("preparing", false)
	var status := flow(header)
	text(status, "%d / %d prepared   ·   %d learned" % [actor.prepared.size(), capacity, actor.known_abilities.size()], 18, GOLD)
	if preparing:
		action(status, "Finish preparing", func() -> void:
			actor.preparing = false
			book.save()
			refresh(true), true)
	else:
		if actor.get("rested",false): action(status,"Prepare spells",func():
			actor.rested=false
			actor.preparing=true
			book.save()
			refresh(true))
		else: text(status, "Rest to change your toolkit.", 14, SOFT)
	if points < 5:
		text(header, "Choose a specialization at five class points.", 15, SOFT)
	elif data.spec == "":
		var select := flow(header)
		for lane in specializations:
			action(select, "Choose " + lane, set_specialty.bind(actor, lane), true).disabled = not book.encounter.is_empty()
	else:
		text(header, data.spec + "  ·  Visit a class trainer to change specialization.", 15, SOFT)
	if book.encounter.is_empty():
		dice_action(header, "Advance 1 minute", func() -> void:
			await Kit.tick(book, 10, actor)
			book.save()
			refresh(true))
	if not Kit.active_form(actor).is_empty():
		action(header, "Leave form", class_options.bind(actor, {"id": "end_form", "name": "Leave form", "school": "Form", "cost": 0, "ap": 0, "target": "self"}))
	if not groups.has(spell_lane):
		spell_lane = "Shared"
	var tabs := flow(header, 4)
	for lane in groups:
		action(tabs, "General" if lane == "Shared" else lane, show_lane.bind(lane), lane == spell_lane)
	var grid := GridContainer.new()
	grid.columns = 2 if wide else 1
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	parent.add_child(grid)
	for spell: Dictionary in groups[spell_lane]:
		var id: String = spell.id
		var known := book.ability_known(actor, id)
		var ready := book.ability_ready(actor, id)
		var reason := book.ability_lock(actor, id)
		var tier := book.ability_tier(actor, id)
		var card := wood(grid, 11)
		var line := row(card, 7)
		var art := picture(line, spell_art(actor, spell), Vector2(48, 48))
		var labels := column(line, 3)
		text(labels, spell.name, 22, GOLD if known else Color("#c6bfb4"), true)
		if not known:
			art.modulate = Color("#858585")
		if Kit.cooling(actor,id): panes.shade(art)
		var rank: String = "Basic" if tier == 0 else "Capstone" if tier == 15 else "Keystone" if book.class_kits[actor["class"]][spell_lane][0].id == id else "Advanced" if tier == 10 else "Technique"
		var state := "Prepared" if ready else "Learned" if known else "Eligible" if reason.is_empty() else "Locked"
		text(labels, rank + "  ·  " + state + ("  ·  %d points" % tier if tier else ""), 14, SOFT)
		var cost := "1–5 Inspire" if id == "travel" else "Choose Combo Points" if id in Kit.COMBO_SPENDERS else "%d %s" % [int(spell.cost), Kit.resource(actor)] if int(spell.cost) > 0 else ""
		if not spell.has("legacy"):
			text(card, "Passive" if spell.school == "Passive" else "%d AP" % int(spell.ap) + ("  ·  " + cost if cost != "" else ""), 14, SOFT)
		text(card, Rules.formula(spell.description, book.effective_stat(actor, actor.primary)), 15, CREAM if known else Color("#cec7bc"))
		if not reason.is_empty():
			text(card, reason, 14, SOFT)
		if not known:
			text(card, training_label(actor, id), 14, SOFT)
		elif not reason.is_empty():
			continue
		elif preparing:
			action(card, "Remove" if ready else "Prepare", toggle_spell.bind(actor, id), ready).disabled = not ready and actor.prepared.size() >= capacity
		elif ready and spell.school != "Passive":
			var controls := flow(card, 4)
			dice_action(controls, "Rest to recharge" if Kit.cooling(actor,id) else "Use ability", use_prepared.bind(actor, spell), true).disabled = Kit.cooling(actor,id)
			pin_button(controls, actor, "spell:" + id)
	if spell_lane == "Shared":
		tabletop.racial_actions(wood(parent), actor)
		for stack: Dictionary in actor.bag:
			var learned: Dictionary = book.items.get(stack.id, {})
			if learned.get("category") == "Spell":
				tabletop.power_row(wood(parent, 12), actor, learned, stack.id)

func show_lane(lane: String) -> void:
	spell_lane = lane
	refresh()

func toggle_spell(actor: Dictionary, id: String) -> void:
	book.toggle_prepared(actor, id)
	refresh(true)

func class_attack(actor: Dictionary, weapon: Dictionary) -> void:
	await class_options(actor, {"id": "weapon_action", "name": weapon.name, "target": "enemies" if Kit.state(actor).seal == "command" else "enemy", "weapon": weapon})

func class_options(actor: Dictionary, spell: Dictionary) -> void:
	var needs_options: bool = spell.id in ["imbue", "heroes", "travel", "travel_form","holy_shock","inspire"] or spell.id in Kit.COMBO_SPENDERS
	if not needs_options:
		await finish_class_cast(actor, spell)
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = spell.name
	dialog.ok_button_text = "Use ability"
	var panel := column(dialog, 6)
	var option := [""]
	var points := [1]
	if spell.id in ["holy_shock","inspire"]:
		var choices := ["Healing","Damage"] if spell.id=="holy_shock" else ["Bonus","Penalty"]
		option[0] = choices[0]
		select_option(panel,choices,0,func(index: int): option[0]=choices[index])
	if spell.id in ["imbue", "heroes"]:
		var modes: Array = Rules.STATS if spell.id == "heroes" else ["Flametongue", "Windfury", "Frostbrand"] if Kit.state(actor).spec == "Enhancement" else ["Flametongue"]
		option[0] = modes[0]
		select_option(panel, modes, 0, func(index: int) -> void: option[0] = modes[index])
	if spell.id == "travel_form":
		var variants := Kit.travel_choices(book, actor)
		option[0] = variants[0]
		select_option(panel, variants, 0, func(index: int) -> void: option[0] = variants[index])
	if spell.id == "travel" or spell.id in Kit.COMBO_SPENDERS:
		var amount := SpinBox.new()
		amount.min_value = 1
		amount.max_value = maxi(1, int(Kit.state(actor).pool))
		amount.value = 1
		amount.suffix = " " + Kit.resource(actor)
		amount.value_changed.connect(func(value: float) -> void: points[0] = int(value))
		panel.add_child(amount)
	var mode: int = book.rules.mode_override
	dialog.confirmed.connect(func() -> void:
		dialog.queue_free()
		run_dice_action(finish_class_cast.bind(actor, spell, option[0], points[0]), mode))
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(mini(int(size.x) - 26, 420), 180))

func finish_class_cast(actor: Dictionary, spell: Dictionary, option: String = "", points: int = 1) -> void:
	book.notice = await Kit.table_cast(book,actor,spell,option,points)
	refresh(true)

func use_class_spell(actor: Dictionary, spell: Dictionary) -> void:
	if Kit.disabled(actor) or Kit.active(actor).has("silenced"):
		book.notice = "This character cannot cast right now."
		refresh(true)
		return
	if not book.can_cast_prepared(actor,str(spell.id)):
		return
	if int(spell.id) == 78:
		var weapon: Dictionary = book.items.get(actor.equip.get("main", ""), {})
		if not book.meets_gear_stats(actor, weapon):
			book.notice = book.item_gate(actor, weapon)
			return
		if not weapon.is_empty() and book.item_dice(weapon, actor).x > 0:
			spell = spell.duplicate()
			var dice := book.item_dice(weapon, actor)
			spell.die = dice.x
			spell.diceCount = dice.y
			spell.weapon_roll = true
			spell.weapon_adv = Equipment.advantage(weapon)
	Kit.begin_spell(book, actor, spell)
	match str(spell.id):
		"17","1463":
			Kit.effect(actor,"technique_ward",spell.name,{"armor":book.effective_stat(actor,spell.stat)+Kit.spell_outcome(book,actor),"charges":1})
		"12042":
			Kit.effect(actor,"arcane_intellect",spell.name,{"amount":book.effective_stat(actor,spell.stat)+Kit.spell_outcome(book,actor),"charges":1})
	await tabletop.roll_item(actor, spell, str(int(spell.id)))
	Kit.finish_spell(book)
