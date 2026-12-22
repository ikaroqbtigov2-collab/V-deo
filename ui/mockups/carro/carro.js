// The voxel street car, shared by index.html (the model) and entrar.html (the R6 driver getting in).
// Needs three.js r128 loaded first and a #stage element.
const CARRO = (() => {
// ---------------------------------------------------------------------------------------------
// Units are Roblox studs. X runs along the car (front = +X), Y up from the road, Z across.
// Voxel style, like the lobby train: big stepped masses, then stepped secondary forms, then small
// cubes at the edges. Every block is a box, so each one maps to one Part in the game.
// ---------------------------------------------------------------------------------------------
const COLORS = [['Grafite', 0x5c5e62], ['Preto', 0x24262a], ['Branco', 0xc6c5bf], ['Prata', 0x94979b], ['Azul-escuro', 0x2a3c5a], ['Vinho', 0x501d21], ['Verde-escuro', 0x2e4236], ['Bege', 0x7d6c55], ['Táxi', 0x9a7828]];
const C = {
  trim:0x1d1f22, rubber:0x141517, dark:0x0f1012, chrome:0xa9abac, steel:0x7b7f83, steelDark:0x4b4f53, iron:0x3a3b3d, rust:0x5b4032,
  tyre:0x1b1c1e, tyreHi:0x26272a, rim:0x9da0a3, glass:0x1a242a, lens:0xe4e0d2, amber:0xc27a26, red:0x9c1f22, redDark:0x5e1518,
  seat:0x57504a, seatHi:0x665e56, carpet:0x2b2a2a, dash:0x25272a, dashHi:0x34373b, card:0x4a453f, liner:0x9b968c,
  engine:0x54575a, cover:0x6a6d70, hose:0x18191b, brass:0x8f7a4c, red2:0x6c2927, white:0xd2cfc6
};
const P = m => ({ p:m });               // body paint, times a shade

const renderer = new THREE.WebGLRenderer({ antialias:true });
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFSoftShadowMap;
renderer.outputEncoding = THREE.sRGBEncoding; renderer.toneMapping = THREE.ACESFilmicToneMapping;
document.getElementById('stage').appendChild(renderer.domElement);
const scene = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(42, 1, .1, 600);
const lin = c => new THREE.Color(c).convertSRGBToLinear();

const hemi = new THREE.HemisphereLight(0xdbe3ea, 0x57524a, .95); scene.add(hemi);
const sun = new THREE.DirectionalLight(0xfff0da, 1.7); sun.position.set(26, 38, 30); sun.castShadow = true;
sun.shadow.mapSize.set(2048, 2048); Object.assign(sun.shadow.camera, { left:-20, right:20, top:20, bottom:-20, near:5, far:110 });
sun.shadow.bias = -.0004; sun.shadow.normalBias = .035; scene.add(sun);
const fill = new THREE.DirectionalLight(0xc3d2e2, .5); fill.position.set(-30, 16, -14); scene.add(fill);
const under = new THREE.DirectionalLight(0xe6dfd2, 0); under.position.set(14, -20, 16); scene.add(under);   // light bounced off the road, only while the car is up

// ---- voxel kit --------------------------------------------------------------------------------------
let seed = 41;
const rnd = () => { seed = seed + 0x6D2B79F5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
const BOX = new THREE.BoxGeometry(1, 1, 1);
const MATS = {
  P:new THREE.MeshStandardMaterial({ roughness:.42, metalness:.08 }),   // paint
  V:new THREE.MeshStandardMaterial({ roughness:.82, metalness:.03 }),   // plastic, rubber, cloth
  M:new THREE.MeshStandardMaterial({ roughness:.38, metalness:.35 })    // metal
};
const GLASS = new THREE.MeshStandardMaterial({ color:lin(C.glass), roughness:.08, metalness:.3, transparent:true, opacity:.46, side:THREE.DoubleSide, depthWrite:false });
const TMP = new THREE.Object3D(), Q0 = new THREE.Quaternion();
const counts = {}, painted = [];
let G = null, O = [0, 0, 0], sec = null, bucket = null;

// Everything between open() and close() goes into group g, whose origin sits at `o` in car space.
function open(g, o, section) { G = g; O = o || [0, 0, 0]; sec = section; bucket = { P:[], V:[], M:[] }; }
function close() {
  for (const k in bucket) {
    const list = bucket[k]; if (!list.length) continue;
    const m = new THREE.InstancedMesh(BOX, MATS[k], list.length), base = [];
    list.forEach((i, n) => {
      TMP.position.set(i.x - O[0], i.y - O[1], i.z - O[2]); TMP.scale.set(i.sx, i.sy, i.sz); TMP.quaternion.copy(i.q || Q0);
      TMP.updateMatrix(); m.setMatrixAt(n, TMP.matrix);
      const f = 1 + (rnd() - .5)*2*i.j;
      if (i.c.p) { base.push([n, i.c.p*f]); m.setColorAt(n, lin(0x888888)); } else m.setColorAt(n, lin(i.c).multiplyScalar(f));
    });
    m.castShadow = m.receiveShadow = true; m.frustumCulled = false; G.add(m);
    if (base.length) painted.push({ m, base });
    if (sec) counts[sec] = (counts[sec] || 0) + list.length;
  }
  bucket = null;
}
const one = n => { if (sec) counts[sec] = (counts[sec] || 0) + (n || 1); };
const mat = c => c.p ? 'P' : 'V';
// by centre and size
function b(k, sx, sy, sz, x, y, z, c, j = .03, q) { bucket[k].push({ sx, sy, sz, x, y, z, c, j, q }); }
// by limits
function bx(k, x0, x1, y0, y1, z0, z1, c, j = .03) { b(k, Math.abs(x1 - x0), Math.abs(y1 - y0), Math.abs(z1 - z0), (x0 + x1)/2, (y0 + y1)/2, (z0 + z1)/2, c, j); }
const euler = (x, y, z) => new THREE.Quaternion().setFromEuler(new THREE.Euler(x, y, z));
// a bar from p to q
function bar(k, p, q, t, c, t2) {
  const a = new THREE.Vector3(...p), d = new THREE.Vector3(...q).sub(a), l = d.length();
  b(k, t, t2 || t, l, p[0] + d.x/2, p[1] + d.y/2, p[2] + d.z/2, c, .02, new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 0, 1), d.divideScalar(l)));
}
const hose = (pts, t, c) => pts.slice(1).forEach((p, i) => { bar('V', pts[i], p, t, c); b('V', t*1.15, t*1.15, t*1.15, ...p, c, 0); });
// equal blocks about `step` long
function run(a, z, step, f) { const n = Math.max(1, Math.round(Math.abs(z - a)/step)), w = (z - a)/n; for (let i = 0; i < n; i++) f(a + w*i, a + w*(i + 1), i); }
// a voxel disc: one row of blocks per step; axis 'x', 'y' or 'z'
function disc(k, axis, r, t, x, y, z, c, step = .13, j = .02) {
  const n = Math.max(3, Math.round(2*r/step)), h = 2*r/n;
  for (let i = 0; i < n; i++) {
    const u = -r + h*(i + .5), w = Math.round(2*Math.sqrt(r*r - u*u)/step*2)/2*step || step;
    if (axis === 'z') b(k, w, h, t, x, y + u, z, c, j);
    else if (axis === 'x') b(k, t, h, w, x, y + u, z, c, j);
    else b(k, w, t, h, x, y, z + u, c, j);
  }
}
// flat glass through four corners (one Part, plus a wedge when it is not a rectangle)
function pane(pts, parts = 1, mt) {
  const g = new THREE.BufferGeometry(), v = pts.map(p => [p[0] - O[0], p[1] - O[1], p[2] - O[2]]);
  g.setAttribute('position', new THREE.Float32BufferAttribute([...v[0], ...v[1], ...v[2], ...v[0], ...v[2], ...v[3]], 3));
  g.computeVertexNormals(); const m = new THREE.Mesh(g, mt || GLASS); m.renderOrder = 2; G.add(m); one(parts); return m;
}
function lamp(sx, sy, sz, x, y, z, c, on, off = .12) {
  const m = new THREE.Mesh(BOX, new THREE.MeshStandardMaterial({ color:lin(c), emissive:lin(c), emissiveIntensity:off, roughness:.35 }));
  m.scale.set(sx, sy, sz); m.position.set(x - O[0], y - O[1], z - O[2]); m.userData = { on, off }; G.add(m); one(); lamps.push(m); return m;
}
const lamps = [];
function plateSign(w, h, x, y, z, rotY, txt, bg, fg) {
  const cv = document.createElement('canvas'); cv.width = w*160; cv.height = h*160; const g = cv.getContext('2d');
  g.fillStyle = bg; g.fillRect(0, 0, cv.width, cv.height);
  g.fillStyle = fg; g.font = `700 ${cv.height*.74}px "Roboto Condensed","Arial Narrow",sans-serif`; g.textAlign = 'center'; g.textBaseline = 'middle';
  g.fillText(txt, cv.width/2, cv.height*.55, cv.width*.9);
  const t = new THREE.CanvasTexture(cv); t.encoding = THREE.sRGBEncoding; t.anisotropy = 8;
  const m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshStandardMaterial({ map:t, roughness:.6 }));
  m.position.set(x - O[0], y - O[1], z - O[2]); m.rotation.y = rotY; G.add(m); return m;
}

