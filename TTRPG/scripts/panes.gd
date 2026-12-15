extends RefCounted

# Author in portrait units. Wide screens place the two halves side by side.
const Kit = preload("res://scripts/class_kit.gd")
const Equipment = preload("res://scripts/equipment_rules.gd")
const Racials = preload("res://scripts/racial_abilities.gd")
const GOLD = Color("#ffda79")
const INK = Color("#321507")
const PURPLE = Color("#dd63ff")
var ui
var book
var hero
var panel
var left
var right
var wide
var crest
var detailed := false
var page := 0
var query := ""
var filter := false
var trading := false
var raw := {}
var cache := {}

func reset():
	detailed = false
	page = 0
	query = ""
	filter = false
	trading = false

func load_art():
	if raw.is_empty():
		for file in ["panes","trim"]:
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

func socket(p,x,y,side,key="",inset=6):
	var cell = frame(p,x,y,side,side,"slot",9,Color("#211713"))
	cell.set_meta("icon_socket",true)
	if key!="":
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
		var style = StyleBoxEmpty.new() if mode in ["normal","disabled"] else ui.box(Color("#ffcb501e"),GOLD,12,2,0)
		c.add_theme_stylebox_override(mode,style)
	if dice: ui.dice_input.bind_button(c,call)
	elif call.is_valid(): c.pressed.connect(call)
	return c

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
	if detailed or hero.is_empty() or hero.get("kind","") != "Hero": return false
	match ui.tab:
		"Party":
			if ui.tabletop.page != "Sheet": return false
		"Pack":
			if ui.inventory_mode != "Backpack": return false
		"Atlas":
			if ui.zone_id != book.location or not ui.contact.is_empty() or not ui.gallery.is_empty() or not book.zones.has(ui.zone_id): return false
		"Spells": pass
		_: return false
	load_art()
	crest = ("Rouge" if hero["class"] == "Rogue" else hero["class"])+" Icon"
	wide = ui.size.x > ui.size.y * 1.15
	var dim = Vector2(1440,740) if wide else Vector2(720,1260)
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
	if book.notice != "":
		var note = frame(panel,(dim.x-650)/2,dim.y-246,650,67)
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

func dock():
	var bar = strip(panel,"Main UI Bar",Vector2(panel.size.x/2-5,panel.size.y-97),714.0)
	var destinations = ["Menu","Journal","Party","Pack","Spells"]
	for i in range(5):
		var key = ["Menu Icon","World Map Icon",crest,"Inventory Icon","Spellbook Icon"][i]
		var x = [96,216,334,453,574][i]
		var current = destinations[i] == ui.tab or (i==1 and ui.tab=="Atlas")
		var icon = square(bar,class_badge(key) if i==2 else key,x,115,113 if i==2 else 76)
		icon.name = "DockArt"+destinations[i]
		if current: icon.modulate = Color(1.35,1.26,1.10)
		else: icon.modulate = Color(.85,.85,.85)
		var b = button(bar,["Menu","Map & log","Character","Inventory","Spellbook"][i],x-58,56,116,118,ui.go.bind(destinations[i]))
		b.name = "Dock"+destinations[i]

func header():
	pic(left,"rail",101,52,518,55)
	for x in [15,573]:
		var wing = pic(left,"cap",x,0,132,201)
		wing.flip_h = x>100
		mask(wing,"if ((UV.y>.52 && (UV.x<.18 || UV.x>.53)) || (UV.y>.36 && UV.x<.16) || (UV.y<.15 && UV.x<.59-UV.y*2.7) || (UV.y<.16 && UV.x>.68+UV.y*2.0) || (UV.y<.29 && UV.x<.11) || (UV.y>.942+abs(UV.x-.34)*.32)) discard;")
		if hero.faction=="Horde": pic(left,"Horde Hex Icon",x+(4 if x>100 else 40),0,90,103)
	label(left,hero.name,140,-8,440,65,55,PURPLE,true)
	button(left,"Character details",142,0,435,77,ui.go.bind("Party"))

func mask(node,code):
	var shader = Shader.new()
	shader.code = "shader_type canvas_item; void fragment(){"+code+"}"
	node.material = ShaderMaterial.new()
	node.material.shader = shader

