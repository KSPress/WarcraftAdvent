extends RefCounted

const Rules = preload("res://scripts/four_rules.gd")
const Equipment = preload("res://scripts/equipment_rules.gd")
const Racials = preload("res://scripts/racial_abilities.gd")
const SEALS := {"righteousness": "Righteousness", "wisdom": "Wisdom", "justice": "Justice", "command": "Command"}
const ELEMENTALS := {
	"fire_elemental": ["Fire Elemental", "Spirit", 30, "Firebolt", "Immolation"],
	"earth_elemental": ["Earth Elemental", "Strength", 25, "Stone Fist", "Earth Guard"],
	"water_elemental": ["Water Elemental", "Spirit", 30, "Waterbolt", "Mending Waters"],
}

static func resource_max(actor: Dictionary) -> int:
	match actor.get("class", ""):
		"Bard", "Rogue": return 5
		"Paladin", "Primalist", "Mage", "Druid", "Warrior", "Hunter", "Priest", "Psion": return 10
	return 0

static func resource(actor: Dictionary) -> String:
	match actor.get("class", ""):
		"Bard": return "Inspire"
		"Rogue": return "Combo Points"
		"Warrior": return "Rage"
	return "Mana"

static func state(actor: Dictionary) -> Dictionary:
	var current = actor.get("kit")
	if not current is Dictionary:
		current = {}
		actor.kit = current
	current.merge({"spec": "", "pool": resource_max(actor) if resource(actor) == "Mana" else 0,
		"effects": {}, "seal": "", "totem": "", "elemental": {}, "react": false, "lay_used": false}, false)
	return current

static func adjust_resource(actor: Dictionary, amount: int) -> void:
	var data := state(actor)
	data.pool = clampi(int(data.pool) + amount, 0, resource_max(actor))

static func scale_die(actor: Dictionary) -> int:
	var stats: Dictionary = actor.get("stats", {})
	var score := maxi(int(stats.get("Spirit", 0)), int(stats.get("Agility" if actor.get("class") == "Bard" else "Strength", 0)))
	if actor.get("class") == "Rogue":
		score = int(stats.get("Agility", 0))
	if score < 5:
		return 1
	return mini(10, 2 + 2 * (score / 5))

static func scale_roll(book, actor: Dictionary) -> int:
	var die := scale_die(actor)
	return 1 if die == 1 else int((await book.rules.dice_roll(die)).total)

static func effect(target: Dictionary, id: String, label: String, values: Dictionary) -> void:
	state(target).effects[id] = values.merged({"label": label})
	if target.get("table",false) and target.has("notes"):
		var text: String = values.get("notice",id.capitalize())
		if values.has("damage_tick"): text = "%d damage per round" % values.damage_tick
		elif values.has("armor"): text = "%+d armor" % values.armor
		elif id=="ap_loss": text = "Lose 1 AP"
		elif id=="consecration": text = "%d damage per round" % values.amount
		elif values.has("amount"): text += " %d" % values.amount
		if values.get("move",0)!=0: text += " · %+d ft" % values.move
		if values.has("rounds"): text += " for %d rounds" % values.rounds
		target.notes.append(text)

static func active(actor: Dictionary) -> Dictionary:
	return actor.get("kit", {}).get("effects", {})

static func movement(actor: Dictionary) -> int:
	var base := int(actor.get("move", 30))
	var speed := base
	if base == 0 or disabled(actor) or active(actor).has("rooted"):
		return 0
	for entry: Dictionary in active(actor).values():
		if not entry.get("supply_pending", false):
			speed += int(entry.get("move", 0))
	var snare: Dictionary = active(actor).get("supply_snare", {})
	if not snare.is_empty() and not snare.get("supply_pending", false):
		return maxi(0, speed / 2)
	return maxi(5, speed)

static func attribute(actor: Dictionary, stat: String) -> int:
	var bonus := 0
	for entry: Dictionary in active(actor).values():
		if entry.get("attr", "") == stat:
			bonus += int(entry.amount)
	return bonus

static func consume_charge(actor: Dictionary, id: String) -> void:
	var effects := active(actor)
	if not effects.has(id):
		return
	effects[id].charges = int(effects[id].get("charges", 1)) - 1
	if int(effects[id].charges) <= 0:
		effects.erase(id)

static func armor_terms(book, actor: Dictionary, attacker: Dictionary = {}) -> Array:
	var terms := []
	if actor.get("kit", {}).get("seal", "") == "justice":
		var die := scale_die(actor)
		terms.append(["Seal of Justice", 1 if die == 1 else 0, 0 if die == 1 else die])
	for id in active(actor):
		var entry: Dictionary = active(actor)[id]
		if not entry.has("armor"):
			continue
		if id == "mock" and entry.get("enemy", "") != attacker.get("identity", ""):
			continue
		if id == "form" and entry.get("kind") == "bear_form":
			terms.append([entry.label, int(book.effective_stat(actor, "Agility")), 0])
			continue
		if id == "stance" and entry.get("kind") == "protective_stance":
			terms.append([entry.label, int(book.effective_stat(actor, "Strength")), 0])
			continue
		if id in ["earthbind", "devotion"] and book.actor_by_id(entry.get("source", "")).is_empty():
			continue
		terms.append([entry.label, int(entry.armor), 0])
	return terms

static func consume_defense(actor: Dictionary, armor: bool) -> void:
	for id in (["earth_shield", "sanctuary", "twirl", "morale", "frost_armor", "supply_guard", "technique_ward"] if armor else ["morale"]):
		consume_charge(actor, id)

static func hit_received(book, target: Dictionary, attacker: Dictionary, melee: bool, amount: int) -> void:
	var effects := active(target)
	if not attacker.is_empty() and melee and effects.has("thorns"):
		deal(book, attacker, int(effects.thorns.amount), target)
	if amount <= 0:
		return
	effects.erase("sleep")
	effects.erase("incapacitated")
	effects.erase("tranquility_channel")
	if effects.has("water_shield"):
		adjust_resource(target, 1)
		consume_charge(target, "water_shield")
	if melee and effects.has("lightning_shield"):
		var recoil := int(effects.lightning_shield.amount)
		if not attacker.is_empty():
			deal(book, attacker, recoil, target)
		consume_charge(target, "lightning_shield")

static func deal(book, target: Dictionary, amount: int, source: Dictionary = {}, attack: bool = false, prepared: bool = false) -> int:
	if not prepared:
		amount = Racials.outgoing(book, source, amount) + spell_outcome(book, source)
	if target.get("table",false):
		if book.resolving_table: book.table_notes.append("%d damage" % amount)
		return amount
	Racials.provoke(target)
	amount = Racials.incoming(book, target, amount, attack)
	if amount <= 0:
		return 0
	var effects := active(target)
	if effects.has("ice_block"):
		return 0
	var barrier: Dictionary = effects.get("ice_barrier", {})
	var absorbed := mini(amount, int(barrier.get("absorb", 0)))
	if absorbed > 0:
		barrier.absorb -= absorbed
		if int(barrier.absorb) == 0:
			effects.erase("ice_barrier")
	var before := int(target.hp)
	amount -= absorbed
	var applied := mini(amount, maxi(0, before - 1)) if active(target).has("lifeline") else amount
	Rules.adjust_hp(target, -applied, book.max_health(target))
	if int(target.hp) < before:
		effects.erase("sleep")
		effects.erase("incapacitated")
		effects.erase("unseen")
		effects.erase("tranquility_channel")
	return before - int(target.hp)

static func heal(book, target: Dictionary, amount: int) -> int:
	if not book.racial_spell.is_empty():
		amount += spell_outcome(book, book.racial_spell.actor)
	var before := int(target.hp)
	Rules.adjust_hp(target, amount / 2 if active(target).has("mortal_strike") else amount, book.max_health(target))
	return int(target.hp) - before

