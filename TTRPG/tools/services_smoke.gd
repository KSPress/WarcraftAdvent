extends SceneTree

var ui
var book
var actor
var failed = false

func _initialize():
	run.call_deferred()

func check(ok, what):
	if not ok:
		failed = true
		push_error(what)

func settle():
	for i in range(6): await process_frame

func snap(label):
	await settle()
	var window = ui.find_child("ServiceWindow",true,false)
	if window:
		check(window.get_global_rect().end.x <= ui.size.x+1 and window.get_global_rect().end.y <= ui.size.y+1, "Window overflow "+label+str(window.get_global_rect()))
	if OS.get_environment("WA_SHOTS") != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("WA_SHOTS")+"/"+label+".png")

func visit(zone,person,mode):
	book.location = zone
	ui.open_zone(zone)
	ui.open_contact(book.zone_data(zone).npcs.filter(func(n):return n.name==person)[0])
	await settle()
	if mode == "Merchant":
		check(ui.services.mode=="Merchant" and ui.find_child("MerchantGrid",true,false)!=null,"Direct shop for "+person)
		return
	ui.services.open(mode)
	await settle()

func confirm():
	var button = ui.find_child("ConfirmOffer",true,false)
	check(button and not button.disabled, "Confirm must be enabled")
	if button and not button.disabled: button.pressed.emit()
	await settle()

