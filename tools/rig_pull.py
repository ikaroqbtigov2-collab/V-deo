import json,subprocess,base64,re,sys,os,concurrent.futures as cf
# Reads every mesh and picture that rigs.json names out of the engine, into raw/ (run in the dump dir; RS_CLIENT = the MCP client).
R=json.load(open('rigs.json')); M=set(); T=set()
for r in R:
    for p in r['parts']:
        for m in [p]+p['meshes']:
            if m.get('mesh'): M.add(m['mesh'])
            if m.get('tex'): T.add(m['tex'])
        for d in p['decals']:
            if d['tex']: T.add(d['tex'])
    if r['cloth']: T|=set(r['cloth'].values())
M.add('rbxasset://fonts/head.mesh')
key=lambda u: re.sub(r'\D','',u.split('id=')[-1]) or os.path.basename(u)
MESH='''local e=A:CreateEditableMeshAsync(Content.fromUri("%s"))
local vs=e:GetVertices() local ix={} local col=0
local fs=e:GetFaces() local b=buffer.create(8+#vs*12+#fs*(12+72+36+0)) buffer.writeu32(b,0,#vs) buffer.writeu32(b,4,#fs) local o=8
for i,v in vs do ix[v]=i-1 local p=e:GetPosition(v) buffer.writef32(b,o,p.X) buffer.writef32(b,o+4,p.Y) buffer.writef32(b,o+8,p.Z) o+=12 end
for _,f in fs do
 for _,v in e:GetFaceVertices(f) do buffer.writeu32(b,o,ix[v]) o+=4 end
 for _,u in e:GetFaceUVs(f) do local q=u and u~=0 and e:GetUV(u) or Vector2.zero buffer.writef32(b,o,q.X) buffer.writef32(b,o+4,q.Y) o+=8 end
 for _,n in e:GetFaceNormals(f) do local q=n and n~=0 and e:GetNormal(n) or Vector3.zero buffer.writef32(b,o,q.X) buffer.writef32(b,o+4,q.Y) buffer.writef32(b,o+8,q.Z) o+=12 end
 for _,c in e:GetFaceColors(f) do local ok,q=pcall(e.GetColor,e,c) if ok and q and q~=Color3.new(1,1,1) then col+=1 end end
end local info="col "..col'''
IMG='''local e=A:CreateEditableImageAsync(Content.fromUri("%s")) local z=e.Size local b=e:ReadPixelsBuffer(Vector2.zero,z) local info=z.X.."x"..z.Y'''
def get(kind,u):
    k=key(u); f=f'raw/{kind}_{k}'
    if os.path.exists(f+'.zst'): return k,'cached'
    code='local A=game:GetService("AssetService") local E=game:GetService("EncodingService")\n'+(MESH if kind=='m' else IMG)%u+'\nreturn info.."|"..buffer.len(b).."|"..buffer.tostring(E:Base64Encode(E:CompressBuffer(b,Enum.CompressionAlgorithm.Zstd,3)))'
    open(f'raw/_{kind}{k}.luau','w').write(code)
    r=subprocess.run(['python3',os.environ['RS_CLIENT'],'luau',f'raw/_{kind}{k}.luau','60'],capture_output=True,text=True)
    try: info,n,d=json.loads(r.stdout)['returned'][0].split('|')
    except Exception: return k,'ERR '+(r.stdout+r.stderr)[:300]
    raw=base64.b64decode(d); open(f+'.zst','wb').write(raw); open(f+'.txt','w').write(info+'|'+n); return k,info,n,len(raw)
with cf.ThreadPoolExecutor(3) as ex:
    for x in ex.map(lambda a:get(*a),[('m',u) for u in sorted(M)]+[('t',u) for u in sorted(T)]): print(*x)
