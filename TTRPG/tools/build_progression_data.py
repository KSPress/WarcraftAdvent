"""Translate local 3.3.5 item spells and class trainer prices for the tabletop."""

from argparse import ArgumentParser
from bisect import bisect_right
from collections import Counter, defaultdict
import json
from pathlib import Path

import build_catalog
from build_catalog import PROJECT, dbc, dbc_string, write_json
from build_item_tooltips import item_rows

CLASSES = {
    1: "Warrior", 2: "Paladin", 3: "Hunter", 4: "Rogue", 5: "Priest",
    6: "Death Knight", 7: "Primalist", 8: "Mage", 11: "Druid",
}
STAT = {0: "Strength", 1: "Agility", 3: "Intellect", 4: "Spirit"}
NAME_ALIASES = {
    "astral_form": "Moonkin Form", "protective_stance": "Defensive Stance",
    "cloak": "Stealth", "treant_form": "Tree of Life",
    "conjure_refreshment": "Conjure Food",
}
SPECIAL_SUPPLIES = {
    "6522": {"kind": "narrative", "text": "The GM describes a harmless, fleeting change in mood or appearance."},
    "6657": {"kind": "narrative", "text": "Take on a pirate or ninja appearance for the scene."},
    "8543": {"kind": "heal", "amount": 2},
    "3387": {"kind": "guard", "amount": 3},  # Limited Invulnerability Potion
    "5634": {"kind": "freedom"},             # Free Action Potion
    "5816": {"kind": "guard", "amount": 3},  # Light of Elune
    "20008": {"kind": "freedom"},            # Living Action Potion
    "22839": {"kind": "attack", "amount": 2},
    "22871": {"kind": "conceal"},
    "33924": {"kind": "heal", "amount": 3},
    "36770": {"kind": "narrative", "text": "Resist one attempt to swallow you during this scene."},
    "38351": {"kind": "mana", "amount": 1},
    "6372": {"kind": "narrative", "text": "Swim at your walking speed for your next turn or one short swim."},
    "5996": {"kind": "narrative", "text": "Breathe underwater for one short crossing or one encounter."},
    "18294": {"kind": "narrative", "text": "Breathe underwater for the current scene."},
    "8827": {"kind": "narrative", "text": "Walk on water for one short crossing or one encounter."},
    "37118": {"kind": "recall"},
    "44314": {"kind": "recall"},
    "44315": {"kind": "recall"},
    "43490": {"kind": "narrative", "text": "A brief burst of cheer. No roll is required."},
    "43491": {"kind": "narrative", "text": "Briefly feel irritable. No roll is required."},
    "43492": {"kind": "narrative", "text": "A harmless shiver of fright. No roll is required."},
    "44114": {"kind": "narrative", "text": "Give your target a spicy scent for the scene."},
    "44228": {"kind": "narrative", "text": "Appear smaller until the end of the scene."},
    "49632": {"kind": "stamina", "amount": 3},
}


def signed(value):
    return value if value < 2**31 else value - 2**32


def amount(value, thresholds, steps):
    return steps[bisect_right(thresholds, value)]


