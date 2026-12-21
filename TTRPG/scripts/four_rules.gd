class_name FourRules
extends RefCounted

signal rolled(sides: int, faces: Array, result: Dictionary)

const RANDOM_RANGE := 0x100000000
const STATS = ["Strength", "Intellect", "Spirit", "Agility"]
const SKILL_STATS := {
	"Athletics": "Strength", "Intimidation": "Strength",
	"Acrobatics": "Agility", "Sleight of Hand": "Agility", "Stealth": "Agility",
	"Arcana": "Intellect", "History": "Intellect", "Investigation": "Intellect", "Nature": "Intellect", "Religion": "Intellect",
	"Animal Handling": "Spirit", "Deception": "Spirit", "Insight": "Spirit", "Medicine": "Spirit",
	"Perception": "Spirit", "Performance": "Spirit", "Persuasion": "Spirit", "Survival": "Spirit",
}
const DICE = [4, 6, 8, 10, 12, 20]
const ROLLS = ["Normal", "Advantage", "Disadvantage", "Double advantage", "Double disadvantage"]
const CATEGORIES = ["Melee", "Ranged", "Spell", "Engineering", "Skill", "Armor", "Gear"]
const DAMAGE_TYPES = ["Physical", "Arcane", "Storm", "Frost"]
const RUNES = ["Blue", "Green", "Yellow", "Orange", "Purple", "White", "Red"]
const RUNE_COLORS = ["#82baff", "#8de9a0", "#ffdc83", "#ffae6d", "#ce9cff", "#f7f3e8", "#ff8c7c"]
const RACES = {
	"Human": [8, 8, 30, "Versatile. Choose a second background."],
	"Kul Tiran": [10, 10, 30, ""],
	"Dwarf": [10, 10, 25, "Stoneform. Discuss resisting poison and disease with the GM."],
	"Gnome": [6, 6, 25, "Inventive. Small size helps when working in tight spaces."],
	"Night Elf": [8, 8, 30, "Shadowmeld. Find concealment when you can stay still."],
	"High Elf": [8, 8, 30, "Arcane attunement. Sensitive to nearby magical effects."],
	"Worgen": [10, 10, 30, "Claws. Gain a natural weapon."],
	"Orc": [10, 10, 30, "Hardiness. Steady yourself against shock and intimidation."],
	"Troll": [8, 8, 30, "Regeneration. Use your racial die when resting."],
	"Darkspear": [8, 8, 30, "Regeneration. Use your racial die when resting."],
	"Tauren": [12, 12, 30, "Powerful build. Discuss leverage and carrying with the GM."],
	"Taunka": [12, 12, 30, ""],
	"Vrykul": [10, 10, 30, ""],
	"Forgotten": [8, 8, 30, "Echoes of life. Recall useful fragments of your former life with your GM."],
	"Forsaken": [8, 8, 30, "Will of the Forsaken. Discuss resistance to fear and charm."],
	"Blood Elf": [8, 8, 30, "Arcane attunement. Sensitive to nearby magical effects."],
	"Goblin": [6, 6, 25, "Goblin ingenuity. Improvise with devices and trade goods."],
	"Draenei": [8, 8, 30, "Gift of the Naaru. Call on the Light when tending wounds."],
	"Dark Iron": [8, 8, 25, "Fireblood. Discuss resisting heat and poison with the GM."],
	"Void Elf": [8, 8, 30, "Preternatural calm. Draw on focus under magical pressure."],
	"Mag'har Orc": [8, 8, 30, "Ancestral call. Draw on your clan tradition in battle."],
	"Zandalari": [8, 8, 30, "Loa's favor. Name the loa who guides your character."],
	"Beast": [10, 8, 35, "Natural weapon. Gains claws, horns, or a bite."],
	"Construct": [10, 4, 25, "Construct. A rest represents maintenance and repair."],
	"Custom": [0, 0, 30, "Choose an ancestry feature with your GM."],
}
const BACKGROUNDS = [
	["Soldier", "Squad tactics and intimidation", 2, ["Brigandine Armor", "Concealed Hand Crossbow", "Shackles"]],
	["Navigator", "Piloting and navigation", 2, ["Concealed Hand Crossbow", "Field Rations", "Engineer's Toolkit"]],
	["Acolyte", "Magic and meditation", 1, ["Lore Crystal", "Broken Runeblade Hilt", "Magic Push/Pull"]],
	["Salvager", "Appraisal and salvaging", 1, ["Shiv", "Salvage Kit", "Breathing Mask"]],
	["Envoy", "Persuasion and etiquette", 4, ["Fine Robes", "Concealed Hand Crossbow", "Sealed Credentials"]],
	["Custom", "", 1, []],
]
var random := RandomNumberGenerator.new()
var throw_faces: Callable
var play_d20_critical: Callable
var play_weapon_critical: Callable
var mode_override := -1

func uniform_face(sides: int) -> int:
	assert(sides >= 1 and sides <= RANDOM_RANGE)
	# Reject the incomplete final block so each face has exactly the same number of inputs.
	var limit := RANDOM_RANGE - RANDOM_RANGE % sides
	var sample := random.randi()
	while sample >= limit:
		sample = random.randi()
	return sample % sides + 1

func faces_for(die: int, count: int) -> Array:
	if throw_faces.is_valid() and die in DICE:
		return await throw_faces.call(die, count)
	var faces: Array = []
	for index in range(count):
		faces.append(uniform_face(die))
	return faces

static func mode_count(mode: int) -> int:
	return 1 + ceili(maxi(0, mode) / 2.0)

