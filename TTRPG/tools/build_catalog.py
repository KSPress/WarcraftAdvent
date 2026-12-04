"""Build the private tabletop catalog from a local AzerothCore dump and asset kit."""
import argparse
from collections import defaultdict
import json
from pathlib import Path
import random
import re
import shutil
import struct
import subprocess
import tempfile
import zipfile

from PIL import Image, ImageDraw, ImageFilter
from seasonal_quests import EVENT_TABLES, prune, seasonal_records

PROJECT = Path(__file__).resolve().parents[1]
INTERFACE_ART = {
    "1000005568.jpg": "workbench.jpg", "1000005569.jpg": "planks.jpg",
    "1000005570.jpg": "inlay.jpg", "1000005571.jpg": "brass.jpg",
    "f1299abfe3b232c91423f803fad7009c.jpg": "banners.jpg",
}
TABLES = set("""
creature creature_template creature_queststarter creature_questender
gameobject gameobject_template gameobject_queststarter gameobject_questender
quest_template quest_template_addon quest_offer_reward quest_request_items quest_greeting
gossip_menu npc_text item_template itemdisplayinfo_dbc npc_vendor quest_money_reward
conditions disables creature_template_model
""".split()) | EVENT_TABLES
TOKEN = re.compile(rb"""'(?:[^'\\]|\\.)*'|[^(),\s]+|[(),]""")
ESCAPES = {b"n": b"\n", b"r": b"\r", b"t": b"\t", b"0": b"", b"Z": b"\x1a"}
ZONES = {
    12: "elwynn", 14: "durotar", 1: "dunmorogh", 85: "tirisfal", 141: "teldrassil",
    215: "mulgore", 3430: "", 3524: "", 40: "westfall", 17: "barrens",
    44: "redridge", 10: "duskwood", 38: "lochmodan", 130: "silverpine",
    148: "darkshore", 331: "ashenvale", 267: "hillsbrad", 11: "wetlands",
    45: "arathi", 36: "alterac", 3: "badlands", 4: "blastedlands",
    8: "swampofsorrows", 33: "stranglethorn", 47: "hinterlands",
    51: "searinggorge", 46: "burningsteppes", 41: "deadwindpass",
    28: "wplaguelands", 139: "eplaguelands", 406: "stonetalon", 405: "desolace",
    400: "1kneedles", 357: "feralas", 15: "dustwallowmarsh", 440: "tanaris",
    490: "ungorocrater", 1377: "silithus", 16: "azshara", 361: "felwood",
    493: "moonglade", 618: "winterspring", 1519: "stormwind", 1537: "ironforge",
    1637: "orgrimmar", 1638: "thunderbluff", 1657: "darnassus", 1497: "undercity",
    9: "northshire", 363: "valley_of_trials", 132: "coldridge_valley", 154: "deathknell",
}
STARTER_ZONES = {12, 14, 1, 85, 141, 215, 3430, 3524, 9, 363, 132, 154}
STARTER_ITEMS = {25, 35, 36, 37, 2092, 2504, 2361, 117, 159, 4540, 4604, 4496, 6948, 2070}
EXPANSION_MAPS = {530, 532, 534, 540, 542, 543, 544, 545, 546, 547, 548, 550, 552, 553, 554, 555, 556, 557, 558, 560, 564, 565, 568, 580, 585}
NORTHREND = {3537, 495, 65, 394, 66, 3711, 210, 67, 4197, 4395, 2817, 4742}
ZONES.update(dict.fromkeys(NORTHREND, ""))


def value(token):
    if token.startswith(b"'"):
        return re.sub(rb"\\(.)", lambda m: ESCAPES.get(m[1], m[1]), token[1:-1]).decode("utf-8", "replace")
    if token == b"NULL":
        return ""
    return float(token) if any(c in token for c in (b".", b"e", b"E")) else int(token)


