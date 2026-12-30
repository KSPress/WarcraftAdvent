# Class Origins — development candidate

Replace the Departure screen's Starting Gear dropdown with Class Origin. Each of the eleven classes has three curated origins; each gives two basic abilities and an approved weapon package, with alternatives where specified. Custom accepts an optional name, two distinct abilities from that class's six, and one of its existing gear packages. The Create character button remains disabled until the character name and origin are valid. Origins are saved per hero; backgrounds and currency remain independent. Existing heroes are not retroactively granted skills or gear.

New heroes learn and prepare the selected pair without a trainer fee. Existing ability IDs are reused where names match, including formerly advanced abilities treated as basic for origin characters. Existing talent tree positions and remaining old basic lessons remain in place until the separate class progression migration. A two-slot minimum for origin characters preserves their selected pair even if their starting class attributes total under two; this is a provisional UI/creation compatibility choice. For abilities with no existing implementation, the spellbook and action display describe a GM-adjudicated ability rather than inventing numbers or automation. Exact rules, universal class mechanics, and Hunter's provisional Beast Mastery choices remain subject to review.

Weapon-package variants use existing catalog items or mundane starter placeholders. The starter focus/tome/idol occupy the off hand and do not confer new stat bonuses. Instruments are inventory objects pending a separate performance mechanic. The shield classes include Bard and Psion for their approved packages, and Primalist can display the secondary weapon attack. Custom uses whole existing loadouts instead of arbitrary unrestricted item combinations while the custom budget is undecided.

## Verification

- Python data check passes: eleven classes, 33 predefined origins, 66 class-specific abilities, 165 custom pairs, 40 equipment package variants. All existing item identifiers checked against local catalog.
- Run `python3 tools/test_class_origins.py /path/to/full/data/items.json` for static catalog validation.
- Godot 4.7.2 headless data validation passed against the complete local catalog: 205 resolved origin selections, zero failures (`godot --headless --path . --script res://tools/test_class_origins.gd`).
- Godot headless UI smoke test passed with zero failures (`godot --headless --path . --script res://tools/class_origin_ui_smoke.gd`, with an empty isolated user data directory). It checks Warrior preset/Custom controls, duplicate prevention, name validation, package choice, landscape-to-portrait state persistence, character creation, granted gear, two learned/prepared abilities, save/reload, and four spellbook tabs.
- Pixel-level visual review, interactive checks for all classes, trainer regression checks and broad existing-character compatibility checks remain pending.
- Windows, signed Android and browser exports are pending. No version bump, release publication, live browser deployment or change to an existing save has been made.
