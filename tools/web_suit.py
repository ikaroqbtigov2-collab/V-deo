"""Web-Man's suit drawn again, in high resolution: one picture for the chest, one for an arm, one for a leg, one for the head,
in place of the classic shirt and trousers (585 x 559 for the whole body). The design is the one he already wears (where the red
ends and the blue starts was measured on it); everything is drawn from formulas in the body's own measures, so a web line that
leaves the chest at a corner goes on at the same place on the side.
  python3 tools/web_suit.py <out dir> [part ...]      parts: torso arm leg head   -> <out dir>/web_<part>.png, 1024 x 1024
Layout (web_suit_mesh.py uses it): K pixels a stud; the four sides of a limb are one strip, its caps are under it."""
import os, sys
import numpy as np
from PIL import Image

SIZE, SS, K = 1024, int(os.environ.get('SS', 2)), 244  # SS=1: a quick look
PAD = 8
RED = [(72, 5, 9), (166, 14, 17), (206, 34, 28)]
BLUE = [(5, 24, 58), (13, 66, 130), (36, 104, 176)]
INK = np.array([9, 8, 11.])
smooth = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
tri = lambda f: np.abs(f - np.round(f))
mix = lambda a, b, k: a + (b - a) * k


def blur(a, r):  # a cheap round blur: three box passes, the edge held
    r = max(1, int(round(r)))
    for _ in range(3):
        for ax in (0, 1):
            p = np.concatenate([np.repeat(a.take([0], ax), r + 1, ax), a, np.repeat(a.take([-1], ax), r, ax)], ax); c = np.cumsum(p, ax)
            n = a.shape[ax]; a = (c.take(np.arange(2 * r + 1, 2 * r + 1 + n), ax) - c.take(np.arange(n), ax)) / (2 * r + 1)
    return a


def steep(f, px):  # how fast a field changes, a stud: the larger side of each point, so the fold of a triangle wave does not count
    d = [np.abs(np.diff(f, axis=a)) for a in (0, 1)]
    y = np.maximum(np.pad(d[0], ((1, 0), (0, 0)), 'edge'), np.pad(d[0], ((0, 1), (0, 0)), 'edge')); x = np.maximum(np.pad(d[1], ((0, 0), (1, 0)), 'edge'), np.pad(d[1], ((0, 0), (0, 1)), 'edge'))
    return np.hypot(x, y) * px + 1e-6


def curve(points, closed=False, n=14):  # through the points
    P = np.array(points, float); m = len(P)
    at = (lambda i: P[i % m]) if closed else (lambda i: P[min(max(i, 0), m - 1)])
    out = []
    for i in range(m if closed else m - 1):
        a, b, c, d = at(i - 1), at(i), at(i + 1), at(i + 2)
        for t in np.arange(n) / n: out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed: out.append(P[-1])
    return np.array(out)


def near(x, y, line, width=None, closed=False):
    """distance to a line; width: its half thickness at each end (then < 0 inside)"""
    L = np.asarray(line, float); L = np.vstack([L, L[:1]]) if closed else L; best = np.full(x.shape, 9.); n = len(L) - 1
    reach = .6; box = (x > L[:, 0].min() - reach) & (x < L[:, 0].max() + reach) & (y > L[:, 1].min() - reach) & (y < L[:, 1].max() + reach)
    X, Y, B = x[box], y[box], best[box]
    for i in range(n):
        a, d = L[i], L[i + 1] - L[i]; t = np.clip(((X - a[0]) * d[0] + (Y - a[1]) * d[1]) / (d @ d + 1e-12), 0, 1); r = np.hypot(X - a[0] - d[0] * t, Y - a[1] - d[1] * t)
        if width: k = (i + t) / n; r = r - (width[0] + (width[1] - width[0]) * k)
        B = np.minimum(B, r)
    best[box] = B
    return best


def inside(x, y, poly):
    P = np.asarray(poly); c = np.zeros(x.shape, bool)
    for a, b in zip(P, np.roll(P, -1, 0)):
        if a[1] != b[1]: c ^= ((a[1] > y) != (b[1] > y)) & (x < (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) + a[0])
    return c


def pillow(x, y, cx, cy, rx, ry, turn=0, h=1., p=2.):  # a muscle: round on top, a clean fold where it ends
    c, s = np.cos(np.radians(turn)), np.sin(np.radians(turn)); u, v = x - cx, y - cy; u, v = (u * c + v * s) / rx, (-u * s + v * c) / ry
    return h * np.sqrt(np.clip(1 - np.abs(u) ** p - np.abs(v) ** p, 0, 1))