static func d20_bonus(actor: Dictionary, stat: String, attack: bool = false, melee: bool = false, weapon: bool = false) -> int:
	var sum := supply_check_bonus(actor, stat)
	var effects := active(actor)
	for id in ["inspire", "morale", "might" if stat == "Strength" else "kings" if stat == "Spirit" else "arcane_intellect" if stat == "Intellect" else "", "battle_shout" if weapon else ""]:
		if effects.has(id):
			sum += int(effects[id].amount)
			consume_charge(actor, id)
	if attack:
		if effects.has("supply_attack"):
			sum += int(effects.supply_attack.amount)
			consume_charge(actor, "supply_attack")
		sum -= int(effects.get("withering", {}).get("amount", 0))
		if melee:
			sum += int(effects.get("dance", {}).get("amount", 0))
	return sum

static func supply_check_bonus(actor: Dictionary, stat: String, consume: bool = true) -> int:
	var id := "supply_check_" + str(Rules.SKILL_STATS.get(stat, stat))
	var bonus := int(active(actor).get(id, {}).get("amount", 0))
	if consume and bonus > 0:
		consume_charge(actor, id)
	return bonus

static func dodge_bonus(actor: Dictionary, attacker: Dictionary = {}, consume: bool = true) -> int:
	var effects := active(actor)
	var total := int(effects.get("dance", {}).get("amount", 0)) + int(effects.get("morale", {}).get("amount", 0))
	if effects.get("mock", {}).get("enemy", "") == attacker.get("identity", ""):
		total += int(effects.get("mock", {}).get("amount", 0))
	total += int(effects.get("inspire", {}).get("amount", 0))
	if consume:
		consume_charge(actor, "inspire")
	return total + supply_check_bonus(actor, "Agility", consume)

static func rest(book, actor: Dictionary) -> int:
	actor.erase("bonus_armor")
	actor.erase("skill_spent")
	var count := 2 if active(actor).has("respite") else 1
	consume_charge(actor, "respite")
	if resource_max(actor) > 0:
		var data := state(actor)
		data.lay_used = false
		data.evoked = false
		data.conjured = false
		data.pool = resource_max(actor) if resource(actor) == "Mana" else 0
		active(actor).erase("victory_rush")
	if active(actor).erase("refreshment"):
		count += 1
		remove_totem(book, actor)
	return int((await book.rules.dice_roll(int(actor.healing_die), count)).total)

static func remove_totem(book, actor: Dictionary) -> void:
	var data := state(actor)
	data.totem = ""
	data.totem_rounds = 0
	data.elemental = {}
	for target: Dictionary in ([actor] if book.resolving_table else book.party):
		var effects := active(target)
		if effects.get("earthbind", {}).get("source", "") == actor.get("identity", ""):
			effects.erase("earthbind")

static func tick(book, rounds: int, only: Dictionary = {}) -> void:
	var actors: Array = [only] if only else book.party
	for turn in range(rounds):
		for actor: Dictionary in actors:
			var effects := active(actor)
			for id in effects.keys():
				var entry: Dictionary = effects[id]
				if not entry.has("rounds") or id == "tranquility_channel":
					continue
				if entry.get("supply_turn", false) and not book.encounter.is_empty():
					continue
				if entry.has("damage_tick"):
					var damage := int(entry.damage_tick)
					if id == "bleeding":
						damage += int(effects.get("mangle", {}).get("amount", 0))
					var source: Dictionary = book.actor_by_id(entry.get("source", ""))
					var previous := int(actor.hp)
					deal(book, actor, damage, source)
					mark_victory(source, actor, previous)
				if entry.has("heal_tick"):
					var healer: Dictionary = book.actor_by_id(entry.get("source", ""))
					var channel: Dictionary = active(healer).get("tranquility_channel", {})
					if id != "tranquility" or int(channel.get("rounds", 0)) > 0:
						heal(book, actor, int(entry.heal_tick))
				if id == "living_bomb" and int(entry.rounds) == 1:
					effect(actor, "bomb_ready", entry.label, {"amount": int(entry.damage_tick), "source": entry.source,
						"notice": "Resolve the blast at the table."})
				if id == "invigorate" and int(actor.healing_die) >= 2:
					heal(book, actor, int((await book.rules.dice_roll(int(actor.healing_die))).total))
				if id == "consecration":
					deal(book, actor, int(entry.amount), book.actor_by_id(entry.get("source", "")))
				entry.rounds = int(entry.rounds) - 1
				if int(entry.rounds) <= 0:
					effects.erase(id)
			actor.hp = mini(int(actor.hp), book.max_health(actor))
			var data: Dictionary = actor.get("kit", {})
			var pet: Dictionary = data.get("elemental", {})
			if not pet.is_empty():
				pet.rounds = int(pet.rounds) - 1
				if int(pet.rounds) <= 0 or int(pet.hp) <= 0:
					remove_totem(book, actor)
			elif int(data.get("totem_rounds", 0)) > 0:
				data.totem_rounds = int(data.totem_rounds) - 1
				if int(data.totem_rounds) == 0 and data.get("totem") == "earthbind":
					remove_totem(book, actor)

		for actor: Dictionary in actors:
			var channel: Dictionary = active(actor).get("tranquility_channel", {})
			if not channel.is_empty():
				channel.rounds -= 1
				if int(channel.rounds) <= 0:
					active(actor).erase("tranquility_channel")

static func pet_active(actor: Dictionary) -> bool:
	var pet: Dictionary = actor.get("kit", {}).get("elemental", {})
	return int(pet.get("hp", 0)) > 0

static func action_limit(actor: Dictionary) -> int:
	if int(actor.get("door", {}).get("failures", 0)) >= 3 or disabled(actor):
		return 0
	if actor.get("door", {}).get("active", false):
		return 1
	if pet_active(actor):
		return 4
	return 3 if actor.get("kind", "") == "Hero" or resource_max(actor) > 0 else 2

static func ap_error(book, actor: Dictionary, ap: int, companion: bool = false) -> String:
	if book.encounter.is_empty() or ap <= 0:
		return ""
	if book.turn_actor().get("identity", "") != actor.get("identity"):
		return "This ability uses AP on its owner’s turn."
	var encounter: Dictionary = book.encounter
	var spent := int(encounter.spent)
	var pet_spent := int(encounter.get("pet_spent", 0))
	var limit := maxi(0, action_limit(actor) - int(encounter.get("class_ap_loss", 0)))
	if spent + ap > limit or pet_active(actor) and (pet_spent if companion else spent - pet_spent) + ap > 3:
		return "Not enough AP in this turn’s allocation."
	return ""

static func spend_ap(book, ap: int, companion: bool = false) -> void:
	if not book.encounter.is_empty():
		book.encounter.spent += ap
		if companion:
			book.encounter.pet_spent = int(book.encounter.get("pet_spent", 0)) + ap

static func lose_ap(actor: Dictionary, label: String) -> void:
	effect(actor, "ap_loss", label, {"amount": 1})

static func begin_turn(book, actor: Dictionary) -> void:
	book.encounter.pet_spent = 0
	var effects := active(actor)
	book.encounter.class_ap_loss = int(effects.get("ap_loss", {}).get("amount", 0)) - int(effects.get("ap_gain", {}).get("amount", 0))
	for id in ["ap_loss", "ap_gain", "ice_block", "riposte_ready"]:
		effects.erase(id)
	for entry: Dictionary in effects.values():
		if entry.get("supply_turn", false):
			entry.supply_active = true
			entry.supply_pending = false

static func end_supply_turn(actor: Dictionary) -> void:
	var effects := active(actor)
	for id in effects.keys():
		if effects[id].get("supply_active", false):
			effects.erase(id)

static func check(book, actor: Dictionary, stat: String, attack: bool = false, melee: bool = false, weapon: bool = false, mode: int = 0) -> Dictionary:
	var modifier: int = book.effective_stat(actor, stat) + d20_bonus(actor, stat, attack, melee, weapon)
	if book.racial_spell.get("actor", {}).get("identity", "") == actor.get("identity", "") and not book.racial_spell.is_empty():
		modifier += int(book.racial_spell.amount)
		book.racial_spell.checked = true
	var actual_mode: int = book.rules.mode_override if book.rules.mode_override >= 0 else mode
	var result: Dictionary = await book.rules.check(modifier, mode)
	result.math = math_line(book,actor,stat,result,modifier)
	if book.resolving_table: book.table_notes.append(result.math)
	Racials.remember_check(actor, stat, modifier, actual_mode, result, 10 if attack else 0)
	return result

