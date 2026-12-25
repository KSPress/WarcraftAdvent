extends SceneTree

var ui
var book
var failed = false

func _initialize():
	run.call_deferred()

func check(ok, what):
	if not ok:
		failed = true
		push_error(what)

func settle():
	for i in range(6): await process_frame

func run():
	root.position = Vector2i(-10000,-10000)
	root.size = Vector2i(390,844)
	ui = preload("res://hub.tscn").instantiate()
	root.add_child(ui)
	await settle()
	book = ui.book
	book.party.clear()
	await book.create_hero("Maren","Alliance",book.origins.Alliance[0],book.origins.classes[0],{"Strength":6,"Agility":5,"Intellect":6,"Spirit":5},"1")
	book.hero()["class"] = "Warrior"
	book.location = "1637"
	ui.open_zone("1637")
	await settle()
	var map = ui.find_child("InteractiveMap",true,false)
	var total = map.pins.size()
	check(total>=265,"Orgrimmar should retain its non-PvP services")
	check(not map.pins.any(func(p): return "Battlemaster" in p.contact.role or p.contact.name=="Spirit Healer"),"Excluded city pin")
	check(map.pins.any(func(p): return p.contact.name=="Sorek"),"Warrior trainer missing")
	check(map.pins.all(func(p): return ui.MapRoles.job(ui,p.contact) in ["","Warrior"]),"Off-class pin")
	var field = ui.find_children("*","LineEdit",true,false).filter(func(f): return f.placeholder_text.begins_with("Search NPCs"))[0]
	field.text_changed.emit("Shaman Trainer")
	check(map.pins.is_empty(),"Search must not add off-class pins")
	check(ui.find_children("*","Button",true,false).any(func(b):return b.tooltip_text=="Kardris Dreamseeker"),"Shaman missing from list")
	field.text_changed.emit("")
	var cluster = map.groups_at_view().filter(func(g): return g.people.size()>1)[0]
	map._activate(cluster.point)
	await settle()
	var nearby = ui.get_node("NearbyContacts")
	check(nearby.visible and nearby.size.y<=root.size.y,"Cluster selection")
	var choices = nearby.find_children("*","Button",true,false).filter(func(b): return b.text!="Close")
	check(choices.size()>1 and choices.all(func(b): return b.icon!=null and b.icon_alignment==HORIZONTAL_ALIGNMENT_LEFT),"Nearby portraits")
	nearby.hide()
	var radius = map.marker_radius()
	map.change_zoom(4,map.size/2)
	check(map.marker_radius()>radius,"Marker scaling")
	var normal_size = map.size
	field.text_changed.emit("Sorek")
	for expanded in [true,false]:
		ui.find_child("ToggleNpcList",true,false).pressed.emit()
		await settle()
		map = ui.find_child("InteractiveMap",true,false)
		check(ui.find_child("NpcList",true,false).visible!=expanded,"List visibility")
		check((map.size.y>normal_size.y)==expanded,"Map height")
		check(map.zoom==4 and map.pins.size()>0 and map.pins.all(func(p):return p.contact.name=="Sorek"),"Keep zoom and search")
	field = ui.find_children("*","LineEdit",true,false).filter(func(f): return f.placeholder_text.begins_with("Search NPCs"))[0]
	field.text_changed.emit("")
	ui.find_child("MapFilterButton",true,false).pressed.emit()
	await settle()
	var popup = ui.get_node("MapFilters")
	check(popup.size.y<=root.size.y,"Filters fit phone")
	for group in ["General goods","Innkeepers","Class trainers","Armor & repairs"]:
		check(map.pins.any(func(p): return p.group==group and p.icon!=null),"Missing "+group)
		for item in popup.find_children("*","CheckBox",true,false):
			if item.text==group: item.button_pressed=false
		check(not map.pins.any(func(p): return p.group==group),"Still visible "+group)
	for preset in ["Quests","All"]:
		for button in popup.find_children("*","Button",true,false):
			if button.text==preset: button.pressed.emit()
		if preset=="Quests": check(map.pins.size()>0 and map.pins.all(func(p): return p.marker!=""),"Quest filter")
	check(map.pins.size()==total and map.zoom==4,"Restore all without losing zoom")
	popup.hide()
	for id in ui.WorldAtlas.STARTERS:
		var region = ui.WorldAtlas.region(id)
		book.location = region
		ui.open_zone(region)
		await settle()
		map = ui.find_child("InteractiveMap",true,false)
		var rect = map.map_rect()
		map._activate(rect.position + rect.size * ui.WorldAtlas.STARTERS[id][1])
		await settle()
		check(ui.zone_id==id and book.location==region,"Browse "+id+" without travel")
		map = ui.find_child("InteractiveMap",true,false)
		check((map.map_texture is AtlasTexture)==(id in ui.WorldAtlas.INSETS),"Wrong artwork "+id)
		check(not map.pins.any(func(p):return p.contact.name=="Warlock Trainer"),"Generic Warlock pin "+id)
		check(map.pins.size()>5 and map.pins.all(func(p):return Rect2(0,0,1.001,1.001).has_point(p.uv)),"Starter pins "+id)
		ui.find_child("ParentMap",true,false).pressed.emit()
		await settle()
		check(ui.zone_id==region,"Return to "+region)
	for zone in ["9","3430","4395","1"]:
		book.location = zone
		ui.open_zone(zone)
		await settle()
		map = ui.find_child("InteractiveMap",true,false)
		check(map.pins.size()>10,"Missing NPCs in "+zone)
		check(map.pins.all(func(p): return Rect2(0,0,1.001,1.001).has_point(p.uv)),"Outside chart "+zone)
	var valley = book.zone_data("132").npcs
	check(valley.any(func(n): return n.name=="Grelin Whitebeard"),"Coldridge quest giver missing")
	check(not valley.any(func(n): return n.name in ["Arena Organizer","Spirit Healer"]),"Coldridge exclusions")
	book.table_mode = true
	var roster = book.visiting_merchants()
	for zone in book.zones:
		roster.append_array(book.zone_data(zone).npcs)
	var female_ids = {}
	for npc in roster:
		var model = npc.get("voice_model","")
		if not model: model = book.npc_portraits.get(str(int(npc.id)),"")
		if not model.ends_with("female") or ui.NPC_ART.has(npc.name): continue
		var path = ui.services.portrait_path(ui,npc)
		check("female" in path and ui.has_art(path),"Missing female portrait for "+npc.name+" "+path)
		female_ids[int(npc.id)] = true
	check(female_ids.size()>1500,"Female roster coverage")
	print("Female contacts with race icons: ",female_ids.size())
	var auctioneer = {"id":8720,"name":"Auctioneer Redmuse","voice_model":""}
	check(ui.services.portrait(ui,auctioneer)==ui.texture("res://assets/portraits/femaledwarf.webp"),"Unvoiced female dwarf")
	check(ui.services.portrait_path(ui,{"voice_model":"dwarfmale"}).ends_with("/dwarf.webp"),"Male portrait regression")
	check(ui.services.portrait_path(ui,{"voice_model":"draeneifemale"}).ends_with("/femaledraenei.webp"),"Female Draenei portrait")
	check(not roster.any(func(n): return int(n.id) in [6491,26012,12778,14983,15351,31841] or "Battlemaster" in n.role or "Arena Vendor" in n.role),"Excluded NPC in roster")
	for example in ["Matron Arena","Zarena Cromwind","Rebecca Laughlin"]:
		check(roster.any(func(n): return n.name==example),"Unrelated NPC removed "+example)
	check(roster.any(func(n): return "Heritage" in n.get("vendor_type","")),"Heritage vendor missing")
	print("NPC map checks ", "failed" if failed else "passed")
	quit(1 if failed else 0)