// ---- the car: shape numbers ---------------------------------------------------------------------------
const AX = { f:5.2, r:-4.9 }, WR = 1.3, ARCH = 1.54;             // axles, wheel radius, arch radius
const BELT = 3.3, ROOF = 5.35;                                    // window line, underside of the roof
const DOOR = { f0:-.5, f1:2.55, r0:-3.2, r1:-.56 };
// side of the body from the sill up: y0, y1, half width, colour
const SIDE = [
  [.72, 1.12, 3.34, C.trim], [1.12, 1.52, 3.5, P(.9)], [1.52, 2.0, 3.58, P(.96)], [2.0, 2.08, 3.62, C.chrome], [2.08, 2.26, 3.66, C.trim],
  [2.26, 2.84, 3.57, P(1)], [2.84, 3.1, 3.49, P(1.05)], [3.1, BELT, 3.38, P(1.12)]
];
const tumble = y => 3.27 - (y - BELT)*.22;                       // the windows lean in
const screenX = y => 3.05 - (y - BELT)*.71;                      // windscreen
const rearX = y => -5.0 + (y - BELT)*.71;                        // rear window
const bonnet = x => 3.4 - .045*Math.floor((x - 3.4)/.7) - (x > 7.5 ? .05 : 0);
const nip = x => x > 7.55 ? .16 : x > 7.2 ? .06 : x < -7.75 ? .16 : x < -7.4 ? .06 : 0;  // corners in plan
const archTop = x => { for (const a of [AX.f, AX.r]) { const d = Math.abs(x - a); if (d < ARCH) return WR + Math.sqrt(ARCH*ARCH - d*d); } return 0; };

const car = new THREE.Group(); scene.add(car);
const full = new THREE.Group(), light = new THREE.Group(), old = new THREE.Group(); car.add(full, light, old);
const body = new THREE.Group(), roofG = new THREE.Group(), taxi = new THREE.Group(); full.add(body, roofG, taxi);
const doors = [], wheels = [];

// Side skin between x0 and x1, cut by the wheel arches: small columns, joined while nothing changes.
function skin(s, x0, x1) {
  const step = .17, n = Math.round((x1 - x0)/step), w = (x1 - x0)/n;
  for (const [y0, y1, z, c] of SIDE) {
    let from = 0, prev = null;
    const flush = to => { if (prev && prev.y < y1 - .02) bx(c === C.chrome ? 'M' : mat(c), x0 + from*w, x0 + to*w, prev.y, y1, s*(z - prev.in - .34), s*(z - prev.in), c, .014); };
    for (let i = 0; i <= n; i++) {
      const x = x0 + (i + .5)*w, now = i === n ? null : { y:Math.max(y0, archTop(x)), in:nip(x) };
      if (prev && (!now || Math.abs(now.y - prev.y) > .01 || now.in !== prev.in || (i - from)*w > 1.1)) { flush(i); from = i; }
      prev = now;
    }
  }
}

