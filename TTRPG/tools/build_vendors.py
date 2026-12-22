"""Build vendor offers from the local 3.3.5 world tables and extended costs."""
from argparse import ArgumentParser
from collections import defaultdict
import json

import build_catalog as catalog
from pathlib import Path
from build_catalog import PROJECT, dbc, write_json
from build_item_tooltips import item_rows
from quest_terrain import terrain_locator

# Only used where the original title is absent. Based on the goods sold.
TRADES = {
    "Baker": [233, 11287], "Pet Merchant": [1263, 6548, 14860, 16860],
    "Tailor": [2264, 3530], "Blacksmith": [2265], "Armorer": [3528, 3529, 28500],
    "Leatherworker": [3532], "Food & Drink": [3443, 3577, 5611, 9499, 11555, 12384, 13018,
        14450, 16543, 24291, 24934, 25248, 28589, 30346, 30472, 30827],
    "Trade Supplies": [3578, 4453, 9544, 11557, 14337, 14637, 18009, 18484, 20463, 23724,
        24935, 26898, 29688, 30345, 30825],
    "Alchemy Supplies": [7564, 11056, 11057, 15471, 23243], "Fishing Supplies": [7775, 10216, 12919],
    "Reagents": [7879, 9087, 14437, 14522, 17518], "Blacksmithing Plans": [11278],
    "Quartermaster": [12096, 12097, 15350, 15351, 16528, 18255, 18266, 18267, 18525,
        18564, 18581, 18821, 18822, 19772, 19773],
    "Fireworks": [15011, 15012, 15898, 23208], "Festival Supplies": [15197, 15199, 26123, 26124, 32836, 32837],
    "Leatherworking Patterns": [15293], "Enchanting Supplies": [18664], "Gem Merchant": [23244, 23245],
    "Mounts": [23489, 29587], "Weaponsmith": [23897], "Arena Gear": [32405, 32407],
    "Engineering Supplies": [7772, 35826],
}
FALLBACK = {entry: title for title, entries in TRADES.items() for entry in entries}


def vendor_races(folder, models):
    # Match the same display ancestry used for trainer portraits, even without a spawn.
    races = {1: "human", 2: "orc", 3: "dwarf", 4: "nelf", 5: "undead", 6: "tauren",
             7: "gnome", 8: "troll", 9: "goblin", 10: "bloodelf", 11: "draenei",
             12: "orc", 14: "draenei", 15: "undead", 19: "taunka"}
    extra = {r[0]: races.get(r[1]) for r in dbc(folder / "CreatureDisplayInfoExtra.dbc")[0]}
    rows, strings = dbc(folder / "CreatureModelData.dbc")
    paths = {r[0]: catalog.dbc_string(strings, r[2]).split("\\")[-1].lower() for r in rows}
    prefixes = {"humanmalekid": "human", "humanfemalekid": "human", "orcmalekid": "orc",
                "worgen.": "worgen", "frostvrykul": "vrykul", "amanitroll": "troll",
                "zandalaritroll": "troll", "ghoul.": "undead", "northrendghoul": "undead"}
    by_display = {}
    for row in dbc(folder / "CreatureDisplayInfo.dbc")[0]:
        name = paths.get(row[1], "")
        by_display[row[0]] = extra.get(row[3]) or next(
            (race for prefix, race in prefixes.items() if name.startswith(prefix)), "")
    return {entry: by_display.get(model, "") for entry, model in models.items()}


def build(data, prices, costs, locations, races):
    stock = defaultdict(list)
    for row in sorted(data["npc_vendor"], key=lambda r: r["slot"]):
        stock[row["entry"]].append((row["item"], row["ExtendedCost"]))

    def expand(entry, visited=()):
        if entry in visited or entry not in stock:
            raise ValueError(f"Invalid vendor reference {entry}")
        for item, currency in stock[entry]:
            if item < 0:
                yield from expand(-item, (*visited, entry))
            else:
                yield item, currency

    vendors, bundles, exchange = {}, {}, {}
    for npc in data["creature_template"]:
        entry = npc["entry"]
        if entry not in stock:
            continue
        offers = []
        for item, currency in expand(entry):
            copper, count, flags = prices[item]
            if count > 1:
                bundles[str(item)] = count
            if currency:
                cost = costs[currency]
                exchange[str(currency)] = {
                    "honor": cost[1], "arena": cost[2], "bracket": cost[3], "rating": cost[14],
                    "tokens": {str(k): v for k, v in zip(cost[4:9], cost[9:14]) if k and v},
                }
                if not flags & 4:
                    copper = 0
            offers.append([str(item), copper, str(currency) if currency else ""])
        title = npc["subname"] or FALLBACK.get(entry, "General Goods")
        vendors[str(entry)] = {"name": npc["name"], "title": title, "offers": offers,
                               "race": races.get(entry, "")}
    assert len(stock) == len(vendors)
    zones = json.loads((PROJECT / "data/zones.json").read_text(encoding="utf8"))
    present = {str(n["id"]) for f in (PROJECT / "data/zones").glob("*.json")
               for n in json.loads(f.read_text(encoding="utf8"))["npcs"]}
    extra = defaultdict(list)
    for entry, zone in locations:
        if str(entry) not in present and str(zone) in zones and str(entry) not in extra[str(zone)]:
            extra[str(zone)].append(str(entry))
    visiting = sorted(vendors.keys() - present - {i for entries in extra.values() for i in entries})
    print(len(vendors), "vendors,", sum(len(v["offers"]) for v in vendors.values()), "offers,",
          len(visiting), "without a mapped spawn")
    write_json("vendor_catalog", dict(vendors=vendors, bundles=bundles, costs=exchange,
                                     extra=extra, visiting=visiting))


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("dump", type=Path)
    parser.add_argument("dbc", type=Path)
    args = parser.parse_args()
    catalog.TABLES = {"npc_vendor", "creature_template", "creature", "creature_template_model"}
    data = catalog.dump_tables(args.dump)
    ids = {r["entry"] for r in data["npc_vendor"]}
    locate = terrain_locator(args.dbc, args.dbc.parent / "maps", dbc)
    locations = [(r["id"], locate(r)) for r in data.pop("creature") if r["id"] in ids]
    prices = {int(r["entry"]): [int(r[k]) for k in ("BuyPrice", "BuyCount", "FlagsExtra")]
              for r in item_rows(args.dump)}
    races = vendor_races(args.dbc, {r["CreatureID"]: r["CreatureDisplayID"]
                                    for r in data["creature_template_model"] if r["Idx"] == 0})
    build(data, prices, {r[0]: r for r in dbc(args.dbc / "ItemExtendedCost.dbc")[0]}, locations, races)
