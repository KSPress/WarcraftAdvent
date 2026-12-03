"""Export map quest counts and compare the game's voice manifest to a local VoiceOver pack."""

import argparse
from collections import Counter, defaultdict
import csv
from functools import lru_cache
import json
from pathlib import Path
import re
import struct
import zipfile
import zlib

import build_catalog as catalog


PHASES = {"accept": "dialogue", "progress": "progress", "complete": "finish"}
CLIP = re.compile(r"(?:(m|f)-)?(\d+)-(accept|progress|complete)\.mp3")
STARTER_AREAS = {9: 9, 23: 9, 24: 9, 59: 9, 132: 132, 154: 154, 363: 363}
DB_TABLES = {
    "quest_template", "creature", "gameobject", "creature_queststarter", "creature_questender",
    "gameobject_queststarter", "gameobject_questender", "disables", "quest_request_items", "quest_offer_reward",
}


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def write_csv(path, fields, rows):
    with path.open("w", encoding="utf-8-sig", newline="") as output:
        writer = csv.DictWriter(output, fields)
        writer.writeheader()
        for row in rows:
            writer.writerow({key: excel_value(value) for key, value in row.items()})


def excel_value(value):
    if isinstance(value, str) and value.lstrip().startswith(("=", "+", "-", "@")):
        return "'" + value
    return value


def voice_pack(path):
    clips = defaultdict(list)
    titles = defaultdict(set)
    with zipfile.ZipFile(path) as archive:
        for entry in archive.infolist():
            if "/sounds/quests/" not in entry.filename or entry.is_dir():
                continue
            name = Path(entry.filename).name
            match = CLIP.fullmatch(name)
            if not match:
                raise ValueError(f"Unknown quest clip naming in {path}: {name}")
            _, quest_id, phase = match.groups()
            clips[int(quest_id), phase].append((name, entry.CRC))
        for entry in archive.namelist():
            if not entry.endswith("/quest_id_lookups.lua"):
                continue
            phase = title = ""
            for line in archive.read(entry).decode("utf-8-sig").splitlines():
                match = re.match(r'^(\t+)\["((?:[^"\\]|\\.)*)"\]\s*=\s*(.*)', line)
                if not match:
                    continue
                indent, key, value = match.groups()
                if len(indent) == 1:
                    phase = key
                elif len(indent) == 2:
                    title = key.replace(r'\"', '"').replace(r"\\", "\\")
                qid = re.fullmatch(r"(\d+),?", value.rstrip())
                if len(indent) >= 2 and qid and phase in PHASES:
                    titles[int(qid[1]), phase].add(title)
    return dict(clips), dict(titles)


def terrain_locator(dbc_dir, maps_dir):
    area_rows, strings = catalog.dbc(dbc_dir / "AreaTable.dbc")
    names = {row[0]: catalog.dbc_string(strings, row[11]).strip() for row in area_rows}
    parents = {row[0]: row[2] for row in area_rows}
    map_rows, _ = catalog.dbc(dbc_dir / "Map.dbc")
    linked = {row[0]: row[22] for row in map_rows}

    @lru_cache(maxsize=None)
    def grid_areas(map_id, gx, gy):
        path = maps_dir / f"{map_id:03d}{gx:02d}{gy:02d}.map"
        if not path.is_file():
            return ()
        with path.open("rb") as stream:
            _, offset, length = struct.unpack_from("<4sII", stream.read(20), 8)
            if not offset or not length:
                return ()
            stream.seek(offset)
            magic, flags, area = struct.unpack("<4sHH", stream.read(8))
            if magic != b"AREA":
                raise ValueError(f"Invalid area header in {path}")
            return (area,) if flags & 1 else struct.unpack("<256H", stream.read(512))

    def locate(row):
        map_id = row["map"]
        x = 32 - row["position_x"] / (1600 / 3)
        y = 32 - row["position_y"] / (1600 / 3)
        grid = grid_areas(map_id, int(x), int(y))
        area = row.get("areaId", 0) or (grid[(int(x * 16) & 15) * 16 + (int(y * 16) & 15)] if len(grid) > 1 else next(iter(grid), 0))
        if area in STARTER_AREAS:
            return STARTER_AREAS[area]
        return row.get("zoneId", 0) or parents.get(area) or area or linked.get(map_id, 0)

    return names, locate


