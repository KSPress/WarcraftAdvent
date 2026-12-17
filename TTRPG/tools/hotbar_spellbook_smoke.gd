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
			check(count==1 and book.ability_tier({"class":job},spell.id)==0,job+" "+spell.name)
	check(book.spellbook_groups({"class":"Mage"}).Fire[0].id=="fireball","Fireball tab")
	var race = book.origins.Alliance.filter(func(r): return r[0]=="Dwarf")[0]
	await book.create_hero("Test","Alliance",race,book.origins.classes[0],{"Strength":3,"Agility":2,"Spirit":0,"Intellect":0},"9")
	var hero = book.hero()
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
	charge.button_down.emit()
	charge.button_up.emit()
	charge.pressed.emit()
	await settle()
	check(book.roll_log.size()>0 and book.roll_log.front().text.contains("Charge"),"Failed to cast Charge while preparing")
	check(book.item_price(35000)=="3\ue810  50\ue811  0\ue812","Three currency icons")
	check(book.actions_for(hero).size()==1 and hero.kit.pool==3,"Charge undo checkpoint")
	var saved_bag = hero.bag
	hero.bag = [{"id":"117","qty":1,"slot":0}]
	hero.hp = 1
	await hub.use_supply_at(0)
	await settle()
	check(hero.hp>1 and hero.bag.is_empty() and hero.shortcuts[1]=="","Last ration consumed")
	var funds = hero.coin
	hero.coin += 11
	for title in ["Tough Jerky","Charge"]:
		var undo = hub.surface.find_child("UndoAction",true,false)
		check(not undo.disabled and undo.tooltip_text.contains(title),"Undo "+title)
		undo.pressed.emit()
		await settle()
		check(hero.bag.size()==1 and hero.bag[0].qty==1 and hero.shortcuts[1]=="item:117","Refund and restore shortcut")
		check(hero.hp==1 and hero.coin==funds+11,"Preserve unrelated changes")
	check(hero.kit.pool==0 and hub.surface.find_child("UndoAction",true,false).disabled,"Undo charge and empty history")
	hero.bag = saved_bag
	hero.coin = funds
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
	check(book.sell_stack_item(idx) and hero.coin==before+18,"25 copper purchase must sell for 18 copper")
	check(book.vendor_price(book.items["10683"])==26250,"Bag resale")
	var hammer = book.items["2361"]
	check(hammer.icon=="inv_hammer_15" and hub.item_art(hammer)!=null,"Hammer illustration and icon")
	check(hub.item_art(book.items["25"])==null,"Unillustrated weapon fallback")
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
