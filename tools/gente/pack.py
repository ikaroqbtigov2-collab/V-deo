# The recordings of the sim, packed: <name>.json (who, says, cars, lights) and <name>.bin (six blocks a person a frame).
import json,struct,array,sys
import os; S=os.environ.get('OUT','/tmp/gente')+'/'
for n,cz in(('calmo',150),('medo',185),('ossos',170),('curvas',125)):
    dz=cz-150                                      # the street of the page is centred on z = 150
    d=json.load(open(S+n+'.json')); keys=list(d['figs']); ids=[]; modes=[]
    out=array.array('h'); idx=[]; va=[]; cars=[]; lights=[]
    def frame(v,o=0):
        for i in range(6):
            b=v[o+i*7:o+i*7+7]; out.extend([max(-32000,min(32000,round(x*200))) for x in (b[0],b[1],b[2]+dz)]); out.extend(b[3:])
    for f in d['frames']:
        idx.append([len(out),len(f[1])])
        for r in f[1]:
            if r[0] not in ids: ids.append(r[0])
            if r[3] not in modes: modes.append(r[3])
            out.extend([ids.index(r[0]),keys.index(r[1]),r[2],modes.index(r[3]),r[4]]); frame(r,5)
        if f[3]: va.append(len(out)); frame([x for c in f[3] for x in c] if isinstance(f[3][0],list) else f[3])
        else: va.append(-1)
        cars.append([[c[0],c[1],round(c[2]+dz,2),*c[3:]] for c in f[2]]); lights.append((0 if f[4]=='Red' else 1 if f[4]=='Yellow' else 2)*3+(0 if f[5]=='Red' else 1 if f[5]=='Yellow' else 2))
    open(S+'pub/'+n+'.bin','wb').write(out.tobytes())
    json.dump(dict(hz=d['hz'],figs=d['figs'],keys=keys,ids=ids,modes=modes,idx=idx,va=va,cars=cars,lights=lights,kinds=d['cars'],parked=[[p[0],p[1],round(p[2]+dz,2),p[3]] for p in d['parked']],says=d['says']),open(S+'pub/'+n+'.json','w'),separators=(',',':'),ensure_ascii=False)