static func begin_spell(book, actor: Dictionary, spell: Dictionary) -> void:
	if spell.get("school", "") in ["Weapon", "Physical", "Passive", "Form"]:
		return
	var effects := active(actor)
	if not effects.has("racial_arcane"):
		return
	book.racial_spell = {"actor": actor, "amount": int(effects.racial_arcane.amount), "checked": false}
	effects.erase("racial_arcane")

static func spell_outcome(book, source: Dictionary) -> int:
	if source.is_empty() or book.racial_spell.is_empty() or book.racial_spell.checked or source.get("identity") != book.racial_spell.actor.get("identity"):
		return 0
	return int(book.racial_spell.amount)

static func finish_spell(book) -> String:
	if book.racial_spell.is_empty():
		return ""
	var note := " · Arcane Affinity +%d" % int(book.racial_spell.amount)
	book.racial_spell = {}
	return note

static func opposed(book, actor: Dictionary, target: Dictionary) -> bool:
	if target.get("table",false):
		await check(book,actor,"Spirit")
		book.table_notes.append("Compare Spirit at the table")
		return true
	return int((await check(book, actor, "Spirit")).total) > int((await check(book, target, "Spirit")).total)

static func weapon_die(book, actor: Dictionary, slot: String) -> int:
	var item: Dictionary = book.items.get(actor.equip.get(slot, ""), {})
	return int(item.get("damage", 4 if slot == "main" else 0))

static func strike(book, actor: Dictionary, target: Dictionary, stat: String, amount: int, melee: bool) -> bool:
	if int((await check(book, actor, stat, true, melee)).total) < 10:
		return false
	hurt(book, actor, target, amount, melee)
	return true

static func hurt(book, actor: Dictionary, target: Dictionary, amount: int, melee: bool) -> void:
	var extra := int(active(target).get("widow", {}).get("amount", 0))
	var total := deal(book, target, amount + extra, actor, true)
	hit_received(book, target, actor, melee, total)

static func melee_extra(book, actor: Dictionary, seal_roll: int = -1) -> int:
	var data: Dictionary = actor.get("kit", {})
	var effects := active(actor)
	var added := int(effects.get("imbue", {}).get("damage", 0)) + int(effects.get("ascension", {}).get("damage", 0))
	if data.get("seal", "") in ["righteousness", "command"]:
		added += (await scale_roll(book, actor)) if seal_roll < 0 else seal_roll
	return added

static func apply_melee_hit(book, actor: Dictionary, target: Dictionary, damage: int, shared_scale: int = -1) -> void:
	hurt(book, actor, target, damage + (await melee_extra(book, actor, shared_scale)), true)
	if actor.get("kit", {}).get("seal", "") == "wisdom":
		adjust_resource(actor, (await scale_roll(book, actor)) if shared_scale < 0 else shared_scale)
	if active(actor).get("imbue", {}).get("element", "") == "Frostbrand":
		effect(target, "frostbrand", "Frostbrand", {"move": -5, "rounds": 1})

static func cast_technique(book, actor: Dictionary, spell: Dictionary, chosen: Array) -> String:
	var error := ap_error(book, actor, spell.ap)
	if not error.is_empty():
		return error
	if int(actor.hp) <= 0 or disabled(actor) or active(actor).has("silenced"):
		return "Cannot use that technique now."
	if chosen.is_empty() and spell.target!="self": return await table_cast(book,actor,spell)
	var target: Dictionary = actor if chosen.is_empty() else chosen[0]
	spend_ap(book, spell.ap)
	begin_spell(book, actor, spell)
	var detail := "Miss"
	match spell.profile:
		"strike":
			if int((await check(book, actor, spell.stat, true)).total) >= 10:
				var amount := int((await book.rules.dice_roll(spell.die)).total)
				hurt(book, actor, target, amount, false)
				detail = "%d damage rolled" % (Racials.outgoing(book,actor,amount)+spell_outcome(book,actor))
		"heal":
			detail = "%d HP restored" % heal(book, target, int((await book.rules.dice_roll(spell.die)).total))
		"ward":
			var amount := int((await book.rules.dice_roll(spell.die)).total) + spell_outcome(book, actor)
			effect(target, "technique_ward", spell.name, {"armor": amount, "charges": 1})
			detail = "+%d armor for one hit" % amount
		"snare":
			if int((await check(book, actor, spell.stat)).total) >= 10:
				effect(target, "technique_snare", spell.name, {"move": -15, "rounds": 1})
				detail = "Slowed for one round"
		"dash":
			effect(actor, "technique_dash", spell.name, {"move": 15, "rounds": 1})
			detail = "+15 ft for one round"
	var message := "%s · %s · %s · %s%s" % [actor.name, spell.name, target.name, detail, finish_spell(book)]
	book.log_roll(message, {"owner":actor.identity,"spell":{"client_icon":spell.client_icon} if spell.has("client_icon") else {"icon":spell.get("icon","")}})
	return message

