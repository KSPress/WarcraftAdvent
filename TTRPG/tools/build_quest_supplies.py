"""Assign fixed tabletop supplies to a few quests in each populated zone."""
import json
from collections import Counter
from pathlib import Path

DATA = Path(__file__).resolve().parents[1] / "data"
TARGET = 3
SCROLLS = ("wa-scroll-ember", "wa-scroll-frost", "wa-scroll-mending", "wa-scroll-guard", "wa-scroll-clarity")
SPLASH = ("wa-splash-healing", "wa-splash-ward", "wa-splash-frost")


def read(name):
    return json.loads((DATA / (name + ".json")).read_text(encoding="utf-8"))


def existing_supply(quest, items):
    for item_id, _quantity in quest["rewards"] + quest["choices"]:
        item = items.get(str(item_id), {})
        if item.get("class") == 0 and item.get("subclass") in (1, 4):
            yield "potion" if item["subclass"] == 1 else "scroll"


def choose_item(kind, area, slot, level):
    if kind == "scroll":
        return SCROLLS[(area + slot) % len(SCROLLS)]
    if (area + slot) % 3 == 0:
        return SPLASH[(area // 3 + slot) % len(SPLASH)]
    tier = sum(level >= cutoff for cutoff in (15, 35, 55))
    options = (("118", "929", "1710", "13446"), ("2455", "3385", "3827", "13444"))
    return options[(area + slot) % 2][tier]


def generate(quests, zones, items, adventure):
    active = [q for q in quests.values() if not q["disabled"] and q["level"] > 0
              and (q["start_contacts"] or q["end_contacts"] or q["from"] or q["to"])]
    by_zone = {int(area): [q for q in active if int(area) in q["zones"]] for area in zones}
    local_contacts = {}
    for area in by_zone:
        path = DATA / "zones" / (str(area) + ".json")
        local_contacts[area] = {npc["id"] for npc in json.loads(path.read_text(encoding="utf-8"))["npcs"]} if path.exists() else set()
    source_types = {q["id"]: set(existing_supply(q, items)) for q in active}
    added = {}
    added_types = {}
    for area, candidates in sorted(by_zone.items(), key=lambda row: (len(row[1]), row[0])):
        with_supplies = [q for q in candidates if q["id"] in added or source_types[q["id"]]]
        available = [q for q in candidates if q not in with_supplies]
        if not available:
            continue
        distribution = Counter(kind for q in with_supplies
                               for kind in source_types[q["id"]] | added_types.get(q["id"], set()))
        needed = min(len(available), max(0, TARGET - len(with_supplies)))
        available.sort(key=lambda q: (q["class_mask"] != 0, not bool(q["objectives"]),
                                     bool(q["cost"]), q["level"], q["id"]))
        # Spread rewards across the available quest levels while prioritizing normal quests.
        normal = [q for q in available if not q["class_mask"] and q["objectives"] and not q["cost"]]
        regional = [q for q in normal if len(q["zones"]) <= 3]
        contacts = local_contacts[area]
        local = [q for q in regional if contacts.intersection(q["start_contacts"]) and contacts.intersection(q["end_contacts"])]
        picks = next(group for group in (local, regional, normal, available) if len(group) >= needed)
        for index in range(needed):
            position = (index * (len(picks) - 1) // (needed - 1)) if needed > 1 else len(picks) // 2
            quest = picks[position]
            kind = "scroll" if distribution["scroll"] <= distribution["potion"] else "potion"
            reward = choose_item(kind, area, len(with_supplies) + index, quest["level"])
            assert reward in items or reward in adventure, reward
            added[quest["id"]] = [[reward, 1]]
            added_types[quest["id"]] = {kind}
            distribution[kind] += 1
    return dict(sorted(added.items())), by_zone, source_types


def main():
    rewards, by_zone, source_types = generate(read("quests"), read("zones"), read("items"), read("adventure_items"))
    (DATA / "quest_supplies.json").write_text(json.dumps(rewards, indent=2) + "\n", encoding="utf-8")
    populated = {area: candidates for area, candidates in by_zone.items() if candidates}
    totals = {area: sum(q["id"] in rewards or bool(source_types[q["id"]]) for q in candidates)
              for area, candidates in populated.items()}
    assert all(totals[area] >= min(TARGET, len(candidates)) for area, candidates in populated.items())
    print(f"{len(rewards)} added rewards across {len(populated)} zones with eligible quests")


if __name__ == "__main__":
    main()

