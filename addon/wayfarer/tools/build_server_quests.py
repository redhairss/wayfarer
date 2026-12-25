#!/usr/bin/env python3
"""Builds cdata/server_quests.lua for Wayfarer from the XI Forever server's own quest scripts (LandSandBoat, GPLv3):
every quest id in scripts/globals/quests.lua (xi.quest.id), with the start zone, the NPCs it talks to and a level
requirement where the quest's script states them. Wayfarer uses these for quests the Journal's data has no entry for.

    python3 build_server_quests.py <server folder> <output .lua>
"""
import os, re, sys

AREAS = {'sandoria': 'sandoria', 'bastok': 'bastok', 'windurst': 'windurst', 'jeuno': 'jeuno',
         'otherAreas': 'other', 'outlands': 'outlands', 'ahtUrhgan': 'toau', 'crystalWar': 'wotg'}
JOBS = {'WAR': 'WARRIOR', 'MNK': 'MONK', 'WHM': 'WHITE_MAGE', 'BLM': 'BLACK_MAGE', 'RDM': 'RED_MAGE', 'THF': 'THIEF', 'PLD': 'PALADIN',
        'DRK': 'DARK_KNIGHT', 'BST': 'BEASTMASTER', 'BRD': 'BARD', 'RNG': 'RANGER', 'SAM': 'SAMURAI', 'NIN': 'NINJA', 'DRG': 'DRAGOON',
        'SMN': 'SUMMONER', 'BLU': 'BLUE_MAGE', 'COR': 'CORSAIR', 'PUP': 'PUPPETMASTER', 'DNC': 'DANCER', 'SCH': 'SCHOLAR'}
FAME = {'SANDORIA': 'sandoria', 'BASTOK': 'bastok', 'WINDURST': 'windurst', 'JEUNO': 'jeuno', 'NORG': 'norg',
        'SELBINA_RABAO': 'selbina_rabao'}
# quests made by a helper script (scripts/quests/jeuno/helpers.lua): who gives them
HELPERS = {'BorghertzQuests': ('Upper Jeuno', 'Guslam'), 'GobbiebagQuest': ('Lower Jeuno', 'Bluffnix')}
SETTINGS = {}                 # the server's level settings (ADVANCED_JOB_LEVEL = 30...)
SMALL = {'a', 'an', 'the', 'of', 'in', 'on', 'to', 'and', 'for', 'at', 'by', 'from', 'with'}


def title(ident):
    words = ident.lower().split('_')
    out = []
    for i, w in enumerate(words):
        if not w:
            continue
        if i > 0 and w in SMALL:
            out.append(w)
        elif w in ('ii', 'iii', 'iv', 'v', 'vi'):
            out.append(w.upper())
        else:
            out.append(w[0].upper() + w[1:])
    s = ' '.join(out)
    return re.sub(r"\b(\w+)s\b(?=\s)", r"\1s", s)


def ids(server):
    text = open(os.path.join(server, 'scripts/globals/quests.lua'), encoding='utf-8', errors='replace').read()
    start = text.index('xi.quest.id =')
    out, area = [], None
    for line in text[start:].splitlines():
        m = re.match(r"\s*\[xi\.quest\.area\[xi\.questLog\.(\w+)\]\]\s*=", line)
        if m:
            area = {'SANDORIA': 'sandoria', 'BASTOK': 'bastok', 'WINDURST': 'windurst', 'JEUNO': 'jeuno',
                    'OTHER_AREAS': 'otherAreas', 'OUTLANDS': 'outlands', 'AHT_URHGAN': 'ahtUrhgan',
                    'CRYSTAL_WAR': 'crystalWar'}.get(m.group(1))
            continue
        m = re.match(r"\s*([A-Z0-9_]+)\s*=\s*(\d+)\s*,", line)
        if m and area in AREAS:
            out.append((area, m.group(1), int(m.group(2))))
        if line.startswith('}'):
            break
    return out


def scripts(server):
    """{(area, NAME): text} for the quest scripts that name their id."""
    found = {}
    root = os.path.join(server, 'scripts/quests')
    for dirpath, _, files in os.walk(root):
        for f in files:
            if not f.endswith('.lua'):
                continue
            text = open(os.path.join(dirpath, f), encoding='utf-8', errors='replace').read()
            m = re.search(r"Quest:new\(xi\.questLog\.(\w+),\s*xi\.quest\.id\.(\w+)\.(\w+)\)", text)
            h = re.search(r"questId\s*=\s*xi\.quest\.id\.(\w+)\.(\w+)", text)      # (made by a helper: helpers.lua)
            if m:
                found[(m.group(2), m.group(3))] = text
            elif h:
                found[(h.group(1), h.group(2))] = text
            elif f.startswith('Unlocking_A_Myth_'):
                found[('jeuno', 'UNLOCKING_A_MYTH_' + JOBS[f[17:20]])] = text
    return found