static func with_advantage(mode: int, bonus: int) -> int:
	var net := bonus + (mode_count(mode) - 1) * (1 if mode % 2 else -1)
	return net * 2 - 1 if net > 0 else -net * 2

static func kept_face(faces: Array, mode: int) -> int:
	return int(faces.max() if mode % 2 else faces.min() if mode > 0 else faces[0])

func weapon_bursts(faces: Array, sides: int, copies: int, mode: int, exploding: bool) -> void:
	if not play_weapon_critical.is_valid(): return
	var events := {}
	for i in range(faces.size()):
		if faces[i] == 1: events[i] = 1
	for i in range(0, faces.size(), copies):
		if exploding and kept_face(faces.slice(i,i+copies),mode) == sides:
			events[faces.find(sides,i)] = sides
	if not events.is_empty(): await play_weapon_critical.call(events)

func dice_roll(die: int, count: int = 1, explode: bool = false, can_crit: bool = true, no_fumble: bool = false, always_crit: bool = false, weapon: bool = false, advantage: int = 0) -> Dictionary:
	var groups: Array = []
	var total := 0
	var critical := always_crit and explode and can_crit
	var fumble := explode and not no_fumble
	if die < 2:
		return {"total": 0, "crit": false, "fumble": false, "groups": groups}
	var mode := with_advantage(maxi(0, mode_override), advantage)
	mode_override = -1
	var copies := mode_count(mode)
	var rolled_faces := await faces_for(die, clampi(count, 1, 24) * copies)
	if weapon: await weapon_bursts(rolled_faces,die,copies,mode,explode and can_crit)
	for index in range(0, rolled_faces.size(), copies):
		var number := kept_face(rolled_faces.slice(index, index + copies), mode)
		var group := [number]
		total += 0 if weapon and number == 1 else number
		fumble = fumble and number == 1
		while explode and can_crit and number == die:
			critical = true
			var extra := await faces_for(die, copies)
			if weapon: await weapon_bursts(extra,die,copies,mode,true)
			rolled_faces.append_array(extra)
			number = kept_face(extra, mode)
			group.append(number)
			total += number
		groups.append(group)
	var result := {"total": total, "crit": critical, "fumble": fumble, "groups": groups}
	if rolled.has_connections():
		rolled.emit(die, rolled_faces, result)
	return result

func check(stat: int, mode: int = 0, die: int = 20) -> Dictionary:
	if mode_override >= 0:
		mode = mode_override
		mode_override = -1
	var faces := await faces_for(die, mode_count(mode))
	var kept := kept_face(faces, mode)
	var result := {"raw": kept, "rolls": faces,
		"total": kept + stat, "crit": kept == die, "fumble": kept == 1}
	if die == 20 and (result.crit or result.fumble) and play_d20_critical.is_valid():
		await play_d20_critical.call(faces.find(kept), kept)
	rolled.emit(die, result.rolls, result)
	return result

static func dice_text(groups: Array) -> String:
	var out := PackedStringArray()
	for group: Array in groups:
		var numbers := PackedStringArray()
		for number in group:
			numbers.append(str(number))
		out.append(" + ".join(numbers))
	return ", ".join(out)

static func scale(table: Dictionary, stat: int, fallback: int) -> int:
	var keys := table.keys()
	if keys.is_empty():
		return fallback
	keys.sort_custom(func(a, b): return int(a) < int(b))
	var result := int(table[keys[0]])
	for key in keys:
		if stat < int(key):
			break
		result = int(table[key])
	return result

static func formula(source: String, stat: int) -> String:
	var pattern := RegEx.new()
	pattern.compile("\\{\\{S([xd])(\\d+)\\}\\}")
	var rendered := source
	var matches := pattern.search_all(rendered)
	matches.reverse()
	for match_result in matches:
		var n := int(match_result.get_string(2))
		var replacement := str(stat * n) if match_result.get_string(1) == "x" else "%dd%d" % [stat, n]
		rendered = rendered.substr(0, match_result.get_start()) + replacement + rendered.substr(match_result.get_end())
	return rendered.replace("{{Smod}}", "%+d" % stat).replace("{{S}}", str(stat))

static func dodge_band(damage: int, agility: int) -> Vector2i:
	return Vector2i(clampi(damage - agility, 1, 20), clampi(damage + agility, 1, 20))

static func empty_door() -> Dictionary:
	return {"active": false, "successes": 0, "failures": 0}

static func adjust_hp(actor: Dictionary, amount: int, maximum: int) -> void:
	var door: Dictionary = actor.get("door", empty_door())
	if int(door.failures) >= 3:
		return
	var previous := int(actor.hp)
	actor.hp = clampi(previous + amount, 0, maximum)
	if actor.hp > 0:
		actor.door = empty_door()
	else:
		door.active = true
		if previous == 0 and amount < 0:
			door.failures = mini(3, int(door.failures) + 1)
		actor.door = door

static func death_save(actor: Dictionary, raw: int) -> String:
	var door: Dictionary = actor.get("door", empty_door())
	if not door.active or int(door.failures) >= 3:
		return "Death save unavailable"
	if raw > 10:
		door.successes += 1
		if int(door.successes) == 3:
			stabilize(actor)
			return "Stabilized at 1 health"
	else:
		door.failures += 1
	actor.door = door
	if int(door.failures) == 3:
		return "Third failure · fallen"
	return "Success" if raw > 10 else "Failure"

static func stabilize(actor: Dictionary) -> void:
	if int(actor.get("door", {}).get("failures", 0)) < 3 and int(actor.hp) == 0:
		actor.hp = 1
		actor.door = empty_door()