def dump_tables(source):
    output = defaultdict(list)
    columns = {}
    table = None
    with source.open("rb") as dump:
        for line in dump:
            if line.startswith(b"CREATE TABLE "):
                name = line.split(b"`")[1].decode()
                table = name if name in TABLES else None
                if table:
                    columns[table] = []
            elif table and line.startswith(b"  `"):
                columns[table].append(line.split(b"`")[1].decode())
            elif line.startswith(b")"):
                table = None
            elif line.startswith(b"INSERT INTO "):
                name = line.split(b"`", 2)[1].decode()
                if name not in columns:
                    continue
                values = line.split(b" VALUES ", 1)[1].rstrip(b";\r\n")
                for match in TOKEN.finditer(values):
                    token = match[0]
                    if token == b"(":
                        row = []
                    elif token == b")":
                        if len(row) != len(columns[name]):
                            raise ValueError(f"{name}: read {len(row)} of {len(columns[name])} columns")
                        output[name].append(dict(zip(columns[name], row)))
                    elif token != b",":
                        row.append(value(token))
    return output


def dbc(path):
    data = path.read_bytes()
    magic, count, fields, size, strings = struct.unpack_from("<4s4I", data)
    assert magic == b"WDBC" and fields * 4 == size, path
    end = 20 + count * size
    return list(struct.iter_unpack(f"<{fields}I", data[20:end])), data[end:end + strings]


def dbc_string(pool, offset):
    return pool[offset:pool.index(b"\0", offset)].decode("utf-8", "replace")


def as_float(word):
    return struct.unpack("<f", struct.pack("<I", word))[0]


def keyed(tables, name, key="ID"):
    return {row[key]: row for row in tables[name]}


def relationships(rows):
    result = defaultdict(set)
    for row in rows:
        result[row["id"]].add(row["quest"])
    return result


def write_json(name, data):
    (PROJECT / "data" / (name + ".json")).write_text(
        json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8"
    )


def convert(src, dest, limit, quality=88):
    dest = PROJECT / "assets" / dest
    dest.parent.mkdir(parents=True, exist_ok=True)
    with Image.open(src) as opened:
        im = opened.convert("RGBA" if "A" in opened.getbands() or "transparency" in opened.info else "RGB")
        im.thumbnail(limit, Image.Resampling.LANCZOS)
        im.save(dest, quality=quality)


def make_materials():
    rng = random.Random(783)
    for name, size, color in [
        ("oak", (980, 620), (52, 27, 17)),
        ("paper", (512, 512), (239, 208, 152)),
    ]:
        width, height = size
        noise = Image.effect_noise(size, 14).convert("L")
        grain = Image.new("L", size, 128)
        draw = ImageDraw.Draw(grain)
        if name == "oak":
            for _ in range(3200):
                x, y = rng.randrange(-110, width), rng.randrange(height)
                draw.line((x, y, x + rng.randrange(12, 245), y + rng.choice((0, 0, 1))), fill=rng.randrange(80, 165))
            for y in range(77, height, 78):
                draw.line((0, y, width, y), fill=20, width=2)
                draw.line((0, y + 2, width, y + 2), fill=172, width=1)
        else:
            for _ in range(7800):
                x, y = rng.randrange(width), rng.randrange(height)
                draw.point((x, y), fill=rng.randrange(30, 210))
            grain = grain.filter(ImageFilter.GaussianBlur(0.7))
        image = Image.new("RGB", size)
        grain_values = grain.get_flattened_data() if hasattr(grain, "get_flattened_data") else grain.getdata()
        noise_values = noise.get_flattened_data() if hasattr(noise, "get_flattened_data") else noise.getdata()
        image.putdata([
            tuple(int(max(0, min(255, base + (g - 128) * .36 + (n - 128) * .31))) for base in color)
            for g, n in zip(grain_values, noise_values)
        ])
        image.save(PROJECT / "assets" / (name + ".webp"), quality=90)


