extends SceneTree

var hub
var failures := 0
var played: Array = []

func _initialize():
	run.call_deferred()

func verify(condition, message):
	if not condition:
		failures += 1
		push_error(message)

func settle():
	for i in range(5): await process_frame

func run():
	root.size = Vector2i(390,844)
	hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	await settle()
	var book = hub.book
	var effects = hub.sound_effects
	effects.played.connect(func(effect): played.append(effect))
	verify(effects.streams.size()==10,"All ten MP3s decoded")
	for key in effects.streams:
		verify(effects.streams[key].get_length()>0.0,"Valid duration "+key)
	hub.begin_creation()
	await settle()
	hub.choose_faction("Alliance")
	hub.choose_race(book.origins.Alliance[0])
	hub.adjust_stat("Strength",1)
	verify("alliance" in played and "human" in played and "stat" in played,"Creation sounds")
	hub.choose_faction("Horde")
	hub.choose_race(book.origins.Horde[0])
	verify("horde" in played and "orc" in played,"Horde and Orc sounds")
	var test_button = Button.new()
	hub.add_child(test_button)
	test_button.pressed.emit()
	verify(played.back()=="button","A dynamically added button plays wood click")
	await book.create_hero("Audio test","Alliance",book.origins.Alliance[0],book.origins.classes[0],{"Strength":3,"Agility":2,"Intellect":0,"Spirit":0},"9")
	var hero = book.hero()
	verify(hero.hp>=5,"Hero has enough HP for damage sequence")
	played.clear()
	for i in range(3):
		hero.hp -= 1
		book.save()
	verify(played.size()==3 and played.has("damage1") and played.has("damage2") and played.has("damage3"),"Three actual HP decreases cycle three random clips")
	var last = played.back()
	hero.hp -= 1
	book.save()
	verify(played.back()!=last,"No repeat across shuffle cycles")
	var count = played.size()
	book.save()
	hero.hp += 1
	book.save()
	verify(played.size()==count,"Healing and unchanged HP are silent")
	hero.stats.Strength += 1
	book.save()
	verify(played.back()=="stat","Saved stat increase")
	verify(hub.dice_tray.has_method("throw_batch"),"Dice tray sound hook")
	effects.play_effect("dice")
	verify(played.back()=="dice","Dice effect plays")
	effects.apply_settings(false,.75)
	count = played.size()
	test_button.pressed.emit()
	hero.hp -= 1
	book.save()
	verify(played.size()==count,"Muted effects are silent")
	book.effects_enabled = false
	book.effects_volume = .35
	book.save()
	var reopened = Chronicle.new()
	reopened.load_catalog()
	reopened.restore()
	verify(not reopened.effects_enabled and is_equal_approx(reopened.effects_volume,.35),"Sound settings survive save/reload")
	print("Sound effect checks: ",failures," failures")
	quit(1 if failures else 0)
