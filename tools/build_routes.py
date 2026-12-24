#!/usr/bin/env python3
"""Writes cdata/routes.lua: every zone's walking map and exits, with the walking distance from where you arrive to each
exit of that zone (measured on the navmeshes with core/navmesh.lua). usage: build_routes.py <server folder> (needs luajit)"""
import os, re, subprocess, sys, tempfile
server = os.path.abspath(sys.argv[1]); here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
slug = lambda s: re.sub(r'[^a-z0-9]+', '_', s.lower()).strip('_')
zones = {}
for line in open(f'{server}/sql/zone_settings.sql', encoding='utf-8'):
    for m in re.finditer(r"\((\d+),'[^']*',\d+,'((?:[^'\\]|\\.|'')*)'\)", line):
        zones[int(m[1])] = m[2].replace("\\'", "'").replace("''", "'")
navs = {f[:-4] for f in os.listdir(f'{server}/navmeshes') if f.endswith('.nav')}
ids = {slug(n): i for i, n in zones.items()}
nav = {i: (n if n in navs else str(i)) for i, n in zones.items() if n in navs or str(i) in navs}
exits, unknown, dungeons = {}, set(), []
num = r'\s*(-?[\d.]+)\s*'
for i, n in sorted(zones.items()):
    p = f'{server}/data/zones/{slug(n)}/zone.yaml'
    if not os.path.exists(p): continue
    text = open(p, encoding='utf-8').read()
    if re.search(r'^type:.*\bdungeon', text, re.M): dungeons.append(i)
    for m in re.finditer(rf'^    from:\s+\[{num},{num},{num}\]\n    to:\s+(\S+)\n    at:\s+\[{num},{num},{num}', text, re.M):
        to = ids.get(m[4])
        if to is None: unknown.add(m[4]); continue
        if to == i: continue                                    # (the mog house)
        exits.setdefault(i, []).append((to, m[1], m[3], m[2], m[5], m[7], m[6]))   # x, y, height
print(len(nav), 'maps', sum(map(len, exits.values())), 'exits', 'unknown zones:', unknown or 'none')
with tempfile.TemporaryDirectory() as d:
    raw = f'{d}/raw.lua'
    with open(raw, 'w') as f:
        f.write('return {nav={' + ','.join(f'[{i}]={n!r}' if "'" not in n else f'[{i}]="{n}"' for i, n in nav.items()) + '},exits={')
        for i, l in exits.items(): f.write(f'[{i}]={{' + ','.join('{' + ','.join(map(str, e)) + '}' for e in l) + '},')
        f.write('},dungeon={' + ','.join(f'[{i}]=true' for i in dungeons) + '}}')
    subprocess.run(['luajit', f'{here}/tools/measure_routes.lua', here, server, raw, f'{here}/cdata/routes.lua'], check=True)