def pile(parts, k=.03):  # several muscles: the highest one wins, softly
    m = np.stack(parts); t = m.max(0); return t + k * np.log(np.exp((m - t) / k).sum(0)) - k * np.log(len(parts))


wobble = lambda a, b, seed: (np.sin(a * 5.1 + seed) * np.sin(b * 4.3 + seed * 2.1) + .6 * np.sin(a * 11.7 + b * 3.1 + seed * 1.7) + .4 * np.sin(b * 15.3 - a * 6.2 + seed * .7)) / 2


class Web:
    """a net of cords: `across` counts the long lines (whole numbers), `down` the rungs; each rung hangs between two lines"""
    def __init__(self, across, down, px, half=.0125, sag=.16, only=None, seed=1.):
        t = across - np.floor(across); down = down + sag * 4 * t * (1 - t)
        a, d = tri(across), tri(down); self.a, self.d = a / steep(a, px), d / steep(d, px)
        if only is not None: self.a = np.where(only, self.a, 9)
        w = half * (1 + .16 * wobble(across * .9, down * 1.3, seed)); k = np.minimum(self.a, .2) + np.minimum(self.d, .2)
        w = w + .011 * np.exp(-(k / .035) ** 2)                          # the cords are thicker where they meet
        s = .016; self.r = -s * np.log(np.exp(-(self.a - w) / s) + np.exp(-(self.d - w) / s)) + s * .25


def paint(px, red, edge, h, web, weave, folds, extra=(), edge_half=.0125, dark=None):
    """red: is this point on the red cloth; edge: distance to where the two cloths meet; h: the body under the cloth (studs);
    web: distance to the net's cords (< 0: on one); folds: distances of drawn creases; extra: badges (distance, colours, height)"""
    aa = lambda d: np.clip(.5 - d * px, 0, 1)
    H = blur(h, px * .012)
    # the light comes from above and a little from the front, the same on both sides of the body
    gy, gx = np.gradient(H); gx, gy = gx * px, -gy * px; n = 1 / np.sqrt(1 + gx * gx + gy * gy); light = (gy * -.62 + .78) * n
    round_ = np.clip(1.25 * (blur(H, px * .05) - H) + .5, 0, 1)            # hollows are darker, tops lighter
    v = .50 + .95 * (light - .78) - .9 * (round_ - .5) * 2 * .55
    if dark is not None: v = v * dark
    v = v + weave
    ramp = lambda c: (lambda C: np.where(v[..., None] < .5, C[0] + (C[1] - C[0]) * np.clip(v / .5, 0, 1)[..., None] ** .85, C[1] + (C[2] - C[1]) * np.clip((v - .5) / .5, 0, 1)[..., None]))(np.array(c, float))
    out = np.where(red[..., None], ramp(RED), ramp(BLUE))
    for d, w, a in folds:  # creases: a soft shade under a thin line
        out = out * (1 - .30 * a * np.exp(-(np.maximum(d, 0) / (w * 3.2)) ** 2))[..., None]; k = aa(d) * .82 * a; out = mix(out, INK, k[..., None])
    if web is not None:
        w = np.where(red, web, 9.); out = out * (1 - .34 * np.exp(-np.maximum(w, 0) / .020) * red)[..., None]
        k = aa(w); body = np.clip(-w / .010, 0, 1); gy = np.gradient(np.clip(-w, 0, .02), axis=0) * px  # a cord: black, lit along its upper side
        cord = INK + (np.clip(gy, 0, 1) * 46 * (1 - body * .4))[..., None] * np.array([1., .82, .82]); out = mix(out, cord, k[..., None])
    if edge is not None:  # the seam: a black piping with a thin light on it
        e = np.abs(edge) - edge_half; out = out * (1 - .30 * np.exp(-np.maximum(e, 0) / .028))[..., None]
        g = np.clip(np.gradient(np.clip(-e, 0, .02), axis=0) * px, 0, 1); out = mix(out, INK + (g * 40)[..., None], aa(e)[..., None])
    for d, colours, tall in extra:
        out = out * (1 - .42 * np.exp(-np.maximum(d, 0) / .022))[..., None]; t = tall * np.sqrt(np.clip(-d / .05, 0, 1)); t = blur(t, px * .006)
        l = np.gradient(t, axis=0) * px; C = np.array(colours, float); q = np.clip(.5 + l * .9, 0, 1)[..., None]
        out = mix(out, np.where(q < .5, C[0] + (C[1] - C[0]) * q * 2, C[1] + (C[2] - C[1]) * (q - .5) * 2), aa(d)[..., None])
    return out


