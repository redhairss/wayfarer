#!/usr/bin/env python3
"""Writes cdata/sources.lua: who sells an item, what drops it, where it is gathered or fished and who crafts it, from the
server's own files (LandSandBoat, GPLv3).   usage: build_sources.py <server folder> <wayfarer folder>   (needs pyyaml and luajit;
run build_guides.py first, for who crafts an item)
A server owner's own changes (modules/custom) are left out, except the optional jobs that come with the server."""
import json, os, re, subprocess, sys, glob, yaml
S, addon = sys.argv[1:3]; L = getattr(yaml, 'CSafeLoader', yaml.SafeLoader)
rd = lambda p: open(f'{S}/{p}', encoding='utf-8', errors='replace').read()
flat = lambda s: re.sub(r'[^a-z0-9]', '', s.lower())
enum = {a: int(b) for a, b in re.findall(r'^\s+([A-Z0-9_]+)\s*=\s*(\d+)', rd('scripts/enum/item.lua'), re.M)}
zid = {a: int(b) for a, b in re.findall(r'^\s+([A-Z0-9_]+)\s*=\s*(\d+)', rd('scripts/enum/zone.codegen.lua'), re.M)}
zflat = {flat(a): b for a, b in zid.items()}
names, by_name = {}, {}
for m in re.finditer(r"INSERT INTO `item_basic` VALUES \((\d+),\d+,'((?:[^'\\]|\\.)*)','((?:[^'\\]|\\.)*)'", rd('sql/item_basic.sql')):
    i = int(m[1]); names[i] = m[2].replace('\\', ''); by_name.setdefault(m[2], i); by_name.setdefault(m[3], i)
LATER = {80, 81, 82, 83, 84, 85, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 136, 137, 138, 155, 156, 164, 171, 175}    # the past
GONE = {15, 45, 132, 182, 183, 215, 216, 217, 218, 222, 253, 254, 255}                                 # Abyssea, Provenance, Walk of Echoes
INSIDE = {37, 38, 55, 56, 60, 63, 66, 69, 73, 74, 75, 76, 77, 78, 86, 93}                                       # Temenos, Apollyon, Assault, Salvage, Nyzul Isle, Einherjar: nobody walks in there, so these come last
use_zone = lambda z: 0 < z < 256 and z not in GONE
PATCHES = [l.strip() for l in open(S + '/modules/init.txt') if re.match(r'\w+/data(/|\s*$)', l)]
def patch(a, b):
    for k, v in b.items():
        if v is None: a.pop(k, None)
        elif isinstance(v, dict):
            if not isinstance(a.get(k), dict): a[k] = {}
            patch(a[k], v)
        else: a[k] = v
def zone(z, f):
    p = f'{S}/data/zones/{z}/{f}.yaml'
    if not os.path.exists(p): return {}
    d = yaml.load(open(p, encoding='utf8'), L) or {}
    for folder in PATCHES:
        e = f'{S}/modules/{folder}/zones/{z}/{f}.yaml'
        if os.path.exists(e): patch(d, yaml.load(open(e, encoding='utf8'), L) or {})
    return d
RATE = {a.lower(): float(b) for a, b in re.findall(r'^\s+([A-Z_]+)\s*=\s*\d+, --\s*([\d.]+)%', rd('scripts/enum/drop_rate.lua'), re.M)}; RATE['always'] = 100.0
def drops(v):
    miss = {}
    def roll(n, c): miss[str(n)] = miss.get(str(n), 1) * (1 - c / 100)
    for d in (v.get('loot') or {}).get('drops') or []:
        c = float(d['chance']) if isinstance(d['chance'], (int, float)) else RATE[d['chance']]
        if 'item' in d: roll(d['item'], c); continue
        o = d['one_of']; w = o if isinstance(o, dict) else {i: o.count(i) for i in o}
        for i, q in w.items(): roll(i, c * q / sum(w.values()))
    return {i: 100 * (1 - m) for i, m in miss.items()}
src, unknown = {}, set()          # item -> { 's': [...], 'm': [...], 'g': [...], 'f': [...], 'c': [...] }
def add(i, kind, row):
    l = src.setdefault(i, {}).setdefault(kind, [])
    if row not in l: l.append(row)
