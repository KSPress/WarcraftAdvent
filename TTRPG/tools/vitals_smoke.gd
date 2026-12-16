extends SceneTree

const Kit = preload("res://scripts/class_kit.gd")
var hub
var failed := false
var face := 11

func _initialize():
	run.call_deferred()

func check(ok, message):
	if not ok:
		failed = true
		push_error(message)

func settle():
	for i in range(4): await process_frame

func hold(control, editor):
	var target = hub.surface.find_child(control, true, false)
	var center = target.get_global_rect().get_center()
	for down in [true, false]:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = center
		event.global_position = center
		event.pressed = down
		root.push_input(event, true)
		if down: await create_timer(0.6).timeout
	await settle()
	check(hub.surface.find_child(editor,true,false)!=null,control+" did not open "+editor)

func press(title):
	for b in hub.surface.find_children("*","Button",true,false):
		if b.accessibility_name==title and b.is_visible_in_tree() and not b.disabled:
			b.pressed.emit()
			await settle()
			return
	check(false,"Missing action "+title)

func run():
	root.size = Vector2i(390,844)
	hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	var book = hub.book
	book.party.clear()
	var race = book.origins.Alliance.filter(func(r): return r[0]=="Dwarf")[0]
	await book.create_hero("Test","Alliance",race,book.origins.classes[0],{"Strength":3,"Agility":2,"Spirit":0,"Intellect":0},"9")
	book.rules.throw_faces = func(_s,_n): return [face]
	var hero = book.hero()
	hero.hp = 2
	Kit.state(hero).pool = 4
	hub.go("Party")
	await settle()
	await hold("ResourceControl","ResourceEditor")
	await press("+")
	check(Kit.state(hero).pool==5 and hero.hp==2,"Resource edit affected HP")
	await press("−")
	await press("Empty")
	check(Kit.state(hero).pool==0,"Empty failed")
	await press("Refill")
	check(Kit.state(hero).pool==Kit.resource_max(hero),"Refill failed")
	await press("Done")
	await hold("HealthControl","HealthEditor")
	await press("+")
	check(hero.hp==3 and Kit.state(hero).pool==10,"HP edit affected resource")
	for i in range(3): await press("−")
	check(hero.door.active and hero.hp==0,"Death’s Door did not open")
	await press("Roll save")
	check(hero.door.successes==1 and hero.door.failures==0,"Expected success at 11")
	face = 10
	for i in range(3):
		hub.panes.vitals(true)
		await press("Roll save")
		check(hero.door.failures==i+1,"Expected failure at 10")
	hub.panes.vitals(true)
	await press("Resume play")
	check(hero.hp==1 and not hero.door.active and hero.door.failures==0,"Narrative recovery failed")
	hub.panes.vitals(true)
	await press("−")
	await press("Stabilize")
	check(hero.hp==1 and not hero.door.active,"Stabilize failed")
	face = 18
	hub.panes.vitals(true)
	await press("−")
	for i in range(3):
		hub.panes.vitals(true)
		await press("Roll save")
	check(hero.hp==1 and not hero.door.active,"Three saves failed to stabilize")
	root.size = Vector2i(1120,680)
	hub.go("Party")
	await settle()
	await hold("HealthControl","HealthEditor")
	check(hub.surface.find_child("AdventurePanes",true,false)!=null,"Legacy sheet appeared")
	for section in ["Identity & notes","Advancement & purse","Equipment actions","Resolve damage"]:
		hub.panes.character_fields(section)
		await settle()
	print("Vitals checks ", "failed" if failed else "passed")
	quit(1 if failed else 0)