static func cast(book, actor: Dictionary, spell: Dictionary, chosen: Array, choice: String = "", investment: int = 1) -> String:
	var group: String = book.ability_group(actor, str(spell.id))
	if not group.is_empty() and not book.ability_ready(actor, str(spell.id)):
		return "Learn this ability from a class trainer first." if not book.ability_known(actor, spell.id) else "Prepare this ability after a Rest."
	if not group.is_empty() and not book.can_cast_prepared(actor, str(spell.id)):
		return "Finish preparing in the Spellbook first."
	if spell.has("profile"):
		return await cast_technique(book, actor, spell, chosen)
	if actor.get("class") in ["Mage", "Warrior", "Druid", "Rogue"]:
		return (await cast_expanded(book, actor, spell, chosen, choice, investment))
	var data := state(actor)
	var id: String = spell.id
	var name: String = spell.name
	var ap := int(spell.ap)
	var cost := clampi(investment, 1, 5) if id == "travel" else int(spell.cost)
	var error := ap_error(book, actor, ap)
	if not error.is_empty():
		return error
	if int(actor.hp) <= 0 or disabled(actor):
		return "This character cannot act right now."
	if int(data.pool) < cost:
		return "Not enough " + resource(actor) + "."
	if chosen.is_empty() and spell.target!="self": return await table_cast(book,actor,spell,choice,investment)
	if resource(actor) == "Mana" and active(actor).has("silenced") and id not in SEALS:
		return "This character’s spellcasting is interrupted."
	if id == "judgment" and str(data.seal).is_empty():
		return "Activate a Seal first."
	if id == "lay_hands" and data.lay_used:
		return "Lay on Hands is available after your next rest."
	if id == "respite" and not book.encounter.is_empty():
		return "Song of Respite is available outside encounters."
	if id == "twirl" and not data.react:
		return "Twirl follows a successful block or dodge."
	if id == "avenger" and not actor.equip.values().any(func(item_id): return int(book.items.get(item_id, {}).get("type", 0)) == 14):
		return "Equip a shield first."
	if id == "stormstrike" and weapon_die(book, actor, "off") < 2:
		return "Stormstrike requires an off-hand weapon."
	adjust_resource(actor, -cost)
	spend_ap(book, ap)
	begin_spell(book, actor, spell)
	var spirit: int = book.effective_stat(actor, "Spirit")
	var strength: int = book.effective_stat(actor, "Strength")
	var first: Dictionary = actor if chosen.is_empty() else chosen[0]
	var result := ""
	var accepts_inspire := id in ["inspire", "widow", "dance", "mock", "twirl", "invigorate",
		"morale", "heroes", "mending", "lifeline", "withering", "lullaby", "torpor", "loremaster", "enthrall", "resonating"]
	var scale := (await scale_roll(book, actor)) if accepts_inspire or id in ["judgment", "avenger", "holy_shock", "crusader", "divine_storm"] else 0
	if SEALS.has(id):
		data.seal = id
		result = "Active Seal"
	elif ELEMENTALS.has(id):
		remove_totem(book, actor)
		var bits: Array = ELEMENTALS[id]
		var stat: int = book.effective_stat(actor, bits[1])
		var health := 10 + stat
		data.totem = id
		data.elemental = {"name": bits[0], "hp": health, "max_hp": health, "move": bits[2],
			"stat": stat, "rounds": maxi(1, stat) * 10, "id": id}
		result = "%d HP · %d minutes" % [health, maxi(1, stat)]
	else:
		match id:
			"might", "kings":
				effect(first, id, name, {"amount": spirit, "charges": 1})
			"sanctuary":
				effect(first, id, name, {"armor": spirit, "charges": 1})
			"earth_shield":
				effect(first, id, name, {"armor": maxi(0, spirit), "charges": 3})
			"lightning_shield":
				effect(first, id, name, {"amount": strength, "charges": 3})
			"water_shield":
				effect(first, id, name, {"charges": 3})
			"flash", "healing_wave":
				result = "%s recovers %d HP" % [first.name, heal(book, first, 2 + spirit)]
			"lay_hands":
				data.lay_used = true
				result = "%s recovers %d HP" % [first.name, heal(book, first, book.max_health(first))]
			"holy_shock":
				if is_enemy(actor, first):
					result = "Hits" if (await strike(book, actor, first, "Spirit", spirit + scale, false)) else "Misses"
				else:
					result = "%s recovers %d HP" % [first.name, heal(book, first, spirit + scale)]
			"hammer":
				if int((await check(book, actor, "Spirit", true)).total) >= 10:
					lose_ap(first, name)
					result = "%s loses 1 AP next turn" % first.name
				else:
					result = "Misses"
			"judgment":
				if int((await check(book, actor, "Spirit", true)).total) >= 10:
					hurt(book, actor, first, spirit + (scale if data.seal in ["righteousness", "command"] else 0), false)
					if data.seal == "wisdom":
						adjust_resource(actor, scale)
					if data.seal == "justice":
						effect(first, "taunt", name, {"rounds": scale, "focus": actor.name})
					if data.seal == "command" and chosen.size() > 1:
						hurt(book, actor, chosen[1], scale, false)
					result = "Hits %s · %s" % [first.name, SEALS[data.seal]]
				else:
					result = "Misses"
			"devotion":
				for ally: Dictionary in ([actor] if book.resolving_table else book.party):
					if active(ally).get("devotion", {}).get("source", "") == actor.identity:
						active(ally).erase("devotion")
				for ally: Dictionary in chosen:
					effect(ally, id, name, {"armor": 1, "source": actor.identity})
				effect(actor, id, name, {"armor": 1, "source": actor.identity})
			"consecration", "earthbind":
				if id == "earthbind":
					remove_totem(book, actor)
					data.totem = id
					data.totem_rounds = 3
				else:
					for target: Dictionary in ([actor] if book.resolving_table else book.party):
						if active(target).get(id, {}).get("source", "") == actor.identity:
							active(target).erase(id)
				for target: Dictionary in chosen:
					effect(target, id, name, {"amount": spirit, "rounds": 3, "move": -10 if id == "earthbind" else 0, "source": actor.identity})
			"avenger", "chain_lightning", "thunderstorm", "flame_shock", "earth_shock", "frost_shock", "lightning_bolt":
				var hits := 0
				var limit := scale if id == "avenger" else 3 if id == "chain_lightning" else chosen.size()
				for target: Dictionary in chosen.slice(0, limit):
					var amount := strength if id == "earth_shock" else spirit + (2 if id == "lightning_bolt" else 0)
					if (await strike(book, actor, target, "Strength" if id == "earth_shock" else "Spirit", amount, false)):
						hits += 1
						if id in ["avenger", "earth_shock"]:
							lose_ap(target, name)
						if id == "frost_shock":
							effect(target, id, name, {"move": -5 * (spirit / 2), "rounds": 2})
						if id == "thunderstorm":
							effect(target, "push", name, {"rounds": 1, "notice": "Pushed 10 ft"})
				result = "%d hit%s" % [hits, "" if hits == 1 else "s"]
			"chain_heal", "tidal_wave":
				var restored := 0
				for target: Dictionary in chosen.slice(0, 3 if id == "chain_heal" else chosen.size()):
					if is_enemy(actor, target):
						effect(target, "push", name, {"rounds": 1, "notice": "Pushed 10 ft"})
					else:
						restored += heal(book, target, spirit)
				result = "%d total HP restored" % restored
			"imbue":
				var element := choice if choice in ["Flametongue", "Windfury", "Frostbrand"] else "Flametongue"
				effect(actor, id, element, {"damage": 2 if element == "Windfury" else 1, "rounds": 3, "element": element})
			"ascension":
				effect(actor, id, name, {"damage": strength, "rounds": 3})
			"air_form", "travel":
				effect(first, id, name, {"move": 10 if id == "air_form" else 5 * cost, "rounds": 3 if id == "air_form" else 10})
			"crusader", "divine_storm", "stormstrike", "stepping", "resonating", "twirl":
				var targets := chosen if id == "divine_storm" else chosen.slice(0, 1)
				var hit_count := 0
				for target: Dictionary in targets:
					if int((await check(book, actor, "Strength", true, true)).total) < 10:
						continue
					var main := weapon_at(book,actor,"main")
					var swing: Dictionary = await book.weapon_damage(actor,main if not main.is_empty() else {"damage":4})
					if swing.fumble: continue
					var damage := int(swing.total)
					if id == "stormstrike":
						damage += int((await book.weapon_damage(actor,weapon_at(book,actor,"off"))).total)
					if id in ["crusader", "resonating", "twirl"]:
						damage += scale
					await apply_melee_hit(book, actor, target, damage, scale if id in ["crusader", "divine_storm"] else -1)
					hit_count += 1
				if id == "crusader" and hit_count > 0 and data.seal == "command" and chosen.size() > 1:
					hurt(book, actor, chosen[1], scale, true)
				if id == "stepping" or (id == "resonating" and hit_count > 0):
					adjust_resource(actor, 1)
				if id == "twirl":
					data.react = false
					effect(actor, id, name, {"armor": scale, "charges": 1})
				result = "%d melee hit%s" % [hit_count, "" if hit_count == 1 else "s"]
			"ballad":
				if book.encounter.is_empty():
					await tick(book, 10, actor)
				adjust_resource(actor, 1)
				result = "+1 Inspire"
			"respite":
				effect(first, id, name, {"charges": 1})
			"inspire":
				effect(first, id, name, {"amount": -scale if is_enemy(actor, first) else scale, "charges": 1})
			"dance":
				effect(actor, id, name, {"amount": scale, "armor": scale, "rounds": scale})
			"mock":
				effect(actor, id, name, {"amount": scale, "armor": scale, "rounds": scale, "enemy": first.identity})
				effect(first, "taunt", name, {"focus": actor.name, "rounds": scale})
			"invigorate", "lifeline":
				effect(first, id, name, {"rounds": scale})
			"morale":
				effect(first, id, name, {"amount": scale, "armor": scale, "charges": 1})
			"heroes":
				effect(first, id, name, {"attr": choice if choice in Rules.STATS else "Spirit", "amount": scale, "rounds": scale * 10})
			"mending":
				var removed := 0
				for target: Dictionary in chosen:
					for condition in ["poison", "bleeding", "curse"]:
						if removed >= scale:
							break
						if active(target).erase(condition):
							removed += 1
				result = "%d conditions removed" % removed
			"widow", "withering", "lullaby", "torpor", "enthrall":
				var successes := 0
				var key := "sleep" if id == "lullaby" else id
				for target: Dictionary in chosen:
					if not (await opposed(book, actor, target)):
						continue
					successes += 1
					if id == "widow":
						deal(book, target, scale, actor, true)
					effect(target, key, name, {"amount": scale, "move": -5 * scale if id == "torpor" else 0,
						"rounds": scale * (50 if id == "enthrall" else 10 if id == "lullaby" else 1),
						"focus": actor.name if id == "enthrall" else ""})
				result = "%d affected" % successes
			"loremaster":
				result = "Ask the GM for %d traits" % scale
	var message := "%s · %s%s%s" % [actor.name, name, " · " + result if not result.is_empty() else " · " + str(first.name), finish_spell(book)]
	book.log_roll(message, {"owner":actor.identity,"spell":{"client_icon":spell.client_icon} if spell.has("client_icon") else {"icon":spell.get("icon","")}})
	return message

