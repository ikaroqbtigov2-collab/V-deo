// Turns the voxel car of ui/mockups/carro/carro.js into game/ReplicatedStorage/Shared/City/CarModel.luau.
//   detail  the car up close: same blocks as the page, joined where two of the same colour touch, without the
//           engine, the boot and the pieces too small to see from the street
//   near    the same car with a plain inside and without its small pieces: what the traffic looks like next to the player
//   mid     the page's light model
// Usage: THREE_JS=<three r128 three.min.js> node tools/car_export.js [--min <area>]
// Game space: faces -Z, X right, origin at the chassis centre (PIVOT over the road).
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const DIR = path.resolve(__dirname, '../ui/mockups/carro'), OUT = path.resolve(__dirname, '../game/ReplicatedStorage/Shared/City/CarModel.luau');
const PIVOT = 2.35;
const NEAR = .42;
const MIN = +(process.argv[process.argv.indexOf('--min') + 1] || 0) || .12;     // a block whose biggest face is under this is dropped

(async () => {
  const b = await chromium.launch({ args:['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage({ viewport:{ width:400, height:300 } });
  await p.setContent('<div id="stage"></div>');
  await p.addScriptTag({ content:fs.readFileSync(process.env.THREE_JS, 'utf8') });
  let src = fs.readFileSync(path.join(DIR, 'carro.js'), 'utf8');
  // no colour noise (equal blocks can then be joined) and every mesh remembers its section
  src = src.replace(/const rnd = \(\) => \{.*\};/, 'const rnd = () => .5;').replace('m.castShadow = m.receiveShadow = true; m.frustumCulled = false; G.add(m);', 'm.userData.sec = sec; G.add(m);');
  await p.addScriptTag({ content:src + '\nwindow.CARRO = CARRO;' });
  const raw = await p.evaluate(() => {
    const K = window.CARRO, out = [], M = new THREE.Matrix4(), P = new THREE.Vector3(), Q = new THREE.Quaternion(), S = new THREE.Vector3(), C = new THREE.Color();
    const hex = c => c.clone().convertLinearToSRGB().getHexString();
    const paint = new Map(K.painted.map(e => [e.m, new Map(e.base)]));
    const names = new Map([[K.wheelSpin, 'steer']]);
    K.doors.forEach(d => names.set(d.g, (d.front ? 'front' : 'rear') + (d.s < 0 ? 'Left' : 'Right')));
    K.wheels.forEach((w, i) => names.set(w, 'wheel' + i));
    const taxi = new Set(K.taxiBits);
    K.car.position.set(0, 0, 0); K.car.rotation.set(0, 0, 0); K.car.updateMatrixWorld(true);
    for (const [lod, top] of [['detail', K.full], ['mid', K.light]]) top.traverse(o => {
      if (!o.isMesh) return;
      let g = 'body', frame = null, t = false;
      for (let a = o.parent; a && a !== top; a = a.parent) { if (taxi.has(a)) t = true; if (names.has(a)) { g = names.get(a); frame = a; break; } }
      const rel = frame ? new THREE.Matrix4().copy(frame.matrixWorld).invert().multiply(o.matrixWorld) : o.matrixWorld;
      const push = (m, c, extra) => { new THREE.Matrix4().multiplyMatrices(rel, m).decompose(P, Q, S); out.push(Object.assign({ lod, g, t, p:P.toArray(), q:Q.toArray(), s:S.toArray().map(Math.abs), c }, extra));
        if (lod !== 'detail') return;                                           // near: doors shut, one body
        new THREE.Matrix4().multiplyMatrices(o.matrixWorld, m).decompose(P, Q, S); out.push(Object.assign({ lod:'near', g:g.startsWith('wheel') || g === 'steer' ? g : 'body', t, p:P.toArray(), q:Q.toArray(), s:S.toArray().map(Math.abs), c }, extra)); };
      if (o.isInstancedMesh) for (let i = 0; i < o.count; i++) {
        o.getMatrixAt(i, M); const f = paint.has(o) ? paint.get(o).get(i) : undefined; o.getColorAt(i, C);
        push(M, f !== undefined ? 'p' + Math.round(f*100) : hex(C), { sec:o.userData.sec });
      } else if (o.geometry.type === 'BoxGeometry') push(new THREE.Matrix4(), hex(o.material.color), { lamp:true });
      else if (o.geometry.type === 'CylinderGeometry') { const q = o.geometry.parameters; push(new THREE.Matrix4().makeScale(q.radiusTop*2, q.height, q.radiusTop*2), hex(o.material.color), { round:true }); }
    });
    const at = o => { const v = o.getWorldPosition(new THREE.Vector3()); return v.toArray(); };
    return { out, doors:K.doors.map(d => [names.get(d.g), at(d.g)]), wheels:K.wheels.map(at), steer:[at(K.wheelSpin), K.WHEEL.tilt] };
  });
  await b.close();

  // car space (X forward, Z right) -> game space
  const conv = o => { const [x, y, z] = o.p, [a, b2, c, w] = o.q; return { ...o, p:[z, y, -x], s:[o.s[2], o.s[1], o.s[0]], q:[c, b2, -a, w] }; };
  const flat = o => Math.abs(Math.abs(o.q[3]) - 1) < 1e-4;
  const face = o => { const s = [...o.s].sort((m, n) => n - m); return s[0]*s[1]; };
  // joins two boxes of one colour that share a whole face (gaps up to 0.035 are seams)
  function join(list) {
    for (let again = true; again;) {
      again = false;
      outer: for (let i = 0; i < list.length; i++) for (let j = i + 1; j < list.length; j++) {
        const A = list[i], B = list[j]; if (A.c !== B.c || A.t !== B.t) continue;
        for (let k = 0; k < 3; k++) {
          const o1 = (k + 1) % 3, o2 = (k + 2) % 3, eq = n => Math.abs(A.p[n] - B.p[n]) < .012 && Math.abs(A.s[n] - B.s[n]) < .02;
          if (!eq(o1) || !eq(o2) || Math.abs(A.p[k] - B.p[k]) > (A.s[k] + B.s[k])/2 + .035) continue;
          const lo = Math.min(A.p[k] - A.s[k]/2, B.p[k] - B.s[k]/2), hi = Math.max(A.p[k] + A.s[k]/2, B.p[k] + B.s[k]/2);
          A.p[k] = (lo + hi)/2; A.s[k] = hi - lo; list.splice(j, 1); again = true; j--; continue outer;
        }
      }
    }
    return list;
  }
  const groups = { detail:{}, near:{}, mid:{} };
  const LAMP = { fff1d2:'h', ffe9b8:'h', c27a26:'a', '9c1f22':'t' };
  for (const r of raw.out) {
    if (r.lod !== 'mid' && (r.g.startsWith('wheel') || r.g === 'steer' || r.sec === 'Motor e porta-malas')) continue;
    const o = conv(r);
    if (r.round) { o.s = [r.s[1], r.s[0], r.s[2]]; o.q = [0, 0, 0, 1]; }           // a cylinder Part lies along X
    if (r.lamp) { const v = parseInt(r.c, 16), near = Object.keys(LAMP).find(k => [16, 8, 0].every(n => Math.abs((v >> n & 255) - (parseInt(k, 16) >> n & 255)) < 4)); o.c = LAMP[near] || r.c; }
    o.c = ({ a9abac:'83868a', '9da0a3':'83868a', e4e0d2:'c9c4b6' })[o.c] || o.c;             // chrome and lamps glass burn out in the game's sun
    if (r.g === 'body') o.p[1] -= PIVOT;
    (groups[r.lod][r.g] ||= []).push(o);
  }
  const wheel = () => {                                                         // round parts: a disc of cubes costs 160 blocks a wheel
    const o = [], cyl = (w, d, c, x = 0) => o.push({ p:[x, 0, 0], s:[w, d, d], q:[0, 0, 0, 1], c, round:true });
    cyl(.84, 2.5, '1b1c1e'); cyl(.92, 1.72, '83868a'); cyl(.94, 1.46, '0f1012'); cyl(1.08, .56, '83868a'); cyl(1.14, .26, '1d1f22');
    for (let i = 0; i < 12; i++) { const a = i/12*Math.PI*2; o.push({ p:[0, Math.cos(a)*1.22, Math.sin(a)*1.22], s:[.86, .16, .4], q:[Math.sin(a/2), 0, 0, Math.cos(a/2)], c:'26272a' }); }
    for (let i = 0; i < 5; i++) { const a = i/5*Math.PI; o.push({ p:[0, 0, 0], s:[1.0, .15, 1.5], q:[Math.sin(a/2), 0, 0, Math.cos(a/2)], c:'83868a' }); }
    return o;
  };
  const steer = () => {                                                         // the column is the Z axis here
    const o = [], R = .52;
    for (let i = 0; i < 12; i++) { const a = i/12*Math.PI*2; o.push({ p:[Math.sin(a)*R, Math.cos(a)*R, 0], s:[.3, .11, .11], q:[0, 0, -Math.sin(a/2), Math.cos(a/2)], c:'0f1012' }); }
    o.push({ p:[0, 0, 0], s:[.96, .12, .06], q:[0, 0, 0, 1], c:'34373b' }, { p:[0, -.24, 0], s:[.13, .48, .06], q:[0, 0, 0, 1], c:'34373b' }, { p:[0, 0, .02], s:[.32, .28, .14], q:[0, 0, 0, 1], c:'25272a' });
    return o;
  };
  // window glass: a pane between two rows (y0 below, y1 above) as one slanted block, and a wedge where the pillar slants
  const hinges = Object.fromEntries(raw.doors.map(([n, [x, y, z]]) => [n, [z, y - PIVOT, -x]]));
  const glass = (g, o) => {
    (groups.detail[g] ||= []).push({ c:'g', q:[0, 0, 0, 1], ...o });
    groups.near.body.push({ c:'g', q:[0, 0, 0, 1], ...o, p:o.p.map((v, i) => v + (hinges[g] ? hinges[g][i] : 0)) });
  };
  // near has a plain inside, seen through the windows with the driver in it: floor, dashboard, seat backs
  for (const [p, s, c] of [[[0, .7, .95], [5.5, .7, 6.7], '14181a'], [[0, 1.1, -2.05], [5.1, .4, .9], '1c1f21'], [[-1.25, 1.45, .3], [1.7, 1.5, .45], '2b2c2d'], [[1.25, 1.45, .3], [1.7, 1.5, .45], '2b2c2d'], [[0, 1.4, 3.15], [4.7, 1.3, .5], '2b2c2d']])
    groups.near.body.push({ p, s, q:[0, 0, 0, 1], c, fill:true });
  {
    const BELT = 3.3, ROOF = 5.35, tumble = y => 3.27 - (y - BELT)*.22, y0 = BELT + .06, y1 = ROOF - .02, ym = (y0 + y1)/2 - PIVOT, h = y1 - y0;
    const slope = .71, len = h*Math.hypot(1, slope), a = Math.atan(slope), width = 2*(tumble((y0 + y1)/2) - .28);
    glass('body', { p:[0, ym, -(3.05 - (ym + PIVOT - BELT)*slope)], s:[width, len, .06], q:[Math.sin(a/2), 0, 0, Math.cos(a/2)] });
    glass('body', { p:[0, ym, 5.0 - (ym + PIVOT - BELT)*slope], s:[width, len, .06], q:[-Math.sin(a/2), 0, 0, Math.cos(a/2)] });
    const t0 = BELT, t1 = ROOF - .1, th = t1 - t0, t = Math.atan(.22), side = tumble((t0 + t1)/2) - .08, tall = th/Math.cos(t);
    for (const [name, s] of [['Left', -1], ['Right', 1]]) {
      const q = [0, 0, s*Math.sin(t/2), Math.cos(t/2)], at = (f, r, hinge) => [s*(side - 3.3), (t0 + t1)/2, hinge - (f + r)/2];
      const lead1 = 3.05 - (t1 - BELT)*slope - .44, lead0 = Math.min(3.05 - .4, 2.52);
      glass('front' + name, { p:at(lead1, -.4, 2.55), s:[.05, tall, lead1 + .4], q });
      glass('front' + name, { p:at(lead0, lead1, 2.55), s:[.05, tall, lead0 - lead1], q, wedge:true });   // tall side to the back
      glass('rear' + name, { p:at(-.66, -3.1, -.56), s:[.05, tall, 2.44], q });
    }
  }
  const num = v => (Math.round(v*1000)/1000 || 0).toString().replace(/^(-?)0\./, '$1.');
  const row = o => [...o.s, ...o.p].map(num).concat(o.c + (o.t ? '*' : '') + (o.round ? 'o' : '') + (o.wedge ? 'w' : ''), flat(o) ? [] : o.q.map(num)).join(' ');
  const report = {};
  const text = lod => Object.entries(groups[lod]).map(([g, list]) => {
    const box = join(list.filter(o => flat(o) && !o.round && o.c !== 'g')), rest = list.filter(o => !(flat(o) && !o.round && o.c !== 'g'));
    const keep = [...box, ...rest].filter(o => lod === 'mid' || o.fill || g === 'wheel' || g === 'steer' || (o.c.length === 1 && (lod !== 'near' || o.c === 'g')) || face(o) >= (o.sec === 'Por baixo' ? .9 : lod === 'near' ? (o.sec === 'Interior' ? 99 : /^[hta]$/.test(o.c) ? .05 : Math.abs(o.p[2]) > 7.4 && Math.abs(o.p[0]) > 1.3 ? .19 : NEAR) : o.sec === 'Interior' ? MIN*3 : MIN));
    keep.sort((m, n) => face(n) - face(m));
    report[lod + '.' + g] = [list.length, box.length + rest.length, keep.length];
    return `\t\t${g} = [[\n${keep.map(row).join('\n')}\n]],`;
  }).join('\n');
  groups.near.wheel = wheel().filter((o, i) => o.round || i === 17 || i === 19); delete groups.near.steer; groups.detail.wheel = wheel(); groups.detail.steer = steer();
  const v = a => `Vector3.new(${a.map(num).join(', ')})`, g = ([x, y, z]) => [z, y - PIVOT, -x];
  const code = `--!strict
-- slop-ignore-file: numbers only
-- The voxel street car, generated by tools/car_export.js from ui/mockups/carro/carro.js. Do not edit by hand.
-- One block per line: size xyz, centre xyz, colour, and a quaternion when it is turned.
-- Colour: rrggbb | p<percent> = body paint times that | h t a = head, tail and amber lamps. g = glass. * = taxi only, o = cylinder, w = wedge.
-- Faces -Z; the origin is the chassis centre, PIVOT over the road. Doors, wheel and steer have their own origin.
return {
	PIVOT = ${PIVOT},
	doors = { ${raw.doors.map(([n, a]) => `${n} = ${v(g(a))}`).join(', ')} },
	wheels = { ${raw.wheels.map(a => v(g(a))).join(', ')} }, -- front right, front left, rear right, rear left
	steer = { at = ${v(g(raw.steer[0]))}, tilt = ${num(raw.steer[1])} },
	detail = {
${text('detail')}
	} :: { [string]: string },
	near = {
${text('near')}
	} :: { [string]: string },
	mid = {
${text('mid')}
	} :: { [string]: string },
}
`;
  fs.writeFileSync(OUT, code);
  console.log(report, 'detail', Object.entries(report).filter(e => e[0].startsWith('detail')).reduce((n, e) => n + e[1][2]*(e[0] === 'detail.wheel' ? 4 : 1), 0), code.length + ' bytes');
})();
