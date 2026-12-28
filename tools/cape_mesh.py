"""Models the mantle of the Magnet (vest, cowl and cape) from nothing but the sums below, with bones for the cape.
Torso space: 1 unit = 1 stud, up = +y, back = +z, the torso is the block 2 x 2 x 1 at the origin.
Usage: python3 tools/cape_mesh.py          ->  a draft: models/cape.bin and models/CapeNet.luau
       python3 tools/cape_mesh.py --game   ->  the net goes to Shared/Combat/CapeNet too: only together with a new upload,
                                               for the bones of the piece in the game stand where the net says"""
import struct
import sys
from pathlib import Path
import numpy as np
from scipy.interpolate import PchipInterpolator

ROOT = Path(__file__).resolve().parent.parent
COLS, ROWS, PINNED = 5, 7, 2
# the net the game moves, row by row: height, half width, depth in the middle, depth at the edge. The first rows are sewn on.
SHAPE = np.array([[.55, 1.0, .70, .66], [.1, 1.06, .73, .67], [-.45, 1.14, .82, .68], [-1.05, 1.3, .93, .68], [-1.65, 1.5, 1.04, .66], [-2.25, 1.73, 1.17, .62], [-2.8, 2.06, 1.34, .56]])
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

def grid(P, nu, nv, shade, cloth=False, out=None):
    """A sheet of nv rows by nu points, smooth in itself, turned towards `out`."""
    P = np.asarray(P, float).reshape(-1, 3)
    F = sheet(nu, nv)
    N = normals(P, F)
    if (N * (P * 0 + out if np.ndim(out) == 1 else out)).sum() < 0:
        F, N = F[:, ::-1], -N
    add(P, F, shade, N, cloth)
    return P, N
BACK, FRONT = np.array([0., 0, 1]), np.array([0., 0, -1])

# The cape: seven wide panels that hang from the shoulders and open towards the hem, each a flat belly between two sharp creases.
CREASE_Y = np.array([.86, .35, -.45, -1.8, -2.8])
CREASES = [np.array(c) for c in ([.60, .52, .25, .27, .34], [.74, .70, .64, .76, .90], [.80, .78, .88, 1.19, 1.46], [1.0, 1.05, 1.14, 1.58, 2.07])]
LAST = np.array([0, .34, .90, 1.45, 1.93]), np.array([-2.84, -2.80, -2.70, -2.58, -2.46])  # the hem climbs to the sides
CURVES = [PchipInterpolator(-CREASE_Y, c) for c in CREASES]
def crease(k, y):  # k = -4..-1, 1..4
    return np.sign(k) * CURVES[abs(k) - 1](np.clip(-np.asarray(y, float), -.86, 2.95))
def sail(x, y):  # the cloth without its folds
    w, mid, edge = shape(y)
    return mid + (edge - mid) * np.clip(x / w, -1.05, 1.05) ** 2
