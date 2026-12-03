"""Verify the bundled quest audio manifest and export the remaining text-only phases."""

from collections import Counter
import csv
import json
from pathlib import Path
import zipfile


def verify(project):
    assets = project / "assets"
    data = project / "data"
    quests = json.loads((data / "quests.json").read_text(encoding="utf-8"))
    zones = json.loads((data / "zones.json").read_text(encoding="utf-8"))
    disputed = json.loads((data / "quest_voice_review.json").read_text(encoding="utf-8"))
    wanted = {clip + ".mp3" for quest in quests.values()
              for variants in quest["voices"].values() for clip in variants.values()}
    with zipfile.ZipFile(assets / "quest_voice.zip") as archive:
        actual = set(archive.namelist())
        if actual != wanted or len(actual) != len(archive.infolist()):
            raise ValueError(f"Audio manifest mismatch: {len(wanted - actual)} absent, {len(actual - wanted)} extra")
        if corrupt := archive.testzip():
            raise ValueError(f"Damaged recording: {corrupt}")

    count = Counter()
    playable = {}
    report = project / "reports" / "quest-voiceover" / "0.5.0 Missing VoiceOver.csv"
    report.parent.mkdir(parents=True, exist_ok=True)
    with report.open("w", encoding="utf-8-sig", newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow(("Quest ID", "Quest", "Phase", "Areas", "Contacts", "Disabled in snapshot", "Reason"))
        for quest in quests.values():
            areas = [zones[str(i)]["name"] for i in quest["zones"]]
            withheld = disputed.get(str(quest["id"]), {})
            usable = {phase for phase, choices in quest["voices"].items()
                      if any(clip not in withheld for clip in choices.values())}
            playable[quest["id"]] = usable
            count["voiced quests"] += bool(usable)
            count["mapped quests"] += bool(areas and not quest["disabled"])
            if not quest["disabled"] and any(zones[str(area)]["continent"] == 571 for area in quest["zones"]):
                count["Northrend quests"] += 1
                count["Northrend voiced quests"] += bool(usable)
            for phase, text in (("accept", quest["dialogue"] or quest["brief"]),
                                ("progress", quest["progress"]), ("complete", quest["finish"])):
                if not text.strip() or phase in usable:
                    continue
                if not quest["disabled"]:
                    count[f"missing {phase}"] += 1
                speakers = quest["from"] if phase == "accept" else quest["to"]
                title = quest["title"]
                if title.lstrip().startswith(("=", "+", "-", "@")):
                    title = "'" + title
                reason = "Addon title differs from the snapshot" if phase in quest["voices"] else "No recording in the supplied modules"
                writer.writerow((quest["id"], title, phase, " | ".join(areas), " | ".join(speakers), int(quest["disabled"]), reason))

    with report.with_name("0.5.0 Map Quest Coverage.csv").open("w", encoding="utf-8-sig", newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow(("Zone ID", "Zone", "Continent ID", "Enabled map records", "NPC and object offers",
                         "Turn-ins", "Offers with acceptance audio", "Turn-ins with completion audio"))
        for zone_id, zone in sorted(zones.items(), key=lambda row: row[1]["name"].casefold()):
            area = json.loads((data / "zones" / f"{zone_id}.json").read_text(encoding="utf-8"))
            records = {qid for qid in area["quests"] if not quests[str(qid)]["disabled"]}
            starts = {qid for contact in area["npcs"] for qid in contact["start"]} & records
            ends = {qid for contact in area["npcs"] for qid in contact["end"]} & records
            writer.writerow((zone_id, zone["name"], zone["continent"], len(records), len(starts), len(ends),
                             sum("accept" in playable[qid] for qid in starts), sum("complete" in playable[qid] for qid in ends)))

    print(f"{len(quests):,} templates, {len(zones):,} mapped areas, {len(actual):,} verified clip files")
    print(f"{sum(map(len, disputed.values())):,} clip files withheld for conflicting titles")
    for item, total in count.items():
        print(f"{item}: {total:,}")


if __name__ == "__main__":
    verify(Path(__file__).resolve().parents[1])
