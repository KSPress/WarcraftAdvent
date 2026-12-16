extends RefCounted

const Rules := preload("res://scripts/four_rules.gd")
const CADENCE := {"will": "At will", "rest": "Once per rest", "long": "Once per rest", "combat": "Once per combat"}

static func entries(book, race: String) -> Array:
	return book.racial_abilities.get({"Darkspear": "Troll", "Zandalari": "Troll", "Dark Iron": "Dwarf"}.get(race, race), [])

static func schedule(ability: Array) -> String:
	return "%s · %s" % [CADENCE[ability[3]], "12 hours" if ability[0] == "skinwalker" else "%d AP" % int(ability[4])]

static func state(actor: Dictionary) -> Dictionary:
	if not actor.has("racial_state"):
		actor.racial_state = {"used": {}}
	return actor.racial_state

static func highest(book, actor: Dictionary) -> String:
	var best: String = Rules.STATS[0]
	for stat: String in Rules.STATS:
		if book.effective_stat(actor, stat) > book.effective_stat(actor, best):
			best = stat
	return best

static func score(book, actor: Dictionary) -> int:
	return maxi(0, book.effective_stat(actor, highest(book, actor)))

static func reset(book, actor: Dictionary, cadence: String) -> void:
	var used: Dictionary = state(actor).used
	for entry: Array in entries(book, actor.get("race", "")):
		if entry[3] == cadence or cadence in ["rest", "long"] and entry[3] in ["rest", "long"]:
			used.erase(entry[0])
	if cadence == "combat":
		book.ClassKit.active(actor).erase("racial_dodge")

static func provoke(actor: Dictionary) -> void:
	if actor.get("race", "") == "Worgen":
		state(actor).erase("human_visage")

static func appearance(actor: Dictionary) -> Dictionary:
	if actor.get("racial_state", {}).get("human_visage", false):
		return {"race": "Human", "portrait": "human", "references": []}
	return actor.get("racial_state", {}).get("body", {})

static func corpse(target: Dictionary, human_only: bool = false) -> bool:
	if target.is_empty() or target.get("corpse_used", false):
		return false
	if human_only and target.get("race") != "Human" or target.get("race") == "Construct":
		return false
	return int(target.get("hp", 1)) <= 0 and (target.get("kind") == "Opponent" or int(target.get("door", {}).get("failures", 0)) >= 3)

static func problem(book, actor: Dictionary, ability: Array) -> String:
	if not ability in entries(book, actor.get("race", "")):
		return "This racial ability is unavailable."
	var id: String = ability[0]
	if state(actor).used.has(id):
		return "Already used · " + CADENCE[ability[3]]
	if ability[3] == "combat" and book.encounter.is_empty():
		return "Available during combat."
	if id in ["calm_wolf", "skinwalker"] and not book.encounter.is_empty():
		return "Available outside combat."
	if id in ["endurance", "dead_endurance"] and state(actor).get("last_check", {}).is_empty():
		return "Roll a check first."
	if int(actor.get("hp", 0)) <= 0 or book.ClassKit.disabled(actor):
		return "This character cannot act."
	return book.ClassKit.ap_error(book, actor, int(ability[4]))

static func spend(book, actor: Dictionary, ability: Array) -> void:
	book.ClassKit.spend_ap(book, int(ability[4]))
	if ability[3] != "will":
		state(actor).used[ability[0]] = true

static func remember_check(actor: Dictionary, label: String, modifier: int, mode: int, result: Dictionary, dc: int = 0) -> void:
	if actor.get("race") not in ["Human", "Forgotten"]:
		return
	state(actor).erase("last_check")
	if not result.crit and (dc == 0 or int(result.total) < dc):
		state(actor).last_check = {"label": label, "modifier": modifier, "mode": mode, "total": result.total}

static func dodge_window(actor: Dictionary, agility: int, damage: int) -> Vector2i:
	var bonus := int(actor.get("kit", {}).get("effects", {}).get("racial_dodge", {}).get("amount", 0))
	return Rules.dodge_band(damage, agility + bonus)

