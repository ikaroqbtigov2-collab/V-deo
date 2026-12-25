# The game's own particle pictures: volumes of noise lit from above (smoke, blast, fire) and drawn shapes.
import sys,numpy as np
from scipy import ndimage as nd
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
R,D=200,100
def vol(seed,n=64):
    g=nd.gaussian_filter(np.random.default_rng(seed).standard_normal((n,n,n)),1.05,mode='wrap').astype(np.float32); return g/g.std()/2.2
N1=vol(1); 
yy,xx,zz=np.meshgrid(np.linspace(1,-1,R,dtype=np.float32),np.linspace(-1,1,R,dtype=np.float32),np.linspace(-1,1,D,dtype=np.float32),indexing='ij')
def n3(x,y,z,f,o):
    return nd.map_coordinates(N1,[((y*f+o[0])%64),((x*f+o[1])%64),((z*f+o[2])%64)],order=1,mode='grid-wrap')
def fbm(x,y,z,f,o,oct=4,bill=False):
    s=0;a=1;t=0
    for k in range(oct):
        n=n3(x,y,z,f,(o[0]*1.7**k+k*11,o[1]*1.7**k+k*5,o[2]*1.7**k+k*23)); n=(1-2*np.abs(n)) if bill else n
        s=s+a*n; t+=a; a*=.52; f*=2.07
    return s/t
def light(d,k,tilt=.5):
    "shadow of what is above (and a little to the left)"
    sh=np.zeros_like(d); acc=np.zeros(d.shape[1:],np.float32)
    for i in range(1,d.shape[0]):
        acc=acc+d[i-1]; acc=nd.shift(acc,(tilt,0),order=1) if i%1==0 else acc
        sh[i]=acc
    return np.exp(-sh*k)
def march(d,L,ext):
    a=1-np.exp(-d*ext); T=np.cumprod(1-a,axis=2); T=np.concatenate([np.ones_like(T[:,:,:1]),T[:,:,:-1]],2)
    A=1-(1-a).prod(2); C=(L*a*T).sum(2)/np.maximum(A,1e-4); return C,A
def smoke(t):
    rng=np.random.default_rng(4); d=np.zeros_like(xx)-9
    grow=(.62+.38*(1-(1-t)**2.2))*1.28
    for i in range(11):
        v=rng.standard_normal(3); v/=np.linalg.norm(v); r=rng.uniform(.10,.40); c=v*r*grow*(1.0+.45*t); rad=rng.uniform(.26,.42)*grow
        d=np.maximum(d,1-np.sqrt((xx-c[0])**2+(yy-c[1])**2+(zz-c[2])**2)/rad)
    e=fbm(xx,yy,zz,7.5/grow,(3+t*2.2,9,5+t*1.5),4,True)
    d=d*1.0+(e-.25)*(.62+.5*t)-.10-.62*t**1.5
    rad=np.sqrt(xx**2+yy**2); d-=np.clip((rad-.86)/.12,0,None)*2
    d=np.clip(d*4.5,0,1)
    L=.30+.80*light(d,.055*(1-.35*t))
    C,A=march(d,L,.30*(1-.55*t)); return np.clip(C,0,1),A
def blast(t):
    # a ball of fire that bursts, cools into dark folds and is eaten from the inside
    rng=np.random.default_rng(8); d=np.zeros_like(xx)-9
    grow=.40+.66*(1-(1-t)**3)
    for i in range(22):
        h=1-2*(i+.5)/22; a=i*2.39996; q=np.sqrt(1-h*h); v=np.array([np.cos(a)*q,np.sin(a)*q,h]); c=v*rng.uniform(.38,.66)*grow; rad=rng.uniform(.30,.46)*grow
        d=np.maximum(d,1-np.sqrt((xx-c[0])**2+(yy-c[1])**2+(zz-c[2])**2)/rad)
    e=fbm(xx,yy,zz,6.5/grow,(1,t*3,7-t*2),4,True)
    d=d+(e-.2)*(.55+.65*t)-.02-.80*t**1.5
    rad=np.sqrt(xx**2+yy**2); d-=np.clip((rad-.90)/.09,0,None)*2
    s=np.clip(d*5,0,1)
    heat=np.clip(1.25-e*.0-np.clip(d,0,1)*.55-1.05*t+ (e-.3)*-.9,0,1.2)      # hot in the creases
    L=.16+.95*heat+.18*light(s,.05)
    C,A=march(s,L,.42); return np.clip(C,0,1),A
def fire(t):
    # a tongue of flame that climbs, thins and breaks; loops
    o=np.array([-t*9.0,3,4])
    y=(yy+1)/2
    sway=n3(np.zeros_like(xx),y,np.zeros_like(xx),6,(20-t*7,3,3))*.16*y
    x=xx-sway
    w=.58*np.clip((y-.03)/.26,0,1)**.55*np.clip(1-y,0,1)**.75+.015
    rr=np.sqrt(x**2+(zz*1.0)**2)/w
    e=fbm(x*1.5,yy*.62,zz*1.5,6.2,(20-t*13,9,5+t*2),4,True)
    d=(1-rr)*.95+(e-.33)*(.55+1.15*y)-.18*y
    d-=np.clip((np.abs(xx)-.80)/.15,0,None)*3+np.clip((.10-y)/.10,0,1)*.9
    s=np.clip(d*4.2,0,1)
    L=np.clip(.16+1.5*np.clip(d-.06,0,1)**1.1+.22*(1-y)*np.clip(d*3,0,1),0,1.1)
    C,A=march(s,L,.22); return np.clip(C,0,1),A