func portrait(p,x,y,w,h):
	var guise = Racials.appearance(hero)
	var refs = guise.get("references",hero.get("references",[]))
	var tex = ui.texture(ui.portrait_path(guise.get("portrait",hero.portrait),guise.get("gender",hero.gender))) if refs.is_empty() else ui.reference_picker.preview(str(refs[clampi(ui.reference_page,0,refs.size()-1)]))
	var photo = pic(p,tex,x+w*.5-(h+25)*.265,y,(h+25)*.53,h-5)
	photo.stretch_mode = TextureRect.STRETCH_SCALE
	var shader = Shader.new()
	shader.code = """shader_type canvas_item;
	uniform vec2 zoom;
	void fragment(){
		if(UV.y<0.38 && length((UV-vec2(0.5,0.38))*vec2(2.,2.63))>1.) discard;
		COLOR = texture(TEXTURE, (UV - vec2(.5))*zoom + vec2(.5));
	}"""
	photo.material = ShaderMaterial.new()
	photo.material.shader = shader
	if tex:
		var ratio = photo.size.aspect()/tex.get_size().aspect()
		photo.material.set_shader_parameter("zoom",Vector2(minf(ratio,1),minf(1.0/ratio,1)))
	else: photo.material.set_shader_parameter("zoom",Vector2.ONE)
	pic(p,"Character Pane Arch Frame",x-24,y-14,w+48,h+25)
	button(p,"Open full details",x,y,w,h,details)


