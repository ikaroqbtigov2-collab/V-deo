"""Characters of the game -> one rigged .glb each, to animate outside (Blender and others).
  python3 tools/rig_export.py <dump dir> <out dir>
The dump dir holds rigs.json (parts, joints, clothes) and raw/ (meshes and pictures read from the engine).
A character: an armature of the six R6 bones, at the pivots the game's own joints turn round, and one mesh per piece
(Body, then each accessory), every vertex tied to one bone. 1 unit = 1 stud, feet on the ground, facing +Z (Blender: -Y)."""
import io, json, os, re, struct, sys
import numpy as np
import zstandard
from PIL import Image

D, OUT = sys.argv[1], sys.argv[2]
NAMES = dict(Flare='Fulgor', Colorado='El_Colorado', Magnet='Ima', MagnetCharlie='Ima_Charlie', PimFlare='Fulgor_Pim', MysticBe='Mystic_Be', Tyrant='Calvo',
             Butcher='Prisioneiro', Comet='Mascarado', Ember='Invasor', Sinister='Sinister', PrisonBean='Prisioneiro_Prison_Bean_Hair', Unbreakable='Unbreakable', WebMan='Web_Man', WebManMiles='Web_Man_Miles')
LIMBS = ['Torso', 'Head', 'Right Arm', 'Left Arm', 'Right Leg', 'Left Leg']
JOINT = {'Torso': 'RootJoint', 'Head': 'Neck', 'Right Arm': 'Right Shoulder', 'Left Arm': 'Left Shoulder', 'Right Leg': 'Right Hip', 'Left Leg': 'Left Hip'}
TURN = np.diag([-1., 1., -1.])  # the engine's characters face -Z
# The R6 clothes template, 585 x 559: x, y, w, h of each face, and the picture's right and down as directions of the limb.
FACES = {'F': ((0, 0, -1), (-1, 0, 0), (0, -1, 0)), 'B': ((0, 0, 1), (1, 0, 0), (0, -1, 0)), 'R': ((1, 0, 0), (0, 0, -1), (0, -1, 0)),
         'L': ((-1, 0, 0), (0, 0, 1), (0, -1, 0)), 'U': ((0, 1, 0), (-1, 0, 0), (0, 0, -1)), 'D': ((0, -1, 0), (-1, 0, 0), (0, 0, 1))}
TORSO = {'F': (231, 74, 128, 128), 'R': (165, 74, 64, 128), 'L': (361, 74, 64, 128), 'B': (427, 74, 128, 128), 'U': (231, 8, 128, 64), 'D': (231, 204, 128, 64)}
RIGHT = {'L': (19, 355, 64, 128), 'B': (85, 355, 64, 128), 'R': (151, 355, 64, 128), 'F': (217, 355, 64, 128), 'U': (217, 289, 64, 64), 'D': (217, 485, 64, 64)}
LEFT = {'F': (308, 355, 64, 128), 'L': (374, 355, 64, 128), 'B': (440, 355, 64, 128), 'R': (506, 355, 64, 128), 'U': (308, 289, 64, 64), 'D': (308, 485, 64, 64)}


def key(u):
    return re.sub(r'\D', '', u.split('id=')[-1]) or os.path.basename(u)


def raw(kind, u):
    n = int(open(f'{D}/raw/{kind}_{key(u)}.txt').read().split('|')[1])
    return zstandard.ZstdDecompressor().decompress(open(f'{D}/raw/{kind}_{key(u)}.zst', 'rb').read(), max_output_size=n)


def picture(u):
    own = f'{D}/own/{key(u)}.png'  # the full-size picture, where we have it (the engine hands out half size)
    if os.path.exists(own):
        return Image.open(own).convert('RGBA')
    w, h = map(int, open(f'{D}/raw/t_{key(u)}.txt').read().split('|')[0].split('x'))
    return Image.frombytes('RGBA', (w, h), raw('t', u))


