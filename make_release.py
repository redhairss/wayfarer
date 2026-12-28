#!/usr/bin/env python3
"""Gets a release ready: files.json (what core/update.lua reads), the zip and its checksum. usage: make_release.py [--check]
The version comes from wayfarer.lua, the notes from that version's lines in CHANGELOG.md.
A release needs the tag v<version> on the pushed commit, and the zip, files.json and SHA256SUMS.txt attached."""
import hashlib, json, re, sys, zipfile
from pathlib import Path
here = Path(__file__).resolve().parent; root = here / 'addon/wayfarer'
v = re.search(r"addon\.version = '([\d.]+)'", (root / 'wayfarer.lua').read_text())[1]
part = re.search(r'^## ' + re.escape(v) + r'\b.*?\n(.*?)(?=^## |\Z)', (here / 'CHANGELOG.md').read_text(), re.S | re.M)
assert part, f'CHANGELOG.md has nothing about {v}'
assert f'wayfarer-{v}.zip' in (here / 'README.md').read_text(), 'README.md names another version'
for f in ('README.md', 'LICENSE'): assert (here / f).read_bytes() == (root / f).read_bytes(), f + ' differs'
files = {}
for p in sorted(root.rglob('*')):
    n = p.relative_to(root).as_posix()
    if p.is_dir() or '__pycache__' in p.parts or n == 'files.json': continue
    assert re.fullmatch(r'\w[\w./-]*', n, re.A) and '..' not in n, f'the updater refuses this name: {n}'
    b = p.read_bytes(); files[n] = [len(b), hashlib.sha256(b).hexdigest()]
text = json.dumps({'version': v, 'notes': re.findall(r'^- (.+)', part[1], re.M)[:5], 'files': files}, indent=0) + '\n'
if '--check' in sys.argv:
    assert (root / 'files.json').read_text() == text, 'files.json is out of date: run make_release.py'
    print('files.json is right'); sys.exit()
(root / 'files.json').write_text(text)
dist = here / 'dist'; dist.mkdir(exist_ok=True); (dist / 'files.json').write_text(text); out = dist / f'wayfarer-{v}.zip'
with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
    for n in sorted([*files, 'files.json']): z.write(root / n, 'wayfarer/' + n)
(dist / 'SHA256SUMS.txt').write_text(f'{hashlib.sha256(out.read_bytes()).hexdigest()}  {out.name}\n')
print(out, len(files), 'files', round(out.stat().st_size / 1e6, 1), 'MB')
