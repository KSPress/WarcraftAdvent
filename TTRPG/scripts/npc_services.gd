extends RefCounted

const Equipment = preload("res://scripts/equipment_rules.gd")
const Kit = preload("res://scripts/class_kit.gd")
const GOLD = Color("#ffda80")
const WHITE = Color("#fff3dd")
const MUTED = Color("#c5b79f")
const RED = Color("#ff9479")
const TRADES = {
	"Alchemy":["trade_alchemy",6], "Blacksmithing":["trade_blacksmithing",4],
	"Cooking":["inv_misc_food_15",5], "Enchanting":["inv_enchant_disenchant",8],
	"Engineering":["trade_engineering",3], "First Aid":["inv_misc_bandage_01",7],
	"Fishing":["trade_fishing",9], "Herbalism":["trade_herbalism",-1],
	"Inscription":["trade_engraving",11], "Jewelcrafting":["inv_misc_gem_01",10],
	"Leatherworking":["inv_misc_leatherscrap_01",1], "Mining":["trade_mining",-1],
	"Riding":["ability_mount_ridinghorse",-1], "Skinning":["inv_misc_pelt_wolf_01",-1],
	"Tailoring":["trade_tailoring",2]
}
const SKILL = {"Mining":"Mining & Blacksmithing","Blacksmithing":"Mining & Blacksmithing",
	"Enchanting":"Enchanting & Inscription","Inscription":"Enchanting & Inscription",
	"Skinning":"Skinning & Leatherworking","Leatherworking":"Skinning & Leatherworking"}
var mode := ""
var selected := ""
var filter_index := 0
var page := 0
var recipes := {}
var ui
var book
var actor: Dictionary
var npc: Dictionary
var region: String
var compact := false
var icon_size := 52

func reset():
	mode = ""
	selected = ""
	filter_index = 0
	page = 0

func active() -> bool:
	return mode != ""

func portrait_path(host, person):
	# Map-only contacts and visiting merchants often have no voice record.
	# Keep their display model separate from voice playback and trainer rules.
	var model = str(person.get("voice_model","")).strip_edges().to_lower()
	if model.is_empty():
		model = host.book.npc_portraits.get(str(int(person.get("id",0))),"")
	var race = host.book.npc_race(person, host.zone_id, model)
	var gender = str(person.get("gender","")).to_lower()
	if gender.is_empty(): gender = "female" if model.ends_with("female") else "male"
	return host.portrait_path(race,gender)

func portrait(host, person):
	if host.NPC_ART.has(person.name): return host.npc_face(person.name)
	var path = portrait_path(host,person)
	return host.texture(path) if host.has_art(path) else host.panes.art("scroll")

func profession(person):
	for key in TRADES:
		if key in person.role: return key
	if "Cook" in person.role: return "Cooking"
	if "Enchanter" in person.role: return "Enchanting"
	return ""

func is_vendor(person: Dictionary) -> bool:
	return not person.get("shop",[]).is_empty() or "Vendor" in person.get("role","") or person.has("vendor_type")

func links(host, parent):
	ui = host
	book = ui.book
	var person = ui.contact
	if is_vendor(person):
		ui.action(parent,"Browse wares",open.bind("Merchant"),true,ui.icon_path("inv_misc_coin_01"))
	if book.hero().is_empty(): return
	if book.trainer_for(book.hero(), person):
		var lane = book.trainer_school(book.hero(),person,ui.zone_id)
		var button = ui.action(parent,"Train in "+lane,open.bind("Talents"),true)
		button.icon = school_icon(ui,book.hero(),lane)
	elif "Trainer" in person.role:
		var trade = profession(person)
		if trade != "":
			ui.action(parent,"Train in "+trade,open.bind("Profession"),true,ui.icon_path(TRADES[trade][0]))
		elif not book.class_training.trainers.has(str(int(person.id))):
			ui.action(parent,"Train with this expert",open.bind("Skills"),true)

func school_icon(host, member, lane):
	var job = member["class"]
	var lanes = host.book.SCHOOL_ART[job]
	var sheet = ("Rouge" if job=="Rogue" else job)+" Spec Icons"
	host.panes.load_art()
	return host.panes.crop(sheet,3,1,lanes.find(lane))

func open(next):
	reset()
	mode = next
	book.notice = ""
	ui.refresh()

