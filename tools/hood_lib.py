import numpy as np, struct
from PIL import Image
raw=open(__file__.rsplit('/',2)[0]+'/art/fx/src/hood_mesh.bin','rb').read(); nv,nf=struct.unpack('<II',raw[:8]); o=8
V=np.frombuffer(raw,'<f4',nv*3,o).reshape(-1,3); o+=nv*12
F=np.frombuffer(raw,np.dtype([('i','<u4',3),('uv','<f4',(3,2)),('n','<f4',(3,3))]),nf,o)
P=V[F['i']]; UV=F['uv']; N=F['n']
def raster(xy,attrs,W,H,z=None):
    "xy (nf,3,2) pixel coords; attrs (nf,3,k) -> image k, mask"
    k=attrs.shape[2]; out=np.zeros((H,W,k),np.float32); m=np.zeros((H,W),bool); zb=np.full((H,W),1e9,np.float32)
    for t in range(len(xy)):
        a,b,c=xy[t]; x0,y0=np.floor(xy[t].min(0)).astype(int); x1,y1=np.ceil(xy[t].max(0)).astype(int)
        x0,y0=max(x0,0),max(y0,0); x1,y1=min(x1,W-1),min(y1,H-1)
        if x1<x0 or y1<y0: continue
        X,Y=np.meshgrid(np.arange(x0,x1+1)+.5,np.arange(y0,y1+1)+.5)
        d=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
        if abs(d)<1e-9: continue
        u=((b[1]-c[1])*(X-c[0])+(c[0]-b[0])*(Y-c[1]))/d; v=((c[1]-a[1])*(X-c[0])+(a[0]-c[0])*(Y-c[1]))/d; w=1-u-v
        e=-0.02; ok=(u>=e)&(v>=e)&(w>=e)
        if z is not None:
            zz=u*z[t,0]+v*z[t,1]+w*z[t,2]; ok&=zz<zb[y0:y1+1,x0:x1+1]
            zb[y0:y1+1,x0:x1+1][ok]=zz[ok]
        val=u[...,None]*attrs[t,0]+v[...,None]*attrs[t,1]+w[...,None]*attrs[t,2]
        out[y0:y1+1,x0:x1+1][ok]=val[ok]; m[y0:y1+1,x0:x1+1][ok]=True
    return out,m
def view(tex,yaw,pitch=8,S=420):
    a,b=np.radians(yaw),np.radians(pitch)
    R=np.array([[1,0,0],[0,np.cos(b),-np.sin(b)],[0,np.sin(b),np.cos(b)]])@np.array([[np.cos(a),0,np.sin(a)],[0,1,0],[-np.sin(a),0,np.cos(a)]])
    p=P@R.T; n=N@R.T
    xy=np.stack([S/2+p[...,0]*S*.42,S/2-p[...,1]*S*.42],-1)
    A=np.concatenate([UV,n],2)
    o,m=raster(xy,A,S,S,-p[...,2])
    h,w=tex.shape[:2]; ui=np.clip((o[...,0]*w).astype(int),0,w-1); vi=np.clip((o[...,1]*h).astype(int),0,h-1)
    col=tex[vi,ui].astype(float)
    nn=o[...,2:]; nn/=np.linalg.norm(nn,axis=2,keepdims=True)+1e-9
    l=np.clip(nn@np.array([.35,.7,.62]),0,1)*.6+.5
    col=np.clip(col*l[...,None],0,255); col[~m]=(118,132,150); return col.astype(np.uint8)
