// The page: one street, three vehicles, the R6 dummy that gets in, gets out (poses.js) or takes each from its driver (roubar.js) and the player's controls.
import * as THREE from '../props/three.module.min.js';
import * as cars from '../props/veiculos.js';
const $ = id => document.getElementById(id), all = s => document.querySelectorAll(s), clamp = (v, a = 0, z = 1) => Math.min(z, Math.max(a, v)), ease = s => s*s*(3 - 2*s);
const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
const script = src => new Promise((ok, no) => { const s = document.createElement('script'); s.src = src; s.onload = ok; s.onerror = no; document.head.append(s); });

// rob: cameras that leave room for the driver on the road; cut: what "Sem teto" takes away; hot: engine on from (in) / until (out); shut: the door closes; sit: the weight is in from..to
const CARS = {
  van:{ name:'Van', paint:0xb4b2aa, curb:5.4, cut:o => o.p[1] > 6.72 || (o.p[0] < 9 && o.p[1] > 4.5 && o.m === 'G' && o.p[2] < -4), hot:[258, 25], shut:[223, 214], sit:[[126, 166], [106, 136]], sink:.05,
    at:[-3, 3, -3.2], views:{ geral:[-1.02, .24, 19], porta:[-1.32, .26, 14], lado:[-Math.PI/2, .08, 18], cima:[-1.72, 1.15, 18, 1], frente:[-2.72, .24, 15], dentro:[2.55, .5, 7.5, 1, [-1.7, 4, -3.4]] },
    rob:{ geral:[-1.2, .5, 24, 0, [-5, 2, -2.2]], porta:[-1.25, .55, 16, 0, [-4.4, 2.6, -2.8]], cima:[-1.72, 1.1, 22, 1, [-5, 2, -2.4]], frente:[-2.8, .3, 20, 0, [-5, 2.4, -2.6]] } },
  truck:{ name:'Caminhão', paint:0x5d2c2c, curb:5.6, cut:o => o.p[2] < -5.65 && (o.p[1] > 7.45 || (o.m === 'G' && o.p[2] < -8.8 && Math.abs(o.p[0]) < 1)), hot:[322, 28], shut:[281, 293], sit:[[206, 256], [120, 208]], sink:.03,
    at:[-3.4, 3.7, -8], views:{ geral:[-1.02, .22, 23], porta:[-1.32, .24, 15], lado:[-Math.PI/2, .08, 21], cima:[-1.72, 1.12, 20, 1], frente:[-2.72, .24, 18], dentro:[2.5, .55, 8.5, 1, [-2, 5, -8]] },
    rob:{ geral:[-.72, .36, 27, 0, [-4.8, 2.8, -7.4]], porta:[-.55, .34, 17, 0, [-4.2, 3.6, -7.8]], cima:[-1.72, 1.08, 24, 1, [-5.4, 2.4, -7.2]], frente:[-2.8, .3, 22, 0, [-5.2, 3, -7.6]] } },
  bus:{ name:'Ônibus', paint:0x86402e, curb:9.4, cut:o => o.p[1] > 8.3 || (o.p[0] > 3.6 && o.p[2] < -11.9 && o.p[1] > 1.4) || (o.p[0] > 3.6 && o.p[1] > 4.7), hot:[326, 1e4], shut:[299, 285], sit:[[92, 140], [150, 206]], sink:.02,
    at:[2.4, 3.6, -13], views:{ geral:[2.18, .2, 24], porta:[1.55, .22, 17], lado:[Math.PI/2, .1, 21, 1], cima:[1.75, 1.12, 21, 1], frente:[2.7, .24, 18], dentro:[.62, .5, 9.5, 1, [-1, 4, -13.4]] },
    rob:{ geral:[2.3, .36, 27, 0, [3.4, 2.8, -12]], porta:[2.35, .3, 17, 1, [2, 3.8, -13]], cima:[1.75, 1.08, 24, 1, [2.6, 2.6, -11.6]] } },
};

