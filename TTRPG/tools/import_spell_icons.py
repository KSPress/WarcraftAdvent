"""Import the approved spell mappings from a local 3.3.5 enUS client."""

import argparse
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

from PIL import Image
from build_catalog import PROJECT, dbc, dbc_string


def import_icons(client_data, mpqtool, check):
    mapping = json.loads((PROJECT / "data/spell_icons.json").read_text(encoding="utf8"))
    locale = client_data / "enUS"
    with TemporaryDirectory() as directory:
        root = Path(directory)
        listing = root / "names.txt"

        def extract(archive, names):
            listing.write_text("\n".join(names) + "\n", encoding="ascii")
            subprocess.run([mpqtool, "extractnames", locale / archive, listing, root],
                           check=True, stdout=subprocess.DEVNULL)

        extract("patch-enUS-3.MPQ", [r"DBFilesClient\Spell.dbc", r"DBFilesClient\SpellIcon.dbc"])
        rows, strings = dbc(root / "DBFilesClient/SpellIcon.dbc")
        icons = {row[0]: Path(dbc_string(strings, row[1]).replace("\\", "/")).name.lower()
                 for row in rows}
        rows, strings = dbc(root / "DBFilesClient/Spell.dbc")
        wanted = {entry[0] for entry in mapping.values()}
        spells = {row[0]: (dbc_string(strings, row[136]), icons[row[133]])
                  for row in rows if row[0] in wanted}
        for name, (identifier, original, icon) in mapping.items():
            if spells.get(identifier) != (original, icon):
                raise ValueError(f"Client mismatch for {name} ({identifier})")

        names = sorted({f"Interface\\Icons\\{icon}.blp" for _, _, icon in mapping.values()})
        for archive in ["locale-enUS.MPQ", "expansion-locale-enUS.MPQ", "lichking-locale-enUS.MPQ",
                        "patch-enUS.MPQ", "patch-enUS-2.MPQ", "patch-enUS-3.MPQ"]:
            extract(archive, names)
        for name in names:
            source = root / name.replace("\\", "/")
            output = PROJECT / "assets/icons" / (source.stem + ".webp")
            image = Image.open(source).convert("RGBA")
            if not check:
                output.parent.mkdir(parents=True, exist_ok=True)
                image.save(output, lossless=True, exact=True)
            saved = Image.open(output).convert("RGBA")
            if saved.size != image.size or saved.tobytes() != image.tobytes():
                raise ValueError(f"Icon mismatch for {output.name}")
        print(f"Verified {len(mapping)} mappings and {len(names)} client images.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("client_data", type=Path)
    parser.add_argument("mpqtool", type=Path)
    parser.add_argument("--check", action="store_true", help="Compare without updating game assets")
    args = parser.parse_args()
    import_icons(args.client_data, args.mpqtool, args.check)
