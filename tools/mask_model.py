"""The Masked variant's cloth mask, taken out of his exported rig as a model of its own.
  python3 tools/mask_model.py        (reads docs/animacoes/elenco/Mascarado.glb, writes models/mascara/)
Nothing is redrawn: the same corners, normals, picture places and triangles as the accessory "Shiesty Mark Variant"
(mesh 92850082903394, picture 75314902422443). 1 unit = 1 stud, origin at the centre of the head, facing +Z."""
import json, os, struct
import numpy as np

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f'{HERE}/models/mascara'
HEAD = np.array([0, 4.5, 0], '<f4')  # where the exported rig has the centre of its head
b = open(f'{HERE}/docs/animacoes/elenco/Mascarado.glb', 'rb').read()
n = struct.unpack('<I', b[12:16])[0]
g, B = json.loads(b[20:20 + n]), b[28 + n:]


def read(i):
    a = g['accessors'][i]
    v = g['bufferViews'][a['bufferView']]
    t, w = {5126: '<f4', 5123: '<u2', 5125: '<u4'}[a['componentType']], {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']]
    return np.frombuffer(B, t, a['count'] * w, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, w)


p = next(m for m in g['meshes'] if 'Shiesty' in m['name'])['primitives'][0]
P, N, U, I = read(p['attributes']['POSITION']) - HEAD, read(p['attributes']['NORMAL']), read(p['attributes']['TEXCOORD_0']), read(p['indices']).reshape(-1, 3)
pic = g['bufferViews'][g['images'][g['textures'][g['materials'][p['material']]['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]['bufferView']]
pic = B[pic.get('byteOffset', 0):pic.get('byteOffset', 0) + pic['byteLength']]
os.makedirs(OUT, exist_ok=True)

body, views = bytearray(), []
for x, target in ((P.astype('<f4').tobytes(), 34962), (N.tobytes(), 34962), (U.tobytes(), 34962), (I.astype('<u4').tobytes(), 34963), (pic, None)):
    body.extend(b'\0' * (-len(body) % 4))
    views.append(dict(buffer=0, byteOffset=len(body), byteLength=len(x), **({'target': target} if target else {})))
    body.extend(x)
body.extend(b'\0' * (-len(body) % 4))
J = json.dumps(dict(
    asset=dict(version='2.0', generator='mask_model'), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(name='Mascara', mesh=0)],
    meshes=[dict(name='Mascara', primitives=[dict(attributes=dict(POSITION=0, NORMAL=1, TEXCOORD_0=2), indices=3, material=0)])],
    materials=[dict(name='Mascara', doubleSided=True, pbrMetallicRoughness=dict(baseColorTexture=dict(index=0), metallicFactor=0, roughnessFactor=.85))],
    textures=[dict(source=0, sampler=0)], images=[dict(bufferView=4, mimeType='image/png')], samplers=[dict(magFilter=9729, minFilter=9987, wrapS=10497, wrapT=10497)],
    accessors=[dict(bufferView=0, componentType=5126, count=len(P), type='VEC3', min=P.min(0).tolist(), max=P.max(0).tolist()), dict(bufferView=1, componentType=5126, count=len(N), type='VEC3'),
               dict(bufferView=2, componentType=5126, count=len(U), type='VEC2'), dict(bufferView=3, componentType=5125, count=I.size, type='SCALAR')],
    bufferViews=views, buffers=[dict(byteLength=len(body))])).encode()
J += b' ' * (-len(J) % 4)
with open(f'{OUT}/Mascara_Mascarado.glb', 'wb') as o:
    o.write(struct.pack('<III', 0x46546C67, 2, 28 + len(J) + len(body)) + struct.pack('<II', len(J), 0x4E4F534A) + J + struct.pack('<II', len(body), 0x4E4942) + bytes(body))
open(f'{OUT}/mascara.png', 'wb').write(pic)
open(f'{OUT}/mascara.mtl', 'w').write('newmtl Mascara\nKd 1 1 1\nmap_Kd mascara.png\n')
with open(f'{OUT}/Mascara_Mascarado.obj', 'w') as o:
    o.write('mtllib mascara.mtl\no Mascara\nusemtl Mascara\n')
    for k, rows in (('v', P), ('vt', np.stack([U[:, 0], 1 - U[:, 1]], 1)), ('vn', N)):
        o.writelines(f"{k} {' '.join(f'{q:.5f}' for q in r)}\n" for r in rows)
    o.writelines('f ' + ' '.join(f'{i + 1}/{i + 1}/{i + 1}' for i in t) + '\n' for t in I)
print(len(P), 'corners,', len(I), 'triangles')