def cloth(a, b, fine=62.):  # a tight knit: small diamonds, lost from afar
    return .035 * np.sin((a + b) * fine * 2) * np.sin((a - b) * fine * 2)


class Sheet:
    def __init__(self): self.im = np.zeros((SIZE, SIZE, 3)); self.im[:] = (120, 12, 14)
    def patch(self, x, y, w, h, draw, turn=False, pad=PAD):
        """x, y: pixels; w, h: studs; draw(u, v, px): u from the left, v from the top, in studs (a little outside too)"""
        n = lambda s: int(round((s * K + 2 * pad) * SS)); px = K * SS
        u = (np.arange(n(w)) + .5) / px - pad / K; v = (np.arange(n(h)) + .5) / px - pad / K; u, v = np.meshgrid(u, v)
        c = draw(u, v, px); c = c.reshape(c.shape[0] // SS, SS, c.shape[1] // SS, SS, 3).mean((1, 3))
        if turn: c = c.transpose(1, 0, 2)
        self.im[y - pad:y - pad + c.shape[0], x - pad:x - pad + c.shape[1]] = c
    def save(self, path): Image.fromarray(self.im.clip(0, 255).round().astype(np.uint8)).save(path, optimize=True)


# ---------------------------------------------------------------- the chest
# q: along the ring from the middle of the front (0) by the side (1..2) to the middle of the back (3); y: -1..1
BLUE_TORSO = curve([(.452, -.58), (.455, -.40), (.475, -.22), (.57, -.06), (.77, .13), (.98, .37), (1.15, .56), (1.34, .69), (1.58, .725), (2.0, .695), (2.45, .655), (3.0, .63), (3.45, .655), (4., .695)]).tolist()
BLUE_TORSO = np.array(BLUE_TORSO + [(4., -.62)] + curve([(3.0, -.645), (2.0, -.60), (1.0, -.592), (.452, -.58)]).tolist())


def spider(x, y):  # on the chest: long legs, narrow body
    x = np.abs(x); d = np.minimum(np.hypot(x / .098, (y - .115) / .205) - 1, np.hypot(x / .072, (y - .385) / .085) - 1) * .085
    d = np.minimum(d, (np.hypot(x / .040, (y - .485) / .035) - 1) * .035)
    legs = [[(.03, .44), (.13, .555), (.185, .70), (.155, .845)], [(.04, .41), (.20, .475), (.315, .60), (.315, .745)],
            [(.04, .36), (.21, .335), (.335, .185), (.335, .02)], [(.03, .33), (.145, .235), (.215, .02), (.185, -.20)]]
    for l in legs: d = np.minimum(d, near(x, y, curve(l, n=9), (.026, .0045)))
    return d


def spider_back(x, y):  # on the back: round and red
    x = np.abs(x); d = np.minimum((np.hypot(x / .205, (y - .10) / .295) - 1) * .2, (np.hypot(x / .135, (y - .45) / .125) - 1) * .125)
    legs = [[(.08, .46), (.24, .50), (.275, .64), (.215, .735)], [(.10, .36), (.32, .375), (.385, .49), (.355, .585)],
            [(.13, .15), (.33, .165), (.41, .05), (.385, -.065)], [(.12, -.03), (.27, -.03), (.335, -.165), (.255, -.285)]]
    for l in legs: d = np.minimum(d, near(x, y, l, (.044, .026)))
    return d


def torso_body(q, y):
    front = pile([pillow(q, y, .47, .36, .50, .40, -8, .115, 2.3), pillow(q, y, .165, -.06, .165, .125, 0, .05, 2.4), pillow(q, y, .165, -.30, .16, .125, 0, .05, 2.4), pillow(q, y, .15, -.56, .15, .16, 0, .045, 2.4),
                  pillow(q, y, .72, -.12, .20, .085, 32, .045), pillow(q, y, .76, -.30, .20, .085, 30, .045), pillow(q, y, .76, -.48, .22, .09, 26, .04), pillow(q, y, .50, .93, .52, .20, 8, .05),
                  pillow(q, y, 1.45, -.02, .52, .62, 12, .075), pillow(q, y, 1.5, .85, .5, .4, 0, .05)], .010)
    b = 3 - q
    back = pile([pillow(b, y, .50, .42, .44, .37, -18, .085, 2.2), pillow(b, y, .62, -.12, .50, .48, -14, .075, 2.2), pillow(b, y, .17, -.32, .155, .50, 0, .055, 2.6), pillow(b, y, .28, .86, .36, .26, 0, .065), pillow(b, y, 1.45, -.02, .52, .62, -12, .075), pillow(b, y, 1.5, .85, .5, .4, 0, .05)], .010)
    return mix(front, back, smooth(1.45, 1.55, q))


def torso_side(u, v, px, s0, sign):
    """s0: the ring at the left edge; sign: which way the ring grows to the right"""
    s, y = s0 + u * sign, 1 - v; q = np.abs(s); q = np.where(q > 3, 6 - q, q); x = np.where(np.abs(s) <= 3, s, s - 6 * np.sign(s)); d = np.minimum(q, 3 - q)
    red = ~inside(q, y, BLUE_TORSO); edge = near(q, y, BLUE_TORSO, closed=True)
    r = np.hypot(d, 1.5 - y); a = np.degrees(np.arctan2(d, 1.5 - y)); net = Web(a / 15, (r - .12) / .235 - .035 * (r - .5) ** 2, px, sag=.20)
    fan = np.where(r > 1.28, tri(a / 15 + .5), .5); fan = fan / steep(tri(a / 15 + .5), px); fan = np.where(r > 1.28, fan, 9) - .010
    belt = y < -.60 - .02 * smooth(1, 3, q)
    row = Web(d * 4, (y + .59) / .205, px, sag=-.10); w = np.where(belt, row.r, np.minimum(net.r, np.where(red & (q > 1.2) & (q < 1.8), 9, fan)))
    front, X = q < 1.5, np.where(q < 1.5, q, 3 - q); f = []
    if s0 * sign > -2.1 and np.any(q < 1): f += [(near(q, y, curve([(.80, -.06), (.70, -.135), (.565, -.15)]), (.0085, .002)), .009, .9), (near(q, y, curve([(.86, -.21), (.73, -.30), (.58, -.31)]), (.0085, .002)), .009, .9), (near(q, y, curve([(.88, -.37), (.76, -.455), (.62, -.47)]), (.0075, .002)), .009, .8),
             (near(q, y, curve([(.98, .02), (.90, .10), (.80, .125)]), (.003, .007)), .009, .8)]
    f += [(near(q, y, curve([(1.24, .44), (1.34, .16), (1.31, -.16), (1.18, -.42)]), (.003, .009)), .010, .75), (near(q, y, curve([(1.72, .42), (1.62, .10), (1.70, -.26)]), (.002, .008)), .010, .7)]
    b = 3 - q
    f += [(near(b, y, curve([(.90, .42), (.84, .14), (.62, .02), (.50, .03)]), (.003, .008)), .010, .75), (near(b, y, curve([(.93, -.22), (.72, -.40), (.55, -.56)]), (.003, .009)), .010, .8), (near(b, y, curve([(.80, -.42), (.66, -.50)]), (.002, .006)), .009, .7),
          (near(b, y, curve([(.0, -.24), (.0, -.42), (.0, -.60)]), (.004, .008)), .012, .8)]
    f = [(np.where(red, 9, g), a_, c) for g, a_, c in f]
    badge = [(spider(x, y), [(3, 3, 5), (17, 17, 21), (84, 86, 96)], .03)] if np.any(q < .6) else []
    if np.any(q > 2.4):
        e = spider_back(b * np.sign(1), y); badge += [(e - .021, [(3, 3, 5), (14, 13, 16), (50, 50, 58)], .012), (e, RED, .05)]
    line = np.where((y < .16) & (y > -.6) & (q < 1), q - .012, 9.)  # from the badge to the belt
    w = np.minimum(w, line)
    dark = 1 - .20 * smooth(.2, -1.05, y) - .10 * smooth(.72, 1.0, np.abs(X)) * (np.abs(X) < 1.05)
    return paint(px, red, edge, torso_body(q, y), w, cloth(s, y), f, badge, dark=dark)


def torso_top(u, v, px):  # x from the left, the back up
    x, z = u - 1, v - .5; x_ = np.abs(x); r = np.hypot(x_, z); a = np.degrees(np.arctan2(x_, z)); net = Web(a / 15, (r - .12) / .235 - .035 * (r - .5) ** 2, px, sag=.20)
    return paint(px, np.ones(x.shape, bool), 1 - x_, pile([pillow(x_, z, .5, 0, .62, .62, 0, .05), x_ * 0], .01), net.r, cloth(x, z), [], dark=1.12)


def torso_under(u, v, px): x = u - 1; return paint(px, np.zeros(x.shape, bool), None, x * 0, None, cloth(x, v), [(np.abs(x) - .006, .009, .8)], dark=.62)


def torso(out):
    s = Sheet()  # a file that looks at the reader: his right hand is on the left
    s.patch(PAD, PAD, 3, 2, lambda u, v, px: torso_side(u, v, px, -2, 1))                    # his right side, then the front
    s.patch(PAD, PAD * 3 + 2 * K, 3, 2, lambda u, v, px: torso_side(u, v, px, 1, 1))         # his left side, then the back
    s.patch(PAD * 3 + 3 * K, PAD, 2, 1, torso_top, True); s.patch(PAD * 3 + 3 * K, PAD * 3 + 2 * K, 2, 1, torso_under, True)
    s.save(f'{out}/web_torso.png')


# ---------------------------------------------------------------- the limbs
# s: round the limb, 0..4: inner side (front to back), back (inner to outer), outer side (back to front), front (outer to inner)
def cap(u, v):  # a square end: s of the edge its ray meets, and how far in (1 at the edge, 0 in the middle). u: outer to inner, v: back to front
    a, b = u - .5, v - .5; m = np.maximum(np.abs(a), np.abs(b)) + 1e-9; A, B = a / m / 2, b / m / 2
    s = np.where((np.abs(a) >= np.abs(b)) & (a > 0), .5 - B, np.where((np.abs(a) >= np.abs(b)), 2.5 + B, np.where(b > 0, 3.5 + A, 1.5 - A)))
    return s, mix(np.hypot(a, b) * 2, m * 2, np.clip(m * 2, 0, 1) ** 2)


BLUE_ARM = curve([(2.665, -.30), (2.70, .10), (2.84, .50), (3.05, .70), (3.30, .755), (3.60, .715), (3.85, .55), (4.02, .36), (4.22, .33), (4.50, .39), (4.90, .62), (5.20, .705), (5.60, .65), (5.93, .40), (6.10, .06), (6.175, -.30)]).tolist()
BLUE_ARM = np.array(BLUE_ARM + curve([(6.175, -.31), (5.6, -.365), (4.9, -.378), (4.2, -.375), (3.6, -.365), (3.0, -.325), (2.665, -.31)])[1:].tolist())


def arm_body(s, y):
    t = np.where(s < .5, s + 4, s)
    up = pile([pillow(s, y, 2.5, .60, .98, .46, 0, .11, 2.2), pillow(t, y, 3.55, .10, .44, .42, 6, .085, 2.2), pillow(s, y, 1.45, .12, .46, .52, -4, .080, 2.2), pillow(t, y, 4.45, .10, .42, .60, 0, .05), pillow(s, y, .45, .10, .42, .60, 0, .05)], .010)
    low = pile([pillow(s, y, 2.75, -.52, .72, .36, 10, .07, 2.2), pillow(s, y, 1.35, -.50, .70, .36, -8, .055, 2.2), pillow(t, y, 4.05, -.52, .60, .34, 0, .055, 2.2)], .012)
    hand = pile([pillow(s, y, 2.5, -.92, .50, .20, 0, .05, 3), pillow(t, y, 3.52, -.93, .36, .17, 14, .075, 2.4), pillow(s, y, 1.5, -.92, .48, .2, 0, .04, 3), pillow(t, y, 4.5, -.92, .48, .2, 0, .04, 3), pillow(s, y, .5, -.92, .48, .2, 0, .04, 3)], .010)
    return up * smooth(-.42, -.32, y) + low * smooth(-.28, -.40, y) * smooth(-.78, -.72, y) + hand * smooth(-.70, -.76, y)


FINGERS = lambda s, y: np.where((y < -.80) & (((s > 2) & (s < 3)) | ((s > -.1) & (s < 1))), tri((s - np.floor(s)) * 4) / 4, 9.)


def arm_side(u, v, px):
    s, y = u, 1 - v; s = s % 4; S_ = np.where(s < 2.42, s + 4, s)
    red = ~inside(S_, y, BLUE_ARM); edge = near(S_, y, BLUE_ARM, closed=True)
    net = Web(s * 3, (1 - y) / .262 + .18, px, sag=.22, seed=3)
    f = [(near(S_, y, curve([(3.05, .30), (3.20, .02), (3.16, -.20)]), (.003, .009)), .010, .8), (near(S_, y, curve([(3.92, .28), (3.80, .02), (3.86, -.24)]), (.003, .009)), .010, .75), (near(S_, y, curve([(3.38, -.215), (3.55, -.25), (3.72, -.205)]), (.003, .006)), .009, .7),
         (near(S_, y, curve([(4.60, .30), (4.66, .02), (4.52, -.22)]), (.003, .008)), .010, .7), (near(S_, y, curve([(5.05, .46), (5.12, .12), (5.02, -.18)]), (.003, .009)), .010, .75), (near(S_, y, curve([(5.78, .32), (5.62, .02), (5.66, -.22)]), (.003, .009)), .010, .75), (near(S_, y, curve([(5.28, -.17), (5.42, -.215), (5.55, -.17)]), (.003, .006)), .009, .6)]
    f = [(np.where(red, 9, g), a, c) for g, a, c in f]
    f += [(np.abs(y + .745 + .012 * np.cos(s * np.pi)) - .0075, .010, .9), (FINGERS(s, y) - .0085, .012, 1.)]
    f += [(near(S_, y, curve([(3.18, -.80), (3.42, -.845), (3.70, -.955), (3.86, -1.02)]), (.004, .010)), .011, .95)]
    dark = 1.04 - .16 * smooth(.5, -1.05, y) - .09 * (1 - smooth(0, .16, tri(s)))
    return paint(px, red, edge, arm_body(s, y), net.r, cloth(s, y), f, dark=dark)


def arm_top(u, v, px):
    s, m = cap(u, v); net = Web(s * 3, (1 - m) * -.5 / .262 + .18, px, sag=.22, only=(m > .42) | (tri(s) < .1), seed=3)
    return paint(px, np.ones(u.shape, bool), None, pillow(u, v, .5, .5, .9, .9, 0, .10), net.r, cloth(u, v), [], dark=1.10)


def fist(u, v, px):  # the fingers, closed: four of them, side by side from front to back
    k = v * 4; across = tri(k) / 4; h = .06 * np.sqrt(np.clip(1 - (2 * (k - np.floor(k)) - 1) ** 2, 0, 1)) * np.clip((u + .2) * 3, 0, 1)
    joint = [np.abs(u - .36 + .02 * np.cos((k - np.floor(k) - .5) * 5)) - .006, np.abs(u - .76 - .02 * np.cos((k - np.floor(k) - .5) * 5)) - .006]
    middle = np.abs(k - np.floor(k) - .5) / 4; rung = tri((u + .06 * np.cos((k - np.floor(k) - .5) * 4)) / .2); web = np.minimum(np.where(v >= 0, middle, 9), rung * .2) - .0095
    return paint(px, np.ones(u.shape, bool), None, h, web, cloth(u, v), [(across - .0095, .013, 1.), (joint[0], .009, .5), (joint[1], .009, .5)], dark=.86)


def limb(out, name, side, top, under):
    s = Sheet(); s.patch(PAD, PAD, 4, 2, side); s.patch(PAD, PAD * 3 + 2 * K, 1, 1, top); s.patch(PAD * 3 + K, PAD * 3 + 2 * K, 1, 1, under); s.save(f'{out}/web_{name}.png')


BOOT = curve([(-1, -.24), (-.5, -.285), (0, -.252), (.5, -.245), (1, -.20), (1.5, -.165), (2, -.185), (2.5, -.24), (3, -.27), (3.5, -.29), (4, -.252), (4.5, -.245), (5, -.20)])


def leg_body(s, y):
    t = np.where(s < .5, s + 4, s)
    thigh = pile([pillow(t, y, 3.28, .50, .40, .56, -7, .085, 2.2), pillow(t, y, 3.80, .42, .34, .50, 9, .075, 2.2), pillow(s, y, 2.45, .46, .52, .62, 4, .070, 2.2), pillow(s, y, 1.30, .46, .34, .60, 5, .075, 2.2), pillow(s, y, 1.76, .44, .32, .58, -5, .070, 2.2), pillow(t, y, 4.55, .52, .46, .58, 0, .055), pillow(s, y, .55, .52, .46, .58, 0, .055),
                  pillow(t, y, 3.5, -.10, .27, .19, 0, .075, 2.4)], .010)
    boot = pile([pillow(s, y, 1.28, -.36, .34, .40, 5, .08, 2.2), pillow(s, y, 1.74, -.38, .32, .40, -5, .07, 2.2), pillow(t, y, 3.5, -.50, .30, .40, 0, .06, 2.2), pillow(s, y, 2.5, -.46, .5, .4, 0, .055), pillow(t, y, 4.5, -.46, .5, .4, 0, .055), pillow(s, y, .5, -.46, .5, .4, 0, .055), pillow(t, y, 3.5, -.98, .56, .20, 0, .085, 2.6), pillow(s, y, 1.5, -.98, .5, .16, 0, .05, 2.6)], .012)
    return mix(boot, thigh, smooth(-.27, -.20, y))


def leg_side(u, v, px):
    s, y = u, 1 - v; top = np.interp(s, BOOT[:, 0], BOOT[:, 1]); red = y < top; edge = np.minimum(np.abs(y - top), near(s, y, BOOT)); s = s % 4; S_ = np.where(s < .5, s + 4, s)
    net = Web(s * 3, (top - y) / .245, px, sag=.20, seed=5)
    f = [(near(S_, y, curve([(3.50, .88), (3.56, .55), (3.53, .22)]), (.002, .009)), .011, .8), (near(S_, y, curve([(3.20, .17), (3.23, .02), (3.36, -.10)]), (.003, .009)), .010, .85), (near(S_, y, curve([(3.80, .15), (3.78, .01), (3.65, -.10)]), (.003, .009)), .010, .85), (near(S_, y, curve([(3.38, -.185), (3.5, -.215), (3.62, -.185)]), (.002, .006)), .009, .7),
         (near(S_, y, curve([(2.86, .86), (2.92, .44), (2.84, .04)]), (.003, .009)), .010, .75), (near(S_, y, curve([(2.10, .72), (2.04, .32), (2.12, -.02)]), (.003, .009)), .010, .75), (near(S_, y, curve([(1.53, .80), (1.51, .40), (1.56, .06)]), (.002, .010)), .011, .8),
         (near(S_, y, curve([(1.24, -.02), (1.48, -.075), (1.76, -.03)]), (.003, .007)), .010, .75), (near(S_, y, curve([(.92, .66), (.97, .30), (.90, .0)]), (.003, .008)), .010, .7), (near(S_, y, curve([(4.12, .80), (4.10, .42), (4.18, .08)]), (.003, .009)), .010, .75), (near(S_, y, curve([(4.42, .16), (4.62, .10), (4.80, .13)]), (.003, .006)), .009, .6)]
    f = [(np.where(red, 9, g), a, c) for g, a, c in f]
    sole = -.945 + .012 * np.cos((s - 3.5) * np.pi / 2); f += [(np.abs(y - sole) - .009, .012, 1.)]
    dark = (1.04 - .16 * smooth(.6, -1.05, y) - .09 * (1 - smooth(0, .16, tri(s)))) * np.where(y < sole, .42, 1)
    return paint(px, red, edge, leg_body(s, y), np.where(y < sole + .004, 9, net.r), cloth(s, y), f, dark=dark)


def leg_top(u, v, px): return paint(px, np.zeros(u.shape, bool), None, pillow(u, v, .5, .5, .9, .9, 0, .08), None, cloth(u, v), [], dark=.95)


def sole(u, v, px):  # treads
    x, z = u - .5, v - .5; rim = np.maximum(np.abs(x), np.abs(z)); t = z / .115 + 1.4 * np.abs(x); d = tri(t) / steep(tri(t), px) - .012; d = np.where((rim < .42) & (np.abs(z + .09) > .05), d, 9)
    return paint(px, np.ones(u.shape, bool), None, x * 0, None, cloth(u, v), [(d, .012, 1.), (np.abs(rim - .43) - .009, .012, 1.)], dark=.46)


# ---------------------------------------------------------------- the head: u round it (.5 the nose), v from the crown (0) to the neck (1)
EYE = curve([(359, 303), (347, 350), (341, 420), (346, 500), (362, 570), (392, 608), (430, 612), (468, 586), (492, 530), (489, 492), (462, 436), (425, 392), (388, 362), (367, 338)], True)
LENS = curve([(371, 407), (384, 402), (420, 414), (458, 452), (486, 507), (487, 530), (466, 564), (432, 578), (404, 566), (384, 520), (373, 462)], True)


def head(out):
    n = SIZE * SS; u, v = np.meshgrid((np.arange(n) + .5) / n, (np.arange(n) + .5) / n); a, t = (u - .5) * 2 * np.pi, v * np.pi
    x, y, z = np.sin(t) * np.sin(a), np.cos(t), np.sin(t) * np.cos(a)  # z: the way he looks
    tip = np.radians(1.5); y2, z2 = y * np.cos(tip) - z * np.sin(tip) + 0, z * np.cos(tip) + y * np.sin(tip); x_ = np.abs(x)
    far = np.degrees(np.arccos(np.clip(z2, -1, 1))); way = np.degrees(np.arctan2(x_, y2)); R = .6
    px = n / (np.pi * R)  # a stud at the middle, up and down; across it is stretched by 1/sin: distances are measured on the ball instead
    def dist(f):  # the fold of a triangle wave over its steepness on the ball
        g = tri(f); dy = np.maximum(np.abs(np.diff(g, axis=0, append=g[-1:])), np.abs(np.diff(g, axis=0, prepend=g[:1]))) * n / (np.pi * R); dx = np.maximum(np.abs(np.roll(g, -1, 1) - g), np.abs(np.roll(g, 1, 1) - g)) * n / (2 * np.pi * R * np.maximum(np.sin(t), 1e-3)); return g / (np.hypot(dx, dy) + 1e-6)
    lines = way / 18; k = lines - np.floor(lines); rungs = far / 14.2 - .004 * far - .10 + .20 * 4 * k * (1 - k) * smooth(6, 25, far)
    A, D = dist(lines), np.where(far > 9, dist(rungs), 9); A = np.where((far < 12) & (np.round(lines) % 2 == 1), 9, A)
    w = .0095 * (1 + .16 * wobble(lines * .9, rungs * 1.3, 2.)); w = w + .008 * np.exp(-((np.minimum(A, .2) + np.minimum(D, .2)) / .03) ** 2); s = .013; web = -s * np.log(np.exp(-(A - w) / s) + np.exp(-(D - w) / s)) + s * .25
    U = np.where(u > .5, 1 - u, u) * 1024; Y = v * 1024; to = np.pi * R / 1024  # the eyes: the shape of the mask he had
    e = near(U / 1024, Y / 1024, EYE / 1024, closed=True) * np.pi * R; e = np.where(inside(U, Y, EYE), -e, e); l = near(U / 1024, Y / 1024, LENS / 1024, closed=True) * np.pi * R; l = np.where(inside(U, Y, LENS), -l, l)
    aa = lambda d: np.clip(.5 - d * px, 0, 1)
    # the face under the cloth: brow, cheekbones, nose, jaw, and the round of the head itself
    fx, fy = x_ * R, y * R; face = z > 0; h = np.where(face, pile([pillow(fx, fy, .26, -.17, .22, .13, 18, .035), pillow(fx, fy, 0, -.12, .07, .17, 0, .035), pillow(fx, fy, .0, -.42, .20, .13, 0, .03), pillow(fx, fy, .20, .17, .26, .10, -18, .028), fx * 0], .008), 0) * smooth(0, .4, z)
    H = blur(h, 10); gy = -np.gradient(H, axis=0) * px; hollow = np.clip((blur(H, 40) - H) * 9, -.2, .2)
    vv = .50 + .20 * y - .10 * (1 - np.clip(y + .75, 0, 1)) * 2 - gy * .55 - hollow + cloth(a * np.sin(t) * R * 1.0, t * R)
    C = np.array(RED, float); out_ = np.where(vv[..., None] < .5, C[0] + (C[1] - C[0]) * np.clip(vv / .5, 0, 1)[..., None] ** .85, C[1] + (C[2] - C[1]) * np.clip((vv - .5) / .5, 0, 1)[..., None])
    out_ *= (1 - .34 * np.exp(-np.maximum(web, 0) / .016))[..., None]; g = np.clip(np.gradient(np.clip(-web, 0, .02), axis=0) * px, 0, 1); out_ = mix(out_, INK + (g * 46)[..., None] * np.array([1, .82, .82]), aa(web)[..., None])
    out_ *= (1 - .5 * np.exp(-np.maximum(e, 0) / .03))[..., None]  # the frame: black, a rounded rim with a cold light on its upper edge
    rim = np.minimum(-e, l); g = np.gradient(blur(np.sqrt(np.clip(np.minimum(rim, .03) / .03, 0, 1)) * .03, 5), axis=0) * px; frame = np.array([12, 12, 15.]) + (np.clip(g, 0, 1) * 74 + np.clip(-g, 0, 1) * 10)[..., None] * np.array([.94, .97, 1.08]); out_ = mix(out_, frame, aa(e)[..., None])
    deep = np.clip(-l / .05, 0, 1); q = np.clip((Y - 405) / 175, 0, 1)  # the lens: white cloth, a shade under the upper rim, a hint of blue below
    lens = mix(np.array([236, 239, 242.]), np.array([192, 203, 216.]), (smooth(.25, 1, q))[..., None]) * (.60 + .40 * smooth(0, 1, deep + .35 * q))[..., None] * (1 + .02 * np.sin(U * 1.9) * np.sin(Y * 1.9))[..., None]
    out_ = mix(out_, lens, aa(l)[..., None]); im = out_.reshape(SIZE, SS, SIZE, SS, 3).mean((1, 3)); Image.fromarray(im.clip(0, 255).round().astype(np.uint8)).save(f'{out}/web_head.png', optimize=True)


PARTS = dict(torso=torso, arm=lambda o: limb(o, 'arm', arm_side, arm_top, fist), leg=lambda o: limb(o, 'leg', leg_side, leg_top, sole), head=head)
if __name__ == '__main__':
    for p in sys.argv[2:] or PARTS: PARTS[p](sys.argv[1])
