from hood_lib import *
from scipy import ndimage as nd
from scipy.spatial import cKDTree
S=1024; rng=np.random.default_rng(5)
src=np.array(Image.open(__file__.rsplit('/',2)[0]+'/art/fx/src/hood_original.png').convert('RGB').resize((S,S),Image.LANCZOS)).astype(float)
xy=UV*S; A=np.concatenate([P,N],2)
o,m=raster(xy,A,S,S); o2,m2=raster(xy[::-1],A[::-1],S,S)
dif=np.abs(o[...,:3]-o2[...,:3]).max(2)*m; print('sobreposto',(dif>.05).mean()/m.mean())
c=UV.mean(1); s0=np.array(Image.open(__file__.rsplit('/',2)[0]+'/art/fx/src/hood_original.png').convert('RGB')); px=s0[np.clip((c[:,1]*512).astype(int),0,511),np.clip((c[:,0]*512).astype(int),0,511)]
red=(px[:,0]>150)&(px[:,1]<60)&(px[:,0]<215)
# the cloth's open edges: edges with one triangle once equal corners are joined (face opening)
rp=P[red]; q=np.round(rp.reshape(-1,3),4); u,inv=np.unique(q,axis=0,return_inverse=True); T=inv.reshape(-1,3)
E={}
nn=np.cross(rp[:,1]-rp[:,0],rp[:,2]-rp[:,0]); nn/=np.linalg.norm(nn,axis=1,keepdims=True)+1e-12
for i,t in enumerate(T):
    for a,b in ((0,1),(1,2),(2,0)): E.setdefault(tuple(sorted((t[a],t[b]))),[]).append(i)
# rim = sharp folds near the front, or open edges
rim=[]
for (a,b),f in E.items():
    sharp=len(f)==1 or (len(f)==2 and nn[f[0]]@nn[f[1]]<.35)
    if sharp and u[a][2]<.1 and u[b][2]<.1:
        for k in np.linspace(0,1,12): rim.append(u[a]*(1-k)+u[b]*k)
rim=np.array(rim); print('borda',len(rim),rim.min(0).round(2) if len(rim) else 0,rim.max(0).round(2) if len(rim) else 0)
p=o[...,:3]; n=o[...,3:]; n/=np.linalg.norm(n,axis=2,keepdims=True)+1e-9
ctr=(q.min(0)+q.max(0))/2; half=(q.max(0)-q.min(0))/2; print(ctr,half)
d=np.full((S,S),9.); d[m]=cKDTree(rim).query(p[m])[0]
r=p-ctr; th=np.arctan2(r[...,0],r[...,2]) # 0 = back, +-pi = front
y=r[...,1]/half[1]
g=np.random.default_rng(21)
hr=np.hypot(r[...,0],r[...,2]); el=np.degrees(np.arctan2(r[...,1]+.12,hr)); az=np.degrees(np.abs(th))   # height angle; 0 back .. 180 front
sideL=r[...,0]<0
crown=np.clip((78-el)/28,0,1)
dark=np.zeros((S,S)); light=np.zeros((S,S))
def streak(img,side,a0,e0,length,slope,bend,wide,k):
    sg=np.sign(length); along=(az-a0)*sg/abs(length)
    mid=e0+slope*along+bend*along**2
    w=wide*(1-.72*np.clip(along,0,1))
    s=np.exp(-((el-mid)/w)**2)*np.clip(along/.06+1,0,1)*np.clip(1-along,0,1)**1.1*(along>-.06)
    img+=np.where(sideL==side,s*k,0)