// ---- body shell -----------------------------------------------------------------------------------------
open(body, null, 'Carroceria');
for (const s of [-1, 1]) {
  skin(s, 2.6, 7.75); skin(s, -7.95, -3.25);
  // sill under the doors, its step and the jacking points
  run(-3.25, 2.6, 1, (a, z) => { bx('V', a, z, .72, 1.1, s*3.0, s*3.34, C.trim, .02); });
  bx('P', -3.25, 2.6, 1.1, 1.2, s*2.9, s*3.3, P(.8), 0);
  for (const x of [-2.6, 1.9]) bx('M', x - .15, x + .15, .62, .74, s*2.9, s*3.2, C.steelDark);
  // arch lips and the dark wells
  for (const a of [AX.f, AX.r]) {
    for (let i = 0; i <= 26; i++) { const t = Math.PI*i/26, r = ARCH + .02; b('P', .19, .19, .16, a + Math.cos(t)*r, WR + Math.sin(t)*r, s*3.56, P(.82), .02); }
    bx('V', a - 1.75, a + 1.75, .85, 2.95, s*1.95, s*2.05, C.dark, 0);
    run(a - ARCH - .1, a + ARCH + .1, .27, (p, q) => { const d = Math.min(ARCH, Math.abs((p + q)/2 - a)); const y = WR + Math.sqrt(ARCH*ARCH - d*d) + .1; bx('V', p, q, y, y + .12, s*2.0, s*3.3, C.dark, 0); });
    // mud flap
    bx('V', a - ARCH - .02, a - ARCH + .06, .5, 1.15, s*2.5, s*3.4, C.rubber, 0);
  }
  // wing top beside the bonnet, and the shoulder beside the boot
  run(2.6, 7.75, .35, (p, q) => bx('P', p, q, bonnet(Math.max(3.4, (p + q)/2)) - .22, bonnet(Math.max(3.4, (p + q)/2)) - .03, s*2.78, s*(3.3 - nip((p + q)/2)), P(1.14), .012));
  run(-7.95, -3.3, .5, (p, q) => bx('P', p, q, 3.2, 3.38, s*2.72, s*(3.32 - nip((p + q)/2)), P(1.14), .012));
  // belt line, side repeater, fuel flap
  for (const [p, q] of [[-7.4, -3.2], [2.55, 7.2]]) bx('M', p, q, 3.29, 3.34, s*3.36, s*3.4, C.chrome, 0);
  bx('V', 6.95, 7.3, 2.4, 2.56, s*3.55, s*3.61, C.amber, 0);
  if (s < 0) { for (const [p, q, r, t] of [[-6.95, -6.15, 2.42, 2.46], [-6.95, -6.15, 2.78, 2.82], [-6.95, -6.91, 2.42, 2.82], [-6.19, -6.15, 2.42, 2.82]]) bx('V', p, q, r, t, s*3.55, s*3.585, C.dark, 0); }
  // door openings: inner posts, rubber
  for (const [x, w] of [[2.58, .1], [-.53, .16], [-3.22, .1]]) { bx('V', x - w/2, x + w/2, 1.1, BELT, s*2.95, s*3.3, C.trim, 0); }
  // pillars, stepped rows that lean in
  run(BELT, ROOF, .15, (y0, y1) => {
    const y = (y0 + y1)/2, z = tumble(y), f = screenX(y), r = rearX(y);
    bx('P', f - .34, f + .03, y0, y1, s*(z - .3), s*z, P(1.02), .012);                      // A
    bx('V', f + .03, f + .1, y0, y1, s*(z - .24), s*(z - .08), C.rubber, 0);
    bx('V', -.63, -.43, y0, y1, s*(z - .26), s*(z - .05), C.trim, 0);                       // B
    bx('P', r - .03, -3.24, y0, y1, s*(z - .3), s*z, P(1.02), .012);                        // C
    bx('V', r - .1, r - .03, y0, y1, s*(z - .24), s*(z - .08), C.rubber, 0);
  });
  for (let i = 0; i < 4; i++) bx('V', -3.95 + i*.13, -3.88 + i*.13, 3.6, 4.0, s*(tumble(3.6) - .03), s*(tumble(3.8) + .06), C.trim, 0); // cabin vent
}
// windscreen and rear window with rubber, defroster, wipers
{
  const y0 = BELT + .06, y1 = ROOF - .02, zf0 = tumble(y0) - .28, zf1 = tumble(y1) - .28;
  pane([[screenX(y0), y0, -zf0], [screenX(y0), y0, zf0], [screenX(y1), y1, zf1], [screenX(y1), y1, -zf1]], 3);
  pane([[rearX(y0), y0, zf0], [rearX(y0), y0, -zf0], [rearX(y1), y1, -zf1], [rearX(y1), y1, zf1]], 3);
  for (const X of [screenX, rearX]) {
    bar('V', [X(y0), y0, -zf0], [X(y0), y0, zf0], .12, C.rubber); bar('V', [X(y1), y1, -zf1], [X(y1), y1, zf1], .12, C.rubber);
  }
  for (let i = 1; i < 9; i++) { const y = y0 + (y1 - y0)*i/9; bar('V', [rearX(y) + .01, y, -zf0 + .35], [rearX(y) + .01, y, zf0 - .35], .025, 0x5b3a26); }
  bx('V', 2.98, 3.42, 3.24, 3.33, -2.8, 2.8, C.trim, 0);
  for (let i = 0; i < 26; i++) bx('V', 3.02, 3.36, 3.33, 3.36, -2.7 + i*.212, -2.6 + i*.212, C.dark, 0);     // cowl grille
  for (const z of [-1.9, .5]) {
    b('V', .2, .14, .2, 3.18, 3.42, z, C.rubber, 0);
    bar('M', [3.16, 3.46, z], [screenX(3.62) + .1, 3.62, z + 1.5], .06, C.steelDark); bar('V', [screenX(3.46) + .07, 3.46, z + .35], [screenX(3.74) + .07, 3.74, z + 2.05], .055, C.rubber, .1);
  }
  bx('P', -5.2, -4.98, 3.24, 3.36, -2.75, 2.75, P(1.1), 0);
}
// nose: grille, lamps, bumper, plate
bx('P', 7.6, 8.05, 1.9, 2.18, -3.22, 3.22, P(.96), 0);
bx('P', 7.7, 8.02, 2.98, 3.12, -3.0, 3.0, P(1.08), 0);
bx('V', 7.55, 7.7, 1.9, 3.0, -3.0, 3.0, C.dark, 0);
bx('V', 7.72, 7.78, 2.2, 2.96, -1.62, 1.62, C.dark, 0);
for (let i = 0; i < 19; i++) bx('V', 7.78, 8.02, 2.24, 2.92, -1.5 + i*.1615, -1.43 + i*.1615, 0x2a2c2f, 0);
for (const y of [2.42, 2.58, 2.74]) bx('V', 7.8, 7.98, y - .02, y + .02, -1.55, 1.55, 0x2a2c2f, 0);
for (const [y0, y1, z0, z1] of [[2.92, 2.99, -1.68, 1.68], [2.17, 2.24, -1.68, 1.68], [2.17, 2.99, -1.68, -1.6], [2.17, 2.99, 1.6, 1.68]]) bx('M', 7.82, 8.1, y0, y1, z0, z1, C.chrome, 0);
bx('M', 8.02, 8.1, 2.46, 2.7, -.2, .2, C.chrome, 0); bx('V', 8.1, 8.12, 2.51, 2.65, -.14, .14, C.dark, 0);
for (const s of [-1, 1]) {
  bx('V', 7.6, 7.72, 2.2, 2.96, s*1.72, s*3.02, 0x34373a, 0);                                // lamp box
  for (const [zc, w] of [[2.08, .5], [2.68, .5]]) {
    bx('M', 7.72, 7.78, 2.3, 2.86, s*(zc - w/2), s*(zc + w/2), C.chrome, 0); bx('M', 7.76, 7.84, 2.4, 2.76, s*(zc - .16), s*(zc + .16), C.steel, 0);
    lamp(.08, .24, .24, 7.88, 2.58, s*zc, 0xfff1d2, 3.4, .35);
  }
  bx('V', 7.72, 7.98, 2.26, 2.9, s*2.35, s*2.41, C.trim, 0);
  pane([[8.02, 2.2, s*1.74], [8.02, 2.2, s*3.0], [8.02, 2.94, s*3.0], [8.02, 2.94, s*1.74]], 1, new THREE.MeshStandardMaterial({ color:lin(0xc9d2d6), transparent:true, opacity:.22, roughness:.05, side:THREE.DoubleSide, depthWrite:false }));
  for (const [y0, y1, z0, z1] of [[2.16, 2.21, 1.7, 3.04], [2.93, 2.98, 1.7, 3.04]]) bx('M', 7.8, 8.06, y0, y1, s*z0, s*z1, C.chrome, 0);
  lamp(.36, .7, .2, 7.82, 2.57, s*3.13, C.amber, .9, .06);
  bx('P', 7.6, 7.98, 2.94, 3.14, s*2.98, s*3.2, P(1.05), 0);
}
function bumper(x, d) {                                                                        // d = +1 front, -1 rear
  const at = (p, q, y0, y1, z0, z1, k, c, j) => bx(k, x + d*p, x + d*q, y0, y1, z0, z1, c, j);
  for (const [y0, y1, out, k, c] of [[.92, 1.3, .38, 'P', P(.86)], [1.3, 1.66, .5, 'V', C.trim], [1.66, 1.88, .42, 'P', P(.98)]]) {
    run(-2.9, 2.9, 1.16, (z0, z1) => at(-.3, out, y0, y1, z0, z1, k, c, .012));
    for (const s of [-1, 1]) { at(-.3, out - .1, y0, y1, s*2.9, s*3.25, k, c, .012); at(-.3, out - .24, y0, y1, s*3.25, s*3.5, k, c, .012); bx(k, x - d*.3, x - d*1.02, y0, y1, s*3.36, s*(k === 'V' ? 3.66 : 3.58), c, .012); }
  }
  for (const s of [-1, 1]) at(.5, .54, 1.44, 1.5, s*(d > 0 ? .95 : 0), s*2.85, 'M', C.chrome, 0);   // the front plate sits in the gap
}
bumper(8.1, 1);
bx('V', 8.42, 8.5, .98, 1.24, -1.5, 1.5, C.dark, 0); for (let i = 0; i < 13; i++) bx('V', 8.44, 8.53, .98, 1.24, -1.46 + i*.236, -1.4 + i*.236, C.trim, 0);
for (const s of [-1, 1]) { bx('V', 8.4, 8.5, .98, 1.24, s*1.75, s*2.45, C.dark, 0); lamp(.06, .18, .46, 8.51, 1.11, s*2.1, 0xffe9b8, 1.6, .12); }
bx('V', 8.58, 8.62, 1.26, 1.76, -.86, .86, C.trim, 0); plateSign(1.6, .42, 8.63, 1.51, 0, Math.PI/2, 'HVV 2026', '#cfccc2', '#1d2024');
bx('M', 8.3, 8.52, .84, .94, 1.0, 1.2, C.steelDark);
// tail: lamps, panel, plate, bumper
bx('P', -8.3, -7.9, 1.88, 2.2, -3.24, 3.24, P(.96), 0); bx('V', -8.05, -7.9, 2.2, 3.1, -3.1, 3.1, C.dark, 0);
bx('P', -8.3, -8.0, 2.2, 3.06, -1.5, 1.5, P(.92), 0);
bx('V', -8.33, -8.28, 2.3, 2.86, -.95, .95, C.trim, 0); plateSign(1.6, .42, -8.34, 2.55, 0, -Math.PI/2, 'HVV 2026', '#cfccc2', '#1d2024');
for (const z of [-.5, .5]) lamp(.06, .06, .3, -8.36, 2.88, z, 0xffe9b8, 1.4, .1);
for (const s of [-1, 1]) {
  bx('V', -8.2, -8.0, 2.2, 3.08, s*1.52, s*3.16, C.trim, 0);
  for (const [z0, z1, y0, y1, c, on, off] of [[1.6, 2.02, 2.26, 2.62, C.lens, 0, .04], [1.6, 2.02, 2.68, 3.02, C.red, 1.6, .1], [2.08, 2.58, 2.26, 3.02, C.red, 2.2, .12], [2.64, 3.12, 2.68, 3.02, C.amber, .8, .06], [2.64, 3.12, 2.26, 2.62, C.red, 2.2, .12]]) {
    lamp(.16, y1 - y0, z1 - z0, -8.24, (y0 + y1)/2, s*(z0 + z1)/2, c, on, off);
    for (let i = 1; i < 4; i++) { const z = z0 + (z1 - z0)*i/4; bx('V', -8.335, -8.31, y0, y1, s*(z - .012), s*(z + .012), c === C.red ? C.redDark : 0x6d6a60, 0); }
  }
  bx('P', -8.25, -7.9, 3.04, 3.2, s*2.72, s*3.2, P(1.06), 0); bx('P', -8.15, -7.9, 2.2, 3.1, s*3.16, s*3.3, P(.98), 0);
}
bumper(-8.3, -1);
close();

// roof, on its own so it can come off
open(roofG, [0, -.4, 0], 'Carroceria');                 // written for a 4.95 roof, lifted .4 so a seated R6 fits
for (const [y0, y1, hw, x0, x1, m] of [[4.95, 5.08, 2.86, -3.62, 1.68, 1.02], [5.08, 5.2, 2.7, -3.42, 1.42, 1.08], [5.2, 5.29, 2.34, -3.1, 1.0, 1.12], [5.29, 5.34, 1.7, -2.6, .5, 1.14]])
  run(x0, x1, 1.3, (a, z) => { for (const s of [-1, 1]) bx('P', a, z, y0, y1, 0, s*hw, P(m), .01); });