def mesh(u):
    b = raw('m', u)
    nv, nf = struct.unpack_from('<II', b)
    P = np.frombuffer(b, '<f4', nv * 3, 8).reshape(-1, 3).astype(float)
    F = np.frombuffer(b, np.dtype([('v', '<u4', 3), ('u', '<f4', (3, 2)), ('n', '<f4', (3, 3))]), nf, 8 + nv * 12)
    return P[F['v'].reshape(-1)], F['u'].reshape(-1, 2).astype(float), F['n'].reshape(-1, 3).astype(float)  # three corners a triangle


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def frame(c):
    return np.array(c[:3], float), np.array(c[3:], float).reshape(3, 3)


def over(color, pic):
    base = Image.new('RGBA', pic.size, rgb(color) + (255,))
    base.alpha_composite(pic)
    return base.convert('RGB')


def body(rig, parts):
    """The six blocks with the clothes painted on: one atlas, the shirt's template above and the trousers' below."""
    k, W, H = 2, 585, 559
    atlas = Image.new('RGB', (W * k, 2 * H * k))
    P, U, N, B = [], [], [], []
    shirt, pants = ((picture(rig['cloth'][c]).resize((W * k, H * k), Image.LANCZOS) if rig['cloth'] and rig['cloth'].get(c) else None) for c in ('shirt', 'pants'))
    for name in LIMBS:
        p = parts[name]
        if p['tr'] >= 1 or name == 'Head':
            continue
        cells = TORSO if name == 'Torso' else RIGHT if 'Right' in name else LEFT
        leg = 'Leg' in name
        pos, rot = frame(p['cf'])
        half = np.array(p['size']) / 2
        for f, (x, y, w, h) in cells.items():
            box = (x * k, y * k, (x + w) * k, (y + h) * k)
            cell = Image.new('RGBA', (w * k, h * k), rgb(p['color']) + (255,))
            for layer in ([pants] if leg else [pants, shirt] if name == 'Torso' else [shirt]):
                if layer:
                    cell.alpha_composite(layer.crop(box))
            cell = cell.convert('RGB')
            top = y * k + (H * k if leg else 0)
            atlas.paste(cell.resize((w * k + 4, h * k + 4)), (x * k - 2, top - 2))  # a rim, so nothing bleeds in at the edges
            atlas.paste(cell, (x * k, top))
            n, r, d = (np.array(v, float) for v in FACES[f])
            q = [(n + sx * r + sy * d) * half for sx, sy in ((-1, -1), (-1, 1), (1, 1), (1, -1))]
            t = [((x + (sx + 1) / 2 * w) / W, (top / k + (sy + 1) / 2 * h) / (2 * H)) for sx, sy in ((-1, -1), (-1, 1), (1, 1), (1, -1))]
            order = [0, 1, 2, 0, 2, 3]
            if np.dot(np.cross(q[1] - q[0], q[2] - q[0]), n) < 0:
                order = [0, 2, 1, 0, 3, 2]
            for i in order:
                P.append(rot @ q[i] + pos); U.append(t[i]); N.append(rot @ n); B.append(LIMBS.index(name))
    return (np.array(P), np.array(U), np.array(N), np.array(B), atlas) if P else None


def shown(p):
    """A part drawn with a mesh: corners in the character's space and the picture."""
    m = p if p.get('mesh') else next((m for m in p['meshes'] if m.get('mesh') or m['type'] == 'Head'), None)
    if m is None or p['tr'] >= 1:
        return None
    P, U, N = mesh(m['mesh'] if m.get('mesh') else 'rbxasset://fonts/head.mesh')
    if m is p:  # a MeshPart is stretched to its size
        lo, hi = P.min(0), P.max(0)
        s, off = np.array(p['size']) / (hi - lo), -(lo + hi) / 2 * np.array(p['size']) / (hi - lo)
    elif m.get('mesh'):
        s, off = np.array(m['scale']), np.array(m['offset'])
    else:  # the round head: its file is drawn for a scale of 1.25 on a part one stud tall
        worn = any(q['pclass'] == 'Accessory' for q in RIG['parts'])
        s = np.array(m['scale']) / 1.25 * p['size'][1] * (.985 if worn else 1)  # a face made to its exact size must win over it
        off = np.array(m['offset'])
    pos, rot = frame(p['cf'])
    P = (P * s + off) @ rot.T + pos
    N = (N / s) @ rot.T
    if np.prod(s) < 0:
        raise SystemExit('a mirrored mesh')
    pic = over(p['color'], picture(m['tex'])) if m.get('tex') else Image.new('RGB', (8, 8), rgb(p['color']))
    face = next((d for d in p['decals'] if d['tex']), None)
    if face and not m.get('tex'):
        pic = over(p['color'], picture(face['tex']).resize((512, 512), Image.LANCZOS))
    return P, U, N, pic


