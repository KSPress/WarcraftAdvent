class_name TavernUI
extends Control

const INK = Color("#432817")
const GOLD = Color("#f1cc80")
const CREAM = Color("#fff1d2")
const SOFT = Color("#d5af78")
const BLUE = Color("#76b7dc")
const GREEN = Color("#a8d28c")
const DARK = Color("#24150d")
const DEFAULT_ICON = "res://assets/icons/inv_misc_questionmark.webp"

var display_font: Font
var reading_font: Font
var parchment: Texture2D
var art := {}
var bundled_origin_icons: Dictionary = {}
var origin_icons_loaded := false
var atlas_regions := {}

var hosted_art := {}
var art_origin := ""
var art_queue: Array[String] = []
var art_active := 0

# A bitmap fallback lets labels, buttons, menus and hover tips share coin art.
func coin_font() -> FontFile:
	var font := FontFile.new()
	font.fixed_size = 16
	font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	font.set_cache_ascent(0,16,13)
	font.set_cache_descent(0,16,3)
	var size_key := Vector2i(16,0)
	for i in range(3):
		var glyph := 0xe810 + i
		var coin: Texture2D = load("res://assets/ui/coin-%s.png" % ["gold","silver","copper"][i])
		font.set_texture_image(0,size_key,i,coin.get_image())
		font.set_glyph_texture_idx(0,size_key,glyph,i)
		font.set_glyph_uv_rect(0,size_key,glyph,Rect2(0,0,16,16))
		font.set_glyph_offset(0,size_key,glyph,Vector2(0,-13))
		font.set_glyph_size(0,size_key,glyph,Vector2(16,16))
		font.set_glyph_advance(0,16,glyph,Vector2(17,0))
	return font

func init_style() -> void:
	if OS.has_feature("hosted_preview") and OS.has_feature("web"):
		art_origin = str(JavaScriptBridge.eval("window.location.origin"))
		hosted_art = JSON.parse_string(JavaScriptBridge.eval("JSON.stringify(window.waArt)"))
	display_font = load("res://assets/display.ttf")
	reading_font = load("res://assets/reading.ttf")
	var symbols: Font = load("res://assets/ui/ui-symbols.ttf")
	var coins := coin_font()
	display_font.fallbacks = [coins,symbols]
	reading_font.fallbacks = [coins,symbols]
	parchment = load("res://assets/paper.webp")
	var skin := Theme.new()
	skin.default_font = reading_font
	skin.default_font_size = 15
	for kind in ["Button", "CheckButton", "OptionButton"]:
		skin.set_color("font_color", kind, CREAM)
		skin.set_color("font_hover_color", kind, Color.WHITE)
		skin.set_color("font_pressed_color", kind, GOLD)
		skin.set_color("font_disabled_color", kind, Color("#aa9073"))
		skin.set_stylebox("normal", kind, plaque(Color("#805a37")))
		skin.set_stylebox("hover", kind, plaque(Color("#ad7c49")))
		skin.set_stylebox("pressed", kind, plaque(Color("#b38038")))
		skin.set_stylebox("disabled", kind, plaque(Color("#544137")))
		skin.set_stylebox("focus", kind, box(Color.TRANSPARENT, BLUE.lightened(0.2), 7, 2))
	for kind in ["LineEdit", "TextEdit"]:
		skin.set_color("font_color", kind, CREAM)
		skin.set_color("font_placeholder_color", kind, SOFT)
		skin.set_stylebox("normal", kind, box(Color("#2c1810"), Color("#a27043"), 6, 1, 12))
		skin.set_stylebox("focus", kind, box(Color.TRANSPARENT, GOLD, 6, 2))
	skin.set_stylebox("panel", "PopupMenu", box(DARK, GOLD, 6, 1, 8))
	skin.set_stylebox("hover", "PopupMenu", box(Color("#744a28"), GOLD, 4, 1))
	for kind in ["VScrollBar", "HScrollBar"]:
		skin.set_stylebox("scroll", kind, box(Color("#2b1a10"), Color("#674325"), 4, 1, 3))
		skin.set_stylebox("grabber", kind, box(Color("#a66f3c"), Color("#d39e58"), 5, 1, 4))
		skin.set_stylebox("grabber_highlight", kind, box(Color("#cb985b"), GOLD, 5, 1, 4))
		skin.set_stylebox("grabber_pressed", kind, box(Color("#d7a266"), GOLD, 5, 1, 4))
	skin.set_stylebox("panel", "AcceptDialog", box(Color("#321d12"), GOLD, 8, 2, 16))
	skin.set_color("title_color", "Window", GOLD)
	skin.set_stylebox("embedded_border", "Window", box(Color("#321d12"), GOLD, 8, 2, 24))
	theme = skin

func box(fill: Color, edge: Color, rounded: int = 8, weight: int = 1, pad: int = 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(weight)
	style.set_corner_radius_all(rounded)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, pad)
	return style

