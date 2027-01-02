"""Run from the project root. Inspect shipped sources, including escaped JSON."""
import re
from pathlib import Path

script = re.compile(r'[\u0600-\u06ff\ufb50-\ufdff\ufe70-\ufeff]')
bad = []
for path in Path('game').rglob('*'):
    if not path.is_file() or '.godot' in path.parts:
        continue
    try:
        source = path.read_text(encoding='utf-8-sig')
    except UnicodeDecodeError:
        continue
    source = re.sub(r'\\u([0-9A-Fa-f]{4})', lambda m: chr(int(m[1], 16)), source)
    for i, line in enumerate(source.splitlines(), 1):
        if script.search(line):
            bad.append(f'{path}:{i}')
if bad:
    raise SystemExit('Arabic script in game text\n' + '\n'.join(bad))
print('Game text clean')
