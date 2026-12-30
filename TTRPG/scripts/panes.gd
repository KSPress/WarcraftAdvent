extends RefCounted

# Author in portrait units. Wide screens place the two halves side by side.
const Rules = preload("res://scripts/four_rules.gd")
const Kit = preload("res://scripts/class_kit.gd")
const Equipment = preload("res://scripts/equipment_rules.gd")
const Racials = preload("res://scripts/racial_abilities.gd")
const GOLD = Color("#ffda79")
const INK = Color("#321507")
var ui
var book
var hero
var panel
var left
var right
var wide
var crest
var detailed := false
var map_expanded := false
var reopen := Callable()
var page := 0
var query := ""
var trading := false
var raw := {}
var cache := {}

func reset():
	reopen = Callable()
	detailed = false
	map_expanded = false
	page = 0
	query = ""
	trading = false

func load_art():
	if raw.is_empty():
		for file in ["panes","trim","character"]:
			raw.merge(FileAccess.open("res://data/"+file+".bin",FileAccess.READ).get_var())

func art(key):
	if key == null: return null
	if key is Texture2D: return key
	if key.begins_with("res://"): return ui.texture(key)
	key = key.to_lower()
	if not raw.has(key): return ui.texture("res://assets/emblem.png")
	if not cache.has(key):
		var img = Image.new()
		img.load_webp_from_buffer(raw[key])
		cache[key] = ImageTexture.create_from_image(img)
	return cache[key]

# Class files have different transparent margins. Align to their painted bounds.
func class_badge(key):
	var id = "badge:"+key
	if not cache.has(id):
		var source = art(key)
		var img = source.get_image()
		var bounds = img.get_used_rect()
		if not bounds.has_area(): return source
		var region = AtlasTexture.new()
		region.atlas = source
		region.region = Rect2(bounds)
		region.filter_clip = true
		cache[id] = region
	return cache[id]

func crop(key, columns, rows, index):
	var t = AtlasTexture.new()
	t.atlas = art(key)
	var dim = t.atlas.get_size() / Vector2(columns, rows)
	t.region = Rect2(Vector2(index % columns, floori(float(index)/columns))*dim,dim)
	t.filter_clip = true
	return t