func run():
	root.position = Vector2i(-10000,-10000)
	root.size = Vector2i(390,820)
	ui = preload("res://hub.tscn").instantiate()
	root.add_child(ui)
	await settle()
	book = ui.book
	book.party.clear()
	await book.create_hero("Test","Alliance",book.origins.Alliance[0],book.origins.classes[0],
		{"Strength":3,"Agility":2,"Intellect":0,"Spirit":0},"9")
	actor = book.hero()
	actor.coin = 123456
	check(book.merchants.vendors.size()==2035,"Vendor coverage")
	var original = book.load_json("res://data/vendor_catalog.json")
	check(not book.items.has("2512") and not book.items.has("2519") and book.items.has("2504"),"Ammo removed, bow retained")
	check(book.starter_kits("Hunter")[0][1]==["2504","1370"],"Bowhunter starts without ammo")
	var previous_throw = book.rules.throw_faces
	book.rules.throw_faces = func(_die,copies):
		var faces = []
		for i in range(copies): faces.append(2)
		return faces
	var shot = await book.weapon_damage(actor,book.items["2504"])
	book.rules.throw_faces = previous_throw
	check(shot.total>0,"Starting bow deals damage without projectiles")
	var legacy = {"bag":[{"id":"2512","qty":20},{"id":"2504","qty":1}],"buyback":[{"id":"2519","price":1}],
		"shortcuts":["item:2512","item:2504"],"learned_recipes":["52022"]}
	book.archive_retired_skills(legacy)
	check(legacy.bag.size()==1 and legacy.bag[0].id=="2504" and legacy.buyback.is_empty() and legacy.learned_recipes.is_empty() and legacy.shortcuts==["","item:2504"],"Retire old ammo safely")
	for quest in book.quests.values():
		for entry in quest.choices+quest.rewards:
			check(not book.retired_ammo.has(book.reward_item_key(entry[0])),"Ammo reward "+quest.title)
	var vendors = 0
	var additions = 0
	var distinct = {}
	for key in original.vendors:
		var base = original.vendors[key]
		var stock = book.merchants.vendors[key].offers
		var retained = base.offers.filter(func(o):return not book.retired_ammo.has(o[0]))
		check(stock.slice(0,retained.size())==retained or book.merchants.vendors[key].get("revered",false),"Shop order and prices "+key)
		check(stock.all(func(o):return book.items.has(o[0])),"Missing item "+key)
		var extra = stock.size()-retained.size()
		if not "General" in base.title:
			check(extra==0,"Specialty shop changed "+key)
			continue
		vendors += 1
		additions += extra
		check(extra in [2,3],"General shop count "+key)
		var seen = base.offers.map(func(o):return o[0])
		for offer in stock.slice(retained.size()):
			var id = offer[0]
			var info = book.items[id]
			check(id not in seen and info.roleplay and info.description!="" and info.buy==offer[1] and info.buy>0,"Invalid prop "+id)
			check(ui.has_art(ui.icon_path(info.icon)),"Missing prop icon "+id)
			seen.append(id)
			distinct[id] = true
	check(vendors==146 and distinct.size()==28,"Roleplay coverage")
	print("Roleplay goods: ",vendors," shops, ",additions," additions, ",distinct.size()," different items")
	var old_bag = actor.bag.duplicate(true)
	actor.bag = []
	book.location = "1"
	var general = book.zone_data("1").npcs.filter(func(n):return n.id==5101)[0]
	check(general.vendor_type=="General Goods","Vendor title")
	check(book.buy(general,0) and actor.coin==123431 and actor.bag[0].id=="159" and actor.bag[0].qty==5,"Water bundle")
	var standard = original.vendors["5101"].offers.filter(func(o):return not book.retired_ammo.has(o[0]))
	for idx in range(standard.size(),general.shop.size()):
		var offer = general.shop[idx]
		var before_coin = actor.coin
		check(book.buy(general,idx) and actor.coin==before_coin-offer[1] and actor.bag.back().id==offer[0],"Buy roleplay gear")
	actor.reputation = {"Stormwind":6}
	for rank in range(8):
		actor.reputation.Ironforge = rank
		var price = [30,30,30,25,23,20,18,18][rank]
		actor.coin = price-1
		check(not book.buy(general,0),"Unaffordable bundle")
		actor.coin = price
		actor.bag = []
		check(book.buy(general,0) and actor.coin==0,"Renown purchase "+str(rank))
	actor.bag = []
	actor.coin = 1400
	check(book.buy(general,2) and actor.coin==0,"Revered bundle")
	check(book.sale_price(book.items["1645"])==280 and book.sell_stack_item(0,general) and actor.coin==280,"Resale capped per item")
	check(book.repurchase(0) and actor.coin==0 and actor.buyback.is_empty(),"Buyback at capped price")
	for race in book.HERITAGE:
		var group = book.HERITAGE[race]
		var home = "3557" if race=="draenei" else book.trainer_schools[book.trainer_races[race]].zone
		book.location = home
		var keeper = book.zone_data(home).npcs.filter(func(n):return n.id==group[0])[0]
		actor.coin = 100000000
		actor.bag = []
		actor.reputation = {group[1]:5}
		check(not book.buy(keeper,0),"Heritage locked "+race)
		actor.reputation[group[1]] = 6
		for j in range(6):
			check(book.buy(keeper,j) and actor.bag.back().id==str(group[2][j]),"Heritage purchase "+race)
	actor.bag = []
	actor.reputation = {}
	actor.coin = 481950
	book.location = "1637"
	check(not book.zone_data("1637").npcs.any(func(n):return n.id in [34043,15350]),"Retired PvP vendors")
	for id in book.merchants.vendors:
		check(ui.services.is_vendor(book.vendor_contact(id)),"Merchant routing "+id)
	book.table_mode = true
	await visit("363","Rarc","Merchant")
	await snap("armorer")
	check(ui.find_child("MerchantGrid",true,false).columns==2 and ui.services.merchant_rows()[0].name=="Large Wooden Shield","Armorer grid")
	ui.go("World")
	ui.world_zone = "1"
	await settle()
	ui.open_contact(general)
	await snap("general")
	check(ui.zone_id=="1" and ui.services.mode=="Merchant" and ui.find_child("MerchantGrid",true,false)!=null,"World map vendor")
	book.table_mode = false
	await visit("12","Innkeeper Farley","Merchant")
	var talk = ui.find_children("*","Button",true,false).filter(func(b):return b.text=="Talk")
	check(not talk.is_empty(),"Quest vendor conversation link")
	if talk:
		talk[0].pressed.emit()
		await settle()
		check(not ui.services.active() and ui.find_child("QuestWindow",true,false)!=null,"Quest vendor greeting")
	actor.reputation = {}
	actor.last_sellers = {}
	actor.bag = old_bag
	actor.coin = 123456
	await visit("9","Janos Hammerknuckle","Merchant")
	for faction in ["Alliance","Horde"]:
		var coverage = {}
		for race in book.origins[faction]:
			var home = book.trainer_schools[race[0]]
			for job in book.class_kits:
				var lane = home.schools[job]
				var key = job + "/" + lane
				coverage[key] = coverage.get(key,0)+1
				check(book.class_kits[job].has(lane) and lane in book.SCHOOL_ART[job],key)
				var found = false
				for person in book.zone_data(home.zone).npcs:
					if book.npc_race(person,home.zone)==race[1] and book.trainer_school({"class":job},person,home.zone)==lane:
						found = true
						break
				check(found,race[0]+" missing "+key)
		check(coverage.size()==33,faction+" coverage")
		for key in coverage: check(coverage[key]>=2,key+" coverage")
	for job in book.class_kits:
		var groups = book.spellbook_groups({"class":job})
		for lane in groups:
			for spell in groups[lane]:
				check(ui.has_art(ui.icon_path(spell.client_icon)),spell.name)
	for job in book.OLD_SCHOOLS:
		for previous in book.OLD_SCHOOLS[job]:
			var saved = actor.duplicate(true)
			saved["class"] = job
			saved.kit = {"spec": previous}
			for stat in saved.stats: saved.stats[stat] = 6
			book.setup_actor(saved)
			check(saved.kit.spec == book.OLD_SCHOOLS[job][previous],job+" save migration "+previous)
	for race in book.racial_abilities:
		for ability in book.racial_abilities[race]:
			check(ui.has_art(ui.icon_path(ability[2])),ability[1])
	check(book.spell_icons.Fireball[2]=="spell_fire_flamebolt" and book.spell_icons.Charge[2]=="ability_warrior_charge","Client icons")
	var service = ui.services
	await snap("merchant")
	var first = service.merchant_rows()[0]
	var button = ui.find_child("Offer",true,false)
	button.mouse_entered.emit()
	await snap("inspection")
	check(ui.find_child("ItemDetailsTooltip",true,false)!=null,"Hover inspection")
	button.mouse_exited.emit()
	button.pressed.emit()
	await snap("selected")
	await confirm()
	check(actor.coin == 123456-first.price,"Purchase cost")
	service.open("Sell")
	await settle()
	var sale = service.merchant_rows()[0]
	service.pick(sale.key)
	await settle()
	await confirm()
	check(actor.coin == 123456-first.price+sale.price,"Sale")
	service.open("Buyback")
	await settle()
	service.pick(service.merchant_rows()[0].key)
	await settle()
	await confirm()
	check(actor.coin==123456-first.price and actor.buyback.is_empty(),"Buyback exactly once")
	ui.leave_dialogue()
	await settle()
	check(ui.contact.name=="Janos Hammerknuckle" and not service.active(),"Return to greeting")
	ui.leave_dialogue()
	await settle()
	check(ui.contact.is_empty(),"Return to zone")
	await visit("132","Thran Khorman","Talents")
	await snap("talents")
	check(book.trainer_school(actor,ui.contact,"132")=="Protection","Dwarf warrior")
	check(ui.find_child("Specialization",true,false).texture is AtlasTexture,"Specialization art")
	for pair in [["9","Warrior","Arms"],["9","Primalist","Enhancement"],["132","Primalist","Elemental"]]:
		var npc = {"id":26330 if pair[1]=="Primalist" else 26332}
		check(book.trainer_school({"class":pair[1]},npc,pair[0])==pair[2],pair[2])
	var forbidden = book.class_kits.Warrior.Arms[1].id
	check(not book.learn_ability(forbidden,ui.contact,"132"),"Different trainer required")
	var rows = service.class_rows("Protection")
	for row in rows: check(book.ability_group(actor,row.key) in ["Protection","Shared"],"Wrong school")
	var available = rows.filter(func(r):return not r.known and r.reason=="")
	check(not available.is_empty(),"Missing class lessons")
	if available:
		var skill = available[0]
		var before = actor.coin
		service.pick(skill.key)
		await settle()
		await confirm()
		check(book.ability_known(actor,skill.key) and actor.coin==before-skill.price,"Class training")
	await visit("1","Gimble Thistlefuzz","Profession")
	await snap("profession")
	var prior = actor.coin
	service.pick("rank1")
	await settle()
	await confirm()
	check(actor.skill_ranks.get("Enchanting & Inscription")==1 and actor.coin==prior-10,"Trade rank")
	service.change_filter(1)
	await settle()
	var recipe = service.profession_rows("Enchanting").filter(func(r):return not r.has("rank") and not r.reason)[0]
	service.pick(recipe.key)
	await settle()
	await confirm()
	check(recipe.key in actor.learned_recipes,"Recipe learning")
	root.size = Vector2i(360,640)
	await visit("9","Dermot Johns","Merchant")
	service.open("Sell")
	await settle()
	book.receive(actor.bag,"2361",1)
	ui.refresh()
	await settle()
	var hammer = service.merchant_rows().filter(func(x):return x.id=="2361")[0]
	service.pick(hammer.key)
	await snap("hammer")
	service.inspect(hammer,ui.find_child("Offer",true,false))
	await snap("hammer-info")
	check(ui.find_child("ItemIllustration",true,false)!=null,"Missing item art")
	root.size = Vector2i(1140,720)
	await visit("9","Dermot Johns","Merchant")
	await snap("desktop")
	print("Service checks complete ",not failed)
	quit(1 if failed else 0)
