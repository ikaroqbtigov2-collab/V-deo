// The street furniture. Same outside sizes as the plain props of the city (CityKit), so nothing has to move.
// Y = 0 is the top of the sidewalk. Arms and fronts point to -Z (the road).
import { C, P, kit, turn, wheel } from './bloco.js';

const bolts = (K, x, z, r, y, n = 4) => { for (let i = 0; i < n; i++) { const a = Math.PI/4 + i*Math.PI*2/n; K.at(.16, .1, .16, x + Math.cos(a)*r, y, z + Math.sin(a)*r, C.steelDark, { m:'M' }); K.at(.08, .2, .08, x + Math.cos(a)*r, y + .08, z + Math.sin(a)*r, C.steel, { m:'M' }); } };

// ---- street lamp: cast base, fluted pole, bracket with scroll, cobra head ---------------------------------
export function lamp() {
  const K = kit(), { b, at, bar, both, post, line } = K, I = C.iron, H = C.ironHi;
  b(-.85, .85, 0, .12, -.85, .85, C.concrete); b(-.7, .7, .12, .26, -.7, .7, I); bolts(K, 0, 0, .78, .3);
  for (const [w, y0, y1, c] of [[1.3, .26, .5, I], [1.12, .5, .66, H], [1.0, .66, 1.9, I], [1.14, 1.9, 2.02, H], [.9, 2.02, 2.2, I], [.72, 2.2, 2.5, I]]) post(w, y0, y1, 0, 0, c);
  for (let i = 0; i < 8; i++) { const a = i*Math.PI/4; at(.12, 1.16, .08, Math.sin(a)*.51, 1.28, Math.cos(a)*.51, H, { q:turn('y', a) }); }
  b(-.24, .24, .85, 1.65, -.57, -.5, C.trim); b(-.05, .05, 1.2, 1.32, -.6, -.55, C.steel, { m:'M' });                             // service door
  post(.52, 2.5, 7.4, 0, 0, I); post(.44, 7.4, 13.2, 0, 0, I);
  for (const y of [2.6, 5.0, 7.4, 10.4, 13.2]) { post(.7, y - .07, y + .07, 0, 0, H); }
  for (const x of [-.2, .2]) for (const z of [-.2, .2]) b(x - .04, x + .04, 2.7, 13.1, z*1.12 - .04, z*1.12 + .04, H);
  post(.6, 13.2, 13.9, 0, 0, I); post(.4, 13.9, 15.2, 0, 0, I); post(.56, 15.2, 15.36, 0, 0, H); post(.3, 15.36, 15.62, 0, 0, I); post(.16, 15.62, 15.95, 0, 0, H);
  // bracket: two bars and a stepped scroll between them
  line([[0, 14.9, -.1], [0, 15.24, -.9], [0, 15.38, -1.8], [0, 15.36, -2.7]], .2, I); line([[0, 13.5, -.1], [0, 13.95, -.7], [0, 14.6, -1.3], [0, 15.2, -1.95]], .13, I);
  for (let i = 0; i < 11; i++) { const a = i/11*Math.PI*1.75 + .5, r = .36 - i*.012; at(.09, .09, .22, 0, 14.74 + Math.sin(a)*r, -.62 + Math.cos(a)*r, H, { q:turn('x', -a - Math.PI/2) }); }
  for (const z of [-.95, -1.55]) bar([0, 14.4 + (-z - .95)*.8, z], [0, 15.25 + (-z - .95)*.15, z], .08, H);
  // head
  post(.34, 15.16, 15.6, 0, -2.7, H); b(-.28, .28, 15.2, 15.5, -3.0, -2.6, I);
  for (const [w, z0, z1, y0, y1, c] of [[.86, -2.95, -4.5, 15.08, 15.34, I], [.7, -3.05, -4.35, 15.34, 15.5, H], [.44, -3.15, -4.1, 15.5, 15.62, I], [.98, -2.9, -4.58, 14.98, 15.08, C.trim]]) b(-w/2, w/2, y0, y1, z0, z1, c);
  for (let i = 0; i < 5; i++) b(-.38, .38, 15.5, 15.56, -3.2 - i*.2, -3.12 - i*.2, C.trim);
  at(.16, .22, .16, 0, 15.7, -3.35, 0x5d6a70);                                                                                        // light cell
  b(-.44, .44, 14.9, 14.98, -3.0, -4.5, C.steelDark, { m:'M' });
  for (let i = 0; i < 4; i++) both(s => K.lamp(.32, .06, .28, s*.2, 14.88, -3.2 - i*.36, 0xf0dcae, 'night'));
  b(-.46, .46, 14.8, 14.9, -2.98, -3.03, C.trim); b(-.46, .46, 14.8, 14.9, -4.47, -4.52, C.trim);
  // what a street leaves on a pole: notice, number plate, strap
  b(-.3, .3, 4.0, 4.7, -.36, -.3, C.steelDark, { m:'M' }); K.text(.56, .6, 0, 4.35, -.37, 0, '0412', '#d9d6cc', { bg:'#3b4247' });
  for (const y of [4.12, 4.58]) post(.6, y - .03, y + .03, 0, 0, C.steel, { m:'M' });
  b(.27, .31, 3.0, 3.9, -.2, .22, C.cream); b(.3, .325, 3.1, 3.3, -.14, .16, C.steelDark); for (let i = 0; i < 4; i++) b(.3, .322, 3.4 + i*.1, 3.44 + i*.1, -.14, .1 - (i % 2)*.08, C.concreteDark);
  return K;
}