def world_placements(dump_path, dbc_dir, maps_dir):
    original_tables = catalog.TABLES
    try:
        catalog.TABLES = DB_TABLES
        tables = catalog.dump_tables(dump_path)
    finally:
        catalog.TABLES = original_tables
    names, locate = terrain_locator(dbc_dir, maps_dir)
    quests = catalog.keyed(tables, "quest_template")
    disabled = {row["entry"] for row in tables["disables"] if row["sourceType"] == 1}
    placements = defaultdict(lambda: (set(), set()))
    unresolved = set()
    for kind in ("creature", "gameobject"):
        starts = catalog.relationships(tables[f"{kind}_queststarter"])
        ends = catalog.relationships(tables[f"{kind}_questender"])
        found = defaultdict(set)
        for row in tables[kind]:
            entry = row.get("id1", row.get("id", 0))
            if entry in starts or entry in ends:
                if area := locate(row):
                    found[entry].add(area)
        for entry in starts.keys() | ends.keys():
            areas = found.get(entry, set())
            if not areas:
                unresolved.update(starts.get(entry, ()))
            for area in areas:
                placements[area][0].update(starts.get(entry, ()))
                placements[area][1].update(ends.get(entry, ()))
    requests = catalog.keyed(tables, "quest_request_items")
    rewards = catalog.keyed(tables, "quest_offer_reward")
    return names, quests, disabled, placements, unresolved, requests, rewards


def app_placements(data, zones, quests):
    placements = {}
    for area, zone in zones.items():
        rows = read_json(data / "zones" / f"{area}.json")
        records = set(rows["quests"])
        starts = {qid for npc in rows["npcs"] for qid in npc["start"]}
        ends = {qid for npc in rows["npcs"] for qid in npc["end"]}
        expected = {qid for qid, quest in quests.items() if area in quest["zones"]}
        if records != expected or len(records) != zone["quests"] or not (starts | ends) <= records:
            raise ValueError(f"Inconsistent quest records in zone {area}")
        placements[area] = records, starts, ends
    return placements


def status(expected, files, configured, on_disk, match):
    if configured:
        if not on_disk:
            return "Assigned, MP3 missing"
        return "Assigned, verified" if match else "Assigned, bytes differ from pack"
    if on_disk:
        return "MP3 present, unassigned"
    if files:
        return "In pack, unassigned" if expected else "In pack, review phase text"
    return "Missing from pack" if expected else "No dialogue for phase"


