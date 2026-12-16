extends SceneTree
# Use an empty, disposable profile. Test dice have a deterministic face sequence.
var hub
var failures := 0
var draws = []
var forced = []

func _initialize():
	run.call_deferred()

func verify(ok,message):
	if not ok:
		failures += 1
		push_error(message)

func faces(side,count):
	draws.append([side,count])
	var result = []
	for i in range(count):
		result.append(i+1 if forced.is_empty() else forced.pop_front())
	return result

func settle(frames=4):
	for i in range(frames): await process_frame

func find_button(title):
	for node in hub.surface.find_children("*","Button",true,false):
		if node.is_visible_in_tree() and node.accessibility_name==title: return node
	push_error("Missing "+title)
	failures += 1
	return null

func mouse(at,down):
	var event = InputEventMouseButton.new()
	event.position = at
	event.button_index = 1
	event.pressed = down
	event.button_mask = 1 if down else 0
	root.push_input(event,true)

func drag(target,delta):
	var start = target.get_global_rect().get_center()
	mouse(start,true)
	await settle()
	var motion = InputEventMouseMotion.new()
	motion.position = start+delta
	motion.relative = delta
	motion.button_mask = 1
	root.push_input(motion,true)
	await settle()
	mouse(start+delta,false)
	await settle(20)

func run():
	root.size = Vector2i(390,844)
	hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	var book = hub.book
	book.party.clear()
	book.roll_log.clear()
	var race = book.origins.Alliance[0]
	var role = book.origins.classes.filter(func(r):return r[0]=="Paladin")[0]
	await book.create_hero("Miri","Alliance",race,role,{"Strength":3,"Agility":1,"Spirit":2,"Intellect":0},"9")
	hub.go("Party")
	await settle()
	var p = hub.panes
	var a = book.hero()
	book.rules.throw_faces = faces
	verify(p.slots().size()==15,"hotbar slots")
	var key = a.shortcuts[0]
	p.set_slot(key,14)
	await settle()
	verify(a.shortcuts[14]==key and a.shortcuts.count(key)==1 and a.bar_row==2,"move across rows")
	find_button("Next bar").pressed.emit()
	await settle(24)
	verify(a.bar_row==0,"arrow row wrap")
	await drag(hub.surface.find_child("Shortcut2",true,false),Vector2(0,-36))
	verify(a.bar_row==1,"swipe row "+str(a.bar_row))
	await drag(find_button("Drag to incoming damage"),Vector2(57,0))
	verify(hub.tabletop.incoming>12,"drag dodge")
	for title in ["Roll d20 · Hold for custom dice","Strength","Armor","Attack","Dodge","Renown"]:
		var at = find_button(title).get_global_rect().get_center()
		mouse(at,true)
		await settle(36)
		mouse(at,false)
		await settle()
		verify(is_instance_valid(p.modal),"Long press "+title)
		p.dismiss()
		await settle()
	p.portrait_editor()
	find_button("+").pressed.emit()
	find_button("Save").pressed.emit()
	await settle()
	verify(a.portrait_magnification["0"]==1.25,"Portrait zoom persistence")
	a.skill_ranks={"Athletics":3}
	for spend in [2,1,0]:
		p.skills("Strength")
		if spend: find_button("Athletics rank "+str(spend)).pressed.emit()
		draws.clear()
		find_button("Athletics").pressed.emit()
		await settle()
		verify(draws==[[20,spend+1]],"Skill ADV "+str(draws))
	verify(a.skill_spent.Athletics==3,"Skill budget")
	for pair in [[0,"Strength"],[1,"Strength"],[4,"Strength"],[5,"Strength"],[6,"Agility"],[7,"Agility"],[8,"Agility"],[15,"Agility"],[2,"Agility"],[10,"Spirit"],[19,"Intellect"]]:
		var test_item = {"type":13,"subclass":pair[0],"damage":6}
		forced=[1]
		var miss = await book.weapon_damage(a,test_item)
		verify(miss.fumble and miss.total==0,"Weapon miss")
		forced=[6,6,1]
		var burst = await book.weapon_damage(a,test_item)
		verify(burst.crit and burst.total==13+book.effective_stat(a,pair[1]) and book.weapon_stat(test_item)==pair[1],"Weapon burst "+str(pair))
	book.receive(a.bag,"2362",1)
	hub.go("Pack")
	await settle()
	var idx = a.bag.find_custom(func(s): return s.id=="2362")
	verify(idx>=0,"Starter shield")
	var cell = hub.bag_input.targets[a.bag[idx].slot]
	var off = hub.bag_input.equipment.off
	await drag(cell,off.get_global_rect().get_center()-cell.get_global_rect().get_center())
	verify(a.equip.get("off","")=="2362","Drag to equip")
	off = hub.bag_input.equipment.off
	cell = hub.bag_input.targets[12]
	await drag(off,cell.get_global_rect().get_center()-off.get_global_rect().get_center())
	verify(not a.equip.has("off") and book.stack_at(a,12)>=0,"Drag back to exact bag slot")
	hub.go("Party")
	await settle()
	a.equip.off="2362"
	var item = book.items["2362"]
	a.bonus_armor=[4]
	for quality in [1,2,3]:
		item.quality = quality
		draws.clear()
		var r = await book.roll_reduction(a)
		verify(draws==[[6,quality],[4,1]] and r.total==quality+1,"Independent armor advantage "+str(draws))
	draws.clear()
	forced = [4,3,2,1,2,3,4,1,6,2]
	await p.throw_custom([{"side":4,"count":1,"mode":5,"explode":false},{"side":4,"count":1,"mode":6,"explode":false},{"side":6,"count":1,"mode":0,"explode":true}])
	verify(draws==[[4,4],[4,4],[6,1],[6,1]] and p.totals.Custom[2]==13,"custom pool total")
	verify(book.roll_log[0].owner==a.identity and book.roll_log[0].time.length()==19,"Dated history")
	await settle()
	a.hp = 1
	p.Kit.state(a).pool = 1
	draws.clear()
	await hub.tabletop.rest(a)
	await settle()
	verify(not a.has("skill_spent"),"Refresh spent skill dice")
	verify(draws==[[a.healing_die,1]] and a.hp==2 and p.Kit.state(a).pool==10 and not a.has("bonus_armor"),"race die, Mana and temp expiry")
	await p.guard()
	await settle()
	verify(book.roll_log[0].icon=="Armor Icon","Armor log")
	await p.strike()
	await settle()
	verify(book.roll_log[0].icon=="Attack Icon","Attack log")
	p.custom_dice()
	find_button("Add d8").pressed.emit()
	await settle()
	p.dismiss()
	print("Character controls completed with ",failures," failures")
	quit(1 if failures else 0)