static func is_enemy(actor: Dictionary, target: Dictionary) -> bool:
	return target.get("table",false) or (actor.get("kind") == "Opponent") != (target.get("kind") == "Opponent")

static func companion_action(book, owner: Dictionary, index: int, targets: Array) -> String:
	var pet: Dictionary = state(owner).elemental
	if not pet_active(owner) or targets.is_empty():
		return "Summon a companion first."
	var error := ap_error(book, owner, 1, true)
	if not error.is_empty():
		return error
	spend_ap(book, 1, true)
	var template: Array = ELEMENTALS[pet.id]
	for target: Dictionary in targets:
		if index == 1 and pet.id == "water_elemental":
			heal(book, target, maxi(1, int(pet.stat)))
		elif index == 1 and pet.id == "earth_elemental":
			effect(target, "earth_guard", template[4], {"rounds": 1, "focus": pet.name})
		else:
			var roll: Dictionary = await book.rules.check(int(pet.stat))
			if book.resolving_table: book.table_notes.append("%d + %d (Pet) = %d" % [roll.raw, pet.stat, roll.total])
			if int(roll.total)>=10:
				hurt(book, owner, target, maxi(1, int(pet.stat)), pet.id == "earth_elemental")
			elif book.resolving_table: book.table_notes.append("Miss")
	var result := "%s · %s" % [pet.name, template[index + 3]]
	book.log_roll(result, {"owner":owner.identity,"icon":"Armor Icon"})
	return result

static func pet_armor_die(pet: Dictionary) -> int:
	return mini(10, 4 + 2 * (int(pet.stat) / 5))

static func defend_pet(book, owner: Dictionary, incoming: int, defend: bool) -> String:
	var data := state(owner)
	var pet: Dictionary = data.elemental
	if not pet_active(owner):
		return "There is no active elemental."
	var applied := incoming
	if defend:
		if pet.id == "earth_elemental":
			applied = maxi(0, incoming - int((await book.rules.dice_roll(pet_armor_die(pet))).total))
		else:
			var band := Rules.dodge_band(incoming, int(pet.stat))
			var check_result: Dictionary = (await book.rules.check(0))
			if int(check_result.raw) in range(band.x, band.y + 1):
				applied = 0
	pet.hp = maxi(0, int(pet.hp) - applied)
	var result := "%s takes %d damage · %d/%d HP" % [pet.name, applied, pet.hp, pet.max_hp]
	if int(pet.hp) == 0:
		remove_totem(book, owner)
	book.log_roll(result, {"owner":owner.identity,"icon":"Armor Icon"})
	return result

static func change_specialization(book, actor: Dictionary, spec: String) -> bool:
	var data := state(actor)
	if not spec.is_empty() and (spec == "Shared" or not book.class_kits.get(actor.get("class", ""), {}).has(spec) or book.class_stat_total(actor) < book.SPECIALIZATION_POINTS):
		book.notice = "Specialization requires five combined class points."
		return false
	if data.spec == spec:
		return true
	if titan_grip(actor) and not book.reconcile_grip(actor):
		return false
	var first_choice: bool = data.spec == ""
	data.spec = spec
	book.sync_prepared(actor)
	if not spec.is_empty():
		book.grant_keystone(actor, spec)
		if first_choice and actor.prepared.size() < book.class_capacity(actor) and book.class_kits[actor["class"]][spec][0].id not in actor.prepared:
			actor.prepared.append(book.class_kits[actor["class"]][spec][0].id)
	for id in ["form", "stance", "berserk", "bones", "shadow_dance"]:
		active(actor).erase(id)
	if data.seal != "righteousness":
		data.seal = ""
	remove_totem(book, actor)
	for ally: Dictionary in ([actor] if book.resolving_table else book.party):
		if active(ally).get("devotion", {}).get("source", "") == actor.identity:
			active(ally).erase("devotion")
	return true

static func weapon_action(book, actor: Dictionary, weapon: Dictionary, chosen: Array) -> String:
	if actor.get("class") in ["Warrior", "Rogue", "Druid", "Mage"]:
		var spell := {"id": "ordinary_weapon", "name": weapon.name, "target": "enemy", "school": "Weapon", "cost": 0, "ap": 1, "weapon": weapon}
		return (await cast_expanded(book, actor, spell, chosen, "", 1))
	if chosen.is_empty():
		return await table_cast(book,actor,{"id":"weapon_action","name":weapon.name,"weapon":weapon,"target":"enemy"})
	var error := ap_error(book, actor, 1)
	if not error.is_empty():
		return error
	if int(actor.hp) <= 0 or disabled(actor):
		return "This character cannot act right now."
	var dice: Vector2i = book.item_dice(weapon, actor)
	if dice.x < 2 or not book.item_gate(actor, weapon).is_empty():
		return "The weapon requirement is unmet."
	spend_ap(book, 1)
	var target: Dictionary = chosen[0]
	var hit := int((await check(book, actor, book.weapon_stat(weapon), true, true)).total) >= 10
	var swing: Dictionary = await book.weapon_damage(actor,weapon) if hit else {}
	if hit and swing.fumble: hit = false
	if hit:
		var sc := (await scale_roll(book, actor)) if str(state(actor).seal) != "" else -1
		await apply_melee_hit(book, actor, target, int(swing.total), sc)
		if state(actor).seal == "command" and chosen.size() > 1:
			hurt(book, actor, chosen[1], sc, true)
	var result := "%s · %s %s %s" % [actor.name, weapon.name, "hits" if hit else "misses", target.name]
	book.log_roll(result, {"owner":actor.identity,"icon":"Attack Icon"})
	return result

const COMBO_SPENDERS := ["backstab", "eviscerate", "expose_armor", "envenom", "between_eyes"]
const DRUID_HEALS := ["rejuvenation", "regrowth", "tranquility"]

static func disabled(actor: Dictionary) -> bool:
	return active(actor).keys().any(func(id): return id in ["sleep", "ice_block", "incapacitated"])

static func titan_grip(actor: Dictionary) -> bool:
	return actor.get("class") == "Warrior" and actor.get("kit", {}).get("spec") == "Fury" and "titans_grip" in actor.get("prepared", [])

static func combat_reset(actor: Dictionary, ending: bool = false) -> void:
	if actor.get("class") in ["Warrior", "Rogue"]:
		state(actor).pool = 0
		for id in ["victory_rush", "riposte_ready", "bones", "shadow_dance"]:
			active(actor).erase(id)
	if ending:
		active(actor).erase("ice_block")
		active(actor).erase("unseen")

static func mark_victory(actor: Dictionary, target: Dictionary, previous: int) -> void:
	if actor.get("class") == "Warrior" and is_enemy(actor, target) and previous > 0 and int(target.hp) == 0:
		effect(actor, "victory_rush", "Victory Rush ready", {"rounds": 2})

static func roll_mode_for(actor: Dictionary, label: String, mode: int) -> int:
	if not label.to_lower().contains("stealth"):
		return mode
	var effects := active(actor)
	var hidden := effects.has("supply_conceal")
	if hidden:
		consume_charge(actor, "supply_conceal")
	return 1 if mode == 0 and (hidden or effects.has("cloak") or effects.has("distract")) else mode