const renderer = new THREE.WebGLRenderer({ antialias:true, preserveDrawingBuffer:true }); renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFSoftShadowMap; $('stage').append(renderer.domElement);
const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(34, 1, .3, 400); scene.background = new THREE.Color(0xaab1b2); scene.fog = new THREE.Fog(0xaab1b2, 60, 190);
const sky = new THREE.HemisphereLight(0xf0f3f5, 0x77766f, 2.5), sun = new THREE.DirectionalLight(0xfff2df, 3.1); sun.castShadow = true; sun.shadow.mapSize.set(2048, 2048); sun.shadow.bias = -.0004; sun.shadow.normalBias = .03; scene.add(sky, sun, sun.target);
Object.assign(sun.shadow.camera, { left:-22, right:22, top:22, bottom:-22, near:5, far:120 });

// blocks: one mesh a finish, every block an instance
const BOX = new THREE.BoxGeometry(1, 1, 1), CYL = new THREE.CylinderGeometry(.5, .5, 1, 28).rotateZ(Math.PI/2), std = o => new THREE.MeshStandardMaterial(o);
const FINISH = { P:std({ roughness:.42, metalness:.08 }), V:std({ roughness:.78 }), M:std({ roughness:.42, metalness:.35 }), G:std({ roughness:.12, metalness:.1, transparent:true, opacity:.42, depthWrite:false }) };
const lampOff = std({ roughness:.5 }), lampOn = new THREE.MeshBasicMaterial({ toneMapped:false }), M4 = new THREE.Matrix4(), Q = new THREE.Quaternion(), A = new THREE.Vector3(), B = new THREE.Vector3(), COL = new THREE.Color();
function build(blocks, paint = 0) {
  const g = new THREE.Group(), sets = new Map(); let seed = 7; const rnd = () => (seed = seed*16807 % 2147483647)/2147483647; g.userData.lamps = [];
  for (const o of blocks) { const k = o.lamp ? 'L' + o.lamp : o.m + (o.k || ''); if (!sets.has(k)) sets.set(k, []); sets.get(k).push(o); }
  for (const list of sets.values()) {
    const { lamp, k, m } = list[0], mesh = new THREE.InstancedMesh(k === 'c' ? CYL : BOX, lamp ? lampOff : FINISH[m], list.length);
    list.forEach((o, i) => {
      mesh.setMatrixAt(i, M4.compose(A.set(...o.p), o.q ? Q.set(...o.q) : Q.identity(), B.set(...o.s))); const tone = 1 + (rnd() - .5)*(lamp || o.c.p ? 0 : .035);
      mesh.setColorAt(i, o.c.p ? COL.set(paint).multiplyScalar(o.c.p*tone) : COL.set(o.c).multiplyScalar(tone));
    });
    mesh.castShadow = !lamp && m !== 'G'; mesh.receiveShadow = !lamp; mesh.frustumCulled = false; mesh.renderOrder = m === 'G' ? 2 : 0; if (lamp) g.userData.lamps.push([lamp, mesh]); g.add(mesh);
  }
  return g;
}
function writing(t, paint) {
  const c = document.createElement('canvas'), g = c.getContext('2d'); c.width = t.w*96; c.height = t.h*96; if (t.bg) { g.fillStyle = t.bg; g.fillRect(0, 0, c.width, c.height); }
  let px = c.height*.78; const font = () => g.font = `700 ${px}px "Roboto Condensed","Arial Narrow",sans-serif`; font(); const w = g.measureText(t.str).width; if (w > c.width*.94) { px *= c.width*.94/w; font(); }
  const [r, v, b] = [paint >> 16, paint >> 8 & 255, paint & 255]; g.fillStyle = t.fg === 'auto' ? r*.3 + v*.59 + b*.11 > 120 ? '#2f3b46' : '#d6d2c6' : t.fg; g.textBaseline = 'middle'; g.textAlign = 'center'; g.fillText(t.str, c.width/2, c.height*.53);
  const map = new THREE.CanvasTexture(c); map.colorSpace = THREE.SRGBColorSpace; map.anisotropy = 8;
  const m = new THREE.Mesh(new THREE.PlaneGeometry(t.w, t.h), t.led ? new THREE.MeshBasicMaterial({ map, transparent:!t.bg, toneMapped:false }) : std({ map, transparent:!t.bg, roughness:.8, polygonOffset:true, polygonOffsetFactor:-1 }));
  m.position.set(...t.p); m.rotation.y = Math.PI + t.ry; m.renderOrder = 3; return m;
}

