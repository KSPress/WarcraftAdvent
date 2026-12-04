"""Build the class spellbook from the local 3.3.5 spell and icon tables."""
import argparse
from pathlib import Path

from build_catalog import PROJECT, convert, dbc, dbc_string, write_json

# Client spell ID, FourRunner die, tabletop effect. Entries unlock at primary stat 0, 2, 4, and 6.
SPELLS = {
    "Warrior": [
        (78, 6, "A committed melee strike. Roll the weapon damage die if you have one equipped."),
        (100, 0, "Close up to {{Sx5}} feet and make a melee attack as one action."),
        (772, 4, "A melee strike that inflicts bleeding. The GM tracks the target and duration."),
        (871, 0, "Raise a shield and use your maximum armor and shield reduction on one incoming hit."),
    ],
    "Paladin": [
        (635, 6, "Heals one touched ally. Roll the healing die."),
        (21084, 0, "Seal your weapon with the Light for the scene. Its damage may count as holy."),
        (20271, 6, "Pass judgment on a target within {{Sx5}} feet."),
        (853, 0, "Stun a nearby target for one action if they fail the GM’s resistance check."),
    ],
    "Death Knight": [
        (45477, 6, "Blast a nearby foe with frost."),
        (45462, 4, "Make a diseased melee strike. The GM tracks ongoing symptoms."),
        (49576, 0, "Pull a target up to {{Sx5}} feet closer if they fail the resistance check."),
        (47541, 8, "Strike a target with dark power. An undead ally can receive the result as healing instead."),
    ],
    "Hunter": [
        (2973, 6, "Strike an adjacent target with your melee weapon."),
        (1978, 4, "Poison a target with a ranged shot. The GM tracks the poison."),
        (3044, 6, "Loose a shot imbued with arcane energy at a ranged target."),
        (1499, 0, "Place a frost trap. An enemy that triggers it must resist being frozen in place."),
    ],
    "Rogue": [
        (1752, 6, "Strike an adjacent opponent with a readied weapon."),
        (1784, 0, "Make an Agility check to move undetected where concealment permits."),
        (2098, 8, "Exploit an opening in melee. Describe what exposed your target."),
        (1766, 0, "Interrupt a nearby caster with a quick kick when the GM calls for a reaction."),
    ],
    "Priest": [
        (585, 6, "Hurl a bolt of holy light at a visible foe."),
        (2050, 4, "Heals a nearby ally. Roll the healing die."),
        (17, 0, "Give an ally a ward worth {{S}} damage against their next hit."),
        (589, 8, "Assail a target's mind with shadow. The GM handles ongoing pain."),
    ],
    "Primalist": [
        (403, 6, "Call a bolt of lightning against a visible target."),
        (331, 6, "Heals a nearby ally. Roll the healing die."),
        (8042, 6, "Strike with earth magic and attempt to interrupt a cast."),
        (3599, 0, "Place a fire totem for the scene. Agree with the GM on its target and position."),
    ],
    "Mage": [
        (133, 6, "Hurl fire at a target within {{Sx5}} feet."),
        (116, 6, "Strike with frost. The GM adjudicates any slowing effect."),
        (5143, 8, "Direct seeking arcane missiles at a visible target."),
        (118, 0, "Briefly transform a suitable target that fails its resistance check. Damage ends the effect."),
    ],
    "Druid": [
        (5176, 6, "Send a burst of nature magic at a visible foe."),
        (5185, 6, "Heals a touched ally. Roll the healing die."),
        (8921, 6, "Call down moonlight. The GM tracks any ongoing effect."),
        (339, 0, "Root a target that fails its resistance check. Terrain determines where roots can take hold."),
    ],
    "Psion": [
        (30451, 6, "Strike a target with a focused burst of arcane force."),
        (1953, 0, "Blink up to {{Sx5}} feet to a visible, unoccupied space."),
        (1463, 0, "Ward yourself for {{S}} damage against the next hit."),
        (12042, 0, "Invoke arcane power. Add {{Smod}} to one applicable magical check this scene."),
    ],
    "Bard": [
        (6673, 0, "Rally an ally. They add {{Smod}} to their next applicable check."),
        (2637, 0, "Perform a lullaby. One susceptible creature must resist falling asleep."),
        (139, 6, "Heals a nearby ally through restorative music."),
        (10060, 0, "Lead a battle hymn. An ally gains advantage on their next applicable check."),
    ],
}
BARD_NAMES = ["Rallying Chant", "Lullaby", "Song of Renewal", "Battle Hymn"]
SCHOOLS = {1: "Physical", 2: "Holy", 4: "Fire", 8: "Nature", 16: "Frost", 32: "Shadow", 64: "Arcane"}


def build(directory: Path) -> dict:
    spells, strings = dbc(directory / "Spell.dbc")
    icons, icon_strings = dbc(directory / "SpellIcon.dbc")
    icons = {row[0]: dbc_string(icon_strings, row[1]).replace("\\", "/").split("/")[-1].lower() for row in icons}
    selected = {entry[0] for entries in SPELLS.values() for entry in entries}
    spells = {row[0]: row for row in spells if row[0] in selected}
    catalog = {}
    for character_class, entries in SPELLS.items():
        catalog[character_class] = []
        for index, (identifier, die, effect) in enumerate(entries):
            row = spells[identifier]
            name = BARD_NAMES[index] if character_class == "Bard" else dbc_string(strings, row[136])
            icon = icons.get(row[133], "")
            catalog[character_class].append({
                "id": identifier, "name": name, "icon": icon,
                "school": SCHOOLS.get(row[225], "Magic"), "statReq": index * 2,
                "damageType": SCHOOLS.get(row[225], "Arcane"),
                "description": effect, "die": die,
            })
    return catalog


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("dbc", type=Path)
    parser.add_argument("--icons", type=Path, help="Local directory of WoW icon source textures")
    args = parser.parse_args()
    records = build(args.dbc)
    write_json("class_spellbook", records)
    if args.icons:
        source_icons = {path.stem.lower(): path for path in args.icons.iterdir() if path.is_file()}
        used = {record["icon"] for spells in records.values() for record in spells}
        for name in used & source_icons.keys():
            if not (PROJECT / f"assets/icons/{name}.webp").exists():
                convert(source_icons[name], f"icons/{name}.webp", (64, 64), 86)
    print(f"{sum(map(len, records.values()))} abilities across {len(records)} classes")
    for class_name, spells in records.items():
        print(class_name, ", ".join(s["name"] for s in spells))
