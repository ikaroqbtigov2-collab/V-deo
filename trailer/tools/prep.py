# city.bin (44k parts read from the place) -> data/{city,ruin}.bin: 16 floats a block: pos3 quat4 size3 rgb3(sRGB 0..1) soot kind mat
import numpy as np,json
rng=np.random.default_rng(7)
A=np.frombuffer(open('city.bin','rb').read(),np.dtype([('p','<f4',3),('r','<f4',3),('s','<f4',3),('c','u1',3),('t','u1'),('k','u1'),('f','u1'),('o','<u2'),('n','<u2'),('_','<u2')])); N=json.load(open('names.json'))
C0=np.array([125.,0,190.]); nm=np.array([N[i][1:] for i in A['n']]); own=np.array([N[i] for i in A['o']])
P=A['p'].astype(float); S_=A['s'].astype(float); an=np.linalg.norm(A['r'],axis=1); ax=A['r']/np.maximum(an,1e-9)[:,None]; Q=np.c_[ax*np.sin(an/2)[:,None],np.cos(an/2)]
col=A['c']/255.; dist=np.hypot(P[:,0]-C0[0],P[:,2]-C0[2])
mat=np.zeros(len(A)); mat[np.isin(nm,['Curtain','Window','ShopGlass'])|(A['f']&4>0)]=1; low=(P[:,1]+S_[:,1]/2<1.6)&(S_.max(1)>12)&(S_[:,1]<20); mat[low]=2
mat[(A['f']&3>0)]=3; mat[(col[:,1]>col[:,0]*1.12)&(col[:,1]>col[:,2]*1.12)&(mat==0)]=4
keep=(dist<1500)&((dist<520)|(S_.max(1)>5))
def pack(P,Q,S,c,soot,k,m): return np.c_[P,Q,S,c,soot,k,m].astype('<f4')
full=pack(P,Q,S_,col,np.zeros(len(P)),A['k'],mat)[keep]; full.tofile('data/city.bin'); print('intact',len(full))
# --- the same city after the fight -----------------------------------------------------------------------------------
def noise(p,s):  # cheap smooth value noise
    q=p/s; i=np.floor(q); f=q-i; f=f*f*(3-2*f); r=0
    for a in (0,1):
        for b in (0,1):
            for c in (0,1):
                h=np.sin((i[:,0]+a)*127.1+(i[:,1]+b)*311.7+(i[:,2]+c)*74.7)*43758.5453; h-=np.floor(h)
                r=r+h*(f[:,0] if a else 1-f[:,0])*(f[:,1] if b else 1-f[:,1])*(f[:,2] if c else 1-f[:,2])
    return r
out=[]; rub=[]; fires=[]
groups={}
for i in np.nonzero(keep)[0]: groups.setdefault(int(A['o'][i]),[]).append(i)
def field(p,b):  # > 0 stands, < 0 gone; roughly in studs from the break
    n=(noise(p,9.)-.5)*13+(noise(p,3.1)-.5)*6; d=b['top']+b['sx']*(p[:,0]-b['c'][0])+b['sz']*(p[:,2]-b['c'][2])+(noise(p*[1,0,1],23.)-.5)*b['jag']-p[:,1]+n
    for c,r in b['bites']: d=np.minimum(d,np.linalg.norm((p-c)*[1,.8,1],axis=1)-r+n)
    return d
