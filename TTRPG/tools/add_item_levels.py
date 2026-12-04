"""Refresh item tiers in an existing offline item catalog from a world dump."""

import argparse
import json
from pathlib import Path

import build_catalog


def add_levels(dump):
    build_catalog.TABLES = {"item_template"}
    source = build_catalog.keyed(build_catalog.dump_tables(dump), "item_template", "entry")
    path = build_catalog.PROJECT / "data" / "items.json"
    items = json.loads(path.read_text(encoding="utf-8"))
    for key, item in items.items():
        row = source.get(int(key))
        if row:
            item["item_level"] = row["ItemLevel"]
    build_catalog.write_json("items", items)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dump", required=True, type=Path)
    add_levels(parser.parse_args().dump)