static func travel_choices(book, actor: Dictionary) -> Array:
	var score := maxi(int(book.effective_stat(actor, "Spirit")), int(book.effective_stat(actor, "Agility")))
	var choices := ["Terrestrial"]
	if score >= 5:
		choices.append("Aquatic")
	if score >= 10:
		choices.append("Flight")
	return choices

static func combo_roll(book, actor: Dictionary, points: int) -> int:
	var die := scale_die(actor)
	return points if die == 1 else int((await book.rules.dice_roll(die, points)).total)

static func weapon_at(book, actor: Dictionary, slot: String) -> Dictionary:
	var item: Dictionary = book.items.get(actor.equip.get(slot, ""), {})
	return {} if int(item.get("type", 0)) == 14 or not book.item_gate(actor, item).is_empty() else item

static func active_form(actor: Dictionary) -> String:
	return active(actor).get("form", {}).get("kind", "")

static func natural_weapon(actor: Dictionary) -> bool:
	return active_form(actor) in ["cat_form", "bear_form"]

static func natural_profile(actor: Dictionary) -> Dictionary:
	return {"name": "Cat claws" if active_form(actor) == "cat_form" else "Bear claws", "damage": 6,
		"stat": "Agility", "type": 13, "natural": true}

static func hit_armor(book, target: Dictionary, actor: Dictionary, amount: int, melee: bool) -> int:
	amount = Racials.outgoing(book, actor, amount) + spell_outcome(book, actor)
	if target.get("table",false): return deal(book,target,amount,actor,true,true)
	var reduction: int = (await book.roll_reduction(target, actor)).total
	consume_defense(target, true)
	var before := int(target.hp)
	var damage := deal(book, target, maxi(0, amount - maxi(0, reduction)), actor, true, true)
	if target.get("class") == "Bard" and damage < amount:
		state(target).react = true
	hit_received(book, target, actor, melee, damage)
	mark_victory(actor, target, before)
	return damage

static func available_maneuver(book, actor: Dictionary, spell: Dictionary, target: Dictionary, points: int) -> String:
	var id: String = spell.id
	var effects := active(actor)
	if id in ["backstab", "pickpocket", "sap", "garrote", "ambush"] and not (effects.has("unseen") or effects.has("shadow_dance")):
		return "Become unseen first."
	if id in COMBO_SPENDERS and (points < 1 or points > int(state(actor).pool)):
		return "Choose from your available Combo Points."
	if id in ["rampage", "mutilate", "killing_spree"] and (not Equipment.is_weapon(weapon_at(book, actor, "main")) or not Equipment.is_weapon(weapon_at(book, actor, "off"))):
		return "Equip two melee weapons first."
	if id in ["mangle", "swipe", "maul", "berserk"] and not natural_weapon(actor):
		return "Requires Cat Form or Bear Form."
	if id == "shield_slam" and not actor.equip.values().any(func(item_id): return int(book.items.get(item_id, {}).get("type", 0)) == 14):
		return "Equip a shield first."
	if id == "swiftmend" and not DRUID_HEALS.any(func(heal_id): return active(target).has(heal_id)):
		return "Requires a recurring Druid heal."
	if id == "conjure_refreshment" and state(actor).get("conjured", false) or id == "evocation" and state(actor).get("evoked", false):
		return "This ability is available again after resting."
	return ""

static func cast_expanded(book, actor: Dictionary, spell: Dictionary, chosen: Array, choice: String, points: int) -> String:
	var id: String = spell.id
	var name: String = spell.name
	var data := state(actor)
	var effects := active(actor)
	var first: Dictionary = actor if chosen.is_empty() else chosen[0]
	var bones: int = effects.get("bones", {}).get("amount", 0)
	var ap := maxi(0, int(spell.ap) - (1 if bones == 5 and id in COMBO_SPENDERS else 0))
	var error := ap_error(book, actor, ap)
	if not error.is_empty():
		return error
	if int(actor.hp) <= 0 or disabled(actor):
		return "This character cannot act right now."
	if chosen.is_empty() and spell.target!="self": return await table_cast(book,actor,spell,choice,points)
	if int(data.pool) < int(spell.cost):
		return "Not enough " + resource(actor) + "."
	if effects.has("silenced") and resource(actor) == "Mana" and id not in ["ordinary_weapon", "cat_form", "bear_form", "travel_form", "end_form", "mangle", "swipe", "maul", "berserk"]:
		return "This character’s spellcasting is interrupted."
	error = available_maneuver(book, actor, spell, first, points)
	if not error.is_empty():
		return error
	if id == "ordinary_weapon":
		var weapon: Dictionary = spell.weapon
		if int(book.item_dice(weapon, actor).x) < 2 or not book.item_gate(actor, weapon).is_empty():
			return "The weapon requirement is unmet."
	adjust_resource(actor, -int(spell.cost))
	spend_ap(book, ap)
	begin_spell(book, actor, spell)
	if id != "tranquility":
		effects.erase("tranquility_channel")
	var result := ""
	match str(actor.get("class")):
		"Mage":
			result = (await cast_mage(book, actor, spell, chosen, first))
		"Warrior":
			result = (await cast_warrior(book, actor, spell, chosen, first))
		"Druid":
			result = (await cast_druid(book, actor, spell, chosen, first, choice))
		"Rogue":
			result = (await cast_rogue(book, actor, spell, chosen, first, points, bones))
	if first.get("table",false) and result.is_empty() and not active(first) and book.table_notes.size()==1 and book.table_notes[0].contains(" = "):
		result = "Miss"
	var message := "%s · %s%s%s" % [actor.name, name, " · " + result if not result.is_empty() else "", finish_spell(book)]
	book.log_roll(message, {"owner":actor.identity,"spell":{"client_icon":spell.client_icon} if spell.has("client_icon") else {"icon":spell.get("icon","")}})
	return message

static func timed_damage(target: Dictionary, actor: Dictionary, id: String, name: String, amount: int, rounds: int, move: int = 0) -> void:
	effect(target, id, name, {"damage_tick": amount, "rounds": rounds, "source": actor.identity, "move": move})

static func timed_healing(target: Dictionary, actor: Dictionary, id: String, name: String, amount: int, rounds: int) -> void:
	effect(target, id, name, {"heal_tick": amount, "rounds": rounds, "source": actor.identity})

static func cast_mage(book, actor: Dictionary, spell: Dictionary, targets: Array, first: Dictionary) -> String:
	var id: String = spell.id
	var name: String = spell.name
	var intellect := maxi(1, int(book.effective_stat(actor, "Intellect")))
	var affinity := spell_outcome(book, actor)
	match id:
		"ordinary_weapon":
			return (await weapon_hit(book, actor, first, spell.weapon, 0))
		"arcane_intellect":
			effect(first, id, name, {"amount": intellect + affinity, "charges": 1})
		"frost_armor":
			effect(first, id, name, {"armor": intellect + affinity, "charges": 1})
		"conjure_refreshment":
			state(actor).conjured = true
			for ally: Dictionary in targets:
				effect(ally, "refreshment", name, {"notice": "Add one Health Die at your next rest"})
		"blink":
			return "Teleport up to %d ft" % ((intellect + affinity) * 5)
		"counterspell":
			effect(first, "silenced", name, {"rounds": 2})
			return "%s’s declared cast is interrupted" % first.name
		"polymorph":
			if first.get("table",false):
				await check(book,actor,"Intellect")
				return "Compare with Spirit · Incapacitated for 2 rounds on success"
			if int((await check(book, actor, "Intellect")).total) <= int((await check(book, first, "Spirit")).total):
				return "Resisted"
			effect(first, "incapacitated", name, {"rounds": 2})
		"evocation":
			state(actor).evoked = true
			var before: int = state(actor).pool
			adjust_resource(actor, 3 + affinity)
			return "%d Mana restored" % (int(state(actor).pool) - before)
		"slow_time":
			for target: Dictionary in targets:
				if is_enemy(actor, target):
					lose_ap(target, name)
				else:
					effect(target, "ap_gain", name, {"amount": 1})
		"frost_nova":
			for target: Dictionary in targets:
				effect(target, "rooted", name, {"rounds": 1})
		"ice_barrier":
			var absorption := 3 + intellect + affinity
			effect(actor, id, name, {"rounds": 2, "absorb": absorption, "notice": "%d damage absorption on cast" % absorption})
		"ice_block":
			effect(actor, id, name, {} if not book.encounter.is_empty() else {"rounds": 1})
		"ignite", "living_bomb", "flamestrike", "blizzard":
			for target: Dictionary in targets:
				if int((await check(book, actor, "Intellect", true)).total) >= 10:
					timed_damage(target, actor, id, name, intellect, 3 if id == "blizzard" else 2, -10 if id == "blizzard" else 0)
		_:
			var damage: int = {"fireball": 2 + intellect, "fire_blast": 3 + intellect, "frostbolt": intellect,
				"cone_cold": 1 + intellect, "pyroblast": 6 + 2 * intellect}.get(id, 0)
			for target: Dictionary in targets:
				if int((await check(book, actor, "Intellect", true)).total) >= 10:
					await hit_armor(book, target, actor, damage, false)
					if id in ["frostbolt", "cone_cold"]:
						effect(target, "mage_slow", name, {"rounds": 2, "move": -10})
	return ""