def finished_elsewhere(server):
    """{NAME} of the quests some other script hands out or completes (the older style: in the zones' own NPC files)."""
    names = set()
    for dirpath, _, files in os.walk(os.path.join(server, 'scripts')):
        for f in files:
            if f.endswith('.lua'):
                text = open(os.path.join(dirpath, f), encoding='utf-8', errors='replace').read()
                for m in re.finditer(r"(?:completeQuest|addQuest)\(([^\n]*)", text):
                    names.update(re.findall(r"xi\.quest\.id\.(\w+)\.(\w+)", m.group(1)))
    return names


def describe(text):
    zone = None
    m = re.search(r"\[xi\.zone\.([A-Z0-9_]+)\]\s*=", text)
    if m:
        zone = title(m.group(1))
    npcs = []
    for n in re.findall(r"\['([A-Z][A-Za-z' \-]+)'\]\s*=", text):
        n = n.replace('_', ' ')
        if n not in npcs and n not in ('onTrigger', 'onTrade', 'onEventFinish'):
            npcs.append(n)
    for helper, (hz, hn) in HELPERS.items():
        if helper in text:
            zone, npcs = hz, [hn]
    first = text.split('QUEST_ACCEPTED')[0]                      # (what it takes to start: before the "in progress" part)
    lvl = re.search(r"getMainLvl\(\)\s*>=\s*(?:xi\.settings\.main\.)?(\w+)", first)
    lvl = lvl and (int(lvl.group(1)) if lvl.group(1).isdigit() else SETTINGS.get(lvl.group(1)))
    fame = re.search(r"getFameLevel\(xi\.fameArea\.(\w+)\)\s*>=\s*(\d+)", first)
    need = (FAME.get(fame.group(1)), int(fame.group(2))) if fame else None
    if 'GobbiebagQuest' in text and re.search(r"\bfame\s*=\s*(\d+)", text):
        need = ('jeuno', int(re.search(r"\bfame\s*=\s*(\d+)", text).group(1)))
    gain = None
    if 'GobbiebagQuest' not in text:
        pts, where = re.search(r"\bfame\s*=\s*(\d+)", text), re.search(r"\bfameArea\s*=\s*xi\.fameArea\.(\w+)", text)
        if pts and where and FAME.get(where.group(1)):
            gain = (FAME[where.group(1)], int(pts.group(1)))
    if need and (need[0] is None or need[1] < 2):
        need = None
    return zone, npcs[:4], lvl or None, need, gain


def lua(s):
    return "'" + str(s).replace('\\', '\\\\').replace("'", "\\'") + "'"


def main(server, out):
    for m in re.finditer(r"^\s*(\w+_LEVEL)\s*=\s*(\d+)", open(os.path.join(server, 'settings/default/main.lua'), encoding='utf-8').read(), re.M):
        SETTINGS[m.group(1)] = int(m.group(2))
    found, older = scripts(server), finished_elsewhere(server)
    rows = []
    for area, name, qid in ids(server):
        zone, npcs, lvl, need, gain = describe(found.get((area, name), ''))
        row = ['area = ' + lua(AREAS[area]), 'id = %d' % qid, 'name = ' + lua(title(name))]
        if zone:
            row.append('zone = ' + lua(zone))
        if npcs:
            row.append('npc = ' + lua(npcs[0]))
            row.append('npcs = { ' + ', '.join(lua(n) for n in npcs) + ' }')
        if lvl:
            row.append('level = %d' % lvl)
        if need:
            row.append("fame = { '%s', %d }" % need)
        if gain:
            row.append("gain = { '%s', %d }" % gain)
        row.append('scripted = %s' % ('true' if (area, name) in found or (area, name) in older else 'false'))
        rows.append('    { ' + ', '.join(row) + ' },')
    with open(out, 'w', encoding='utf-8') as f:
        f.write('-- Wayfarer: quests as the XI Forever server knows them (generated by tools/build_server_quests.py\n'
                '-- from the server\'s scripts/globals/quests.lua and scripts/quests, LandSandBoat, GPLv3). Do not edit.\n'
                'return {\n' + '\n'.join(rows) + '\n}\n')
    print('%d quests, %d with a script' % (len(rows), sum(1 for r in rows if 'scripted = true' in r)))


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
