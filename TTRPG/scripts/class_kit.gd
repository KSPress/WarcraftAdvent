extends RefCounted

const Rules = preload("res://scripts/four_rules.gd")
const Equipment = preload("res://scripts/equipment_rules.gd")
const SEALS := {"righteousness": "Righteousness", "wisdom": "Wisdom", "justice": "Justice", "command": "Command"}
const ELEMENTALS := {
	"fire_elemental": ["Fire Elemental", "Spirit", 30, "Firebolt", "Immolation"],
	"earth_elemental": ["Earth Elemental", "Strength", 25, "Stone Fist", "Earth Guard"],
	"water_elemental": ["Water Elemental", "Spirit", 30, "Waterbolt", "Mending Waters"],
}

static func resource_max(actor: Dictionary) -> int:
	match actor.get("class", ""):
		"Bard": return 5
		"Paladin", "Primalist": return 10
	return 0

static func resource(actor: Dictionary) -> String:
	return "Inspire" if actor.get("class") == "Bard" else "Mana"

static func state(actor: Dictionary) -> Dictionary:
	var current = actor.get("kit")
	if not current is Dictionary:
		current = {}
		actor.kit = current
	current.merge({"spec": "", "pool": 0 if resource_max(actor) == 5 else resource_max(actor),
		"effects": {}, "seal": "", "totem": "", "elemental": {}, "react": false, "lay_used": false}, false)
	return current

static func adjust_resource(actor: Dictionary, amount: int) -> void:
	var data := state(actor)
	data.pool = clampi(int(data.pool) + amount, 0, resource_max(actor))

static func scale_die(actor: Dictionary) -> int:
	var stats: Dictionary = actor.get("stats", {})
	var score := maxi(int(stats.get("Spirit", 0)), int(stats.get("Agility" if actor.get("class") == "Bard" else "Strength", 0)))
	if score < 5:
		return 1
	return mini(10, 2 + 2 * (score / 5))

static func scale_roll(book, actor: Dictionary) -> int:
	var die := scale_die(actor)
	return 1 if die == 1 else int(book.rules.dice_roll(die).total)

static func effect(target: Dictionary, id: String, label: String, values: Dictionary) -> void:
	state(target).effects[id] = values.merged({"label": label})

static func active(actor: Dictionary) -> Dictionary:
	return actor.get("kit", {}).get("effects", {})

static func movement(actor: Dictionary) -> int:
	var base := int(actor.get("move", 30))
	var speed := base
	if base == 0 or active(actor).has("sleep"):
		return 0
	for entry: Dictionary in active(actor).values():
		speed += int(entry.get("move", 0))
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
		if id in ["earthbind", "devotion"] and book.actor_by_id(entry.get("source", "")).is_empty():
			continue
		terms.append([entry.label, int(entry.armor), 0])
	return terms

static func consume_defense(actor: Dictionary, armor: bool) -> void:
	for id in (["earth_shield", "sanctuary", "twirl", "morale"] if armor else ["morale"]):
		consume_charge(actor, id)

static func hit_received(book, target: Dictionary, attacker: Dictionary, melee: bool, amount: int) -> void:
	if amount <= 0:
		return
	var effects := active(target)
	effects.erase("sleep")
	if effects.has("water_shield"):
		adjust_resource(target, 1)
		consume_charge(target, "water_shield")
	if melee and effects.has("lightning_shield"):
		var recoil := int(effects.lightning_shield.amount)
		if not attacker.is_empty():
			deal(book, attacker, recoil)
		consume_charge(target, "lightning_shield")

static func deal(book, target: Dictionary, amount: int) -> int:
	if amount <= 0:
		return 0
	var before := int(target.hp)
	var applied := mini(amount, maxi(0, before - 1)) if active(target).has("lifeline") else amount
	Rules.adjust_hp(target, -applied, book.max_health(target))
	if int(target.hp) < before:
		active(target).erase("sleep")
	return before - int(target.hp)

static func heal(book, target: Dictionary, amount: int) -> int:
	var before := int(target.hp)
	Rules.adjust_hp(target, amount, book.max_health(target))
	return int(target.hp) - before

