"""Create an unsigned APK whose large, seekable VoiceOver asset is ZIP-stored."""

import argparse
import copy
from pathlib import Path
import shutil
from zipfile import ZIP_STORED, ZipFile


VOICE = "assets/assets/quest_voice.zip"


def repack(original: Path, output: Path):
    if original.resolve() == output.resolve():
        raise ValueError("Choose a different APK output path")
    with ZipFile(original) as source, ZipFile(output, "w", compresslevel=1) as result:
        source.getinfo(VOICE)
        for entry in source.infolist():
            if entry.filename.startswith("META-INF/") and entry.filename.upper().endswith((".MF", ".SF", ".RSA", ".DSA", ".EC")):
                continue
            target = copy.copy(entry)
            if target.filename == VOICE:
                target.compress_type = ZIP_STORED
            with source.open(entry) as reader, result.open(target, "w") as writer:
                shutil.copyfileobj(reader, writer, 1024 * 1024)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("original", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    repack(args.original, args.output)