// street: road along Z, sidewalk on the right of the vehicle, calm fronts on both sides
const street = new THREE.Group(); scene.add(street);
{
  const list = [], b = (x0, x1, y0, y1, z0, z1, c) => list.push({ s:[x1 - x0, y1 - y0, z1 - z0], p:[(x0 + x1)/2, (y0 + y1)/2, (z0 + z1)/2], c, m:'V' });
  b(-26, 0, -.4, 0, -110, 110, 0x505256); b(0, .7, -.4, .6, -110, 110, 0x8e8c86); b(.7, 60, -.4, .57, -110, 110, 0x6f6e69); b(-70, -26, -.4, .57, -110, 110, 0x85837c);
  for (let z = -60; z < 60; z += 4) for (let x = .8; x < 16; x += 4) b(x + .04, x + 3.96, .5, .6, z + .04, z + 3.96, [0x97958e, 0x918f88, 0x9c9a93][Math.abs(z*3 + Math.round(x)*7) % 3]);
  for (let z = -102; z < 100; z += 12) b(-13.2, -12.8, 0, .03, z, z + 6, 0xb9b6ac);
  for (const [x, s] of [[16, 1], [-56, -1]]) [[-110, -62, 46, 0x8d8a82], [-60, -21, 34, 0x9a938a], [-19, 27, 52, 0x85888a], [29, 64, 38, 0x978d80], [66, 110, 48, 0x8b8d8b]].forEach(([z0, z1, h, c]) => {
    const w = (d0, d1, y0, y1, a, e, col) => b(Math.min(x + s*d0, x + s*d1), Math.max(x + s*d0, x + s*d1), y0, y1, a, e, col); w(0, 24, 0, h, z0, z1, c); w(-.5, 0, 0, 2.4, z0 - .3, z1 + .3, 0x5e5d59); w(-.7, 0, 13, 14.2, z0 - .3, z1 + .3, 0xa7a49b); w(-.9, 24, h, h + 1.4, z0 - .5, z1 + .5, 0xa7a49b);
    const n = Math.round((z1 - z0)/7.4), d = (z1 - z0)/n;
    for (let i = 0; i < n; i++) { const a = z0 + i*d + 1.1, e = a + d - 2.2; w(-.2, .1, 2.4, 11.4, a, e, 0x27313a); w(-.5, 0, 11.4, 11.9, a - .2, e + .2, 0x6a6862); w(-.3, 0, 2.4, 11.4, (a + e)/2 - .1, (a + e)/2 + .1, 0x4a4d50); for (let y = 16.5; y < h - 6; y += 8.4) { w(-.15, .1, y, y + 5.4, a + .4, e - .4, 0x2b363f); w(-.5, 0, y - .5, y, a + .1, e - .1, 0xa7a49b); } }
  });
  street.add(build(list));
}