// ---- traffic light: mast, long arm with bracing, two car heads with visors, one for people --------------------
export function traffic() {
  const K = kit(), { b, at, bar, both, post } = K, G = C.galvDark, GH = C.galv;
  b(-.95, .95, 0, .14, -.95, .95, C.concrete); b(-.7, .7, .14, .3, -.7, .7, G, { m:'M' }); bolts(K, 0, 0, .8, .34);
  post(1.0, .3, .5, 0, 0, G, { m:'M' }); post(.74, .5, 5.2, 0, 0, G, { m:'M' }); post(.64, 5.2, 11.6, 0, 0, G, { m:'M' }); post(.56, 11.6, 16.1, 0, 0, G, { m:'M' });
  for (const y of [5.2, 11.6]) post(.86, y - .08, y + .08, 0, 0, GH, { m:'M' }); post(.7, 16.1, 16.25, 0, 0, GH, { m:'M' }); post(.4, 16.25, 16.4, 0, 0, G, { m:'M' });
  for (let i = 0; i < 9; i++) post(.79, .8 + i*.32, .95 + i*.32, 0, 0, i % 2 ? 0xb9b6ac : 0x26282b);
  // control cabinet on the mast
  b(-.62, .62, 1.3, 3.5, .36, 1.12, 0x6c716f); b(-.68, .68, 3.5, 3.62, .32, 1.18, 0x5b605e); b(-.55, .55, 1.4, 3.4, 1.12, 1.16, 0x747977); for (let i = 0; i < 4; i++) b(-.35, .35, 1.6 + i*.12, 1.66 + i*.12, 1.15, 1.18, 0x4b504e); b(.36, .44, 2.3, 2.65, 1.15, 1.22, C.steelDark, { m:'M' }); b(-.42, -.1, 2.9, 3.2, 1.155, 1.175, 0xb08a34);
  // arm
  b(-.24, .24, 15.1, 15.62, -5.2, -.1, G, { m:'M' }); b(-.19, .19, 15.16, 15.56, -9.9, -5.2, G, { m:'M' }); b(-.3, .3, 15.04, 15.68, -5.3, -5.1, GH, { m:'M' }); b(-.22, .22, 15.12, 15.6, -10, -9.9, GH, { m:'M' });
  b(-.4, .4, 14.9, 15.8, -.5, -.3, GH, { m:'M' }); for (const x of [-.3, .3]) for (const y of [15.02, 15.68]) at(.12, .12, .12, x, y, -.54, C.steel, { m:'M' });
  bar([0, 13.4, -.2], [0, 15.1, -3.2], .2, G, { m:'M' }); for (let i = 0; i < 6; i++) b(-.05, .05, 15.62, 15.7, -1 - i*1.5, -.4 - i*1.5, C.rubber);
  // a head: backboard, three sections, lens in rows, deep visor
  const head = (x, y, z, face, names) => {                         // face -1 looks to -X, +1 to +X, 0 to -Z
    const put = (sx, sy, sz, dx, dy, dz, c, o) => face === 0 ? at(sx, sy, sz, x + dx, y + dy, z + dz, c, o) : at(sz, sy, sx, x - face*dz, y + dy, z + dx, c, o);
    put(1.75, 4.5, .1, 0, 0, .02, 0x202326); for (const s of [-1, 1]) put(.09, 4.5, .05, s*.83, 0, -.05, 0xb8b4a6); for (const s of [-1, 1]) put(1.75, .09, .05, 0, s*2.2, -.05, 0xb8b4a6);
    [[1.25, 'red'], [0, 'amber'], [-1.25, 'green']].forEach(([dy, n]) => {
      put(1.2, 1.18, .6, 0, dy, -.3, C.trim); put(1.24, .05, .62, 0, dy - .61, -.3, C.dark); put(.94, .94, .05, 0, dy, -.61, C.dark);
      const col = { red:0xb5352c, amber:0xc08a2c, green:0x3b9a62 }[n];
      for (let i = 0; i < 6; i++) { const u = -.4 + .133*(i + .5), w = 2*Math.sqrt(Math.max(.02, .16 - u*u)); put(Math.max(.3, w), .125, .07, 0, dy + u, -.66, col, { lamp:names[n] }); }
      put(1.04, .07, .7, 0, dy + .52, -.96, C.trim); for (const s of [-1, 1]) { put(.07, .72, .62, s*.5, dy + .2, -.92, C.trim); put(.07, .34, .3, s*.5, dy - .3, -.76, C.trim); }
    });
    for (const s of [-1, 1]) for (const dy of [.62, -.62]) put(.06, .16, .16, s*.63, dy, -.3, C.steelDark, { m:'M' });
  };
  const ns = { red:'ns.red', amber:'ns.amber', green:'ns.green' }, ew = { red:'ew.red', amber:'ew.amber', green:'ew.green' };
  head(-.3, 13.6, -9, -1, ns); for (const y of [14.7, 15.5]) b(-.34, .34, y - .07, y + .07, -9.14, -8.86, C.steelDark, { m:'M' }); b(-.22, -.04, 12, 15.8, -9.1, -8.9, C.steelDark, { m:'M' });
  head(0, 9.9, -.62, 0, ew); for (const y of [8.4, 11.4]) { b(-.12, .12, y - .08, y + .08, -.62, -.2, C.steelDark, { m:'M' }); post(.76, y - .07, y + .07, 0, 0, C.steel, { m:'M' }); }
  // light for people, with its button below
  b(.4, 1.3, 6.1, 8.0, -.42, .3, C.trim); b(.32, .44, 6.3, 7.8, -.12, .12, C.steelDark, { m:'M' });
  for (const [y, c, n] of [[7.52, 0xb5352c, 'ped.red'], [6.58, 0x3b9a62, 'ped.green']]) {
    b(.48, 1.22, y - .38, y + .38, -.47, -.42, C.dark); b(.46, 1.24, y + .38, y + .44, -.86, -.42, C.trim); for (const x of [.48, 1.22]) b(x - .03, x + .03, y - .1, y + .4, -.8, -.42, C.trim);
    const o = { lamp:n }; at(.13, .13, .05, .85, y + .27, -.49, c, o); at(.2, .26, .05, .85, y + .06, -.49, c, o); if (n === 'ped.red') { at(.07, .26, .05, .8, y - .2, -.49, c, o); at(.07, .26, .05, .9, y - .2, -.49, c, o); } else { at(.07, .28, .05, .77, y - .2, -.49, c, { ...o, q:turn('z', -.4) }); at(.07, .28, .05, .94, y - .2, -.49, c, { ...o, q:turn('z', .4) }); }
  }
  b(-.24, .24, 3.7, 4.5, -.56, -.34, 0xa8842f); b(-.24, .24, 4.5, 4.56, -.6, -.34, 0x8a6c26); at(.24, .24, .08, 0, 3.96, -.59, C.steel, { m:'M' }); b(-.16, .16, 4.18, 4.42, -.58, -.55, C.trim);
  K.text(3.9, .74, .28, 15.36, -6.6, -Math.PI/2, 'Av. Central', '#dfdcd1', { bg:'#2c4a3a' }); b(.18, .26, 14.98, 15.74, -8.6, -4.6, 0x25382f);
  return K;
}