func place(p,c,x,y,w,h):
	p.add_child(c)
	c.position = Vector2(x,y)
	c.size = Vector2(w,h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func pic(p,key,x,y,w,h):
	var c = TextureRect.new()
	c.texture = art(key)
	c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	c.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return place(p,c,x,y,w,h)

# Work in source pixels so the sockets, hit regions and artwork scale together.
func strip(p,key,center,width):
	var native = art(key).get_size()
	var factor = width/native.x
	var origin = center - native*factor*0.5
	var layer = place(p,Control.new(),origin.x,origin.y,native.x,native.y)
	layer.scale = Vector2.ONE*factor
	pic(layer,key,0,0,native.x,native.y).name = "StripArt"
	return layer

func square(p,key,cx,cy,side):
	var image = pic(p,key,cx-side*0.5,cy-side*0.5,side,side)
	image.set_meta("square_icon",true)
	return image

func plus_mark(cell):
	var center = cell.size/2
	var arm = roundf(cell.size.x*.15)
	for half in [Vector2(arm,1.7), Vector2(1.7,arm)]:
		var line = ColorRect.new()
		line.color = GOLD
		place(cell,line,center.x-half.x,center.y-half.y,half.x*2,half.y*2)

func socket(p,x,y,side,key="",inset=6):
	var cell = frame(p,x,y,side,side,"slot",9,Color("#211713"))
	cell.set_meta("icon_socket",true)
	if key is Texture2D or key!="":
		square(cell,key,side*0.5,side*0.5,side-2*inset).name = "SlotArt"
		cell.move_child(cell.get_node("SlotArt"),0)
	return cell

func label(p,title,x,y,w,h,sz,color=Color.WHITE,fancy=false):
	var c = Label.new()
	var font = ui.display_font if fancy else ui.reading_font
	while sz > 14 and font.get_string_size(str(title), HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x > w-4: sz -= 1
	c.add_theme_font_override("font",font)
	c.add_theme_font_size_override("font_size",sz)
	c.add_theme_color_override("font_color",color)
	if color != INK:
		c.add_theme_constant_override("outline_size", 7 if fancy else 4)
		c.add_theme_color_override("font_outline_color",Color("#160b09"))
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.clip_text = true
	c.text = str(title)
	return place(p,c,x,y,w,h)

func frame(p,x,y,w,h,key="slot",edge=9,tint=Color("#24140eef")):
	var c = Panel.new()
	var style = ui.box(tint,Color("#442b21"),10,1,0)
	style.shadow_size = 9
	style.shadow_color = Color("#090204aa")
	c.add_theme_stylebox_override("panel",style)
	place(p,c,x,y,w,h)
	var rim = NinePatchRect.new()
	rim.texture = art(key)
	rim.draw_center = false
	for side in range(4): rim.set_patch_margin(side,edge)
	place(c,rim,0,0,w,h)
	return c

func button(p,title,x,y,w,h,call,dice=false):
	var c = place(p,Button.new(),x,y,w,h)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.accessibility_name = title
	c.tooltip_text = title
	for mode in ["normal","hover","pressed","focus","disabled"]:
		var style = StyleBoxEmpty.new()
		c.add_theme_stylebox_override(mode,style)
	c.button_down.connect(func(): compress_art(c,true))
	c.button_up.connect(func(): compress_art(c,false))
	if dice: ui.dice_input.bind_button(c,call)
	elif call.is_valid(): c.pressed.connect(call)
	return c

func compress_art(b,down):
	if b.name.begins_with("Shortcut"): return
	var parent = b.get_parent()
	var targets = parent.get_children()
	if parent.has_meta("icon_socket"): targets = [parent]
	for target in targets:
		if not (target is TextureRect or target is Panel or target is Label): continue
		if target!=parent and not b.get_rect().has_point(target.get_rect().get_center()): continue
		if target.size.x>b.size.x*2 or target.size.y>b.size.y*2: continue
		if target.has_meta("press_tween"): target.get_meta("press_tween").kill()
		target.pivot_offset = target.size/2
		var tw = target.create_tween()
		target.set_meta("press_tween",tw)
		tw.tween_property(target,"scale",Vector2.ONE*(.9 if down else 1.0),.075 if down else .18).set_trans(Tween.TRANS_QUAD if down else Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func tab(p,title,x,y,w,h,call,on=false):
	frame(p,x,y,w,h,"slot",10,Color("#811648") if on else Color("#251321"))
	label(p,title,x,y,w,h,31,GOLD if on else Color("#f1dcca"))
	return button(p,title,x,y,w,h,call)

func details():
	detailed = true
	ui.refresh()

func build(host,bg):
	ui = host
	book = ui.book
	hero = book.hero()
	if (detailed and ui.tab!="Party") or hero.is_empty() or hero.get("kind","") != "Hero": return false
	match ui.tab:
		"Party":
			if ui.tabletop.page != "Sheet": return false
		"Pack":
			if ui.inventory_mode != "Backpack": return false
		"Atlas":
			if not ui.local_region(ui.zone_id) or not ui.contact.is_empty() or not ui.gallery.is_empty() or not book.zones.has(ui.zone_id): return false
		"Spells": pass
		_: return false
	load_art()
	crest = ("Rouge" if hero["class"] == "Rogue" else hero["class"])+" Icon"
	wide = ui.size.x > ui.size.y * 1.15
	var dim = Vector2(1440,820 if ui.tab=="Party" else 740) if wide else Vector2(720,1260)
	panel = place(bg,Control.new(),0,0,dim.x,dim.y)
	panel.name = "AdventurePanes"
	panel.scale = Vector2.ONE * minf(ui.size.x/dim.x,ui.size.y/dim.y)
	panel.position = (ui.size - dim*panel.scale)*0.5
	left = place(panel,Control.new(),0,0,720,540)
	right = place(panel,Control.new(),720 if wide else 0,0 if wide else 540,720,540)
	match ui.tab:
		"Party": character()
		"Pack": inventory()
		"Spells": spells()
		"Atlas": zone()
	dock()
	if reopen.is_valid() and ui.tab=="Party":
		var show_again = reopen
		reopen = Callable()
		show_again.call()
	if book.notice != "" and not (ui.tab=="Party" and ui.dice_tray.visible):
		var note_y = dim.y-246
		if ui.tab=="Party":
			note_y = (419 if wide else 866) if dual_wielding() else (369 if wide else dim.y-448)
		var note = frame(panel,(dim.x-650)/2,note_y,650,67)
		label(note,book.notice,12,4,626,56,23,GOLD)
		note.tooltip_text = book.notice
		note.mouse_filter = Control.MOUSE_FILTER_STOP
		note.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed: note.hide())
		var fade = note.create_tween()
		fade.tween_interval(3)
		fade.tween_property(note,"modulate:a",0.0,0.35)
		fade.tween_callback(note.hide)
	return true

# Native artwork has uneven transparent margins. Align its circular socket
# with the panel axis, and center both the painted crest and its hit area there.
const DOCK_CENTER := Vector2(334,115)
const CREST_SIZE := 135.0 * 1.05
# Source pixel centers of the gold rings, excluding protruding ornaments.
const RING_CENTERS := {
	"Warrior": Vector2(90,88), "Paladin": Vector2(90,83),
	"Death Knight": Vector2(89,81), "Hunter": Vector2(90,85),
	"Rogue": Vector2(90,80), "Priest": Vector2(88,87),
	"Primalist": Vector2(89,79), "Mage": Vector2(93,82),
	"Druid": Vector2(93,94), "Psion": Vector2(90,81), "Bard": Vector2(330,296)
}

func ring_offset(job, texture):
	if not RING_CENTERS.has(job) or not texture is AtlasTexture: return Vector2.ZERO
	var rect = texture.region
	return (rect.get_center()-RING_CENTERS[job]) * CREST_SIZE/maxf(rect.size.x,rect.size.y)

func dock():
	var bar = strip(panel,"Main UI Bar",Vector2(panel.size.x/2,panel.size.y-97),714.0)
	bar.position.x = panel.size.x/2 - DOCK_CENTER.x*bar.scale.x
	var destinations = ["Menu","Journal","Party","Pack","Spells"]
	for i in range(5):
		var key = ["Menu Icon","World Map Icon",crest,"Inventory Icon","Spellbook Icon"][i]
		var x = [96,216,DOCK_CENTER.x,453,574][i]
		var current = destinations[i] == ui.tab or (i==1 and ui.tab=="Atlas")
		var icon = square(bar,class_badge(key) if i==2 else key,x,DOCK_CENTER.y,CREST_SIZE if i==2 else 76)
		icon.name = "DockArt"+destinations[i]
		if current: icon.modulate = Color(1.35,1.26,1.10)
		else: icon.modulate = Color(.85,.85,.85)
		var b = button(bar,["Menu","Map & log","Character","Inventory","Spellbook"][i],x-58,56,116,118,ui.go.bind(destinations[i]))
		if i==2:
			var offset = ring_offset(hero["class"],icon.texture)
			icon.position += offset
			b.size = Vector2.ONE * ceilf(CREST_SIZE) + 2*offset.abs()
			b.position = DOCK_CENTER - b.size/2
		b.name = "Dock"+destinations[i]

func header():
	if ui.tab=="Spells":
		pic(left,"rail",101,52,518,55)
		for x in [15,573]:
			var wing = pic(left,"cap",x,0,132,201)
			wing.flip_h = x>100
			mask(wing,"if ((UV.y>.52 && (UV.x<.18 || UV.x>.53)) || (UV.y>.36 && UV.x<.16) || (UV.y<.15 && UV.x<.59-UV.y*2.7) || (UV.y<.16 && UV.x>.68+UV.y*2.0) || (UV.y<.29 && UV.x<.11) || (UV.y>.942+abs(UV.x-.34)*.32)) discard;")
			if hero.faction=="Horde": pic(left,"Horde Hex Icon",x+(4 if x>100 else 40),0,90,103)
	label(left,hero.name,140,-8,440,65,55,book.class_color(hero),true)
	button(left,"Character details",142,0,435,77,ui.go.bind("Party"))

func mask(node,code):
	var shader = Shader.new()
	shader.code = "shader_type canvas_item; void fragment(){"+code+"}"
	node.material = ShaderMaterial.new()
	node.material.shader = shader

func portrait(p,x,y,w,h,editing=false):
	var guise = {} if editing else Racials.appearance(hero)
	var refs = guise.get("references",hero.get("references",[]))
	var active_page = clampi(int(hero.get("portrait_page",0)),0,maxi(0,refs.size()-1))
	var tex = ui.texture(ui.portrait_path(guise.get("portrait",hero.portrait),guise.get("gender",hero.gender))) if refs.is_empty() else ui.reference_picker.preview(str(refs[active_page]))
	var photo = pic(p,tex,x+w*.5-(h+25)*.265,y,(h+25)*.53,(h+25)*.872)
	photo.stretch_mode = TextureRect.STRETCH_SCALE
	var shader = Shader.new()
	shader.code = """shader_type canvas_item;
	uniform vec2 zoom;
	uniform vec2 focus_point;
	void fragment(){
		if(UV.y<0.38 && length((UV-vec2(0.5,0.38))*vec2(2.,2.63))>1.) discard;
		COLOR = texture(TEXTURE, UV*zoom + (vec2(1.)-zoom)*focus_point);
	}"""
	photo.material = ShaderMaterial.new()
	photo.material.shader = shader
	if tex:
		var ratio = photo.size.aspect()/tex.get_size().aspect()
		photo.material.set_shader_parameter("zoom",Vector2(minf(ratio,1),minf(1.0/ratio,1)))
	else: photo.material.set_shader_parameter("zoom",Vector2.ONE)
	pic(p,"Character Pane Arch Frame",x-24,y-14,w+48,h+25)
	var saved = hero.get("portrait_focus",{}).get(str(active_page),[.5,.5])
	photo.material.set_shader_parameter("focus_point",Vector2(saved[0],saved[1]))
	if not editing:
		var scale = hero.get("portrait_magnification",{}).get(str(active_page),1.0)
		photo.material.set_shader_parameter("zoom",photo.material.get_shader_parameter("zoom")/scale)
	if editing: return photo
	var portrait_button = button(p,"Change character portrait · Hold for profile",x,y,w,h,Callable())
	portrait_button.name = "ChangeCharacterPortrait"
	bind_gesture(portrait_button,portrait_editor,profile)


func character():
	var t = ui.tabletop
	portrait(left,68,37,136,207)
	pic(left,hero.faction+" Hex Icon",18,6,100,110)
	bind_gesture(button(left,"Renown",18,6,100,110,Callable()),renown,renown)
	var undo = pic(left,ui.illustration_texture("res://data/undo.bin"),9,118,54,71)
	undo.name = "UndoFrame"
	var back = button(left,"Undo",1,116,65,74,undo_last)
	back.name = "UndoAction"
	var update_undo = func():
		if not is_instance_valid(back) or not back.is_inside_tree(): return
		var steps = book.actions_for(hero)
		back.disabled = steps.is_empty()
		back.tooltip_text = "Nothing to undo" if steps.is_empty() else "Undo "+steps.back().title
		undo.modulate = Color(.65,.65,.65,.8) if back.disabled else Color.WHITE
	update_undo.call()
	book.history_changed.connect(update_undo)
	back.tree_exiting.connect(func(): book.history_changed.disconnect(update_undo))
	var points = Equipment.total_points(hero)
	var badge = AtlasTexture.new()
	badge.atlas = art("Stat Total UI")
	var center = 39 if points<=5 else 101 if points<=10 else 164 if points<=15 else 227 if points<20 else 289
	badge.region = Rect2(center-31,28,62,69)
	var backing = Polygon2D.new()
	backing.color = Color("#211319")
	backing.polygon = PackedVector2Array([Vector2(74,197),Vector2(107,216),Vector2(107,254),Vector2(74,273),Vector2(41,254),Vector2(41,216)])
	left.add_child(backing)
	pic(left,badge,33,190,82,91)
	label(left,points,46,207,56,56,34)
	label(left,hero.name,217,4,374,81,60,book.class_color(hero),true)
	pic(left,crop(hero.faction+" Dice UI",3,2,0),598,2,104,104)
	bind_gesture(button(left,"Roll d20 · Hold for custom dice",596,0,110,106,Callable()),ui.run_dice_action.bind(roll_die),custom_dice)
	var data = Kit.state(hero)
	for i in range(2):
		var y = 99 + i*66
		var key = Kit.resource(hero) if i==0 else "Health"
		var value = int(data.pool) if i==0 else int(hero.hp)
		var limit = Kit.resource_max(hero) if i==0 else book.max_health(hero)
		var ink = Color("#53ccff") if i==0 else Color("#88ec3b")
		frame(left,244,y,347,44,"slot",7,Color("#110d10"))
		meter(y,ink,value,limit,key)
		pic(left,key+" Icon" if raw.has(key.to_lower()+" icon") else crest,203,y-14,74,74)
		label(left,"%d / %d"%[value,limit] if limit>0 else "-",592,y-3,124,56,37,ink,true)
		var edit = vitals.bind(i==1)
		var hit = button(left,"Adjust "+key,197,y-11,514,65,Callable())
		hit.name = "HealthControl" if i==1 else "ResourceControl"
		bind_gesture(hit,edit,edit)
	label(left,hero.race,208,218,157,50,34,Color("#66caff"),true)
	label(left,(str(data.spec)+" "+hero["class"]).strip_edges(),369,218,220,50,33,book.class_color(hero),true)
	pic(left,"Rest Icon",604,219,86,60)
	button(left,"Rest",598,218,102,65,ui.run_dice_action.bind(t.rest.bind(hero),0)).disabled = not book.encounter.is_empty() or hero.healing_die<2 or hero.door.failures>=3
	var diamonds = place(left,Control.new(),0,0,720,440)
	if wide:
		# Reserve the central gap for the rising result window.
		diamonds.scale = Vector2.ONE * .74
		diamonds.position.y = 76
	for i in range(4):
		var stat = ["Intellect","Strength","Agility","Spirit"][i]
		var x = 40+i*161
		pic(diamonds,stat+" Stat Icon",x,285,132,132)
		label(diamonds,book.effective_stat(hero,stat),x+93,361,59,69,53,[Color("#59acff"),Color("#f05d47"),Color("#9bd535"),GOLD][i],true)
		bind_gesture(button(diamonds,stat,x,280,155,151,Callable()),ui.run_dice_action.bind(t.stat_roll.bind(hero,stat)),skills.bind(stat))
	dodge_track()
	combat_rows()
	render_hotbar()

func roll_die():
	var r = await book.rules.check(0,0)
	ui.tabletop.report("d20 · "+str(r.total),r)

func guard():
	var r = await ui.tabletop.roll_armor(hero)
	Kit.consume_defense(hero,true)
	hero.get("temporary",{}).erase("decoy")
	show_total("Armor",r.total)
	ui.tabletop.report("Armor · "+r.text,r)

func search(p,hint,x,y,w,update):
	frame(p,x,y,w,57,"slot",9)
	var field = ui.field(p,hint,query)
	field.add_theme_font_size_override("font_size",24)
	for mode in ["normal","focus"]: field.add_theme_stylebox_override(mode,StyleBoxEmpty.new())
	field.position = Vector2(x+9,y+5)
	field.size = Vector2(w-18,47)
	field.text_changed.connect(func(value):
		query = value
		page = 0
		update.call())
	return field

func inventory():
	header()
	book.place_bag_stacks(hero)
	frame(left,64,96,592,428,"slot",11,Color("#170f22ef"))
	pic(left,crest,180,109,360,357).modulate = Color(1,1,1,.48)
	portrait(left,276,176,168,210)
	var positions = [[313,75],[133,168],[491,168],[133,285],[491,285],[162,403],[313,403],[464,403]]
	var slots = Equipment.FLEX_SLOTS+Equipment.WEAPON_SLOTS
	for i in range(slots.size()):
		var slot = slots[i]
		var item = book.items.get(hero.equip.get(slot,""),{})
		var x = positions[i][0]
		var y = positions[i][1]
		var cell = socket(left,x+2,y,94,ui.icon_path(item.get("icon","")) if item else "",7)
		cell.name = "EquippedIcon"+slot
		if item.is_empty(): label(left,["I","II","III","IV","V","Main","Off","Ranged"][i],x+6,y,86,92,45 if i<5 else 23,Color("#e5d8c8"))
		var target = button(left,item.get("name",slot),x,y,98,93,open_slot.bind(slot))
		target.name = "Equipment"+slot
		ui.bag_input.register_equipment(target,slot)
	frame(right,43,0,634,460,"slot",11)
	var bag = ui.backpack_index
	var equipped = {} if bag==0 else book.items.get(hero.equip.get(Equipment.BAG_SLOTS[bag-1],""),{})
	var title_text = "Backpack" if bag==0 else equipped.get("name","Empty bag slot %d"%bag)
	label(right,"Trade an item" if trading else title_text,133,0,441,55,33).name = "BagName"
	for i in range(5):
		var y = 64+i*73
		var worn = {} if i==0 else book.items.get(hero.equip.get(Equipment.BAG_SLOTS[i-1],""),{})
		var img = socket(right,76,y,70,"res://assets/backpack.png" if i==0 else ui.icon_path(worn.get("icon","inv_misc_bag_07")))
		if i>0: img.name = "EquippedIcon"+Equipment.BAG_SLOTS[i-1]
		if i!=bag: img.modulate = Color("#927f71")
		var b = button(right,worn.get("name","Backpack" if i==0 else "Bag "+str(i)),68,y,83,70,ui.select_bag_container.bind(i))
		b.name = "BagTab"+str(i)
		ui.bag_input.register_container(b,i)
	pic(right,"cog",596,58,53,50)
	button(right,"Gear, library & collections",581,50,80,65,details)
	var view = place(right,ScrollContainer.new(),182,115,467,292)
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var grid = place(view,Control.new(),0,0,440,292)
	var cells = []
	var capacity = book.container_size(hero,bag)
	grid.custom_minimum_size = Vector2(440,73*ceilf(capacity/4.0))
	for i in range(capacity):
		var addr = book.container_address(bag,i)
		var index = book.stack_at(hero,addr)
		var stack = {} if index<0 else hero.bag[index]
		var item = book.items.get(stack.get("id",""),{})
		var cell = socket(grid,44+i%4*94,1+i/4*73,70,ui.icon_path(item.icon) if index>=0 else "")
		var title = item.get("name","Empty")
		if index>=0 and stack.qty>1:
			var count = label(cell,stack.qty,4,35,60,29,22)
			count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var b = button(cell,title,-11,0,92,70,bag_tap.bind(index,addr))
		b.name = "BagCell"+str(addr)
		ui.bag_input.register_slot(b,index,addr)
		cells.append([cell,title])
	if capacity==0: tab(grid,"Equip a bag",40,91,350,70,details)
	var update = func():
		for pair in cells: pair[0].modulate.a = 1 if query=="" or pair[1].findn(query)>=0 else .24
	search(right,"Search items",183,55,393,update)
	update.call()
	for i in range(3):
		var x = 185+147*i
		label(right,[int(hero.coin/10000),int(hero.coin/100)%100,int(hero.coin)%100][i],x,401,108,48,27)
		pic(right,"res://assets/ui/coin-"+["gold","silver","copper"][i]+".png",x+105,412,26,26)
	tab(right,"Character",47,469,202,59,ui.go.bind("Party"))
	tab(right,"Companion",256,469,208,59,companion)
	tab(right,"Trading",470,469,201,59,toggle_trade,trading)

func open_slot(slot):
	detailed = true
	ui.select_equip(slot)

func bag_tap(index,addr):
	if ui.moving_stack>=0: ui.tap_bag_slot(index,addr)
	elif index>=0:
		if trading: ui.trade_bag_item(index)
		else: ui.open_bag_actions(index,ui.get_global_mouse_position())

func toggle_trade():
	if ui.bag_trade_targets(hero).is_empty():
		book.notice = "Add another party member to trade."
		ui.refresh()
		return
	trading = not trading
	ui.refresh()

func companion():
	if Kit.pet_active(hero) or book.party.any(func(m): return m.get("owner","")==hero.identity):
		ui.go("Spells")
		detailed = true
		return
	ui.go("Party")
	ui.tabletop.page = "Roster"



func spells():
	header()
	var groups = book.spellbook_groups(hero)
	for entry in Racials.entries(book,hero.race):
		groups.Shared.append({"id":entry[0],"name":entry[1],"description":entry[5],"racial":entry})
	if not groups.has(ui.spell_lane): ui.spell_lane = "Shared"
	tab(left,"Spellbook",116,99,240,79,ui.go.bind("Spells"),true)
	tab(left,"Talents",363,99,235,79,talent_preview)
	var lanes = ["Shared"]
	for key in groups:
		if key!="Shared": lanes.append(key)
	var spec_art = crest.replace(" Icon"," Spec Icons")
	for i in range(lanes.size()):
		var x = 48+157*i if wide else 561
		var y = 245 if wide else 246+i*187
		var lane = lanes[i]
		var selected = ui.spell_lane==lane
		frame(left,x,y,138,173,"slot",10,Color("#a96616") if selected else Color("#2b0d34"))
		square(left,crop(spec_art,3,1,book.SCHOOL_ART[hero["class"]].find(lane)) if i>0 and raw.has(spec_art.to_lower()) else class_badge(crest),x+69,y+66,104)
		label(left,"General" if i==0 else lane,x+5,y+117,128,44,24,GOLD if selected else Color.WHITE)
		button(left,lane,x,y,138,173,choose_lane.bind(lane))
	var p = right if wide else left
	var w = 680 if wide else 529
	var y = 73 if wide else 275
	var height = 464 if wide else 772
	var body = frame(p,21,y,w,height,"paper",21,Color("#ebaf62"))
	var paper = pic(body,ui.parchment,20,20,w-40,height-40)
	paper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	paper.modulate = Color("#ffc885")
	var pet_height = 0
	if Kit.pet_active(hero):
		var pet = Kit.state(hero).elemental
		var defense = "Armor d%d"%Kit.pet_armor_die(pet) if pet.id=="earth_elemental" else "Dodge ±%d"%pet.stat
		label(body,pet.name,30,101,146,43,24,INK).name = "ElementalCompanion"
		label(body,"%d/%d HP · %d ft · %s · %d rounds"%[pet.hp,pet.max_hp,pet.move,defense,pet.rounds],178,101,w-210,43,23,INK)
		button(body,pet.name,30,101,w-60,43,details)
		pet_height = 45
	var grid = place(body,Control.new(),34,111+pet_height,w-68,height-210-pet_height)
	var heading = "General" if ui.spell_lane=="Shared" else ui.spell_lane
	var title = label(body,heading,33,29,w-226,56,36,INK,true)
	var listing = func():
		var searching = not query.strip_edges().is_empty()
		title.text = "Search" if searching else heading
		var candidates = []
		for lane in groups:
			if searching or lane==ui.spell_lane: candidates.append_array(groups[lane])
		fill_book(grid,candidates)
	search(p,"Search abilities, keywords",29,y-65,w-83,listing)
	pic(p,"cog",w-43,y-63,60,53)
	button(p,"Preparation & class abilities",w-47,y-64,66,59,details)
	var resource = Kit.resource(hero)+" "+str(Kit.state(hero).pool)+" / "+str(Kit.resource_max(hero)) if Kit.resource_max(hero)>0 else "Details"
	if hero.get("preparing",false): resource = "Finish prep"
	elif hero.get("rested",false): resource = "Prepare"
	label(body,resource,w-218,31,185,52,22,INK).name = "ClassResource"
	button(body,resource,w-192,23,162,65,finish_prep if hero.get("preparing",false) else start_prep if hero.get("rested",false) else details)
	pic(body,"trim",38,83,w-76,20)
	pic(body,"trim",38,height-100,w-76,20).flip_v = true
	listing.call()

func finish_prep():
	hero.preparing = false
	book.save()
	ui.refresh()

func choose_lane(lane):
	page = 0
	query = ""
	ui.show_lane(lane)

func fill_book(grid,spells_in_lane):
	ui.clear_group(grid)
	var term = query.strip_edges()
	var pool = spells_in_lane.filter(func(sp): return term=="" or (sp.name+" "+sp.description).findn(term)>=0)
	if term!="": pool.sort_custom(func(a,b): return a.name.findn(term)>=0 and b.name.findn(term)<0)
	var span = (6 if Kit.pet_active(hero) else 9) if wide else 12
	var pages = maxi(1,ceili(float(pool.size())/span))
	page = clampi(page,0,pages-1)
	var w = grid.size.x/3
	var h = grid.size.y/(span/3)
	for i in range(mini(span,pool.size()-page*span)):
		var spell = pool[i+page*span]
		var x = (i%3)*w
		var y = (i/3)*h
		var racial = spell.has("racial")
		var known = racial or book.ability_known(hero,spell.id)
		var ready = racial or book.ability_ready(hero,spell.id)
		var path = ui.icon_path(spell.racial[2]) if racial else ui.spell_art(hero,spell)
		var icon = socket(grid,x if wide else x+w/2-35,y+(h-66)/2 if wide else y+1,66 if wide else 70,path)
		if not known: icon.modulate = Color("#85818b")
		if ready: icon.modulate = Color(1.32,1.22,1.1)
		var cooling = Racials.state(hero).used.has(spell.id) if racial else Kit.cooling(hero,spell.id)
		if cooling: shade(icon.get_node("SlotArt"))
		var area = Rect2(x+73,y,w-77,h) if wide else Rect2(x+3,y+70,w-6,h-70)
		spell_caption(grid,spell.name,area)
		bind_gesture(button(grid,spell.name,x,y,w,h,Callable()),spell_info.bind(spell),assign.bind(("race:" if racial else "spell:")+str(spell.id)))
	if pool.is_empty(): label(grid,"No matching abilities",0,0,grid.size.x,100,26,INK)
	var y = grid.size.y+32
	tab(grid,"Character",0,y,205,53,ui.go.bind("Party"))
	label(grid,"%d / %d"%[page+1,pages],203,y,grid.size.x-353,56,24,INK)
	for i in range(2):
		var b = tab(grid,"‹" if i==0 else "›",grid.size.x-142+i*72,y,64,55,change_page.bind(-1 if i==0 else 1,grid,spells_in_lane))
		b.disabled = page==0 if i==0 else page==pages-1

# Keep long names clear of the icon in this cell and the next row.
func spell_caption(grid,title,area):
	var words = title.split(" ")
	var lines = [title]
	var font = ui.reading_font
	var best = font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
	if best > area.size.x-4:
		for i in range(1,words.size()):
			var a = " ".join(words.slice(0,i))
			var b = " ".join(words.slice(i))
			var width = maxf(font.get_string_size(a,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x,font.get_string_size(b,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x)
			if width < best:
				lines = [a,b]
				best = width
	var point = 21
	var height = area.size.y/lines.size()
	while point>12 and (font.get_height(point)>height-2 or best*point/21.0>area.size.x-4):
		point -= 1
	for i in range(lines.size()):
		var caption = label(grid,lines[i],area.position.x,area.position.y+i*height,area.size.x,height,point,INK)
		if wide: caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

func change_page(delta,grid,spells_in_lane):
	page += delta
	fill_book(grid,spells_in_lane)

func spell_info(spell):
	var popup = PopupPanel.new()
	ui.add_child(popup)
	var wrap = ScrollContainer.new()
	wrap.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	popup.add_child(wrap)
	var body = ui.wood(wrap,14)
	body.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if spell.has("racial"):
		var entry = spell.racial
		ui.racial_ability_card(body,entry,ui.CREAM,Racials.state(hero).used.has(spell.id))
		var issue = Racials.problem(book,hero,entry)
		ui.action(body,"Use ability" if issue=="" else issue,func():
			popup.hide()
			use_racial(entry),true).disabled = issue!=""
		ui.pin_button(body,hero,"race:"+spell.id)
		body.get_child(-1).pressed.connect(popup.hide)
	else:
		class_spell_info(body,popup,spell)
	ui.action(body,"Close",popup.hide)
	popup.popup_hide.connect(popup.queue_free)
	popup.popup_centered(Vector2i(minf(460,ui.size.x-28),minf(380,ui.size.y-30)))

func class_spell_info(body,popup,spell):
	var lane = book.ability_group(hero,spell.id)
	if lane=="Shared" or book.is_origin_basic(hero,spell.id): lane = book.basic_lane(hero,spell)+" · Basic"
	ui.heading(body,spell.name,lane)
	ui.text(body,ui.Rules.formula(spell.description,book.effective_stat(hero,hero.primary)),17,ui.CREAM)
	var reason = book.ability_lock(hero,spell.id)
	if reason!="": ui.text(body,reason,16,GOLD)
	if not book.ability_known(hero,spell.id): ui.text(body,ui.training_label(hero,spell.id),16,GOLD)
	elif reason!="": return
	elif hero.get("preparing",false):
		var ready = book.ability_ready(hero,spell.id)
		ui.action(body,"Remove" if ready else "Prepare",func():
			popup.hide()
			ui.toggle_spell(hero,spell.id),true).disabled = not ready and hero.prepared.size()>=book.class_capacity(hero)
	elif book.ability_ready(hero,spell.id) and spell.school!="Passive":
		var use_button = ui.dice_action(body,"Rest to recharge" if Kit.cooling(hero,spell.id) else "Use ability",func():
			popup.hide()
			await ui.use_prepared(hero,spell),true)
		use_button.disabled = Kit.cooling(hero,spell.id)
		ui.pin_button(body,hero,"spell:"+spell.id)
		body.get_child(-1).pressed.connect(popup.hide)
	else: ui.text(body,"Passive" if spell.school=="Passive" else "Rest to prepare this ability.",17,GOLD)

func zone():
	header()
	tab(left,"Quest Log",42,81,202,66,ui.go.bind("Log"),true)
	tab(left,"World Map",247,81,218,66,ui.go.bind("World"))
	var toggle = tab(left,"Show NPCs" if map_expanded else "Hide NPCs",468,81,210,66,func():
		map_expanded = not map_expanded
		ui.refresh())
	toggle.name = "ToggleNpcList"
	var id = ui.zone_id
	var npcs = book.zone_data(id).get("npcs",[])
	var width = (1360 if wide else 660) if map_expanded else 620
	var height = 805 if map_expanded and not wide else 382
	var map = frame(left,(panel.size.x-width)/2 if map_expanded else 50,151,width,height,"slot",11)
	var view = place(map,Control.new(),15,15,width-30,height-30)
	view.set_meta("pane_map",true)
	var key = ui.local_map_name(id)
	if key!="": ui.show_map(view,key,npcs)
	else:
		var continent = int(book.zones[id].continent)
		var destinations: Array[Dictionary] = []
		ui.show_map(view,ui.regional_map(continent),[],destinations,Callable(),ui.region_focus(continent,id))
	tab(map,ui.zone_name(id),width/2-177,12,354,51,details)
	if ui.WorldAtlas.STARTERS.has(id):
		var parent_id = ui.WorldAtlas.region(id)
		var back = tab(map,"‹ Map",12,12,112,51,ui.open_zone.bind(parent_id,"Journal"))
		back.name = "ParentMap"
		back.tooltip_text = ui.zone_name(parent_id)
	if view.get_child_count():
		var chart = view.get_child(0)
		if map_expanded:
			# Fill the extra space without replacing the saved zoom until the user moves.
			var fitted = chart.map_rect().size / chart.zoom
			if fitted.x>0 and fitted.y>0:
				chart.zoom = maxf(chart.zoom,minf(3.0,maxf(view.size.x/fitted.x,view.size.y/fitted.y)))
				chart._constrain()
		tab(map,"+",width-79,14,61,58,func(): chart.change_zoom(1.3,chart.size*.5))
		tab(map,"−",width-79,74,61,58,func(): chart.change_zoom(1.0/1.3,chart.size*.5))
		tab(map,"Fit",width-79,134,61,58,chart.fit_map)
		var percent = label(map,"%d%%" % roundi(chart.zoom*100),18,67 if ui.WorldAtlas.STARTERS.has(id) else 14,100,45,23,GOLD)
		chart.view_changed.connect(func(factor,center): percent.text = "%d%%" % roundi(factor*100))
	if map_expanded:
		right.position = Vector2(720,43) if wide else Vector2(0,956)
	frame(right,40,10,640,98 if map_expanded else 519,"slot",11)
	mask(pic(right,"scroll",49,-4,97,97),"if(distance(UV,vec2(.5))>.49) discard;")
	button(right,"Zone details & active quests",49,-4,97,97,details)
	var view_list = place(right,ScrollContainer.new(),64,98,593,413)
	view_list.name = "NpcList"
	view_list.visible = not map_expanded
	view_list.mouse_filter = Control.MOUSE_FILTER_STOP
	view_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var rows = ui.column(view_list,3)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var badge = pic(right,"filter",589,29,64,54)
	var update = func():
		badge.modulate = Color(1.35,1.28,.55) if not ui.hidden_roles.is_empty() else Color.WHITE
		if key!="" and view.get_child_count(): ui.map_people(view.get_child(0),npcs,query)
		if not map_expanded: fill_zone(rows,npcs)
	search(right,"Search NPCs in "+ui.zone_name(id),151,29,424,update)
	button(right,"Map filters",582,23,76,68,ui.map_filters.bind(update)).name = "MapFilterButton"
	update.call()

func fill_zone(rows,npcs):
	ui.clear_group(rows)
	var contacts = []
	if book.table_mode and query.strip_edges()!="" and not ui.hidden_roles.has("Other vendors"):
		npcs = npcs + book.visiting_merchants()
	for npc in npcs:
		if ui.matching_roles(npc,query).is_empty(): continue
		var school = book.trainer_school(hero,npc,ui.zone_id)
		var status = ui.contact_quest_marker(npc) if not ui.hidden_roles.has("Quests") else ""
		contacts.append([npc,status,school])
	contacts.sort_custom(func(a,b): return ["?","silver","!",""].find(a[1])<["?","silver","!",""].find(b[1]))
	for pair in contacts:
		var npc = pair[0]
		var status = pair[1]
		var school = pair[2]
		var row = Control.new()
		rows.add_child(row)
		row.custom_minimum_size = Vector2(550,79)
		frame(row,0,0,559,79,"slot",6,Color("#381440") if status=="?" else Color("#301b14"))
		label(row,"?" if status=="silver" else status,8,5,58,69,41,Color.SILVER if status=="silver" else GOLD)
		var role = npc.role if npc.role!="" else ("Quest giver" if status!="" else "Contact")
		var groups = ui.matching_roles(npc,query)
		var group = groups[1] if groups.size()>1 and groups[0]=="Quests" else groups[0]
		var portrait = ui.npc_face(npc.name) if ui.NPC_ART.has(npc.name) else ui.MapRoles.icon(ui,npc,group)
		if school:
			role = school+" "+hero["class"]+" Trainer"
			portrait = ui.services.school_icon(ui,hero,school)
		if npc.has("vendor_type"): role = npc.vendor_type
		socket(row,67,5,69,portrait)
		label(row,npc.name,153,5,355,38,27).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label(row,role,153,40,355,32,21,GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label(row,"›",510,5,39,66,42,GOLD)
		button(row,npc.name,0,0,559,79,ui.open_contact.bind(npc)).mouse_filter = Control.MOUSE_FILTER_PASS
	if contacts.is_empty(): ui.text(rows,"No matching contacts. Try another name or clear the filter.",24,GOLD)
	ui.allow_content_drag(rows)


const SIDES = [20,12,10,8,6,4]
const MODES = ["Normal","ADV","DADV","2x ADV","2x DADV","3x ADV","3x DADV"]
var readings = {}
var totals = {}
var modal
var track_owner = ""


func meter(y,ink,value,limit,key):
	var cells = []
	for j in range(10):
		var cell = frame(left,251+j*33,y+5,33,34,"slot",3,Color("#191618"))
		var bar = GradientTexture2D.new()
		bar.gradient = Gradient.new()
		bar.gradient.colors = PackedColorArray([ink.darkened(.65),ink,ink.darkened(.3)])
		bar.fill_to = Vector2.DOWN
		var fill = pic(cell,bar,3,4,27,26)
		fill.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		cells.append(fill)
	var id = str(hero.identity)+key
	var target = clampf(value*10.0/maxi(1,limit),0,10)
	var update = func(amount):
		readings[id] = amount
		for j in range(10):
			cells[j].size.x = 27*clampf(amount-j,0,1)
			cells[j].visible = amount>j
	update.call(readings.get(id,target))
	if readings[id]!=target:
		left.create_tween().set_trans(Tween.TRANS_SINE).tween_method(update,readings[id],target,.46)

func bind_gesture(b,tap,hold,swipe=Callable()):
	b.set_meta("own_pointer_drag",true)
	var clock = Timer.new()
	clock.one_shot = true
	b.add_child(clock)
	var state = {"used":false,"start":Vector2.ZERO}
	b.button_down.connect(func():
		state.used = false
		clock.start(.5))
	clock.timeout.connect(func():
		state.used = true
		hold.call())
	b.button_up.connect(clock.stop)
	b.pressed.connect(func():
		if not state.used: tap.call())
	b.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed: state.start = e.position
		if e is InputEventMouseMotion and (e.button_mask&1) and not state.used:
			var delta = e.position-state.start
			if delta.length()>14: clock.stop()
			if swipe.is_valid() and absf(delta.y)>28:
				state.used = true
				swipe.call(1 if delta.y<0 else -1))

func dismiss():
	if is_instance_valid(modal):
		modal.hide()
		modal.queue_free()
	modal = null

func overlay(height,title=""):
	dismiss()
	modal = place(ui.surface,ColorRect.new(),0,0,ui.size.x,ui.size.y)
	modal.mouse_filter = Control.MOUSE_FILTER_STOP
	var shader = Shader.new()
	shader.code = """shader_type canvas_item;
	uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;
	void fragment(){COLOR=vec4(textureLod(scene,SCREEN_UV,3.0).rgb*0.38,1.0);}"""
	modal.material = ShaderMaterial.new()
	modal.material.shader = shader
	modal.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed: dismiss())
	var scale = minf(ui.size.x/728,ui.size.y/(height+12))
	var p = place(modal,Control.new(),(ui.size.x-720*scale)/2,(ui.size.y-height*scale)/2,720,height)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.scale = Vector2.ONE*scale
	if title!="":
		frame(p,6,6,708,height-12,"slot",19,Color("#190e18fc"))
		label(p,title,73,16,574,70,43,book.class_color(hero) if title==hero.name else GOLD,true)
		tab(p,"X",627,22,66,58,dismiss,true)
	return p

func dodge_track():
	var t = ui.tabletop
	if track_owner!=hero.identity:
		track_owner = hero.identity
		t.incoming = int(hero.get("dodge_center",10))
	var area = place(right if wide else left,Control.new(),0,-419 if wide else 0,720,540)
	label(area,str(Kit.movement(hero))+" ft",5,444,118,72,38,Color.CYAN,true)
	pic(area,"Dodge Icon",121,432,96,96)
	bind_gesture(button(area,"Dodge",123,436,90,91,Callable()),ui.run_dice_action.bind(t.preview_dodge.bind(hero)),explain.bind("Dodge"))
	var track = strip(area,"Dodge Window UI 1",Vector2(455,476),505)
	var dots = place(track,Control.new(),0,0,660,218)
	dots.draw.connect(func():
		var band = Racials.dodge_window(hero,book.effective_stat(hero,"Agility"),t.incoming)
		for i in range(20):
			var x = 44+i*30.85
			var hot = i+1>=band.x and i+1<=band.y
			if hot: dots.draw_circle(Vector2(x,104),6,Color.CYAN,true,-1,true)
			dots.draw_string(ui.reading_font,Vector2(x-24,168),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,48,22,Color.CYAN if hot else GOLD))
	var hit = button(track,"Drag to incoming damage",6,60,648,124,Callable())
	hit.set_meta("own_pointer_drag",true)
	hit.gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.button_index==1) or (e is InputEventMouseMotion and e.button_mask&1) or e is InputEventScreenDrag or e is InputEventScreenTouch:
			t.incoming = clampi(1+roundi((e.position.x-44)/30.85),1,20)
			hero.dodge_center = t.incoming
			dots.queue_redraw()
			if (e is InputEventMouseButton or e is InputEventScreenTouch) and not e.pressed: book.save())

func weapon():
	for slot in ["main","ranged","off"]:
		var item = book.items.get(hero.equip.get(slot,""),{})
		if item.get("damage",0)>0: return item
	return {"name":"Unarmed","damage":4}

func quality(q):
	return "Rare" if q>=3 else "Uncommon" if q==2 else "Common"

func show_total(kind,value):
	totals[kind] = [hero.identity,Time.get_ticks_msec()+4500,value]
	if is_instance_valid(ui.dice_tray.caption) and ui.dice_tray.visible:
		ui.dice_tray.caption.text = kind+"\n"+str(value)

func dual_wielding():
	if hero["class"] not in ["Warrior","Death Knight","Hunter","Rogue","Bard","Primalist"]: return false
	for slot in ["main","off"]:
		var gear = book.items.get(hero.equip.get(slot,""),{})
		if not Equipment.is_weapon(gear) or gear.get("damage",0)<=0: return false
		if slot not in Equipment.slots_for(gear,Kit.titan_grip(hero)): return false
	return true

func attack_art(item,y,secondary):
	var illustration = ui.item_art(item)
	if not illustration:
		socket(right,326,y-41,82,ui.icon_path(item.icon))
		return
	# Transform the whole illustration to preserve the material shader's UVs.
	var model = item.illustration.get_file().get_basename().trim_prefix("item-art-")
	var view = pic(right,illustration,0,0,278,100)
	view.name = "OffhandIllustration" if secondary else "WeaponIllustration"
	view.flip_h = model in ["25","2131","wa-crude-dagger","11287"]
	if model=="2504":
		view.size = Vector2(100,270)
		view.rotation_degrees = 90
	elif model=="15807":
		view.size = Vector2(142,90)
		view.rotation_degrees = -23
	view.pivot_offset = view.size*.5
	view.position = Vector2(463,y)-view.pivot_offset
	ui.style_item_art(view,item)

func combat_rows():
	var pool = book.armor_pool(hero)
	var item = weapon()
	var off = book.items.get(hero.equip.get("off",""),{})
	var shield = int(off.get("type",0))==14
	for i in range(3 if dual_wielding() else 2):
		if i==2: item = off
		var y = (171 if wide else 55)+i*110
		var kind = ["Armor","Attack","Off-hand attack"][i]
		pic(right,"Armor Icon" if i==0 else "Attack Icon",124,y-45,90,90)
		var parts = pool.parts if i==0 else []
		if i>0:
			var dice = book.item_dice(item,hero)
			for n in range(dice.y): parts.append([dice.x,item.get("quality",1)])
		var flat = pool.flat if i==0 else 0
		var gap = 24 if i==0 and parts.size()<=3 and not flat else 0
		var available = (282.0 if shield else 350.0) if i==0 else 88.0
		if flat: available -= 92
		var step = minf(79,(available-gap*maxi(0,parts.size()-1))/maxi(1,parts.size()))
		var x = 229.0
		for j in range(parts.size()):
			if j>0 and gap:
				label(right,"+",x,y-32,gap,64,40,GOLD)
				x += gap
			var idx = SIDES.find(int(parts[j][0]))
			if idx>=0: square(right,crop(quality(parts[j][1])+" Dice",3,2,idx),x+step*.5,y,step)
			x += step
		if flat:
			var amount = str(flat) if parts.is_empty() else ("+ " if flat>0 else "− ")+str(absi(flat))
			label(right,amount,x,y-38,92,76,45,GOLD).name = "ArmorFlat"
		if i==0 and shield:
			var center = maxf(463,x+(92 if flat else 0)+54)
			var texture = ui.item_art(off)
			if texture:
				var shield_art = pic(right,texture,center-49,y-50,98,100)
				shield_art.name = "ShieldIllustration"
				ui.style_item_art(shield_art,off)
			else:
				socket(right,center-41,y-41,82,ui.icon_path(off.icon))
		if i>0 and item.has("icon"):
			attack_art(item,y,i==2)
		var last = totals.get(kind,[])
		if last and last[0]==hero.identity and last[1]>Time.get_ticks_msec():
			var count = label(right,last[2],614,y-40,99,80,50,Color.SKY_BLUE if i==0 else GOLD)
			count.create_tween().tween_property(count,"modulate:a",0,.25).set_delay((last[1]-Time.get_ticks_msec())*.001)
		bind_gesture(button(right,kind,120,y-48,577,96,Callable()),ui.run_dice_action.bind(guard if i==0 else strike.bind(i==2)),explain.bind(kind))

func strike(secondary=false):
	if secondary and not dual_wielding(): return
	var item = book.items[hero.equip.off] if secondary else weapon()
	var gate = book.item_gate(hero,item) if item.has("icon") else ""
	if gate!="":
		book.notice = gate
		ui.refresh()
		return
	var r = await book.weapon_damage(hero,item)
	if not r.fumble:
		var extra = Kit.spell_outcome(book,hero)
		if int(item.get("type",13)) not in [15,25,26]:
			extra += await Kit.melee_extra(book,hero)
			if Kit.state(hero).seal=="wisdom": Kit.adjust_resource(hero,await Kit.scale_roll(book,hero))
		if hero["class"]=="Warrior":
			Kit.adjust_resource(hero,2 if Kit.active(hero).get("stance",{}).get("kind")=="berserker_stance" else 1)
		var damage = Racials.outgoing(book,hero,int(r.total)+extra)
		if damage!=r.total: r.detail += " %+d (Spell)" % (damage-r.total)
		r.total = damage
	r.icon = "Attack Icon"
	show_total("Off-hand attack" if secondary else "Attack","Miss" if r.fumble else r.total)
	ui.tabletop.report("%s · %s = %d%s"%[item.name,r.detail,r.total,Kit.finish_spell(book)],r)

func explain(kind):
	var armor = kind=="Armor"
	var secondary = kind=="Off-hand attack"
	var p = overlay(1020 if armor else 570,kind)
	var worn = []
	if secondary or (kind=="Attack" and dual_wielding()):
		worn.append(book.items[hero.equip.off] if secondary else weapon())
	elif kind!="Dodge":
		for slot in Equipment.FLEX_SLOTS+Equipment.WEAPON_SLOTS:
			var gear = book.items.get(hero.equip.get(slot,""),{})
			if gear.is_empty() or Equipment.is_weapon(gear)!=(kind=="Attack"): continue
			worn.append(gear)
	if worn.is_empty(): pic(p,kind+" Icon",292,85,136,136)
	for i in range(worn.size()):
		var gear = worn[i]
		var step = minf(138,640.0/worn.size())
		var x = 360+(i-worn.size()*.5)*step
		var illustration = ui.item_art(gear)
		if illustration:
			if worn.size()==1:
				x = 204
				step = 312
			var model = pic(p,illustration,x+4,94,step-8,minf(step,130))
			ui.style_item_art(model,gear)
		else:
			socket(p,x+4,94,step-8,ui.icon_path(gear.icon))
		button(p,gear.name,x,94,step,minf(step,138),func():
			dismiss()
			ui.bag_input.show_item_tooltip(gear,ui.size*.5))
	var lines = []
	if armor:
		var pool = book.armor_pool(hero)
		lines = ["Reduction  ·  "+str(pool.formula),"Keep the best per die. Each ADV adds one roll.","Flat bonuses add directly."]
		lines.append_array(pool.sources)
	elif kind=="Attack" or secondary:
		var item = book.items[hero.equip.off] if secondary else weapon()
		var d = book.item_dice(item,hero)
		lines = [item.name+"  ·  %dd%d"%[d.y,d.x]+book.Equipment.adv_label(item),"Kept 1s miss per die. Each maximum rolls again.","Only abilities and effects add damage bonuses.","Each hand rolls separately." if dual_wielding() else "Main hand first, then ranged or off hand."]
	else:
		var t = ui.tabletop
		var agi = book.effective_stat(hero,"Agility")
		var band = Racials.dodge_window(hero,agi,t.incoming)
		lines = ["Drag the track to the incoming damage (%d)."%t.incoming,"Agility extends the window %d on either side."%agi,"Roll a d20 inside the teal range (%d to %d) to dodge."%[band.x,band.y],"Critical hits bypass Dodge. Tap the boot to preview."]
		tab(p,"Resolve damage",177,458,366,74,character_fields.bind("Resolve damage"))
	var list = scrolling(p,42,231,636,385 if armor else 216)
	for i in range(lines.size()): label(list,lines[i],0,49*i,602,49,28,GOLD if i==0 else Color.WHITE)
	list.custom_minimum_size.y = 49*lines.size()
	if armor:
		label(p,"Temporary armor  ·  clears on rest",44,640,632,53,32,GOLD)
		for i in range(6):
			var x = 42+i*106
			var side = SIDES[i]
			tab(p,"+",x,714,94,70,change_armor.bind(side,true))
			label(p,"%dd%d"%[hero.get("bonus_armor",[]).count(side),side],x,797,94,60,29)
			tab(p,"-",x,875,94,70,change_armor.bind(side,false))

func scrolling(p,x,y,w,h):
	var scroll = place(p,ScrollContainer.new(),x,y,w,h)
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list = Control.new()
	list.custom_minimum_size = Vector2(w-26,0)
	scroll.add_child(list)
	return list

func change_armor(side,adding):
	if not hero.has("bonus_armor"): hero.bonus_armor = []
	if adding and hero.bonus_armor.size()<12: hero.bonus_armor.append(side)
	if not adding: hero.bonus_armor.erase(side)
	book.save()
	for c in right.get_children():
		right.remove_child(c)
		c.queue_free()
	if wide: dodge_track()
	combat_rows()
	render_hotbar()
	explain("Armor")


func lookup(key):
	var code = key.get_slice(":",1)
	match key.get_slice(":",0):
		"spell":
			var group = book.ability_group(hero,code)
			if group!="" and book.ability_ready(hero,code):
				for spell in book.class_kits[hero["class"]][group]:
					if str(spell.id)==code and spell.school!="Passive":
						return [spell.name,ui.spell_art(hero,spell),ui.run_dice_action.bind(ui.use_prepared.bind(hero,spell)),spell]
		"item":
			var idx = hero.bag.find_custom(func(stack): return str(stack.id)==code)
			if idx>=0 and book.items.has(code):
				var item = book.items[code]
				var use = ui.open_bag_actions.bind(idx,ui.size/2) if Equipment.supply(item).is_empty() else ui.run_dice_action.bind(ui.use_supply_at.bind(idx))
				return [item.name,ui.icon_path(item.icon),use,item]
		"race":
			for entry in Racials.entries(book,hero.race):
				if entry[0]==code:
					return [entry[1],ui.icon_path(entry[2]),use_racial.bind(entry),entry]
	return []

func use_racial(entry):
	var issue = Racials.problem(book,hero,entry)
	if issue=="": ui.tabletop.racial_picker(hero,entry)
	else:
		book.notice = issue
		ui.refresh()

func slots():
	var keys = hero.shortcuts
	if keys.size()<15:
		for code in hero.prepared:
			var key = "spell:"+str(code)
			if key not in keys and keys.size()<15: keys.append(key)
		for entry in Racials.entries(book,hero.race):
			var key = "race:"+entry[0]
			if key not in keys and keys.size()<15: keys.append(key)
		while keys.size()<15: keys.append("")
	var spells = 0
	for i in range(15):
		if keys[i]=="" or lookup(keys[i]).is_empty() or keys.find(keys[i])!=i:
			keys[i] = ""
		elif keys[i].begins_with("spell:"):
			spells += 1
			if spells>book.class_capacity(hero): keys[i] = ""
	return keys

func assign(key):
	load_art()
	hero = book.hero()
	var keys = slots()
	var action = lookup(key)
	if action.is_empty():
		book.notice = "Learn and prepare an active ability first."
		ui.refresh()
		return
	var p = overlay(680,"Assign to hotbar")
	label(p,action[0],40,97,640,62,36)
	var used = keys.filter(func(k): return k.begins_with("spell:")).size()
	label(p,"%s spells   %d / %d"%[hero["class"],used,book.class_capacity(hero)],30,161,660,50,29,GOLD)
	for i in range(15):
		var x = 101+i%5*107
		var y = 224+i/5*109
		if i%5==0: label(p,1+i/5,28,y,65,96,35,GOLD)
		var prev = lookup(keys[i])
		var slot = socket(p,x,y,96,prev[1] if prev else "")
		if not prev: plus_mark(slot)
		var b = button(p,prev[0] if prev else "Place here",x,y,96,96,set_slot.bind(key,i))
		if keys[i]==key: b.grab_focus()
		if key.begins_with("spell:") and key not in keys and used>=book.class_capacity(hero) and not keys[i].begins_with("spell:"):
			b.disabled = true
			b.modulate.a = .3
	if key in keys: tab(p,"Remove from bar",170,570,380,76,set_slot.bind(key,-1))
	else: label(p,"Choose a slot to place or replace.",36,570,648,70,28,GOLD)

func set_slot(key,index):
	var keys = slots()
	var old = keys.find(key)
	if old>=0: keys[old] = keys[index] if index>=0 else ""
	if index>=0:
		keys[index] = key
		hero.bar_row = index/5
	slots()
	book.save()
	dismiss()
	ui.refresh()

func item_quantity(code):
	var total = 0
	for stack in hero.bag:
		if str(stack.id)==code: total += int(stack.qty)
	return total

func shortcut_text(key,entry):
	var source = entry[3]
	if key.begins_with("item:"):
		var count = item_quantity(key.get_slice(":",1))
		var use = "Tap to consume one." if not Equipment.supply(source).is_empty() else "Tap for item actions."
		return "%d in bags · %s\n%s"%[count,use,"\n".join(ui.item_tooltip(source).split("\n").slice(1))]
	if key.begins_with("race:"):
		var issue = Racials.problem(book,hero,source)
		return source[5]+"\n"+Racials.schedule(source)+("\n"+issue if issue!="" else "")
	var description = Rules.formula(source.description,book.effective_stat(hero,source.get("stat",hero.primary)))
	var cost = "%d AP"%int(source.ap)
	if source.id=="charge":
		description = description.replace("5 ft × STR","5 ft × STR (%d ft)"%maxi(0,5*book.effective_stat(hero,"Strength")))
	if source.id in Kit.COMBO_SPENDERS: cost += " · Choose Combo Points"
	elif source.id=="travel": cost += " · 1–5 Inspire"
	elif int(source.cost)>0: cost += " · %d %s"%[int(source.cost),Kit.resource(hero)]
	if Kit.cooling(hero,source.id): cost += " · Rest to recharge"
	return description+"\n"+cost

var shortcut_tip
func hide_shortcut():
	if is_instance_valid(shortcut_tip):
		shortcut_tip.hide()
		shortcut_tip.queue_free()
	shortcut_tip = null

func shortcut_info(b,key,held):
	hide_shortcut()
	var entry = lookup(key)
	if not entry or not b.is_visible_in_tree(): return
	var tip = PanelContainer.new()
	tip.name = "HotbarTooltip"
	tip.add_theme_stylebox_override("panel",ui.box(Color("#1b1019fc"),GOLD,9,2,13))
	var host = ui.surface
	if held:
		var shade_layer = place(host,ColorRect.new(),0,0,ui.size.x,ui.size.y)
		shade_layer.color = Color("#12090d66")
		shade_layer.mouse_filter = Control.MOUSE_FILTER_STOP
		shade_layer.gui_input.connect(func(e):
			if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed: hide_shortcut())
		host = shade_layer
	host.add_child(tip)
	shortcut_tip = host if held else tip
	var width = minf(340,ui.size.x-24)
	tip.custom_minimum_size.x = width
	var body = ui.column(tip,7)
	var head = ui.row(body,8)
	ui.picture(head,entry[1],Vector2(36,36))
	var color = ui.item_color(entry[3],true) if key.begins_with("item:") else GOLD
	ui.text(ui.column(head,0),entry[0],21,color,true)
	var art_height = ui.show_item_art(body,entry[3]) if key.begins_with("item:") else 0
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var text = ui.text(scroll,shortcut_text(key,entry),16,ui.CREAM)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size.x = width-45
	scroll.custom_minimum_size.y = minf(text.get_minimum_size().y+6,maxf(65,ui.size.y-190-art_height))
	if held:
		var actions = ui.row(body,8)
		ui.action(actions,"Edit hotbar",func():
			hide_shortcut()
			assign(key),true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ui.action(actions,"Close",hide_shortcut)
	else:
		for c in [tip]+tip.find_children("*","Control",true,false): c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var anchor = b.get_global_rect()
	var align = func():
		var y = anchor.position.y-tip.size.y-12
		tip.position = Vector2(clampf(anchor.get_center().x-tip.size.x*.5,8,ui.size.x-tip.size.x-8),maxf(8,y))
	tip.resized.connect(align)
	# Autowrap initially measures at zero width. Fit once the container
	# has assigned the actual label width, including any scrollbar.
	tip.modulate.a = 0
	await ui.get_tree().process_frame
	if not is_instance_valid(tip) or tip.is_queued_for_deletion(): return
	scroll.custom_minimum_size.y = minf(text.get_minimum_size().y+6,maxf(65,ui.size.y-190))
	tip.reset_size()
	align.call()
	tip.modulate.a = 1

func bind_shortcut(b,key,entry,clip):
	b.tooltip_text = ""
	var hover = Timer.new()
	hover.one_shot = true
	b.add_child(hover)
	hover.timeout.connect(shortcut_info.bind(b,key,false))
	b.mouse_entered.connect(func(): hover.start(.25))
	var cancel = func():
		hover.stop()
		if is_instance_valid(shortcut_tip) and shortcut_tip is PanelContainer: hide_shortcut()
	b.mouse_exited.connect(cancel)
	b.button_down.connect(cancel)
	bind_gesture(b,entry[2],shortcut_info.bind(b,key,true),shift.bind(clip))

func render_hotbar():
	var bar = strip(right,hero.faction+" Hotbar UI",Vector2(0,551) if wide else Vector2(360,459),712.0)
	var clip = place(bar,Control.new(),135,78,387,82)
	clip.clip_contents = true
	var row = create_row(clip,int(hero.get("bar_row",0)))
	for i in range(2):
		button(bar,"Previous bar" if i==0 else "Next bar",522,66+i*52,50,52,shift.bind(-1 if i==0 else 1,clip))
	label(bar,int(hero.get("bar_row",0))+1,509,163,44,34,22,GOLD)

func undo_last():
	if ui.dice_action_active or ui.dice_tray.rolling: return
	if ui.dice_tray.visible: ui.dice_tray.dismiss()
	if not ui.book.hero() or not ui.book.actions_for(ui.book.hero()): return
	dismiss()
	reopen = Callable()
	totals.clear()
	ui.book.undo_action(ui.book.hero())
	ui.reference_page = int(ui.book.hero().get("portrait_page",0))
	ui.selected_stack = -1
	ui.selected_slot = ""
	ui.backpack_index = 0
	ui.refresh(true)

func create_row(clip,index):
	var layer = place(clip,Control.new(),0,0,387,82)
	var horde = hero.faction=="Horde"
	var centers = [182,258,334,410,486] if horde else [179,255,331,407,483]
	var back = ColorRect.new()
	back.color = Color("#0f0b09")
	place(layer,back,5,0,384-5,82)
	var cy = 42 if horde else 40
	var keys = slots()
	for i in range(5):
		var x = centers[i]-135
		var key = keys[index*5+i]
		var entry = lookup(key)
		var cell = socket(layer,x-36,cy-36,72,entry[1] if entry else "",5)
		if entry:
			var image = cell.get_node("SlotArt")
			image.name = "ShortcutArt"+str(i)
			var code = key.get_slice(":",1)
			if key.begins_with("item:"):
				var qty = label(cell,item_quantity(code),5,34,60,34,27)
				qty.name = "Quantity"
				qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				qty.add_theme_constant_override("outline_size",7)
			if (key.begins_with("race:") and Racials.state(hero).used.has(code)) or (key.begins_with("spell:") and Kit.cooling(hero,code)):
				shade(image)
		else: plus_mark(cell)
		var b = button(layer,entry[0] if entry else "Open spellbook",x-36,cy-36,72,72,Callable())
		b.name = "Shortcut"+str(i)
		if entry: bind_shortcut(b,key,entry,clip)
		else: bind_gesture(b,ui.go.bind("Spells"),ui.go.bind("Pack"),shift.bind(clip))
	return layer

func shift(direction,clip):
	hide_shortcut()
	if clip.get_child_count()!=1: return
	var old = clip.get_child(0)
	hero.bar_row = posmod(int(hero.get("bar_row",0))+direction,3)
	var next = create_row(clip,hero.bar_row)
	next.position.y = direction*82
	clip.get_parent().get_child(-1).text = str(hero.bar_row+1)
	var tween = clip.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_property(old,"position:y",-direction*82,.23)
	tween.tween_property(next,"position:y",0,.23)
	tween.chain().tween_callback(old.queue_free)
	book.save()


func custom_dice():
	var p = overlay(1160,"Custom dice")
	var pool = []
	var selected = {"index":0}
	var counts = []
	var icons = []
	var modes = []
	modes.resize(8)
	var selected_die = label(p,"",20,304,680,54,29,GOLD)
	var roll = tab(p,"Roll",140,526,440,75,func():
		dismiss()
		ui.run_dice_action(throw_custom.bind(pool)),true)
	var roll_label = p.get_child(roll.get_index()-1)
	var update = func():
		var total = 0
		for i in range(6):
			var entry = pool[i]
			total += entry.count
			counts[i].text = "%dd%d"%[entry.count,entry.side]
			icons[i].modulate = Color.WHITE if i==selected.index else Color(.7,.7,.7)
		var current = pool[selected.index]
		selected_die.text = "d%d   ·   %s%s"%[current.side,MODES[current.mode]," + Exploding" if current.explode else ""]
		for i in range(8):
			modes[i].modulate = Color.WHITE if current.mode==i or i==7 and current.explode else Color(.57,.57,.57)
		roll.disabled = total==0
		roll_label.text = "Roll  ·  %d"%total
	for i in range(6):
		var x = 35+109*i
		pool.append({"side":SIDES[i],"count":0,"mode":0,"explode":false})
		icons.append(square(p,crop(hero.faction+" Dice UI",3,2,i),x+51,144,106))
		button(p,"Add d"+str(SIDES[i]),x,86,103,113,func():
			selected.index = i
			pool[i].count = mini(24,pool[i].count+1)
			update.call())
		counts.append(label(p,"",x,193,103,52,25))
		tab(p,"-",x+5,246,93,57,func():
			selected.index = i
			pool[i].count = maxi(0,pool[i].count-1)
			update.call())
	for j in range(8):
		var i = [0,1,3,5,7,2,4,6][j]
		var x = 34+164*(j%4)
		var y = 361+77*(j/4)
		var box = frame(p,x,y,154,68,"slot",9,Color("#312346"))
		modes[i] = box
		if i!=0 and i!=7:
			square(box,crop(["Common","Uncommon","Rare","Epic"][ceili(i*.5)]+" Dice",3,2,4),25,34,44)
		label(box,MODES[i] if i<7 else "Exploding",0 if i in [0,7] else 44,0,154 if i in [0,7] else 108,68,24,GOLD)
		button(box,"Select mode",0,0,154,68,func():
			var entry = pool[selected.index]
			if i==7: entry.explode = not entry.explode
			else: entry.mode = i
			update.call())
	update.call()
	label(p,"Roll log",45,616,630,62,38,GOLD,true)
	var list = scrolling(p,40,690,646,420)
	var y = 0
	for entry in book.roll_log:
		if entry.get("owner","")!=hero.identity: continue
		var icon = entry.get("icon","")
		if entry.has("spell"): icon = ui.spell_art(hero,entry.spell)
		square(list,icon if icon!="" else crop(hero.faction+" Dice UI",3,2,0),44,y+52,74)
		var date = label(list,entry.get("time",""),98,y,506,39,23,GOLD)
		date.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var line = label(list,"",98,y+38,506,50,25)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.clip_text = false
		line.text = str(entry.text)
		line.size.y = maxf(50,line.get_minimum_size().y)
		y += line.size.y+62
	if y==0: label(list,"Your rolls will appear here.",0,12,610,65,29)
	list.custom_minimum_size.y = y

func throw_custom(pool):
	var total = 0
	var summary = PackedStringArray()
	var crit = false
	var fail = false
	for entry in pool:
		if not entry.count: continue
		book.rules.mode_override = entry.mode
		var r
		var text
		if entry.side==20 and entry.count==1 and not entry.explode:
			r = await book.rules.check(0)
			text = str(r.rolls)
		else:
			r = await book.rules.dice_roll(entry.side,entry.count,entry.explode)
			text = FourRules.dice_text(r.groups)
		total += r.total
		crit = crit or r.crit
		fail = fail or r.fumble
		summary.append("%dd%d %s%s (%s)"%[entry.count,entry.side,MODES[entry.mode]," exploding" if entry.explode else "",text])
	show_total("Custom",total)
	ui.tabletop.report("Custom · %d · "%total+" + ".join(summary),{"total":total,"crit":crit,"fumble":fail})

const SKILLS = {
	"Strength":[1254,816,96,[528,636,744,852,976],["Athletics","Intimidation","Axes","Maces","Mining & Blacksmithing"],"#ffa711"],
	"Agility":[1122,756,96,[619,704,789,876,962,1050,1154],["Stealth","Sleight of Hand","Acrobatics","Deception","Blades","Ranged","Skinning & Leatherworking"],"#acff30"],
	"Spirit":[1122,758,96,[610,711,812,916,1018,1131],["Nature","Survival","Insight","Inspiration","Staves","Enchanting & Inscription"],"#ffbf19"],
	"Intellect":[1111,751,104,[630,729,828,930,1030,1130],["Arcana","Lore","Investigation","Persuasion","Wands","Engineering"],"#55dfff"]
}

func diamond(p,x,y,radius,ink,filled,glow=true,chosen=false):
	var mark = place(p,Control.new(),x,y,1,1)
	mark.draw.connect(func():
		if glow and filled:
			mark.draw_circle(Vector2.ZERO,radius*1.1,Color(ink,.27),true,-1,true)
		for layer in [[1.0,Color.CYAN if chosen else Color("#170d09")],[.88,GOLD],[.74,Color("#15141d")],[.60,ink if filled else Color("#201715")],[.34,Color.CYAN if chosen else Color.WHITE if filled and glow else Color("#201715")]]:
			var d = layer[0]*radius
			mark.draw_colored_polygon(PackedVector2Array([Vector2(0,-d),Vector2(d,0),Vector2(0,d),Vector2(-d,0)]),layer[1]))

func skills(stat,editing=false,selected="",spend=0):
	var key = stat+" Skill"
	var height = art(key).get_height()
	var p = overlay(height+145)
	var artboard = pic(p,key,0,0,720,height)
	if stat in ["Agility","Intellect"]:
		var shader = Shader.new()
		shader.code = """shader_type canvas_item;
		void fragment(){
			vec2 pt=UV;
			float top=abs(pt.x-.5)*.79+.012;
			vec2 corner=abs(pt-vec2(.5,.537))-vec2(.44,.332);
			if (pt.y<min(top,.169) || (length(max(corner,vec2(0.)))>.04 && (pt.y>.22 || top>.169))) discard;
		}"""
		if stat=="Agility": shader.code=shader.code.replace(".169",".145").replace(".537",".55").replace(".44",".432").replace(".332",".365").replace(".012",".004")
		artboard.material = ShaderMaterial.new()
		artboard.material.shader = shader
	button(p,"Close",580,100,130,155,dismiss)
	var data = SKILLS[stat]
	var k = 720.0/data[0]
	if not hero.has("skill_ranks"): hero.skill_ranks = {}
	if not hero.has("skill_spent"): hero.skill_spent = {}
	label(p,"Set your trained rank" if editing else (selected+"  ·  "+str(spend)+" ADV" if selected!="" else "Choose ADV, then tap a skill to roll"),20,height-5,680,58,30,GOLD)
	var amount_now = int(hero.stats.get(stat,0))
	tab(p,"−",43,height+57,84,70,adjust_stat.bind(stat,-1)).disabled = amount_now<=0
	label(p,stat+" "+str(amount_now),129,height+57,192,70,32,GOLD)
	tab(p,"+",322,height+57,84,70,adjust_stat.bind(stat,1)).disabled = amount_now>=10 or Equipment.total_points(hero)>=25
	tab(p,"Done" if editing else "Edit ranks",426,height+57,245,70,skills.bind(stat,not editing))
	for row in range(data[3].size()):
		var y = data[3][row]*k
		var skill = data[4][row]
		var base = int(ui.tabletop.proficient(hero,skill))
		var rank = clampi(int(hero.skill_ranks.get(skill,0)),base,3)
		var used = int(hero.skill_spent.get(skill,0))
		var available = maxi(0,rank-used)
		var amount = mini(spend,available) if selected==skill else 0
		button(p,skill,52,y-26,366,54,func():
			if editing: return
			dismiss()
			ui.run_dice_action(skill_check.bind(stat,skill,amount)))
		for j in range(3):
			var x = k*(data[1]+j*data[2])
			var active = j<available
			diamond(p,x,y,45*k,Color(data[5]) if active else Color("#9a7854"),j<rank,active,j<amount)
			button(p,skill+" rank "+str(j+1),x-26,y-26,52,52,func():
				if editing:
					hero.skill_ranks[skill] = maxi(base,j if editing and rank==j+1 else j+1)
					book.save()
					skills(stat,editing)
				elif active:
					skills(stat,false,skill,0 if amount==j+1 else j+1))

func skill_check(stat,skill,amount):
	hero.skill_spent[skill] = int(hero.skill_spent.get(skill,0))+amount
	await ui.tabletop.stat_roll(hero,"Arcana" if skill=="Arcana" else stat,skill,[0,1,3,5][amount])

func renown():
	var ally = hero.faction=="Alliance"
	var key = "A Renown" if ally else "H Renown"
	var p = overlay(art(key).get_height())
	pic(p,key,0,0,p.size.x,p.size.y)
	button(p,"Close",601,74,107,104,dismiss)
	button(p,"Other factions",360,222,253,58,others)
	var names = ["Stormwind","Ironforge","Gnomeregan Exiles","Darnassus","Kul Tiras","Gilneas","Silver Covenant","Clan Wintermoore"] if ally else ["Orgrimmar","Darkspear Trolls","Thunder Bluff","Undercity","The Forgotten","The Sin'Dorei","Goblin Loyalists","Vrykul Exiles"]
	if not hero.has("reputation"): hero.reputation = {}
	for row in range(8):
		var y = [517,627,737,847,954,1063,1166,1278][row]*720.0/1040 if ally else 390+71*row
		var faction = names[row]
		var rank = int(hero.reputation.get(faction,3))
		for j in range(7):
			var x = 227+71.7*j if ally else 221+72*j
			if j==mini(6,rank): diamond(p,x,y,22,Color.CYAN if rank<7 else GOLD,true)
			button(p,faction+" · "+Equipment.REPUTATION_RANKS[j],x-32,y-32,64,64,func():
				hero.reputation[faction] = 7 if j==6 and rank==6 else j
				book.save()
				renown())
	label(p,"Tap Revered twice for Exalted",55,p.size.y-104,610,62,24,GOLD)

func others():
	var p = overlay(620,"Other factions")
	var box = place(p,VBoxContainer.new(),70,147,580,336)
	ui.reputation_controls(box,hero)
	tab(p,hero.faction,170,480,380,74,renown)


func portrait_editor():
	var refs: Array = hero.get("references",[])
	ui.reference_page = clampi(int(hero.get("portrait_page",0)),0,maxi(0,refs.size()-1))
	var p = overlay(1120,"Change portrait")
	p.name = "PortraitEditor"
	var photo = portrait(p,148,110,424,611,true)
	var drag = button(p,"Drag to center",129,110,462,620,Callable())
	drag.set_meta("own_pointer_drag",true)
	var state = {"focus":photo.material.get_shader_parameter("focus_point"),"scale":1.0,"last":Vector2.ZERO}
	var zoom = photo.material.get_shader_parameter("zoom")
	var page_id = str(ui.reference_page)
	state.scale = hero.get("portrait_magnification",{}).get(page_id,1.0)
	var update = func():
		photo.material.set_shader_parameter("focus_point",state.focus)
		photo.material.set_shader_parameter("zoom",zoom/state.scale)
	update.call()
	drag.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed: state.last = e.position
		if e is InputEventMouseMotion and (e.button_mask&1):
			var range_px = photo.size*(Vector2.ONE*state.scale/zoom-Vector2.ONE)
			state.focus = (state.focus-(e.position-state.last)/range_px.max(Vector2.ONE)).clamp(Vector2.ZERO,Vector2.ONE)
			state.last = e.position
			update.call())
	label(p,"Drag to center the image",34,722,652,57,30,GOLD)
	tab(p,"-",116,791,111,72,func():
		state.scale = maxf(1,state.scale-.25)
		update.call())
	tab(p,"Reset",242,791,236,72,func():
		state.focus = Vector2(.5,.5)
		state.scale = 1.0
		update.call())
	tab(p,"+",494,791,111,72,func():
		state.scale = minf(3,state.scale+.25)
		update.call())
	if refs.size()>1:
		tab(p,"‹",38,385,76,76,select_portrait.bind(-1))
		tab(p,"›",606,385,76,76,select_portrait.bind(1))
		label(p,"%d / %d"%[ui.reference_page+1,refs.size()],220,676,280,42,28,GOLD)
	var upload = tab(p,"Upload photo",34,891,208,80,func():
		dismiss()
		ui.choose_reference(hero,true))
	upload.disabled = refs.size()>=ui.CharacterReference.LIMIT
	var replace = tab(p,"Replace photo",254,891,208,80,func():
		dismiss()
		ui.choose_reference(hero,true,true))
	replace.disabled = refs.is_empty()
	tab(p,"Save",474,891,212,80,func():
		if not hero.has("portrait_focus"): hero.portrait_focus = {}
		if not hero.has("portrait_magnification"): hero.portrait_magnification = {}
		hero.portrait_focus[page_id] = [state.focus.x,state.focus.y]
		hero.portrait_magnification[page_id] = state.scale
		book.save()
		dismiss()
		ui.refresh(),true)
	tab(p,"Character profile",170,990,380,72,profile)

func select_portrait(delta):
	var refs: Array = hero.get("references",[])
	if refs.size()<2: return
	hero.portrait_page = posmod(int(hero.get("portrait_page",0))+delta,refs.size())
	ui.reference_page = hero.portrait_page
	book.save()
	dismiss()
	ui.refresh()
	portrait_editor.call_deferred()

func start_prep():
	hero.preparing = true
	hero.rested = false
	book.save()
	ui.refresh()

func shade(image):
	var shader = Shader.new()
	shader.code = """shader_type canvas_item;
	void fragment(){
		float grey = dot(COLOR.rgb,vec3(0.299,0.587,0.114));
		COLOR.rgb = vec3(grey*0.64);
	}"""
	image.material = ShaderMaterial.new()
	image.material.shader = shader

func adjust_stat(stat,delta):
	var next = int(hero.stats[stat])+delta
	if next<0 or next>book.stat_ceiling(hero,stat) or Equipment.total_points(hero)+delta>book.training_budget(hero): return
	var old = book.max_health(hero)
	hero.stats[stat] = next
	var limit = book.max_health(hero)
	if hero.hp>0: hero.hp = clampi(hero.hp+limit-old,1,limit)
	book.sync_prepared(hero)
	book.save()
	dismiss()
	ui.refresh()
	skills.call_deferred(stat)


# Keep the sheet behind each editor. Rebuild the meters from the saved actor
# after an edit, then restore only the editor that initiated it.
func adjust_vital(health,delta):
	if health:
		Rules.adjust_hp(hero,delta,book.max_health(hero))
	else:
		Kit.adjust_resource(hero,delta)
	book.save()
	reopen = vitals.bind(health)
	ui.refresh()

func mark_condition(key):
	reopen = vitals.bind(true)
	ui.tabletop.toggle_condition(hero,key)

func vitals(health):
	var key = "Health" if health else Kit.resource(hero)
	var value = int(hero.hp) if health else int(Kit.state(hero).pool)
	var limit = book.max_health(hero) if health else Kit.resource_max(hero)
	var fallen = health and hero.door.failures>=3
	var color = Color("#98e958") if health else Color("#59d5ff")
	var p = overlay(904 if health else 438,key if limit else "Class resource")
	p.name = "HealthEditor" if health else "ResourceEditor"
	var icon = key+" Icon" if raw.has(key.to_lower()+" icon") else crest
	pic(p,icon,52,25,88,88)
	label(p,hero.name,132,84,456,48,29,book.class_color(hero))
	if limit<=0:
		label(p,"This class has no tracked resource.",40,163,640,77,32)
		tab(p,"Done",207,293,306,83,dismiss)
		return
	var minus = tab(p,"−",60,151,120,102,adjust_vital.bind(health,-1))
	var plus = tab(p,"+",540,151,120,102,adjust_vital.bind(health,1))
	minus.disabled = fallen or (not health and value<=0)
	plus.disabled = fallen or value>=limit
	label(p,"%d / %d"%[value,limit],182,142,356,112,65,color,true)
	frame(p,62,273,596,35,"slot",6,Color("#151019"))
	if value>0:
		var bar = GradientTexture2D.new()
		bar.gradient = Gradient.new()
		bar.gradient.colors = PackedColorArray([color.darkened(.51),color,color.darkened(.35)])
		bar.fill_to = Vector2.DOWN
		var fill = pic(p,bar,70,280,580*clampf(float(value)/limit,0,1),21)
		fill.stretch_mode = TextureRect.STRETCH_SCALE
	if not health:
		tab(p,"Empty",64,333,180,72,adjust_vital.bind(false,-value))
		tab(p,"Refill",270,333,180,72,adjust_vital.bind(false,limit))
		tab(p,"Done",476,333,180,72,dismiss,true)
		return
	if book.table_mode:
		for i in range(3):
			var condition = ["poison","bleeding","curse"][i]
			tab(p,condition.capitalize(),45+i*213,337,204,74,mark_condition.bind(condition),Kit.active(hero).has(condition))
	else:
		label(p,"Use + or − to adjust your health.",45,337,630,74,29,GOLD)
	var down = frame(p,34,442,652,422,"slot",12,Color("#27151b"))
	label(down,"Death’s Door",32,14,588,69,43,GOLD,true)
	for i in range(2):
		var count = hero.door.successes if i==0 else hero.door.failures
		var ink = Color("#98e958") if i==0 else Color("#ff7976")
		var y = 94+76*i
		label(down,"Successes" if i==0 else "Failures",25,y,265,62,33,ink)
		for j in range(3):
			var pip = frame(down,337+j*88,y,59,59,"slot",7,ink.darkened(.35) if j<count else Color("#100b12"))
			if j<count: label(pip,"+" if i==0 else "X",0,0,59,59,34)
	var hint = "At 0 HP, roll a d20. An 11 or higher succeeds."
	if fallen: hint = "Fallen · Resume play to return at 1 HP."
	elif hero.door.active: hint = "Three successes stabilize you. Damage adds a failure."
	label(down,hint,18,246,616,56,26,GOLD)
	var t = ui.tabletop
	if fallen:
		tab(down,"Resume play",136,314,380,78,t.resume_fallen.bind(hero),true)
	elif hero.door.active:
		tab(down,"Roll save",36,314,280,78,roll_save,true)
		tab(down,"Stabilize",337,314,280,78,t.stabilize.bind(hero))
	else:
		tab(down,"Resolve damage",36,314,313,78,character_fields.bind("Resolve damage"))
		tab(down,"Full heal",365,314,250,78,adjust_vital.bind(true,limit))

func roll_save():
	if not hero.door.active or hero.door.failures>=3 or ui.dice_action_active: return
	dismiss()
	await ui.run_dice_action(ui.tabletop.death_roll.bind(hero),0)

func profile():
	if ui.tab!="Party":
		dismiss()
		ui.go("Party")
		profile.call_deferred()
		return
	var p = overlay(670,hero.name)
	var t = ui.tabletop
	for i in range(4):
		var section = ["Identity & notes","Advancement & purse","Equipment actions","Resolve damage"][i]
		tab(p,section,59,108+i*97,602,80,character_fields.bind(section))
	tab(p,"Initiative",59,505,190,92,ui.run_dice_action.bind(t.stat_roll.bind(hero,"Agility","Initiative")))
	tab(p,"Next round",264,505,190,92,ui.run_dice_action.bind(t.advance_round.bind(hero)))
	tab(p,"New combat",469,505,192,92,t.new_combat.bind(hero))

func character_fields(section):
	var p = overlay(976,section)
	var scroll = place(p,ScrollContainer.new(),58,117,400,534)
	scroll.scale = Vector2.ONE*1.51
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	var body = ui.column(scroll,10)
	var t = ui.tabletop
	match section:
		"Identity & notes": t.identity_fields(body,hero)
		"Advancement & purse": t.progression(body,hero)
		"Equipment actions": t.equipped_actions(body,hero)
		"Resolve damage": t.defenses(body,hero)
	ui.allow_content_drag(body)


func talent_preview(id=""):
	var p = overlay(1150,hero["class"]+" Talents")
	var tree = preload("res://scripts/talent_tree.gd").new()
	place(p,tree,27,98,666,806)
	tree.configure(ui,hero,id,talent_preview,true)
	if not id:
		label(p,"%d class points · %s + %s" % [book.class_stat_total(hero),hero.primary,hero.secondary],30,941,660,62,32,book.class_color(hero))
		label(p,"Choose a talent to inspect it. Learn at a class trainer.",30,1012,660,60,25,GOLD)
		return
	var lane = book.ability_group(hero,id)
	var spell = book.class_kits[hero["class"]][lane].filter(func(s): return s.id==id)[0]
	label(p,spell.name+" · "+lane+" · "+str(book.ability_tier(hero,id))+" points",30,915,660,54,30,GOLD)
	var desc = ui.text(p,spell.description,24,Color.WHITE)
	desc.position = Vector2(37,974)
	desc.size = Vector2(646,92)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.max_lines_visible = 3
	var status = "Learned" if book.ability_known(hero,id) else lane+" trainer · "+book.coin_text(book.ability_cost(hero,id))
	label(p,status,30,1072,660,52,26,GOLD)