def import_client_origins(args):
    if not args.mpqtool or not args.client_data:
        return
    race_names = {
        "HUMAN": ("Human", "human"), "DWARF": ("Dwarf", "dwarf"), "GNOME": ("Gnome", "gnome"),
        "NIGHTELF": ("Night Elf", "nelf"), "ORC": ("Orc", "orc"), "TROLL": ("Darkspear", "troll"),
        "TAUREN": ("Tauren", "tauren"), "SCOURGE": ("Forsaken", "undead"),
        "BLOODELF": ("Blood Elf", "bloodelf"),
    }
    sources = {
        "stories.lua": r"Interface\GlueXML\GlueStrings.lua",
        "creation.lua": r"Interface\GlueXML\CharacterCreate.lua",
        "races.blp": r"Interface\Glues\CharacterCreate\UI-CharacterCreate-Races.blp",
    }
    with tempfile.TemporaryDirectory(dir=PROJECT / "tools") as directory:
        scratch = Path(directory)
        for filename, archive_path in sources.items():
            subprocess.run([args.mpqtool, "find", args.client_data, archive_path, scratch / filename],
                           stdout=subprocess.DEVNULL, check=False)
        stories = scratch / "stories.lua"
        if stories.is_file():
            lookup = dict(re.findall(r'^RACE_INFO_([A-Z]+)\s*=\s*("(?:[^"\\]|\\.)*")',
                                     stories.read_text(encoding="utf-8-sig", errors="replace"), flags=re.M))
            destination = PROJECT / "data" / "racial_lore.json"
            lore = json.loads(destination.read_text(encoding="utf-8-sig")) if destination.is_file() else {}
            for key, (name, _) in race_names.items():
                if key == "SCOURGE" and "FORSAKEN" in lookup:
                    # On the modified client, slot 5 describes Forgotten while slot 29 describes Forsaken.
                    if key in lookup:
                        lore["Forgotten"] = json.loads(lookup[key])
                    lore[name] = json.loads(lookup["FORSAKEN"])
                elif key in lookup:
                    lore[name] = json.loads(lookup[key])
            write_json("racial_lore", lore)
        sheet = scratch / "races.blp"
        creation = scratch / "creation.lua"
        if sheet.is_file() and creation.is_file():
            coordinates = dict(re.findall(r'\["([A-Z]+)_MALE"\]\s*=\s*\{([^}]+)\}',
                                          creation.read_text(encoding="utf-8-sig", errors="replace")))
            with Image.open(sheet) as opened:
                icons = opened.convert("RGBA")
                for key, (_, slug) in race_names.items():
                    if key not in coordinates:
                        continue
                    left, right, top, bottom = map(float, coordinates[key].split(","))
                    crop = (round(left * icons.width), round(top * icons.height),
                            round(right * icons.width), round(bottom * icons.height))
                    icons.crop(crop).save(PROJECT / "assets" / "portraits" / (slug + ".webp"), lossless=True)