def cape():
    nv, nu, thick = 18, 7, .04
    lines = [-4, -3, -2, -1, 1, 2, 3, 4]
    v = np.linspace(0, 1, nv)
    hem = []
    for a, b in zip(lines, lines[1:]):
        t = np.linspace(0, 1, nu)
        bottom = np.interp(np.abs(crease(a, -2.8) + (crease(b, -2.8) - crease(a, -2.8)) * t), *LAST) - .035 * np.sin(np.pi * t)
        above = np.interp(np.abs(crease(a, .86) + (crease(b, .86) - crease(a, .86)) * t), [0, .5, .72], [.68, .86, .99])  # all of it starts under the cowl
        Y = above[None] + (bottom - above)[None] * v[:, None]
        X = crease(a, Y) + (crease(b, Y) - crease(a, Y)) * t[None]
        deep = (.03 if abs(a + b) <= 3 else .03 * smooth((.62 - Y) / .7)) + .09 * smooth((.7 - Y) / 2.6) + .03 * smooth((.2 - Y) / .4)
        lean = {(-1, 1): .5}.get((a, b), .36 if a > 0 else .64)  # the belly sits nearer the middle: the folds fall from the shoulders
        belly = (1 - np.abs(np.where(t < lean, 1 - t / lean, (t - lean) / (1 - lean))) ** 1.4)[None]
        Z = sail(X, Y) - .06 - .16 * smooth((Y - .80) / .19) ** 1.5 + deep * (belly - .3)
        P = np.stack([X, Y, Z], -1)
        ao = .82 + .18 * np.broadcast_to(belly, X.shape) ** .6
        P, N = grid(P, nu, nv, ao.reshape(-1), True, BACK)
        Q = P - np.array([0, 0, thick])
        grid(Q, nu, nv, .5, True, FRONT)
        hem.append((P.reshape(nv, nu, 3), Q.reshape(nv, nu, 3)))
        grid(np.stack([P.reshape(nv, nu, 3)[-1], Q.reshape(nv, nu, 3)[-1]]), nu, 2, .7, True, np.array([0., -1, 0]))
    for (P, Q), i, s in ((hem[0], 0, -1), (hem[-1], -1, 1)):
        grid(np.stack([P[:, i], Q[:, i]]), nv, 2, .8, True, np.array([s, 0., 0]))
    # what hangs between the shoulders: three swags, the lower ones under the upper ones, each ending in a V
    for top, tip, high, step in ((.45, -.52, .075, .0), (.58, -.09, .09, .03), (.70, .27, .06, .05)):
        nu2, nr = 13, 7
        t = np.linspace(-1, 1, nu2)
        P, shade = [], []
        for r in range(nr):
            k = r / (nr - 1)
            low = tip + (top - .12 - tip) * np.abs(t) ** (1.12 if tip < .2 else 1.5)  # the V
            y = top + (low - top) * k
            x = t * (crease(1, y) + .05)
            side = 1 - np.abs(t) ** 4
            z = sail(x, y) - .01 + step * side + high * side * np.sin(np.pi * (.12 + .80 * k)) ** .8 - .14 * (1 - side) - (.03 if r == nr - 1 else 0)
            P.append(np.stack([x, y, z], -1)); shade.append(np.full(nu2, .80 + .2 * np.sin(np.pi * min(1, k * 1.05))))
        P = np.stack(P)
        grid(P, nu2, nr, np.concatenate(shade), True, BACK)
        end = P[-1][1:-1]
        under = np.stack([end, end * [1, 1, 0] + np.stack([0 * end[:, 0], .05 + 0 * end[:, 0], np.minimum(end[:, 2], sail(end[:, 0], end[:, 1])) - .05], -1)])
        grid(under, nu2 - 2, 2, .45, True, np.array([0., -1, .2]))

# The cowl: a standing collar, open at the throat, that spreads over the shoulders in three thin steps and drops to a point.
def cowl():
    front = [0, 6, 10, 15.7, 20.4, 32, 45, 60, 75, 90]
    back = [105, 120, 133, 146, 158, 170, 180]
    half = np.radians(np.array(front + back))
    a = np.concatenate([half, 2 * np.pi - half[-2:0:-1]])
    n = len(a)
    s, c = np.sin(a), -np.cos(a)  # c = -1 at the throat
    x_in = np.abs(.63 * s)
    top = np.where(c < 0, np.interp(x_in, [0, .172, .218, .62], [.95, .95, 1.07, 1.19]), np.interp(x_in, [0, .35, .62], [1.10, 1.12, 1.19]))
    def ring(rx, zf, zb, y, p):
        x = rx * np.sign(s) * np.abs(s) ** p
        z = np.where(c < 0, zf, zb) * np.abs(c) ** p * np.sign(c) + .02
        return np.stack([x, y(np.abs(x)) if callable(y) else y, z], -1)
    lip = lambda up, flat: (lambda x: np.where(c < 0, np.interp(x, [0, .24, .43, .82, .98], [.47, .53, .67, .97, 1.03]), np.interp(x, [0, .37, .82, 1.0], [.63, .66, .95, 1.03])) + up * (1 - flat * smooth((x - .3) / .6)))
    base = [ring(.632, .582, .582, top - .03, 1), ring(.62, .59, .585, top * .5 + .47 + .02 * np.abs(s), .97), ring(.72, .64, .645, lip(.31, .72), .82),
            ring(.82, .675, .69, lip(.16, .66), .70), ring(.91, .69, .735, lip(.08, .55), .65), ring(1.0, .70, .78, lip(0, .3), .60)]
    stops = [0, .16, .36, .60, .80, 1]
    def cone(k, lift):  # the surface under the layers, raised by `lift`
        i = min(int(np.searchsorted(stops, k, 'right')) - 1, len(stops) - 2)
        a = (k - stops[i]) / (stops[i + 1] - stops[i])
        P = base[i] * (1 - a) + base[i + 1] * a
        up = np.stack([P[:, 0] * .3, np.full(n, .85), P[:, 2] * 1.1], -1)
        P = P + up / np.linalg.norm(up, axis=1, keepdims=True) * lift
        inside = (np.abs(P[:, 2]) < .5) & (np.abs(P[:, 0]) < 1.02)
        P[:, 1] = np.where(inside, np.maximum(P[:, 1], 1.02 + lift * .8), P[:, 1])  # clear of the top of the torso
        return P
    rim = [ring(.60, .55, .55, top - .03, 1), ring(.61, .56, .56, top, 1), ring(.635, .585, .585, top, 1), ring(.638, .588, .588, top - .03, 1)]
    layers = [([0, .16, .36, .60], .062), ([.5, .72, .80], .034), ([.7, .9, 1.], .006)]
    strips = [rim] + [[cone(k, high * min(1, k / .3)) for k in ks] for ks, high in layers]
    around = lambda P: np.concatenate([P, P[:, :1]], 1)
    for k, st in enumerate(strips):
        P = around(np.stack(st))
        out = (P * [1, 0, 1] + [0, .5, 0]).reshape(-1, 3)
        grid(P, n + 1, len(st), .97, False, out)
        if k:  # the edge of the layer: a thin face down to the next one
            low = around(cone(layers[k - 1][0][-1], layers[k - 1][1] - .034)[None])[0]
            grid(np.stack([P[-1], low * [1.004, 1, 1.004]]), n + 1, 2, .62, False, (P[-1:] * [1, 0, 1] + [0, .1, 0]).repeat(2, 0).reshape(-1, 3))
    inside = around(np.stack([strips[0][0], ring(.56, .51, .51, top - .16, 1), ring(.42, .40, .40, np.full(n, .72), 1)]))
    grid(inside, n + 1, 3, np.repeat([.8, .6, .35], n + 1), False, (inside * [-1, 0, -1] + [0, .2, 0]).reshape(-1, 3))

