"""Web-Man's face painted on the head itself. His rig wears the mask as a loose shell over the front half of the engine's round
head; it stood off the head and left the back bare. The mask's picture is a whole head seen from the side (its right half is the
back, which the shell never used), so: the same round head with its own unfolding (the seam down the back), and the mask's own
picture thrown on it from the middle of the head, the back half through the same map mirrored. The loose mask then goes.
  python3 tools/web_head_texture.py <dump dir of rig_pull.py> <out.png> <out mesh number>    -> raw/m_<number> in the dump dir"""
import json, struct, sys
import numpy as np, zstandard
from PIL import Image
D, OUT, NAME = sys.argv[1:4]
SIZE = 1024


def load(kind, k):
    n = open(f'{D}/raw/{kind}_{k}.txt').read().split('|')
    return n[0], zstandard.ZstdDecompressor().decompress(open(f'{D}/raw/{kind}_{k}.zst', 'rb').read(), max_output_size=int(n[1]))


KIND = np.dtype([('v', '<u4', 3), ('u', '<f4', (3, 2)), ('n', '<f4', (3, 3))])
def mesh(k):
    b = load('m', k)[1]; nv, nf = struct.unpack_from('<II', b)
    return np.frombuffer(b, '<f4', nv * 3, 8).reshape(-1, 3).astype(float), np.frombuffer(b, KIND, nf, 8 + nv * 12).copy()


# the head: u round it (.5 = the nose, the seam at the back), v 0 the crown, 1 the neck
P, F = mesh('head.mesh')
for f in F:
    p = P[f['v']]; r = np.hypot(p[:, 0], p[:, 2]); c = p.mean(0); mid = np.arctan2(c[0], -c[2]) / (2 * np.pi) + .5
    u = np.where(r < 1e-3, mid, np.arctan2(p[:, 0], -p[:, 2]) / (2 * np.pi) + .5); u += np.round(mid - u)
    f['u'] = np.stack([u, np.arctan2(r, p[:, 1]) / np.pi], 1)
out = struct.pack('<II', len(P), len(F)) + P.astype('<f4').tobytes() + F.tobytes()
open(f'{D}/raw/m_{NAME}.zst', 'wb').write(zstandard.ZstdCompressor().compress(out)); open(f'{D}/raw/m_{NAME}.txt', 'w').write(f'col 0|{len(out)}')

# the mask, in the head's space
rig = json.load(open(f'{D}/rigs.json'))[0]; part = lambda end: next(p for p in rig['parts'] if p['path'].endswith(end))
head, worn = part('.Head'), part('.Handle'); m = worn['meshes'][0]; digits = lambda s: ''.join(c for c in s if c.isdigit())
at = lambda c: (np.array(c[:3], float), np.array(c[3:], float).reshape(3, 3))
(hp, hr), (wp, wr) = at(head['cf']), at(worn['cf'])
Q, G = mesh(digits(m['mesh'])); Q = ((Q * m['scale'] + m['offset']) @ wr.T + wp - hp) @ hr
size, raw = load('t', digits(m['tex'])); w, h = map(int, size.split('x')); art = np.frombuffer(raw, np.uint8).reshape(h, w, 4)[..., :3].astype(float)

u, v = np.meshgrid((np.arange(SIZE) + .5) / SIZE, (np.arange(SIZE) + .5) / SIZE)
a, t = (u - .5) * 2 * np.pi, v * np.pi
ray = np.stack([np.abs(np.sin(t) * np.sin(a)), np.cos(t), -np.abs(np.sin(t) * np.cos(a))], -1)  # one quarter holds it all
back = np.cos(a) < 0
UV, hit = np.zeros((SIZE, SIZE, 2)), np.zeros((SIZE, SIZE), bool)
for f in G:
    A = Q[f['v']]
    if abs(np.linalg.det(A)) < 1e-9 or A[:, 0].min() < -.02:
        continue
    k = ray @ np.linalg.inv(A); s = k.sum(-1); q = (k >= -2e-4).all(-1) & (s > 0) & ~hit
    UV[q] = (k[q] / s[q][:, None]) @ f['u']; hit |= q
V = Q[G['v'].reshape(-1)]; W = G['u'].reshape(-1, 2); pol = np.arctan2(np.hypot(V[:, 0], V[:, 2]), V[:, 1]); ear = (np.abs(V[:, 2]) < .03) & (V[:, 0] > -.01)
o = np.argsort(pol[ear]); line = pol[ear][o]; mid = UV[SIZE // 2 - 80:SIZE // 2 + 80, 3 * SIZE // 4 - 1, 0].mean()  # over the ear, crown to chin: where the picture turns over
q = SIZE // 4
for row in range(SIZE):  # the shell has a notch over the ear: from its edge straight to that line; the other three quarters are the same one turned over
    at_ear = np.array([mid, np.interp(t[row, 0], line, W[ear][o][:, 1])]); known = np.where(hit[row, 2 * q:3 * q])[0]
    n = np.arange(q); col = UV[row, 2 * q:3 * q].copy()
    if len(known) > (0 if row < q else q * .9):
        for c in (0, 1):
            col[:, c] = np.interp(n, np.append(known, q), np.append(col[known, c], at_ear[c]))
    elif row > q:
        col = UV[row - 1, 2 * q:3 * q].copy()  # under the chin the shell ends; that part sits in the neck
    else:
        col[:] = at_ear
    UV[row] = np.concatenate([col, col[::-1], col, col[::-1]])
x = np.where(back, 2 * mid - UV[..., 0], UV[..., 0]) * w - .5; y = UV[..., 1] * h - .5
x, y = np.clip(x, 0, w - 1.001), np.clip(y, 0, h - 1.001); i, j = x.astype(int), y.astype(int); fx, fy = (x - i)[..., None], (y - j)[..., None]
img = (art[j, i] * (1 - fx) + art[j, i + 1] * fx) * (1 - fy) + (art[j + 1, i] * (1 - fx) + art[j + 1, i + 1] * fx) * fy
Image.fromarray(img.clip(0, 255).astype(np.uint8)).save(OUT, optimize=True)
print(f'ear at {mid:.3f}, covered {hit.mean():.2f}, back reaches x {x[back].max():.0f} of {w}')