for (const s of [-1, 1]) { bx('V', -3.6, 1.62, 5.06, 5.11, s*2.78, s*2.9, C.trim, 0); bx('M', -3.6, 1.62, 4.93, 4.97, s*2.86, s*2.93, C.chrome, 0); }
bx('V', -3.2, 1.3, 4.86, 4.95, -2.6, 2.6, C.liner, 0);
for (const x of [-2.2, -1, .2]) bx('V', x - .03, x + .03, 4.84, 4.86, -2.5, 2.5, 0x86817a, 0);
for (const s of [-1, 1]) { b('V', .62, .07, 1.7, 1.18, 4.78, s*1.25, C.liner, 0, euler(0, 0, -.2)); bx('V', -1.9, -1.1, 4.74, 4.8, s*2.38, s*2.5, C.trim, 0); }
lamp(.5, .06, .7, -.6, 4.82, 0, 0xffe2b0, 1.4, .15);
b('V', .16, .34, .9, 1.42, 4.66, 0, C.trim, 0); bx('M', 1.3, 1.34, 4.52, 4.8, -.4, .4, C.steel, 0);
bar('M', [-3.1, 5.3, 1.9], [-3.9, 6.5, 1.9], .045, C.steelDark); b('V', .22, .1, .16, -3.1, 5.27, 1.9, C.trim, 0);
close();

// ---- doors ----------------------------------------------------------------------------------------------
function door(s, x0, x1, front) {
  const g = new THREE.Group(), o = [x1, 0, s*3.3]; g.position.set(...o); body.add(g); doors.push({ g, s, front });
  open(g, o, 'Carroceria');
  const a = x0 + .03, z = x1 - .03;
  for (const [y0, y1, hw, c] of SIDE.slice(1)) run(a, z, 1.02, (p, q) => bx(c === C.chrome ? 'M' : mat(c), p, q, y0, y1, s*(hw - .2), s*hw, c, .014));
  bx('M', a, z, 3.29, 3.34, s*3.36, s*3.41, C.chrome, 0);
  // inner card: panel, armrest, pull, winder, speaker, pocket, door edge
  bx('V', a + .05, z - .05, 1.2, 3.26, s*3.02, s*3.24, C.card, 0); bx('V', a + .3, z - .3, 2.32, 3.0, s*2.94, s*3.02, C.seat, .02);
  bx('V', a + .5, z - .8, 2.12, 2.32, s*2.7, s*3.02, C.dash, 0); bx('M', z - .75, z - .45, 2.72, 2.8, s*2.9, s*2.95, C.chrome, 0);
  bx('V', a + .4, z - .5, 1.3, 1.72, s*2.86, s*3.02, C.dash, 0);
  if (front) { for (let i = 0; i < 6; i++) bx('V', z - .62, z - .1, 1.34 + i*.07, 1.37 + i*.07, s*2.98, s*3.02, C.dark, 0); }
  bar('V', [a + .7, 1.95, s*2.98], [a + 1.0, 1.95, s*2.88], .08, C.dash); b('V', .12, .12, .12, a + 1.04, 1.95, s*2.8, C.chrome, 0);
  // handle in its recess, keyhole
  bx('V', a + .22, a + .84, 2.5, 2.72, s*3.565, s*3.58, C.dark, 0); bx('M', a + .25, a + .81, 2.6, 2.7, s*3.58, s*3.66, C.chrome, 0); if (front) b('M', .09, .09, .03, a + .53, 2.4, s*3.58, C.chrome, 0);
  // window frame in steps, then the glass
  const lead = y => front ? screenX(y) - .4 : x1 - .1, back = x0 + .1;
  run(BELT, ROOF - .06, .15, (y0, y1) => {
    const y = (y0 + y1)/2, w = tumble(y);
    if (lead(y) < z + .1) bx('V', lead(y) - .1, Math.min(lead(y) + .03, z), y0, y1, s*(w - .17), s*(w - .01), C.trim, 0);
    bx('V', back - .06, back + .06, y0, y1, s*(w - .17), s*(w - .01), C.trim, 0);
  });
  const yt = ROOF - .1, wt = tumble(yt), wb = tumble(BELT);
  bx('V', back - .06, lead(yt) + .02, yt - .06, yt + .06, s*(wt - .15), s*(wt + .02), C.trim, 0);
  bx('V', back, Math.min(z, lead(BELT)), BELT, BELT + .07, s*(wb - .15), s*(wb + .04), C.rubber, 0);
  pane([[back, BELT, s*(wb - .08)], [Math.min(lead(BELT), z), BELT, s*(wb - .08)], [lead(yt) - .04, yt, s*(wt - .08)], [back, yt, s*(wt - .08)]], front ? 2 : 1);
  if (front) {
    const qx = 1.62; bar('V', [qx, BELT, s*(wb - .06)], [qx, screenX(BELT) > 0 ? 4.75 : 4, s*(tumble(4.75) - .06)], .08, C.trim);
    // mirror
    bar('V', [2.1, 3.42, s*3.24], [2.18, 3.6, s*3.6], .12, C.trim);
    bx('P', 2.08, 2.42, 3.44, 3.92, s*3.5, s*4.12, P(.98), 0); bx('P', 2.42, 2.52, 3.52, 3.84, s*3.58, s*4.04, P(1.05), 0); bx('P', 2.14, 2.4, 3.92, 3.98, s*3.58, s*4.04, P(1.1), 0);
    bx('M', 2.04, 2.08, 3.49, 3.87, s*3.56, s*4.06, 0x8b979d, 0);
  } else { const qx = -2.72; bar('V', [qx, BELT, s*(wb - .06)], [qx, yt, s*(wt - .06)], .08, C.trim); }
  close();
  open(g, o, null); taxiMarks(s, a, z, g); close();
}
const taxiBits = [];
function taxiMarks(s, a, z, g) {                                                                  // two rows of small squares, only on the taxi
  const t = new THREE.Group(); g.add(t); taxiBits.push(t); const keep = G; G = t;
  const n = Math.floor((z - a)/.2);
  for (let i = 0; i < n; i++) for (const r of [0, 1]) if ((i + r) % 2) bx('V', a + i*(z - a)/n, a + (i + 1)*(z - a)/n, 1.6 + r*.18, 1.78 + r*.18, s*3.57, s*3.59, C.trim, 0);
  close(); G = keep; bucket = { P:[], V:[], M:[] };
}
for (const s of [-1, 1]) { door(s, DOOR.f0, DOOR.f1, true); door(s, DOOR.r0, DOOR.r1, false); }
taxiBits.push(taxi);
open(taxi, [0, -.4, 0], null);
bx('V', -1.5, -.6, 5.34, 5.44, -.9, .9, C.trim, 0); bx('V', -1.42, -.68, 5.44, 5.98, -.95, .95, C.white, 0); bx('V', -1.36, -.74, 5.98, 6.05, -.85, .85, C.white, 0);
plateSign(1.6, .42, -.67, 5.72, 0, Math.PI/2, 'Táxi', '#d2cfc6', '#1d2024'); plateSign(1.6, .42, -1.43, 5.72, 0, -Math.PI/2, 'Táxi', '#d2cfc6', '#1d2024');
close();

// ---- bonnet and engine --------------------------------------------------------------------------------------
const hood = new THREE.Group(); hood.position.set(3.4, 3.34, 0); body.add(hood);
open(hood, [3.4, 3.34, 0], 'Carroceria');
run(3.42, 7.98, .35, (a, z, i) => {
  const y = bonnet((a + z)/2);
  for (const s of [-1, 1]) {
    bx('P', a, z, y - .14, y + .07, 0, s*1.2, P(1.16), .01); bx('P', a, z, y - .14, y + .02, s*1.2, s*1.36, P(1.08), .01);
    bx('P', a, z, y - .14, y + .03, s*1.36, s*2.3, P(1.14), .01); bx('P', a, z, y - .16, y - .02, s*2.3, s*2.74, P(1.1), .01);
  }
});
bx('P', 7.98, 8.06, 3.02, 3.16, -2.7, 2.7, P(1.04), 0);
bx('V', 3.6, 7.7, 2.98, 3.02, -2.5, 2.5, 0x2a2c2e, 0);
for (const z of [-1.7, 0, 1.7]) bx('V', 3.7, 7.6, 2.9, 2.98, z - .12, z + .12, 0x34373a, 0);
for (const x of [4.4, 6.2]) bx('V', x - .12, x + .12, 2.9, 2.98, -2.4, 2.4, 0x34373a, 0);
for (const s of [-1, 1]) { for (let i = 0; i < 5; i++) bx('V', 3.75 + i*.13, 3.81 + i*.13, 3.4, 3.42, s*1.55, s*2.15, C.dark, 0); b('V', .1, .06, .16, 3.62, 3.45, s*.9, C.trim, 0); }
close();

