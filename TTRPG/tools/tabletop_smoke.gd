extends SceneTree
const Kit = preload("res://scripts/class_kit.gd")
const Race = preload("res://scripts/racial_abilities.gd")
var hub
var failed := 0
var book
var actor
func _initialize():
	run.call_deferred()

func verify(ok,what):
	if not ok:
		failed += 1
		push_error(what)

func faces(side,count):
	var result = []
	result.resize(count)
	result.fill(13 if side==20 else 2)
	return result

func cast_spell(id):
	var group = book.ability_group(actor,id)
	var spell = book.class_kits[actor["class"]][group].filter(func(s): return s.id==id)[0]
	actor.known_abilities=[id]
	actor.prepared=[id]
	Kit.state(actor).spec=group
	await hub.use_prepared(actor,spell)
	verify(not hub.get_children().any(func(c):return c is ConfirmationDialog),"Unexpected prompt for "+id)
	return book.notice

func run():
	hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	book=hub.book
	book.party.clear()
	var race = book.origins.Alliance.filter(func(r):return r[0]=="Dwarf")[0]
	await book.create_hero("Test","Alliance",race,book.origins.classes[0],{"Strength":3,"Agility":2,"Spirit":0,"Intellect":0},"9")
	book.rules.throw_faces=faces
	hub.go("Party")
	for i in range(4): await process_frame
	actor=book.hero()
	var other=actor.duplicate(true)
	other.identity="other"
	book.party.append(other)
	var snapshot=other.duplicate(true)
	var hp=actor.hp
	Kit.state(actor).pool = 0
	actor.equip.main = "25"
	await cast_spell("charge")
	verify(actor.hp==hp and Kit.state(actor).pool==3 and "takes 2" in book.notice and "15 ft" in book.notice and "(STR)" in book.notice,book.notice)
	await cast_spell("heroic_strike")
	verify(Kit.state(actor).pool==1 and "takes 5" in book.notice, "Heroic Strike must add Strength once: "+book.notice)
	book.rules.throw_faces = func(_side,_count): return [1]
	await cast_spell("charge")
	verify(Kit.state(actor).pool==4 and "Miss" in book.notice, "Charge must grant Rage before the attack: "+book.notice)
	book.rules.throw_faces = faces
	var stone=Race.entries(book,"Dwarf")[0]
	await hub.tabletop.resolve_racial(actor,stone,"",[])
	verify(Race.state(actor).used.has("stone_form"),"Stone Form cooldown missing")
	await hub.tabletop.rest(actor)
	verify(not Race.state(actor).used and not actor.preparing,"Rest did not restore casting")
	await hub.panes.adjust_stat("Strength",1)
	for i in range(4): await process_frame
	verify(actor.stats.Strength==4,"Stat plus")
	hub.panes.adjust_stat("Strength",-1)
	for i in range(4): await process_frame
	verify(actor.stats.Strength==3,"Stat minus")
	hub.panes.dismiss()
	Kit.effect(actor,"might","Might",{"amount":2,"charges":1})
	await hub.tabletop.stat_roll(actor,"Strength")
	verify("13 + 3 (STR) + 2 (Spell) = 18" in book.roll_log.front().text and not Kit.active(actor).has("might"),book.notice)
	actor["class"]="Mage"
	actor.primary="Intellect"
	actor.secondary="Spirit"
	actor.stats.Intellect=8
	actor.stats.Spirit=7
	Kit.state(actor).pool=10
	await cast_spell("fireball")
	verify("damage" in book.notice and Kit.state(actor).pool<10,book.notice)
	await cast_spell("frost_armor")
	verify(Kit.active(actor).has("frost_armor"),book.notice)
	await cast_spell("evocation")
	verify(Kit.cooling(actor,"evocation"),book.notice)
	await cast_spell("evocation")
	verify("Rest" in book.notice,book.notice)
	await hub.tabletop.rest(actor)
	verify(not Kit.cooling(actor,"evocation") and Kit.state(actor).pool==10,"Mage cooldown")
	actor["class"]="Primalist"
	actor.hp=2
	await cast_spell("healing_wave")
	verify(actor.hp>2,book.notice)
	await cast_spell("earth_shield")
	verify(Kit.active(actor).get("earth_shield",{}).get("charges",0)==3,book.notice)
	verify(other==snapshot,"Another character changed")
	var stored=book.snapshot().duplicate(true)
	stored.party.push_front({"kind":"Opponent"})
	stored.active=1
	stored.encounter={"spent":3}
	book.apply_snapshot(stored)
	verify(book.hero().identity==actor.identity and book.party.size()==2 and book.encounter.is_empty() and book.retired_opponents.size()==1,"Legacy migration")
	print("Tabletop checks completed with ",failed," failures")
	quit(1 if failed else 0)
