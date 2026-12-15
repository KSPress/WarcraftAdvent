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
	for job in book.origins.classes:
		var name = "Rouge" if job[0]=="Rogue" else job[0]
		verify(hub.panes.raw.has(name.to_lower()+" icon"),"Missing crest "+name)
		verify(hub.panes.raw.has(name.to_lower()+" spec icons"),"Missing spec icons "+name)
	await press("DockPack")
	for slot in range(16): verify(control("BagCell"+str(slot))!=null,"Missing bag slot")
	for slot in hub.Equipment.FLEX_SLOTS + hub.Equipment.WEAPON_SLOTS:
		verify(control("Equipment"+slot)!=null,"Missing gear slot "+slot)
	await press("Equipmentmain")
	verify(hub.selected_slot=="main" and hub.panes.detailed,"Equipment drill down failed")
	await press("DockSpells")
	var field = hub.surface.find_children("*","LineEdit",true,false)[0]
	field.text_changed.emit("nothingmatches")
	await settle()
	verify(hub.panes.query=="nothingmatches","Search did not update")
	hub.panes.choose_lane("Fury")
	await settle()
	verify(hub.spell_lane=="Fury" and hub.panes.query=="","Specialization did not open")
	await press("DockJournal")
	var map = control("InteractiveMap")
	verify(map!=null,"Missing local map")
	if map:
		map.change_zoom(1.3,map.size/2)
		verify(map.zoom>1,"Map zoom failed")
	await press("DockParty")
	verify(hub.tab=="Party" and not hub.panes.detailed,"Failed to return to character")
	print("Pane checks completed with ",failures," failures")
	quit(1 if failures else 0)