// ---- bus stop: steel frame, glass in panes, slatted seat, lit map case, pole with the lines ----------------
export function busStop() {
  const K = kit(), { b, at, bar, both, run } = K, M = C.iron;
  b(-5, 5, 0, .06, -1.6, 1.9, C.concreteDark); for (let i = 0; i < 9; i++) b(-4.6 + i*1.05, -3.7 + i*1.05, .05, .1, -1.55, -1.1, 0xa58a45); for (let i = 0; i < 9; i++) for (let j = 0; j < 3; j++) b(-4.5 + i*1.05, -4.36 + i*1.05, .1, .13, -1.5 + j*.15, -1.42 + j*.15, 0x8d7538);
  for (const x of [-4.7, 0, 4.7]) { b(x - .2, x + .2, .06, 7.9, 1.42, 1.78, M); b(x - .42, x + .42, .06, .16, 1.2, 2.0, C.steelDark, { m:'M' }); for (const s of [-1, 1]) at(.1, .1, .1, x + s*.32, .2, 1.3, C.steel, { m:'M' }); b(x - .12, x + .12, 7.9, 8.12, -1.5, 1.75, M); bar([x, 6.9, 1.45], [x, 7.9, .1], .16, M); }
  // glass back in four panes, with frame and dots at eye height
  for (const y of [1.0, 6.9]) b(-4.6, 4.6, y - .09, y + .09, 1.5, 1.7, M); b(-4.6, 4.6, 3.96, 4.06, 1.54, 1.66, M);
  for (const [p, q] of [[-4.5, -2.4], [-2.3, -.2], [.2, 2.3], [2.4, 4.5]]) { b(p, q, 1.09, 3.96, 1.58, 1.62, 0x3c4a52, { m:'G' }); b(p, q, 4.06, 6.81, 1.58, 1.62, 0x3c4a52, { m:'G' }); for (let i = 0; i < 6; i++) at(.16, .1, .03, p + .25 + i*.32, 4.9, 1.565, 0xb8b6ab); }
  for (const x of [-2.35, 2.35]) b(x - .05, x + .05, 1.09, 6.8, 1.54, 1.66, M);
  // roof: gutter, panels with ribs, light line
  b(-5.05, 5.05, 8.12, 8.3, -1.7, 2.1, M); b(-4.95, 4.95, 8.3, 8.42, -1.6, 2.0, C.ironHi); b(-5.1, 5.1, 8.02, 8.4, -1.86, -1.7, C.trim); b(-5.1, 5.1, 8.02, 8.4, 2.06, 2.2, C.trim); both(s => b(s*5.05, s*5.17, 8.02, 8.4, -1.86, 2.2, C.trim));
  for (let i = 0; i < 9; i++) b(-4.55 + i*1.1, -4.43 + i*1.1, 8.42, 8.5, -1.55, 1.95, M); for (const x of [-2.35, 2.35]) { b(x - 1.7, x + 1.7, 8.02, 8.12, -.1, .3, C.steelDark, { m:'M' }); K.lamp(3.2, .05, .24, x, 8.0, .1, 0xe9e4d4, 'night'); }
  b(4.8, 4.95, .1, 8.0, 1.95, 2.1, C.steelDark, { m:'M' });
  // seat of slats on brackets, with an arm rest in the middle
  for (const z of [.42, .72, 1.02, 1.32]) b(-4.3, 1.7, 1.86, 1.98, z - .12, z + .12, z === .72 ? C.woodHi : C.wood); for (const x of [-3.7, -1.3, 1.1]) { b(x - .1, x + .1, 1.7, 1.86, .3, 1.5, M); bar([x, 1.72, .4], [x, 1.1, 1.45], .12, M); }
  for (const x of [-2.5, -.1]) { b(x - .05, x + .05, 1.98, 2.75, .4, .5, M); b(x - .05, x + .05, 2.7, 2.8, .4, 1.4, M); }
  // map case at the right end
  const X = 4.72; b(X - .22, X + .22, .7, 7.1, -1.2, 1.3, M); both(s => { b(X + s*.2, X + s*.27, 1.0, 6.8, -1.05, 1.15, C.trim); K.lamp(.03, 5.5, 2.0, X + s*.285, 3.9, .05, 0xc9c5b6, 'night'); });
  both(s => { const at2 = (y, z, h, w, c) => at(.02, h, w, X + s*.31, y, z, c); at2(6.25, .05, .5, 1.8, 0x2c3b4a); at2(4.6, .05, .08, 1.7, 0x9a4a3a); at2(4.1, -.4, 1.0, .08, 0x9a4a3a); at2(3.9, .2, .08, 1.3, 0x35586e); at2(4.5, .45, 1.3, .08, 0x35586e); at2(3.4, .05, .08, 1.6, 0x4d6b4e); for (const [y, z] of [[4.6, -.6], [4.6, .45], [3.9, .45], [3.4, -.4], [3.9, -.4], [3.4, .6]]) at(.03, .17, .17, X + s*.32, y, z, C.trim); for (let i = 0; i < 5; i++) at2(2.7 - i*.22, -.15 - (i % 2)*.12, .08, 1.35 - (i % 2)*.25, 0x77756c); K.text(1.7, .36, X + s*.325, 6.25, .05, s > 0 ? -Math.PI/2 : Math.PI/2, 'Linhas', '#e2dfd4'); });
  both(s => b(X + s*.1, X + s*.2, .06, .7, -.9, -.7, M)); b(X - .1, X + .1, .06, .7, .8, 1.0, M);
  // pole with the stop sign
  K.post(.26, .06, 10.6, -4.7, -1.2, M); K.post(.6, .06, .16, -4.7, -1.2, C.steelDark, { m:'M' }); b(-5.55, -3.85, 9.0, 10.5, -1.34, -1.24, C.trim); b(-5.48, -3.92, 9.07, 10.43, -1.38, -1.33, 0x2c4660); b(-5.48, -3.92, 9.07, 10.43, -1.16, -1.11, 0x2c4660); b(-5.55, -3.85, 9.0, 10.5, -1.17, -1.06, C.trim); b(-5.48, -3.92, 9.07, 10.43, -1.06, -1.02, 0x2c4660);
  for (const [z, d] of [[-1.4, 1], [-1.0, -1]]) { at(1.0, .62, .03, -4.7, 9.86, z, 0xdedbd0); at(.86, .22, .035, -4.7, 9.94, z, 0x2c4660); for (const x of [-.28, .28]) at(.18, .1, .03, -4.7 + x, 9.52, z, 0xdedbd0); for (const x of [-.36, .36]) at(.1, .08, .036, -4.7 + x, 9.66, z, 0x2c4660); K.text(1.3, .26, -4.7, 9.27, z - d*.0, d > 0 ? 0 : Math.PI, 'Parada', '#dedbd0'); }
  for (const [i, t] of ['132', '47', '208'].entries()) { b(-5.3, -4.1, 8.4 - i*.5, 8.82 - i*.5, -1.36, -1.26, C.cream); K.text(1.1, .36, -4.7, 8.61 - i*.5, -1.37, 0, t, '#24292d'); }
  return K;
}