func wood(parent: Node, pad: int = 16, opacity: float = 1.0) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var border := box(Color("#26160f"), Color("#b38450"), 8, 2, pad)
	border.draw_center = false
	frame.add_theme_stylebox_override("panel", border)
	parent.add_child(frame)
	var material := texture("res://assets/ui/inlay.jpg")
	border.draw_center = material == null
	frame.draw.connect(func() -> void:
		var inside := Rect2(Vector2(3, 3), frame.size - Vector2(6, 6))
		if material and inside.has_area():
			var crop_size := inside.size / maxf(inside.size.x, inside.size.y) * material.get_width()
			var crop := Rect2((material.get_size() - crop_size) * 0.5, crop_size)
			frame.draw_texture_rect_region(material, inside, crop, Color(Color("#644834"), opacity)))
	return column(frame)

func paper(parent: Node, pad: int = 18) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxTexture.new()
	style.texture = parchment
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, pad)
	frame.add_theme_stylebox_override("panel", style)
	parent.add_child(frame)
	return column(frame)

func column(parent: Node, gap: int = 12) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.add_theme_constant_override("separation", gap)
	parent.add_child(node)
	return node

func row(parent: Node, gap: int = 10) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.add_theme_constant_override("separation", gap)
	parent.add_child(node)
	return node

func flow(parent: Node, gap: int = 10) -> HFlowContainer:
	var node := HFlowContainer.new()
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.add_theme_constant_override("h_separation", gap)
	node.add_theme_constant_override("v_separation", gap)
	parent.add_child(node)
	return node

func text(parent: Node, message: String, points: int = 15, color: Color = CREAM, heading: bool = false) -> Label:
	var label := Label.new()
	label.text = message
	label.autowrap_mode = TextServer.AUTOWRAP_OFF if parent is HBoxContainer or parent is HFlowContainer else TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", display_font if heading else reading_font)
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func rule(parent: Node, tint: Color = SOFT) -> void:
	var line := ColorRect.new()
	line.color = Color(tint, 0.45)
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)

func action(parent: Node, title: String, call: Callable, primary: bool = false, icon_path: String = "") -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 44
	button.add_theme_constant_override("icon_max_width", 32)
	if parent is VBoxContainer:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	elif parent is HFlowContainer and title.length() > 28:
		button.custom_minimum_size.x = 215
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if primary:
		if parent.has_theme_stylebox("chosen","Button"):
			button.add_theme_stylebox_override("normal",parent.get_theme_stylebox("chosen","Button"))
			button.add_theme_color_override("font_color",GOLD)
		else:
			button.add_theme_stylebox_override("normal", plaque(Color("#b47d37")))
	if not icon_path.is_empty():
		button.icon = texture(icon_path)
		if title.is_empty(): button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if call.is_valid():
		button.pressed.connect(call)
	parent.add_child(button)
	return button

func bundled_icon(path: String) -> String:
	if not path.begins_with("res://assets/icons/"): return ""
	if not origin_icons_loaded:
		origin_icons_loaded = true
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/origin_icon_assets.json"))
		if parsed is Dictionary: bundled_origin_icons = parsed
	return bundled_origin_icons.get(path.get_file().get_basename(),"")

func has_art(path: String) -> bool:
	return hosted_art.has(path) or ResourceLoader.exists(path) or not bundled_icon(path).is_empty()

# Return a stable texture immediately so map geometry and existing controls
# retain their dimensions while the browser fetches only the visible artwork.
func fetch_art(path: String, attempt := 0) -> void:
	var request := HTTPRequest.new()
	request.timeout = 25
	request.max_redirects = 0
	add_child(request)
	art_active += 1
	var status := request.request(art_origin + "/" + str(hosted_art[path][0]))
	var image := Image.new()
	var loaded := false
	if status == OK:
		var reply: Array = await request.request_completed
		if reply[0] == HTTPRequest.RESULT_SUCCESS and reply[1] == 200:
			var decoder := image.load_png_from_buffer if path.ends_with(".png") else image.load_webp_from_buffer
			loaded = decoder.call(reply[3]) == OK
	request.queue_free()
	art_active -= 1
	if loaded:
		art[path].set_image(image)
	elif attempt < 2:
		await get_tree().create_timer(1.0 + attempt).timeout
		fetch_art(path, attempt + 1)
	else:
		push_warning("Could not load " + path)
		art.erase(path)
	if not art_queue.is_empty() and art_active < 6:
		fetch_art(art_queue.pop_front())

func texture(path: String) -> Texture2D:
	if not art.has(path) and hosted_art.has(path):
		var info: Array = hosted_art[path]
		var preview := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
		preview.fill(Color("#392921"))
		var placeholder := ImageTexture.create_from_image(preview)
		placeholder.set_size_override(Vector2i(int(info[1]), int(info[2])))
		art[path] = placeholder
		if art_active < 6:
			fetch_art(path)
		else:
			art_queue.append(path)
	if not art.has(path):
		art[path] = load(path) if ResourceLoader.exists(path) else null
		if art[path] == null:
			var encoded := bundled_icon(path)
			if not encoded.is_empty():
				var image := Image.new()
				if image.load_webp_from_buffer(Marshalls.base64_to_raw(encoded)) == OK:
					art[path] = ImageTexture.create_from_image(image)
	return art[path]