func change_filter(index):
	filter_index = index
	page = 0
	selected = ""
	ui.refresh()

func turn(delta):
	page += delta
	selected = ""
	ui.refresh()

func merchant_rows():
	var rows = []
	if mode == "Merchant":
		var rank = book.standing(actor,book.merchant_faction(npc))
		for index in range(npc.get("shop",[]).size()):
			var offer = npc.shop[index]
			var id = offer[0]
			var row = goods(id,book.renown_price(int(offer[1]),rank),book.merchants.bundles.get(id,1),index)
			row.exchange = book.merchants.costs.get(offer[2],{})
			row.payment = book.payment_text(row.exchange)
			rows.append(row)
	else:
		var selling = mode == "Sell"
		var list = actor.get("bag" if selling else "buyback",[])
		for index in range(list.size()):
			var entry = list[index]
			if not book.items.has(entry.id): continue
			var price = book.sale_price(book.items[entry.id],npc) if selling else entry.price
			if price > 0: rows.append(goods(entry.id,price,entry.get("qty",1),index))
	return rows

func goods(id,price,qty,index):
	var item = book.items[id]
	return {"key":id+"-"+str(index),"id":id,"index":index,"item":item,"name":item.name,
		"price":int(price),"qty":int(qty),"icon":ui.icon_path(item.icon),"group":Equipment.catalog_group(item),
		"reason":"","description":purpose(item)}

func purpose(item):
	var effect = Equipment.supply_description(Equipment.supply(item))
	if effect != "": return effect
	if item.description != "": return item.description
	if item.get("collection",0)==5: return "Learn to add this mount to Collections."
	if item.get("collection",0)==2: return "Learn to add this companion to Collections."
	if Equipment.is_weapon(item): return "Equip to attack. Each maximum rolls again."
	if item.bag: return "Equip to expand your inventory."
	match Equipment.catalog_group(item):
		"Gear": return "Equip in a compatible slot on your character sheet."
		"Recipes": return "A crafting reference for "+", ".join(Equipment.catalog_types(item))+"."
		"Trade Goods","Reagents": return "Material for crafting or a spell that calls for it."
		"Quest Items": return "Keep for a quest objective or hand-in."
	return ""

func lesson(key,title,price,icon,description,reason,known=false):
	return {"key":key,"name":title,"price":int(price),"icon":icon,"description":description,
		"reason":"Already learned" if known else reason,"known":known,"qty":1}

func class_rows(lane):
	var entries = []
	for group in book.class_kits[actor["class"]]:
		for spell in book.class_kits[actor["class"]][group]:
			var id = book.reward_item_key(spell.id)
			var basic = book.is_origin_basic(actor,id)
			if group=="Shared":
				if not actor.has("class_origin") and spell.get("manual_origin",false): continue
			elif group!=lane and not basic: continue
			var row = lesson(id,spell.name,book.ability_cost(actor,id),ui.spell_art(actor,spell),
				spell.description,book.training_problem(actor,id,npc,region),book.ability_known(actor,id))
			row.subtitle = "Basic toolkit" if group=="Shared" or basic else lane+"  ·  "+str(book.ability_tier(actor,id))+" class points"
			entries.append(row)
	return entries

func recipe_list(trade):
	if recipes.has(trade): return recipes[trade]
	var entries = []
	var category = TRADES[trade][1]
	if category >= 0:
		for id in book.items:
			var item = book.items[id]
			if item.get("class") != 9 or item.subclass != category or item.buy <= 0: continue
			for line in item.get("requirements",[]):
				if line.begins_with(trade+" "):
					var level = int(line.trim_prefix(trade+" "))
					if level > 0: entries.append([level,id])
					break
	entries.sort_custom(func(a,b): return a[0] < b[0])
	recipes[trade] = entries
	return entries