open(body, null, 'Motor e porta-malas');
bx('V', 3.3, 3.42, 1.2, 3.2, -2.7, 2.7, C.dark, 0);                                                  // firewall
for (const s of [-1, 1]) { bx('V', 3.4, 7.5, 1.6, 2.86, s*2.62, s*2.7, 0x2c2f31, 0); disc('V', 'y', .62, .3, 4.9, 2.72, s*2.05, 0x33363a, .16); disc('M', 'y', .3, .1, 4.9, 2.9, s*2.05, C.steel, .12); for (let i = 0; i < 3; i++) b('M', .1, .12, .1, 4.9 + Math.cos(i*2.1)*.42, 2.9, s*2.05 + Math.sin(i*2.1)*.42, C.steel, 0); }
bx('V', 4.3, 6.5, 1.2, 2.3, -.85, .85, C.engine); bx('M', 4.2, 6.55, 2.3, 2.42, -.92, .92, C.steelDark, 0);
bx('V', 4.35, 6.4, 2.42, 2.72, -.52, .52, C.red2, .02); bx('V', 4.45, 6.3, 2.72, 2.8, -.38, .38, C.red2, .02);
for (let i = 0; i < 9; i++) bx('V', 4.55 + i*.2, 4.62 + i*.2, 2.8, 2.84, -.34, .34, 0x64211f, 0);
disc('V', 'y', .15, .12, 6.1, 2.88, .1, C.dark, .1); for (let i = 0; i < 4; i++) { b('V', .12, .22, .12, 4.7 + i*.45, 2.6, .64, C.dark, 0); hose([[4.7 + i*.45, 2.7, .66], [4.7 + i*.45, 2.86, .95], [5.1 + i*.12, 2.7, 1.25]], .06, C.hose); }
for (let i = 0; i < 4; i++) { bar('V', [4.65 + i*.48, 2.2, -.85], [4.65 + i*.48, 1.95, -1.3], .24, C.rust); } bx('V', 4.5, 6.3, 1.72, 2.0, -1.5, -1.2, C.rust, .05); // exhaust manifold
disc('V', 'y', .78, .34, 5.3, 2.66, 1.62, 0x2b2d30, .16); disc('V', 'y', .66, .06, 5.3, 2.86, 1.62, 0x3b3e42, .16); b('M', .16, .1, .16, 5.3, 2.93, 1.62, C.steel, 0); // air filter
hose([[5.3, 2.62, 1.0], [5.6, 2.62, .9]], .34, C.hose); hose([[6.0, 2.66, 1.8], [6.7, 2.6, 2.1], [7.2, 2.5, 2.1]], .32, C.hose);
bx('V', 6.0, 7.1, 1.7, 2.44, -2.5, -1.75, 0x1f2124, 0); bx('V', 6.0, 7.1, 2.44, 2.52, -2.52, -1.73, 0x45484c, 0); // battery
b('M', .14, .12, .14, 6.2, 2.58, -1.95, C.brass, 0); b('V', .24, .16, .24, 6.9, 2.58, -1.95, C.red2, 0); hose([[6.9, 2.64, -1.95], [6.5, 2.72, -1.6], [6.3, 2.4, -1.0]], .08, C.red2); hose([[6.2, 2.62, -1.95], [5.8, 2.6, -2.3], [5.6, 2.2, -2.55]], .08, C.hose);
bx('V', 7.2, 7.5, 1.3, 2.9, -1.6, 1.6, 0x26282b, 0); for (let i = 0; i < 22; i++) bx('M', 7.5, 7.54, 1.36, 2.84, -1.52 + i*.142, -1.47 + i*.142, C.steelDark, 0); // radiator
bx('M', 7.14, 7.56, 2.86, 2.98, -1.7, 1.7, C.steelDark, 0); disc('M', 'y', .16, .08, 7.35, 3.0, 1.2, C.brass, .1); hose([[7.2, 2.7, .9], [6.9, 2.8, .7], [6.5, 2.5, .4]], .2, C.hose);
disc('V', 'x', .8, .06, 7.02, 2.05, 0, 0x2b2d30, .16); disc('V', 'x', .32, .14, 6.7, 2.0, 0, C.steelDark, .13); disc('V', 'x', .2, .14, 6.7, 2.4, .62, C.steelDark, .1); bar('V', [6.7, 2.55, .74], [6.7, 2.28, .1], .05, C.rubber);
bx('V', 3.75, 4.35, 2.2, 2.75, 1.7, 2.45, 0xbdb9a8, 0); disc('V', 'y', .15, .1, 4.05, 2.8, 2.05, 0x2d5a8c, .1);                                          // washer bottle
bx('V', 3.5, 3.95, 2.4, 2.75, -2.2, -1.6, 0x34373a, 0); disc('V', 'y', .14, .1, 3.7, 2.8, -1.9, C.brass, .1); disc('V', 'x', .44, .3, 3.62, 2.45, -1.2, 0x2a2c2f, .13);
hose([[3.45, 2.7, .3], [3.9, 2.8, .1], [4.4, 2.75, .2]], .12, C.hose); hose([[3.45, 2.5, 1.0], [4.0, 2.55, 1.1], [4.5, 2.35, .9]], .14, C.hose);
close();

// ---- boot ----------------------------------------------------------------------------------------------------
const trunk = new THREE.Group(); trunk.position.set(-5.2, 3.36, 0); body.add(trunk);
open(trunk, [-5.2, 3.36, 0], 'Carroceria');
run(-5.22, -8.1, .42, (a, z, i) => { const y = 3.4 - (i > 4 ? .04 : 0); for (const s of [-1, 1]) { bx('P', a, z, y - .14, y + .05, 0, s*1.9, P(1.16), .01); bx('P', a, z, y - .14, y, s*1.9, s*2.68, P(1.1), .01); } });
bx('P', -8.36, -8.06, 3.1, 3.4, -2.66, 2.66, P(1.02), 0); bx('P', -8.36, -8.02, 3.4, 3.5, -2.6, 2.6, P(1.12), 0);                                         // lip
bx('M', -8.4, -8.35, 3.1, 3.16, -1.45, 1.45, C.chrome, 0); b('M', .05, .14, .14, -8.38, 3.27, 0, C.chrome, 0); bx('M', -8.38, -8.35, 3.22, 3.32, 1.7, 2.4, C.chrome, 0);
bx('V', -8.0, -5.3, 3.2, 3.25, -2.5, 2.5, 0x2a2c2e, 0); for (const z of [-1.4, 1.4]) bx('V', -7.8, -5.4, 3.14, 3.2, z - .12, z + .12, 0x34373a, 0);
close();
open(body, null, 'Motor e porta-malas');
bx('V', -8.0, -4.9, 1.42, 1.52, -2.0, 2.0, C.carpet, 0); for (const s of [-1, 1]) { bx('V', -7.9, -5.0, 1.5, 3.1, s*2.5, s*2.6, C.carpet, 0); bx('V', -6.5, -4.9, 1.5, 2.95, s*1.95, s*2.5, C.carpet, 0); }
bx('V', -4.98, -4.88, 1.5, 3.2, -2.6, 2.6, C.carpet, 0);
disc('V', 'y', 1.12, .5, -6.95, 1.78, -.8, C.tyre, .16); disc('M', 'y', .66, .1, -6.95, 2.05, -.8, C.steel, .13); disc('V', 'y', .26, .06, -6.95, 2.12, -.8, C.dark, .1); // spare
bx('V', -7.6, -6.2, 1.52, 2.1, .85, 1.75, C.red2, .02); bx('V', -7.66, -6.14, 2.1, 2.18, .8, 1.8, 0x8b3230, 0); bx('M', -7.2, -6.6, 2.24, 2.3, 1.26, 1.34, C.steel, 0); for (const x of [-7.4, -6.4]) bx('M', x - .07, x + .07, 2.0, 2.16, .78, .84, C.steel, 0); // toolbox
bar('V', [-5.5, 1.62, -1.4], [-5.5, 1.62, 1.1], .16, C.amber); bar('M', [-5.9, 1.6, .5], [-5.75, 1.6, -1.0], .12, C.steel); // triangle case, wheel brace
close();