// ---- newsstand: ribbed sides, open hatch as awning, counter, racks, drawer of papers -------------------------
export function newsstand() {
  const K = kit(), { b, at, bar, both, run } = K, G = 0x33483d, H = 0x3b5246, D = 0x26362e;
  b(-3.6, 3.6, 0, .24, -1.8, 1.8, C.concreteDark); b(-3.5, 3.5, .24, .44, -1.7, 1.7, C.trim);
  b(-3.4, 3.4, .44, 5.1, 1.5, 1.62, D); both(s => { b(s*3.3, s*3.42, .44, 5.1, -1.6, 1.6, G); run(-1.45, 1.45, .36, (a, z) => b(s*3.4, s*3.5, .7, 4.8, a + .05, z - .05, H)); for (const z of [-1.62, 1.62]) b(s*3.28, s*3.56, .44, 5.2, z - .12, z + .12, D); for (const y of [.6, 4.92]) b(s*3.4, s*3.53, y - .12, y + .12, -1.6, 1.6, D); for (let i = 0; i < 4; i++) b(s*3.48, s*3.54, 3.9 + i*.18, 3.98 + i*.18, .5, 1.3, C.dark); });
  run(-3.2, 3.2, .4, (a, z) => b(a + .05, z - .05, .7, 4.8, 1.6, 1.7, H)); b(-3.42, 3.42, 4.8, 5.1, 1.55, 1.74, D); b(-1.0, 1.0, .5, 4.6, 1.68, 1.76, G); b(.7, .82, 2.4, 2.75, 1.74, 1.82, C.steel, { m:'M' }); for (const y of [1.1, 3.9]) b(-1.12, -.92, y - .14, y + .14, 1.7, 1.8, C.steelDark, { m:'M' });
  // front: panel, counter, side racks
  b(-3.3, 3.3, .44, 1.9, -1.62, -1.5, G); for (const [p, q] of [[-3.1, -1.1], [-.95, .95], [1.1, 3.1]]) { b(p, q, .62, 1.72, -1.68, -1.6, H); b(p + .12, q - .12, .74, 1.6, -1.71, -1.66, G); }
  b(-3.45, 3.45, 1.9, 2.04, -2.0, -.9, C.wood); b(-3.45, 3.45, 1.84, 1.9, -2.03, -1.9, C.woodDark);
  const INK = [0x7a3a34, 0x3c5468, 0xb3a98f, 0x5c6b52, 0x8a7443, 0x4a4650, 0x9d9a90, 0x6b4a3a]; let n = 0;
  const cover = (x, y, z, w = .5, h = .66, tilt = .16) => { const c = INK[(n*5 + 2) % INK.length], d = INK[(n*3 + 5) % INK.length]; at(w, h, .05, x, y, z, c, { q:turn('x', tilt) }); at(w*.8, h*.16, .02, x, y + h*.32, z - .035 + tilt*h*.32, 0xd3cfc2, { q:turn('x', tilt) }); at(w*.62, h*.38, .02, x, y - h*.1, z - .035 - tilt*h*.1, d, { q:turn('x', tilt) }); n++; };
  for (let r = 0; r < 4; r++) { const y = 2.55 + r*.6, z = .25 + r*.25; b(-3.2, 3.2, y - .4, y - .33, z - .28, z + .05, C.steelDark, { m:'M' }); b(-3.2, 3.2, y - .33, y - .22, z - .28, z - .25, C.steel, { m:'M' }); for (let i = 0; i < 11; i++) if ((i + r*3) % 9 !== 4) cover(-2.95 + i*.59, y - .03, z - .16); }
  for (let i = 0; i < 4; i++) { const x = -2.8 + i*.95; for (let j = 0; j < 4 + i % 2*2; j++) at(.72, .05, .5, x + (j % 3 - 1)*.02, 2.07 + j*.055, -1.5, j % 2 ? 0xc3bfb2 : 0xb2aea2); at(.6, .02, .12, x, 2.31 + (i % 2)*.11 - .04, -1.62, 0x3a3d40); }
  b(1.6, 2.5, 2.04, 2.4, -1.5, -.9, C.trim); b(1.7, 2.4, 2.4, 2.44, -1.45, -1.0, C.steelDark); b(2.7, 3.2, 2.04, 2.7, -1.4, -1.0, 0x5b4a3a); for (let i = 0; i < 6; i++) at(.1, .2, .1, 2.78 + i*.07, 2.78 + (i % 2)*.05, -1.25 + (i % 3)*.09, INK[i]);
  // raised hatch, its arms, lamp under it
  bar([0, 5.05, -1.55], [0, 5.55, -3.1], 6.7, H, { t2:.12 }); for (const x of [-3.1, -1.05, 1.05, 3.1]) bar([x, 5.0, -1.6], [x, 5.48, -3.08], .12, D); b(-3.4, 3.4, 5.38, 5.62, -3.2, -3.06, D); both(s => { bar([s*3.2, 3.6, -1.65], [s*3.2, 5.3, -2.8], .1, C.steel, { m:'M' }); at(.16, .16, .16, s*3.2, 3.6, -1.68, C.steelDark, { m:'M' }); }); K.lamp(5.6, .07, .18, 0, 4.92, -1.45, 0xefe0b8, 'night'); b(-2.9, 2.9, 4.95, 5.05, -1.58, -1.34, C.trim);
  // roof: slab, gutter, ribs, sign
  b(-3.85, 3.85, 5.1, 5.3, -1.95, 1.95, D); b(-3.95, 3.95, 5.3, 5.5, -2.05, 2.05, G); b(-3.7, 3.7, 5.5, 5.66, -1.8, 1.8, D); for (let i = 0; i < 9; i++) b(-3.4 + i*.85, -3.28 + i*.85, 5.66, 5.74, -1.75, 1.75, G);
  b(-2.7, 2.7, 5.74, 6.74, -1.75, -1.5, C.trim); b(-2.6, 2.6, 5.82, 6.66, -1.79, -1.74, 0x2b302e); for (const x of [-2.2, 2.2]) bar([x, 6.5, -1.5], [x, 5.7, -.6], .1, C.steelDark, { m:'M' }); K.text(4.6, .7, 0, 6.24, -1.81, 0, 'Banca Central', '#cfc4a4'); at(.9, .5, .9, 2.4, 5.98, .7, C.cream); at(.66, .04, .66, 2.4, 6.25, .7, C.dark);
  // side: racks with papers, ice chest
  for (let r = 0; r < 3; r++) for (let i = 0; i < 3; i++) { const c = INK[(r*4 + i*3) % 8]; at(.05, .72, .56, -3.6, 1.7 + r*.95, -.85 + i*.75, c); at(.02, .12, .44, -3.635, 1.94 + r*.95, -.85 + i*.75, 0xd3cfc2); at(.02, .26, .36, -3.635, 1.62 + r*.95, -.85 + i*.75, INK[(r*3 + i*5 + 1) % 8]); at(.12, .06, .66, -3.6, 1.3 + r*.95, -.85 + i*.75, C.steelDark, { m:'M' }); }
  return K;
}