def cell(a):
    k,i=a; t=i/15
    C,A={'smoke':smoke,'blast':blast,'fire':fire}[k](t if k!='fire' else i/16)
    im=np.dstack([C,A]); return i,nd.zoom(im,(256/R,256/R,1),order=1)
def sheet(k,ex):
    S=np.zeros((1024,1024,2))
    for i,c in ex.map(cell,[(k,i) for i in range(16)]): y,x=divmod(i,4); S[y*256:y*256+256,x*256:x*256+256]=np.clip(c,0,1)
    S[...,0]/=max(np.percentile(S[...,0][S[...,1]>.5],99),.01); save(k,S[...,0],S[...,1])
def save(n,c,a):
    c=np.clip(c,0,1)*255; a=np.clip(a,0,1)*255
    m=a<2; 
    if m.any() and (~m).any(): i=nd.distance_transform_edt(m,return_distances=False,return_indices=True); c=c[tuple(i)]
    Image.fromarray(np.dstack([c,c,c,a]).astype(np.uint8)).save(n+'.png')
def shapes():
    s=512; v=(np.arange(s)+.5)/s*2-1; X,Y=np.meshgrid(v,v); r=np.hypot(X,Y); th=np.arctan2(Y,X)
    # glow: a small core and a long, soft fall
    g=.62*np.exp(-(r/.20)**2)+.38*np.exp(-(r/.42)**2); g*=np.clip((1-r)/.25,0,1); save('glow',np.ones_like(r),g/g.max())
    rg=np.random.default_rng(2)
    def ringnoise(n,sm):
        q=nd.gaussian_filter1d(rg.standard_normal(2048),sm,mode='wrap'); q/=np.abs(q).max(); return np.interp((th/(2*np.pi)+.5)*2048,np.arange(2048),q)
    # shock wave: a sharp front, thin threads dragged behind it, uneven round the circle
    wob=ringnoise(0,60)*.012; e=r-wob; front=np.clip((.93-e)/.012,0,1)*np.exp(-np.clip(.915-e,0,None)/.035)
    th1=ringnoise(1,3); th2=ringnoise(2,9); reach=.10+.20*np.clip(th2*.5+.5,0,1)
    drag=np.clip((.915-e)/.01,0,1)*np.exp(-np.clip(.915-e,0,None)/reach)*np.clip(.30+.75*th1+.3*th2,0,1)*.62
    save('ring',np.clip(.75+.4*front,0,1),np.clip(front*(.82+.18*ringnoise(3,30))+drag,0,1))
    # flash star: uneven, very thin points and a small core
    a=np.zeros_like(r)
    for k,(an,l,w) in enumerate([(8,.98,.030),(97,.86,.026),(183,.90,.028),(271,.97,.030),(42,.52,.022),(139,.60,.022),(222,.48,.020),(318,.58,.022),(68,.34,.02),(200,.36,.02)]):
        c,q=np.cos(np.radians(an)),np.sin(np.radians(an)); u=X*c+Y*q; p=np.abs(-X*q+Y*c); k=np.clip(1-u/l,0,1)
        a=np.maximum(a,np.clip((w*k**1.25-p)/.007+.5,0,1)*(u>0)*np.clip(k*3,0,1))
    a=np.maximum(a,np.exp(-(r/.085)**2)); a=np.clip(a+.30*np.exp(-(r/.20)**2),0,1); save('star',np.ones_like(r),a)
    # broken glass: three splinters with a lit edge
    s=256; v=(np.arange(s)+.5)/s*2-1; X,Y=np.meshgrid(v,v); a=np.zeros((s,s)); c=np.zeros((s,s))
    for tri in ([(-.7,.75),(-.15,-.85),(.12,.35)],[(.2,.7),(.32,-.35),(.75,.15)],[(-.05,.85),(.05,.5),(.35,.8)]):
        T=np.array(tri); 
        u1,u2=T[1]-T[0],T[2]-T[0]
        if u1[0]*u2[1]-u1[1]*u2[0]<0: T=T[::-1]
        ds=[]
        for i in range(3):
            p,q=T[i],T[(i+1)%3]; e=(q-p)/np.linalg.norm(q-p); ds.append((X-p[0])*-e[1]+(Y-p[1])*e[0])
        q=np.min(ds,0); al=np.clip(q/.012+.5,0,1); sh=.55+.25*(X+Y*-.6)*.8; sh=np.where(q<.022,.96,sh); c=np.where(al>a,sh,c); a=np.maximum(a,al*np.where(q<.022,.95,np.clip(.42+.5*(X*.5-Y*.4),.25,.8)))
    save('shard',c,a)
if __name__=='__main__':
    w=sys.argv[1:]
    if 'shapes' in w: shapes()
    with ProcessPoolExecutor(4) as ex:
        for k in w:
            if k!='shapes': sheet(k,ex)