// ---- wheels: every one spins in its own group ------------------------------------------------------------------
for (const [x, s] of [[AX.f, 1], [AX.f, -1], [AX.r, 1], [AX.r, -1]]) {
  const g = new THREE.Group(); g.position.set(x, WR, s*2.98); body.add(g); wheels.push(g);
  open(g, null, 'Rodas');
  disc('V', 'z', 1.24, .82, 0, 0, 0, C.tyre, .124, .01); disc('V', 'z', 1.1, .9, 0, 0, 0, C.tyreHi, .124, .01);
  for (let i = 0; i < 30; i++) { const a = i/30*Math.PI*2; for (const k of [-1, 1]) b('V', .13, .16, .37, Math.cos(a + k*.05)*1.24, Math.sin(a + k*.05)*1.24, k*.21, C.tyre, .02, euler(0, 0, a)); }
  disc('M', 'z', .84, .94, 0, 0, 0, C.rim, .1, .01); disc('V', 'z', .72, .955, 0, 0, 0, C.dark, .1, 0);
  for (let i = 0; i < 10; i++) { const a = i/10*Math.PI*2; b('M', .56, .13, .1, Math.cos(a)*.46, Math.sin(a)*.46, s*.47, C.rim, .01, euler(0, 0, a)); b('M', .14, .2, .06, Math.cos(a)*.7, Math.sin(a)*.7, s*.485, C.rim, .01, euler(0, 0, a)); }
  disc('M', 'z', .27, .08, 0, 0, s*.52, C.rim, .09, .01); disc('V', 'z', .13, .06, 0, 0, s*.55, C.trim, .09, 0);
  for (let i = 0; i < 5; i++) { const a = (i + .5)/5*Math.PI*2; b('M', .07, .07, .06, Math.cos(a)*.2, Math.sin(a)*.2, s*.565, C.steelDark, 0); }
  b('M', .05, .12, .04, Math.cos(.31)*.86, Math.sin(.31)*.86, s*.49, C.brass, 0);
  close();
}

// ---- underneath: heroes lift this car over their heads --------------------------------------------------------------
open(body, null, 'Por baixo');
run(-3.2, 3.3, 1.3, (a, z) => { for (const s of [-1, 1]) bx('V', a + .02, z - .02, .92, 1.02, s*.52, s*3.0, 0x35373a, .05); });
for (const s of [-1, 1]) { for (const z of [1.2, 1.9]) bx('V', -3.1, 3.2, .86, .92, s*(z - .06), s*(z + .06), 0x2b2d30, 0); bx('V', -7.8, 7.4, .8, 1.02, s*2.35, s*2.65, 0x2f3134, .02); }
bx('V', -3.2, 3.3, 1.32, 1.42, -.52, .52, 0x2b2d30, 0); for (const s of [-1, 1]) bx('V', -3.2, 3.3, .95, 1.4, s*.5, s*.56, 0x2b2d30, 0);                       // tunnel
bx('V', 4.2, 6.4, .78, 1.2, -.6, .6, 0x3d4043, .02); for (let i = 0; i < 8; i++) bx('V', 4.4 + i*.24, 4.47 + i*.24, .74, .78, -.55, .55, 0x313437, 0); b('M', .14, .06, .14, 4.6, .74, .3, C.brass, 0); // sump
bx('V', 2.2, 4.2, .82, 1.5, -.45, .45, C.engine, .03); for (let i = 0; i < 5; i++) bx('V', 2.35 + i*.32, 2.43 + i*.32, .78, 1.1, -.5, .5, 0x474a4d, 0);        // gearbox
for (const [p, q] of [[2.2, -.6], [-.7, -4.2]]) { bar('M', [p, 1.12, 0], [q, 1.12, 0], .24, C.steelDark); for (const x of [p, q]) b('M', .22, .32, .32, x, 1.12, 0, C.steel, 0); }
bx('V', -.95, -.45, .95, 1.1, -.7, .7, C.steelDark, 0);
disc('V', 'x', .46, .5, AX.r, 1.18, 0, C.iron, .13); disc('V', 'x', .34, .1, AX.r - .3, 1.18, 0, C.steelDark, .13); for (const s of [-1, 1]) bar('V', [AX.r, 1.25, s*.3], [AX.r, 1.3, s*2.4], .3, C.iron);  // rear axle
bx('V', 4.7, 5.7, .84, 1.04, -1.7, 1.7, C.iron, 0);
for (const s of [-1, 1]) {
  bar('V', [5.2, .95, s*1.2], [5.2, .95, s*2.45], .2, C.iron, .4); bar('V', [4.3, .95, s*1.2], [5.05, .98, s*2.4], .16, C.iron); bar('M', [5.75, 1.15, s*.6], [5.7, 1.15, s*2.4], .1, C.steel);
  for (const [x, y0] of [[AX.f - .3, 1.15], [AX.r + .55, 1.3]]) { for (let i = 0; i < 6; i++) disc('V', 'y', .32 - (i % 2)*.03, .1, x, y0 + i*.22, s*2.02, i % 2 ? 0x2a2c2f : 0x64211f, .16); bar('M', [x, y0 - .2, s*2.02], [x, y0 + 1.4, s*2.02], .16, C.steel); }
  for (const x of [AX.f, AX.r]) { disc('M', 'z', .7, .1, x, WR, s*2.42, C.steel, .13); bx('V', x + .3, x + .72, WR - .25, WR + .42, s*2.32, s*2.56, C.red2, 0); }
  bar('V', [-3.2, 1.05, s*1.9], [AX.r, 1.12, s*1.9], .16, C.iron, .3);
}
hose([[4.4, 1.3, -1.35], [3.8, .82, -1.35], [2.6, .74, -.95], [-1.0, .74, -.95], [-1.6, .74, -1.2]], .24, C.rust);                                             // exhaust
bx('V', -3.0, -1.6, .58, .92, -1.55, -.8, 0x6b6762, .03); for (let i = 0; i < 5; i++) bx('V', -2.85 + i*.28, -2.77 + i*.28, .56, .94, -1.58, -.77, 0x57534e, 0);
hose([[-3.0, .74, -1.2], [-4.0, .74, -1.3], [-4.6, .7, -1.55], [-5.6, .7, -1.75], [-6.2, .72, -1.75]], .2, C.rust);
bx('V', -7.7, -6.2, .5, .95, -2.25, -1.3, 0x77736d, .03); bx('V', -7.8, -6.1, .56, .89, -2.3, -1.25, 0x6a665f, .02); bar('M', [-7.8, .72, -1.8], [-8.7, .72, -1.8], .24, C.steel); b('V', .02, .15, .15, -8.71, .72, -1.8, C.dark, 0);
bx('V', -7.7, -5.8, .7, 1.4, -.4, 2.0, 0x303235, .03); for (const x of [-7.2, -6.3]) bx('M', x - .07, x + .07, .67, .72, -.45, 2.05, C.steelDark, 0);                                                         // tank
for (const z of [1.0, 1.12]) bar('M', [3.4, .88, z], [-5.4, .88, z], .05, C.brass);
bx('V', 6.6, 7.7, .88, .98, -2.2, 2.2, C.trim, 0); bx('V', -8.0, -7.8, .95, 1.4, -2.3, 2.3, 0x2b2d30, 0);
close();