func profession_rows(trade):
	var entries = []
	var skill = SKILL.get(trade,trade)
	var current = int(actor.get("skill_ranks",{}).get(skill,0))
	for i in range(3):
		var title = ["Apprentice ","Journeyman ","Expert "][i]+trade
		var reason = "Requires "+trade+" "+str(i) if current < i else ""
		var row = lesson("rank"+str(i+1),title,[10,50,100][i],ui.icon_path(TRADES[trade][0]),
			"Train "+skill+" to rank "+str(i+1)+".",reason,current>i)
		row.rank = i+1
		row.skill = skill
		row.subtitle = "Rank "+str(i+1)+" of 3"
		entries.append(row)
	for pair in recipe_list(trade):
		var id = pair[1]
		var item = book.items[id]
		var rank = clampi(ceili(pair[0]/150.0),1,3)
		var need = trade+" "+str(rank)
		var row = lesson(id,item.name.split(": ")[-1],item.buy,ui.icon_path(item.icon),
			"Learn "+item.name+" for tabletop crafting.", "Requires "+need if current < rank else "",
			id in actor.get("learned_recipes",[]))
		row.subtitle = need
		entries.append(row)
	return entries

func skill_rows():
	var entries = []
	for id in book.seed_items:
		var item = book.items.get(id,{})
		if item.get("category") != "Skill": continue
		var need = item.stat+" "+str(int(item.statReq))
		var row = lesson(id,item.name,int(item.statReq)*10000,ui.icon_path(item.icon),
			item.description,"Requires "+need if book.effective_stat(actor,item.stat)<item.statReq else "",
			actor.bag.any(func(stack): return stack.id == id))
		row.subtitle = need
		entries.append(row)
	return entries

func coins(parent,amount):
	var line = ui.row(parent,2)
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(3):
		var number = [amount/10000,amount/100%100,amount%100][i]
		if number == 0 and (amount or i != 2): continue
		var label = ui.text(line,str(number),13 if compact else 16,WHITE)
		label.add_theme_font_override("font",ui.reading_font)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.picture(line,"res://assets/ui/coin-"+["gold","silver","copper"][i]+".png",Vector2.ONE*(13 if compact else 16))

func framed(parent,fill,edge,pad=5):
	var panel = PanelContainer.new()
	parent.add_child(panel)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",ui.box(Color(fill),Color(edge),5,2,pad))
	return panel

func entry_card(parent,entry,merchant):
	var chosen = selected == entry.key
	var blocked = entry.reason != "" or (mode!="Sell" and entry.price > actor.get("coin",0))
	var panel = framed(parent,"#491513" if chosen else "#271410" if blocked and not merchant and not entry.known else "#100e0eea","#eab760" if chosen else "#423831",5)
	panel.custom_minimum_size.y = maxi(65,icon_size+23)
	var line = ui.row(panel,5 if compact else 9)
	var icon = framed(line,"#060608",ui.item_color(entry.item,true) if merchant else "#938069",2)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var path = entry.icon if ui.has_art(entry.icon) else ui.icon_path("inv_misc_book_09")
	var tile = ui.picture(icon,path,Vector2.ONE*icon_size)
	if not merchant and blocked: tile.modulate = Color("#949494")
	if entry.qty > 1:
		var qty = ui.text(icon,str(entry.qty),15,Color.WHITE)
		qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		qty.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		qty.add_theme_constant_override("outline_size",5)
		qty.add_theme_color_override("font_outline_color",Color.BLACK)
	var body = ui.column(line,3)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	var label = ui.text(body,entry.name,14 if compact else 17,WHITE if merchant else GOLD)
	label.max_lines_visible = 2
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if merchant:
		if entry.price or not entry.get("payment",""): coins(body,entry.price)
		if entry.get("payment",""):
			var payment = ui.text(body,entry.payment,12 if compact else 14,GOLD)
			payment.max_lines_visible = 2
			payment.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	else:
		var reason = entry.reason if entry.reason else entry.subtitle
		ui.text(body,reason,13 if compact else 14,RED if entry.reason and not entry.known else MUTED)
		if entry.price > 0 and (mode == "Talents" or not entry.known):
			var cost = ui.column(line,0)
			cost.size_flags_horizontal = Control.SIZE_SHRINK_END
			cost.alignment = BoxContainer.ALIGNMENT_CENTER
			coins(cost,entry.price)
	var button = Button.new()
	panel.add_child(button)
	button.name = "Offer"
	button.accessibility_name = entry.name
	button.flat = true
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover",ui.box(Color("#e89f3a17"),GOLD,4,1,0))
	button.add_theme_stylebox_override("pressed",ui.box(Color("#00000055"),GOLD,4,1,0))
	if merchant:
		ui.bag_input.register_reward(button,inspection_item(entry),pick.bind(entry.key))
		button.mouse_entered.connect(inspect.bind(entry,button))
		button.mouse_exited.connect(ui.bag_input.hide_tooltip)
		button.tree_exiting.connect(ui.bag_input.hide_tooltip)
	else:
		button.pressed.connect(pick.bind(entry.key))
		button.tooltip_text = entry.description

