"""Convert the supplied FourRunner tracker data into Azeroth terminology."""
import argparse
import json
import re
from pathlib import Path

STATS = {"might": "Strength", "agile": "Agility", "heart": "Spirit", "mind": "Intellect"}
CATEGORIES = {"force": "Spell", "tech": "Engineering", "skill": "Skill",
              "martial": "Melee", "ranged": "Ranged", "armor": "Armor", "gear": "Gear"}
DEFAULT_STAT = {"force": "heart", "tech": "mind", "ranged": "agile"}
WORDS = {
    "Mandalorian Beskar'gam": "Dark Iron Warplate", "Broken Lightsaber Hilt": "Broken Runeblade Hilt",
    "Holdout Blaster": "Concealed Hand Crossbow", "Concealable Blaster Pistol": "Compact Flintlock",
    "Ion Stun Baton": "Lightning Rod", "Ion Stun Pistol": "Shock Pistol", "Ion Dart Rifle": "Storm Dart Rifle",
    "Heavy Bowcaster": "Heavy Crossbow", "Longbore Javelin Blaster": "Longbore Harpoon Gun",
    "Laser Greatsword": "Spellforged Greatsword", "Laser Greataxe": "Spellforged Greataxe",
    "Laser Rapier": "Runed Rapier", "Laser Axe": "Runed Axe", "Force Pike": "Runed Pike",
    "Wrist Datapad": "Scrying Lens", "Bacta Syringe": "Healing Draught", "Thermal Detonator": "Goblin Bomb",
    "Jump Boots": "Rocket Boots", "Holo-Decoy Emitter": "Mirror Image Projector",
    "Kolto Cloud Dispenser": "Healing Mist Sprayer", "Kolto Wave Emitter": "Healing Totem",
    "Carbonite Field Generator": "Frost Trap Projector", "Disruptor Rifle": "Runed Long Rifle",
    "Lightsaber": "Runeblade", "Cortosis Weave": "Spellbreaker Weave",
    "Holdout blaster": "hand crossbow", "speeder": "war machine", "starship": "vessel",
    "holocron": "lore crystal", "slugthrower": "rifle", "slugpistol": "flintlock",
    "blaster": "firearm", "plastoid": "brigandine", "dura-plate": "steel",
    "Duravlex": "Mageweave", "durasteel": "Mithril", "duranium": "Thorium",
    "carbonite": "frost", "neurotoxin": "venom", "spice stim": "Haste Tonic",
    "jet pack": "Goblin Glider", "torpedo": "harpoon", "datapad": "scrying lens",
    "electronics": "constructs and mechanisms", "electronic": "mechanical",
    "hologram": "illusion", "holographic": "illusory", "droids": "constructs",
    "droid": "construct", "bacta": "healing salve", "kolto": "healing mist",
    "kyber": "rune", "laser": "arcane", "vibro-": "Runed ", "vibro": "Runed ",
    "ion": "storm", "cryo": "frost", "energy": "arcane", "force": "magic",
    "vibroblade": "Runed Blade", "vibroclaw": "Runed Claw", "lightsabers": "runeblades",
    "Mandalorian": "Dark Iron", "cortosis-threaded": "spellbreaker-threaded", "blasters": "firearms",
    "tech power": "engineered device",
    "Credits": "silver", "Might": "Strength", "Agile": "Agility", "Heart": "Spirit", "Mind": "Intellect",
    "universal": "general", "Light": "Holy", "Dark": "Shadow", "ship": "vessel",
}
WORD_PATTERN = re.compile(
    r"(?<![\w])(?:" + "|".join(map(re.escape, sorted(WORDS, key=len, reverse=True))) + r")(?![a-z])",
    re.I,
)
LOOKUP = {key.lower(): value for key, value in WORDS.items()}


def reskin(value):
    def replace(match):
        old = match.group()
        new = LOOKUP[old.lower()]
        return new[0].upper() + new[1:] if old[0].isupper() else new
    return WORD_PATTERN.sub(replace, value)


def objects(source, block):
    content = source.split(f"const {block} = [", 1)[1].split("\n];", 1)[0]
    quote_keys = re.compile(r'("(?:\\.|[^"\\])*")|([A-Za-z_]\w*)\s*:')
    rows = []
    for line in content.splitlines():
        line = line.strip()
        if not line.startswith("{ id:"):
            continue
        line = line[:line.rindex("}") + 1]
        line = quote_keys.sub(lambda m: m[1] if m[1] else json.dumps(m[2]) + ":", line)
        rows.append(json.loads(line))
    return rows


def convert(source):
    entries = {}
    for base in objects(source, "SEED_LIBRARY"):
        key = base.pop("id")
        category = base["category"]
        base["category"] = CATEGORIES[category]
        base["stat"] = STATS[base.get("stat", DEFAULT_STAT.get(category, "might"))]
        for field in ["name", "description"]:
            base[field] = reskin(base.get(field, ""))
        if "damageType" in base:
            base["damageType"] = reskin(base["damageType"]).capitalize()
        if "alignment" in base:
            base["alignment"] = {"light": "Holy", "neutral": "Arcane", "dark": "Shadow", "universal": "General"}[base["alignment"]]
        entries[key] = base
    assert len(entries) >= 230
    return entries


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tracker", type=Path)
    args = parser.parse_args()
    source = args.tracker.read_text(encoding="utf-8-sig")
    result = convert(source)
    destination = Path(__file__).resolve().parents[1] / "data" / "fourrunner_library.json"
    destination.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Reskinned {len(result)} FourRunner entries.")