# The breastplate: a shell with a full chest and the plates that lie on it, all following the same surface.
WIDE, ROUND = 1.065, 7.2
under_cowl = lambda x: np.interp(np.abs(x), [0, .24, .43, .85, .97, 1.07], [.53, .59, .73, .99, 1.01, .985])
def girth(y):  # how far the shell stands out in front
    return .585 + .045 * np.exp(-((y - .42) / .42) ** 2) - .05 * smooth((-.48 - y) / .14)
def skin(x, y):
    return -girth(y) * (1 - np.clip(np.abs(x) / WIDE, 0, .995) ** ROUND) ** (1 / ROUND)
def vest():
    nu = 44
    t = np.linspace(0, 2 * np.pi, nu + 1)
    si, co = np.sin(t), np.cos(t)
    heights = [1.06, 1.0, .8, .6, .4, .2, 0, -.2, -.4, -.5, -.57, -.61]
    P = []
    for y in heights:
        cut = 1 - .07 * smooth((-.5 - y) / .11) - .05 * smooth((y - .98) / .08)
        depth = np.where(co < 0, girth(y), .56)
        x = WIDE * cut * np.sign(si) * np.abs(si) ** (2 / ROUND)
        P.append(np.stack([x, np.minimum(y, under_cowl(x)), depth * cut * np.sign(co) * np.abs(co) ** (2 / ROUND)], -1))
    P = np.stack(P)
    shade = np.where((P[..., 2] < -.45) & (np.abs(P[..., 0]) < .99) & (P[..., 1] > -.58), .55, .95)
    grid(P, nu + 1, len(heights), shade.reshape(-1), False, (P * [1, 0, 1]).reshape(-1, 3))
    low = np.stack([P[-1], P[-1] * [.88, 1, .8]])
    grid(low, nu + 1, 2, .5, False, np.array([0., -1, 0]))
def fine(points, closed=True, step=.12):
    A = [np.array(p, float) for p in points]
    out = []
    for p, q in zip(A, A[1:] + A[:1] if closed else A[1:]):
        k = max(1, int(np.ceil(np.linalg.norm(q - p) / step)))
        out += [p + (q - p) * i / k for i in range(k)]
    return np.array(out if closed else out + [A[-1]])