const loads = [fetch('../props/rig.json').then(r => r.json()), new THREE.TextureLoader().loadAsync('../props/boneco.png'), document.fonts.load('700 40px "Roboto Condensed"').catch(() => {})];
globalThis.THREE = THREE; await script('../carro/entrar.js'); await script('poses.js'); await script('roubar.js'); await script('../carro/pedestre.js');
const P = VEICULOS, toV = new THREE.Matrix4().set(0, 0, 1, 0, 0, 1, 0, 0, -1, 0, 0, 0, 0, 0, 0, 1);                    // the keys look to X, the models to -Z
const [geo, tex] = await Promise.all(loads); tex.flipY = false; tex.colorSpace = THREE.SRGBColorSpace; tex.anisotropy = 8;
const skin = std({ map:tex, roughness:.75, alphaTest:.1 }), rig = {}, dummy = new THREE.Group();
for (const n in geo) { const d = geo[n], g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(d.p, 3)); if (d.n) g.setAttribute('normal', new THREE.Float32BufferAttribute(d.n, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(d.uv, 2)); g.setIndex(d.i); if (!d.n) g.computeVertexNormals(); const m = rig[n] = new THREE.Mesh(g, skin); m.matrixAutoUpdate = false; m.castShadow = m.receiveShadow = true; m.frustumCulled = false; dummy.add(m); }
// who drives: one of the city's people, six instanced limbs
const PEOPLE = { van:'Entregador', truck:'Motociclista', bus:'Taxista' };
function person(name) {
  const g = new THREE.Group(), limbs = {}, list = PEDESTRE.build({ ...PEDESTRE.LOOKS.find(l => l.name === name), carry:null }), cloth = std({ roughness:.86, metalness:.02 });
  for (const part of new Set(list.map(b => b.part))) {
    const own = list.filter(b => b.part === part), m = limbs[part] = new THREE.InstancedMesh(BOX, cloth, own.length); own.forEach((b, i) => { m.setMatrixAt(i, M4.makeScale(b.sx, b.sy, b.sz).setPosition(b.x, b.y, b.z)); m.setColorAt(i, COL.set(b.c)); });
    m.castShadow = m.receiveShadow = true; m.frustumCulled = m.matrixAutoUpdate = false; g.add(m);
  }
  return { g, limbs };
}
for (const [id, c] of Object.entries(CARS)) {
  const model = cars[id](), sets = { body:[], cut:[] }; c.g = new THREE.Group(); c.parts = {}; c.lamps = []; c.clips = P[id];
  for (const o of model.blocks) {
    if (o.g && !o.g.startsWith('wheel')) (sets[o.g] ||= []).push(o);
    else { const at = model.groups[o.g] || [0, 0, 0], w = { ...o, p:o.p.map((v, i) => v + at[i]) }; sets[!o.g && c.cut(w) ? 'cut' : 'body'].push(w); }
  }
  for (const [n, list] of Object.entries(sets)) { const g = c.parts[n] = build(list, c.paint); if (model.groups[n]) g.position.set(...model.groups[n]); c.lamps.push(...g.userData.lamps); c.g.add(g); }
  c.man = person(PEOPLE[id]); c.g.add(c.man.g);
  for (const t of model.texts) c.g.add(writing(t, c.paint)); scene.add(c.g);
}