for side in (False,True):
    for start,sg in ((143,-1),(4,1)):      # from the hem backwards, from the seam forwards
        e=-52
        while e<66:
            L=g.uniform(24,62); up=g.uniform(-13,13)+(e*.12)
            streak(dark,side,start,e,sg*L,up,g.uniform(-6,6),g.uniform(2.6,6.2),g.uniform(.2,.48))
            streak(light,side,start+sg*g.uniform(3,14),e+g.uniform(4.5,7.5),sg*L*.9,up,g.uniform(-6,6),g.uniform(3,6),g.uniform(.05,.14))
            e+=g.uniform(6.5,12)
    for _ in range(9):                      # a few in the middle, short
        streak(dark,side,g.uniform(35,110),g.uniform(-45,45),g.choice([-1,1])*g.uniform(18,40),g.uniform(-12,12),g.uniform(-5,5),g.uniform(2.5,5),g.uniform(.05,.14))
q3=nd.gaussian_filter(np.random.default_rng(3).standard_normal((128,256)),(10,16),mode='wrap'); q3/=np.abs(q3).max()
cloud=nd.map_coordinates(q3,[((el+90)/180*127),(th/(2*np.pi)+.5)*255],order=1,mode='wrap')
v=.98-np.clip(dark,0,.6)*crown+light*crown*.7+cloud*.05*crown
edge=np.clip(1-(d-.075)/.13,0,1)*(d>.075); v-=edge*.16   # shade beside the hem, like the borders of the shirt
v-=.13*np.exp(-(np.abs(p[...,0]-ctr[0])/.085)**2)
v-=.30*np.clip((-y-.62)/.38,0,1)**1.2            # darker down at the neck, as the shirt's borders
inside=np.einsum('ijk,ijk->ij',n,r)<-.05
v=np.where(inside,v*.5,v)                        # the lining
base=np.array([211,34,49.]); deep=np.array([122,14,26.])
t=np.clip((v-.45)/.55,0,1.12)[...,None]; col=deep+(base-deep)*t
out=~inside
# hem around the face: a folded band with a double row of stitches
w=.075
band=out&(d<w); col[band]*=(.90+.14*np.sin(np.clip(d[band]/w,0,1)*np.pi))[:,None]
line=out&(np.abs(d-w)<.008); col[line]*=.52
dash=(np.sin((p[...,0]+p[...,1]*1.0+p[...,2])*150)>-.35)
for k in (.022,.058):
    st=out&(np.abs(d-k)<.0055)&dash; col[st]=np.array([238,88,84.])
# centre seam from the forehead to the neck, with stitches beside it
sx=np.abs(p[...,0]-ctr[0]); up=out&(d>w+.004)&((n[...,1]>-.6))
seam=up&(sx<.0065); col[seam]*=.45
pd=(np.sin((p[...,1]-p[...,2])*120)>-.3)
st=up&(np.abs(sx-.028)<.005)&pd; col[st]=np.array([236,84,82.])
sh=up&(sx<.06)&~seam; col[sh]*=1
# weave, very fine
wv=np.random.default_rng(9).standard_normal((S,S)); wv=nd.gaussian_filter(wv,.7); col*=(1+wv*.018)[...,None]
redmask,_=raster(xy[red],np.ones((red.sum(),3,1)),S,S); redm=redmask[...,0]>.5
res=src.copy(); res[redm]=col[redm]
# bleed the cloth over its border so no black line shows
idx=nd.distance_transform_edt(~redm,return_distances=False,return_indices=True); dist=nd.distance_transform_edt(~redm)
allm=m; bl=(~allm)&(dist<8); res[bl]=res[tuple(i[bl] for i in idx)]
# the antennae: his yellow of the belt, his red
yel=(src[...,1]>150)&(src[...,0]>150); res[yel]=(255,198,10); r2=(src[...,0]>225)&(src[...,1]<60)&~redm; res[r2]=(211,34,49)
res=np.clip(res,0,255).astype(np.uint8); Image.fromarray(res).save('hood_new.png')
Image.fromarray(np.vstack([np.hstack([view(res,y,p,560) for y,p in ((180,8),(140,12),(90,8))]),np.hstack([view(res,y,p,560) for y,p in ((0,8),(30,30),(215,-8))])])).save('v.png')
