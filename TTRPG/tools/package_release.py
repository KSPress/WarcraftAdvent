"""Create release assets from the already verified platform exports."""

import argparse
import hashlib
from pathlib import Path
import re
import shutil
from zipfile import ZIP_STORED, ZipFile


PROJECT = Path(__file__).resolve().parents[1]


def package(version):
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        raise ValueError("Release version must be a major.minor.patch number")
    settings = (PROJECT / "project.godot").read_text(encoding="utf-8")
    if f'config/version="{version}"' not in settings:
        raise ValueError("Release version does not match project.godot")
    builds = PROJECT / "builds"
    release = builds / "release" / f"v{version}"
    release.mkdir(parents=True, exist_ok=True)
    prefix = f"Warcraft-Adventures-{version}"
    output = [release / f"{prefix}-Windows.exe", release / f"{prefix}-Android.apk", release / f"{prefix}-Web.zip"]
    shutil.copyfile(builds / "windows" / "Warcraft Adventures.exe", output[0])
    shutil.copyfile(builds / "android" / "Warcraft Adventures.apk", output[1])
    web = builds / "web"
    if not all((web / filename).is_file() for filename in ("index.html", "index.pck", "index.wasm", "index.service.worker.js")):
        raise FileNotFoundError("The Web export and offline worker must be built first")
    server = (PROJECT / "tools" / "serve_web.mjs").read_text(encoding="utf-8")
    source_root = 'const web = resolve(dirname(fileURLToPath(import.meta.url)), "../builds/web");'
    if source_root not in server:
        raise ValueError("The browser server's export root has changed")
    server = server.replace(source_root, "const web = dirname(fileURLToPath(import.meta.url));")
    with ZipFile(output[2], "w", ZIP_STORED) as archive:
        for file in sorted(web.glob("index.*")):
            if file.is_file():
                archive.write(file, file.name)
        archive.writestr("serve.mjs", server)
        archive.writestr("Readme.txt", "Extract the entire ZIP. Run node serve.mjs in the extracted folder, then open "
                         "http://127.0.0.1:8786/ in a browser. Leave the tab open for the offline cache to finish.\n")
    with (release / "SHA256SUMS.txt").open("w", encoding="ascii", newline="\n") as manifest:
        for path in output:
            with path.open("rb") as stream:
                manifest.write(f"{hashlib.file_digest(stream, 'sha256').hexdigest()}  {path.name}\n")
    print(release)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version")
    package(parser.parse_args().version)
