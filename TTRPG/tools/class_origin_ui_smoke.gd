extends SceneTree

var failures := 0
var hub: Control

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func settle() -> void:
	for i in range(5): await process_frame

func choose(picker: OptionButton, index: int) -> void:
	picker.select(index)
	picker.item_selected.emit(index)

func finish_button() -> Button:
	for node in hub.find_children("*", "Button", true, false):
		if node.text == "Create character": return node
	return null

func run() -> void:
	root.size = Vector2i(1260,820)
	hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	await settle()
	if not hub.book.party.is_empty():
		push_error("Test requires disposable empty user directory")
		quit(1)
		return
	hub.begin_creation()
	hub.choose_faction("Alliance")
	var race: Array = hub.book.origins.Alliance[1]
	hub.choose_race(race)
	var job: Array = hub.book.origins.classes.filter(func(value): return value[0]=="Warrior")[0]
	hub.choose_class(job)
	hub.scores = {"Strength":2,"Agility":2,"Spirit":0,"Intellect":0}
	hub.draft_racial_skill = hub.book.racial_skills(race)[0]
	hub.creation_step(4)
	await settle()
	var picker := hub.find_child("ClassOrigin",true,false) as OptionButton
	check(picker != null and picker.item_count == 4,"Four class-origin options")
	if picker == null:
		quit(1)
		return
	check(hub.find_child("StarterGear",true,false)==null,"Remove former Starting Gear picker")
	check(picker.get_item_text(0)=="Vanguard" and picker.get_item_text(1)=="Gladiator" and picker.get_item_text(2)=="Bruiser" and picker.get_item_text(3)=="Custom","Warrior origin names")
	check(finish_button().disabled,"Missing name prevents creation")
	var name_field := hub.find_child("CharacterName",true,false) as LineEdit
	name_field.text = "Origin Test Hero"
	name_field.text_changed.emit(name_field.text)
	check(not finish_button().disabled,"Preset selection valid")
	choose(picker,1)
	await settle()
	check(hub.find_child("OriginEquipment",true,false)!=null,"Gladiator alternate weapon package")
	choose(picker,3)
	await settle()
	var first := hub.find_child("OriginAbility1",true,false) as OptionButton
	var second := hub.find_child("OriginAbility2",true,false) as OptionButton
	var custom_name := hub.find_child("CustomOriginName",true,false) as LineEdit
	check(first!=null and second!=null and first.item_count==7 and second.item_count==7,"Custom has six ability choices and placeholder")
	if first==null or second==null or custom_name==null:
		quit(1)
		return
	check(finish_button().disabled,"No custom abilities prevents creation")
	choose(first,1)
	check(second.is_item_disabled(1) and finish_button().disabled,"One ability prevents creation and blocks duplicate")
	choose(second,4)
	check(first.is_item_disabled(4) and not finish_button().disabled,"Two distinct choices enable creation")
	custom_name.text = "Prisoner"
	custom_name.text_changed.emit(custom_name.text)
	var package := hub.find_child("OriginEquipment",true,false) as OptionButton
	check(package!=null and package.item_count>=3,"Custom equipment loadouts")
	if package!=null: choose(package,1)
	root.size = Vector2i(412,844)
	await settle()
	picker = hub.find_child("ClassOrigin",true,false) as OptionButton
	first = hub.find_child("OriginAbility1",true,false) as OptionButton
	second = hub.find_child("OriginAbility2",true,false) as OptionButton
	check(picker!=null and picker.selected==3 and first!=null and first.selected==1 and second!=null and second.selected==4,"Choice persists across orientation change")
	check(not finish_button().disabled,"Portrait form valid")
	await hub.create_from_draft()
	await settle()
	var actor: Dictionary = hub.book.hero()
	check(not actor.is_empty(),"Custom hero created")
	if not actor.is_empty():
		check(actor.class_origin.name=="Prisoner" and actor.class_origin.custom,"Custom name and origin saved")
		check(actor.known_abilities.size()==2 and actor.prepared.size()==2,"Two learned and prepared abilities")
		for id in actor.class_origin.gear:
			check(actor.bag.any(func(stack): return stack.id==id),"Granted gear "+id)
		var reopened := Chronicle.new()
		reopened.load_catalog()
		reopened.restore()
		check(reopened.hero().get("class_origin",{})==actor.class_origin,"Saved origin survives reopen")
		hub.go("Spells")
		await settle()
		check(hub.book.spellbook_groups(actor).size()==4,"Spellbook continues to show four tabs")
	print("Class Origin UI checks completed with ",failures," failures")
	quit(1 if failures else 0)