for o,ix in groups.items():
    ix=np.array(ix); lo=(P[ix]-S_[ix]/2).min(0); hi=(P[ix]+S_[ix]/2).max(0); c=(lo+hi)/2; dd=np.hypot(c[0]-C0[0],c[2]-C0[2]); H=hi[1]; name=N[o]
    build=H>25 and '/' in name and (hi-lo)[[0,2]].min()>14 and not name.startswith('Intersections')
    if not build:
        prop=any(t in name for t in ('Lamp','Tree','Bench','Trash','Newsstand','Bus','Sign','Hydrant','Intersections'))
        tilt=None
        if prop and 48<dd<700 and rng.random()<.55:
            a=rng.uniform(.1,1.35)*(1 if rng.random()<.6 else .3); w=rng.uniform(0,6.28); tilt=(np.array([np.cos(w),0,np.sin(w)])*np.sin(a/2)).tolist()+[np.cos(a/2)]
        for i in ix:
            if mat[i]==4 and (dd<60 or rng.random()<.75): continue           # leaves burnt off
            p,q,s=P[i].copy(),Q[i].copy(),S_[i]; ck=col[i]*(.35 if mat[i]==4 else .62); so=.55
            if mat[i]==2: ck=col[i]*.72; so=.25
            if tilt:
                v=np.array(tilt[:3]); w=tilt[3]; piv=np.array([c[0],lo[1],c[2]]); d=p-piv; d=d+2*np.cross(v,np.cross(v,d)+w*d); p=piv+d; q=np.r_[w*q[:3]+q[3]*v+np.cross(v,q[:3]),w*q[3]-v@q[:3]]
            out.append(np.r_[p,q,s,ck,so,A['k'][i],0 if mat[i]==3 else mat[i]])
        continue
    near=dd<330; b=dict(c=c); r=rng.random()
    f=rng.uniform(.34,.8) if r<.62 else rng.uniform(.8,1.02)
    if 'Prefeitura' in name: f=.72
    if 'TwinTowerWes' in name: f=.52
    if 'TwinTowerEas' in name: f=.86
    if 'Tower_S1' in name and dd<190: f=.6
    b['top']=H*f; b['sx'],b['sz']=rng.normal(0,.35,2) if f<.98 else (0,0); b['jag']=26 if f<.98 else 0
    if f>=.98: b['top']=H+60
    w=hi-lo; b['bites']=[]
    for _ in range(rng.integers(2,5) if H>60 else rng.integers(1,3)):
        side=rng.integers(4); q=np.array([rng.uniform(lo[0],hi[0]),rng.uniform(.08,.95)*min(H,b['top']),rng.uniform(lo[2],hi[2])]); 
        if side<2: q[0]=lo[0] if side else hi[0]
        else: q[2]=lo[2] if side==2 else hi[2]
        b['bites'].append((q,rng.uniform(.18,.42)*min(w[0],w[2])+rng.uniform(4,12)))
    cell=3.4 if dd<260 else 5.5 if dd<480 else 11
    for i in ix:
        p,s=P[i],S_[i]; g=np.stack(np.meshgrid(*[[-.5,0,.5]]*3),-1).reshape(-1,3)*s+p; d=field(g,b)
        if an[i]>.01: 
            if d[13]>0: out.append(np.r_[p,Q[i],s,col[i]*.7,.4,A['k'][i],mat[i]])
            continue
        glass=mat[i]==1; reach=d.min()
        if d.max()<-16 : continue
        if reach>24 and not (glass and near): 
            out.append(np.r_[p,Q[i],s,col[i]*.78,np.clip(.42-reach/160,.1,.5),A['k'][i],mat[i]]); continue
        cc=cell*(1.25 if glass else 1); n=np.maximum(1,np.round(s/cc)).astype(int); n=np.where(s<cc*1.5,1,n); n=np.minimum(n,40)
        G=(np.stack(np.meshgrid(*[(np.arange(k)+.5)/k-.5 for k in n],indexing='ij'),-1).reshape(-1,3))*s+p; d=field(G,b); u=s/n
        alive=d>0
        if glass: alive&=rng.random(len(G))>np.clip(.9-d/38,.22 if near else .12,.95)
        # join runs along the longest axis again, so whole stretches stay one block
        a=int(np.argmax(n)); order=np.lexsort([G[:,a]]+[G[:,k] for k in range(3) if k!=a]); 
        run=None
        def flush(run):
            q0,q1,dm,_=run; pc=(G[q0]+G[q1])/2; sz=u.copy(); sz[a]=abs(G[q1][a]-G[q0][a])+u[a]; jj=rng.uniform(-.25,.25,3)*(dm<7)*np.where(sz>1.2,1,0)
            so=np.clip(.95-dm/26,.12,.95); out.append(np.r_[pc+jj*.6,Q[i],sz*(1-np.where(sz>1.2,rng.uniform(0,.14,3),0)*(dm<7)),col[i]*(1-.5*so),so,0,mat[i]])
        for q in order:
            if not alive[q]:
                if run: flush(run); run=None
                continue
            band=0 if d[q]<8 else 1 if d[q]<24 else 2
            if run and band==run[3] and band>0 and abs(abs(G[q][a]-G[run[1]][a])-u[a])<1e-3 and all(abs(G[q][k]-G[run[1]][k])<1e-3 for k in range(3) if k!=a): run=(run[0],q,min(run[2],d[q]),band)
            else:
                if run: flush(run)
                run=(q,q,d[q],band)
        if run: flush(run)
    # what fell
    if dd<620:
        pal=col[ix][(mat[ix]==0)]; pal=pal if len(pal) else col[ix]
        lost=(1-min(f,1))*H/60+.6; k=int((260 if dd<230 else 120 if dd<380 else 45)*min(lost,3))
        t=rng.random((k,2)); e=rng.integers(4,size=k); off=np.abs(rng.normal(0,9 if dd<230 else 13,k)); x=np.where(e<2,np.where(e==0,lo[0]-off,hi[0]+off),lo[0]+t[:,0]*w[0]); z=np.where(e<2,lo[2]+t[:,1]*w[2],np.where(e==2,lo[2]-off,hi[2]+off))
        clump=noise(np.c_[x,x*0,z],17.); hgt=np.clip(clump*1.7-.45,0,1.3)*10*np.exp(-(off/11)**2)*min(lost,1.7)
        for j in range(k):
            sz=np.exp(rng.normal(.55,.62))*np.array([1,rng.uniform(.3,.9),rng.uniform(.5,1.4)]); sz=np.minimum(sz,8); y=1+rng.random()*hgt[j]*.42+sz[1]*.25; qq=rng.normal(size=4)*[1,.8,1,1.6]; qq/=np.linalg.norm(qq); v=pal[rng.integers(len(pal))]
            rub.append(np.r_[x[j],y,z[j],qq,sz,v*rng.uniform(.4,.75)+.02,rng.uniform(.25,.8),0,0])
    if H>40:
        for q,r in b['bites'][:2]:
            fires.append([*(q+(c-q)*.12),r*.75,dd])
        if f<.98 and rng.random()<.8: fires.append([c[0],b['top']-3,c[2],min(w[0],w[2])*.42,dd])
rub=np.array(rub); 
# nothing falls on the spot where the last scene is played
g=np.hypot(rub[:,0]-C0[0],rub[:,2]-C0[2]); big=rub[:,7:10].max(1); lim=np.clip(.5+(g-7)*.075,.5,8); f=np.minimum(1,lim/big); rub[:,7:10]*=f[:,None]; rub[:,1]=np.where(f<1,rub[:,1]*np.maximum(f,.35),rub[:,1]); lane=(np.abs(rub[:,0]-C0[0])<11)&(rub[:,2]>C0[2]-2)&(rub[:,2]<C0[2]+150); rub[lane&(rub[:,7:10].max(1)>1.6),7:10]*=.35; rub=rub[(g>7)&~(lane&(rub[:,1]>2.4))]
out=np.array(out); print('ruin',len(out),'rubble',len(rub),'fires',len(fires)); np.r_[out,rub].astype('<f4').tofile('data/ruin.bin')
fires=sorted(fires,key=lambda f:f[4]); json.dump([[round(float(v),1) for v in f] for f in fires],open('data/fires.json','w'))