func inspection_item(entry):
	var copy = entry.item.duplicate()
	copy.shop_id = npc.id
	if entry.has("exchange"):
		copy.offer_price = entry.price
		copy.offer_payment = entry.payment
	if copy.description == "" and Equipment.supply(copy).is_empty() and not copy.bag and not copy.get("collection",0): copy.description = entry.description
	return copy

func inspect(entry,button):
	ui.bag_input.show_item_tooltip(inspection_item(entry),button.get_global_rect().end)

func pick(key):
	selected = key if selected != key else ""
	book.notice = ""
	ui.refresh(true)

func problem(entry):
	if actor.is_empty(): return "Choose a character first."
	if book.location != region: return "Travel to "+ui.zone_name(region)+" first."
	if entry.reason: return entry.reason
	if mode == "Merchant":
		var gate = book.merchant_requirement(actor,npc)
		if gate: return gate
		var missing = book.payment_problem(actor,entry.exchange)
		if missing: return missing
	if mode == "Merchant" and entry.item.get("reputation",[]):
		var rep = entry.item.reputation
		if actor.get("reputation",{}).get(rep[0],3) < Equipment.REPUTATION_RANKS.find(rep[1]): return "Requires "+rep[1]+" with "+rep[0]+"."
	if mode != "Sell" and actor.coin < entry.price: return "Not enough coin."
	if mode in ["Profession","Skills","Talents"] and book.encounter: return "Train outside an encounter."
	return ""

func transact(entry):
	if ui.layout_pending or not active() or ui.contact != npc or book.hero() != actor or selected != entry.key: return
	if not problem(entry).is_empty(): return
	var success = false
	match mode:
		"Merchant": success = book.buy(npc,entry.index)
		"Sell": success = book.sell_stack_item(entry.index,npc)
		"Buyback": success = book.repurchase(entry.index)
		"Talents": success = book.learn_ability(entry.key,npc,region)
		"Skills": success = book.add_library_item(actor,entry.key,true,true)
		"Profession":
			if entry.has("rank"):
				if not actor.has("skill_ranks"): actor.skill_ranks = {}
				if int(actor.skill_ranks.get(entry.skill,0))+1 != entry.rank: return
				actor.skill_ranks[entry.skill] = entry.rank
			else:
				if not actor.has("learned_recipes"): actor.learned_recipes = []
				if entry.key in actor.learned_recipes: return
				actor.learned_recipes.append(entry.key)
			actor.coin -= entry.price
			book.save()
			success = true
	if success:
		book.notice = {"Merchant":"Bought ","Sell":"Sold ","Buyback":"Recovered "}.get(mode,"Learned ")+entry.name+"."
		selected = ""
	ui.refresh(true)