// player -----------------------------------------------------------------------------------------------------
const st = { car:'van', mode:'entrar', f:0, play:!reduce, speed:1, cut:false, view:'geral' }, orb = { yaw:0, pitch:0, dist:1, at:new THREE.Vector3() }; let goal = null, wait = 0;
const mark = (sel, key, v) => all(sel).forEach(e => { const on = e.dataset[key] === String(v); e.classList.toggle('on', on); e.setAttribute('aria-pressed', on); }), clip = () => CARS[st.car].clips[st.mode];
function cut(on) { st.cut = on; for (const c of Object.values(CARS)) c.parts.cut.visible = !on; $('cut').classList.toggle('on', on); $('cut').setAttribute('aria-pressed', on); }
function view(n, jump) {
  const c = CARS[st.car], [yaw, pitch, dist, open, at] = (st.mode === 'roubar' && c.rob[n]) || c.views[n]; st.view = n; goal = { yaw, pitch, dist:dist*clamp(1.15*innerHeight/innerWidth, 1, 1.55), at:new THREE.Vector3(...(at || c.at)) }; goal.yaw += Math.round((orb.yaw - yaw)/(2*Math.PI))*2*Math.PI; cut(!!open);
  if (jump || reduce) { Object.assign(orb, goal); goal = null; } mark('[data-view]', 'view', n);
}
function speed(v) { st.speed = v; all('[data-speed]').forEach(e => { const on = +e.dataset.speed === v; e.classList.toggle('on', on); e.setAttribute('aria-pressed', on); }); }
function play(on) { st.play = on; $('play').textContent = on ? 'Pausar' : 'Tocar'; }
function mode(n) { st.mode = n; st.f = 0; wait = 0; $('scrub').max = clip().LEN; $('phases').innerHTML = clip().PHASES.map(([a, z, t]) => `<span style="flex:${z - a} 1 0" title="${t}">${t}</span>`).join(''); mark('[data-mode]', 'mode', n); }
function pick(id, jump) {
  st.car = id; for (const [n, c] of Object.entries(CARS)) c.g.visible = n === id; const c = CARS[id]; c.g.add(dummy); $('name').textContent = c.name; street.position.x = c.curb; mark('[data-car]', 'car', id);
  const side = id === 'bus' ? 1 : -1; sun.position.set(c.at[0] + side*26, 44, c.at[2] - 10); sun.target.position.set(...c.at); mode(st.mode); view(st.view, jump);
}
all('[data-car]').forEach(e => e.onclick = () => { pick(e.dataset.car, true); play(true); }); all('[data-mode]').forEach(e => e.onclick = () => { mode(e.dataset.mode); view(st.view); play(true); });
all('[data-view]').forEach(e => e.onclick = () => view(e.dataset.view)); all('[data-speed]').forEach(e => e.onclick = () => speed(+e.dataset.speed));
$('cut').onclick = () => cut(!st.cut); $('play').onclick = () => { if (st.f >= clip().LEN) st.f = 0; play(!st.play); }; $('scrub').oninput = () => { st.f = +$('scrub').value; play(false); };
addEventListener('keydown', e => { if (e.code === 'Space' && e.target === document.body) { e.preventDefault(); $('play').click(); } });
const el = renderer.domElement, pts = new Map(), gap = () => { const [a, z] = [...pts.values()]; return Math.hypot(a[0] - z[0], a[1] - z[1]); };
el.addEventListener('pointerdown', e => { pts.set(e.pointerId, [e.clientX, e.clientY]); goal = null; el.setPointerCapture(e.pointerId); });
el.addEventListener('pointermove', e => {
  const p = pts.get(e.pointerId); if (!p) return; const d0 = pts.size === 2 ? gap() : 0; pts.set(e.pointerId, [e.clientX, e.clientY]);
  if (pts.size === 2) { orb.dist = clamp(orb.dist*d0/Math.max(gap(), 1), 4, 60); return; }
  orb.yaw -= (e.clientX - p[0])*.007; orb.pitch = clamp(orb.pitch + (e.clientY - p[1])*.006, -.15, 1.45);
});
for (const n of ['pointerup', 'pointercancel']) el.addEventListener(n, e => pts.delete(e.pointerId));
el.addEventListener('wheel', e => { e.preventDefault(); goal = null; orb.dist = clamp(orb.dist*(1 + Math.sign(e.deltaY)*.09), 4, 60); }, { passive:false });