def build(args):
    if args.interface_art:
        interface = PROJECT / "assets" / "ui"
        interface.mkdir(parents=True, exist_ok=True)
        for source, destination in INTERFACE_ART.items():
            candidates = sorted(args.interface_art.rglob(source))
            if not candidates:
                raise FileNotFoundError(f"Missing interface asset {source} in {args.interface_art}")
            shutil.copyfile(candidates[0], interface / destination)
    tables = dump_tables(args.dump)
    assert tables["quest_template"] and tables["creature"], "World dump contains no quest or creature data"
    areas, area_strings = dbc(args.dbc / "AreaTable.dbc")
    areas = {row[0]: (row[1], row[2], dbc_string(area_strings, row[11])) for row in areas}
    map_rows, _ = dbc(args.dbc / "WorldMapArea.dbc")
    from quest_terrain import terrain_locator
    terrain_dir = args.maps or args.dbc.parent / "maps"
    terrain = terrain_locator(args.dbc, terrain_dir, dbc) if terrain_dir.is_dir() else None
    rectangles = {r[2]: (r[1], *map(as_float, r[4:8])) for r in map_rows if r[2] and r[4] != r[5] and r[6] != r[7]}
    map_rectangles = defaultdict(list)
    for area, (map_id, left, right, top, bottom) in rectangles.items():
        map_rectangles[map_id].append((abs((right-left)*(bottom-top)), area, left, right, top, bottom))
    for matches in map_rectangles.values():
        matches.sort()

    def locate(row):
        map_id, x, y = row["map"], row["position_x"], row["position_y"]
        if terrain:
            return terrain(row)
        if map_id == 0 and -9035 < x < -8325 and -450 < y < 265:
            return 9
        if map_id == 1 and -850 < x < -200 and -4460 < y < -4020:
            return 363
        if map_id in EXPANSION_MAPS and row["zoneId"] not in {3430, 3433, 3487, 3524, 3525, 3557, 4080}:
            return 0
        zone = row["areaId"] if row["areaId"] in STARTER_ZONES else row["zoneId"] or row["areaId"]
        if zone:
            while zone in areas and zone not in rectangles and zone not in ZONES and areas[zone][1]:
                zone = areas[zone][1]
            return zone
        for _, area, left, right, top, bottom in map_rectangles[map_id]:
            if min(left, right) <= y <= max(left, right) and min(top, bottom) <= x <= max(top, bottom):
                return area
        return 0

    def pin(zone, x, y):
        bounds = rectangles.get({9: 12, 363: 14, 132: 1, 154: 85}.get(zone, zone))
        if not bounds or zone in (9, 363, 132, 154):
            return []
        _, left, right, top, bottom = bounds
        u, v = (y - left) / (right - left), (x - top) / (bottom - top)
        return [round(u, 4), round(v, 4)] if 0 <= u <= 1 and 0 <= v <= 1 else []

    quests = keyed(tables, "quest_template")
    npc_rows = keyed(tables, "creature_template", "entry")
    object_rows = keyed(tables, "gameobject_template", "entry")
    rewards = keyed(tables, "quest_offer_reward")
    requests = keyed(tables, "quest_request_items")
    addons = keyed(tables, "quest_template_addon")
    disabled = {row["entry"] for row in tables["disables"] if row["sourceType"] == 1}
    previous = defaultdict(set)
    groups = defaultdict(set)
    breadcrumbs = defaultdict(set)
    relations = defaultdict(lambda: defaultdict(list))
    condition_refs = defaultdict(list)
    for qid, addon in addons.items():
        if addon["PrevQuestID"] and abs(addon["PrevQuestID"]) in quests:
            previous[qid].add(addon["PrevQuestID"])
        if addon["NextQuestID"] in quests:
            previous[addon["NextQuestID"]].add(qid)
        if addon["ExclusiveGroup"]:
            groups[addon["ExclusiveGroup"]].add(qid)
        if addon["BreadcrumbForQuestId"] in quests:
            breadcrumbs[addon["BreadcrumbForQuestId"]].add(qid)
    for condition in tables["conditions"]:
        if condition["SourceTypeOrReferenceId"] < 0:
            condition_refs[-condition["SourceTypeOrReferenceId"]].append(condition)

    def quest_condition(condition, seen=frozenset()):
        kind = condition["ConditionTypeOrReference"]
        negated = int(bool(condition["NegativeCondition"]))
        if kind < 0 and -kind not in seen:
            ref = defaultdict(list)
            for row in condition_refs[-kind]:
                ref[row["ElseGroup"]].append(quest_condition(row, seen | {-kind}))
            return ["or", negated, [list(branch) for branch in ref.values()]]
        if kind in {8, 9, 14, 28, 47}:
            return [kind, negated, condition["ConditionValue1"], condition["ConditionValue2"]]
        return []

    for condition in tables["conditions"]:
        if condition["SourceTypeOrReferenceId"] == 19:
            relations[condition["SourceEntry"]][condition["ElseGroup"]].append(quest_condition(condition))
    greetings = {row["ID"]: row["Greeting"] for row in tables["quest_greeting"] if row["type"] == 0}
    money = keyed(tables, "quest_money_reward", "Level")

    npc_start = relationships(tables["creature_queststarter"])
    npc_end = relationships(tables["creature_questender"])
    obj_start = relationships(tables["gameobject_queststarter"])
    obj_end = relationships(tables["gameobject_questender"])
    vendors = defaultdict(list)
    for row in tables["npc_vendor"]:
        if row["item"] > 0 and row["ExtendedCost"] == 0:
            vendors[row["entry"]].append(row["item"])
    gossip_text = keyed(tables, "npc_text")
    gossip_menus = defaultdict(list)
    for row in tables["gossip_menu"]:
        menu = row.get("MenuID", row.get("entry", 0))
        txt = gossip_text.get(row.get("TextID", row.get("text_id", 0)), {})
        line = txt.get("text0_0") or txt.get("text0_1")
        if line and line not in gossip_menus[menu]:
            gossip_menus[menu].append(line)
    included = defaultdict(dict)
    identities = {}
    models = {}
    for row in tables["creature_template_model"]:
        if row["Idx"] == 0:
            models[row["CreatureID"]] = row["CreatureDisplayID"]
    display_rows, _ = dbc(args.dbc / "CreatureDisplayInfo.dbc")
    display_extras, _ = dbc(args.dbc / "CreatureDisplayInfoExtra.dbc")
    race_rows, race_strings = dbc(args.dbc / "ChrRaces.dbc")
    race_tokens = {r[0]: re.sub(r"[^a-z]", "", dbc_string(race_strings, r[14]).lower()) for r in race_rows}
    race_tokens[5] = "scourge"
    extra_tokens = {r[0]: race_tokens[r[1]] + ("female" if r[2] == 1 else "male")
                    for r in display_extras if race_tokens.get(r[1]) and r[2] in (0, 1)}
    voice_models = {r[0]: extra_tokens[r[3]] for r in display_rows if r[3] in extra_tokens}

    def register(zone, entry, name, role, starts, ends, x, y, intro="", vendor=None, voice_model=""):
        if entry in included[zone]:
            return
        included[zone][entry] = {"id": entry, "name": name, "role": role, "start": sorted(starts),
                                 "end": sorted(ends), "pin": pin(zone, x, y), "greeting": intro,
                                 "shop": vendor or [], "voice_model": voice_model}
        identities[entry] = name

    for row in tables["creature"]:
        entry = row.get("id1", row.get("id", 0))
        npc = npc_rows.get(entry)
        if not npc:
            continue
        flags = row["npcflag"] or npc["npcflag"]
        starts, ends = npc_start[entry], npc_end[entry]
        if not (starts or ends or flags & (1 | 16 | 128 | 4096 | 8192)):
            continue
        zone = locate(row)
        if entry == 197:
            zone = 9
        if not zone:
            continue
        roles = [label for flag, label in [(16, "Trainer"), (128, "Vendor"), (4096, "Repair"),
                                           (8192, "Flight master"), (65536, "Innkeeper")] if flags & flag]
        if starts or ends:
            roles.insert(0, "Quest giver")
        if npc["subname"] and npc["subname"] not in roles:
            roles.append(npc["subname"])
        register(zone, entry, npc["name"], " · ".join(roles) or "Local", starts, ends, row["position_x"],
                 row["position_y"], greetings.get(entry) or "\n\n".join(gossip_menus[npc["gossip_menu_id"]][:3]),
                 vendors[entry], voice_models.get(row.get("modelid", 0) or models.get(entry, 0), ""))
    for row in tables["gameobject"]:
        entry = row["id"]
        if not (obj_start[entry] or obj_end[entry]):
            continue
        zone = locate(row)
        obj = object_rows.get(entry)
        if zone and obj:
            register(zone, -entry, obj["name"], "Quest object", obj_start[entry], obj_end[entry],
                     row["position_x"], row["position_y"])

    quest_zones = defaultdict(set)
    quest_sources = defaultdict(set)
    quest_turnins = defaultdict(set)
    for zone, npcs in included.items():
        for entry, npc in npcs.items():
            for qid in npc["start"] + npc["end"]:
                quest_zones[qid].add(zone)
            for qid in npc["start"]:
                quest_sources[qid].add(entry)
            for qid in npc["end"]:
                quest_turnins[qid].add(entry)

    if not args.quests_only:
        build_art(args)
    items = keyed(tables, "item_template", "entry")
    item_ids = {iid for iid in items if iid < 60000} | STARTER_ITEMS
    item_ids.update(i for stock in vendors.values() for i in stock)
    catalog_quests = {}
    # Every template remains referenceable by its chain, even when it has no map assignment.
    for qid, row in quests.items():
        zones = quest_zones[qid]
        sort = row["QuestSortID"]
        if not zones and sort > 0 and sort in areas:
            zones.add(sort)
            included[sort]
        guaranteed = [[row[f"RewardItem{i}"], row[f"RewardAmount{i}"]] for i in range(1,5) if row[f"RewardItem{i}"] in items]
        choices = [[row[f"RewardChoiceItemID{i}"], row[f"RewardChoiceItemQuantity{i}"]] for i in range(1,7) if row[f"RewardChoiceItemID{i}"] in items]
        objectives = []
        for i in range(1, 5):
            target = row[f"RequiredNpcOrGo{i}"]
            if target:
                name = (npc_rows.get(target) if target > 0 else object_rows.get(-target)) or {}
                objectives.append([row[f"ObjectiveText{i}"] or name.get("name", "Objective"), row[f"RequiredNpcOrGoCount{i}"]])
        for i in range(1, 7):
            item = row[f"RequiredItemId{i}"]
            if item in items:
                objectives.append([items[item]["name"], row[f"RequiredItemCount{i}"], item])
                item_ids.add(item)
        if row["RequiredPlayerKills"]:
            objectives.append(["Defeat rival combatants", row["RequiredPlayerKills"]])
        for item, _ in guaranteed + choices:
            item_ids.add(item)
        if row["StartItem"] in items:
            item_ids.add(row["StartItem"])
        fixed_money = max(0, row["RewardMoney"])
        if not fixed_money and row["RewardMoneyDifficulty"]:
            fixed_money = money.get(max(1, row["QuestLevel"]), {}).get(f"Money{row['RewardMoneyDifficulty']}", 0)
        addon = addons.get(qid, {})
        catalog_quests[qid] = {
            "id": qid, "title": row["LogTitle"], "brief": row["LogDescription"],
            "dialogue": row["QuestDescription"], "progress": requests.get(qid, {}).get("CompletionText", ""),
            "finish": rewards.get(qid, {}).get("RewardText", ""), "objectives": objectives,
            "zones": sorted(zones), "from": [identities[e] for e in sorted(quest_sources[qid])],
            "to": [identities[e] for e in sorted(quest_turnins[qid])],
            "rewards": guaranteed, "choices": choices, "money": fixed_money, "mask": row["AllowableRaces"],
            "level": row["QuestLevel"], "prev": addon.get("PrevQuestID", 0),
            "next": addon.get("NextQuestID", 0) or row["RewardNextQuest"],
            "requirements": sorted(previous[qid]), "group": addon.get("ExclusiveGroup", 0),
            "alternatives": sorted(groups[addon.get("ExclusiveGroup", 0)] - {qid}),
            "breadcrumb_for": addon.get("BreadcrumbForQuestId", 0), "breadcrumbs": sorted(breadcrumbs[qid]),
            "quest_conditions": list(relations[qid].values()), "disabled": qid in disabled,
            "class_mask": addon.get("AllowableClasses", 0),
            "start_contacts": sorted(quest_sources[qid]), "end_contacts": sorted(quest_turnins[qid]),
            "start_item": row["StartItem"], "cost": max(0, -row["RewardMoney"]),
        }
    if args.quests_only:
        catalog_items = {int(i): value for i, value in json.loads((PROJECT / "data/items.json").read_text(encoding="utf-8")).items()}
    else:
        catalog_items = build_items(args, tables, items, item_ids)
    for item_id in item_ids:
        if args.quests_only and item_id not in catalog_items and item_id in items:
            m = items[item_id]
            catalog_items[item_id] = {"name": m["name"], "quality": m["Quality"], "icon": "", "type": m["InventoryType"],
                                      "class": m["class"], "subclass": m["subclass"], "stack": max(1, min(1000, m["stackable"])),
                                      "bag": m["ContainerSlots"], "description": m["description"], "damage": 0,
                                      "armor": 0, "bonus": "", "sell": m["SellPrice"], "buy": m["BuyPrice"]}
    for item_id, item in items.items():
        if item_id in catalog_items:
            catalog_items[item_id]["item_level"] = item["ItemLevel"]
        if item_id in catalog_items and item["startquest"] in catalog_quests:
            catalog_items[item_id]["starts_quest"] = item["startquest"]
            catalog_quests[item["startquest"]].setdefault("offer_items", []).append(item_id)
    from quest_voice import build_voice_archive, voice_title_conflicts
    seasonal, _ = seasonal_records(tables)
    catalog_quests = {qid: quest for qid, quest in catalog_quests.items() if qid not in seasonal}
    packs = [args.kit / "AI_VoiceOverData_Vanilla-v1.0.0.zip", *args.voice_pack]
    voiced = build_voice_archive(packs, catalog_quests, PROJECT / "assets/quest_voice.zip", args.ffmpeg)
    write_json("quest_voice_review", voice_title_conflicts(packs, catalog_quests))
    write_zones(included, areas, catalog_quests, catalog_items)
    write_json("quests", catalog_quests)
    write_json("items", catalog_items)
    prune(PROJECT, tables)
    print(f"{len(catalog_quests)} quest templates, {len(catalog_items)} items, {voiced} audio clips.", flush=True)