def write(path, rig, pieces, pivots):
    B, views, acc = bytearray(), [], []

    def view(x, target=None):
        B.extend(b'\0' * (-len(B) % 4))
        views.append(dict(buffer=0, byteOffset=len(B), byteLength=len(x), **({'target': target} if target else {})))
        B.extend(x)
        return len(views) - 1

    def put(a, ct, ty, target=None, **k):
        acc.append(dict(bufferView=view(a.tobytes(), target), componentType=ct, count=a.size if ty == 'SCALAR' else len(a), type=ty, **k))
        return len(acc) - 1

    bones = ['HumanoidRootPart'] + LIMBS
    at = {'HumanoidRootPart': pivots['Torso'], **pivots}
    up = lambda b: None if b == 'HumanoidRootPart' else 'HumanoidRootPart' if b == 'Torso' else 'Torso'
    nodes = [dict(name=b, translation=(at[b] - (at[up(b)] if up(b) else 0)).tolist()) for b in bones]
    for i, b in enumerate(bones):
        kids = [j for j, c in enumerate(bones) if up(c) == b]
        if kids:
            nodes[i]['children'] = kids
    ibm = np.tile(np.eye(4), (7, 1, 1))
    for i, b in enumerate(bones):
        ibm[i, 3, :3] = -at[b]  # column-major
    skin = dict(name='R6', joints=list(range(7)), skeleton=0, inverseBindMatrices=put(ibm.astype('<f4'), 5126, 'MAT4'))
    meshes, mats, texs, imgs, seen = [], [], [], [], {}
    for name, P, U, N, bone, pic in pieces:
        N = N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        rows = np.concatenate([P.round(5), U.round(6), N.round(3), bone[:, None]], 1).astype('<f4')
        rows, idx = np.unique(rows, axis=0, return_inverse=True)
        p = rows[:, :3].copy()
        j, w = np.zeros((len(p), 4), '<u1'), np.zeros((len(p), 4), '<f4')
        j[:, 0], w[:, 0] = rows[:, 8] + 1, 1
        n = rows[:, 5:8] / np.maximum(np.linalg.norm(rows[:, 5:8], axis=1, keepdims=True), 1e-9)
        at_ = dict(POSITION=put(p, 5126, 'VEC3', 34962, min=p.min(0).tolist(), max=p.max(0).tolist()), NORMAL=put(n.astype('<f4'), 5126, 'VEC3', 34962),
                   TEXCOORD_0=put(rows[:, 3:5].copy(), 5126, 'VEC2', 34962), JOINTS_0=put(j, 5121, 'VEC4', 34962), WEIGHTS_0=put(w, 5126, 'VEC4', 34962))
        f = io.BytesIO(); pic.save(f, 'PNG', optimize=True)
        if f.getvalue() not in seen:
            seen[f.getvalue()] = len(imgs)
            imgs.append(dict(bufferView=view(f.getvalue()), mimeType='image/png', name=name))
            texs.append(dict(source=len(imgs) - 1, sampler=0))
            mats.append(dict(name=name, doubleSided=True, pbrMetallicRoughness=dict(baseColorTexture=dict(index=len(imgs) - 1), metallicFactor=0, roughnessFactor=.85)))
        meshes.append(dict(name=name, primitives=[dict(attributes=at_, indices=put(idx.astype('<u4').ravel(), 5125, 'SCALAR', 34963), material=seen[f.getvalue()])]))
        nodes.append(dict(name=name, mesh=len(meshes) - 1, skin=0))
    nodes.append(dict(name=rig, children=[0] + list(range(7, len(nodes)))))
    B.extend(b'\0' * (-len(B) % 4))
    J = json.dumps(dict(asset=dict(version='2.0', generator='rig_export'), scene=0, scenes=[dict(nodes=[len(nodes) - 1])], nodes=nodes, meshes=meshes, skins=[skin],
                        materials=mats, textures=texs, images=imgs, samplers=[dict(magFilter=9729, minFilter=9987, wrapS=10497, wrapT=10497)], accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(B))])).encode()
    J += b' ' * (-len(J) % 4)
    with open(path, 'wb') as o:
        o.write(struct.pack('<III', 0x46546C67, 2, 28 + len(J) + len(B)) + struct.pack('<II', len(J), 0x4E4F534A) + J + struct.pack('<II', len(B), 0x4E4942) + bytes(B))


