extends SceneTree
# Use an isolated user profile, as with progression_smoke.gd.
var hub
var failures := 0

func _initialize():
	run.call_deferred()

func verify(condition, message):
	if not condition:
		push_error(message)
		failures += 1

func settle():
	for frame in range(3):
		await process_frame

func control(key):
	return hub.surface.find_child(key,true,false)

func press(key):
	var target = control(key)
	verify(target is Button, "Missing "+key)
	if target is Button: target.pressed.emit()
	await settle()

func verify_images():
	var panel = control("AdventurePanes")
	verify(panel != null and is_equal_approx(panel.scale.x,panel.scale.y),"Nonuniform pane")
	if not panel: return
	for node in panel.find_children("*","TextureRect",true,false):
		if node.name == "StripArt":
			verify(node.texture.get_size() == node.size,"Strip native dimensions")
			verify(is_equal_approx(node.get_parent().scale.x,node.get_parent().scale.y),"Stretched bar")
		if node.has_meta("square_icon"):
			verify(node.texture != null and node.size.x==node.size.y,"Missing or nonsquare icon "+str(node.name))
			verify(node.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED,"Stretched icon")
			if node.get_parent().has_meta("icon_socket"):
				var socket = node.get_parent()
				verify(Rect2(Vector2.ZERO,socket.size).grow(-5).encloses(node.get_rect()),"Icon crosses frame")
				verify(node.get_rect().get_center().is_equal_approx(socket.size/2),"Off-center icon")
	for slot in ["Menu","Journal","Party","Pack","Spells"]:
		var icon = control("DockArt"+slot)
		if slot=="Party":
			verify(icon.size.is_equal_approx(Vector2.ONE*135.0*1.05),"Crest size")
			var ring = icon.get_rect().get_center()-hub.panes.ring_offset(hub.book.hero()["class"],icon.texture)
			verify(ring.is_equal_approx(Vector2(334,115)),"Off-center ring")
			verify(is_equal_approx(control("DockParty").get_global_rect().get_center().x,panel.get_global_rect().get_center().x),"Dock center")
		verify(control("Dock"+slot).get_global_rect().encloses(icon.get_global_rect()),"Dock button fit "+slot)

func run():
	hub = load("res://hub.tscn").instantiate()
	root.add_child(hub)
	var book = hub.book
	book.party.clear()
	await book.create_hero("Bran","Horde",book.origins.Horde[0],book.origins.classes[0],
		{"Strength":3,"Agility":2,"Spirit":0,"Intellect":0},"9",[],"","male",[],{"kit":0})
	hub.go("Party")
	await settle()
	verify(control("AdventurePanes")!=null,"Missing sheet")
	verify(control("UndoAction").get_rect().end.x<=68,"Undo covers portrait")
	var original = book.hero().equip
	book.store_item("fr-custom-test-coat",{"name":"Test Coat","category":"Armor","die":6})
	book.hero().equip = {"off":"1201","gear1":"fr-custom-test-coat","gear2":"718"}
	hub.refresh()
	await settle()
	verify(book.armor_pool(book.hero()).formula=="d6 + d6 + 1","Armor formula")
	verify(control("ArmorFlat") and control("ArmorFlat").text=="+ 1","Missing armor bonus")
	book.hero().equip = {"gear2":"718"}
	hub.refresh()
	await settle()
	verify(control("ArmorFlat") and control("ArmorFlat").text=="1","Static-only reduction")
	book.hero().equip = original
	hub.refresh()
	await settle()
	verify_images()
	for job in book.origins.classes:
		var name = "Rouge" if job[0]=="Rogue" else job[0]
		verify(hub.panes.raw.has(name.to_lower()+" icon"),"Missing crest "+name)
		verify(hub.panes.raw.has(name.to_lower()+" spec icons"),"Missing spec icons "+name)
	await press("DockPack")
	verify_images()
	for slot in range(16): verify(control("BagCell"+str(slot))!=null,"Missing bag slot")
	for slot in hub.Equipment.FLEX_SLOTS + hub.Equipment.WEAPON_SLOTS:
		verify(control("Equipment"+slot)!=null,"Missing gear slot "+slot)
	await press("Equipmentmain")
	verify(hub.selected_slot=="main" and hub.panes.detailed,"Equipment drill down failed")
	await press("DockSpells")
	verify_images()
	var field = hub.surface.find_children("*","LineEdit",true,false)[0]
	field.text_changed.emit("nothingmatches")
	await settle()
	verify(hub.panes.query=="nothingmatches","Search did not update")
	hub.panes.choose_lane("Fury")
	await settle()
	verify(hub.spell_lane=="Fury" and hub.panes.query=="","Specialization did not open")
	await press("DockJournal")
	verify_images()
	var map = control("InteractiveMap")
	verify(map!=null,"Missing local map")
	if map:
		map.change_zoom(1.3,map.size/2)
		verify(map.zoom>1,"Map zoom failed")
	await press("DockParty")
	verify(hub.tab=="Party" and not hub.panes.detailed,"Failed to return to character")
	print("Pane checks completed with ",failures," failures")
	quit(1 if failures else 0)