def build_art(args):
    map_dir = args.kit / "wowclassic_illus_maps" / "WoW Classic Maps"
    for path in (map_dir / "Explored zones").iterdir():
        if path.suffix.lower() in {".png", ".jpg", ".webp"}:
            convert(path, f"maps/{path.stem.lower()}.webp", (1440, 1120))
    for i, path in enumerate(sorted((map_dir / "Dungeons").glob("*.webp")), 1):
        convert(path, f"maps/dungeon_{i}.webp", (1440, 1120))
    for src, dest in [("logo.png", "title.png"), ("emblem.png", "emblem.png"),
                      ("UI Examples/Backpack Icon.png", "backpack.png")]:
        convert(args.kit / src, dest, (960, 640) if dest == "title.png" else (256, 256))
    for src, dest in [("MORPHEUS.TTF", "display.ttf"), ("FRIZQT__.TTF", "reading.ttf")]:
        shutil.copyfile(args.kit / "fonts" / src, PROJECT / "assets" / dest)
    for crest in (args.kit / "Classes" / "Class Crests").glob("*.png"):
        slug = {"Rouge": "rogue", "Psion": "scion"}.get(crest.stem, crest.stem.lower().replace(" ", "_"))
        convert(crest, f"crests/{slug}.webp", (164, 164))
    for portrait in (args.kit / "Classes/Class Spell Icons/wowiconpack/WoW Icon Pack/Characters and Creatures").glob("*.png"):
        convert(portrait, f"portraits/{portrait.stem.lower()}.webp", (128, 128))
    import_client_origins(args)
    with Image.open(args.kit / "emblem.png") as original:
        emblem = original.convert("RGBA")
        emblem.thumbnail((490, 490), Image.Resampling.LANCZOS)
        square = Image.new("RGBA", (512, 512))
        square.paste(emblem, ((512 - emblem.width) // 2, (512 - emblem.height) // 2))
        square.save(PROJECT / "assets" / "emblem.png")
        square.save(PROJECT / "assets" / "emblem.ico", sizes=[(n, n) for n in (16, 32, 48, 64, 128, 256)])
        emblem.thumbnail((258, 258), Image.Resampling.LANCZOS)
        adaptive = Image.new("RGBA", (432, 432))
        adaptive.paste(emblem, ((432 - emblem.width) // 2, (432 - emblem.height) // 2))
        adaptive.save(PROJECT / "assets" / "android_emblem.png")
        Image.new("RGB", (432, 432), "#2d190f").save(PROJECT / "assets" / "android_oak.png")
    make_materials()

def build_items(args, tables, items, item_ids):
    display, display_pool = dbc(args.dbc / "ItemDisplayInfo.dbc")
    icons = {row[0]: dbc_string(display_pool, row[5]).lower() for row in display}
    icons.update({row["ID"]: row["InventoryIcon_1"].lower() for row in tables["itemdisplayinfo_dbc"] if row["InventoryIcon_1"]})
    progression = {4: "Strength", 5: "Intellect", 6: "Spirit", 3: "Agility"}
    catalog_items = {}
    special_icons = {
        "ability_racial_rocketbarrage", "ability_racial_darkflight",
        "achievement_character_bloodelf_male", "inv_bannerpvp_01", "inv_bannerpvp_02",
        "inv_misc_book_09", "inv_misc_map_01", "inv_misc_bag_07", "inv_misc_dice_01",
        "inv_shield_05", "inv_misc_groupneedmore", "inv_misc_questionmark", "inv_misc_coin_01",
    }
    for iid in sorted(item_ids & items.keys()):
        row = items[iid]
        inventory = row["InventoryType"]
        level = row["ItemLevel"]
        item_class = row["class"]
        quality = row["Quality"]
        damage = 0
        if item_class == 2 and inventory:
            damage = min(12, (8 if inventory in (15, 17, 26) else 6 if row["subclass"] not in (15, 19) else 4) + (2 if quality >= 3 else 0) + (2 if level >= 60 else 0))
        armor = min(10, 2 + 2 * min(3, row["subclass"]) + (2 if quality >= 3 else 0)) if row["armor"] and (inventory in (5, 14, 20)) else 0
        traits = [(row[f"stat_value{i}"], progression[row[f"stat_type{i}"]])
                  for i in range(1, 11) if row[f"stat_type{i}"] in progression and row[f"stat_value{i}"] > 0]
        top_trait = max(traits, default=(0, ""))
        catalog_items[iid] = {
            "name": row["name"], "icon": icons.get(row["displayid"], "").lower(), "quality": quality,
            "type": inventory, "class": item_class, "subclass": row["subclass"],
            "collection": row["subclass"] if item_class == 15 and row["subclass"] in (2, 5) else 0, "stack": max(1, min(1000, row["stackable"])),
            "bag": row["ContainerSlots"], "description": row["description"], "damage": damage,
            "armor": armor, "bonus": top_trait[1] if quality >= 2 and top_trait[0] and inventory else "",
            "buy": row["BuyPrice"], "sell": row["SellPrice"],
        }

    desired = {item["icon"] for item in catalog_items.values()} | special_icons
    desired = {name for name in desired if re.fullmatch(r"[a-z0-9_-]+", name)}
    icon_path = PROJECT / "assets" / "icons"
    icon_path.mkdir(exist_ok=True)
    tgas = {file.stem.lower(): file for file in (args.kit / "Classes/Class Spell Icons/cold-cata/ICONS").iterdir()}
    if args.mpqtool and args.client_data:
        with tempfile.TemporaryDirectory(dir=PROJECT / "tools") as scratch:
            extract = Path(scratch)
            listfile = extract / "icons.txt"
            listfile.write_text("".join(f"Interface\\Icons\\{name}.blp\n" for name in sorted(desired - tgas.keys())), encoding="ascii")
            subprocess.run([args.mpqtool, "findmany", args.client_data, listfile, extract],
                           stdout=subprocess.DEVNULL, check=False)
            for path in extract.rglob("*.blp"):
                try:
                    convert(path, f"icons/{path.stem.lower()}.webp", (64, 64), 83)
                except OSError:
                    pass
    for name in sorted(desired & tgas.keys()):
        convert(tgas[name], f"icons/{name}.webp", (64, 64), 86)
    for item in catalog_items.values():
        if not (icon_path / (item["icon"] + ".webp")).is_file():
            item["icon"] = ""

    return catalog_items


def write_zones(included, areas, catalog_quests, catalog_items):
    zones = {}
    all_zones = set(included) | set(ZONES)
    for area_id in all_zones:
        map_id, _, name = areas.get(area_id, (0, 0, str(area_id)))
        zone_quests = sorted(qid for qid, quest in catalog_quests.items() if area_id in quest["zones"])
        npcs = sorted(included[area_id].values(), key=lambda npc: (not npc["start"], npc["name"].casefold()))
        for npc in npcs:
            npc["start"] = [qid for qid in npc["start"] if qid in catalog_quests]
            npc["end"] = [qid for qid in npc["end"] if qid in catalog_quests]
            npc["shop"] = [iid for iid in npc["shop"] if iid in catalog_items]
        name = {9: "Northshire Abbey", 363: "Valley of Trials", 132: "Coldridge Valley", 154: "Deathknell"}.get(area_id, name)
        map_name = f"northrend_{area_id}" if (PROJECT / "assets" / "maps" / f"northrend_{area_id}.webp").is_file() else ZONES.get(area_id, "")
        zones[area_id] = {"name": name, "map": map_name, "continent": map_id,
                          "quests": len(zone_quests), "npcs": len(npcs)}
        write_json(f"zones/{area_id}", {"npcs": npcs, "quests": zone_quests})
    write_json("zones", zones)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dump", type=Path, required=True)
    parser.add_argument("--dbc", type=Path, required=True)
    parser.add_argument("--maps", type=Path)
    parser.add_argument("--quests-only", action="store_true")
    parser.add_argument("--voice-pack", type=Path, action="append", default=[])
    parser.add_argument("--ffmpeg", type=Path, help="Optional encoder for the bundled mobile speech copy")
    parser.add_argument("--kit", type=Path, required=True)
    parser.add_argument("--mpqtool", type=Path)
    parser.add_argument("--client-data", type=Path)
    parser.add_argument("--interface-art", type=Path, help="Folder containing the supplied private UI plates")
    (PROJECT / "data" / "zones").mkdir(parents=True, exist_ok=True)
    build(parser.parse_args())