def consumable(item, records, spells, durations):
    subtype = int(item.get("subclass", -1))
    if subtype not in {1, 2, 3, 4, 5, 7}:
        return None
    hp = mana = rage = 0
    buffs = []
    seen = set()

    def collect(spell_id):
        nonlocal hp, mana, rage
        if spell_id in seen or spell_id not in spells:
            return
        seen.add(spell_id)
        spell = spells[spell_id]
        if spell_id in {57301, 57426, 58465, 58474}:  # Feasts serve these food and drink spells.
            collect(45548)
            collect(57073)
        elif spell_id == 66476:  # Bountiful Feast restores 4% per second over a full meal.
            hp += 3749
            mana += 6000
        duration = durations.get(spell[40], 0)
        for index in range(3):
            effect, aura, interval, misc, trigger = (spell[n + index] for n in (71, 95, 98, 110, 116))
            base = max(0, signed(spell[80 + index]) + 1)
            average = base + max(0, signed(spell[74 + index]) - 1) / 2
            if effect == 100 and subtype == 5:  # Drink with a scripted alcohol effect
                mana += 75
            elif effect == 10 or aura in {20, 84}:
                hp += average
                if aura == 84 and base == 0 and subtype == 5:
                    hp += 500
            elif aura == 8:
                hp += average * max(1, duration // max(1, interval))
            elif effect == 30 or aura in {21, 24, 226}:
                if misc == 0:
                    mana += average * (max(1, duration // max(1, interval)) if interval else 1)
                elif misc == 1:
                    rage += average
            elif effect in {38, 108}:
                buffs.append({"kind": "cleanse"})
            elif aura == 29 and misc in STAT and base:
                buffs.append({"kind": "stat", "stat": STAT[misc], "amount": 1 if subtype == 4 else min(3, 1 + base // 20)})
            elif aura in {22, 69, 101, 143, 189} and base:
                buffs.append({"kind": "guard", "amount": 2 if base < 1000 else 3})
            elif aura in {34, 133, 250} or aura == 29 and misc == 2:
                buffs.append({"kind": "stamina", "amount": 3})
            elif aura == 31 and base:
                buffs.append({"kind": "speed", "amount": 10 if base < 75 else 15})
            elif aura in {16, 18, 154}:
                buffs.append({"kind": "conceal"})
            elif aura in {13, 99, 167, 180} and base:
                buffs.append({"kind": "attack", "amount": 1 if base < 100 else 2})
            elif aura == 85 and subtype == 5:
                mana += average
            elif aura == 160 and base:
                mana += average * 5
            elif aura == 161 and base:
                hp += average * 5
            if effect in {64, 142, 151} or aura in {23, 42}:
                collect(trigger)

    for index in range(1, 6):
        if int(records[f"spelltrigger_{index}"]) == 0:
            collect(int(records[f"spellid_{index}"]))
    health = amount(hp, [100, 320, 900, 2100, 3600], [2, 3, 4, 6, 8, 10])
    restored_mana = amount(mana, [200, 700, 1600, 3500, 6000], [1, 2, 3, 4, 5, 6])
    if hp and mana:
        return {"kind": "rejuvenate", "amount": health, "mana": restored_mana}
    if hp:
        return {"kind": "heal", "amount": health}
    if mana:
        return {"kind": "mana", "amount": restored_mana}
    if rage:
        return {"kind": "rage", "amount": amount(rage, [100, 300], [1, 2, 3])}
    if buffs:
        return buffs[0]
    if subtype == 5:
        name = item["name"].lower()
        icon = item.get("icon", "")
        if icon.startswith("inv_drink") or any(word in name for word in ("ale", "mead", "stout", "beer", "wine", "lager", "rum", "spirits", "tequila", "bourbon")):
            return {"kind": "mana", "amount": 1}
        if icon.startswith("inv_misc_food"):
            return {"kind": "heal", "amount": amount(int(item.get("item_level", 1)), [15, 35, 55, 75], [2, 3, 4, 6, 8])}
    return None


def name_key(name):
    return "".join(character for character in name.lower() if character.isalnum())


def training(dump, spell_index, names):
    build_catalog.TABLES = {"trainer", "trainer_spell", "creature_default_trainer"}
    data = build_catalog.dump_tables(dump)
    classes = {r["Id"]: CLASSES[r["Requirement"]] for r in data["trainer"]
               if r["Type"] == 0 and r["Requirement"] in CLASSES}
    vendors = {str(r["CreatureId"]): classes[r["TrainerId"]]
               for r in data["creature_default_trainer"] if r["TrainerId"] in classes}
    market = defaultdict(lambda: defaultdict(set))
    fees = defaultdict(lambda: defaultdict(set))
    for row in data["trainer_spell"]:
        job = classes.get(row["TrainerId"])
        spell = spell_index.get(row["SpellId"])
        level, cost = row["ReqLevel"], row["MoneyCost"]
        if not job or not spell or cost <= 0 or level < 1:
            continue
        name = name_key(dbc_string(names, spell[136]))
        market[job][name].add((level, cost, row["SpellId"]))
        # Deduplicate the same lesson taught by different instructors.
        fees[job][level].add((row["SpellId"], cost))
        fees["all"][level].add((row["SpellId"], cost))

    def usual_fee(job, level):
        lessons = fees[job][level] or fees["all"][level]
        counts = Counter(cost for _, cost in lessons)
        return min(counts, key=lambda cost: (-counts[cost], cost))

    catalog = load("class_spellbook")
    for job, groups in load("class_kits").items():
        catalog[job] = [spell for group in groups.values() for spell in group]
    for job, groups in load("techniques").items():
        catalog[job].extend(spell for group in groups.values() for spell in group)
    prices, rates = {}, {}
    for job, abilities in catalog.items():
        source_job = {"Psion": "Mage", "Bard": "Rogue"}.get(job, job)
        rates[job] = {str(level): usual_fee(source_job, level) for level in (1, *range(20, 61, 4))}
        prices[job] = {}
        for ability in abilities:
            key = str(ability.get("id", ""))
            name = NAME_ALIASES.get(key, ability["name"])
            matches = market[source_job].get(name_key(name), set())
            exact = [entry for entry in matches if str(entry[2]) == key]
            if exact or matches:
                level, cost, source = min(exact or matches)
                prices[job][ability["name"]] = {"copper": cost, "spell": source, "level": level}
    return {"trainers": vendors, "prices": prices, "rates": rates}


def load(name):
    return json.loads((PROJECT / "data" / f"{name}.json").read_text(encoding="utf-8"))


def main():
    args = ArgumentParser(description=__doc__)
    args.add_argument("dump", type=Path)
    args.add_argument("dbc", type=Path)
    args.add_argument("--training-only", action="store_true")
    options = args.parse_args()
    records, names = dbc(options.dbc / "Spell.dbc")
    spells = {row[0]: row for row in records}
    if options.training_only:
        write_json("class_training", training(options.dump, spells, names))
        return
    periods, _ = dbc(options.dbc / "SpellDuration.dbc")
    durations = {row[0]: max(0, signed(row[1])) for row in periods}
    items = load("items")
    supplies = {}
    for row in item_rows(options.dump):
        key = row["entry"].decode()
        item = items.get(key, {})
        if item.get("class") != 0:
            continue
        if any(marker in item["name"].lower() for marker in ("deprecated", "npc equip", "(nyi)", "[ph]", "test ")):
            continue
        entry = SPECIAL_SUPPLIES.get(key) or consumable(item, row, spells, durations)
        if entry:
            supplies[key] = entry
    trainers = training(options.dump, spells, names)
    assert supplies["117"]["kind"] == "heal" and supplies["159"]["kind"] == "mana"
    assert trainers["prices"]["Mage"]["Arcane Intellect"]["copper"] > 0
    write_json("consumable_effects", supplies)
    write_json("class_training", trainers)
    print(f"{len(supplies)} consumables, {len(trainers['trainers'])} class trainers, "
          f"{sum(map(len, trainers['prices'].values()))} priced abilities")


if __name__ == "__main__":
    main()
