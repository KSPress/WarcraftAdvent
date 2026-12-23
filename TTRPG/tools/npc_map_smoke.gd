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
	book.location = "1637"
	ui.open_zone("1637")
	await settle()
	var map = ui.find_child("InteractiveMap",true,false)
	var total = map.pins.size()
	check(total>300,"Orgrimmar should include its city services")
	var cluster = map.groups_at_view().filter(func(g): return g.people.size()>1)[0]
	map._activate(cluster.point)
	await settle()
	var nearby = ui.get_node("NearbyContacts")
	check(nearby.visible and nearby.size.y<=root.size.y,"Cluster selection")
	nearby.hide()
	var radius = map.marker_radius()
	map.change_zoom(4,map.size/2)
	check(map.marker_radius()>radius,"Marker scaling")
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
	for zone in ["9","3430","4395","1"]:
		book.location = zone
		ui.open_zone(zone)
		await settle()
		map = ui.find_child("InteractiveMap",true,false)
		check(map.pins.size()>10,"Missing NPCs in "+zone)
		check(map.pins.all(func(p): return Rect2(0,0,1.001,1.001).has_point(p.uv)),"Outside chart "+zone)
	print("NPC map checks ", "failed" if failed else "passed")
	quit(1 if failed else 0)
