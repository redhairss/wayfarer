#!/usr/bin/env python3
"""Writes cdata/routes.lua: every zone's walking map and exits, with the walking distance from where you arrive to each
exit of that zone (measured on the navmeshes with core/navmesh.lua). usage: build_routes.py <server folder> (needs luajit)"""
import os, re, subprocess, sys, tempfile
server = os.path.abspath(sys.argv[1]); here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
slug = lambda s: re.sub(r'[^a-z0-9]+', '_', s.lower()).strip('_')
q = lambda v: str(v) if isinstance(v, int) else '"' + v + '"'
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
# doors that take you to the next zone through an event (the zones' own Zone.lua): from, x, y, height, to, arrive x, y, height
for a, x, y, h, b, ax, ay, ah in ((231, 0, 112, -2, 233, 0, -13, 0), (233, 0, -13, 0, 231, 0, 100, 0), (239, 0, 140, -17, 242, 0, -22.4, 0), (242, 0, -33, 0, 239, 0, 135, -17)):
    exits.setdefault(a, []).append((b, x, y, h, ax, ay, ah))
walked = sum(map(len, exits.values()))

# ships and airships: from, where you board (x, y, height), to, where you step off, what it's called, the pass it takes, seconds
# (half the time between two of them, and the ride). Places: the zones' own Zone.lua, times: zone.yaml ("every"). 5 yalms a second.
SHIPS = [
    (248, (18.1, -57.0, -1.4), 249, (8.1, 5.2, -1.4), 'the ferry to Mhaura', '', 1500),
    (249, (8.1, 5.2, -1.4), 248, (18.1, -57.0, -1.4), 'the ferry to Selbina', '', 1500),
    (249, (8.1, 5.2, -1.4), 50, (-11, -142, 2), 'the ship to Aht Urhgan', 'Boarding permit', 1500),
    (50, (-11, -142, 2), 249, (8.1, 5.2, -1.4), 'the ship to Mhaura', '', 1500),
    (50, (11, 142, 2), 53, (12, -101.6, 2), 'the ship to Nashmau', '', 1500),
    (53, (12, -101.6, 2), 50, (11, 142, 2), 'the ship to Aht Urhgan', '', 1500),
]
for port, at, dock, city in ((232, (-0.4, 44.0, -0.4), (-87, 116, 12), "San d'Oria"), (236, (-36.4, -57.4, 7.4), (-50, -116, 12), 'Bastok'),
                             (240, (229.2, 74.9, -2.5), (16, -117, 12), 'Windurst'), (250, (-4.1, 13.4, -2.5), (-24, 116, 12), 'Kazham')):
    need = 'Airship pass for Kazham' if city == 'Kazham' else 'Airship pass'
    SHIPS += [(port, at, 246, dock, 'the airship to Jeuno', need, 870), (246, dock, port, at, 'the airship to ' + city, need, 870)]
for a, (x, y, h), b, (ax, ay, ah), name, need, secs in SHIPS:
    exits.setdefault(a, []).append((b, x, y, h, ax, ay, ah, 'ship', name, secs * 5, need))

# Home Points and Survival Guides: a way into a hub (1000, 1001) and out of it at every other one you have registered
zid = {}
for line in open(f'{server}/scripts/enum/zone.lua', encoding='utf-8') if os.path.exists(f'{server}/scripts/enum/zone.lua') else open(f'{server}/scripts/enum/zone.codegen.lua', encoding='utf-8'):
    m = re.match(r'\s*([A-Z0-9_]+)\s*=\s*(\d+)', line)
    if m: zid[m[1]] = int(m[2])
HP, SG, SPELL = 1000, 1001, 1002
def crystal(hub, zone, x, y, h, name, index):
    if zone not in zones: return
    exits.setdefault(zone, []).append((hub, x, y, h, 0, 0, 0, 'crystal', name, 60, ''))
    exits.setdefault(hub, []).append((zone, 0, 0, 0, x, y, h, 'crystal', name, 60, index))
hp = open(f'{server}/scripts/globals/homepoint.lua', encoding='utf-8').read()
have = {}
for d, _, fs in os.walk(f'{server}/scripts/zones'):
    for f in fs:
        m = f.startswith('HomePoint') and re.search(r'hpIndex\s*=\s*(\d+)', open(f'{d}/{f}', encoding='utf-8').read())
        if m: have[int(m[1])] = re.search(r'#(\d+)', f)[1]
for m in re.finditer(r"\[\s*(\d+)\]\s*=\s*\{\s*group.*?dest\s*=\s*\{" + ','.join([num] * 4) + r",\s*xi\.zone\.(\w+)", hp):
    if int(m[1]) in have: crystal(HP, zid.get(m[6]), m[2], m[4], m[3], 'Home Point #' + have[int(m[1])], int(m[1]))
sg = open(f'{server}/scripts/globals/teleports/survival_guide_map.lua', encoding='utf-8').read()
for m in re.finditer(r'zoneId\s*=\s*xi\.zone\.(\w+),\s*group\s*=\s*(\d+),.*?groupIndex\s*=\s*(\d+),\s*posX\s*=' + num + r',\s*posY\s*=' + num + r',\s*posZ\s*=' + num, sg, re.S):
    crystal(SG, zid.get(m[1]), m[4], m[6], m[5], 'Survival Guide', (int(m[2]) - 1) * 32 + int(m[3]) - 1)
# the White Mage's teleports: from anywhere to their crystal. index: the spell's number; need: "level|key item"
tp = open(f'{server}/scripts/globals/teleports.lua', encoding='utf-8').read()
for name, spell, lvl, ki in (('Holla', 122, 36, 'Holla gate crystal'), ('Dem', 123, 36, 'Dem gate crystal'), ('Mea', 124, 36, 'Mea gate crystal'),
                             ('Yhoat', 120, 38, 'Yhoator gate crystal'), ('Altep', 121, 38, 'Altepa gate crystal'), ('Vahzl', 139, 42, 'Vahzl gate crystal')):
    m = re.search(r'\[ids\.' + name.upper() + r'\]\s*=\s*\{' + ','.join([num] * 4) + r',\s*(\d+)', tp)
    exits.setdefault(SPELL, []).append((int(m[5]), 0, 0, 0, m[1], m[3], m[2], 'spell', 'Teleport-' + name, 60, f'{spell}|{lvl}|{ki}'))
print(walked, 'walked;', len(SHIPS), 'ships;', len(exits[HP]), 'home points;', len(exits[SG]), 'guides;', len(exits[SPELL]), 'spells')
print(len(nav), 'maps', sum(map(len, exits.values())), 'exits', 'unknown zones:', unknown or 'none')
with tempfile.TemporaryDirectory() as d:
    raw = f'{d}/raw.lua'
    with open(raw, 'w') as f:
        f.write('return {nav={' + ','.join(f'[{i}]={n!r}' if "'" not in n else f'[{i}]="{n}"' for i, n in nav.items()) + '},exits={')
        for i, l in exits.items(): f.write(f'[{i}]={{' + ','.join('{' + ','.join(map(str, e[:7])) + (',nil,' + ','.join(q(v) for v in e[7:]) if len(e) > 7 else '') + '}' for e in l) + '},')
        f.write('},dungeon={' + ','.join(f'[{i}]=true' for i in dungeons) + '}}')
    subprocess.run(['luajit', f'{here}/tools/measure_routes.lua', here, server, raw, f'{here}/cdata/routes.lua'], check=True)