static func incoming(book, target: Dictionary, amount: int, attack: bool) -> int:
	var effects: Dictionary = book.ClassKit.active(target)
	var reduction := int(effects.get("racial_stone", {}).get("amount", 0))
	if attack and effects.has("racial_grit"):
		reduction += int(effects.racial_grit.amount)
		effects.erase("racial_grit")
	return maxi(0, amount - reduction)

static func outgoing(book, source: Dictionary, amount: int) -> int:
	if source.is_empty():
		return amount
	return amount + int(book.ClassKit.active(source).get("racial_fury", {}).get("amount", 0))

static func use_ability(book, actor: Dictionary, ability: Array, choice: String, targets: Array) -> String:
	var error := problem(book, actor, ability)
	if not error.is_empty():
		return error
	var id: String = ability[0]
	var amount := score(book, actor)
	var kit = book.ClassKit
	var target: Dictionary = targets[0] if not targets.is_empty() else {}
	if id in ["haymaker", "mana_thirst"] and (target.is_empty() or is_same(actor, target) or int(target.hp) <= 0):
		return "Choose a living target."
	if id == "haymaker" and not kit.is_enemy(actor, target):
		return "Choose a living opponent."
	if id == "war_stomp":
		targets = targets.filter(func(foe: Dictionary) -> bool: return kit.is_enemy(actor, foe) and int(foe.hp) > 0)
		if targets.is_empty():
			return "Choose the opponents within the shockwave."
	if id in ["forsaken_will", "skinwalker"] and not corpse(target, id == "skinwalker"):
		return "Choose an available corpse of the required ancestry."
	if id == "shadow_meld" and choice != "Stationary":
		return "You must be completely stationary."
	if id == "green_swindle" and choice not in ["Deception", "Sleight of Hand"]:
		return "Choose Deception or Sleight of Hand."
	if id == "giants_blood" and choice not in ["Grapple", "Shove", "Lift", "Break an object"]:
		return "Choose a Strength task."
	if id == "mana_thirst":
		if kit.resource(target) != "Mana" or kit.resource_max(target) <= 0:
			return "The target needs a Mana pool."
		var uses_class_mana: bool = kit.resource(actor) == "Mana" and kit.resource_max(actor) > 0
		var room := int(kit.resource_max(actor) - int(kit.state(actor).pool)) if uses_class_mana else 10 - int(state(actor).get("mana", 0))
		var transfer := mini(amount, mini(room, int(kit.state(target).pool)))
		if transfer <= 0:
			return "No Mana can be transferred."
		if uses_class_mana:
			kit.adjust_resource(actor, transfer)
		else:
			state(actor).mana = int(state(actor).get("mana", 0)) + transfer
		kit.adjust_resource(target, -transfer)
		spend(book, actor, ability)
		return recorded(book, actor, ability, "%d Mana taken from %s" % [transfer, target.name])
	if id in ["regeneration", "forsaken_will"]:
		var restored: int = kit.heal(book, actor, amount)
		if restored <= 0:
			return "There is no health to restore."
		if id == "forsaken_will":
			target.corpse_used = true
		spend(book, actor, ability)
		return recorded(book, actor, ability, "%d health restored" % restored)
	spend(book, actor, ability)
	var result := ""
	match id:
		"endurance", "dead_endurance":
			var previous: Dictionary = state(actor).last_check
			state(actor).erase("last_check")
			book.rules.mode_override = -1
			return await check(book, actor, ability, previous.label, int(previous.modifier), int(previous.mode))
		"stone_form":
			kit.effect(actor, "racial_stone", ability[1], {"amount": amount, "rounds": 10})
			result = "%d damage reduction for 1 minute" % amount
		"haymaker":
			var stat := highest(book, actor)
			book.rules.mode_override = -1
			var roll: Dictionary = await kit.check(book, actor, stat, true, true)
			if int(roll.total) < 10:
				return recorded(book, actor, ability, "%d · misses %s" % [roll.total, target.name], roll)
			var weapon: Dictionary = kit.weapon_at(book, actor, "main")
			var die := maxi(4, book.item_dice(weapon, actor).x)
			var damage: Dictionary = await book.rules.dice_roll(die)
			var dealt: int = await kit.hit_armor(book, target, actor, int(damage.total), true)
			kit.effect(target, "push", ability[1], {"rounds": 1, "notice": "Pushed %d ft" % (5 * amount)})
			return recorded(book, actor, ability, "%s takes %d damage and is pushed %d ft" % [target.name, dealt, 5 * amount], roll)
		"calm_wolf":
			if choice == "Provoked" or state(actor).get("human_visage", false):
				provoke(actor)
				result = "Worgen form"
			else:
				state(actor).human_visage = true
				result = "Human visage"
		"darkflight":
			kit.effect(actor, "racial_darkflight", ability[1], {"move": 5 * amount, "rounds": 10})
			result = "+%d ft for 1 minute" % (5 * amount)
		"escape_artist":
			var boost := ceili(amount / 2.0)
			if choice == "Escape restraint":
				return await check(book, actor, ability, "Agility to escape a restraint", book.effective_stat(actor, "Agility") + boost + kit.d20_bonus(actor, "Agility"))
			kit.effect(actor, "racial_dodge", ability[1], {"amount": boost})
			result = "+%d to the next Dodge Window" % boost
		"shadow_meld":
			book.rules.mode_override = -1
			return await check(book, actor, ability, "Stealth", book.effective_stat(actor, "Stealth") + kit.d20_bonus(actor, "Stealth"), 3)
		"arcane_affinity":
			kit.effect(actor, "racial_arcane", ability[1], {"amount": amount})
			result = "+%d to the next spell" % amount
		"wintermoore_grit":
			kit.effect(actor, "racial_grit", ability[1], {"amount": amount})
			result = "Reduce the next incoming attack by %d" % amount
		"blood_fury":
			kit.effect(actor, "racial_fury", ability[1], {"amount": amount, "rounds": 5})
			result = "+%d damage for 30 seconds" % amount
		"skinwalker":
			target.corpse_used = true
			var old: Dictionary = state(actor).get("body", {})
			var destroyed: Array = state(actor).get("destroyed_bodies", [])
			destroyed.append(old.get("name", actor.name))
			state(actor).destroyed_bodies = destroyed
			state(actor).body = {"name": target.name, "race": "Human", "portrait": target.portrait,
				"gender": target.get("gender", "male"), "references": target.get("references", []).duplicate()}
			result = "12 hours pass. Previous body destroyed. Now inhabiting %s" % target.name
		"war_stomp":
			for foe: Dictionary in targets:
				var loss: int = int(kit.active(foe).get("ap_loss", {}).get("amount", 0))
				kit.effect(foe, "ap_loss", ability[1], {"amount": loss + 1})
			result = "%d opponents within %d ft lose 1 AP on their next turn" % [targets.size(), 5 * amount]
		"green_swindle":
			return await check(book, actor, ability, choice, book.effective_stat(actor, choice) + amount + kit.d20_bonus(actor, choice))
		"giants_blood":
			return await check(book, actor, ability, choice, book.effective_stat(actor, "Strength") + amount + kit.d20_bonus(actor, "Strength"))
	return recorded(book, actor, ability, result)

static func check(book, actor: Dictionary, ability: Array, label: String, modifier: int, mode: int = 0) -> String:
	var result: Dictionary = await book.rules.check(modifier, mode)
	return recorded(book, actor, ability, "%s · d20 %d %+d = %d" % [label, result.raw, modifier, result.total], result)

static func recorded(book, actor: Dictionary, ability: Array, message: String, result: Dictionary = {}) -> String:
	var line := "%s · %s · %s" % [actor.name, ability[1], message]
	result.icon = "res://assets/icons/%s.webp" % ability[2]
	result.owner = actor.identity
	book.log_roll(line, result)
	return line
