# Warcraft Adventures

Warcraft Adventures is a private, offline FourRunner tabletop companion set in Azeroth. The Godot project and exports all use the same local campaign, atlas, inventory, and quest journal code.

## Start playing

- **Windows** — Launch `builds/windows/Warcraft Adventures.exe`.
- **Android** — Install `builds/android/Warcraft Adventures.apk` on an Android device.
- **Browser** — Run `node tools/serve_web.mjs` from this folder and open `http://127.0.0.1:8786/`. Keep the first tab open while the browser caches the assets for offline play. Each browser origin keeps a separate chronicle. A privately hosted HTTPS copy also supports PWA caching on phones.
- **Godot** — Open `project.godot` in Godot 4.7.2 and run the project. `export_presets.cfg` contains Windows, Android, Web, and iOS presets. The native iOS export requires Xcode, iOS templates, and signing credentials.

Select **Create a hero**, choose a faction, race, and class, and spend three free points on top of the racial bonus. Departure offers starting backgrounds, a signature skill, and a starting area. Humans can take a second background. **Read 3.3.5 backstory** opens the original client entry where available. Existing heroes retain their allocated points.

From **Quest Maps**, open the local map and select a quest giver marked **!**. In Northshire, Deputy Willem offers **A Threat Within**. Turn it in to Marshal McBride to unlock **Kobold Camp Cleanup**. Mark objectives as the table resolves them, then mark the quest ready and speak to the contact marked **?**. Choose a reward when required and select **Complete quest**. The completion dialogue plays after rewards are recorded if audio is enabled and a matching recording is bundled. In the **Pack**, select an item to see its rarity and tabletop effects. Equipment, stacking, bag capacity, vendor stock, coins, and mount or pet collections are stored per hero.

The globe opens the **World map** and its unexplored-region directory. The exclamation mark opens **Quest Maps**, grouped by zone with active and ready quests. The maps support wheel or pinch zoom, mouse or finger dragging, and **Fit**. A quest zone also has **Contacts** and **Records** for the Game Master. The banner dock changes with the selected character’s faction. Select the Warcraft Adventures emblem to return to the tavern.

The shield opens **Character** and the Dragon opens the **Spellbook**. Each class has four tabletop abilities that unlock at primary stat 0, 2, 4, and 6. **Pack** always starts with a 16-slot backpack. Equip bags in the other four positions to add their own grids. Drag to move or swap stacks, or hold an item before dragging on touch. Drop a bag onto an empty bag position to equip it. Hover or hold to read item details. Use **Move stack** and select a destination for keyboard or tap-based rearranging.

**Game Master view** shows the area's full contact and quest records, supports revealing contacts, and manages loot and milestones. **Player view** reveals contacts the party has met and maps for zones the party has visited. The same device can switch views and active heroes. Chronicle data lives in Godot's `user://` storage.

## Content and rules

The catalog uses the local AzerothCore snapshot, client terrain and DBC data, and the supplied illustrated maps. Northrend uses maps assembled from the local 3.3.5 client. Areas without their own map use the regional overview. The party journal enforces the imported prerequisite chains, alternative branches, breadcrumbs, and supported quest-state conditions. The active character determines the race and class requirements. Live server scripts, seasonal scheduling, reputation checks, and repeatable quest resets remain outside the tabletop simulation.

The offline voice library includes matching quest recordings from the supplied Vanilla pack and the VanillaExtra, Burning Crusade, and Wrath modules. NPC speaker variants use the client’s display race and sex where available, and player-address variants use the character’s dialogue address. The app shows the original quest text when a matching recording is unavailable. The catalogue records acceptance, progress, and turn-in as separate phases.

Open **Character → Sheet** for checks, Death’s Door, racial rest, signature skills, attack dice, armor and dodge, and roll history. **Roster** manages heroes, companions, and named opponents. **Archive** exchanges Warcraft Adventures campaigns and imports earlier FourRunner tracker exports into the current campaign. Earlier vehicle records and vessel skills stay in the archive. Learn Warcraft mounts from items in your backpack and browse learned mounts under **Pack → Collections**. The **Pack → Library** includes 234 playable FourRunner entries. You can edit custom gear, group entries by tier, resolve stat-scaling formulas, and learn tiered skills from local trainers.

The reskin uses the 11 Warcraft classes and maps the original statistics to Strength, Agility, Spirit, and Intellect. Racial healing dice, movement, health bonuses, equipment conversions, and setting-specific terms are Azeroth adaptations. Situational spell and skill effects that were rules text in the tracker remain GM-adjudicated. Separate Warcraft talent trees, stance designs, live LAN synchronization, and an independent Cataclysm quest source are still open.

## Rebuild the private catalog

Run `tools/build_catalog.py` with Python and Pillow. Its input arguments point to the user's existing dump, asset kit, client data, and optional local MPQ extractor. An example from the Godot project directory follows.

```powershell
python tools/build_catalog.py `
  --dump ../Server/Backups/acore_world-2026-10-27-before-coa-import.sql `
  --dbc ../Server/Runtime/data/dbc `
  --maps ../Server/Runtime/data/maps `
  --kit 'E:/WoW TTRPG' `
  --mpqtool ../Mods/forgotten-race/tools/mpqtool/build2/Release/mpqtool.exe `
  --client-data ../Client/Data `
  --interface-art ../.codex-attachments/be96eeb1-20b9-48fa-a258-8c5622dc27ea
```

For a quest-only rebuild, add `--quests-only`, one `--voice-pack` per additional module ZIP, and `--ffmpeg` pointing to the encoder executable for the compact offline voice library. `tools/import_northrend_maps.py` extracts the Northrend maps from the local client. `tools/quest_coverage.py` verifies every bundled recording against the manifest and exports the remaining dialogue phases that have text and no recording.

After re-exporting Web to `builds/web/index.html`, run `node tools/finalize_web.mjs` to rebuild the versioned offline cache.

To regenerate the FourRunner tabletop library, run `python tools/import_fourrunner.py 'E:/WoW TTRPG/Design Notes/drawborne-tracker.jsx'` from this project directory. The converter preserves the tiers, dice, stat gates, formulas, and damage flags while translating the stock entries into the Azeroth setting.

`tools/build_spellbook.py` reads `Spell.dbc` and `SpellIcon.dbc` from the local client extract. Its optional `--icons` argument accepts the supplied `cold-cata/ICONS` directory. `tools/build_item_tooltips.py` takes the world SQL dump and DBC directory to refresh the inventory’s original WoW stats and requirements. The faction banner sheets live at `assets/ui/alliance-dock.png` and `assets/ui/horde-dock.png`.

The local asset pack and generated game-data files are excluded by `.gitignore`. Warcraft assets, quest text, and addon recordings are bundled in the private builds.