def plate(points, high=.03, middle=None, gap=.004, bevel=.014, shade=.97):
    A = np.array(points, float)
    c = A.mean(0) if middle is None else np.array(middle, float)
    def inset(d):  # every side moved in by d
        n = len(A); area = sum(A[k][0] * A[(k + 1) % n][1] - A[(k + 1) % n][0] * A[k][1] for k in range(n)); B = []
        for k in range(n):
            e, f = A[k] - A[k - 1], A[(k + 1) % n] - A[k]
            m = [np.array([-g[1], g[0]]) / np.linalg.norm(g) * np.sign(area) for g in (e, f)]
            w = m[0] + m[1]
            B.append(A[k] + w * d / max(.35, (w @ w) / 2))
        return fine(B)
    lay = lambda Q, h: np.stack([Q[:, 0], np.minimum(Q[:, 1], under_cowl(Q[:, 0])), skin(Q[:, 0], Q[:, 1]) - h], -1)
    n = min(len(inset(gap)), len(inset(gap + bevel)))
    def at(d):  # same number of points on both outlines
        Q = inset(d); k = np.linspace(0, len(Q), n, endpoint=False); R = np.concatenate([Q, Q[:1]])
        return np.stack([np.interp(k, np.arange(len(R)), R[:, i]) for i in (0, 1)], -1)
    edge, rim = at(gap), at(gap + bevel)
    close = lambda P: np.concatenate([P, P[:, :1]], 1)
    grid(close(np.stack([lay(edge, -.02), lay(rim, high)])), n + 1, 2, np.repeat([.6, .92], n + 1), False, close(np.stack([np.concatenate([(edge - c), -np.ones((n, 1)) * .3], 1)] * 2)).reshape(-1, 3))
    rows = [lay(c + (rim - c) * k, high) for k in (1, .75, .5, .25, 0)]
    grid(close(np.stack(rows)), n + 1, len(rows), shade, False, FRONT)
def ridge(points, wide=.016, high=.013, base=.03):
    """A thin raised line along the plates."""
    Q = fine(points, False, .06)
    d = np.gradient(Q, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True)
    m = np.stack([-d[:, 1], d[:, 0]], -1)
    taper = np.minimum(1, np.minimum(np.arange(len(Q)), np.arange(len(Q))[::-1]) / 2 + .25)[:, None]
    lay = lambda R, h: np.stack([R[:, 0], R[:, 1], skin(R[:, 0], R[:, 1]) - h], -1)
    P = np.stack([lay(Q - m * wide * taper, base - .005), lay(Q - m * wide * .35 * taper, base + high), lay(Q + m * wide * .35 * taper, base + high), lay(Q + m * wide * taper, base - .005)])
    grid(P, len(Q), 4, np.repeat([.6, .85, .85, .6], len(Q)), False, FRONT)
def plates():
    for s in (-1, 1):
        m = lambda *q: [(s * x, y) for x, y in q]
        plate(m((.27, .56), (.19, .25), (.48, .14), (.66, .55), (1.03, .70), (1.03, 1.0), (.55, 1.0)), .034, (s * .52, .66))
        plate(m((.67, .54), (1.03, .69), (1.03, .47), (.92, .32), (.50, .13)), .026, (s * .83, .47))
        plate(m((.50, .11), (.92, .30), (1.03, .45), (1.03, -.56), (.43, -.58)), .03, (s * .74, -.1))
        ridge(m((.515, .15), (.67, .55), (1.03, .70)))
        ridge(m((.53, .135), (.92, .31), (1.03, .45)))
        ridge(m((1.03, .13), (.75, -.06), (.715, -.44)), .026, .014)
    plate([(-.27, .56), (.27, .56), (.185, .25), (-.185, .25)], .008, shade=.85)
    plate([(-.48, .12), (-.19, .23), (.19, .23), (.48, .12), (.415, -.585), (-.415, -.585)], .034)
    ridge([(-.47, .125), (-.19, .235), (.19, .235), (.47, .125)], .018, .022)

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
net_text = f'''--!strict
-- GENERATED by tools/cape_mesh.py together with the mesh: do not edit by hand.
-- The net of points that carries the cape, at rest, in the space of the torso (back = +z), row by row from the top.
return {{
	COLS = {COLS},
	ROWS = {ROWS},
	PINNED = {PINNED}, -- the first rows are sewn under the cowl and have no bone
	CENTRE = {vec(centre)}, -- of the mesh, from the centre of the torso
	REST = {{
''' + ''.join('\t\t' + ', '.join(vec(net[j * COLS + i]) for i in range(COLS)) + ',\n' for j in range(ROWS)) + '\t} :: { Vector3 },\n}\n'
for path in ['models/CapeNet.luau'] + ['game/ReplicatedStorage/Shared/Combat/CapeNet.luau'] * ('--game' in sys.argv):
    (ROOT / path).write_text(net_text)
print(len(P), 'pontos', len(F), 'triângulos', 'caixa', P.min(0).round(2), P.max(0).round(2), 'centro', centre.round(3), len(data), 'bytes')
