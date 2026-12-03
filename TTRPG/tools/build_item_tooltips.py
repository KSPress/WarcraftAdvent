"""Refresh WoW tooltip statistics without rebuilding the art or quest catalog."""
import argparse
import json
from pathlib import Path

from build_catalog import PROJECT, TOKEN, dbc, dbc_string, write_json

STAT_NAMES = {3: "Agility", 4: "Strength", 5: "Intellect", 6: "Spirit", 7: "Stamina",
              12: "Defense", 13: "Dodge", 14: "Parry", 15: "Block", 31: "Hit",
              32: "Critical strike", 35: "Resilience", 36: "Haste", 38: "Attack power",
              39: "Ranged attack power", 43: "Mana per 5 sec", 44: "Armor penetration",
              45: "Spell power", 46: "Health per 5 sec", 47: "Spell penetration", 48: "Block value"}
CLASS_IDS = {0: "Warrior", 1: "Paladin", 2: "Hunter", 3: "Rogue", 4: "Priest",
             5: "Death Knight", 6: "Primalist", 7: "Mage", 8: "Warlock", 10: "Druid"}


def item_rows(path):
    fields = []
    collecting = False
    with path.open("rb") as dump:
        for line in dump:
            if line.startswith(b"CREATE TABLE "):
                collecting = line.split(b"`")[1] == b"item_template"
            elif collecting and line.startswith(b"  `"):
                fields.append(line.split(b"`")[1].decode())
            elif line.startswith(b")"):
                collecting = False
            elif line.startswith(b"INSERT INTO `item_template`"):
                entries = line.split(b" VALUES ", 1)[1].rstrip(b";\r\n")
                for match in TOKEN.finditer(entries):
                    token = match[0]
                    if token == b"(":
                        row = []
                    elif token == b")":
                        yield dict(zip(fields, row))
                    elif token != b",":
                        row.append(token)


def build(dump, directory):
    catalog = json.loads((PROJECT / "data/items.json").read_text(encoding="utf-8"))
    skill_rows, skill_strings = dbc(directory / "SkillLine.dbc")
    skills = {row[0]: dbc_string(skill_strings, row[3]) for row in skill_rows}
    result = {}
    for row in item_rows(dump):
        identifier = row["entry"].decode()
        if identifier not in catalog:
            continue
        values = {}
        requirements = []
        level = int(row["RequiredLevel"])
        if level > 1:
            requirements.append(f"WoW level {level}")
        skill = int(row["RequiredSkill"])
        if skill:
            requirements.append(f'{skills.get(skill, "Skill " + str(skill))} {int(row["RequiredSkillRank"])}')
        mask = int(row["AllowableClass"])
        classes = [label for bit, label in CLASS_IDS.items() if mask & (1 << bit)]
        if mask > 0 and classes and len(classes) < len(CLASS_IDS):
            requirements.append(", ".join(classes))
        if requirements:
            values["requirements"] = requirements
        stats = []
        for index in range(1, 11):
            amount = int(row[f"stat_value{index}"])
            stat = STAT_NAMES.get(int(row[f"stat_type{index}"]))
            if amount and stat:
                stats.append([stat, amount])
        armor = int(row["armor"])
        if armor:
            stats.append(["Armor", armor])
        if stats:
            values["stats"] = stats
        if values:
            result[identifier] = values
    write_json("item_tooltips", result)
    print(f"WoW tooltip metadata for {len(result)} items")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("dump", type=Path)
    parser.add_argument("dbc", type=Path)
    args = parser.parse_args()
    build(args.dump, args.dbc)
