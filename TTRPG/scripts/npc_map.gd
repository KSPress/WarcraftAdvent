extends RefCounted

const TYPES := {
	"Quests":"inv_misc_note_01", "Class trainers":"inv_misc_book_09",
	"Profession trainers":"trade_blacksmithing", "Other trainers":"inv_misc_book_06",
	"Innkeepers":"inv_misc_rune_01", "Flight masters":"ability_mount_gryphon_01",
	"General goods":"inv_misc_bag_09", "Armor & repairs":"trade_blacksmithing",
	"Weapons":"inv_sword_04", "Food & drink":"inv_misc_food_15",
	"Trade supplies":"inv_misc_wrench_01", "Other vendors":"inv_misc_coin_01",
	"Bankers":"inv_misc_key_01", "Auctioneers":"inv_hammer_01",
	"Stable masters":"ability_mount_ridinghorse", "Other NPCs":"inv_misc_map_01"
}
const VENDORS := ["General goods","Armor & repairs","Weapons","Food & drink","Trade supplies","Other vendors"]
const TRAINERS := ["Class trainers","Profession trainers","Other trainers"]

static func job(ui, npc: Dictionary) -> String:
	var title: String = npc.get("teaches",ui.book.class_training.trainers.get(str(int(npc.id)),""))
	if title == "" and "Trainer" in npc.role:
		for name in ui.book.SCHOOL_ART:
			if name+" Trainer" in npc.role: return name
		if "Warlock Trainer" in npc.role or npc.name=="Warlock Trainer": return "Warlock"
		if "Shaman Trainer" in npc.role: return "Primalist"
	if title in ["Mage","Rogue"] and ui.book.trainer_for(ui.book.hero(),npc):
		return ui.book.hero().get("class",title)
	return title

static func roles(ui, npc: Dictionary) -> Array:
	var result := []
	var role: String = npc.role
	var trade: String = npc.get("vendor_type",role).to_lower()
	if not npc.start.is_empty() or not npc.end.is_empty(): result.append("Quests")
	if job(ui,npc)!="": result.append("Class trainers")
	elif "Trainer" in role:
		result.append("Profession trainers" if ui.services.profession(npc)!="" else "Other trainers")
	for service in ["Innkeeper","Flight master","Banker","Auctioneer","Stable master"]:
		if service.to_lower() in role.to_lower(): result.append(service+"s")
	if not npc.shop.is_empty() or "Vendor" in role or "Repair" in role:
		if "general" in trade: result.append("General goods")
		elif "weapon" in trade or "gunsmith" in trade or "bowyer" in trade: result.append("Weapons")
		elif "armor" in trade or "armour" in trade or "blacksmith" in trade or "Repair" in role: result.append("Armor & repairs")
		elif "food" in trade or "drink" in trade or "baker" in trade or "fruit" in trade or "meat" in trade or "bread" in trade: result.append("Food & drink")
		elif "supplies" in trade or "trade goods" in trade or "reagent" in trade: result.append("Trade supplies")
		else: result.append("Other vendors")
	if result.is_empty(): result.append("Other NPCs")
	return result

static func icon(ui, npc: Dictionary, group: String) -> Texture2D:
	if group == "Class trainers":
		ui.panes.load_art()
		var title := job(ui,npc)
		if title=="Warlock": return ui.texture("res://assets/portraits/warlock.webp")
		return ui.panes.class_badge(("Rouge" if title=="Rogue" else title)+" Icon")
	var key: String = TYPES[group]
	if group == "Profession trainers":
		var profession: String = ui.services.profession(npc)
		key = ui.services.TRADES[profession][0]
	return ui.texture(ui.icon_path(key))