// ---- bench ----------------------------------------------------------------------------------------------
export function bench() {
  const K = kit(), { b, at, bar, both } = K, M = C.iron;
  for (const x of [-2.55, 0, 2.55]) {                               // cast legs: foot, curl, arm
    b(x - .14, x + .14, 0, .1, -.95, -.45, M); b(x - .14, x + .14, 0, .1, .55, 1.1, M); bar([x, .1, -.7], [x, .85, -.5], .2, M); bar([x, .85, -.5], [x, 1.42, -.72], .18, M); bar([x, .1, .82], [x, .9, .5], .2, M); bar([x, .9, .5], [x, 1.42, .55], .18, M); bar([x, .8, -.5], [x, .8, .52], .14, C.ironHi); bar([x, 1.42, -.85], [x, 1.42, .75], .18, M);
    bar([x, 1.4, .6], [x, 3.4, 1.12], .18, M); at(.24, .16, .24, x, 3.46, 1.14, C.ironHi); for (const z of [-.72, .82]) at(.12, .08, .12, x + .1, .14, z, C.steel, { m:'M' });
    if (x) { bar([x, 1.42, -.72], [x, 2.35, -.74], .14, M); bar([x, 2.35, -.82], [x, 2.3, .8], .18, C.ironHi); at(.18, .2, .2, x, 2.26, -.84, M); }
  }
  [-.72, -.42, -.12, .18, .48].forEach((z, i) => { b(-3, 3, 1.5, 1.62, z - .125, z + .125, [C.wood, C.woodHi, C.wood, C.woodDark, C.wood][i]); for (const x of [-2.55, 0, 2.55]) at(.09, .03, .09, x, 1.63, z, C.steel, { m:'M' }); });
  for (let i = 0; i < 4; i++) { const y = 2.05 + i*.36, z = .74 + (y - 2.05)*.26; at(6, .28, .12, 0, y, z - .1, [C.woodHi, C.wood, C.woodDark, C.wood][i], { q:turn('x', .25) }); for (const x of [-2.55, 0, 2.55]) at(.09, .09, .04, x, y, z - .17, C.steel, { m:'M' }); }
  b(-.5, .5, 2.95, 3.12, .86, .92, 0x8a7443, { m:'M' });
  return K;
}

