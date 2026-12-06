"""Extract mount sources and item gates missing from the existing tooltip import."""
import argparse
import json
from collections import defaultdict
from pathlib import Path

import build_catalog as source

RANKS = ["Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted"]
RACIAL_NAMES = ("horse breeder", "horse vendor", "ram breeder", "ram vendor", "raptor handler",
                "raptor vendor", "wolf breeder", "wolf vendor", "saber handler", "kodo mounts",
                "mechanostrider merchant", "skeletal horse merchant", "hawkstrider breeder",
                "elekk breeder", "mount merchant")
RACIAL_ITEMS = {
    1132, 2411, 2414, 5655, 5656, 5665, 5668, 5864, 5872, 5873, 8563, 8586, 8588, 8591,
    8592, 8595, 8629, 8631, 8632, 12302, 12303, 12325, 12326, 12327, 12330, 12351, 12353,
    12354, 13331, 13332, 13333, 13334, 13321, 13322, 15277, 15290, 18766, 18767,
    18768, 18772, 18773, 18774, 18776, 18777, 18778, 18785, 18786, 18787, 18788, 18789,
    18790, 18791, 18793, 18794, 18795, 18796, 18797, 18798, 18902, 29220, 29221,
    29222, 29223, 28927, 29224, 29743, 29744, 29745, 29746, 29747, 29748, 29749,
    29750, 46308, 46100, 46745, 46746, 46747, 46748, 46749, 46750, 46751, 46752, 46753,
}
# Classic trainer/quest spells that do not exist as inventory items.
CLASS_MOUNTS = {
    13819: ["Summon Warhorse", "Paladin", "spell_nature_swiftness"],
    23214: ["Summon Charger", "Paladin", "ability_mount_charger"],
    34767: ["Summon Charger", "Paladin", "ability_mount_charger"],
    34769: ["Summon Warhorse", "Paladin", "spell_nature_swiftness"],
    48778: ["Acherus Deathcharger", "Death Knight", "spell_deathknight_summondeathcharger"],
}


def build(dump, dbc_dir):
    catalog = json.loads((source.PROJECT / "data/items.json").read_text(encoding="utf-8"))
    source.TABLES = {"item_template", "npc_vendor", "creature_template", "creature",
                     "creature_loot_template", "gameobject_loot_template", "reference_loot_template",
                     "gameobject_template", "gameobject", "instance_template"}
    tables = source.dump_tables(dump)
    factions, words = source.dbc(dbc_dir / "Faction.dbc")
    faction_names = {row[0]: source.dbc_string(words, row[23]) for row in factions}
    creatures = {r["entry"]: r for r in tables["creature_template"]}
    vendor_sources = defaultdict(list)
    mounts = {int(key) for key, item in catalog.items() if item.get("collection") == 5}
    for vendor in tables["npc_vendor"]:
        if vendor["item"] in mounts:
            npc = creatures.get(vendor["entry"], {})
            vendor_sources[vendor["item"]].append((npc.get("name", ""), npc.get("subname", "")))
    instances = {r["map"] for r in tables["instance_template"]}
    maps, words = source.dbc(dbc_dir / "Map.dbc")
    map_names = {r[0]: source.dbc_string(words, r[5]) for r in maps}
    instance_loot = defaultdict(set)
    for spawn in tables["creature"]:
        if spawn["map"] in instances:
            npc = creatures.get(spawn.get("id1", spawn.get("id")), {})
            variants = [npc] + [creatures.get(npc.get(f"difficulty_entry_{i}"), {}) for i in range(1, 4)]
            for variant in variants:
                if variant.get("lootid"):
                    instance_loot[("creature_loot_template", variant["lootid"])].add(map_names.get(spawn["map"], "Instance"))
    gameobjects = {r["entry"]: r for r in tables["gameobject_template"]}
    for spawn in tables["gameobject"]:
        template = gameobjects.get(spawn.get("id"), {})
        if spawn["map"] in instances and template.get("type") == 3 and template.get("data1"):
            instance_loot[("gameobject_loot_template", template["data1"])].add(map_names.get(spawn["map"], "Instance"))
    loot = defaultdict(list)
    for table in ("creature_loot_template", "gameobject_loot_template", "reference_loot_template"):
        for row in tables[table]:
            if row["Item"] in mounts or row["Reference"]:
                loot[(table, row["Entry"])].append((row["Item"], row["Reference"]))

    def drop_items(key, visited):
        if key in visited:
            return set()
        found = set()
        for item, reference in loot[key]:
            if reference:
                found.update(drop_items(("reference_loot_template", abs(reference)), visited | {key}))
            elif item in mounts:
                found.add(item)
        return found

    mount_drops = defaultdict(set)
    for key, locations in instance_loot.items():
        for item in drop_items(key, set()):
            mount_drops[item].update(locations)
    # Some scripted or event rewards bypass spawned loot templates.
    scripted = {32768: "Sethekk Halls", 35513: "Magisters’ Terrace", 44151: "Utgarde Pinnacle",
                43952: "Eye of Eternity", 43953: "Eye of Eternity", 43954: "Obsidian Sanctum",
                43986: "Obsidian Sanctum", 45693: "Ulduar", 49636: "Onyxia’s Lair",
                50818: "Icecrown Citadel", 52200: "Icecrown Citadel"}
    for item, location in scripted.items():
        mount_drops[item].add(location)
    metadata = {}
    level_one = []
    for row in tables["item_template"]:
        identifier = str(row["entry"])
        if identifier not in catalog:
            continue
        if row["RequiredLevel"] == 1:
            level_one.append(row["entry"])
        if row["entry"] not in mounts:
            continue
        data = {}
        faction, rank = row["RequiredReputationFaction"], row["RequiredReputationRank"]
        if faction and rank >= 5:
            data["reputation"] = [faction_names.get(faction, str(faction)), RANKS[min(rank, 7)]]
        tags = []
        vendors = vendor_sources[row["entry"]]
        if row["entry"] in RACIAL_ITEMS or any(any(key in title.lower() for key in RACIAL_NAMES) for _, title in vendors):
            tags.append("Race mounts")
        classes = {2: "Paladin", 32: "Death Knight", 256: "Warlock"}
        if row["AllowableClass"] in classes:
            tags.append("Class mounts")
            data["mount_class"] = classes[row["AllowableClass"]]
        if mount_drops[row["entry"]]:
            tags.append("Dungeon & raid mounts")
            data["locations"] = sorted(mount_drops[row["entry"]])
        if "reputation" in data:
            tags.append("Renown mounts")
        if vendors:
            data["vendors"] = sorted({name for name, _ in vendors if name})
        data["mount_tags"] = tags or ["Other mount sources"]
        metadata[identifier] = data
    source.write_json("mount_sources", {"items": metadata, "class_spells": CLASS_MOUNTS})
    source.write_json("level_one_items", {"ids": level_one})
    print("Mount metadata", len(metadata), "items,", len(CLASS_MOUNTS), "class mounts")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("dump", type=Path)
    parser.add_argument("dbc", type=Path)
    args = parser.parse_args()
    build(args.dump, args.dbc)