def pretty(n): return re.sub(r'\s+', ' ', str(n).replace('_', ' ')).strip()
# ---- monsters
npc_at = {}
for z in sorted(os.listdir(f'{S}/data/zones')):
    zi = zflat.get(flat(z))
    npcs = zone(z, 'npcs').get('npcs') or {}
    if npcs: zi = (int(next(iter(npcs))) >> 12) & 0xFFF
    for n in npcs.values():
        if isinstance(n, dict) and n.get('at') and any(n['at'][:3]): npc_at.setdefault((zi, flat(str(n.get('script')))), (n['at'][0], n['at'][2], n['at'][1], pretty(n.get('display_name') or n.get('script'))))
    d = zone(z, 'mobs'); sp = d.get('spawns') or {}
    if sp: zi = (int(next(iter(sp))) >> 12) & 0xFFF
    if zi is None or not use_zone(zi): continue
    regs, where, lv = zone(z, 'regions').get('regions') or {}, {}, {}
    for s in sp.values():
        if not isinstance(s, dict) or not s.get('template'): continue
        t = s['template']; l = s.get('level') or [0, 0]; l = l if isinstance(l, list) else [l, l]
        a = lv.setdefault(t, [999, 0]); a[0], a[1] = min(a[0], l[0]), max(a[1], l[-1])
        at, r = s.get('at'), s.get('region'); r = regs.get(r[0] if isinstance(r, list) else r) if r else None
        if at and tuple(at[:3]) != (1, 1, 1) and any(at[:3]): where.setdefault(t, []).append((at[0], at[2], at[1]))
        elif r and r.get('poly'): p = r['poly']; where.setdefault(t, []).append(tuple(sum(q[k] for q in p) / len(p) for k in (0, 2, 1)))
    for t, v in (d.get('templates') or {}).items():
        if not isinstance(v, dict) or t not in lv: continue
        w = where.get(t)
        if w:                                                  # (the spawn with the most others around it)
            w = max(w, key=lambda a: sum((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 < 3600 for b in w))
        types = v.get('type') or []; nm = 'notorious' in types
        for n, c in drops(v).items():
            i = by_name.get(n)
            if i is None: unknown.add(n); continue
            add(i, 'm', (pretty(v.get('display_name') or t), zi, lv[t][0], lv[t][1], nm, 'fished' in types, round(c, 1), w))
# ---- shops
def zone_of(f): return zflat.get(flat(f.split('/zones/')[1].split('/')[0]))
def seller(f, i, price, kind=''):
    z, who = zone_of(f), os.path.basename(f)[:-4]
    if z is None or not use_zone(z): return
    at = npc_at.get((z, flat(who)))
    if at: add(i, 's', (at[3], z, price, kind, at[:3]))
G = rd('scripts/globals/shop.lua')
def block(text, head):                                          # the { ... } after a heading, by its brackets
    a = text.index('{', text.index(head)); n = 0
    for k in range(a, len(text)):
        n += text[k] == '{'; n -= text[k] == '}'
        if n == 0: return text[a:k + 1]
def stock(text): return [(enum[a], int(b), int(c or 0)) for a, b, c in re.findall(r'^\s*\{\s*xi\.item\.(\w+),\s*(\d+)\s*(?:,\s*(\d+)\s*)?,?\s*\}', text, re.M) if a in enum]
regions = {m[1]: stock(m[2]) for m in re.finditer(r'\[xi\.region\.(\w+)\]\s*=\s*\{(.*?)\n    \}', block(G, 'regionalStockTable ='), re.S)}
vendors = dict(re.findall(r"\['([^']+?)\s*'\s*\]\s*=\s*\{\s*xi\.region\.(\w+)", block(G, 'regionalVendorTable =')))
guild = {m[1]: re.findall(r'xi\.item\.(\w+),\s*(\d+)', m[2]) for m in re.finditer(r'\[xi\.skill\.(\w+)\]\s*=\s*\{(.*?)\n    \}', block(G, 'xi.shop.generalGuildStock ='), re.S)}
# the guilds: the data files are run, the era's changes too. Only what a guild stocks itself; the rest it resells once a player sold it there
LUA = r"""
local S = arg[1]; local real = require
package.preload['modules/module_utils'] = function() return true end
require = function(n) if n:find('^scripts/') or n:find('^modules/') then return true end return real(n) end
local any = setmetatable({}, { __index = function(_, k) return k end })
xi = { item = {}, data = {}, day = any, zone = any, skill = any, expansion = any, pre = function() return true end }
for l in io.lines(S .. '/scripts/enum/item.lua') do local a, b = l:match('^%s+([A-Z0-9_]+)%s*=%s*(%d+)'); if a then xi.item[a] = tonumber(b) end end
super = function() end
Module = { new = function() return { addOverride = function(_, name, fn) if name == 'xi.server.onServerStart' then setfenv(fn, _G)() end end } end }
local r = dofile(S .. '/scripts/data/guild_shops.lua'); xi.data.guildShops = xi.data.guildShops or r
dofile(S .. '/modules/phoenix/lua/data/era_guild_shops.lua')
for name, shop in pairs(xi.data.guildShops) do
    local from = shop.sharedStock and xi.data.guildShops[shop.sharedStock] or shop
    for _, c in ipairs(from.stock or {}) do if (c.initial or 0) > 0 or (c.restockRate or 0) > 0 then print(name .. ' ' .. c.id) end end
end
"""
run = subprocess.run(['luajit', '-e', LUA.replace('arg[1]', '%r' % S)], capture_output=True, text=True)
if run.returncode: sys.exit('the guild shops: ' + run.stderr)
gs = {}
for l in run.stdout.split('\n'):
    if l: gs.setdefault(l.split()[0], []).append(int(l.split()[1]))
# shops with another stock while the later expansions are off (the lowest of them is the one that counts)
OFF = ['WOTG', 'ACP', 'AMK', 'ASA', 'ABYSSEA', 'VOIDWATCH', 'SOA', 'ROV', 'TVR']
era, era_guild = {}, set()
for f in sorted(glob.glob(f'{S}/modules/era/lua/zones/**/*.lua', recursive=True) + glob.glob(f'{S}/modules/phoenix/lua/zones/**/*.lua', recursive=True)):
    t = open(f, encoding='utf-8', errors='replace').read(); pre = re.search(r"Module:new\('[^']*',\s*xi\.pre\(xi\.expansion\.(\w+)\)", t)
    for m in re.finditer(r"\n\w+:(addOverride\w*)\('xi\.zones\.(\w+)\.npcs\.([^']+?)\.onTrigger',(.*?)(?=\n\w+:add|\nreturn)", t, re.S):
        who, b = (flat(m[2]), m[3]), m[4]
        if 'guildShops.onTrigger' in b: era_guild.add(who)
        if 'xi.shop.' not in b: continue
        if m[1] == 'addOverride':
            if pre is None or pre[1] in OFF: era[who] = b
        else:
            parts = [(OFF.index(x), y) for x, y in re.findall(r'\[xi\.expansion\.(\w+)\] = (.*?)(?=\n    \[xi\.expansion|\Z)', b, re.S) if x in OFF]
            if parts: era[who] = min(parts)[1]
for f in sorted(glob.glob(f'{S}/scripts/zones/*/npcs/*.lua')):
    t = open(f, encoding='utf-8', errors='replace').read(); who = os.path.basename(f)[:-4]; at = (flat(f.split('/zones/')[1].split('/')[0]), who)
    t = era.pop(at, t)
    if 'xi.shop.general(' in t or 'xi.shop.nation(' in t:
        for i, p, rank in stock(t): seller(f, i, p, 'n' if rank and 'xi.shop.nation(' in t and rank < 3 else '')
    if 'handleRegionalShop' in t:
        for i, p, _ in regions.get(vendors.get(who, ''), []): seller(f, i, p, 'r')
    if 'generalGuild(' in t:
        k = re.search(r'xi\.skill\.(\w+)', t)
        for a, p in guild.get(k[1], []) if k else []: seller(f, enum[a], int(p), 'g')
    if 'guildShops.onTrigger' in t or at in era_guild:
        for i in gs.get(who, []): seller(f, i, 0, 'g')
if era: print('vendors with no script of their own:', sorted(era))
# ---- gathering, fishing, crafting
H = rd('scripts/globals/hobbies/helm/data.lua')
for m in re.finditer(r'\n    \[xi\.helmType\.(\w+)\]\s*=\s*\{(.*?)\n    \}', H, re.S):
    for z in re.finditer(r'\[xi\.zone\.(\w+)\]\s*=\s*\{(.*?)\n            \}', m[2], re.S):
        got = re.findall(r'\{\s*(\d+),\s*xi\.item\.(\w+)', z[2].split('points')[0]); total = sum(int(a) for a, _ in got)
        for a, n in got:
            if n in enum and use_zone(zid[z[1]]): add(enum[n], 'g', (m[1].capitalize(), zid[z[1]], round(100 * int(a) / total, 1)))
rows = lambda f, t: [tuple(map(int, m)) for m in re.findall(r'^INSERT INTO `%s` VALUES \((\d+),(\d+),(\d+)\)' % t, rd(f'sql/{f}.sql'), re.M)]
group = {}
for g, fish, _ in rows('fishing_group', 'fishing_group'): group.setdefault(g, set()).add(fish)
for z, _, g in rows('fishing_catch', 'fishing_catch'):
    for fish in group.get(g, ()):
        if use_zone(z): add(fish, 'f', (z,))
CRAFT = ['Woodworking', 'Smithing', 'Goldsmithing', 'Clothcraft', 'Leathercraft', 'Bonecraft', 'Alchemy', 'Cooking']
for k, part in enumerate(re.findall(r'^\{\n(.*?)^\},', open(f'{addon}/cdata/recipes.lua').read().split('D.fish')[0], re.S | re.M)):
    for r in re.findall(r"^'(.*)',$", part, re.M):
        v = r.split('|')
        for i in {v[4], v[6]} - {''}: add(int(i), 'c', (CRAFT[k], int(v[0])))
# ---- write: one line of text an item, read only when somebody asks
people, monsters = {}, {}
num = lambda t, r: t.setdefault(r, len(t) + 1)
near = lambda w: '%.0f,%.0f,%.0f' % w if w else ''
lines = []
for i in sorted(src):
    if i not in names: continue
    e, p = src[i], []
    for who, z, price, kind, at in sorted(e.get('s', []), key=lambda r: (r[3] != '', r[2] or 10 ** 9, r[0]))[:10]: p.append(f's{num(people, (who, z, near(at)))},{price}{kind}')
    seen, n = set(), 0
    for name, z, lo, hi, nm, fished, c, w in sorted(e.get('m', []), key=lambda r: (r[1] in INSIDE, r[4], -r[6], r[2], r[0], r[1])):
        if (name, z) in seen or c < 0.05: continue
        seen.add((name, z)); n += 1
        if n <= 12: p.append('m%d,%g' % (num(monsters, (name, z, lo, hi, ('n' if nm else '') + ('f' if fished else ''), near(w))), c))
    for how, z, c in sorted(e.get('g', []), key=lambda r: -r[2])[:6]: p.append(f'g{how},{z},{c:g}')
    for (z,) in e.get('f', [])[:6]: p.append(f'f{z}')
    if e.get('c'): p.append('c%s,%d' % min(e['c'], key=lambda r: r[1]))
    if p: lines.append(f"[{i}]='{names[i]}|{' '.join(p)}',")
q = lambda s: "'" + s.replace("'", "\\'") + "'"
with open(f'{addon}/cdata/sources.lua', 'w') as f:
    f.write('-- Where items come from (generated by tools/build_sources.py from LandSandBoat\'s data, GPLv3). Do not edit. Read by core/sources.lua.\n')
    f.write('-- people: "name|zone|x,y,height"   monsters: "name|zone|from level|to level|n = notorious, f = fished up|x,y,height"\n')
    f.write('-- items: "name|" then s = sold by (n: not every day, r: a regional shop, g: a guild shop), m = dropped by, chance in %, g = gathered, f = fished in zone, c = crafted\n')
    f.write('local D = {}\nD.people = {\n' + ''.join(q('|'.join(map(str, r))) + ',\n' for r in people) + '}\nD.monsters = {\n' + ''.join(q('|'.join(map(str, r))) + ',\n' for r in monsters) + '}\nD.items = {\n' + '\n'.join(lines) + '\n}\nD.later = { ' + ', '.join(f'[{z}]=1' for z in sorted(LATER)) + ' }\nreturn D\n')
print(len(lines), 'items,', len(people), 'sellers,', len(monsters), 'monsters; unknown names:', sorted(unknown)[:5])