func character():
	var t = ui.tabletop
	portrait(left,68,37,136,207)
	pic(left,hero.faction+" Hex Icon",18,6,100,110)
	pic(left,crop("Stat Total UI",6,1,0),24,150,88,175)
	label(left,Equipment.total_points(hero),24,193,88,90,40)
	label(left,hero.name,217,4,374,81,60,PURPLE,true)
	pic(left,crop(hero.faction+" Dice UI",3,2,0),598,2,104,104)
	button(left,"Roll d20",596,0,110,106,roll_die,true)
	var data = Kit.state(hero)
	for i in range(2):
		var y = 99 + i*66
		var key = Kit.resource(hero) if i==0 else "Health"
		var value = int(data.pool) if i==0 else int(hero.hp)
		var limit = Kit.resource_max(hero) if i==0 else book.max_health(hero)
		var ink = Color("#53ccff") if i==0 else Color("#88ec3b")
		frame(left,244,y,347,44,"slot",7,Color("#110d10"))
		for j in range(10):
			var cell = frame(left,251+j*33,y+5,33,34,"slot",3,Color("#191618"))
			var fill = clampf(value*10.0/maxi(1,limit)-j,0,1)
			if fill > 0:
				var bar = GradientTexture2D.new()
				bar.gradient = Gradient.new()
				bar.gradient.colors = PackedColorArray([ink.darkened(.65),ink,ink.darkened(.3)])
				bar.fill_to = Vector2.DOWN
				pic(cell,bar,3,4,27*fill,26).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic(left,key+" Icon" if raw.has(key.to_lower()+" icon") else crest,203,y-14,74,74)
		label(left,"%d / %d"%[value,limit] if limit>0 else "-",592,y-3,124,56,37,ink,true)
		button(left,key+" & conditions",206,y-8,505,59,details)
	label(left,hero.race,208,218,157,50,34,Color("#66caff"),true)
	label(left,(str(data.spec)+" "+hero["class"]).strip_edges(),369,218,220,50,33,PURPLE,true)
	pic(left,"Rest Icon",604,210,86,60)
	button(left,"Rest",598,209,102,65,t.rest.bind(hero),true).disabled = not book.encounter.is_empty() or hero.healing_die<2 or hero.door.failures>=3
	for i in range(4):
		var stat = ["Intellect","Strength","Agility","Spirit"][i]
		var x = 40+i*161
		pic(left,stat+" Stat Icon",x,285,132,132)
		label(left,book.effective_stat(hero,stat),x+93,361,59,69,53,[Color("#59acff"),Color("#f05d47"),Color("#9bd535"),GOLD][i],true)
		button(left,stat,x,280,155,151,t.stat_roll.bind(hero,stat),true)
	var band = Racials.dodge_window(hero,book.effective_stat(hero,"Agility"),t.incoming)
	label(left,str(Kit.movement(hero))+" ft",8,451,117,73,38,Color.CYAN,true)
	pic(left,"Dodge Icon",128,443,82,82)
	pic(left,"Dodge Window UI 1",208,389,505,167)
	for i in range(20):
		var hot = i+1>=band.x and i+1<=band.y
		label(left,i+1,225+i*23.5,493,25,37,22,Color.CYAN if hot else GOLD)
		if hot: label(left,"•",225+i*23.5,445,25,40,32,Color.CYAN)
	button(left,"Preview dodge",120,443,91,86,t.preview_dodge.bind(hero),true)
	button(left,"Damage & dodge window",214,445,490,91,details)
	var pool = book.armor_pool(hero)
	pic(right,"Armor Icon",75,10,91,91)
	var at = 178
	for sides in pool.dice:
		for n in range(int(pool.dice[sides])):
			if at < 443:
				die(right,sides,at,16)
				at += 81
	label(right,"Armor   "+str(pool.formula),at,21,651-at,65,36,Color("#8fdaff"))
	button(right,"Roll damage reduction",73,6,575,100,guard,true)
	var id = hero.equip.get("main","")
	var item = book.items.get(id,{})
	if item.get("damage",0)<=0:
		id = ""
		item = {"name":"Unarmed","damage":4}
	var sides = book.item_dice(item,hero).x if id!="" else 4
	pic(right,"Attack Icon",75,120,91,91)
	die(right,sides,181,125)
	if id!="": socket(right,272,124,82,ui.icon_path(item.icon))
	label(right,item.name+"  d"+str(sides),354,128,295,74,34,GOLD,true)
	var attack = ui.class_weapon_picker.bind(hero,item) if hero["class"] in ["Mage","Warrior","Druid","Rogue"] or (Kit.resource_max(hero)>0 and int(item.get("type",0)) in [13,17,21,22]) else t.roll_item.bind(hero,item,id)
	button(right,"Attack",70,117,578,100,attack,true)
	tab(right,"Skills & details",150,246,420,65,details)
	var hotbar = strip(right,hero.faction+" Hotbar UI",Vector2(360,417),712.0)
	var horde = hero.faction=="Horde"
	var centers = [183,262,336,409,483] if horde else [179,256,332,409,484]
	var cy = 120 if horde else 118
	var actions = hero.shortcuts.duplicate()
	for id2 in hero.prepared:
		if not actions.has("spell:"+str(id2)): actions.append("spell:"+str(id2))
	for entry in Racials.entries(book,hero.race):
		if not actions.has("race:"+entry[0]): actions.append("race:"+entry[0])
	for i in range(5):
		var x = centers[i]
		var key = str(actions[i]) if i < actions.size() else ""
		var code = key.get_slice(":",1)
		var call = ui.go.bind("Spells")
		var icon = ""
		var title = "Open spellbook"
		var dice = false
		match key.get_slice(":",0):
			"spell":
				var group = book.ability_group(hero,code)
				if group!="":
					for spell in book.class_kits[hero["class"]][group]:
						if spell.id==code and spell.school!="Passive":
							icon = ui.spell_art(hero,spell)
							title = spell.name
							call = ui.use_prepared.bind(hero,spell)
							dice = true
			"item":
				var idx = hero.bag.find_custom(func(stack): return stack.id==code)
				if idx>=0:
					icon = ui.icon_path(book.items[code].icon)
					title = book.items[code].name
					call = ui.use_supply_at.bind(idx)
					dice = true
			"race":
				for entry in Racials.entries(book,hero.race):
					if entry[0]==code:
						icon = ui.icon_path(entry[2])
						title = entry[1]
						call = t.racial_picker.bind(hero,entry) if Racials.problem(book,hero,entry)=="" else details
		if icon!="": square(hotbar,icon,x,cy,60).name = "ShortcutArt"+str(i)
		else: label(hotbar,"+",x-32,cy-32,64,64,43,GOLD)
		button(hotbar,title,x-36,cy-40,72,80,call,dice).name = "Shortcut"+str(i)

func roll_die():
	var r = await book.rules.check(0,0)
	ui.tabletop.report("d20 · "+str(r.total),r)

func guard():
	var r = await ui.tabletop.roll_armor(hero)
	ui.tabletop.report("Armor · "+r.text,{})

