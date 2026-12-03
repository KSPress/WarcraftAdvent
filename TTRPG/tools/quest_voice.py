"""Import matching quest phases and the addon’s speaker/player variants."""

from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from contextlib import ExitStack
import os
from pathlib import Path
import re
import subprocess
import zipfile

CLIP = re.compile(r"(?:([a-z]+)-)?(\d+)-(accept|progress|complete)\.mp3")
LUA_LOOKUP = re.compile(r'^(\t+)\["((?:[^"\\]|\\.)*)"\]\s*=\s*(.*)')


def voice_title_conflicts(packs, quests):
    """Flag clips whose addon lookup title disagrees with the snapshot."""
    conflicts = defaultdict(dict)
    seen = set()

    def normal(title):
        return "".join(char for char in title.casefold() if char.isalnum())

    for path in packs:
        with zipfile.ZipFile(path) as archive:
            titles = defaultdict(set)
            lookup = next((name for name in archive.namelist() if name.endswith("/quest_id_lookups.lua")), None)
            if lookup:
                phase = title = ""
                for line in archive.read(lookup).decode("utf-8-sig").splitlines():
                    match = LUA_LOOKUP.match(line)
                    if not match:
                        continue
                    indent, key, value = match.groups()
                    if len(indent) == 1:
                        phase = key
                    elif len(indent) == 2:
                        title = key
                    quest_id = value.rstrip().removesuffix(",")
                    if len(indent) >= 2 and quest_id.isdigit():
                        titles[int(quest_id), phase].add(normal(title))
            for entry in archive.infolist():
                if "/sounds/quests/" not in entry.filename or not entry.file_size:
                    continue
                filename = Path(entry.filename).name.lower()
                match = CLIP.fullmatch(filename)
                if not match or filename in seen:
                    continue
                seen.add(filename)
                _, quest_id, phase = match.groups()
                quest_id = int(quest_id)
                expected = normal(quests.get(quest_id, {}).get("title", ""))
                options = titles[quest_id, phase]
                if expected and options and expected not in options:
                    conflicts[quest_id][filename.removesuffix(".mp3")] = path.name
    return dict(conflicts)


def build_voice_archive(packs, quests, destination, ffmpeg):
    """Keep the addon originals in their source archives and bundle a mono speech copy."""
    selected = defaultdict(dict)
    pending = []
    with ExitStack() as stack:
        for path in packs:
            archive = stack.enter_context(zipfile.ZipFile(path))
            for entry in archive.infolist():
                match = CLIP.fullmatch(Path(entry.filename).name.lower())
                if "/sounds/quests/" not in entry.filename or not match or not entry.file_size:
                    continue
                prefix, quest_id, phase = match.groups()
                qid = int(quest_id)
                if qid not in quests:
                    continue
                variants = selected[qid].setdefault(phase, {})
                if (prefix or "default") in variants:
                    continue
                filename = match[0]
                variants[prefix or "default"] = filename.removesuffix(".mp3")
                pending.append((filename, archive, entry))

        def encode(job):
            filename, archive, entry = job
            source = archive.read(entry)
            if not ffmpeg:
                return filename, source
            proc = subprocess.run([ffmpeg, "-v", "error", "-nostdin", "-threads", "1", "-i", "pipe:0",
                                   "-map_metadata", "-1", "-ac", "1", "-ar", "22050", "-c:a", "libmp3lame", "-b:a", "24k",
                                   "-f", "mp3", "pipe:1"], input=source, capture_output=True, check=True,
                                  creationflags=subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0)
            if not proc.stdout:
                raise ValueError(f"Empty encode for {filename}")
            return filename, proc.stdout

        temp = destination.with_suffix(".partial")
        with zipfile.ZipFile(temp, "w", compression=zipfile.ZIP_STORED) as output, ThreadPoolExecutor(max_workers=min(12, os.cpu_count() or 1)) as pool:
            for offset in range(0, len(pending), 48):
                for index, (filename, clip) in enumerate(pool.map(encode, pending[offset:offset + 48]), offset + 1):
                    output.writestr(filename, clip)
                    if index % 1000 == 0:
                        print(f"Packed {index:,}/{len(pending):,} quest recordings", flush=True)
        temp.replace(destination)
    for qid, quest in quests.items():
        quest["voices"] = selected[qid]
        quest["voice"] = list(selected[qid])
    return len(pending)
