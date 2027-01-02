"""Check the data contract before executing Godot's UI and save smoke tests."""
import itertools
import json
from pathlib import Path
import sys

root = Path(__file__).resolve().parents[1]
catalog = json.loads((root / 'data/class_origins.json').read_text())
jobs = {'Warrior','Paladin','Hunter','Rogue','Priest','Mage','Druid',
        'Primalist','Death Knight','Bard','Psion'}
assert set(catalog) == jobs
items_path = Path(sys.argv[1]) if len(sys.argv) > 1 else root / 'data/items.json'
items = json.loads(items_path.read_text()) if items_path.exists() else None
custom = {'wa-origin-holy-tome','wa-origin-spellbook','wa-origin-idol','wa-origin-focus',
          'wa-origin-flute','wa-origin-drum','wa-origin-lute','wa-origin-spear','wa-origin-fire-wand'}
count = 0
for job, record in catalog.items():
    abilities = {a['name'] for a in record['abilities']}
    assert len(record['abilities']) == len(abilities) == 6, job
    assert len(record['origins']) == 3, job
    assert len({o['name'] for o in record['origins']}) == 3, job
    granted = [ability for origin in record['origins'] for ability in origin['abilities']]
    assert len(granted) == 6 == len(set(granted)) and set(granted) == abilities, job
    assert len(list(itertools.combinations(abilities, 2))) == 15
    for origin in record['origins']:
        assert len(origin['abilities']) == 2 and origin['packages'], origin
        for package in origin['packages']:
            assert 1 <= len(package) <= 3 and all(isinstance(i,str) for i in package), origin
            if items is not None:
                assert all(i in items or i in custom for i in package), origin
            count += 1
print(f'PASS: {len(catalog)} classes, 33 preset origins, 66 distinct class abilities, '
      f'165 possible custom pairs, {count} gear package variants.')
print('Item ID checks:', 'PASS' if items is not None else 'SKIPPED (local catalog unavailable)')