func die(p,sides,x,y):
	var index = [20,12,10,8,6,4].find(int(sides))
	if index>=0: pic(p,crop("Common Dice",3,2,index),x,y,78,78)
	else: label(p,"d"+str(sides),x,y,78,78,28,GOLD)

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
		socket(left,x+2,y,94,ui.icon_path(item.icon) if not item.is_empty() else "",7)
		if item.is_empty(): label(left,["I","II","III","IV","V","Main","Off","Ranged"][i],x+6,y,86,92,45 if i<5 else 23,Color("#e5d8c8"))
		button(left,item.get("name",slot),x,y,98,93,open_slot.bind(slot)).name = "Equipment"+slot
	frame(right,43,0,634,460,"slot",11)
	var bag = ui.backpack_index
	label(right,"Trade an item" if trading else ("Backpack" if bag==0 else "Bag "+str(bag)),133,0,441,55,33)
	for i in range(5):
		var y = 64+i*73
		var worn = {} if i==0 else book.items.get(hero.equip.get(Equipment.BAG_SLOTS[i-1],""),{})
		var img = socket(right,76,y,70,"res://assets/backpack.png" if i==0 else ui.icon_path(worn.get("icon","inv_misc_bag_07")))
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
	var groups = book.class_kits.get(hero["class"],{"Shared":[]})
	if not groups.has(ui.spell_lane): ui.spell_lane = "Shared"
	tab(left,"Spellbook",116,99,240,79,ui.go.bind("Spells"),true)
	tab(left,"Talents",363,99,235,79,details)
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
		square(left,crop(spec_art,3,1,i-1) if i>0 and raw.has(spec_art.to_lower()) else class_badge(crest),x+69,y+66,104)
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
	var grid = place(body,Control.new(),34,111,w-68,height-210)
	var listing = func(): fill_book(grid,groups[ui.spell_lane])
	search(p,"Search abilities, keywords",29,y-65,w-83,listing)
	pic(p,"cog",w-43,y-63,60,53)
	button(p,"Preparation & class abilities",w-47,y-64,66,59,details)
	var heading = "General" if ui.spell_lane=="Shared" else ui.spell_lane
	label(body,heading,33,29,w-226,56,36,INK,true)
	var resource = Kit.resource(hero)+" "+str(Kit.state(hero).pool)+"/"+str(Kit.resource_max(hero)) if Kit.resource_max(hero)>0 else "Details"
	if hero.get("preparing",false): resource = "Finish prep"
	label(body,resource, w-189,31,154,52,22,INK)
	button(body,resource,w-192,23,162,65,finish_prep if hero.get("preparing",false) else details)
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
	var pool = spells_in_lane.filter(func(sp): return query=="" or (sp.name+" "+sp.description).findn(query)>=0)
	var span = 9 if wide else 12
	var pages = maxi(1,ceili(float(pool.size())/span))
	page = clampi(page,0,pages-1)
	var w = grid.size.x/3
	var h = grid.size.y/(3 if wide else 4)
	for i in range(mini(span,pool.size()-page*span)):
		var spell = pool[i+page*span]
		var x = (i%3)*w
		var y = (i/3)*h
		var known = book.ability_known(hero,spell.id)
		var ready = book.ability_ready(hero,spell.id)
		var icon = socket(grid,x if wide else x+w/2-35,y+(h-66)/2 if wide else y+1,66 if wide else 70,ui.spell_art(hero,spell))
		if not known: icon.modulate = Color("#85818b")
		if ready: icon.modulate = Color(1.32,1.22,1.1)
		var area = Rect2(x+73,y,w-77,h) if wide else Rect2(x+3,y+70,w-6,h-70)
		spell_caption(grid,spell.name,area)
		button(grid,spell.name,x,y,w,h,spell_info.bind(spell))
	if pool.is_empty(): label(grid,"No matching abilities",0,0,grid.size.x,100,26,INK)
	var y = grid.size.y+32
	label(grid,"Page %d / %d"%[page+1,pages],0,y,grid.size.x-155,56,25,INK)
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
	ui.heading(body,spell.name,ui.spell_lane if ui.spell_lane!="Shared" else "General")
	ui.text(body,ui.Rules.formula(spell.description,book.effective_stat(hero,hero.primary)),17,ui.CREAM)
	var reason = book.ability_lock(hero,spell.id)
	if reason!="": ui.text(body,reason,16,GOLD)
	elif not book.ability_known(hero,spell.id): ui.text(body,ui.training_label(hero,spell.id),16,GOLD)
	elif hero.get("preparing",false):
		var ready = book.ability_ready(hero,spell.id)
		ui.action(body,"Remove" if ready else "Prepare",func():
			popup.hide()
			ui.toggle_spell(hero,spell.id),true).disabled = not ready and hero.prepared.size()>=book.class_capacity(hero)
	elif book.ability_ready(hero,spell.id) and spell.school!="Passive":
		ui.dice_action(body,"Use ability",func():
			popup.hide()
			await ui.use_prepared(hero,spell),true)
		ui.pin_button(body,hero,"spell:"+spell.id)
		body.get_child(-1).pressed.connect(popup.hide)
	else: ui.text(body,"Passive" if spell.school=="Passive" else "Rest to prepare this ability.",17,GOLD)
	ui.action(body,"Close",popup.hide)
	popup.popup_hide.connect(popup.queue_free)
	popup.popup_centered(Vector2i(minf(460,ui.size.x-28),minf(380,ui.size.y-30)))

