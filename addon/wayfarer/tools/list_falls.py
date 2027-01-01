#!/usr/bin/env python3
"""Lists the doors of every zone and the drops the server scripts itself (a hole in the sand: walk in, and you are below), for
build_bridges.lua. usage: list_falls.py <server folder> <doors.tsv> <falls.tsv>   (zone x y height; falls: from and to)"""
import glob,os,re,sys,yaml
S=sys.argv[1]
slug=lambda s:re.sub(r'[^a-z0-9]+','_',s.lower()).strip('_')
ids={}
for line in open(S+'/sql/zone_settings.sql',encoding='utf-8'):
    for m in re.finditer(r"\((\d+),'[^']*',\d+,'((?:[^'\\]|\\.|'')*)'\)",line):ids[slug(m[2].replace("\\'","'").replace("''","'"))]=int(m[1])
doors=[]
def walk(o,k,z):
    if isinstance(o,dict):
        at=o.get('at') or o.get('pos') or o.get('position')
        if isinstance(at,list) and len(at)>=3 and (str(o.get('script') or k).startswith('_')):doors.append((z,at[0],at[2],at[1]))
        for a,b in o.items():walk(b,a,z)
    elif isinstance(o,list):
        for b in o:walk(b,k,z)
for d in sorted(glob.glob(S+'/data/zones/*')):
    z=ids.get(os.path.basename(d))
    if z is not None and os.path.exists(d+'/npcs.yaml'):walk(yaml.load(open(d+'/npcs.yaml',encoding='utf-8'),Loader=getattr(yaml,'CSafeLoader',yaml.SafeLoader)),'',z)
open(sys.argv[2],'w').write(''.join('%s %s %s %s\n'%d for d in doors))
n=r'\s*(-?[\d.]+)\s*';falls=[]
for f in sorted(glob.glob(S+'/scripts/zones/*/Zone.lua')):
    z=ids.get(slug(os.path.basename(os.path.dirname(f))));t=open(f,encoding='utf-8').read();at={}
    if z is None:continue
    for m in re.finditer(r'registerCuboidTriggerArea\((\d+),'+','.join([n]*6)+r'\)',t):
        v=[float(x) for x in m.groups()[1:]];at[m[1]]=((v[0]+v[3])/2,(v[2]+v[5])/2,(v[1]+v[4])/2)
    for m in re.finditer(r'registerCylindricalTriggerArea\((\d+),'+','.join([n]*3)+r'\)',t):at[m[1]]=(float(m[2]),float(m[3]),None)
    i=t.find('onTriggerAreaEnter')
    for m in re.finditer(r'\[\s*(\d+)\s*\]\s*=\s*function\s*\([^)]*\)\s*player:setPos\('+','.join([n]*3)+r'(?:,[^,)]*)?\)',t[i:] if i>0 else ''):
        if m[1] in at:
            a=at[m[1]];to=(float(m[2]),float(m[4]),float(m[3]));falls.append((z,*a[:2],a[2] if a[2] is not None else to[2],*to))
open(sys.argv[3],'w').write(''.join(' '.join(map(str,x))+'\n' for x in falls))
print(len(doors),'doors',len(falls),'falls')