static func detonate(book, actor: Dictionary, carrier: Dictionary, targets: Array) -> String:
	var bomb: Dictionary = active(carrier).get("bomb_ready", {})
	if bomb.get("source", "") != actor.identity:
		return "Select foes adjacent to the bomb."
	active(carrier).erase("bomb_ready")
	var damage := 0
	for target: Dictionary in targets:
		if target != carrier and is_enemy(actor, target):
			damage += (await hit_armor(book, target, actor, int(bomb.amount), false))
	var message := "%s · Living Bomb detonated · %d damage" % [carrier.name, damage]
	book.log_roll(message, {"owner":actor.identity,"icon":"Attack Icon"})
	return message

static func weapon_roll(book, actor: Dictionary, target: Dictionary, weapon: Dictionary, extra: int) -> int:
	var effects := active(actor)
	var natural: bool = weapon.get("natural", false)
	var melee: bool = int(weapon.get("type", 13)) not in [15, 25, 26]
	# The stat applies to the attack check. Abilities supply their own damage bonuses.
	var weapon_stat: String = weapon.get("stat","Strength")
	if natural or actor.get("class")=="Rogue": weapon_stat = "Agility"
	elif actor.get("class")=="Warrior" and melee:
		weapon_stat = "Agility" if book.effective_stat(actor,"Agility")>book.effective_stat(actor,"Strength") else "Strength"
	var bones := int(effects.get("bones", {}).get("amount", 0))
	var advantage := bones == 4 or (natural and effects.has("berserk"))
	if int((await check(book, actor, weapon_stat, true, melee, true, 1 if advantage else 0)).total) < 10:
		return -1
	var swing: Dictionary = await book.weapon_damage(actor,weapon if not weapon.is_empty() else {"damage":4})
	if swing.fumble: return -1
	var damage := int(swing.total) + extra
	if natural and effects.has("berserk"):
		damage += int(book.effective_stat(actor, "Agility"))
	var mark: Dictionary = active(target).get("vendetta", {})
	if mark.get("source", "") == actor.identity:
		damage += int(mark.amount)
	damage += int(effects.get("poison_imbuement", {}).get("amount", 0))
	if bones == 2:
		damage += 2
	return damage

static func weapon_hit(book, actor: Dictionary, target: Dictionary, weapon: Dictionary, extra: int) -> String:
	var rolled := (await weapon_roll(book, actor, target, weapon, extra))
	if rolled < 0:
		return "Misses " + str(target.name)
	var melee: bool = int(weapon.get("type", 13)) not in [15, 25, 26]
	return "%s takes %d damage" % [target.name, (await hit_armor(book, target, actor, rolled, melee))]

static func cast_warrior(book, actor: Dictionary, spell: Dictionary, targets: Array, first: Dictionary) -> String:
	var id: String = spell.id
	var name: String = spell.name
	var strength := maxi(0, int(book.effective_stat(actor, "Strength")))
	var effects := active(actor)
	match id:
		"battle_stance", "berserker_stance", "protective_stance":
			var values := {"kind": id}
			if id == "protective_stance":
				values.armor = strength
			effect(actor, "stance", name, values)
		"battle_shout":
			effect(first, id, name, {"amount": strength, "charges": 1})
		"victory_rush":
			effects.erase(id)
			return "%d Health restored" % heal(book, actor, 2 + strength / 2)
		"taunt":
			effect(first, id, name, {"focus": actor.name, "rounds": 1})
		"shield_slam", "thunder_clap", "shockwave":
			for target: Dictionary in targets:
				if int((await check(book, actor, "Strength", true, id != "shockwave")).total) >= 10:
					await hit_armor(book, target, actor, maxi(1, strength + (2 if id == "shield_slam" else 3 if id == "shockwave" else 0)), id == "shield_slam")
					if id == "thunder_clap":
						effect(target, id, name, {"rounds": 2, "move": -10})
					else:
						lose_ap(target, name)
		_:
			var weapon: Dictionary = spell.get("weapon", weapon_at(book, actor, "main"))
			var messages := PackedStringArray()
			if id == "charge":
				var before := int(state(actor).pool)
				adjust_resource(actor,3)
				messages.append("%d ft · +%d Rage" % [strength*5,int(state(actor).pool)-before])
			var bonus: int = {"heroic_strike": strength, "execute": strength * 2, "mortal_strike": strength, "rampage": strength}.get(id, 0)
			for target: Dictionary in targets.slice(0, 2 if id == "cleave" else targets.size()):
				var rolled := (await weapon_roll(book, actor, target, weapon, bonus))
				if rolled >= 0:
					var melee: bool = int(weapon.get("type", 13)) not in [15, 25, 26]
					var damage := (await hit_armor(book, target, actor, rolled, melee))
					messages.append("%s takes %d" % [target.name, damage])
					match id:
						"ordinary_weapon":
							adjust_resource(actor, 2 if effects.get("stance", {}).get("kind", "") == "berserker_stance" else 1)
						"rend": timed_damage(target, actor, "bleeding", name, maxi(1, strength / 2), 3)
						"mortal_strike": effect(target, id, name, {"rounds": 2})
						"bloodthirst": heal(book, actor, 2 + strength / 2)
				else:
					messages.append("Misses " + str(target.name))
				if id == "rampage":
					messages.append((await weapon_hit(book, actor, target, weapon_at(book, actor, "off"), bonus)))
			return " · ".join(messages)
	return ""