func zone():
	header()
	tab(left,"Quest Log",116,88,241,62,ui.go.bind("Log"),true)
	tab(left,"World Map",362,88,237,62,ui.go.bind("World"))
	var id = ui.zone_id
	var npcs = book.zone_data(id).get("npcs",[])
	var map = frame(left,50,151,620,382,"map",14)
	var view = place(map,Control.new(),15,15,590,352)
	view.set_meta("pane_map",true)
	var key = ui.local_map_name(id)
	if key!="": ui.show_map(view,key,npcs)
	else:
		var continent = int(book.zones[id].continent)
		ui.show_map(view,ui.regional_map(continent),[],[],Callable(),ui.region_focus(continent,id))
	tab(map,ui.zone_name(id),133,12,354,51,details)
	if view.get_child_count():
		var chart = view.get_child(0)
		tab(map,"+",541,14,61,58,func(): chart.change_zoom(1.3,chart.size*.5))
		tab(map,"−",541,74,61,58,func(): chart.change_zoom(1.0/1.3,chart.size*.5))
		tab(map,"Fit",541,134,61,58,chart.fit_map)
	frame(right,40,10,640,519,"slot",11)
	mask(pic(right,"scroll",49,-4,97,97),"if(distance(UV,vec2(.5))>.49) discard;")
	button(right,"Zone details & active quests",49,-4,97,97,details)
	var view_list = place(right,ScrollContainer.new(),64,98,593,413)
	view_list.mouse_filter = Control.MOUSE_FILTER_STOP
	view_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var rows = ui.column(view_list,3)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var update = func(): fill_zone(rows,npcs)
	search(right,"Search NPCs in "+ui.zone_name(id),151,29,424,update)
	pic(right,"filter",589,29,64,54).modulate = Color(1.35,1.28,.55) if filter else Color.WHITE
	button(right,"Toggle quest contacts",582,23,76,68,func():
		filter = not filter
		ui.refresh())
	update.call()

func fill_zone(rows,npcs):
	ui.clear_group(rows)
	var contacts = []
	for npc in npcs:
		if npc.name.begins_with("[DND]") or npc.name.begins_with("[PH]"): continue
		if not ui.visible_contact(npc) or (query!="" and (npc.name+" "+npc.role).findn(query)<0): continue
		var status = ui.contact_quest_marker(npc)
		if filter and status=="": continue
		contacts.append([npc,status])
	contacts.sort_custom(func(a,b): return ["?","silver","!",""].find(a[1])<["?","silver","!",""].find(b[1]))
	for pair in contacts:
		var npc = pair[0]
		var status = pair[1]
		var row = Control.new()
		rows.add_child(row)
		row.custom_minimum_size = Vector2(550,79)
		frame(row,0,0,559,79,"slot",6,Color("#381440") if status=="?" else Color("#301b14"))
		label(row,"?" if status=="silver" else status,8,5,58,69,41,Color.SILVER if status=="silver" else GOLD)
		var role = npc.role if npc.role!="" else ("Quest giver" if status!="" else "Contact")
		var icon = "inv_misc_coin_01" if "Vendor" in role else "inv_misc_book_09" if "Trainer" in role else "inv_misc_note_01"
		socket(row,67,5,69,ui.icon_path(icon))
		label(row,npc.name,153,5,355,38,27).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label(row,role,153,40,355,32,21,GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label(row,"›",510,5,39,66,42,GOLD)
		button(row,npc.name,0,0,559,79,ui.open_contact.bind(npc)).mouse_filter = Control.MOUSE_FILTER_PASS
	if contacts.is_empty(): ui.text(rows,"No matching contacts. Try another name or clear the filter.",24,GOLD)
	ui.allow_content_drag(rows)

