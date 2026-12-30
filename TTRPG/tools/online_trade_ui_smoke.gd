extends SceneTree
var failed := 0
func _initialize():
	run.call_deferred()
func check(value: bool,message: String):
	if not value:
		failed += 1
		push_error(message)
func settle():
	for i in range(5): await process_frame
func run():
	root.size = Vector2i(390,844)
	var hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	await settle()
	var book = hub.book
	await book.create_hero("Trader","Alliance",book.origins.Alliance[0],book.origins.classes[0],{"Strength":3,"Agility":2,"Intellect":0,"Spirit":0},"9")
	book.receive(book.hero().bag,"117",3)
	book.save()
	hub.online.token = "fixture"
	hub.online.username = "trader"
	hub.online.online_now = true
	hub.online.party = {"name":"Test party","invite":"","members":[{"username":"trader","online":true,"character":{"name":"Trader","race":"Human","class":"Warrior"},"trade_hero":book.hero().identity},{"username":"friend","online":true,"character":{"name":"Friend","race":"Human","class":"Warrior"},"trade_hero":"hero-friend"}],"trades":[{"id":"test","incoming":true,"sender":"friend","receiver":"trader","name":"Jerky","qty":2,"price":5,"status":"pending","to_hero":book.hero().identity}]}
	hub.go("Online")
	await settle()
	var buttons: Array = hub.find_children("*","Button",true,false)
	check(buttons.any(func(b): return b.text=="Make a trade offer" and not b.disabled),"Offer action is enabled")
	check(buttons.any(func(b): return b.text=="Accept" and not b.disabled),"Recipient can accept")
	check(buttons.any(func(b): return b.text=="Decline"),"Recipient can decline")
	hub.open_online_trade()
	await settle()
	var dialogs := hub.find_children("*","ConfirmationDialog",true,false)
	check(dialogs.any(func(d): return d.title=="Offer trade to party member"),"Mobile trade offer opens")
	for dialog in dialogs: dialog.queue_free()
	hub.online.trade_conflict = true
	hub.online.conflict = true
	hub.refresh(true)
	await settle()
	buttons = hub.find_children("*","Button",true,false)
	check(buttons.any(func(b): return b.text=="Keep this device’s copy" and b.disabled),"Trade conflict disables stale-device overwrite")
	print("Online trade UI checks: ",failed," failures")
	quit(1 if failed else 0)