static func d20_bonus(actor: Dictionary, stat: String, attack: bool = false, melee: bool = false) -> int:
	var sum := 0
	var effects := active(actor)
	for id in ["inspire", "morale", "might" if stat == "Strength" else "kings" if stat == "Spirit" else ""]:
		if effects.has(id):
			sum += int(effects[id].amount)
			consume_charge(actor, id)
	if attack:
		sum -= int(effects.get("withering", {}).get("amount", 0))
		if melee:
			sum += int(effects.get("dance", {}).get("amount", 0))
	return sum

static func dodge_bonus(actor: Dictionary, attacker: Dictionary = {}) -> int:
	var effects := active(actor)
	var total := int(effects.get("dance", {}).get("amount", 0)) + int(effects.get("morale", {}).get("amount", 0))
	if effects.get("mock", {}).get("enemy", "") == attacker.get("identity", ""):
		total += int(effects.get("mock", {}).get("amount", 0))
	total += int(effects.get("inspire", {}).get("amount", 0))
	consume_charge(actor, "inspire")
	return total

static func rest(book, actor: Dictionary) -> int:
	var count := 2 if active(actor).has("respite") else 1
	consume_charge(actor, "respite")
	if resource_max(actor) > 0:
		var data := state(actor)
		data.lay_used = false
		if resource_max(actor) == 10:
			data.pool = 10
		remove_totem(book, actor)
	return int(book.rules.dice_roll(int(actor.healing_die), count).total)

static func remove_totem(book, actor: Dictionary) -> void:
	var data := state(actor)
	data.totem = ""
	data.totem_rounds = 0
	data.elemental = {}
	for target: Dictionary in book.party:
		var effects := active(target)
		if effects.get("earthbind", {}).get("source", "") == actor.get("identity", ""):
			effects.erase("earthbind")

static func tick(book, rounds: int) -> void:
	for turn in range(rounds):
		for actor: Dictionary in book.party:
			var effects := active(actor)
			for id in effects.keys():
				var entry: Dictionary = effects[id]
				if not entry.has("rounds"):
					continue
				if id == "invigorate" and int(actor.healing_die) >= 2:
					heal(book, actor, int(book.rules.dice_roll(int(actor.healing_die)).total))
				if id == "consecration":
					deal(book, actor, int(entry.amount))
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

static func pet_active(actor: Dictionary) -> bool:
	var pet: Dictionary = actor.get("kit", {}).get("elemental", {})
	return int(pet.get("hp", 0)) > 0

static func action_limit(actor: Dictionary) -> int:
	if int(actor.get("door", {}).get("failures", 0)) >= 3 or active(actor).has("sleep"):
		return 0
	if actor.get("door", {}).get("active", false):
		return 1
	if pet_active(actor):
		return 4
	return 3 if resource_max(actor) > 0 else 2

static func ap_error(book, actor: Dictionary, ap: int, companion: bool = false) -> String:
	if book.encounter.is_empty() or ap <= 0:
		return ""
	if book.turn_actor().get("identity", "") != actor.get("identity"):
		return "This ability uses AP on its owner’s turn."
	var encounter: Dictionary = book.encounter
	var spent := int(encounter.spent)
	var pet_spent := int(encounter.get("pet_spent", 0))
	var limit := maxi(0, action_limit(actor) - int(encounter.get("class_ap_loss", 0)))
	if spent + ap > limit or (pet_spent if companion else spent - pet_spent) + ap > 3:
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
	book.encounter.class_ap_loss = int(active(actor).get("ap_loss", {}).get("amount", 0))
	active(actor).erase("ap_loss")

static func check(book, actor: Dictionary, stat: String, attack: bool = false, melee: bool = false) -> Dictionary:
	return book.rules.check(book.effective_stat(actor, stat) + d20_bonus(actor, stat, attack, melee))

static func opposed(book, actor: Dictionary, target: Dictionary) -> bool:
	return int(check(book, actor, "Spirit").total) > int(check(book, target, "Spirit").total)

static func weapon_die(book, actor: Dictionary, slot: String) -> int:
	var item: Dictionary = book.items.get(actor.equip.get(slot, ""), {})
	return int(item.get("damage", 4 if slot == "main" else 0))

static func strike(book, actor: Dictionary, target: Dictionary, stat: String, amount: int, melee: bool) -> bool:
	if int(check(book, actor, stat, true, melee).total) < 10:
		return false
	hurt(book, actor, target, amount, melee)
	return true

