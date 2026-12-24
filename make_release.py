#!/usr/bin/env python3
"""Builds dist/wayfarer-<version>.zip and its checksum. The version comes from wayfarer.lua."""
import hashlib, re, zipfile
from pathlib import Path
here = Path(__file__).resolve().parent; root = here / 'addon/wayfarer'
v = re.search(r"addon\.version = '([\d.]+)'", (root / 'wayfarer.lua').read_text())[1]
assert f'## {v}' in (here / 'CHANGELOG.md').read_text() and f'wayfarer-{v}.zip' in (here / 'README.md').read_text()
for f in ('README.md', 'LICENSE'): assert (here / f).read_bytes() == (root / f).read_bytes(), f + ' differs'
dist = here / 'dist'; dist.mkdir(exist_ok=True); out = dist / f'wayfarer-{v}.zip'
files = [p for p in sorted(root.rglob('*')) if p.is_file() and '__pycache__' not in p.parts]
with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
    for p in files: z.write(p, 'wayfarer/' + p.relative_to(root).as_posix())
(dist / 'SHA256SUMS.txt').write_text(f'{hashlib.sha256(out.read_bytes()).hexdigest()}  {out.name}\n')
print(out, len(files), 'files', round(out.stat().st_size / 1e6, 1), 'MB')