// ---- litter bin ---------------------------------------------------------------------------------------------
export function bin() {
  const K = kit(), { b, at, post } = K, G = 0x2f3f37, H = 0x394c43;
  post(1.7, 0, .12, 0, 0, C.concreteDark); post(1.5, .12, .34, 0, 0, C.trim); post(1.36, .34, 2.75, 0, 0, C.dark);
  for (let i = 0; i < 16; i++) { const a = i/16*Math.PI*2; at(.2, 2.3, .09, Math.sin(a)*.8, 1.55, Math.cos(a)*.8, i % 2 ? G : H, { q:turn('y', a) }); }
  for (const y of [.42, 1.55, 2.68]) for (let i = 0; i < 16; i++) { const a = (i + .5)/16*Math.PI*2; at(.35, .13, .08, Math.sin(a)*.86, y, Math.cos(a)*.86, y === 1.55 ? C.iron : G, { q:turn('y', a) }); }
  for (let i = 0; i < 4; i++) { const a = i*Math.PI/2 + Math.PI/4; at(.16, .72, .16, Math.sin(a)*.66, 3.05, Math.cos(a)*.66, C.iron); }
  post(1.5, 3.35, 3.46, 0, 0, G); post(1.78, 3.46, 3.6, 0, 0, C.iron); post(1.4, 3.6, 3.74, 0, 0, G); post(.9, 3.74, 3.84, 0, 0, C.iron); post(.3, 3.84, 3.96, 0, 0, C.ironHi);
  at(.6, .34, .5, .1, 2.86, -.1, 0x8b877b, { q:turn('y', .5) }); at(.3, .22, .3, -.34, 2.86, .24, 0x6b4a3a, { q:turn('y', -.4) }); at(.2, .4, .2, .3, 2.94, .32, 0x4f6a70);
  b(-.36, .36, 1.75, 2.35, -.95, -.9, C.cream); K.text(.6, .3, 0, 2.05, -.96, 0, 'Lixo', '#2f3b34'); at(.22, .24, .06, .62, 3.4, -.72, C.steelDark, { m:'M' });
  return K;
}

// ---- hydrant ------------------------------------------------------------------------------------------------
export function hydrant() {
  const K = kit(), { b, at, post, cyl, both } = K, R = 0x7e2a26, D = 0x642220, H = 0x8c332d;
  post(1.5, 0, .1, 0, 0, C.concreteDark); post(1.3, .1, .3, 0, 0, D); bolts(K, 0, 0, .52, .33, 6); post(.86, .3, .5, 0, 0, R); post(.76, .5, 1.75, 0, 0, R);
  for (let i = 0; i < 8; i++) { const a = i*Math.PI/4; at(.1, 1.0, .06, Math.sin(a)*.385, 1.1, Math.cos(a)*.385, H, { q:turn('y', a) }); }
  post(1.0, 1.75, 1.9, 0, 0, D); post(.86, 1.9, 2.3, 0, 0, R); post(1.06, 2.3, 2.42, 0, 0, D); for (let i = 0; i < 6; i++) { const a = i*Math.PI/3; at(.1, .08, .1, Math.sin(a)*.46, 2.46, Math.cos(a)*.46, C.steel, { m:'M' }); }
  post(.88, 2.42, 2.62, 0, 0, H); post(.66, 2.62, 2.8, 0, 0, R); post(.4, 2.8, 2.92, 0, 0, H); post(.24, 2.92, 3.12, 0, 0, C.steelDark, { m:'M' });
  both(s => { K.disc('x', .28, .3, s*.5, 1.5, 0, R, .14); K.disc('x', .34, .1, s*.62, 1.5, 0, D, .14); K.disc('x', .25, .16, s*.74, 1.5, 0, C.cream, .125); at(.12, .14, .14, s*.86, 1.5, 0, C.steelDark, { m:'M' }); });
  K.disc('z', .36, .34, 0, 1.42, -.5, R, .144); K.disc('z', .43, .1, 0, 1.42, -.66, D, .143); K.disc('z', .33, .2, 0, 1.42, -.8, C.cream, .132); at(.16, .16, .12, 0, 1.42, -.95, C.steelDark, { m:'M' });
  for (let i = 0; i < 6; i++) at(.07, .12, .05, .42 - .02*(i % 2), 1.22 - i*.1, -.24 - i*.085, C.steel, { m:'M', q:turn('y', i % 2 ? .8 : 0) });
  return K;
}