static func hurt(book, actor: Dictionary, target: Dictionary, amount: int, melee: bool) -> void:
	var extra := int(active(target).get("widow", {}).get("amount", 0))
	var total := deal(book, target, amount + extra)
	hit_received(book, target, actor, melee, total)

static func melee_extra(book, actor: Dictionary, seal_roll: int = -1) -> int:
	var data: Dictionary = actor.get("kit", {})
	var effects := active(actor)
	var added := int(effects.get("imbue", {}).get("damage", 0)) + int(effects.get("ascension", {}).get("damage", 0))
	if data.get("seal", "") in ["righteousness", "command"]:
		added += scale_roll(book, actor) if seal_roll < 0 else seal_roll
	return added

static func apply_melee_hit(book, actor: Dictionary, target: Dictionary, damage: int, shared_scale: int = -1) -> void:
	hurt(book, actor, target, damage + melee_extra(book, actor, shared_scale), true)
	if actor.get("kit", {}).get("seal", "") == "wisdom":
		adjust_resource(actor, scale_roll(book, actor) if shared_scale < 0 else shared_scale)
	if active(actor).get("imbue", {}).get("element", "") == "Frostbrand":
		effect(target, "frostbrand", "Frostbrand", {"move": -5, "rounds": 1})

static func cast(book, actor: Dictionary, spell: Dictionary, chosen: Array, choice: String = "", investment: int = 1) -> String:
	var data := state(actor)
	var id: String = spell.id
	var name: String = spell.name
	var ap := int(spell.ap)
	var cost := clampi(investment, 1, 5) if id == "travel" else int(spell.cost)
	var error := ap_error(book, actor, ap)
	if not error.is_empty():
		return error
	if int(actor.hp) <= 0 or active(actor).has("sleep"):
		return "This character cannot act right now."
	if int(data.pool) < cost:
		return "Not enough " + resource(actor) + "."
	if spell.target != "self" and chosen.is_empty():
		return "Choose at least one target."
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
	var spirit: int = book.effective_stat(actor, "Spirit")
	var strength: int = book.effective_stat(actor, "Strength")
	var first: Dictionary = actor if chosen.is_empty() else chosen[0]
	var result := ""
	var accepts_inspire := id in ["inspire", "widow", "dance", "mock", "twirl", "invigorate",
		"morale", "heroes", "mending", "lifeline", "withering", "lullaby", "torpor", "loremaster", "enthrall", "resonating"]
	var scale := scale_roll(book, actor) if accepts_inspire or id in ["judgment", "avenger", "holy_shock", "crusader", "divine_storm"] else 0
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
					result = "Hits" if strike(book, actor, first, "Spirit", spirit + scale, false) else "Misses"
				else:
					result = "%s recovers %d HP" % [first.name, heal(book, first, spirit + scale)]
			"hammer":
				if int(check(book, actor, "Spirit", true).total) >= 10:
					lose_ap(first, name)
					result = "%s loses 1 AP next turn" % first.name
				else:
					result = "Misses"
			"judgment":
				if int(check(book, actor, "Spirit", true).total) >= 10:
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
				for ally: Dictionary in book.party:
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
					for target: Dictionary in book.party:
						if active(target).get(id, {}).get("source", "") == actor.identity:
							active(target).erase(id)
				for target: Dictionary in chosen:
					effect(target, id, name, {"amount": spirit, "rounds": 3, "move": -10 if id == "earthbind" else 0, "source": actor.identity})
			"avenger", "chain_lightning", "thunderstorm", "flame_shock", "earth_shock", "frost_shock", "lightning_bolt":
				var hits := 0
				var limit := scale if id == "avenger" else 3 if id == "chain_lightning" else chosen.size()
				for target: Dictionary in chosen.slice(0, limit):
					var amount := strength if id == "earth_shock" else spirit + (2 if id == "lightning_bolt" else 0)
					if strike(book, actor, target, "Strength" if id == "earth_shock" else "Spirit", amount, false):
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
					if int(check(book, actor, "Strength", true, true).total) < 10:
						continue
					var damage := int(book.rules.dice_roll(weapon_die(book, actor, "main")).total)
					if id == "stormstrike":
						damage += strength + int(book.rules.dice_roll(weapon_die(book, actor, "off")).total)
					if id in ["crusader", "resonating", "twirl"]:
						damage += scale
					apply_melee_hit(book, actor, target, damage, scale if id in ["crusader", "divine_storm"] else -1)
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
					tick(book, 10)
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
					if not opposed(book, actor, target):
						continue
					successes += 1
					if id == "widow":
						deal(book, target, scale)
					effect(target, key, name, {"amount": scale, "move": -5 * scale if id == "torpor" else 0,
						"rounds": scale * (50 if id == "enthrall" else 10 if id == "lullaby" else 1),
						"focus": actor.name if id == "enthrall" else ""})
				result = "%d affected" % successes
			"loremaster":
				var traits: Array = [
					"HP %d/%d" % [int(first.hp), book.max_health(first)],
					"Armor " + str(book.armor_pool(first).formula),
					"Speed %d ft" % movement(first),
					"Strength %d" % book.effective_stat(first, "Strength"),
					"Agility %d" % book.effective_stat(first, "Agility"),
					"Spirit %d" % book.effective_stat(first, "Spirit"),
					"Intellect %d" % book.effective_stat(first, "Intellect"),
					"Recovery d%d" % int(first.healing_die),
				]
				result = "%s · %s" % [first.name, ", ".join(traits.slice(0, scale))]
	var message := "%s · %s%s" % [actor.name, name, " · " + result if not result.is_empty() else " · " + str(first.name)]
	book.log_roll(message)
	return message

