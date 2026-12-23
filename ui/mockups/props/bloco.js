// Block kit for the street props and vehicles. Pure data: no three.js here, so tools/ can read the same models.
// Game space: studs, X right, Y up from the road or sidewalk, the front looks to -Z.
// A model is a list of blocks { s:[x,y,z], p:[x,y,z], q?:[x,y,z,w], c, m, k?, lamp?, g? } and of texts.
//   c  0xrrggbb, or { p:shade } = body paint times a shade
//   m  'P' paint, 'V' plastic, rubber, wood, 'M' metal, 'G' glass
//   k  'c' = cylinder along X, 'w' = wedge; nothing = box
//   lamp  name of a light that can be on or off;   g  group with its own axis (wheels)
export const P = shade => ({ p:shade });
export const C = {
  trim:0x1d1f22, rubber:0x141517, dark:0x0f1012, chrome:0x9b9da0, steel:0x7b7f83, steelDark:0x4b4f53, iron:0x3a3b3d, ironHi:0x484a4d, rust:0x5b4032,
  tyre:0x1b1c1e, tyreHi:0x26272a, rim:0x8d9093, glass:0x1a242a, lens:0xcfcabb, red:0x9c1f22, redDark:0x5e1518, amber:0xa8682a,
  seat:0x4c4a48, seatHi:0x5a5754, floor:0x2b2a2a, dash:0x25272a, liner:0x9b968c, white:0xc9c7bf, cream:0xbdb6a4, black:0x18191b,
  concrete:0x8b8c87, concreteDark:0x6f706c, wood:0x6a4e39, woodHi:0x7b5c44, woodDark:0x523c2c, galv:0x7f8386, galvDark:0x666a6d,
};
const norm = (x, y, z) => { const l = Math.hypot(x, y, z) || 1; return [x/l, y/l, z/l]; };
// turn from +Z to a direction, and a turn about one axis
export function aim(d) {
  const [x, y, z] = norm(...d);
  if (z < -.99999) return [0, 1, 0, 0];
  const w = Math.sqrt((1 + z)/2); return [-y/(2*w), x/(2*w), 0, w];
}
export const turn = (axis, a) => { const s = Math.sin(a/2), q = [0, 0, 0, Math.cos(a/2)]; q['xyz'.indexOf(axis)] = s; return q; };

export function kit() {
  const blocks = [], texts = [], groups = {};
  let group, origin = [0, 0, 0];
  const push = o => { if (group) { o.g = group; } blocks.push(o); return o; };
  // by size and centre
  const at = (sx, sy, sz, x, y, z, c, o = {}) => push({ s:[sx, sy, sz], p:[x - origin[0], y - origin[1], z - origin[2]], c, m:c.p ? 'P' : 'V', ...o });
  // by limits
  const b = (x0, x1, y0, y1, z0, z1, c, o) => at(Math.abs(x1 - x0), Math.abs(y1 - y0), Math.abs(z1 - z0), (x0 + x1)/2, (y0 + y1)/2, (z0 + z1)/2, c, o);
  // from p to q
  const bar = (p, q, t, c, o = {}) => { const d = q.map((v, i) => v - p[i]); return at(t, o.t2 || t, Math.hypot(...d), ...p.map((v, i) => v + d[i]/2), c, { ...o, q:aim(d) }); };
  const line = (pts, t, c, o) => { for (let i = 1; i < pts.length; i++) bar(pts[i - 1], pts[i], t, c, o); };
  // round bar in blocks: three crossed boxes
  const post = (w, y0, y1, x, z, c, o) => { for (const [a, e] of [[1, .52], [.52, 1], [.82, .82]]) at(w*a, y1 - y0 - (a === .82 ? 0 : .004), w*e, x, (y0 + y1)/2, z, c, o); };
  // a disc in rows of blocks, on axis x, y or z
  const disc = (axis, r, t, x, y, z, c, step = .2, o) => {
    const n = Math.max(3, Math.round(2*r/step)), h = 2*r/n;
    for (let i = 0; i < n; i++) {
      const u = -r + h*(i + .5), w = Math.max(step, Math.round(2*Math.sqrt(r*r - u*u)/step)*step);
      if (axis === 'y') at(w, t, h, x, y, z + u, c, o); else if (axis === 'x') at(t, h, w, x, y + u, z, c, o); else at(w, h, t, x, y + u, z, c, o);
    }
  };
  const cyl = (axis, d, len, x, y, z, c, o = {}) => at(len, d, d, x, y, z, c, { ...o, k:'c', q:axis === 'x' ? undefined : axis === 'y' ? turn('z', Math.PI/2) : turn('y', Math.PI/2) });
  // equal pieces about `step` long
  const run = (a, z, step, f) => { const n = Math.max(1, Math.round(Math.abs(z - a)/step)), w = (z - a)/n; for (let i = 0; i < n; i++) f(a + w*i, a + w*(i + 1), i, n); };
  const lamp = (sx, sy, sz, x, y, z, c, name, o) => at(sx, sy, sz, x, y, z, c, { lamp:name, ...o });
  // flat text; ry turns it (0 = seen from the front, -Z)
  const text = (w, h, x, y, z, ry, str, fg, o = {}) => texts.push({ w, h, p:[x, y, z], ry, str, fg, ...o });
  const both = f => { f(-1); f(1); };
  const part = (name, o, f) => { const g0 = group, o0 = origin; group = name; origin = groups[name] = o; f(); group = g0; origin = o0; };
  return { blocks, texts, groups, at, b, bar, line, post, disc, cyl, run, lamp, text, both, part };
}

