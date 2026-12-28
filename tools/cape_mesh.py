"""Models the mantle of the Magnet (vest, cowl and cape) from nothing but the sums below, with bones for the cape.
Torso space: 1 unit = 1 stud, up = +y, back = +z, the torso is the block 2 x 2 x 1 at the origin.
Usage: python3 tools/cape_mesh.py   ->  models/cape.bin (read by builders/cape.luau) and the net in Shared/Combat/CapeNet"""
import struct
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
COLS, ROWS, PINNED = 5, 7, 2
# the net the game moves, row by row: height, half width, depth in the middle, depth at the edge. The first rows are sewn on.
SHAPE = np.array([[.55, .95, .70, .66], [.1, 1.03, .74, .67], [-.45, 1.17, .82, .68], [-1.05, 1.34, .90, .69], [-1.65, 1.51, 1.0, .70], [-2.25, 1.74, 1.15, .72], [-2.8, 1.92, 1.36, .70]])
smooth = lambda x: (lambda k: k * k * (3 - 2 * k))(np.clip(x, 0, 1))

pos, nor, col, face, bone, weight = [], [], [], [], [], []
def rest(i, j):
    y, w, mid, edge = SHAPE[j]
    u = i / (COLS - 1) * 2 - 1
    return np.array([u * w, y, mid + (edge - mid) * u * u])
def shape(y):  # half width and depths of the hanging cloth at a height
    order = np.argsort(SHAPE[:, 0])
    return [np.interp(y, SHAPE[order, 0], SHAPE[order, k]) for k in (1, 2, 3)]
def tied(p):  # a point of the cloth -> up to four bones (0 = the mantle itself)
    w, _, _ = shape(p[1])
    u = (np.clip(p[0] / w, -1, 1) + 1) / 2 * (COLS - 1)
    v = np.interp(-p[1], -SHAPE[:, 0], np.arange(ROWS))
    i, j = min(int(u), COLS - 2), min(int(v), ROWS - 2)
    a, b, out = u - i, v - j, {}
    for di, dj, k in ((0, 0, (1 - a) * (1 - b)), (1, 0, a * (1 - b)), (0, 1, (1 - a) * b), (1, 1, a * b)):
        n = 0 if j + dj < PINNED else 1 + (j + dj - PINNED) * COLS + i + di
        out[n] = out.get(n, 0) + k
    return out

def normals(P, F):
    N = np.zeros_like(P)
    c = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
    for k in range(3):
        np.add.at(N, F[:, k], c)
    return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
def add(P, F, shade, N=None, cloth=False):
    P, F = np.asarray(P, float), np.asarray(F, int)
    area = np.linalg.norm(np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]), axis=1)
    F = F[area > 1e-7]
    N = normals(P, F) if N is None else N
    base = len(pos)
    for k in range(len(P)):
        pos.append(P[k]); nor.append(N[k]); col.append(shade if np.isscalar(shade) else shade[k])
        t = tied(P[k]) if cloth else {0: 1.}
        bone.append((list(t) + [0] * 4)[:4]); weight.append((list(t.values()) + [0] * 4)[:4])
    face.extend((F + base).tolist())
def sheet(nu, nv, wrap=False):
    F = []
    for j in range(nv - 1):
        for i in range(nu if wrap else nu - 1):
            a, b, c, d = j * nu + i, j * nu + (i + 1) % nu, (j + 1) * nu + i, (j + 1) * nu + (i + 1) % nu
            F += [[a, c, b], [b, c, d]]
    return np.array(F)

# The cape: one sheet with an inside. Folds are born at the shoulders and open towards the hem; three swags hang between.
def cape():
    nu, nv = 37, 24
    u = np.linspace(-1, 1, nu)
    v = np.linspace(0, 1, nv) ** 1.12
    U, V = np.meshgrid(u, v)
    warp = U + .07 * np.sin(4.3 * U + 1.1) + .035 * np.sin(9 * U + .4)  # no two folds alike
    fold = (.5 + .5 * np.cos(2 * np.pi * 2.75 * warp + .5 * np.sin(2.4 * V + U))) ** 1.15
    fold = fold * (.78 + .22 * np.sin(5 * U + 2)) + .12 * V * (.5 + .5 * np.cos(2 * np.pi * 5.1 * warp + 1.7))
    hang = 1 - smooth((np.abs(U) - .5) / .35)
    fold = fold * (1 - hang * (1 - smooth((V - .2) / .32)))  # no folds where the swags hang
    top, end = .86, -2.76 - .06 * fold[-1] + .12 * np.abs(u) ** 3
    Y = top + (end[None, :] - top) * V
    W, mid, edge = shape(Y)
    X = U * W * (1 - .015 * (fold - .5) * V)
    amp = .012 + .2 * smooth((V - .05) / .95) ** .9
    Z = mid + (edge - mid) * U * U - .07 + amp * fold
    for y0, dip, size in ((.40, .34, .06), (.14, .56, .065), (-.16, .74, .06)):
        line = y0 - dip * np.sqrt(np.clip(1 - (np.abs(U) / .86) ** 1.5, 0, 1)) + .12
        Z += size * hang * np.exp(-((Y - line) / .1) ** 2) - size * .25 * hang * np.exp(-((Y - line + .16) / .08) ** 2)
    P = np.stack([X, Y, Z], -1).reshape(-1, 3)
    F = sheet(nu, nv)
    N = normals(P, F)
    F, N = (F, N) if N[:, 2].mean() > 0 else (F[:, ::-1], -N)
    f = fold.reshape(-1)
    light = .62 + .38 * f * smooth(V.reshape(-1) * 3) + .1 * (1 - smooth(V.reshape(-1) * 3))
    add(P, F, np.clip(light, 0, 1), N, True)
    thick = .045
    Q = P - N * thick
    add(Q, F[:, ::-1], .5, -N, True)
    ring = [i for i in range(nu)] + [j * nu + nu - 1 for j in range(1, nv)] + [(nv - 1) * nu + i for i in range(nu - 2, -1, -1)] + [j * nu for j in range(nv - 2, 0, -1)]
    n = len(ring)
    E = np.concatenate([P[ring], Q[ring]])
    G = np.array([t for k in range(n) for t in ([k, (k + 1) % n, k + n], [(k + 1) % n, (k + 1) % n + n, k + n])])
    out = E[:n] - np.array([0, -1, .85])
    M = normals(E, G)
    if (M[:n] * out).sum() < 0:
        G, M = G[:, ::-1], -M
    add(E, G, .8, M, True)