static func is_enemy(actor: Dictionary, target: Dictionary) -> bool:
	return (actor.get("kind") == "Opponent") != (target.get("kind") == "Opponent")

static func companion_action(book, owner: Dictionary, index: int, targets: Array) -> String:
	var pet: Dictionary = state(owner).elemental
	if not pet_active(owner) or targets.is_empty():
		return "Summon a companion and choose a target."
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
		elif int(book.rules.check(int(pet.stat)).total) >= 10:
			hurt(book, owner, target, maxi(1, int(pet.stat)), pet.id == "earth_elemental")
	var result := "%s · %s" % [pet.name, template[index + 3]]
	book.log_roll(result)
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
			applied = maxi(0, incoming - int(book.rules.dice_roll(pet_armor_die(pet)).total))
		else:
			var band := Rules.dodge_band(incoming, int(pet.stat))
			var check_result: Dictionary = book.rules.check(0)
			if int(check_result.raw) in range(band.x, band.y + 1):
				applied = 0
	pet.hp = maxi(0, int(pet.hp) - applied)
	var result := "%s takes %d damage · %d/%d HP" % [pet.name, applied, pet.hp, pet.max_hp]
	if int(pet.hp) == 0:
		remove_totem(book, owner)
	book.log_roll(result)
	return result

static func change_specialization(book, actor: Dictionary, spec: String) -> void:
	var data := state(actor)
	if data.spec == spec:
		return
	data.spec = spec
	if data.seal != "righteousness":
		data.seal = ""
	remove_totem(book, actor)
	for ally: Dictionary in book.party:
		if active(ally).get("devotion", {}).get("source", "") == actor.identity:
			active(ally).erase("devotion")

static func weapon_action(book, actor: Dictionary, weapon: Dictionary, chosen: Array) -> String:
	if chosen.is_empty():
		return "Choose a target."
	var error := ap_error(book, actor, 1)
	if not error.is_empty():
		return error
	if int(actor.hp) <= 0 or active(actor).has("sleep"):
		return "This character cannot act right now."
	var dice: Vector2i = book.item_dice(weapon, actor)
	if dice.x < 2 or book.effective_stat(actor, weapon.get("stat", "Strength")) < int(weapon.get("statReq", 0)):
		return "The weapon requirement is unmet."
	spend_ap(book, 1)
	var target: Dictionary = chosen[0]
	var hit := int(check(book, actor, "Strength", true, true).total) >= 10
	if hit:
		var sc := scale_roll(book, actor) if str(state(actor).seal) != "" else -1
		apply_melee_hit(book, actor, target, int(book.rules.dice_roll(dice.x, dice.y).total), sc)
		if state(actor).seal == "command" and chosen.size() > 1:
			hurt(book, actor, chosen[1], sc, true)
	var result := "%s · %s %s %s" % [actor.name, weapon.name, "hits" if hit else "misses", target.name]
	book.log_roll(result)
	return result
