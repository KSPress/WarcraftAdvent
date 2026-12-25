"""Index the default 3.3.5 display for contacts without a recorded voice model."""
import argparse
import json
import re
import subprocess
import tempfile
from pathlib import Path

import build_catalog as catalog


def build(sql, dbc):
    # The base table stores (CreatureID, Idx, CreatureDisplayID, ...).
    models = re.findall(r"\((\d+),0,(\d+),", sql.read_text("utf8"))
    data = catalog.PROJECT / "data"
    ids = set(json.loads((data / "vendor_catalog.json").read_text("utf8"))["vendors"])
    for atlas in json.loads((data / "npc_locations.json").read_text("utf8")).values():
        ids.update(atlas.get("extra", {}))
    for zone in (data / "zones").glob("*.json"):
        ids.update(str(n["id"]) for n in json.loads(zone.read_text("utf8"))["npcs"]
                   if not n.get("voice_model"))

    races, strings = catalog.dbc(dbc / "ChrRaces.dbc")
    tokens = {r[0]: re.sub("[^a-z]", "", catalog.dbc_string(strings, r[14]).lower()) for r in races}
    tokens[5] = "scourge"
    extras = {r[0]: tokens[r[1]] + ("female" if r[2] else "male")
              for r in catalog.dbc(dbc / "CreatureDisplayInfoExtra.dbc")[0]
              if tokens.get(r[1]) and r[2] in (0, 1)}
    rows, strings = catalog.dbc(dbc / "CreatureModelData.dbc")
    paths = {r[0]: catalog.dbc_string(strings, r[2]).split("\\")[-1].lower() for r in rows}
    display = {}
    for row in catalog.dbc(dbc / "CreatureDisplayInfo.dbc")[0]:
        token = extras.get(row[3])
        if not token:
            match = re.match(r"([a-z]+?)(female|male)", paths.get(row[1], ""))
            if match and match[1] in tokens.values():
                token = match[0]
        if token:
            display[row[0]] = token
    result = {entry: display[int(model)] for entry, model in models
              if entry in ids and int(model) in display}
    catalog.write_json("npc_portraits", result)


def import_icons(mpqtool, client_data):
    with tempfile.TemporaryDirectory() as scratch:
        for race, icon in (("draenei", "Achievement_Character_Draenei_Female"),
                           ("naga", "Achievement_Boss_LadyVashj")):
            source = Path(scratch) / (race + ".blp")
            subprocess.run([mpqtool, "find", client_data, rf"Interface\Icons\{icon}.blp", source],
                           check=True)
            catalog.convert(source, f"portraits/female{race}.webp", (64, 64), 96)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("sql", type=Path)
    parser.add_argument("dbc", type=Path)
    parser.add_argument("--mpqtool", type=Path)
    parser.add_argument("--client-data", type=Path)
    args = parser.parse_args()
    build(args.sql, args.dbc)
    if args.mpqtool and args.client_data:
        import_icons(args.mpqtool, args.client_data)
