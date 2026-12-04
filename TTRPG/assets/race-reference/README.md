# Race reference artwork

The source filenames preserve the page numbers from the supplied character reference set.

| Race | Pages |
| --- | --- |
| Human | 1 Stormwind, 2 Kul Tiras, 3 Gilneas |
| Dwarf | 4 Ironforge, 5 Dark Iron |
| Gnome | 6 |
| Night Elf | 7 |
| High Elf | 8 |
| Orc | 9 |
| Troll | 10 Darkspear, 11 Zandalari |
| Undead | 12 Forgotten, 13 Forsaken |
| Tauren | 14 |
| Goblin | 16 |

Page 15 is reserved for Blood Elves, whose creation is temporarily paused.

From the project directory, run `python tools/extract_race_references.py` before importing in Godot to rebuild the individual portrait textures from the supplied sheets. The extraction uses the visible art on each sheet, including where one figure partly covers another.
