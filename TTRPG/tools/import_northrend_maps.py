"""Assemble the 3.3.5 client's Northrend world map tiles from the local MPQs."""

import argparse
from pathlib import Path
import subprocess
import tempfile

from PIL import Image

from build_catalog import PROJECT, dbc, dbc_string


def import_maps(dbc_path, mpqtool, client_data):
    rows, strings = dbc(dbc_path)
    areas = {row[2]: dbc_string(strings, row[3]) for row in rows if row[1] == 571}
    with tempfile.TemporaryDirectory(dir=PROJECT / "builds") as scratch:
        root = Path(scratch)
        files = root / "maps.txt"
        files.write_text("".join(f"Interface\\WorldMap\\{name}\\{name}{index}.blp\n"
                                 for name in areas.values() for index in range(1, 13)), encoding="ascii")
        subprocess.run([mpqtool, "findmany", client_data, files, root], check=True, stdout=subprocess.DEVNULL)
        tiles = {path.stem.rsplit("_", 1)[-1].casefold(): path for path in root.rglob("*.blp")}
        for area, name in areas.items():
            keys = [f"{name.casefold()}{i}" for i in range(1, 13)]
            if not all(key in tiles for key in keys):
                print(f"Missing map tiles: {name}")
                continue
            atlas = Image.new("RGB", (1024, 768))
            for index, key in enumerate(keys):
                with Image.open(tiles[key]) as tile:
                    atlas.paste(tile.convert("RGB"), ((index % 4) * 256, (index // 4) * 256))
            filename = f"northrend_{area}.webp" if area else "northrend.webp"
            atlas.crop((0, 0, 1002, 668)).save(PROJECT / "assets" / "maps" / filename, quality=90)
            print(filename)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dbc", type=Path, required=True)
    parser.add_argument("--mpqtool", type=Path, required=True)
    parser.add_argument("--client-data", type=Path, required=True)
    args = parser.parse_args()
    import_maps(args.dbc, args.mpqtool, args.client_data)