# The cowl: cloth that goes round the neck in three layers, low on the chest, over the shoulders, and onto the cape.
def cowl():
    nu, layers, steps = 48, 3, 5
    t = np.linspace(0, 2 * np.pi, nu, endpoint=False)  # 0 = back
    side, back = np.sin(t), np.cos(t)
    front = smooth((-back - .1) / .9)
    super_ = lambda a, b, p: (a * np.sign(side) * np.abs(side) ** p, b * np.sign(back) * np.abs(back) ** p)
    ix, iz = super_(.62, .53, .85)
    ox, oz = super_(1.09, .67, .55)
    iy = 1.2 - .13 * front + .04 * np.abs(side)
    oy = .8 + .16 * np.abs(side) ** 2 - .42 * front * (1 - np.abs(side)) ** 1.15 - .16 * smooth(back) * (1 - np.abs(side))
    cx, cz = super_(1.03, .635, .6)
    cy = 1.13 + .02 * np.abs(side) - .16 * front * (1 - np.abs(side))
    P, shade = [], []
    for l in range(layers):
        for k in range(steps):
            a = k / (steps - 1)
            s = (l + min(a * 1.18, 1)) / layers
            b = [(1 - s) ** 2, 2 * s * (1 - s), s * s]
            x, y, z = b[0] * ix + b[1] * cx + b[2] * ox, b[0] * iy + b[1] * cy + b[2] * oy, b[0] * iz + b[1] * cz + b[2] * oz
            lift = (.006, .016, .032, .046, .004)[k] + .012 * (layers - 1 - l)  # each layer leaves the one above, swells and tucks under
            r = np.sqrt(x * x + (z * 1.5) ** 2) + 1e-9
            over = b[0] * .9 + b[1] * .7 + b[2] * .15
            P.append(np.stack([x + x / r * lift * (1 - over * .6), y + lift * over, z + z * 1.5 / r * lift * (1 - over * .6)], -1))
            shade.append(np.full(nu, .5 if k in (0, steps - 1) else .9))
    P, shade = np.concatenate(P), np.concatenate(shade)
    F = sheet(nu, layers * steps, True)
    N = normals(P, F)
    if (N * (P - [0, .4, 0])).sum() < 0:
        F, N = F[:, ::-1], -N
    add(P, F, shade, N)
    # the inside of the neck opening and the turned edge below, so no hole shows
    for a, (dx, dy) in ((P[:nu], (.93, -.22)), (P[-nu:], (.95, .02))):
        Q = np.concatenate([a, a * [dx, 1, dx] + [0, dy, 0]])
        G = sheet(nu, 2, True)
        M = normals(Q, G)
        inward = dy < -.1
        if ((M * (Q * [1, 0, 1])).sum() > 0) == inward:
            G, M = G[:, ::-1], -M
        add(Q, G, .4, M)

# The vest: a hard shell with plates of its own.
def vest():
    nu = 40
    t = np.linspace(0, 2 * np.pi, nu, endpoint=False)
    def ring(a, b, y, p=.28):
        s, c = np.sin(t), np.cos(t)
        return np.stack([a * np.sign(s) * np.abs(s) ** p, np.full(nu, y), b * np.sign(c) * np.abs(c) ** p], -1)
    rows = [ring(1.0, .5, 1.05), ring(1.05, .555, .98), ring(1.06, .57, .5), ring(1.045, .56, -.2), ring(1.05, .565, -.56), ring(1.03, .545, -.62), ring(.98, .49, -.62)]
    P, F = np.concatenate(rows), sheet(nu, len(rows), True)
    N = normals(P, F)
    if (N * (P * [1, 0, 1])).sum() < 0:
        F, N = F[:, ::-1], -N
    add(P, F, .62, N)