static func cast_druid(book, actor: Dictionary, spell: Dictionary, targets: Array, first: Dictionary, choice: String) -> String:
	var id: String = spell.id
	var name: String = spell.name
	var spirit := maxi(0, int(book.effective_stat(actor, "Spirit")))
	var agility := maxi(0, int(book.effective_stat(actor, "Agility")))
	var form := active_form(actor)
	var spell_bonus := spirit if form == "astral_form" else 0
	var healing := maxi(1, spirit) + (spirit if form == "treant_form" else 0)
	match id:
		"ordinary_weapon":
			return (await weapon_hit(book, actor, first, spell.weapon, 0))
		"end_form":
			active(actor).erase("form")
			active(actor).erase("berserk")
		"cat_form", "bear_form", "travel_form", "astral_form", "treant_form":
			var values := {"kind": id}
			if id == "cat_form":
				values.move = 10
			if id == "bear_form":
				values.armor = agility
			if id == "travel_form":
				var choices := travel_choices(book, actor)
				var kind := choice if choice in choices else "Terrestrial"
				values.notice = kind
				values.move = 20 if kind == "Flight" else 15
			effect(actor, "form", name, values)
			if not natural_weapon(actor):
				active(actor).erase("berserk")
		"thorns":
			effect(first, id, name, {"rounds": 3, "amount": spirit})
		"entangling_roots":
			effect(first, "rooted", name, {"rounds": 2})
		"berserk":
			effect(actor, id, name, {"rounds": 3})
		"mangle", "swipe", "maul":
			var messages := PackedStringArray()
			for target: Dictionary in targets:
				var damage := (await weapon_roll(book, actor, target, natural_profile(actor), agility * (2 if id == "maul" else 1)))
				if damage < 0:
					messages.append("Misses " + str(target.name))
					continue
				messages.append("%s takes %d" % [target.name, (await hit_armor(book, target, actor, damage, true))])
				if id == "mangle":
					effect(target, id, name, {"amount": maxi(1, agility / 2), "rounds": 3})
			return " · ".join(messages)
		"healing_touch":
			return "%s recovers %d HP" % [first.name, heal(book, first, 2 + healing)]
		"rejuvenation", "regrowth":
			timed_healing(first, actor, id, name, healing, 3 if id == "rejuvenation" else 2)
			if id == "regrowth":
				return "%s recovers %d HP" % [first.name, heal(book, first, 3 + healing)]
		"swiftmend":
			for heal_id in DRUID_HEALS:
				if active(first).erase(heal_id):
					break
			return "%s recovers %d HP" % [first.name, heal(book, first, 4 + spirit + healing)]
		"tranquility":
			effect(actor, "tranquility_channel", name, {"rounds": 2, "notice": "Channeling"})
			for target: Dictionary in targets:
				timed_healing(target, actor, id, name, 2 + healing, 2)
		_:
			var base: int = 2 if id == "wrath" else 0 if id == "moonfire" else 5
			for target: Dictionary in targets:
				if int((await check(book, actor, "Spirit", true)).total) >= 10:
					await hit_armor(book, target, actor, maxi(1, spirit + base + spell_bonus), false)
					if id == "moonfire":
						timed_damage(target, actor, id, name, maxi(1, spirit + spell_bonus), 2)
	return ""

static func cast_rogue(book, actor: Dictionary, spell: Dictionary, targets: Array, first: Dictionary, points: int, bones: int) -> String:
	var id: String = spell.id
	var name: String = spell.name
	var agility := maxi(0, int(book.effective_stat(actor, "Agility")))
	var effects := active(actor)
	match id:
		"cloak", "vanish":
			if id == "cloak":
				effect(actor, "cloak", name, {"rounds": 3, "notice": "Advantage on Stealth"})
			if int((await check(book, actor, "Agility", false, false, false, 1)).total) >= 10:
				effect(actor, "unseen", "Unseen", {})
				return "Unseen"
			return "Detected"
		"pickpocket", "sap":
			if first.get("table",false):
				await check(book,actor,"Agility")
				return "Compare with Spirit at the table"
			if int((await check(book, actor, "Agility")).total) <= int((await check(book, first, "Spirit")).total):
				effects.erase("unseen")
				return "Detected"
			if id == "sap":
				effect(first, "incapacitated", name, {"rounds": 2})
			else:
				return "Success · GM awards the item"
		"distract":
			for ally: Dictionary in ([actor] if book.resolving_table else book.party):
				if not is_enemy(actor, ally):
					effect(ally, id, name, {"rounds": 1, "notice": "Stealth advantage against " + str(first.name)})
		"expose_armor":
			adjust_resource(actor, -points)
			effect(first, id, name, {"armor": -(await combo_roll(book, actor, points)), "rounds": 2})
		"shadow_dance":
			effect(actor, id, name, {"rounds": 2, "notice": "Unseen abilities available"})
		"poison_imbuement":
			effect(actor, id, name, {"rounds": 3, "amount": maxi(1, agility / 2)})
		"vendetta":
			effect(first, id, name, {"rounds": 3, "amount": agility, "source": actor.identity})
		"roll_bones":
			var roll := int((await book.rules.dice_roll(6)).total)
			var titles := ["Buried Treasure", "Broadside", "Grand Melee", "Ruthless Precision", "True Bearing", "Skull and Crossbones"]
			var bonuses := ["+1 Combo Point on a generator hit", "+2 weapon damage", "Heal 2 HP on weapon hits",
				"Advantage on weapon attacks", "Spend 1 fewer AP on a Combo spender", "One extra off-hand strike per action"]
			effect(actor, "bones", titles[roll - 1], {"rounds": 3, "amount": roll, "notice": bonuses[roll - 1]})
			return "%d · %s" % [roll, titles[roll - 1]]
		_:
			effects.erase("unseen")
			if id == "riposte":
				effects.erase("riposte_ready")
			var main: Dictionary = spell.get("weapon", weapon_at(book, actor, "main"))
			var off := weapon_at(book, actor, "off")
			var attacks := 4 if id == "killing_spree" else 2 if id == "mutilate" else 1
			if bones == 6 and Equipment.is_weapon(off):
				attacks += 1
			var results := PackedStringArray()
			for index in range(attacks):
				var target: Dictionary = targets[index % targets.size()]
				var damage := (await weapon_roll(book, actor, target, main if index % 2 == 0 else off, agility if id == "ambush" else 0))
				if damage < 0:
					results.append("Misses " + str(target.name))
					continue
				if index == 0 and id in COMBO_SPENDERS:
					adjust_resource(actor, -points)
					damage += (await combo_roll(book, actor, points))
				results.append("%s takes %d" % [target.name, (await hit_armor(book, target, actor, damage, int(main.get("type", 13)) not in [15, 25, 26]))])
				if id in ["sinister_strike", "mutilate", "ambush"]:
					adjust_resource(actor, (2 if id == "ambush" else 1) + (1 if bones == 1 else 0))
				if bones == 3:
					heal(book, actor, 2)
				if id == "garrote":
					timed_damage(target, actor, "bleeding", name, maxi(1, agility / 2), 2)
					effect(target, "silenced", name, {"rounds": 2})
				if id == "between_eyes" and index == 0:
					effect(target, "incapacitated", name, {"rounds": 1})
			return " · ".join(results)
	return ""


# External effects produce table instructions, never a character or saved target.
static func table_result() -> Dictionary:
	return {"table":true,"name":"Target","identity":"","kit":{"effects":{}}}

static func cooling(actor: Dictionary, id: String) -> bool:
	var flag: String = {"lay_hands":"lay_used","evocation":"evoked","conjure_refreshment":"conjured"}.get(id,"")
	return flag != "" and actor.get("kit",{}).get(flag,false)

static func math_line(book, actor: Dictionary, stat: String, result: Dictionary, modifier: int) -> String:
	var key: String = Rules.SKILL_STATS.get(stat,stat)
	var base := int(actor.stats.get(key,0))
	var boost := attribute(actor,key) + int(actor.get("temporary",{}).get(key,0))
	var gear := int(book.effective_stat(actor,stat)) - base - boost
	var text := str(result.raw)
	if result.get("rolls",[]).size()>1: text = str(result.rolls)+" kept "+text
	for term in [[base,key.left(3).to_upper()],[gear,"Gear"],[modifier-base-gear,"Spell"]]:
		if term[1] in ["Gear","Spell"] and term[0]==0: continue
		text += (" + " if term[0]>=0 else " − ") + str(absi(term[0])) + " (" + term[1] + ")"
	return text+" = "+str(result.total)

static func table_cast(book, actor: Dictionary, spell: Dictionary, choice: String = "", points: int = 1) -> String:
	if cooling(actor,spell.id): return "Rest to use this ability again."
	var external := table_result()
	var outside: bool = spell.target in ["enemy","enemies"] or spell.id=="lullaby" or choice in ["Damage","Penalty"]
	var subjects := [external] if outside else [actor]
	var message: String
	book.table_notes.clear()
	external.notes = book.table_notes
	book.resolving_table = true
	var previous = book.roll_log.front() if book.roll_log else null
	match spell.id:
		"weapon_action": message = await weapon_action(book,actor,spell.weapon,subjects)
		"elemental_action": message = await companion_action(book,actor,spell.index,subjects)
		_: message = await cast(book,actor,spell,subjects,choice,points)
	book.resolving_table = false
	book.table_notes.clear()
	if book.roll_log and not is_same(previous,book.roll_log.front()):
		return book.roll_log.front().text
	return message