// ---- interior -------------------------------------------------------------------------------------------------------
open(body, null, 'Interior');
for (const s of [-1, 1]) { run(-3.2, 3.2, 1.6, (a, z) => bx('V', a, z, 1.02, 1.12, s*.5, s*2.95, C.carpet, .05)); bx('V', 1.0, 2.5, 1.12, 1.15, s*.75, s*2.4, C.dark, 0); }
bx('V', -3.0, 3.2, 1.12, 1.6, -.42, .42, C.carpet, .02); bx('V', -.8, 2.2, 1.6, 1.85, -.38, .38, C.dash, 0);
function seat(x, z, w) {
  bx('V', x - .7, x + .75, 1.15, 1.42, z - w/2 + .1, z + w/2 - .1, C.dash, 0); for (const k of [-1, 1]) bx('M', x - .9, x + .9, 1.12, 1.18, z + k*w*.33 - .05, z + k*w*.33 + .05, C.steelDark, 0);
  run(x - .75, x + .85, .32, (a, q) => bx('V', a + .015, q - .015, 1.42, 1.8, z - w/2 + .2, z + w/2 - .2, C.seatHi, .03));
  for (const k of [-1, 1]) bx('V', x - .75, x + .8, 1.4, 1.92, z + k*(w/2 - .2), z + k*w/2, C.seat, .02);
  bx('V', x + .85, x + 1.0, 1.4, 1.74, z - w/2 + .06, z + w/2 - .06, C.seat, 0);
  for (let i = 0; i < 7; i++) { const y = 1.86 + i*.26, xb = x - .72 - i*.085; bx('V', xb - .2, xb + .2, y, y + .25, z - w/2 + .2, z + w/2 - .2, C.seatHi, .03); for (const k of [-1, 1]) bx('V', xb - .2, xb + .28, y, y + .26, z + k*(w/2 - .2), z + k*(w/2 - (i > 5 ? .1 : 0)), C.seat, .02); bx('V', xb - .27, xb - .2, y, y + .26, z - w/2 + .04, z + w/2 - .04, C.dash, 0); }
  for (const k of [-.18, .18]) bx('M', x - 1.35, x - 1.29, 3.68, 3.86, z + k - .03, z + k + .03, C.steel, 0);
  bx('V', x - 1.5, x - 1.18, 3.84, 4.26, z - .42, z + .42, C.seat, 0); bx('V', x - 1.2, x - 1.12, 3.9, 4.2, z - .34, z + .34, C.seatHi, 0);
}
seat(.6, 1.25, 1.75); seat(.6, -1.25, 1.75);
bx('V', -3.2, -1.7, 1.12, 1.44, -2.5, 2.5, C.dash, 0); run(-2.5, 2.5, .42, (a, z) => { bx('V', -3.1, -1.55, 1.44, 1.84, a + .015, z - .015, C.seatHi, .03); });
for (let i = 0; i < 6; i++) run(-2.5, 2.5, .83, (a, z) => bx('V', -3.3 - i*.1, -2.98 - i*.1, 1.86 + i*.28, 2.12 + i*.28, a + .015, z - .015, C.seatHi, .03));
for (const z of [-1.5, 1.5]) bx('V', -3.95, -3.65, 3.52, 3.84, z - .4, z + .4, C.seat, 0);
bx('V', -4.9, -3.9, 3.2, 3.28, -2.7, 2.7, C.carpet, 0); for (const s of [-1, 1]) { bx('V', -4.6, -4.1, 3.28, 3.32, s*1.3, s*2.1, C.dash, 0); }
for (const s of [-1, 1]) { bar('V', [-.5, 4.85, s*2.66], [-.45, 2.2, s*2.72], .05, C.dark, .16); bar('V', [-.45, 1.8, s*.62], [-.2, 1.95, s*.6], .1, C.dark); b('V', .1, .14, .07, -.2, 2.0, s*.6, C.red2, 0); }
// dashboard
bx('V', 2.3, 3.2, 2.5, 3.1, -2.75, 2.75, C.dash, 0); bx('V', 2.2, 3.1, 3.1, 3.2, -2.75, 2.75, C.dashHi, 0); bx('V', 2.35, 3.1, 2.2, 2.5, -.5, 2.6, C.dashHi, 0);        // open over the driver's legs
bx('V', 2.0, 2.5, 3.0, 3.36, -2.2, -.72, C.dash, 0); bx('V', 1.92, 2.04, 3.32, 3.4, -2.24, -.68, C.dash, 0); bx('V', 1.97, 2.0, 2.98, 3.32, -2.12, -.8, C.dark, 0);
for (const [z, r] of [[-1.76, .14], [-1.14, .14]]) { disc('V', 'x', r, .02, 1.96, 3.15, z, 0x1f2224, .07); lamp(.015, .02, .11, 1.945, 3.17, z + .03, 0xd77a30, 1.6, .5); lamp(.015, .015, .2, 1.945, 3.06, z, 0xcfc9b4, 1.2, .3); }
bx('V', 1.95, 2.35, 1.85, 3.02, -.38, .5, C.dash, 0); for (const y of [2.84, 2.88, 2.92, 2.96]) for (const s of [-1, 1]) bx('V', 1.92, 1.95, y - .01, y + .01, s*.06, s*.36, C.dark, 0);
bx('V', 1.92, 1.95, 2.5, 2.74, -.42, .42, C.dark, 0); lamp(.015, .07, .3, 1.915, 2.67, 0, 0xceaa60, 1.4, .3); for (const s of [-1, 1]) b('V', .06, .09, .09, 1.9, 2.6, s*.34, C.steel, 0); for (let i = 0; i < 5; i++) b('V', .03, .05, .07, 1.91, 2.55, -.18 + i*.09, C.steelDark, 0);
for (let i = 0; i < 3; i++) b('V', .06, .1, .1, 1.92, 2.3, -.28 + i*.28, C.steelDark, 0);
bx('V', 2.28, 2.32, 2.56, 2.96, .8, 2.3, C.dashHi, 0); bx('M', 2.24, 2.28, 2.84, 2.88, 1.4, 1.7, C.chrome, 0); for (const z of [2.52]) for (let i = 0; i < 4; i++) bx('V', 2.28, 2.3, 2.8 + i*.06, 2.83 + i*.06, z - .16, z + .16, C.dark, 0);
bar('V', [1.2, 1.8, 0], [1.1, 2.35, 0], .07, C.steel); b('V', .16, .2, .16, 1.09, 2.42, 0, C.dark, 0); bx('V', .95, 1.45, 1.85, 1.95, -.22, .22, C.rubber, 0); bar('V', [.4, 1.9, .1], [-.2, 2.12, .1], .1, C.dash); b('V', .12, .1, .1, .42, 1.9, .1, C.chrome, 0);
for (const [z, w] of [[-1.05, .2], [-1.45, .3], [-1.85, .3]]) { bar('V', [2.7, 2.0, z], [2.45, 1.45, z], .05, C.steelDark); b('V', .06, .26, w, 2.42, 1.42, z, C.rubber, 0, euler(0, 0, .4)); }
close();
// steering wheel: its own group, so it turns (local X = the column)
const wheelG = new THREE.Group(), WHEEL = { at:[1.66, 3.24, -1.25], tilt:-.42, r:.52 };
wheelG.position.set(...WHEEL.at); wheelG.rotation.z = WHEEL.tilt; body.add(wheelG);
const wheelSpin = new THREE.Group(); wheelG.add(wheelSpin);
open(wheelSpin, null, 'Interior');
for (let i = 0; i < 22; i++) { const a = i/22*Math.PI*2; b('V', .11, .12, .17, 0, Math.cos(a)*WHEEL.r, Math.sin(a)*WHEEL.r, C.dark, 0, euler(a, 0, 0)); }
for (const a of [Math.PI/2, -Math.PI/2, Math.PI]) bar('V', [0, 0, 0], [0, Math.cos(a)*WHEEL.r, Math.sin(a)*WHEEL.r], .07, C.dashHi, .13);
b('V', .14, .28, .32, 0, 0, 0, C.dash, 0);
close();
open(body, null, 'Interior');
bar('V', [1.7, 3.22, -1.25], [2.4, 2.8, -1.25], .18, C.dash); bar('V', [1.9, 3.14, -1.42], [1.84, 3.26, -1.8], .05, C.dark); bar('V', [1.9, 3.14, -1.08], [1.84, 3.26, -.75], .05, C.dark);
bx('M', 1.94, 2.3, 2.7, 2.8, -.9, -.8, C.steelDark, 0); b('M', .1, .16, .05, 1.92, 2.75, -.85, C.brass, 0);                    // ignition and key
close();