// Side skins of a vehicle: rows from the sill up, cut by wheel arches and holes, joined while nothing changes.
//   rows [y0, y1, half width, colour];  front(y), rear(y) limits;  arches [{ z, y, r }];  hole(z, y) true = open;  nip(z, y) corners in plan
//   cuts  places along z where a panel must end (the edges of a door)
export function skins(K, { rows, front, rear, arches = [], hole = () => false, nip = () => 0, step = .2, long = 2.3, t = .32, sides = [-1, 1], cuts = [] }) {
  const near = (z, w) => { const c = cuts.find(c => Math.abs(c - z) <= w/2 + 1e-6); return c ?? z; };
  const top = z => { let y = 0; for (const a of arches) { const d = Math.abs(z - a.z); if (d < a.r) y = Math.max(y, a.y + Math.sqrt(a.r*a.r - d*d)); } return y; };
  for (const [y0, y1, half, c] of rows) for (const s of sides) {
    const ym = (y0 + y1)/2, z0 = front(ym), z1 = rear(ym), n = Math.round((z1 - z0)/step), w = (z1 - z0)/n;
    let from = 0, prev = null;
    for (let i = 0; i <= n; i++) {
      const z = z0 + (i + .5)*w, now = i === n || hole(z, ym, s) ? null : { y:Math.max(y0, Math.round(top(z)/.1)*.1), i:nip(z, ym) };
      if (prev && (!now || Math.abs(now.y - prev.y) > .01 || now.i !== prev.i || (i - from)*w > long || cuts.includes(near(z0 + i*w, w)))) {
        if (prev.y < y1 - .02) K.b(s*(half - prev.i - t), s*(half - prev.i), prev.y, y1, near(z0 + from*w, w), near(z0 + i*w, w), c);
        from = i;
      }
      if (!prev) from = i;
      prev = now;
    }
  }
}

// Blocks already placed that move together from now on (a door): `test(x, y, z)` looks at each centre, `at` is the hinge.
export function split(K, name, at, test) {
  K.groups[name] = at;
  for (const o of K.blocks) if (!o.g && test(...o.p)) { o.g = name; o.p = o.p.map((v, i) => v - at[i]); }
}

// Road wheel, axis X, round parts like the car's in the game. `out` = side the rim shows (+1 right).
export function wheel(K, { name, x, y, z, r, w, out, dual, holes = 8 }) {
  K.part(name, [x, y, z], () => {
    for (const dx of dual ? [0, -out*(w + .12)] : [0]) {
      K.cyl('x', r*2 - .1, w, x + dx, y, z, C.tyre, { m:'V' });
      for (let i = 0; i < 16; i++) { const a = i/16*Math.PI*2; K.at(w + .02, .14, r*.3, x + dx, y + Math.cos(a)*(r - .06), z + Math.sin(a)*(r - .06), C.tyreHi, { q:turn('x', a) }); }
      K.cyl('x', r*1.72, w + .04, x + dx, y, z, C.rubber);
    }
    const f = x + out*w/2, dish = dual ? -.22 : 0;
    K.cyl('x', r*1.34, .1, f + out*.0, y, z, C.rim, { m:'M' });
    K.cyl('x', r*1.16, .1, f + out*(.03 + dish*.2), y, z, 0x6d7073, { m:'M' });
    for (let i = 0; i < holes; i++) { const a = i/holes*Math.PI*2; K.at(.12, r*.17, r*.17, f + out*.05, y + Math.cos(a)*r*.44, z + Math.sin(a)*r*.44, C.dark, { q:turn('x', a) }); }
    K.cyl('x', r*.46, .2, f + out*.1, y, z, C.rim, { m:'M' });
    K.cyl('x', r*.26, .16, f + out*.2, y, z, C.steelDark, { m:'M' });
    for (let i = 0; i < 6; i++) { const a = i/6*Math.PI*2 + .3; K.at(.1, .09, .09, f + out*.2, y + Math.cos(a)*r*.185, z + Math.sin(a)*r*.185, C.steelDark, { q:turn('x', a), m:'M' }); }
    K.at(.08, .16, .07, f + out*.06, y + r*.6, z, C.chrome, { m:'M' }); // valve
  });
}
// dark inside of a wheel arch, with its lip
export function well(K, { z, y, r, half, deep, lip }) {
  K.both(s => {
    const n = Math.round(r*Math.PI/.24); for (let i = 0; i <= n; i++) { const a = Math.PI*i/n; K.at(.12, .13, .29, s*half, y + Math.sin(a)*(r + .02), z + Math.cos(a)*(r + .02), lip, { q:turn('x', Math.PI/2 - a) }); }
    K.run(z - r - .1, z + r + .1, .4, (p, q) => { const d = Math.min(r, Math.abs((p + q)/2 - z)), h = y + Math.sqrt(r*r - d*d) + .05; K.b(s*deep, s*(half - .1), h, h + .12, p, q, C.dark); });
    K.b(s*(deep - .1), s*deep, y - .2, y + r + .15, z - r - .1, z + r + .1, C.dark);
  });
}
