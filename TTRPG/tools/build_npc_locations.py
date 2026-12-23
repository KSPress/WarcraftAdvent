"""Index interactive 3.3.5 spawns against the same terrain and map axes as build_catalog."""
import argparse
import json
from collections import defaultdict
from pathlib import Path

import build_catalog as catalog
from quest_terrain import terrain_locator

PARENTS = {"9":"12", "132":"1", "154":"85", "363":"14"}
SERVICES = {16:"Trainer", 128:"Vendor", 4096:"Repair", 8192:"Flight master",
            65536:"Innkeeper", 131072:"Banker", 262144:"Petitioner", 524288:"Tabard vendor",
            1048576:"Battlemaster", 2097152:"Auctioneer", 4194304:"Stable master"}


def collect(dump, dbc):
    catalog.TABLES = {"creature", "gameobject", "creature_template"}
    data = catalog.dump_tables(dump)
    locate = terrain_locator(dbc, dbc.parent / "maps", catalog.dbc)
    rows = defaultdict(list)
    for table, sign in [("creature", 1), ("gameobject", -1)]:
        for spawn in data[table]:
            entry = spawn["id"] * sign
            zone = str(locate(spawn))
            x, y, h = (spawn["position_" + axis] for axis in "xyz")
            record = (entry, x, y, spawn.get("npcflag", 0))
            rows[zone].append(record)
            # The terrain assigns the flying city's contacts to Crystalsong.
            if zone == "2817" and h > 530 and 5513 < x < 6067 and 222 < y < 1053:
                rows["90020" if h < 620 and 5600 < x < 5975 and 353 < y < 916 else "4395"].append(record)
    templates = {str(r["entry"]): (r["name"], r["subname"], r["npcflag"])
                 for r in data["creature_template"]}
    return rows, templates


def frame(points):
    xs, ys = zip(*points)
    x, y = (max(xs)+min(xs))/2, (max(ys)+min(ys))/2
    w = max(150, max(ys)-min(ys), (max(xs)-min(xs))*1.5) * 1.32
    return y+w/2, y-w/2, x+w/3, x-w/3


def build(dbc, spawns, templates):
    root = catalog.PROJECT / "data"
    zones = json.loads((root/"zones.json").read_text(encoding="utf8"))
    zones["90020"] = {"map": "underbelly"}
    bounds = {str(r[2]): tuple(map(catalog.as_float, r[4:8]))
              for r in catalog.dbc(dbc/"WorldMapArea.dbc")[0] if r[2] and r[4]!=r[5] and r[6]!=r[7]}
    for row in catalog.dbc(dbc/"DungeonMap.dbc")[0]:
        if row[0] in (26,27):
            right,left,bottom,top = map(catalog.as_float,row[3:7])
            bounds["4395" if row[0]==27 else "90020"] = left,right,top,bottom
    city_contacts = {n["id"] for n in json.loads((root/"zones/2817.json").read_text(encoding="utf8"))["npcs"]}
    result = {}
    for zone, info in zones.items():
        src = root / "zones" / (zone+".json")
        contacts = json.loads(src.read_text(encoding="utf8"))["npcs"] if src.exists() else []
        known = {n["id"] for n in contacts}
        coords, extra = defaultdict(list), {}
        for entry,x,y,flags in spawns.get(zone,[]):
            if entry not in known:
                if zone in ("4395","90020"):
                    if entry not in city_contacts:
                        continue
                else:
                    name,title,default = templates.get(str(entry),("", "", 0))
                    flags = flags or default
                    roles = [label for bit,label in SERVICES.items() if flags & bit]
                    if not name or not (roles or flags & 1) or name.startswith(("[DND]", "[PH]")):
                        continue
                    if title and title not in roles: roles.append(title)
                    extra[str(entry)] = [name," · ".join(roles) or "Local"]
            coords[str(entry)].append((x,y))
        if not coords: continue
        points = [pt for group in coords.values() for pt in group]
        parent = PARENTS.get(zone,zone)
        area = bounds.get(parent)
        survey = not area or (not info.get("map") and zone != "4395")
        if not area or (survey and any(not (area[1]<=y<=area[0] and area[3]<=x<=area[2]) for x,y in points)):
            area = frame(points)
        left,right,top,bottom = area
        pins = {}
        for entry, group in coords.items():
            positions = []
            for x,y in group:
                u,v = (y-left)/(right-left),(x-top)/(bottom-top)
                pair = [round(u,5),round(v,5)]
                if 0<=u<=1 and 0<=v<=1 and pair not in positions: positions.append(pair)
            if positions: pins[entry] = positions
        record = {"pins":pins,"extra":extra}
        if survey: record["survey"] = True
        if zone in PARENTS:
            uvs = [uv for group in pins.values() for uv in group]
            u,v = zip(*uvs)
            record["crop"] = [max(0,min(u)-.015),max(0,min(v)-.02),min(1,max(u)+.015),min(1,max(v)+.02)]
            record["parent"] = zones[parent]["map"]
        result[zone] = record
    catalog.write_json("npc_locations",result)
    print(len(result),"zones,",sum(len(v) for r in result.values() for v in r["pins"].values()),"positions")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("dump",type=Path)
    parser.add_argument("dbc",type=Path)
    args = parser.parse_args()
    build(args.dbc,*collect(args.dump,args.dbc))
