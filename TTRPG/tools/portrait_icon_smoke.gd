extends SceneTree

class TestPicker extends "res://scripts/character_reference.gd":
	var next_image: PackedByteArray
	func pick(_owner: Control, receive: Callable) -> void:
		receive.call_deferred(next_image, "")

var hub
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok, message):
	if not ok:
		failures += 1
		push_error(message)

func settle():
	for i in range(8): await process_frame

func image_bytes(color: Color) -> PackedByteArray:
	var img = Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	img.fill(color)
	return img.save_png_to_buffer()

func named_button(title: String):
	for b in hub.surface.find_children("*","Button",true,false):
		if b.accessibility_name == title: return b
	return null

func run():
	root.size = Vector2i(390,844)
	hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	await settle()
	var book = hub.book
	if not book.party.is_empty():
		push_error("Use a fresh user directory")
		quit(1)
		return
	await book.create_hero("Portrait test","Alliance",book.origins.Alliance[0],book.origins.classes[0],{"Strength":3,"Agility":2,"Intellect":0,"Spirit":0},"9")
	hub.go("Party")
	await settle()
	var hero = book.hero()
	var picker = TestPicker.new()
	hub.reference_picker = picker
	var portrait = hub.surface.find_child("ChangeCharacterPortrait",true,false)
	check(portrait!=null,"Character portrait can be selected")
	portrait.pressed.emit()
	await settle()
	check(hub.surface.find_child("PortraitEditor",true,false)!=null,"Click opens portrait editor")
	check(named_button("Upload photo")!=null and named_button("Replace photo").disabled,"Upload new portrait, disable replace if empty")
	picker.next_image = image_bytes(Color.CORNFLOWER_BLUE)
	named_button("Upload photo").pressed.emit()
	await settle()
	check(hero.references.size()==1 and hero.portrait_page==0,"New portrait selected")
	var original = hero.references[0]
	hub.surface.find_child("ChangeCharacterPortrait",true,false).pressed.emit()
	await settle()
	picker.next_image = image_bytes(Color.DARK_GREEN)
	named_button("Upload photo").pressed.emit()
	await settle()
	check(hero.references.size()==2 and hero.portrait_page==1,"Second photo selected")
	hub.surface.find_child("ChangeCharacterPortrait",true,false).pressed.emit()
	await settle()
	named_button("‹").pressed.emit()
	await settle()
	check(hero.portrait_page==0 and hero.references[0]==original,"Switch to existing photo")
	picker.next_image = image_bytes(Color.TOMATO)
	named_button("Replace photo").pressed.emit()
	await settle()
	check(hero.references.size()==2 and hero.references[0]!=original and hero.portrait_page==0,"Replace active photo without deleting other photos")
	hero.equip = {"main":"25","off":"2362"}
	hub.go("Pack")
	await settle()
	for slot in ["main","off"]:
		var cell = hub.surface.find_child("EquippedIcon"+slot,true,false)
		var item = book.items[hero.equip[slot]]
		check(cell!=null and cell.get_node("SlotArt").texture==hub.texture(hub.icon_path(item.icon)),"Inventory icon "+slot)
	hub.surface.find_child("ChangeCharacterPortrait",true,false).pressed.emit()
	await settle()
	check(hub.surface.find_child("PortraitEditor",true,false)!=null,"Inventory portrait opens editor")
	print("Portrait and equipment icon checks: ",failures," failures")
	quit(1 if failures else 0)