// ---- street name sign ------------------------------------------------------------------------------------------
export function sign() {
  const K = kit(), { b, at, post } = K, M = C.iron, G = 0x2c4a3a;
  post(.9, 0, .12, 0, 0, C.concreteDark); post(.66, .12, .4, 0, 0, M); post(.5, .4, .9, 0, 0, C.ironHi); post(.34, .9, 10.1, 0, 0, M); for (const y of [3.2, 6.4]) post(.46, y - .06, y + .06, 0, 0, C.ironHi);
  post(.46, 10.1, 10.25, 0, 0, C.ironHi); b(-3.5, 3.5, 10.2, 11.5, -.13, .13, C.trim); for (const s of [-1, 1]) { b(-3.42, 3.42, 10.28, 11.42, s*.12, s*.15, 0xc3c0b5); b(-3.34, 3.34, 10.36, 11.34, s*.14, s*.17, G); K.text(5.9, .66, 0, 10.93, s*.18, s < 0 ? 0 : Math.PI, 'R. da Paz', '#dfdcd1', { fit:'left' }); K.text(1.6, .3, -s*-2.3, 10.52, s*.18, s < 0 ? 0 : Math.PI, 'Centro', '#a9b8ad'); }
  post(.4, 11.5, 11.66, 0, 0, M); post(.22, 11.66, 11.9, 0, 0, C.ironHi); for (const s of [-1, 1]) for (const y of [10.45, 11.25]) at(.5, .14, .4, 0, y, 0, C.steelDark, { m:'M' });
  // no parking plate lower on the same post
  b(-.75, .75, 6.9, 8.9, -.26, -.2, 0xc3c0b5); K.disc('z', .56, .05, 0, 8.16, -.28, 0x9c2f2a, .14); K.disc('z', .42, .05, 0, 8.16, -.31, 0x33506a, .14); at(.14, .92, .04, 0, 8.16, -.345, 0x9c2f2a, { q:turn('z', Math.PI/4) }); K.text(1.3, .26, 0, 7.3, -.27, 0, 'Seg. a sáb.', '#2a2f33'); for (const y of [7.1, 8.7]) post(.44, y - .05, y + .05, 0, 0, C.steel, { m:'M' });
  return K;
}

// ---- shipping container ----------------------------------------------------------------------------------------
export function container() {
  const K = kit(), { b, at, both, run } = K, X = 4, Y = 8.6, Z = 10;
  both(s => { for (const z of [-1, 1]) b(s*(X - .36), s*X, .1, Y - .1, z*(Z - .36), z*Z, P(.86)); for (const [y0, y1] of [[.1, .55], [Y - .42, Y - .1]]) b(s*(X - .28), s*(X - .02), y0, y1, -Z + .3, Z - .3, P(.84));
    for (const z of [-1, 1]) for (const y of [0, Y - .5]) { b(s*(X - .46), s*(X + .02), y, y + .5, z*(Z - .52), z*(Z + .02), C.steelDark, { m:'M' }); b(s*(X + .015), s*(X + .03), y + .14, y + .36, z*(Z - .38), z*(Z - .16), C.dark); b(s*(X - .32), s*(X - .1), y + .14, y + .36, z*(Z + .01), z*(Z + .03), C.dark); }
    b(s*(X - .3), s*(X - .2), .5, Y - .4, -Z + .3, Z - .3, P(.9)); run(-Z + .42, Z - .42, .56, (a, z, i) => b(s*(X - .22), s*(X - .06), .55, Y - .42, a + .1, z - .14, P(1 + (i % 3)*.02)));
    for (const z of [-2.6, 1.5]) { b(s*(X - .1), s*(X - .02), .12, .5, z - .5, z + .5, C.dark); }
    K.text(5.6, 1.1, s*(X - .035), 6.6, s*-4.4, s > 0 ? -Math.PI/2 : Math.PI/2, 'Atlântico', '#cfcbbd'); K.text(3.4, .5, s*(X - .035), 7.4, s*5.6, s > 0 ? -Math.PI/2 : Math.PI/2, 'HUBU 204 118 3', '#cfcbbd'); K.text(1.6, .36, s*(X - .035), 6.95, s*6.5, s > 0 ? -Math.PI/2 : Math.PI/2, '22G1', '#cfcbbd'); });
  b(-X + .3, X - .3, Y - .3, Y - .16, -Z + .3, Z - .3, P(.92)); run(-Z + .5, Z - .5, .8, (a, z) => b(-X + .4, X - .4, Y - .16, Y - .06, a + .14, z - .2, P(1.05))); b(-X + .3, X - .3, .3, .5, -Z + .3, Z - .3, C.floor); for (let i = 0; i < 9; i++) b(-X + .3, X - .3, .12, .3, -8.6 + i*2.15, -8.4 + i*2.15, C.iron);
  b(-X + .3, X - .3, .5, Y - .4, Z - .24, Z - .14, P(.9)); run(-X + .5, X - .5, .56, (a, z) => b(a + .1, z - .14, .6, Y - .45, Z - .18, Z - .02, P(1))); for (const y of [[.1, .55], [Y - .42, Y - .1]]) { b(-X + .3, X - .3, y[0], y[1], Z - .28, Z - .01, P(.84)); b(-X + .3, X - .3, y[0], y[1], -Z + .01, -Z + .28, P(.84)); }
  // doors: panels, hinges, four lock rods with handles, plate
  for (const s of [-1, 1]) { b(s*.06, s*3.62, .6, Y - .46, -Z + .1, -Z + .24, P(.96)); for (let i = 0; i < 4; i++) b(s*.3, s*3.4, .95 + i*1.85, 2.45 + i*1.85, -Z + .02, -Z + .12, P(1.03)); for (const [p, q] of [[.06, .22], [3.48, 3.62]]) b(s*p, s*q, .6, Y - .46, -Z - .01, -Z + .14, P(.9)); for (let i = 0; i < 4; i++) { const y = 1.2 + i*2; b(s*3.5, s*3.86, y - .14, y + .14, -Z - .08, -Z + .04, C.steelDark, { m:'M' }); }
    for (const x of [.75, 2.55]) { K.post(.14, .35, Y - .2, s*x, -Z - .1, C.galv, { m:'M' }); for (const y of [.42, 1.1, 4.4, 7.4, Y - .32]) b(s*x - .17, s*x + .17, y - .09, y + .09, -Z - .16, -Z + .02, C.steelDark, { m:'M' }); b(s*(x - .02), s*(x + (x < 1 ? .85 : -.85)), 3.3, 3.42, -Z - .22, -Z - .14, C.galv, { m:'M' }); b(s*(x + (x < 1 ? .6 : -.6)) - .14, s*(x + (x < 1 ? .6 : -.6)) + .14, 3.16, 3.56, -Z - .16, -Z - .02, C.steelDark, { m:'M' }); } }
  b(-.05, .05, .6, Y - .46, -Z + .0, -Z + .1, C.rubber); K.text(1.5, .3, 1.65, 7.2, -Z + .01, 0, 'HUBU 204 118 3', '#cfcbbd'); K.text(1.0, .28, 1.65, 6.85, -Z + .01, 0, '22G1', '#cfcbbd'); for (let i = 0; i < 4; i++) b(1.05, 2.25 - (i % 2)*.3, 5.9 - i*.18, 5.98 - i*.18, -Z + .0, -Z + .03, 0xb7b3a6); b(-2.2, -1.3, 1.5, 2.1, -Z - .0, -Z + .03, C.galv, { m:'M' });
  // rust where water stays
  for (const [x, z, w, h] of [[1, -7.2, .7, .3], [1, 3.4, 1.1, .22], [-1, -3.1, .9, .26], [-1, 6.8, .6, .34]]) b(x*(X - .05), x*(X - .01), .56, .56 + h, z, z + w, C.rust);
  return K;
}