func render(host,parent):
	ui = host
	book = ui.book
	actor = book.hero()
	npc = ui.contact
	region = ui.zone_id
	compact = ui.size.x < 540 or ui.short_window
	var merchant = mode in ["Merchant","Buyback","Sell"]
	icon_size = 38 if compact else 52
	if merchant and ui.size.y > 730: icon_size = 48 if compact else 60
	var bar = ui.row(parent,6)
	var entries = []
	var filters = ["All items","Affordable","Usable"] if merchant else ["All lessons","Available","Locked","Learned"]
	var title = mode
	var lane = ""
	if merchant:
		entries = merchant_rows()
		var faction = book.merchant_faction(npc)
		if mode == "Merchant" and faction:
			var rank = book.standing(actor,faction)
			var change = book.renown_price(100,rank)-100
			var rate = "%+d%%" % change if change else "Base prices"
			title = faction+"\n"+Equipment.REPUTATION_RANKS[rank]+" · "+rate
		if entries.any(func(entry): return entry.item.get("roleplay",false)):
			filters.append("Roleplay")
		for entry in entries:
			if not entry.group in filters: filters.append(entry.group)
	elif mode == "Talents":
		lane = book.trainer_school(actor,npc,region)
		if lane == "":
			ui.text(parent,"Visit a trainer for your class.")
			return
		render_talents(parent,bar,lane)
		return
	elif mode == "Profession":
		title = profession(npc)
		ui.picture(bar,ui.icon_path(TRADES[title][0]),Vector2.ONE*38)
		entries = profession_rows(title)
	else:
		entries = skill_rows()
	var heading = ui.text(bar,title,16 if compact else 20,GOLD)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	filter_index = clampi(filter_index,0,filters.size()-1)
	var picker = ui.select_option(bar,filters,filter_index,change_filter)
	picker.custom_minimum_size = Vector2(123,38)
	picker.clip_text = true
	picker.add_theme_stylebox_override("normal",ui.box(Color("#100f11"),Color("#766958"),5,2,8))
	picker.add_theme_color_override("font_color",WHITE)
	if filter_index:
		var choice = filters[filter_index]
		entries = entries.filter(func(entry):
			match choice:
				"Affordable","Available": return problem(entry).is_empty()
				"Roleplay": return entry.item.get("roleplay",false)
				"Usable": return actor and book.item_gate(actor,entry.item).is_empty() and Equipment.restriction(actor,entry.item).is_empty()
				"Learned": return entry.known
				"Locked": return not entry.known and not problem(entry).is_empty()
				_: return entry.group == choice
		)
	var panel = framed(parent,"#0b0a0cef","#61534a",3)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var view = ScrollContainer.new()
	panel.add_child(view)
	ui.scroll = view
	view.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	view.add_theme_constant_override("scroll_deadzone",10)
	var grid = GridContainer.new()
	if merchant: grid.name = "MerchantGrid"
	view.add_child(grid)
	grid.columns = 2 if merchant and ui.size.x >= 355 else 1
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",4)
	var limit = 10 if merchant else 8
	var pages = maxi(1,ceili(float(entries.size())/limit))
	page = clampi(page,0,pages-1)
	var current = {}
	for entry in entries.slice(page*limit,(page+1)*limit):
		entry_card(grid,entry,merchant)
		if selected == entry.key: current = entry
	if entries.is_empty():
		var empty_text = "No items to buy back." if mode=="Buyback" else "No matching offers."
		if mode=="Merchant" and npc.get("shop",[]).is_empty(): empty_text = "No wares available."
		ui.text(grid,empty_text,15,MUTED)
	if merchant and grid.columns == 2 and not entries.is_empty():
		for i in range(entries.size()-page*limit,limit):
			var empty = framed(grid,"#101011","#252221",4)
			empty.custom_minimum_size.y = maxi(65,icon_size+23)
			var slot = framed(empty,"#09090b","#342d26",0)
			slot.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			slot.custom_minimum_size = Vector2.ONE*(icon_size+8)
	if ui.zone_scroll: view.set_deferred("scroll_vertical",ui.zone_scroll)
	ui.zone_scroll = 0
	ui.allow_content_drag(grid)
	if current:
		var detail = ui.column(framed(parent,"#171214","#886839",6),3)
		var summary = ui.row(detail,6)
		if merchant and ui.item_art(current.item):
			var art = ui.picture(summary,"",Vector2(88,49))
			art.texture = ui.item_art(current.item)
			ui.style_item_art(art,current.item)
		var info = ui.column(summary,2)
		ui.text(info,current.name,15,GOLD).max_lines_visible = 2
		if current.get("payment",""): ui.text(info,current.payment,13,GOLD)
		var explanation = ui.text(info,current.description,13,WHITE)
		explanation.max_lines_visible = 3 if not ui.short_window else 1
		explanation.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if merchant:
			var info_button = ui.action(summary,"Info",func():
				if is_instance_valid(ui.bag_input.tooltip): ui.bag_input.hide_tooltip_now()
				else: inspect(current,summary))
			info_button.accessibility_name = "Inspect "+current.name
		if problem(current): ui.text(detail,problem(current),13,RED)
	var foot = ui.row(parent,3 if compact else 6)
	var wallet = ui.column(foot,0)
	wallet.alignment = BoxContainer.ALIGNMENT_CENTER
	coins(wallet,int(actor.get("coin",0)))
	if pages>1:
		var previous = ui.action(foot,"‹",turn.bind(-1))
		previous.custom_minimum_size.x = 36
		previous.accessibility_name = "Previous page"
		previous.disabled = page==0
		ui.text(foot,"%d/%d"%[page+1,pages],13,MUTED).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var next = ui.action(foot,"›",turn.bind(1))
		next.custom_minimum_size.x = 36
		next.accessibility_name = "Next page"
		next.disabled = page+1==pages
	var verb = {"Merchant":"Buy","Sell":"Sell","Buyback":"Buy back"}.get(mode,"Train")
	var confirm = ui.action(foot,verb,transact.bind(current))
	confirm.name = "ConfirmOffer"
	confirm.custom_minimum_size.x = 64 if compact else 95
	confirm.disabled = current.is_empty() or not problem(current).is_empty()
	if not confirm.disabled: ui.crimson(confirm)
	if merchant:
		var tabs = ui.row(parent,3)
		for name in ["Merchant","Buyback","Sell"]:
			var tab = ui.action(tabs,name,open.bind(name),mode==name)
			tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if npc.start or npc.end or "Trainer" in npc.role or region!=book.location:
			ui.action(tabs,"Talk",ui.leave_dialogue)

