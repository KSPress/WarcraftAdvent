"""Generate equipment level hints after rebuilding the local Warcraft catalog."""
import json
from pathlib import Path

DATA = Path(__file__).resolve().parents[1] / "data"


def read(name):
    return json.loads((DATA / (name + ".json")).read_text(encoding="utf8"))


items = read("items")
tips = read("item_tooltips")
starter = set(map(str, read("level_one_items")["ids"]))
regions = {1, 9, 12, 14, 85, 132, 141, 154, 215, 220, 363, 3430, 3431, 3524, 3526}
for zone in regions:
    for npc in read(f"zones/{zone}")["npcs"]:
        for key in map(str, npc["shop"]):
            # Regional lists also include city and travelling high-level vendors.
            if items.get(key, {}).get("item_level", 999) <= 20:
                starter.add(key)
levels = {}
for quest in read("quests").values():
    level = quest["level"]
    if level <= 0 or quest.get("disabled"):
        continue
    for key, count in quest["choices"] + quest["rewards"]:
        key = str(key)
        if level <= 15 and regions.intersection(quest["zones"]):
            starter.add(key)
        levels[key] = min(levels.get(key, 80), level)

hints = {}
for key, item in items.items():
    if item["class"] not in (2, 4):
        continue
    if key in starter:
        hints[key] = 1
    elif key in levels and not any(line.startswith("WoW level ") for line in tips.get(key, {}).get("requirements", [])):
        hints[key] = levels[key]
(DATA / "gear_levels.json").write_text(json.dumps(hints, separators=(",", ":")) + "\n", encoding="utf8")
print(len(hints), "gear level hints")