func art_region(sheet: String, bounds: Rect2) -> Texture2D:
	var key := sheet + str(bounds)
	if not atlas_regions.has(key):
		var source := texture("res://assets/ui/" + sheet + ".jpg")
		if source == null:
			return null
		var region := AtlasTexture.new()
		region.atlas = source
		region.region = bounds
		region.filter_clip = true
		atlas_regions[key] = region
	return atlas_regions[key]

func plaque(tint: Color) -> StyleBox:
	var detail := art_region("workbench", Rect2(87, 838, 239, 78))
	if detail == null:
		return box(tint.darkened(0.3), GOLD.darkened(0.3), 6, 1)
	var style := StyleBoxTexture.new()
	style.texture = detail
	style.modulate_color = tint
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, 12)
		style.set_content_margin(side, 8)
	return style

func corner_trim(frame: Control) -> void:
	var trim := art_region("brass", Rect2(97, 16, 126, 125))
	if trim == null:
		return
	frame.draw.connect(func() -> void:
		for index in range(4):
			var flip_x := index % 2 == 1
			var flip_y := index >= 2
			frame.draw_set_transform(Vector2(frame.size.x if flip_x else 0.0, frame.size.y if flip_y else 0.0), 0.0, Vector2(-1 if flip_x else 1, -1 if flip_y else 1))
			frame.draw_texture_rect(trim, Rect2(0, 0, 30, 30), false)
		frame.draw_set_transform(Vector2.ZERO))

func picture(parent: Node, path: String, minimum: Vector2, fit: int = TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture(path)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = fit
	image.custom_minimum_size = minimum
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image

func field(parent: Node, hint: String, initial: String, max_chars: int = 90) -> LineEdit:
	var entry := LineEdit.new()
	entry.placeholder_text = hint
	entry.text = initial
	entry.max_length = max_chars
	entry.custom_minimum_size.y = 46
	parent.add_child(entry)
	return entry

func select_option(parent: Node, options: Array, current: int, call: Callable) -> OptionButton:
	var choice := OptionButton.new()
	choice.fit_to_longest_item = false
	if parent is VBoxContainer:
		choice.clip_text = true
		choice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choice.custom_minimum_size.y = 46
	for option in options:
		choice.add_item(str(option))
	choice.select(current)
	choice.item_selected.connect(call)
	parent.add_child(choice)
	return choice

func margin(parent: Node, padding: int) -> MarginContainer:
	var inset := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		inset.add_theme_constant_override("margin_" + side, padding)
	parent.add_child(inset)
	return inset

func icon_path(name: String) -> String:
	return "res://assets/icons/%s.webp" % name if not name.is_empty() else DEFAULT_ICON

func portrait_path(name: String, gender: String = "male") -> String:
	var variant := "female" if gender == "female" else "male"
	var key := "kultiran" if name == "kul-tiran" else name
	var extension := "tres" if key == "forgotten" else "webp"
	var supplied := "res://assets/races/%s-%s.%s" % [key, variant, extension]
	if has_art(supplied):
		return supplied
	if variant == "female":
		var female := "res://assets/portraits/female%s.webp" % name
		if has_art(female):
			return female
	if name == "bloodelf" and not ResourceLoader.exists("res://assets/portraits/bloodelf.webp"):
		return icon_path("achievement_character_bloodelf_male")
	return icon_path(name.substr(1)) if name.begins_with("@") else "res://assets/portraits/%s.webp" % name

func race_badge(path: String) -> Texture2D:
	var key := "race badge:" + path
	if art.has(key):
		return art[key]
	var source := texture(path)
	if source == null:
		return null
	var portrait: Image = source.atlas.get_image().get_region(Rect2i(source.region)) if source is AtlasTexture else source.get_image()
	if portrait == null or portrait.is_empty():
		return source
	if portrait.is_compressed() and portrait.decompress() != OK:
		return source
	# Crop the original frame so the same beveled border surrounds every portrait.
	var inset := Vector2i(Vector2(portrait.get_size()) * 0.09)
	portrait = portrait.get_region(Rect2i(inset, portrait.get_size() - inset * 2))
	portrait.resize(66, 66, Image.INTERPOLATE_LANCZOS)
	var badge := Image.create_empty(80, 80, false, Image.FORMAT_RGBA8)
	for y in range(80):
		for x in range(80):
			var nearest_x := mini(x, 79 - x)
			var nearest_y := mini(y, 79 - y)
			var edge := minf(mini(nearest_x, nearest_y), (nearest_x + nearest_y - 11) * 0.707)
			if edge < 0:
				continue
			var bevel := Color("#373739")
			if edge >= 7:
				bevel = portrait.get_pixel(x - 7, y - 7)
			elif edge >= 2 and edge < 5:
				bevel = Color("#bbbcc0") if x + y < 83 else Color("#76777c")
			elif edge >= 5:
				bevel = Color("#515256")
			badge.set_pixel(x, y, bevel)
	art[key] = ImageTexture.create_from_image(badge)
	return art[key]