// ---- tree: trunk in twisted steps, branches, leaves in clumps ---------------------------------------------------
export function tree() {
  const K = kit(), { b, at, bar, both } = K; let r = 11; const rnd = () => { r = (r*16807) % 2147483647; return r/2147483647; };
  // grate and earth
  b(-1.9, 1.9, 0, .06, -1.9, 1.9, 0x4a4138); for (const s of [-1, 1]) { b(-2.05, 2.05, 0, .14, s*1.9, s*2.05, C.iron); b(s*1.9, s*2.05, 0, .14, -2.05, 2.05, C.iron); } for (let i = 0; i < 9; i++) { const z = -1.65 + i*.412; for (const s of [-1, 1]) { if (Math.abs(z) < .85) b(s*.9, s*1.9, .06, .12, z - .07, z + .07, C.iron); } if (Math.abs(z) >= .85) b(-1.9, 1.9, .06, .12, z - .07, z + .07, C.iron); }
  const bark = [0x54443a, 0x5e4d41, 0x4b3d34]; let x = 0, z = 0;
  for (let i = 0; i < 12; i++) { const w = 1.25 - i*.045 + (i === 0 ? .5 : i === 1 ? .22 : 0), y = .06 + i*.52; x += (rnd() - .45)*.09; z += (rnd() - .5)*.09; at(w, .56, w*.8, x, y + .26, z, bark[i % 3], { q:turn('y', i*.23) }); at(w*.8, .56, w, x, y + .26, z, bark[(i + 1) % 3], { q:turn('y', i*.23) }); }
  for (let i = 0; i < 5; i++) { const a = i*1.257 + .3; bar([Math.cos(a)*.4, .4, Math.sin(a)*.4], [Math.cos(a)*1.15, .08, Math.sin(a)*1.15], .3, bark[i % 3]); }
  const leaf = [0x3f5638, 0x4a6340, 0x354a31, 0x557047, 0x445c3a], tips = [];
  for (let i = 0; i < 8; i++) { const a = i*.785 + .4*rnd(), y0 = 4.3 + (i % 4)*.55, L = 2.4 + rnd()*1.1, p = [x + Math.cos(a)*L, y0 + 1.7 + rnd(), z + Math.sin(a)*L], m = [x + Math.cos(a)*L*.5, y0 + 1.2, z + Math.sin(a)*L*.5]; bar([x, y0, z], m, .42 - i*.02, bark[1]); bar(m, p, .28, bark[0]); tips.push(p); bar(m, [m[0] + Math.cos(a + .9)*1.2, m[1] + 1.1, m[2] + Math.sin(a + .9)*1.2], .2, bark[2]); tips.push([m[0] + Math.cos(a + .9)*1.3, m[1] + 1.5, m[2] + Math.sin(a + .9)*1.3]); }
  bar([x, 6.1, z], [x + .2, 8.8, z - .1], .5, bark[0]); tips.push([x + .2, 9.6, z - .1], [x - .6, 8.4, z + .5]);
  for (const [i, t] of tips.entries()) { const big = i % 2 ? 1.0 : 1.3; for (let k = 0; k < 13; k++) { const a = rnd()*6.283, h = rnd()*2 - 1, d = big*(.35 + rnd()*.85), s = .62 + rnd()*.85, y = t[1] + h*big*.8; at(s*1.15, s*.62, s*1.05, t[0] + Math.cos(a)*d, y, t[2] + Math.sin(a)*d, leaf[h > .35 ? (k % 2 ? 3 : 1) : h < -.35 ? 2 : k % 2 ? 0 : 4], { q:turn('y', a) }); } }
  for (const [px, pz, s] of [[1.2, 1.3, .22], [-1.4, .9, .18], [.9, -1.5, .2]]) at(s, .04, s*.7, px, .15, pz, leaf[3], { q:turn('y', px) });
  for (const o of K.blocks) { o.s = o.s.map(v => v*1.32); o.p = o.p.map(v => v*1.32); } // as tall as the plain one
  return K;
}