const bump = (f, a, len) => f > a && f < a + len ? Math.sin((f - a)/len*Math.PI) : 0, NIGHT = new Set(['drl', 'marker', 'inside', 'tail']);
function pose(f) {
  const c = CARS[st.car], k = clip(), p = k.solve(f), out = st.mode === 'sair', rob = st.mode === 'roubar', late = rob ? k.S : 0; for (const n in rig) rig[n].matrix.multiplyMatrices(toV, p.parts[n]);
  c.man.g.visible = rob; if (rob) { const m = k.man.solve(f).parts; for (const n in c.man.limbs) c.man.limbs[n].matrix.multiplyMatrices(toV, m[n]); }
  if (c.parts.door) c.parts.door.rotation.y = -p.door; else { c.parts.leafA0.rotation.y = -p.door; c.parts.leafA1.rotation.y = p.door; }
  // the vehicle answers: sinks a little to the driver's side, rocks when the door shuts, shivers with the engine
  const on = out ? f < c.hot[1] : f > c.hot[0] + late || (rob && f < k.off), [a, z] = c.sit[+out], sit = ease(clamp((f - late - a)/(z - a))), w = out ? 1 - sit : rob ? Math.max(sit, 1 - ease(clamp((f - k.loose[0])/(k.loose[1] - k.loose[0])))) : sit, side = st.car === 'bus' ? -1 : 1, jolt = out ? c.hot[1] : c.hot[0] + late;
  c.g.position.y = -c.sink*w + .012*bump(f, jolt, 12) + (on ? .002*Math.sin(f*1.9) : 0); c.g.rotation.z = side*(.1*c.sink*w - (st.car === 'bus' ? 0 : .06*c.sink*2*bump(f, c.shut[+out] + late, 10)));
  for (const [n, m] of c.lamps) m.material = (on && NIGHT.has(n)) || n === 'button' ? lampOn : lampOff;
  const i = k.PHASES.findIndex(([s, e]) => f >= s && f < e), n = i < 0 ? k.PHASES.length - 1 : i; $('now').textContent = k.PHASES[n][2]; [...$('phases').children].forEach((e, j) => e.classList.toggle('on', j === n)); $('scrub').value = f;
}
function step(dt) {
  const { LEN } = clip(); if (st.play) { if (st.f < LEN) { st.f = Math.min(LEN, st.f + dt*60*st.speed); wait = 0; } else if ((wait += dt) > 1.1) st.f = 0; } pose(st.f);
  if (goal) { const k = 1 - Math.exp(-dt*5); for (const q of ['yaw', 'pitch', 'dist']) orb[q] += (goal[q] - orb[q])*k; orb.at.lerp(goal.at, k); if (Math.abs(goal.dist - orb.dist) + Math.abs(goal.yaw - orb.yaw) + orb.at.distanceTo(goal.at) < .01) goal = null; }
  const c = Math.cos(orb.pitch); camera.position.set(orb.at.x + Math.sin(orb.yaw)*c*orb.dist, Math.max(.3, orb.at.y + Math.sin(orb.pitch)*orb.dist), orb.at.z + Math.cos(orb.yaw)*c*orb.dist); camera.lookAt(orb.at);
}
function size() { const w = innerWidth, h = innerHeight, r = $('bar').getBoundingClientRect(), top = w <= 480 ? $('cars').getBoundingClientRect().bottom : 0; renderer.setSize(w, h); camera.aspect = w/h; camera.setViewOffset(w, h, 0, h/2 - (top + r.top)/2, w, h); camera.updateProjectionMatrix(); }
addEventListener('resize', () => { size(); view(st.view, true); }); size(); speed(1); pick('van', true); play(st.play); if (reduce) st.f = 140;
const hot = window.claude?.hot, back = d => { if (d && CARS[d.car] && typeof d.f === 'number') { st.mode = CARS.van.clips[d.mode] ? d.mode : 'entrar'; pick(d.car, true); if (CARS.van.views[d.view]) view(d.view, true); st.f = d.f; if (d.speed) speed(d.speed); play(!!d.play); } };
hot?.snapshot?.(() => ({ car:st.car, mode:st.mode, f:st.f, view:st.view, speed:st.speed, play:st.play })); if (hot?.ready) hot.ready(back); else back(hot?.data);
window.__anim = { st, orb, step, view, mode, pick, cut, play, CARS, camera, render:() => renderer.render(scene, camera) };
let last = performance.now(); $('load').remove();
(function frame(t) { if (!window.__hold) { step(Math.min(.05, Math.max(0, t - last)/1000)); renderer.render(scene, camera); } last = t; requestAnimationFrame(frame); })(last);
