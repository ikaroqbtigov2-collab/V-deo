# The street of the page: the blocks of the place around (-118, 150) with today's street props. -> rua_gente.json
import json,math,sys
import numpy as np
import os; H=os.path.dirname(os.path.abspath(__file__))+'/'; R=H+'../../'; OUT=sys.argv[1]
CX,CZ=-118,150
A=np.fromfile(R+'trailer/data/city.bin','<f4').reshape(-1,16)
A=A[(abs(A[:,0]-CX)-A[:,7]/2<150)&(abs(A[:,2]-CZ)-A[:,9]/2<165)]
props=[l.split(',') for l in open(H+'props.txt').read().split('\n') if l.count(',')==5]
props=[(p[0],*map(float,p[1:])) for p in props if abs(float(p[1])-CX)<150 and abs(float(p[3])-CZ)<165]
keep=np.ones(len(A),bool)
for k,x,y,z,yaw,sc in props:
    if k=='tree': continue
    r={'lamp':6.5,'traffic':7,'newsstand':5,'busStop':6,'bench':3.6}.get(k,2)
    near=(np.hypot(A[:,0]-x,A[:,2]-z)<r)&(np.maximum(A[:,7],A[:,9])<11)&(A[:,1]>y+.05)&(A[:,1]-A[:,8]/2<y+22)&(np.minimum(A[:,7],A[:,9])<9)
    keep&=~near
print(len(A),'blocos',(~keep).sum(),'antigos fora')
A=A[keep]
M=json.load(open(R+'capas/material/rua.json'))
def qy(a): return (0,math.sin(a/2),0,math.cos(a/2))
def mul(a,b):
    ax,ay,az,aw=a;bx,by,bz,bw=b
    return (aw*bx+ax*bw+ay*bz-az*by, aw*by-ax*bz+ay*bw+az*bx, aw*bz+ax*by-ay*bx+az*bw, aw*bw-ax*bx-ay*by-az*bz)
def col(c): return int(round(min(max(c[0],0),1)*255))<<16|int(round(min(max(c[1],0),1)*255))<<8|int(round(min(max(c[2],0),1)*255))
rnd=lambda v,n=3:[round(float(x),n) for x in v]
rows=[]
def row(p,q,s,c,kind,mat): rows.append([*rnd(p,2),*rnd(q),*rnd(s,2),c,int(kind),int(mat)])
for a in A: row([a[0]-CX,a[1],a[2]-CZ],a[3:7],a[7:10],col(a[10:13]),a[14],a[15])
for k,x,y,z,yaw,sc in props:
    if k=='tree' or k not in M: continue
    q0=qy(yaw);c,s=math.cos(yaw),math.sin(yaw)
    for b in M[k]:
        px,py,pz=b[:3]
        rgb=b[10:13] if b[10]>=0 else [.23,.27,.25]
        row([x-CX+px*c+pz*s,y+py,z-CZ-px*s+pz*c],mul(q0,b[3:7]),b[7:10],col(rgb),b[14],b[15])
# vehicles: paint = -shade in the colour column
import ast
src=open(R+'capas/kit.py').read(); i=src.index('def car(paint'); j=src.index('# --- characters',i)
ns={'json':json,'np':np,'ROOT':R[:-1]}
exec(src[i:j],ns)
one=ns['car']('ff00fe'); two=ns['car']('00ff01')
def veh(rs,rs2=None):
    out=[]
    for n,b in enumerate(rs):
        b=list(b)
        if rs2 is not None and abs(b[10]-rs2[n][10])>1e-6: c=-round(float(b[10]),3) # painted: the shade
        elif b[10]<0: c=round(float(b[10]),3)
        else: c=col(b[10:13])
        out.append([*rnd(b[:3],2),*rnd(b[3:7]),*rnd(b[7:10],2),c,int(b[14]),int(b[15])])
    return out
V={'car':veh(one,two)}
for k in('van','truck','bus'): V[k]=veh(M[k])
json.dump({'rows':rows,'cars':V},open(OUT+'/cena.json','w'),separators=(',',':'))
print(len(rows),{k:len(v) for k,v in V.items()})
G=json.load(open(H+'groups.json')); W={}
D=json.load(open(R+'trailer/data/car.json'))['detail']; nw=len([l for l in D['wheel'] if '*' not in l[7:] and not l[6].endswith('*')]); ns_=len(V['car'])
# car(): body and doors, four wheels, the steering wheel
steer=len([1 for l in D['steer'] if '*' not in l[7:]]); first=ns_-steer-4*nw
def split(rows,ranges):
    body=[];wheels=[]
    used=set()
    for at,idx,front in ranges:
        wheels.append([*at,front,[[round(r[0]-at[0],2),round(r[1]-at[1],2),round(r[2]-at[2],2),*r[3:]] for r in (rows[i] for i in idx)]]); used|=set(idx)
    return {'body':[r for i,r in enumerate(rows) if i not in used],'wheels':wheels}
W['car']=split(V['car'],[((x,-1.05,z),list(range(first+i*nw,first+(i+1)*nw)),1 if z<0 else 0) for i,(x,z) in enumerate(((2.98,-5.2),(-2.98,-5.2),(2.98,4.9),(-2.98,4.9)))])
for k in('van','truck','bus'):
    g=G[k]; rr=[]
    for name,at in g['groups'].items():
        if 'heel' in name or name[:1]=='w' or 'roda' in name: rr.append((at[:3],[i for i,n in enumerate(g['g']) if n==name],1 if at[2]==min(a[2] for n2,a in g['groups'].items() if 'wheel' in n2) else 0))
    W[k]=split(V[k],rr); print(k,[(w[:4],len(w[4])) for w in W[k]['wheels']])
print('car',[(w[:4],len(w[4])) for w in W['car']['wheels']], W['car']['wheels'][0][4][:2])
json.dump({'rows':rows,'cars':W},open(OUT+'/cena.json','w'),separators=(',',':'))
