"""Import the supplied illustrated Azeroth overlays without changing the original maps."""

from pathlib import Path
import argparse

from PIL import Image, ImageOps

MAPS = {
    "Azeroth map with Pandaria removed.png": "azeroth",
    "Borean Tundra.jpg": "borean-tundra",
    "Broken Isles.jpg": "broken-isles",
    "Dalaran.jpg": "dalaran",
    "Dragonblight.webp": "dragonblight",
    "Gilnaes.jpg": "gilneas",
    "Grizzly Hills.jpg": "grizzly-hills",
    "Howling Fjord.jpg": "howling-fjord",
    "Kul Tiras.jpg": "kul-tiras",
    "Northrend.jpg": "northrend",
    "Stormpeaks.jpg": "storm-peaks",
    "Underbelly.jpg": "underbelly",
    "Wintergrasp.webp": "wintergrasp",
    "WorldMap-IcecrownGlacier.webp": "icecrown",
    "WorldMap-SholazarBasin.webp": "sholazar-basin",
    "WorldMap-Zandalar.webp": "zandalar",
    "WorldMap-Zuldazar.webp": "zuldazar",
    "WorldMap-ZulDrak.jpg": "zul-drak",
}


def import_maps(source):
    target = Path(__file__).resolve().parents[1] / "assets" / "expanded-maps"
    target.mkdir(exist_ok=True)
    for filename, key in MAPS.items():
        with Image.open(source / filename) as original:
            map_art = ImageOps.exif_transpose(original)
            map_art.thumbnail((1920, 1440), Image.Resampling.LANCZOS)
            map_art.save(target / f"{key}.webp", "WEBP", quality=90, method=6)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    import_maps(parser.parse_args().source)
