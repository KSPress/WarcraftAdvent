"""Exclude holiday and temporary world-event quests from the offline catalog."""

import argparse
from collections import defaultdict
import json
from pathlib import Path
import shutil
from zipfile import ZipFile

from quest_voice import CLIP

EVENT_TABLES = {
    "game_event", "game_event_creature", "game_event_creature_quest",
    "game_event_gameobject_quest", "game_event_quest_condition",
}
# The original categories are defined in the client QuestSort table.
SEASONAL_SORTS = {22, 284, 364, 365, 366, 368, 369, 370, 374, 375, 376}
# The chicken emote quest is permanently available despite its Special sort.
PERMANENT_SPECIAL = {3861}
EXTRA_EVENTS = {6, 61, 90}  # New Year's Eve, Zalazane's Fall, fishing tournament turn-ins.
EVENT_INTRODUCTIONS = {7905, 7926}  # Darkmoon introductions categorized by city.


def seasonal_records(tables):
    event_ids = EXTRA_EVENTS | {row["eventEntry"] for row in tables["game_event"] if row["holiday"]}
    removed = EVENT_INTRODUCTIONS | {
        row["ID"] for row in tables["quest_template"]
        if -row["QuestSortID"] in SEASONAL_SORTS and row["ID"] not in PERMANENT_SPECIAL
    }
    for table in ("game_event_creature_quest", "game_event_gameobject_quest", "game_event_quest_condition"):
        removed.update(row["quest"] for row in tables[table] if row["eventEntry"] in event_ids)
    branches = defaultdict(dict)
    for row in tables["conditions"]:
        if row["SourceTypeOrReferenceId"] != 19:
            continue
        group = branches[row["SourceEntry"]]
        branch = row["ElseGroup"]
        event_required = (row["ConditionTypeOrReference"] == 12 and not row["NegativeCondition"]
                          and row["ConditionValue1"] in event_ids)
        group[branch] = group.get(branch, False) or event_required
    removed.update(quest for quest, routes in branches.items() if all(routes.values()))

    seasonal_spawns = {row["guid"] for row in tables["game_event_creature"]
                       if row["eventEntry"] in event_ids}
    seasonal_npcs, ordinary_npcs = set(), set()
    for row in tables["creature"]:
        entry = row.get("id1", row.get("id", 0))
        (seasonal_npcs if row["guid"] in seasonal_spawns else ordinary_npcs).add(entry)
    return removed, seasonal_npcs - ordinary_npcs


def prune(local_project, tables):
    root = local_project / "data"
    banned, temporary_npcs = seasonal_records(tables)

    def load(path):
        return json.loads(path.read_text(encoding="utf-8"))

    def save(path, data):
        temporary = path.with_suffix(".trimmed")
        temporary.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
        temporary.replace(path)

    catalog = root / "quests.json"
    quests = load(catalog)
    kept = {qid: quest for qid, quest in quests.items() if int(qid) not in banned}
    for quest in kept.values():
        for key in ("requirements", "breadcrumbs", "alternatives"):
            if key in quest:
                quest[key] = [qid for qid in quest[key] if abs(qid) not in banned]
        for key in ("next", "prev", "breadcrumb_for"):
            if abs(quest.get(key, 0)) in banned:
                quest[key] = 0
    save(catalog, kept)

    zones = load(root / "zones.json")
    excluded_npcs = 0
    for path in (root / "zones").glob("*.json"):
        zone = load(path)
        zone["quests"] = [qid for qid in zone["quests"] if qid not in banned]
        contacts = []
        for npc in zone["npcs"]:
            old_links = npc["start"] + npc["end"]
            for phase in ("start", "end"):
                npc[phase] = [qid for qid in npc[phase] if qid not in banned]
            event_contact = npc["id"] in temporary_npcs or (old_links and not (npc["start"] or npc["end"]))
            if event_contact and not npc["shop"] and not any(role in npc["role"] for role in ("Trainer", "Repair", "Flight master", "Innkeeper")):
                excluded_npcs += 1
            else:
                contacts.append(npc)
        zone["npcs"] = contacts
        if path.stem in zones:
            zones[path.stem].update(quests=len(zone["quests"]), npcs=len(contacts))
        save(path, zone)
    save(root / "zones.json", zones)
    for filename in ("items.json", "quest_voice_review.json"):
        path = root / filename
        data = load(path)
        if filename == "items.json":
            for item in data.values():
                if item.get("starts_quest") in banned:
                    item.pop("starts_quest")
        else:
            data = {qid: row for qid, row in data.items() if int(qid) not in banned}
        save(path, data)

    archive = local_project / "assets" / "quest_voice.zip"
    temporary = archive.with_suffix(".trimmed")
    omitted = 0
    with ZipFile(archive) as original:
        exclude = {entry.filename for entry in original.infolist()
                   if (match := CLIP.fullmatch(entry.filename)) and int(match[2]) in banned}
        if exclude:
            with ZipFile(temporary, "w") as filtered:
                for entry in original.infolist():
                    if entry.filename in exclude:
                        omitted += 1
                        continue
                    with original.open(entry) as infile, filtered.open(entry, "w") as outfile:
                        shutil.copyfileobj(infile, outfile, 1024 * 1024)
    if omitted:
        temporary.replace(archive)
    print(f"Removed {len(quests) - len(kept)} quest records, {omitted} audio clips, and {excluded_npcs} event-only contacts.")


if __name__ == "__main__":
    import build_catalog as catalog

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dump", type=Path, required=True)
    args = parser.parse_args()
    catalog.TABLES = EVENT_TABLES | {"quest_template", "conditions", "creature"}
    prune(catalog.PROJECT, catalog.dump_tables(args.dump))
