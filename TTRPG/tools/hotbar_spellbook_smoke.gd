extends SceneTree

var hub
var failed := false

func _initialize():
	run.call_deferred()

func check(ok, message):
	if not ok:
		failed = true
		push_error(message)

func settle():
	for i in range(4): await process_frame

func has_button(title):
	for b in hub.surface.find_children("*","Button",true,false):
		if b.accessibility_name==title: return true
	return false

func run():
	root.size = Vector2i(390,844)
	hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	var book = hub.book
	book.party.clear()
	for job in book.class_kits:
		var groups = book.spellbook_groups({"class":job})
		check(groups.Shared.is_empty(),"General contains class spells")
		for spell in book.class_kits[job].Shared:
			var count = 0
			for lane in groups:
				if spell in groups[lane]: count+=1
			check(count==0 if spell.get("manual_origin",false) else count==1 and book.ability_tier({"class":job},spell.id)==0,job+" "+spell.name)
	check(book.spellbook_groups({"class":"Mage"}).Fire[0].id=="fireball","Fireball tab")
	var race = book.origins.Alliance.filter(func(r): return r[0]=="Dwarf")[0]
	await book.create_hero("Test","Alliance",race,book.origins.classes[0],{"Strength":3,"Agility":2,"Spirit":0,"Intellect":0},"9")
	var hero = book.hero()
	var teacher = book.zone_data("9").npcs.filter(func(n): return book.trainer_for(hero,n))[0]
	hero.coin = book.ability_cost(hero,"charge")
	check(book.learn_ability("charge",teacher,"9"),"Purchase Charge")
	hero.preparing = true
	check(book.toggle_prepared(hero,"charge"),"Prepare Charge")
	book.rules.throw_faces = func(side,n):
		var rolls = []
		rolls.resize(n)
		rolls.fill(side-1)
		return rolls
	hero.preparing = true
	book.receive(hero.bag,"117",23)
	hero.shortcuts = ["spell:charge","item:117"]
	hub.go("Party")
	await settle()
	var qty = hub.panes.item_quantity("117")
	check(qty>20 and hub.surface.find_child("Quantity",true,false).text==str(qty),"Multi-stack count")
	var charge = hub.surface.find_child("Shortcut0",true,false)
	charge.mouse_entered.emit()
	await create_timer(.4).timeout
	check(hub.surface.find_child("HotbarTooltip",true,false)!=null,"Missing hover tooltip")
	charge.mouse_exited.emit()
	var item = hub.surface.find_child("Shortcut1",true,false)
	item.button_down.emit()
	await create_timer(.6).timeout
	item.button_up.emit()
	item.pressed.emit()
	await settle()
	check(hub.panes.item_quantity("117")==qty and hub.surface.find_child("HotbarTooltip",true,false)!=null,"Hold should inspect without consuming")
	hub.panes.hide_shortcut()
	book.save()
	var count_before = book.actions_for(hero).size()
	charge.button_down.emit()
	charge.button_up.emit()
	charge.pressed.emit()
	await settle()
	check(book.roll_log.size()>0 and book.roll_log.front().text.contains("Charge"),"Failed to cast Charge while preparing")
	check(book.item_price(35000)=="3\ue810  50\ue811  0\ue812","Three currency icons")
	check(book.actions_for(hero).size()==count_before+1 and hero.kit.pool==3,"Charge undo checkpoint")
	var original_hp = hero.hp
	hero.hp = 1
	book.save()
	await hub.use_supply_at(hero.bag.find_custom(func(s):return s.id=="117"))
	await settle()
	check(hero.hp>1 and hub.panes.item_quantity("117")==qty-1,"Last ration consumed")
	var funds = hero.coin
	hero.coin += 11
	book.save()
	hub.refresh()
	await settle()
	for i in range(4):
		var undo = hub.surface.find_child("UndoAction",true,false)
		check(not undo.disabled,"Undo available")
		undo.pressed.emit()
		await settle()
		if i==0: check(hero.coin==funds and hero.hp>1,"Undo currency separately")
		if i==1: check(hero.hp==1 and hub.panes.item_quantity("117")==qty,"Undo ration")
		if i==2: check(hero.hp==original_hp and hero.kit.pool==3,"Undo health independently")
	check(hero.kit.pool==0 and book.actions_for(hero).size()==count_before,"Undo Charge")
	var initial_stat = hero.stats.Strength
	hero.stats.Strength += 1
	book.save()
	var logs = book.roll_log.size()
	await hub.panes.roll_die()
	await settle()
	var key := InputEventKey.new()
	key.keycode = KEY_Z
	key.ctrl_pressed = true
	key.pressed = true
	hub._input(key)
	await settle()
	check(book.roll_log.size()==logs and hero.stats.Strength==initial_stat+1,"Undo roll independently")
	hub._input(key)
	await settle()
	check(hero.stats.Strength==initial_stat,"Ctrl-Z stat")
	var face_queue = [[1,6],[6,3],[2,1]]
	var fires = []
	var test_rules = book.Rules.new()
	test_rules.mode_override = 1
	test_rules.throw_faces = func(_side,_n): return face_queue.pop_front()
	test_rules.play_weapon_critical = func(events): fires.append(events)
	var crit = await test_rules.dice_roll(6,1,true,true,false,false,true)
	check(crit.total==14 and fires==[{0:1,1:6},{0:6},{1:1}],"All ones and kept maximums, including extra dice")
	check(hub.npc_face("Kaltunk").atlas!=null and hub.surface.find_child("UndoFrame",true,false).texture!=null,"Attached art loaded")
	hub.go("Spells")
	await settle()
	check(has_button("Stone Form") and not has_button("Charge"),"General racial list")
	var field = hub.surface.find_children("*","LineEdit",true,false)[0]
	field.text_changed.emit("Charge")
	await settle()
	check(has_button("Charge"),"Global search from General")
	hub.panes.choose_lane("Arms")
	await settle()
	check(has_button("Charge"),"Charge missing from Arms")
	field = hub.surface.find_children("*","LineEdit",true,false)[0]
	field.text_changed.emit("Stone Form")
	await settle()
	check(has_button("Stone Form"),"Racial missing from search")
	hero.equip.bag1="10683"
	hero.equip.main="25"
	book.receive(hero.bag,"117",2)
	hub.go("Pack")
	hub.backpack_index=1
	await settle()
	check(hub.surface.find_child("BagName",true,false).text==book.items["10683"].name,"Bag title")
	hub.surface.find_child("Equipmentmain",true,false).mouse_entered.emit()
	await create_timer(.3).timeout
	check(hub.has_node("ItemDetailsTooltip"),"Equipment hover")
	hub.bag_input.hide_tooltip_now()
	var idx = hero.bag.find_custom(func(stack):return stack.id=="117")
	hub.open_bag_actions(idx,Vector2(100,100))
	var menu = hub.get_node("BagActions")
	check(menu.get_item_text(1)=="Mark Active" and not menu.is_item_disabled(1),"Mark Active unavailable")
	menu.id_pressed.emit(menu.get_item_id(1))
	menu.hide()
	await settle()
	check(is_instance_valid(hub.panes.modal),"Assignment window did not open")
	hub.panes.set_slot("item:117",14)
	await settle()
	check(hero.shortcuts[14]=="item:117" and hero.bar_row==2,"Cannot place in third row")
	var before = hero.coin
	check(book.sell_stack_item(idx) and hero.coin==before+3,"One piece from a 25 copper pack of five sells for 3 copper")
	check(book.vendor_price(book.items["10683"])==26250,"Bag resale")
	var hammer = book.items["2361"]
	check(hammer.icon=="inv_hammer_15" and hub.item_art(hammer)!=null,"Hammer illustration and icon")
	for faction in ["Alliance","Horde"]:
		for ancestry in book.origins[faction]:
			check(hub.NPC_ART.has(hub.RACE_LEADERS.get(ancestry[0],"")),ancestry[0]+" leader")
	for speaker in hub.NPC_ART:
		check(hub.npc_face(speaker).atlas!=null,speaker)
	var variants = {}
	for base in book.GEAR_FINISHES:
		check(base not in ["17076","18608"],"Named model reused")
		for id in book.GEAR_FINISHES[base]:
			var gear = book.items[id]
			check(not variants.has(id) and gear.illustration==book.items[base].illustration,id)
			check(gear.subclass==book.items[base].subclass and gear["class"]==book.items[base]["class"],id)
			var parts = gear.finish.split(" ")
			check(gear.finish_model==base and hub.WOODS.has(parts[0]),id)
			check(parts.size()==1 if base=="11287" else parts.size()>=2 and hub.METALS.has(parts[1]),id)
			if parts.size()>2: check(hub.TRIM.has(parts[2]),id)
			variants[id] = true
	hub.go("Pack")
	await settle()
	for id in ["wa-torch","wa-lantern","37372","3386","2633","5632","20912","17184"]:
		var supply_item = book.items[id]
		var supply_texture = hub.item_art(supply_item)
		check(supply_texture!=null,"Supply art "+id)
		hub.bag_input.show_item_tooltip(supply_item,Vector2(30,100))
		await settle()
		var supply_picture = hub.get_node("ItemDetailsTooltip").find_child("ItemIllustration",true,false)
		check(supply_picture!=null and supply_picture.texture==supply_texture and (supply_picture.material!=null)==variants.has(id),"Inspect "+id)
		hub.bag_input.hide_tooltip_now()
		await settle()
	print("Verified ",variants.size()," finishes")
	for file in DirAccess.get_files_at("res://data"):
		if not file.begins_with("item-art-") or not file.ends_with(".bin"): continue
		var art_id = file.trim_prefix("item-art-").trim_suffix(".bin")
		check(book.items.get(art_id,{}).get("illustration")=="res://data/"+file,"Orphan art "+file)
	var original_class = hero["class"]
	hero.equip = {"main":"2131","off":"2092"}
	for job in book.class_kits:
		hero["class"] = job
		check(hub.panes.dual_wielding()==(job in ["Warrior","Death Knight","Hunter","Rogue","Bard","Primalist"]),job+" attack rows")
	hero["class"] = original_class
	hub.go("Party")
	await settle()
	check(has_button("Off-hand attack"),"No second attack")
	var second = hub.surface.find_child("OffhandIllustration",true,false)
	check(second!=null and second.texture==hub.item_art(book.items["2092"]),"Wrong off hand")
	await hub.panes.strike(true)
	check(hub.panes.totals.has("Off-hand attack") and book.items["2092"].name in book.roll_log.front().text,"Off-hand damage")
	hero.equip = {"main":"2131","ranged":"2504"}
	check(not hub.panes.dual_wielding(),"Separate ranged slot triggered an attack")
	hero.equip = {"main":"2131","off":"1166"}
	hub.go("Party")
	await settle()
	check(not has_button("Off-hand attack"),"Shield triggered an attack")
	check(hub.surface.find_child("ShieldIllustration",true,false).position.y<hub.surface.find_child("WeaponIllustration",true,false).position.y,"Shield row")
	for id in ["4496","828","2410","6182","7507","7508","5323","30857","15807","15808","2509","3041","24136","6078","2215","1166","876","3817","11287","5071","3661","4938","9513","9603","35","5393","25","36","2092","2131","2361","2490","2504","6176","12282","17076","18608","wa-crude-dagger","727","1817","766","5595","2195","2218","1383","8180","2446","7958"]:
		var model = hub.item_art(book.items[id])
		check(model!=null,id)
		var slot = book.Equipment.slots_for(book.items[id])[0]
		hero.equip = {slot:id}
		hub.go("Pack")
		await settle()
		var cell = hub.surface.find_child("EquippedIcon"+slot,true,false)
		var icon = hub.texture(hub.icon_path(book.items[id].icon))
		check(cell!=null and cell.get_node("SlotArt").texture==icon and cell.get_node("SlotArt").material==null,"Equipped icon "+id)
		var finish = null
		hub.bag_input.show_item_tooltip(book.items[id],Vector2(30,100))
		await settle()
		check(hub.get_node("ItemDetailsTooltip").find_child("ItemIllustration",true,false).texture==model,"Tooltip "+id)
		finish = hub.get_node("ItemDetailsTooltip").find_child("ItemIllustration",true,false).material
		check((finish!=null)==variants.has(id),"Tooltip finish "+id)
		hub.bag_input.hide_tooltip_now()
		hub.go("Party")
		await settle()
		if slot in book.Equipment.BAG_SLOTS or slot in book.Equipment.FLEX_SLOTS: continue
		var row = hub.surface.find_child("ShieldIllustration" if int(book.items[id].type)==14 else "WeaponIllustration",true,false)
		check(row!=null and row.texture==model,"Character "+id)
		check(row.material==finish,"Character finish "+id)
	check(hub.item_art(book.items["29919"])==null,"Unillustrated shield fallback")
	hero.equip = {}
	hero.equip.main = "2361"
	hub.go("Party")
	await settle()
	check(hub.surface.find_child("WeaponIllustration",true,false)!=null,"Equipped illustration missing")
	hub.bag_input.show_item_tooltip(hammer,Vector2(30,100))
	await settle()
	check(hub.get_node("ItemDetailsTooltip").find_child("ItemIllustration",true,false)!=null,"Tooltip illustration missing")
	hub.bag_input.hide_tooltip_now()
	book.receive(hero.bag,"2361",1)
	hub.inspect_bag_item(hero.bag.find_custom(func(stack):return stack.id=="2361"))
	await settle()
	check(hub.find_child("ItemIllustration",true,false)!=null,"Inspect illustration missing")
	print("Hotbar and spellbook checks ", "failed" if failed else "passed")
	quit(1 if failed else 0)
