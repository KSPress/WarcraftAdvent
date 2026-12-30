extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	for i in range(5): await process_frame
	var book = hub.book
	var checked := 0
	var failures := 0
	for job in book.class_kits:
		for lane in book.class_kits[job]:
			for spell in book.class_kits[job][lane]:
				checked += 1
				var path = hub.spell_art({"crest":"warrior"},spell)
				if not path.begins_with("res://assets/icons/") or hub.texture(path)==null:
					failures += 1
					push_error(job+" / "+spell.name+" has no client icon: "+path)
	for race in book.racial_abilities:
		for entry in book.racial_abilities[race]:
			checked += 1
			if hub.texture(hub.icon_path(entry[2]))==null:
				failures += 1
				push_error(race+" / "+entry[1]+" missing icon")
	for job in book.class_origins:
		for entry in book.class_origins[job].abilities:
			checked += 1
			if not entry.has("client_icon") or hub.texture(hub.icon_path(entry.get("client_icon","")))==null:
				failures += 1
				push_error(job+" / "+entry.name+" missing origin icon")
	print("Spell icon references checked: ",checked,"; failures: ",failures)
	quit(1 if failures else 0)