// ---- the light model for far away, and the one the game has today ----------------------------------------------------
// one cylinder Part (only the light model uses them)
function round(rad, t, x, y, z, c) { const m = new THREE.Mesh(new THREE.CylinderGeometry(rad, rad, t, 22), new THREE.MeshStandardMaterial({ color:lin(c), roughness:.7 })); m.rotation.x = Math.PI/2; m.position.set(x, y, z); m.castShadow = true; G.add(m); one(); }
open(light, null, 'leve');
for (const s of [-1, 1]) {
  for (const [x0, x1] of [[-7.9, -6.4], [-3.4, 3.7], [6.7, 7.8]]) { bx('P', x0, x1, 1.0, 2.05, 0, s*3.54, P(.95), 0); bx('V', x0, x1, .72, 1.0, 0, s*3.34, C.trim, 0); }
  bx('P', -7.95, 7.85, 2.26, 3.1, 0, s*3.55, P(1), 0); bx('V', -7.95, 7.85, 2.05, 2.26, s*2.9, s*3.64, C.trim, 0); bx('P', -7.85, 7.7, 3.1, 3.32, 0, s*3.36, P(1.12), 0);
  for (const a of [AX.f, AX.r]) { bx('V', a - 1.5, a + 1.5, 1.0, 2.7, 0, s*2.6, C.dark, 0); round(1.28, .86, a, WR, s*2.98, C.tyre); round(.8, .1, a, WR, s*3.4, C.rim); round(.26, .14, a, WR, s*3.42, C.dark); for (const e of [-1, 1]) bx('P', a + e*1.5, a + e*1.15, 1.9, 2.3, s*3.0, s*3.54, P(.95), 0); }
  bx('M', 7.8, 8.06, 2.26, 2.92, s*1.75, s*3.1, C.lens, 0); bx('V', -8.3, -7.95, 2.24, 3.02, s*1.6, s*3.14, C.red, 0);
  bx('P', 1.62, 1.35, BELT, 5.4, s*2.7, s*2.95, P(1), 0); bx('V', 2.1, 2.5, 3.45, 3.95, s*3.4, s*4.1, C.trim, 0);
}
bx('P', 3.2, 7.95, 3.2, 3.42, -2.7, 2.7, P(1.15), 0); bx('P', -8.2, -5.0, 3.2, 3.44, -2.7, 2.7, P(1.15), 0); bx('V', 7.7, 8.04, 2.2, 2.96, -1.68, 1.68, C.dark, 0);
bx('V', -4.6, 2.5, BELT, 4.1, -3.0, 3.0, C.glass, 0); bx('V', -4.1, 1.9, 4.1, 4.85, -2.84, 2.84, C.glass, 0); bx('V', -3.7, 1.6, 4.85, 5.35, -2.74, 2.74, C.glass, 0);
bx('P', -3.6, 1.65, 5.35, 5.52, -2.86, 2.86, P(1.05), 0); bx('P', -3.2, 1.2, 5.52, 5.72, -2.5, 2.5, P(1.12), 0);
for (const s of [-1, 1]) { for (const [y0, y1, x] of [[BELT, 4.1, -4.64], [4.1, 4.85, -4.14], [4.85, 5.35, -3.74]]) bx('P', x, -3.3, y0, y1, s*2.6, s*3.04, P(1), 0); bx('V', -.65, -.4, BELT, 5.35, s*2.6, s*3.02, C.trim, 0); }
for (const [x, d] of [[8.1, 1], [-8.3, -1]]) { bx('P', x - .4*d, x + .4*d, .92, 1.32, -3.4, 3.4, P(.88), 0); bx('V', x - .4*d, x + .5*d, 1.32, 1.66, -3.45, 3.45, C.trim, 0); bx('P', x - .4*d, x + .4*d, 1.66, 1.9, -3.4, 3.4, P(.98), 0); }
close();
open(old, null, 'antigo');
bx('P', -7, 7, 1.35, 3.95, -3.5, 3.5, P(1), 0); bx('P', -4.5, 2.5, 3.95, 6.55, -3.2, 3.2, P(1), 0);
bx('V', 2.45, 2.75, 4.67, 6.23, -2.9, 2.9, 0x2c363e, 0); bx('V', -4.75, -4.45, 4.67, 6.23, -2.9, 2.9, 0x2c363e, 0);
for (const s of [-1, 1]) {
  bx('V', -3.7, 1.7, 4.73, 6.17, s*3.15, s*3.45, 0x2c363e, 0); for (const x of [-4, 4]) disc('V', 'z', 1.4, 1.4, x, 1.4, s*3.1, 0x232328, .1, 0);
  bx('V', 6.95, 7.25, 2.55, 3.35, s*1.6, s*3.0, 0xfff5c8, 0); bx('V', -7.25, -6.95, 2.55, 3.35, s*1.6, s*3.0, 0xe62828, 0);
}
bx('V', 6.9, 7.5, 1.5, 2.2, -3.6, 3.6, 0xceccc6, 0); close(); counts.antigo = 15;

// ---- the street (context, not counted): it repeats every 32 studs, so it can roll by -------------------------------------
const street = new THREE.Group(), PER = 32; scene.add(street);
const glow = [];
{
  open(street, null, null);
  for (let k = -4; k <= 4; k++) {
    const X = k*PER, at = (m, x0, x1, y0, y1, z0, z1, c, j) => bx(m, X + x0, X + x1, y0, y1, z0, z1, c, j);
    at('V', -16, 16, -1, 0, -7, 40, 0x3f4144, 0);
    for (const [x, z, w, d] of [[-9, 12, 5, 3], [4, 3, 3, 2.2], [9, 17, 6, 2.4]]) at('V', x, x + w, 0, .012, z, z + d, 0x383a3d, 0);
    at('V', -6, 2, 0, .03, 7.8, 8.2, 0xb39a55, .04); at('V', 10, 16, 0, .03, 7.8, 8.2, 0xb39a55, .04); at('V', -16, -14, 0, .03, 7.8, 8.2, 0xb39a55, .04);
    at('V', -16, 16, 0, .08, -6.95, -6.2, 0x55575a, 0);
    run(-16, 16, 4, (p, q) => { at('V', p + .03, q - .03, 0, .75, -7.6, -6.95, 0x9c978d, .04); });
    run(-16, 16, 4, (p, q) => { for (let i = 0; i < 3; i++) at('V', p + .03, q - .03, 0, .7, -11.55 - i*4 + .03, -7.63 - i*4, 0x87837a, .04); });
    for (let i = 0; i < 7; i++) at('V', -11 + i*.4, -10.8 + i*.4, .01, .1, -6.9, -6.25, C.dark, 0);
    // shop front: stone piers, dark windows, a cornice
    at('V', -16, 16, .7, 3, -20.4, -19.2, 0x6f6a62, .02); at('V', -16, 16, 12.5, 14, -21, -18.9, 0x8d877c, .02); at('V', -16, 16, 14, 14.6, -21, -18.3, 0x9d978b, 0); at('V', -16, 16, 14.6, 36, -21, -19.6, 0x7b766d, 0);
    for (let i = 0; i < 4; i++) { const p = -16 + i*8; for (let r = 0; r < 6; r++) at('V', p - 1.1, p + 1.1, 3 + r*1.6, 4.55 + r*1.6, -20.6, -19.1, 0x857f75, .05); at('V', p + 1.1, p + 6.9, 3, 12.5, -20.8, -20.5, 0x222a2e, 0); at('V', p + 1.1, p + 6.9, 9.6, 9.9, -20.5, -20.2, 0x34393b, 0); at('V', p + 3.9, p + 4.1, 3, 12.5, -20.5, -20.2, 0x34393b, 0); at('V', p + 1.1, p + 6.9, 3, 3.3, -20.5, -19.9, 0x34393b, 0);
      for (let f = 0; f < 3; f++) { at('V', p + 1.6, p + 6.4, 17 + f*7, 21.4 + f*7, -19.62, -19.5, 0x222a2e, 0); at('V', p + 1.2, p + 6.8, 16.4 + f*7, 17 + f*7, -19.6, -19.1, 0x8d877c, .03); at('V', p + 3.9, p + 4.1, 17 + f*7, 21.4 + f*7, -19.5, -19.4, 0x34393b, 0); } }
    // lamp post, bin, bench
    at('V', 11.7, 12.3, .7, 1.7, -9.3, -8.7, 0x2f3535, 0); at('V', 11.85, 12.15, 1.7, 13, -9.15, -8.85, 0x2f3535, 0); at('V', 11.8, 12.2, 12.8, 13.1, -9.1, -5.6, 0x2f3535, 0);
    at('V', -6.5, -5.1, .7, 3.1, -9.9, -8.6, 0x39433f, 0); at('V', -6.6, -5, 3.1, 3.35, -10, -8.5, 0x2c3431, 0);
    for (let i = 0; i < 4; i++) at('V', -1, 5, 2.1, 2.25, -14.4 + i*.45, -14.05 + i*.45, 0x6b5847, .05); for (const x of [-.6, 4.4]) at('V', x, x + .25, .7, 2.1, -14.4, -12.8, 0x2f3535, 0);
  }
  close();
  for (let k = -4; k <= 4; k++) { const m = new THREE.Mesh(BOX, new THREE.MeshStandardMaterial({ color:lin(0xffe2b0), emissive:lin(0xffd79a), emissiveIntensity:.05 })); m.scale.set(.9, .12, 1.6); m.position.set(k*PER + 12, 12.74, -6.1); street.add(m); glow.push(m); }
}
const lampLight = new THREE.PointLight(0xffd9a0, 0, 60, 1.6); lampLight.position.set(12, 12.4, -5); scene.add(lampLight);
const lamp2 = new THREE.PointLight(0xffd9a0, 0, 60, 1.6); lamp2.position.set(-20, 12.4, -5); scene.add(lamp2);
const beams = [-1, 1].map(s => { const l = new THREE.SpotLight(0xfff0d0, 0, 60, .5, .7, 1.3); l.position.set(8.3, 2.6, s*2.4); l.target.position.set(34, -.6, s*3.4); car.add(l, l.target); return l; });

return { renderer, scene, camera, lin, hemi, sun, fill, under, COLORS, C, P, MATS, lamps, counts, painted, taxiBits, car, full, light, old, body, roofG, taxi, doors, wheels, hood, trunk, wheelSpin, WHEEL, WR, street, PER, glow, lampLight, lamp2, beams, open, close, b, bx, bar, disc, euler };
})();