def run(args):
    data = args.project / "data"
    zones = {int(k): v for k, v in read_json(data / "zones.json").items()}
    quests = {int(k): v for k, v in read_json(data / "quests.json").items()}
    app = app_placements(data, zones, quests)
    names, raw, disabled, world, unresolved, requests, rewards = world_placements(args.dump, args.dbc, args.maps)
    pack, pack_titles = voice_pack(args.voice_pack)
    disk = {p.name: zlib.crc32(p.read_bytes()) for p in (args.project / "assets" / "voice").glob("*.mp3")}
    empty = (set(), set(), set())
    names.update({area: zone["name"] for area, zone in zones.items()})
    quest_maps = defaultdict(list)
    for area, (records, _, _) in app.items():
        for qid in records:
            quest_maps[qid].append(area)

    audit = {}
    for qid in sorted(quests.keys() | raw.keys() | {qid for qid, _ in pack}):
        quest = quests.get(qid, {})
        source = raw.get(qid, {})
        title = quest.get("title", source.get("LogTitle", ""))
        audio = {"Quest ID": qid, "Quest": title, "In Warcraft Adventures": int(bool(quest)),
                 "In world snapshot": int(bool(source)), "Disabled in snapshot": int(qid in disabled),
                 "Quest level": quest.get("level", source.get("QuestLevel", "")),
                 "App map IDs": " | ".join(map(str, sorted(quest_maps[qid]))),
                 "App starters": " | ".join(quest.get("from", ())), "App turn-ins": " | ".join(quest.get("to", ()))}
        source_text = {"accept": source.get("QuestDescription") or source.get("LogDescription"),
                       "progress": requests.get(qid, {}).get("CompletionText"),
                       "complete": rewards.get(qid, {}).get("RewardText")}
        for phase, field in PHASES.items():
            clips = dict(pack.get((qid, phase), ()))
            file = f"{qid}-{phase}.mp3"
            title_options = pack_titles.get((qid, phase), ())
            configured = phase in quest.get("voice", ())
            app_text = bool(quest.get(field, "").strip() or (phase == "accept" and quest.get("brief", "").strip()))
            world_text = bool((source_text[phase] or "").strip())
            different_title = bool(title and title_options) and title.casefold() not in {v.casefold() for v in title_options}
            label = phase.title()
            audio.update({
                f"{label} app text": int(app_text), f"{label} source text": int(world_text),
                f"{label} assigned": int(configured),
                f"{label} pack files": " | ".join(sorted(clips)), f"{label} pack clip count": len(clips),
                f"{label} differing pack title": " | ".join(sorted(title_options)) if different_title else "",
                f"{label} status": status(app_text or world_text, clips, configured, file in disk, file in clips and clips[file] == disk.get(file)),
            })
        audit[qid] = audio

    zone_rows, placements = [], []
    for area in sorted(app.keys() | world.keys(), key=lambda n: (names.get(n, "").casefold(), n)):
        records, starts, ends = app.get(area, empty)
        raw_starts, raw_ends = world.get(area, empty[:2])
        raw_starts = raw_starts & raw.keys()
        raw_ends = raw_ends & raw.keys()
        enabled_starts = raw_starts - disabled
        zone = {"Zone": names.get(area) or f"Area {area}", "Area ID": area,
                "App illustration": zones.get(area, {}).get("map", "")}
        zone_rows.append({**zone, "Source starts": len(enabled_starts), "Source turn-ins": len(raw_ends - disabled),
                          "Source disabled starters": len(raw_starts & disabled), "App records": len(records),
                          "App starts": len(starts), "App turn-ins": len(ends),
                          "App fallback records": len(records - starts - ends),
                          "Source starts absent from app zone": len(enabled_starts - starts),
                          "App records with assigned voice": sum(assigned(audit[qid]) for qid in records),
                          "App records with pack voice": sum(has_voice(audit[qid]) for qid in records),
                          "Source starts with pack voice": sum(has_voice(audit[qid]) for qid in enabled_starts),
                          "Source starts with assigned voice": sum(assigned(audit[qid]) for qid in enabled_starts),
                          "Source starts with pack accept voice": sum(bool(audit[qid]["Accept pack clip count"]) for qid in enabled_starts),
                          "Source starts with assigned accept voice": sum(audit[qid]["Accept assigned"] for qid in enabled_starts)})
        for qid in sorted(records | raw_starts | raw_ends):
            row = audit[qid]
            placements.append({**zone, "Quest ID": qid, "Quest": row["Quest"],
                               "Source start": int(qid in raw_starts), "Source turn-in": int(qid in raw_ends),
                               "Disabled in snapshot": row["Disabled in snapshot"], "App record": int(qid in records),
                               "App start": int(qid in starts), "App turn-in": int(qid in ends),
                               **{f"{p.title()} status": row[f"{p.title()} status"] for p in PHASES}})

    args.output.mkdir(parents=True, exist_ok=True)
    write_csv(args.output / "Map Quest Counts.csv", zone_rows[0], zone_rows)
    write_csv(args.output / "Map Quest Assignments.csv", placements[0], placements)
    write_csv(args.output / "Quest VoiceOver Audit.csv", next(iter(audit.values())), audit.values())
    print(f"{len(raw):,} world quest templates, {len(quests):,} imported quests, {len(zones)} app zones, {len(zone_rows)} areas across both sources")
    print(f"{len(raw.keys() - quests.keys()):,} templates outside app, {len(unresolved):,} quest IDs with at least one starter without a mapped spawn")
    print(f"{sum(map(len, pack.values())):,} pack clips across {len({qid for qid, _ in pack}):,} quests, {len(disk):,} app MP3s")
    print(f"{sum(assigned(audit[qid]) for qid in quests):,} app quests with a clip, {sum(has_voice(audit[qid]) for qid in quests):,} app quests with pack clips")
    for phase in PHASES:
        print(phase, Counter(audit[qid][f"{phase.title()} status"] for qid in quests))
    print("Matching physical pack files:", sum(len(clips) for (qid, _), clips in pack.items() if qid in quests))
    print("App map records/starts and source starts/turn-ins:")
    print(*[row for row in zone_rows if row["Area ID"] in (9, 12, 1519, 40, 44, 10, 148, 361)], sep="\n")


def assigned(row):
    return any(row[f"{phase.title()} assigned"] for phase in PHASES)


def has_voice(row):
    return any(row[f"{phase.title()} pack clip count"] for phase in PHASES)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, default=catalog.PROJECT)
    for option in ("dump", "dbc", "maps", "voice-pack", "output"):
        parser.add_argument("--" + option, type=Path, required=True)
    run(parser.parse_args())