os.makedirs(OUT, exist_ok=True)
for rig in json.load(open(f'{D}/rigs.json')):
    RIG = rig
    parts = {p['name']: p for p in rig['parts'] if p['pclass'] == 'Model'}
    piv = {}
    for limb, j in JOINT.items():
        m = next(x for x in rig['joints'] if x['name'] == j)
        pos, rot = frame(parts[m['a'].split('.')[-1]]['cf'])
        piv[limb] = pos + rot @ np.array(m['c0'][:3])
    # An accessory belongs to the limb it is welded to; a costume mesh likewise.
    holder = {}
    for j in rig['joints']:
        if j['class'] != 'Motor6D' and j.get('a') and j.get('b'):
            for one, two in ((j['a'], j['b']), (j['b'], j['a'])):
                if two.split('.')[-1] in LIMBS and one.split('.')[-1] not in LIMBS:
                    holder[one] = two.split('.')[-1]
    pieces, tris = [], 0
    b = body(rig, parts)
    if b:
        pieces.append(('Corpo', *b))
    for p in rig['parts']:
        s = shown(p)
        if s:
            own = p['pclass'] == 'Model'
            bone = p['name'] if p['name'] in LIMBS else holder.get(p['path'])
            if bone is None:
                raise SystemExit(f"{rig['name']}: {p['path']} is tied to nothing")
            label = ('Cabeca' if p['name'] == 'Head' else p['name']) if own else 'Item ' + re.sub(r'^Accessory \((.*)\)$', r'\1', p['parent'].strip()).strip()
            pieces.append((label, s[0], s[1], s[2], np.full(len(s[0]), LIMBS.index(bone)), s[3]))
    floor = min(parts[l]['cf'][1] - parts[l]['size'][1] / 2 for l in ('Right Leg', 'Left Leg'))
    base = np.array([parts['Torso']['cf'][0], floor, parts['Torso']['cf'][2]])
    face = frame(parts['Torso']['cf'])[1]  # a rig that was left turned comes out straight
    go = TURN @ face.T
    pieces = [(n, (P - base) @ go.T, U, N @ go.T, k, pic) for n, P, U, N, k, pic in pieces]
    piv = {k: go @ (v - base) for k, v in piv.items()}
    name = NAMES[rig['name']]
    write(f'{OUT}/{name}.glb', name, pieces, piv)
    allp = np.concatenate([p[1] for p in pieces])
    print(f"{name}: {len(pieces)} peças, {len(allp) // 3} triângulos, {os.path.getsize(f'{OUT}/{name}.glb') // 1024} KB, {[(n, LIMBS[k[0]], pic.size) for n, _, _, _, k, pic in pieces if n != 'Corpo']}, altura {allp[:, 1].min():.2f}..{allp[:, 1].max():.2f}, pivôs {[v.round(2).tolist() for v in piv.values()]}")