def plate(points, z=-.565, high=.05, bevel=.06, shade=.95, axis='z', sign=-1):
    """A raised plate on the front (axis z) or a side (axis x) of the vest: outline, bevel, flat top."""
    A = np.array(points, float)
    c = A.mean(0)
    d = A - c
    inner = c + d * (1 - bevel / np.maximum(np.linalg.norm(d, axis=1, keepdims=True), .1))
    n = len(A)
    lay = lambda Q, h: np.array([[q[0], q[1], z + sign * h] if axis == 'z' else [z + sign * h, q[1], q[0]] for q in Q])
    out = np.array([0, 0, sign]) if axis == 'z' else np.array([sign, 0, 0])
    top = np.concatenate([lay(inner, high), lay([c], high)])
    F = np.array([[k, (k + 1) % n, n] for k in range(n)])
    if (np.cross(top[F[0, 1]] - top[F[0, 0]], top[F[0, 2]] - top[F[0, 0]]) * out).sum() < 0:
        F = F[:, ::-1]
    add(top, F, shade, np.tile(out, (n + 1, 1)))
    for k in range(n):  # flat bevels: the edge reads as metal
        m = (k + 1) % n
        Q = np.concatenate([lay([A[k], A[m]], -.03), lay([inner[k], inner[m]], high)])
        G = np.array([[0, 1, 2], [1, 3, 2]])
        w = np.cross(Q[1] - Q[0], Q[2] - Q[0])
        centre = lay([c], 0)[0]
        if (w * (Q.mean(0) - centre)).sum() < 0:
            G, w = G[:, ::-1], -w
        add(Q, G, .55, np.tile((lambda q: q / np.linalg.norm(q))(w / np.linalg.norm(w) * .55 + out), (4, 1)))
def plates():
    for s in (-1, 1):
        plate([(s * .1, .4), (s * .5, .62), (s * .98, .74), (s * .98, .3), (s * .72, .1), (s * .22, .04)])
        plate([(s * .5, .02), (s * .75, .06), (s * .98, .24), (s * .98, -.12), (s * .62, -.2)], high=.035, shade=.85)
        plate([(s * .56, -.27), (s * .98, -.19), (s * .98, -.5), (s * .6, -.55)], high=.035, shade=.85)
        plate([(-.42, .74), (.42, .74), (.42, .28), (.2, .1), (-.2, .1), (-.42, .28)], z=s * 1.055, high=.03, axis='x', sign=s, shade=.85)
        plate([(-.42, .02), (-.2, .02), (.2, .02), (.42, .02), (.42, -.5), (-.42, -.5)], z=s * 1.045, high=.025, axis='x', sign=s, shade=.75)
    plate([(-.17, -.04), (.17, -.04), (.42, -.1), (.52, -.27), (.44, -.55), (-.44, -.55), (-.52, -.27), (-.42, -.1)], high=.045)
    plate([(0, .36), (.1, .2), (0, .04), (-.1, .2)], high=.07, bevel=.03, shade=1.)

cape(); cowl(); vest(); plates()
P, N, F = np.array(pos), np.array(nor), np.array(face)
centre = (P.min(0) + P.max(0)) / 2
net = np.array([rest(i, j) for j in range(ROWS) for i in range(COLS)])
data = struct.pack('<IIfff', len(P), len(F), *centre)
data += (np.round((P - centre) / 4 * 32767)).astype('<i2').tobytes() + np.round(N * 127).astype('i1').tobytes()
data += np.round(np.clip(col, 0, 1) * np.ones(len(P)) * 255).astype('u1').tobytes()
data += np.array(bone).astype('u1').tobytes() + np.round(np.array(weight) * 255).astype('u1').tobytes() + F.astype('<u2').tobytes()
(ROOT / 'models/cape.bin').write_bytes(data)
vec = lambda q: 'Vector3.new({:.4g}, {:.4g}, {:.4g})'.format(*q)
(ROOT / 'game/ReplicatedStorage/Shared/Combat/CapeNet.luau').write_text(f'''--!strict
-- GENERATED by tools/cape_mesh.py together with the mesh: do not edit by hand.
-- The net of points that carries the cape, at rest, in the space of the torso (back = +z), row by row from the top.
return {{
	COLS = {COLS},
	ROWS = {ROWS},
	PINNED = {PINNED}, -- the first rows are sewn under the cowl and have no bone
	CENTRE = {vec(centre)}, -- of the mesh, from the centre of the torso
	REST = {{
''' + ''.join('\t\t' + ', '.join(vec(net[j * COLS + i]) for i in range(COLS)) + ',\n' for j in range(ROWS)) + '\t} :: { Vector3 },\n}\n')
print(len(P), 'pontos', len(F), 'triângulos', 'caixa', P.min(0).round(2), P.max(0).round(2), 'centro', centre.round(3), len(data), 'bytes')
