"""check_steps.py <server folder> <ledges.tsv> part parts (needs numpy): the biggest single rise (per 0.25 yalm) on the best way up each ledge, on the game's own floor and walls
(ximeshes/*.ximesh). ledges.tsv: zone, map name, then a bridge of cdata/bridges.lua, tab separated. A small rise proves a step can be
climbed; a big one or 'no way' proves nothing (it says so of Crawlers' Nest's front door too)."""
import sys,struct,zlib,heapq,math
import numpy as np
S,led,part,parts=sys.argv[1],sys.argv[2],int(sys.argv[3]),int(sys.argv[4])
G=.25;R=22
def load(n):
    d=zlib.decompress(open(f'{S}/ximeshes/{n}.ximesh','rb').read());w,h=struct.unpack_from('<HH',d,0);pairs=set()
    for o in np.frombuffer(d,'<u4',w*h,20):
        o=int(o)
        if o:
            c=struct.unpack_from('<H',d,o+4)[0]
            for i in range(c):pairs.add(struct.unpack_from('<II',d,o+6+8*i))
    bl={};out=[]
    for b,p in pairs:
        if b not in bl:
            nv,nt=struct.unpack_from('<HH',d,b);v=np.frombuffer(d,'<f4',nv*3,b+8).reshape(-1,3);bl[b]=(v,np.frombuffer(d,'<u2',nt*3,b+8+nv*12).reshape(-1,3))
        v,t=bl[b];m=np.frombuffer(d,'<f4',12,p+4);M=m[:9].reshape(3,3)
        out.append((v@M+m[9:])[t])
    return np.concatenate(out).astype(float)
def test(tri,c):
    lo,hi=(c[:3],c[3:]) if c[2]>c[5] else (c[3:],c[:3])
    x0,y0=min(c[0],c[3])-R,min(c[1],c[4])-R;nx=int((abs(c[0]-c[3])+2*R)/G)+1;ny=int((abs(c[1]-c[4])+2*R)/G)+1
    a=tri.min(1);b=tri.max(1)
    k=(a[:,0]<x0+nx*G)&(b[:,0]>x0)&(a[:,2]<y0+ny*G)&(b[:,2]>y0)&(a[:,1]<lo[2]+6)&(b[:,1]>hi[2]-6)
    fl={};wall={}
    for q in tri[k]:
        n=np.cross(q[1]-q[0],q[2]-q[0]);L=np.linalg.norm(n)
        if L<1e-9:continue
        if abs(n[1])/L>.64:
            i0,i1=max(0,math.ceil((q[:,0].min()-x0)/G)),min(nx-1,math.floor((q[:,0].max()-x0)/G));j0,j1=max(0,math.ceil((q[:,2].min()-y0)/G)),min(ny-1,math.floor((q[:,2].max()-y0)/G))
            if i1<i0 or j1<j0:continue
            X,Y=np.meshgrid(x0+np.arange(i0,i1+1)*G,y0+np.arange(j0,j1+1)*G,indexing='ij')
            (x1,_,z1),(x2,_,z2),(x3,_,z3)=q;D=(z2-z3)*(x1-x3)+(x3-x2)*(z1-z3)
            if abs(D)<1e-9:continue
            u=((z2-z3)*(X-x3)+(x3-x2)*(Y-z3))/D;v=((z3-z1)*(X-x3)+(x1-x3)*(Y-z3))/D;w=1-u-v;ok=(u>=-1e-4)&(v>=-1e-4)&(w>=-1e-4);H=u*q[0,1]+v*q[1,1]+w*q[2,1]
            for i,j in zip(*np.nonzero(ok)):fl.setdefault((i+i0,j+j0),[]).append(H[i,j])
        else:
            m=int(max(np.linalg.norm(q[1]-q[0]),np.linalg.norm(q[2]-q[0]))/.2)+2
            if m>400:m=400
            s=np.linspace(0,1,m);U,V=np.meshgrid(s,s);o=U+V<=1;P=q[0]+U[o][:,None]*(q[1]-q[0])+V[o][:,None]*(q[2]-q[0])
            I=np.round((P[:,0]-x0)/G).astype(int);J=np.round((P[:,2]-y0)/G).astype(int);o=(I>=0)&(J>=0)&(I<nx)&(J<ny)
            for i,j,h in set(zip(I[o],J[o],np.round(P[o,1],1))):wall.setdefault((i,j),set()).add(h)
    def blocked(c,h):
        return any(h-1.7<w<h-1.0 for w in wall.get(c,()))
    for c2 in list(fl):
        l=sorted(fl[c2]);o=[]
        for h in l:
            if not o or h-o[-1]>.05:o.append(h)
        fl[c2]=[h for h in o if not blocked(c2,h)]
    def near(p):
        best=None
        i0,j0=round((p[0]-x0)/G),round((p[1]-y0)/G)
        for i in range(i0-5,i0+6):
            for j in range(j0-5,j0+6):
                for n,h in enumerate(fl.get((i,j),())):
                    d=math.hypot(i-i0,j-j0)*G+abs(h-p[2])*1.5
                    if d<2.2 and (best is None or d<best[0]):best=(d,(i,j,n))
        return best and best[1]
    s,g=near(lo),near(hi)
    if not s or not g:return 'no floor at '+('low' if not s else 'high')
    def go(s,g,up):
        cost={s:0};q=[(0,s)];prev={}
        while q:
            c,k=heapq.heappop(q)
            if k==g:
                P=[k]
                while k in prev:k=prev[k];P.append(k)
                return c,len(P)*G
            if c>cost[k]:continue
            i,j,n=k;h=fl[i,j][n]
            for a,b in((1,0),(-1,0),(0,1),(0,-1)):
                for m,h2 in enumerate(fl.get((i+a,j+b),())):
                    r=max(0,h-h2);r=round(r,2)
                    if h2-h>3:continue
                    c2=max(c,r);k2=(i+a,j+b,m)
                    if c2<cost.get(k2,9e9):cost[k2]=c2;prev[k2]=k;heapq.heappush(q,(c2,k2))
        return None
    r=go(s,g,1)
    return 'no way' if not r else 'rise %.2f way %.0f'%r
L=[l.rstrip('\n').split('\t') for l in open(led)];L.sort(key=lambda r:int(r[0]));zs=sorted({r[1] for r in L});mem=None
for z in zs[part::parts]:
    tri=load(z)
    for r in L:
        if r[1]==z:
            c=[float(v) for v in r[2:8]]
            try:v=test(tri,c)
            except Exception as e:v=repr(e)
            print(r[0],z,'%.0f,%.0f'%((c[0]+c[3])/2,(c[1]+c[4])/2),'%.1f'%abs(c[2]-c[5]),r[8],'|',v,flush=True)