func render_talents(parent,bar,lane):
	var badge = ui.picture(bar,"",Vector2.ONE*36)
	badge.texture = school_icon(ui,actor,lane)
	badge.name = "Specialization"
	var points = book.class_stat_total(actor)
	var title = ui.text(bar,lane+" · "+str(points)+" class points",14,GOLD)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if Kit.state(actor).spec != lane:
		var switch = ui.action(bar,"Specialize",ui.set_specialty.bind(actor,lane))
		switch.disabled = region!=book.location or not book.encounter.is_empty() or points<5
		switch.tooltip_text = "Specialize in "+lane+" at 5 combined class points"
	var basic = ui.row(parent,4)
	var label = ui.text(basic,"Basic toolkit",13,WHITE)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var current = {}
	for entry in class_rows(lane):
		if entry.key==selected: current = entry
		if book.ability_group(actor,entry.key)!="Shared" and not book.is_origin_basic(actor,entry.key): continue
		var button = Button.new()
		button.custom_minimum_size = Vector2.ONE*37
		button.icon = ui.texture(entry.icon)
		button.expand_icon = true
		button.tooltip_text = entry.name+" · 1 silver"
		button.accessibility_name = entry.name
		button.pressed.connect(pick.bind(entry.key))
		for style in ["normal","hover","pressed"]:
			button.add_theme_stylebox_override(style,ui.box(Color("#121014"),GOLD if entry.known or entry.key==selected or style=="hover" else MUTED,4,2,3))
		basic.add_child(button)
	var view = ScrollContainer.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(view)
	ui.scroll = view
	var tree = preload("res://scripts/talent_tree.gd").new()
	view.add_child(tree)
	tree.configure(ui,actor,selected,pick)
	if ui.zone_scroll: view.set_deferred("scroll_vertical",ui.zone_scroll)
	ui.zone_scroll = 0
	if selected and not current:
		var group = book.ability_group(actor,selected)
		for spell in book.class_kits[actor["class"]].get(group,[]):
			if selected==spell.id:
				current = lesson(selected,spell.name,book.ability_cost(actor,selected),ui.spell_art(actor,spell),
					spell.description,book.training_problem(actor,selected,npc,region),book.ability_known(actor,selected))
	var detail = ui.column(framed(parent,"#121019","#796244",5),2)
	if current:
		var line = ui.row(detail,4)
		var tier = book.ability_tier(actor,selected)
		var kind = "Keystone" if tier==5 else "Capstone" if tier==15 else ""
		var info = ui.text(line,current.name+(" · "+str(tier)+" pts" if tier else ""),15,GOLD)
		if kind: ui.text(detail,kind+" · "+book.ability_group(actor,selected),13,GOLD)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if not current.known: coins(line,current.price)
		ui.text(detail,current.description,13,WHITE)
		if problem(current): ui.text(detail,problem(current),13,GOLD if current.known else RED)
	else:
		ui.text(detail,"Keystone at 5 · Capstone at 15. Follow arrows to branch into another school. Visit its trainer to learn.",13,WHITE)
	var foot = ui.row(parent,4)
	var wallet = ui.column(foot,0)
	wallet.alignment = BoxContainer.ALIGNMENT_CENTER
	coins(wallet,int(actor.coin))
	var confirm = ui.action(foot,"Train",transact.bind(current))
	confirm.name = "ConfirmOffer"
	confirm.disabled = current.is_empty() or not problem(current).is_empty()
	if not confirm.disabled: ui.crimson(confirm)
