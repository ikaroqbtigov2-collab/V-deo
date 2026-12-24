# the tower that is hit in the first take: whole, torn, and the pieces that fly
import numpy as np
src=open('prep.py').read(); top=src[:src.index('# --- the same city')].replace("full.tofile('data/city.bin')","None"); exec(top); s=src.index('def noise'); exec(src[s:src.index('out=[]; rub=[]')])
T='Block_1_0/Tower_-1_1'; isT=own==T; k=keep&~isT; pack(P,Q,S_,col,np.zeros(len(P)),A['k'],mat)[k].tofile('data/city.bin')
ix=np.nonzero(isT)[0]; pack(P,Q,S_,col,np.zeros(len(P)),A['k'],mat)[ix].tofile('data/towerA.bin'); print('tower',len(ix),(P[ix]-S_[ix]/2).min(0),(P[ix]+S_[ix]/2).max(0))
hit=np.array([146.,41.,84.]); out=[]; bits=[]
for i in ix:
    p,s=P[i],S_[i]; near=np.maximum(np.abs(hit-p)-s/2,0); 
    if np.linalg.norm(near)>22 or an[i]>.01: out.append(np.r_[p,Q[i],s,col[i],0,A['k'][i],mat[i]]); continue
    n=np.maximum(1,np.round(s/2.2)).astype(int); n=np.where(s<3.2,1,n); n=np.minimum(n,60); G=(np.stack(np.meshgrid(*[(np.arange(a)+.5)/a-.5 for a in n],indexing='ij'),-1).reshape(-1,3))*s+p; u=s/n
    d=np.linalg.norm((G-hit)*[.75,1,1],axis=1)-13+(noise(G,5.)-.5)*9; gone=d<0
    if mat[i]==1: gone|=(d<16)&(rng.random(len(G))>.25+d/22)
    a=int(np.argmax(n)); order=np.lexsort([G[:,a]]+[G[:,q] for q in range(3) if q!=a]); run=None
    def flush(r): sz=u.copy(); sz[a]=abs(G[r[1]][a]-G[r[0]][a])+u[a]; out.append(np.r_[(G[r[0]]+G[r[1]])/2,Q[i],sz,col[i]*(1-.45*np.clip(1-r[2]/14,0,1)),np.clip(.8-r[2]/14,0,.8),0,mat[i]])
    for q in order:
        if gone[q]:
            if run: flush(run); run=None
            bits.append(np.r_[G[q],Q[i],u*.96,col[i],0,0,mat[i]]); continue
        far=d[q]>14
        if run and far and run[3] and abs(abs(G[q][a]-G[run[1]][a])-u[a])<1e-3 and all(abs(G[q][z]-G[run[1]][z])<1e-3 for z in range(3) if z!=a): run=(run[0],q,min(run[2],d[q]),True)
        else:
            if run: flush(run)
            run=(q,q,d[q],far)
    if run: flush(run)
np.array(out).astype('<f4').tofile('data/towerB.bin'); np.array(bits).astype('<f4').tofile('data/bits.bin'); print('torn',len(out),'bits',len(bits))
