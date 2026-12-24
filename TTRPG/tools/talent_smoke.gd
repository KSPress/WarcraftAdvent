extends SceneTree

var failures = 0

func check(ok,what):
	if not ok:
		failures+=1
		push_error(what)

func _initialize():
	run.call_deferred()

func run():
	var ui = preload("res://hub.tscn").instantiate()
	root.add_child(ui)
	await process_frame
	var book = ui.book
	book.party.clear()
	await book.create_hero("Maren","Alliance",book.origins.Alliance[0],book.origins.classes[0],
		{"Strength":10,"Agility":5,"Spirit":2,"Intellect":1},"132")
	var actor = book.hero()
	var colors = []
	for role in book.origins.classes:
		var job = role[0]
		var lanes = book.SCHOOL_ART[job]
		var color = book.class_color({"class":job})
		check(color not in colors,"Class color "+job)
		colors.append(color)
		for lane in lanes:
			var path = book.class_kits[job][lane]
			for i in range(10):
				var parents = book.talent_parents(job,lane,i)
				check(parents.is_empty()==(i==0),"Single keystone "+job+lane)
				for entry in parents:
					check(book.ability_tier({"class":job},entry.id)<book.TALENT_LEVELS[i],"Ascending path "+entry.name)
				check(book.ability_tier({"class":job},path[i].id)==book.TALENT_LEVELS[i],"Tier "+path[i].name)
	var schools = {}
	for home in book.trainer_schools.values():
		for npc in book.zone_data(home.zone).npcs:
			var school = book.trainer_school(actor,npc,home.zone)
			if school: schools[school]=[home.zone,npc]
	actor.kit.spec = "Protection"
	actor.coin = 9999999
	var lanes = book.class_kits.Warrior
	var prot = schools.Protection
	book.location = prot[0]
	check(not book.learn_ability(lanes.Protection[9].id,prot[1],prot[0]),"Cannot skip to capstone")
	for pair in [["Protection",0],["Protection",1],["Fury",3],["Fury",5],["Protection",6],["Protection",7],["Protection",9]]:
		var teacher = schools[pair[0]]
		var spell = lanes[pair[0]][pair[1]]
		book.location = teacher[0]
		var balance = actor.coin
		if pair[1]==9:
			actor.stats.Agility=4
			check(not book.learn_ability(spell.id,teacher[1],teacher[0]),"Mastery requires 15")
			actor.stats.Agility=5
		check(book.learn_ability(spell.id,teacher[1],teacher[0]),"Train "+spell.name+" "+book.notice)
		check(actor.coin==balance-book.ability_cost(actor,spell.id),"Price "+spell.name)
		check(not book.learn_ability(spell.id,teacher[1],teacher[0]),"No duplicate "+spell.name)
	check(actor.kit.spec=="Protection","Branch should preserve specialty")
	print("Talent routes and class colors checked · ",failures," failures")
	quit(1 if failures else 0)
