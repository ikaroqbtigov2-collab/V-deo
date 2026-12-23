// The page: one street corner with every piece on it. Pick one and the camera goes to it alone.
import * as THREE from './three.module.min.js';
import * as cars from './veiculos.js';
import * as street from './rua.js';
import * as old from './antigo.js';
import * as far from './longe.js';

const $ = id => document.getElementById(id), clamp = (v, a, z) => Math.min(z, Math.max(a, v)), reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
const WALK = .6, PAINT = { van:0xb4b2aa, truck:0x5d2c2c, bus:0x86402e, container:0x4d5f68 };
const PAINTS = { van:[0xb4b2aa, 0x33475a, 0x3f5146, 0x26292d], truck:[0x5d2c2c, 0x33475a, 0x3f5146, 0xb4b2aa], bus:[0x86402e, 0x2f4a60, 0x44584b, 0x8b8468], container:[0x4d5f68, 0x6b3a30, 0x4c5a45, 0x7d6b48] };
// x, z on the street, turn (0 = front to the road), and what to frame: height of the middle, size
const PIECES = {
  van:{ name:'Van', x:-37, z:-6.4, ry:-Math.PI/2, mid:4.1, size:18, make:cars.van, was:old.van, note:'Furgão de entregas com cabine por dentro, porta de correr e portas de trás.' },
  truck:{ name:'Caminhão', x:-7, z:-6.4, ry:-Math.PI/2, mid:5.2, size:24, make:cars.truck, was:old.truck, note:'Hoje a van faz o papel dele. Aqui é um modelo próprio, com baú, tanque e rodas duplas.' },
  bus:{ name:'Ônibus', x:58, z:-6.4, ry:-Math.PI/2, mid:5.4, size:32, make:cars.bus, was:old.bus, note:'Bancos, barras, posto do motorista e letreiro da linha.' },
  lamp:{ name:'Poste', x:-26, z:4.6, mid:8, size:16.5, wide:9, make:street.lamp, was:old.lamp, note:'Base fundida, braço com voluta e luminária com lâmpadas.' },
  traffic:{ name:'Semáforo', x:-57, z:4.8, mid:8.2, size:17.5, wide:13, flip:true, make:street.traffic, was:old.traffic, note:'Dois focos com viseira, sinal de pedestre com botão e caixa de controle.' },
  busStop:{ name:'Ponto de ônibus', x:33, z:7.2, mid:5, size:12, make:street.busStop, was:old.busStop, note:'Vidros, banco de ripas, mapa das linhas aceso e placa de parada.' },
  newsstand:{ name:'Banca', x:12, z:12, mid:3.5, size:9, make:street.newsstand, was:old.newsstand, note:'Porta erguida, revistas nas prateleiras e jornais no balcão.' },
  bench:{ name:'Banco', x:-19, z:8, mid:1.7, size:6.4, make:street.bench, was:old.bench, note:'Pés de ferro e ripas de madeira parafusadas.' },
  bin:{ name:'Lixeira', x:-13.6, z:5, mid:2, size:4.6, make:street.bin, was:old.bin, note:'Grade de ripas, aros e tampa.' },
  hydrant:{ name:'Hidrante', x:-46, z:4.8, mid:1.6, size:4, make:street.hydrant, was:old.hydrant, note:'Bocas com tampa, parafusos e corrente.' },
  sign:{ name:'Placa de rua', x:41.5, z:4.8, mid:6.2, size:12.6, wide:9, make:street.sign, was:old.sign, note:'Nome da rua dos dois lados e placa de proibido estacionar.' },
  tree:{ name:'Árvore', x:22, z:6.4, mid:7.2, size:15, wide:13, make:street.tree, was:old.tree, note:'Galhos à mostra, folhas em tufos e grade no chão.' },
  container:{ name:'Contêiner', x:-80, z:15, mid:4.4, size:20, make:street.container, was:old.container, note:'Chapa ondulada, travas da porta e números de carga.' },
};

const renderer = new THREE.WebGLRenderer({ antialias:true, preserveDrawingBuffer:true });
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFSoftShadowMap;
$('stage').append(renderer.domElement);
const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(32, 1, .5, 600);
scene.background = new THREE.Color(); scene.fog = new THREE.Fog(0, 90, 330);
const sky = new THREE.HemisphereLight(0xf0f3f5, 0x77766f, 2.5), sun = new THREE.DirectionalLight(0xfff2df, 3.3);
sun.castShadow = true; sun.shadow.mapSize.set(4096, 4096); sun.shadow.bias = -.0004; sun.shadow.normalBias = .035; scene.add(sky, sun, sun.target);

// one mesh per finish; every block is an instance
const BOX = new THREE.BoxGeometry(1, 1, 1), CYL = new THREE.CylinderGeometry(.5, .5, 1, 28).rotateZ(Math.PI/2);
const finish = { P:new THREE.MeshStandardMaterial({ roughness:.42, metalness:.08 }), V:new THREE.MeshStandardMaterial({ roughness:.78 }), M:new THREE.MeshStandardMaterial({ roughness:.42, metalness:.35 }), G:new THREE.MeshStandardMaterial({ roughness:.12, metalness:.2, transparent:true, opacity:.55, depthWrite:false }) };
const lampOff = new THREE.MeshStandardMaterial({ roughness:.5 }), lampOn = new THREE.MeshBasicMaterial({ toneMapped:false });
const M4 = new THREE.Matrix4(), Q = new THREE.Quaternion(), V1 = new THREE.Vector3(), V2 = new THREE.Vector3(), COL = new THREE.Color();
function build(model, paint) {
  const group = new THREE.Group(), sets = new Map(); let seed = 7; const rnd = () => { seed = (seed*16807) % 2147483647; return seed/2147483647; };
  group.userData = { painted:[], inks:[], lamps:[], count:0 };
  for (const o of model.blocks) {
    const key = o.lamp ? 'L' + o.lamp : o.m + (o.k || ''); if (!sets.has(key)) sets.set(key, []); sets.get(key).push(o); group.userData.count++;
  }
  for (const [key, list] of sets) {
    const lamp = list[0].lamp, mesh = new THREE.InstancedMesh(list[0].k === 'c' ? CYL : BOX, lamp ? lampOff : finish[list[0].m], list.length);
    list.forEach((o, i) => {
      const at = model.groups?.[o.g] || [0, 0, 0];
      mesh.setMatrixAt(i, M4.compose(V1.set(o.p[0] + at[0], o.p[1] + at[1], o.p[2] + at[2]), o.q ? Q.set(...o.q) : Q.identity(), V2.set(...o.s)));
      const tone = 1 + (rnd() - .5)*(lamp || o.c.p ? 0 : .035);
      if (o.c.p) { group.userData.painted.push([mesh, i, o.c.p*tone]); COL.set(paint).multiplyScalar(o.c.p*tone); } else COL.set(o.c).multiplyScalar(tone);
      mesh.setColorAt(i, COL);
    });
    mesh.castShadow = !lamp && list[0].m !== 'G'; mesh.receiveShadow = !lamp; mesh.frustumCulled = false; mesh.renderOrder = list[0].m === 'G' ? 2 : 0;
    if (lamp) group.userData.lamps.push([lamp, mesh]);
    group.add(mesh);
  }
  for (const t of model.texts) { const w = writing(t); if (t.fg === 'auto') { group.userData.inks.push(w.material); w.material.color.set(ink(paint)); } group.add(w); }
  return group;
}
const ink = c => { const [r, g, b] = [c >> 16, c >> 8 & 255, c & 255]; return r*.3 + g*.59 + b*.11 > 120 ? 0x2f3b46 : 0xd6d2c6; };
function writing(t) {
  const k = 128, c = document.createElement('canvas'), g = c.getContext('2d'); c.width = Math.round(t.w*k); c.height = Math.round(t.h*k);
  if (t.bg) { g.fillStyle = t.bg; g.fillRect(0, 0, c.width, c.height); }
  let px = c.height*.78; const font = () => { g.font = `700 ${px}px "Roboto Condensed","Arial Narrow",sans-serif`; }; font();
  const room = c.width*.94; let wide = g.measureText(t.str).width; if (wide > room) { px *= room/wide; font(); wide = room; }
  g.fillStyle = t.fg === 'auto' ? '#2f3b46' : t.fg; g.textBaseline = 'middle'; g.textAlign = t.fit === 'left' ? 'left' : 'center'; g.fillText(t.str, t.fit === 'left' ? c.width*.02 : c.width/2, c.height*.53);
  const tex = new THREE.CanvasTexture(c); tex.colorSpace = THREE.SRGBColorSpace; tex.anisotropy = 8;
  if (t.fg === 'auto') { g.globalCompositeOperation = 'source-in'; g.fillStyle = '#fff'; g.fillRect(0, 0, c.width, c.height); }
  const m = new THREE.Mesh(new THREE.PlaneGeometry(t.w, t.h), t.led ? new THREE.MeshBasicMaterial({ map:tex, transparent:!t.bg, toneMapped:false }) : new THREE.MeshStandardMaterial({ map:tex, transparent:!t.bg, roughness:.8, polygonOffset:true, polygonOffsetFactor:-1 }));
  m.name = t.fg; m.position.set(...t.p); m.rotation.y = Math.PI + t.ry; m.receiveShadow = true; m.renderOrder = 3; return m;
}

// street ---------------------------------------------------------------------------------------------------
const ground = new THREE.Group(), town = new THREE.Group(); scene.add(ground, town);
{
  const blocks = [], b = (g, x0, x1, y0, y1, z0, z1, c, m = 'V') => g.push({ s:[x1 - x0, y1 - y0, z1 - z0], p:[(x0 + x1)/2, (y0 + y1)/2, (z0 + z1)/2], c, m });
  b(blocks, -190, 190, -.4, 0, -90, 3, 0x505256); b(blocks, -190, 190, -.4, WALK, 3, 3.7, 0x8e8c86); b(blocks, -190, 190, -.4, WALK - .03, 3.7, 90, 0x6f6e69);
  for (let x = -120; x < 120; x += 4) for (let z = 3.8; z < 36; z += 4) b(blocks, x + .04, x + 3.96, WALK - .05, WALK, z + .04, z + 3.96, [0x97958e, 0x918f88, 0x9c9a93][Math.abs(x*3 + Math.round(z)*7) % 3]);
  for (let x = -150; x < 150; x += 12) b(blocks, x, x + 6, 0, .03, -13.4, -13, 0xb9b6ac); for (const z of [.9, -29]) b(blocks, -190, 190, 0, .03, z, z + .3, 0xa9a69c);
  for (let i = 0; i < 9; i++) b(blocks, -72, -66, 0, .04, .4 - i*3.4, 2.1 - i*3.4, 0xb9b6ac);
  for (let x = -100; x < 110; x += 26) { b(blocks, x, x + 2.4, -.1, .02, 1.6, 2.8, 0x2c2d2f); for (let i = 0; i < 6; i++) b(blocks, x + .2 + i*.36, x + .36 + i*.36, 0, .05, 1.7, 2.7, 0x44464a); }
  ground.add(build({ blocks, texts:[] }));
  // calm buildings behind, so the pieces read against a wall
  const walls = [], W = [[-150, -76, 46, 0x8d8a82], [-74, -34, 34, 0x9a938a], [-32, 14, 52, 0x85888a], [16, 50, 38, 0x978d80], [84, 150, 48, 0x8b8d8b]];
  for (const [x0, x1, h, c] of W) {
    const z = 34; b(walls, x0, x1, 0, h, z, z + 24, c); b(walls, x0 - .3, x1 + .3, 0, 2.4, z - .5, z, 0x5e5d59); b(walls, x0 - .3, x1 + .3, 13, 14.2, z - .7, z, 0xa7a49b); b(walls, x0 - .5, x1 + .5, h, h + 1.4, z - .9, z + 24, 0xa7a49b);
    const n = Math.round((x1 - x0)/7.4), w = (x1 - x0)/n;
    for (let i = 0; i < n; i++) { const a = x0 + i*w + 1.1, e = a + w - 2.2; b(walls, a, e, 2.4, 11.4, z - .2, z + .1, 0x27313a); b(walls, a - .2, e + .2, 11.4, 11.9, z - .5, z, 0x6a6862); b(walls, (a + e)/2 - .1, (a + e)/2 + .1, 2.4, 11.4, z - .3, z, 0x4a4d50); for (let y = 16.5; y < h - 6; y += 8.4) { b(walls, a + .4, e - .4, y, y + 5.4, z - .15, z + .1, 0x2b363f); b(walls, a + .1, e - .1, y - .5, y, z - .5, z, 0xa7a49b); b(walls, a + .4, e - .4, y + 3.5, y + 3.66, z - .22, z, 0x55585a); } }
  }
  town.add(build({ blocks:walls, texts:[] }));
}

// pieces ---------------------------------------------------------------------------------------------------
const st = { piece:'rua', view:'tres', version:'novo', night:false, paint:{ ...PAINT } }, stands = {}, lights = [];
for (const [id, p] of Object.entries(PIECES)) {
  const model = p.make(), was = p.was(), stand = new THREE.Group(), road = p.z < 3; stand.position.set(p.x, road ? 0 : WALK, p.z); stand.rotation.y = p.ry || 0;
  p.looks = { novo:build(model, PAINT[id]), longe:build(far[id](), PAINT[id]), antes:build(was, PAINT[id]) };
  for (const g of Object.values(p.looks)) stand.add(g);
  scene.add(stand); stands[id] = stand;
}
const spot = (parent, x, y, z, tx, ty, tz, power, angle, color) => { const l = new THREE.SpotLight(color, power, 60, angle, .7, 1.4); l.position.set(x, y, z); l.target.position.set(tx, ty, tz); parent.add(l, l.target); lights.push(l); };
spot(stands.lamp, 0, 14.6, -3.7, 0, 0, -3.7, 420, 1.05, 0xffd9a0); spot(stands.van, 0, 2.7, -8.2, 0, .6, -30, 500, .5, 0xffedcc); spot(stands.truck, 0, 2.7, -11.3, 0, .6, -34, 500, .5, 0xffedcc); spot(stands.bus, 0, 2.5, -16.4, 0, .6, -40, 500, .5, 0xffedcc);
spot(stands.busStop, 0, 7.8, .1, 0, 0, .1, 220, 1.1, 0xfff0d6); spot(stands.newsstand, 0, 4.8, -1.6, 0, 1.4, -.4, 90, 1.1, 0xffdca8);
for (const z of [-9, 0, 9]) { const l = new THREE.PointLight(0xf3e6c8, 26, 15, 1.3); l.position.set(0, 7.6, z); stands.bus.add(l); lights.push(l); }

const TURN = { green:7, amber:2, all:1 };
function lampsNow(t) {
  const c = (t % 20 + 20) % 20, ns = c < TURN.green ? 'green' : c < 9 ? 'amber' : 'red', d = (c + 10) % 20, ew = d < TURN.green ? 'green' : d < 9 ? 'amber' : 'red';
  return { ns, ew, ped:ew === 'red' && ns !== 'red' ? 'green' : 'red' };
}
const NIGHT = new Set(['head', 'drl', 'fog', 'tail', 'marker', 'plate', 'inside', 'night']);
let shown = '';
function lightUp(t) {
  const s = lampsNow(t), key = JSON.stringify(s) + st.night; if (key === shown) return; shown = key;
  for (const p of Object.values(PIECES)) for (const g of Object.values(p.looks)) for (const [name, mesh] of g.userData.lamps) {
    const [a, b] = name.split('.'), on = name === 'neon' || (b ? s[a] === b : st.night && NIGHT.has(name));
    mesh.material = on ? lampOn : b ? dim : lampOff;
  }
}
const dim = new THREE.MeshStandardMaterial({ roughness:.5, color:0x4a4a4a });

// camera ----------------------------------------------------------------------------------------------------
const VIEWS = { tres:['Três quartos', Math.PI - .72, .2], frente:['Frente', Math.PI, .1], lado:['Lado', Math.PI/2, .08], costas:['Trás', .62, .2], cima:['De cima', Math.PI - .6, .8], perto:['De perto', Math.PI - .5, .14] };
const orb = { yaw:Math.PI - .5, pitch:.2, dist:90, at:new THREE.Vector3() }; let goal = null, dummy = null;
const facing = id => id === 'rua' ? 0 : stands[id].rotation.y;
function frame(name, jump) {
  st.view = name; const id = st.piece, onRoad = id !== 'rua' && (PIECES[id].z < 3 || PIECES[id].flip), [, yaw0, pitch] = VIEWS[name], yaw = onRoad ? -yaw0 : yaw0, to = { at:new THREE.Vector3(), yaw:yaw + facing(id), pitch, dist:0 };
  const w = innerWidth, h = innerHeight, tall = 2*Math.tan(camera.fov*Math.PI/360), free = Math.max(.4, ($('bar').getBoundingClientRect().top - (w <= 760 ? $('top').getBoundingClientRect().bottom : 0))/h);
  if (id === 'rua') { to.at.set(name === 'perto' ? -30 : 0, 5, 6); to.pitch = pitch*(name === 'tres' ? .75 : 1); to.yaw = { tres:Math.PI + .3, frente:Math.PI, lado:Math.PI/2 + .22, costas:Math.PI - .55, cima:Math.PI + .3, perto:Math.PI - .4 }[name]; to.dist = name === 'perto' ? 46 : name === 'lado' ? 92 : clamp(112/(tall*w/h), 76, 150); }
  else { const p = PIECES[id], road = p.z < 3; to.at.set(p.x, p.mid + (road ? 0 : WALK), p.z); if (id === 'lamp' || id === 'traffic') to.at.add(V1.set(0, 0, -2)); const wide = name === 'frente' && road ? p.size*.5 : p.wide || p.size, need = Math.max(wide*1.16/(tall*Math.min(w/h, 9)), Math.min(p.size, p.mid*2.3)*1.16/(tall*free)); to.dist = need*(name === 'perto' ? .48 : 1) + (road ? 4 : 1); if (road && name === 'perto') to.at.x += p.size*.3; }
  let d = (to.yaw - orb.yaw) % (Math.PI*2); if (d > Math.PI) d -= Math.PI*2; if (d < -Math.PI) d += Math.PI*2; to.yaw = orb.yaw + d;
  if (jump || reduce) { orb.at.copy(to.at); Object.assign(orb, { yaw:to.yaw, pitch:to.pitch, dist:to.dist }); goal = null; } else goal = to;
  mark();
}
function place() { const c = Math.cos(orb.pitch); camera.position.set(orb.at.x + Math.sin(orb.yaw)*c*orb.dist, Math.max(.7, orb.at.y + Math.sin(orb.pitch)*orb.dist), orb.at.z + Math.cos(orb.yaw)*c*orb.dist); camera.lookAt(orb.at); }

// state to screen ---------------------------------------------------------------------------------------------
const CAPTION = { novo:'Modelo novo', longe:'Leve, visto de longe', antes:'Como está hoje' };
function show() {
  const solo = st.piece !== 'rua';
  for (const [id, p] of Object.entries(PIECES)) { stands[id].visible = !solo || id === st.piece; for (const [v, g] of Object.entries(p.looks)) g.visible = v === st.version; }
  const p = PIECES[st.piece], n = g => g.userData.count, total = Object.values(PIECES).reduce((a, q) => a + n(q.looks[st.version]), 0);
  $('name').textContent = `${solo ? p.name : 'Rua inteira'}: ${(solo ? n(p.looks[st.version]) : total).toLocaleString('pt-BR')} blocos`;
  $('note').textContent = st.version === 'antes' ? CAPTION.antes : st.version === 'longe' ? CAPTION.longe : solo ? p.note : 'Toque numa peça para ver sozinha. Arraste para girar.';
  if (dummy) { dummy.visible = true; const v = solo ? PIECES[st.piece] : null; if (!v) dummy.position.set(-31, WALK, 9); else if (v.z < 3) dummy.position.set(v.x + { van:11.4, truck:14.4, bus:19.6 }[st.piece], 0, v.z + 3.4); else { const [ox, oz] = { lamp:[3, 0], traffic:[-3.4, 0], busStop:[7.4, 0], newsstand:[-1.6, -4.4], bench:[5, 0], bin:[3.3, 2], hydrant:[3.3, 2], sign:[3, 0], tree:[4.6, 0], container:[6.4, -8.4] }[st.piece]; dummy.position.set(v.x + ox, WALK, v.z + oz); dummy.rotation.y = st.piece === 'newsstand' ? Math.PI : 0; } }
  const N = st.night, c = N ? 0x1b242e : 0xaab1b2; scene.background.set(c); scene.fog.color.set(c); renderer.domElement.style.background = '#' + COL.set(c).getHexString();
  sky.intensity = N ? .8 : 2.5; sky.color.set(N ? 0x9db2cc : 0xf0f3f5); sky.groundColor.set(N ? 0x3a3c42 : 0x77766f); sun.intensity = N ? .6 : 3.3; sun.color.set(N ? 0x9fb6d8 : 0xfff2df);
  for (const l of lights) l.visible = N;
  const at = solo ? stands[st.piece].position : V1.set(-4, 0, 0), r = solo ? Math.max(14, p.size*1.15) : 78; sun.target.position.copy(at); sun.position.set(at.x + 30, 74, at.z - 62); Object.assign(sun.shadow.camera, { left:-r, right:r, top:r, bottom:-r, near:10, far:220 }); sun.shadow.camera.updateProjectionMatrix();
  shown = ''; mark(); $('colors').hidden = !solo || !PAINTS[st.piece]; if (solo && PAINTS[st.piece]) [...$('colors').children].forEach((b, i) => { b.style.setProperty('--c', '#' + PAINTS[st.piece][i].toString(16).padStart(6, '0')); });
}
function paint(id, color) { st.paint[id] = color; for (const g of Object.values(PIECES[id].looks)) { for (const m of g.userData.inks) m.color.set(ink(color)); const done = new Set(); for (const [mesh, i, k] of g.userData.painted) { mesh.setColorAt(i, COL.set(color).multiplyScalar(k)); done.add(mesh); } for (const m of done) m.instanceColor.needsUpdate = true; } }
const button = (box, key, value, label) => { const b = document.createElement('button'); b.type = 'button'; b.dataset[key] = value; b.id = key + '-' + value; b.textContent = label; $(box).append(b); return b; };
function mark() { for (const b of document.querySelectorAll('#bar button')) { const d = b.dataset, on = d.piece ? d.piece === st.piece : d.view ? d.view === st.view : d.version ? d.version === st.version : d.night ? st.night : d.color ? PAINTS[st.piece]?.[+d.color] === st.paint[st.piece] : false; b.classList.toggle('on', on); b.setAttribute('aria-pressed', on); } }
button('pieces', 'piece', 'rua', 'Rua inteira'); for (const [id, p] of Object.entries(PIECES)) button('pieces', 'piece', id, p.name);
for (const [id, v] of Object.entries(VIEWS)) button('views', 'view', id, v[0]);
{ const c = document.createElement('div'); c.id = 'colors'; $('opts').append(c); for (let i = 0; i < 4; i++) { const b = button('colors', 'color', i, ''); b.className = 'swatch'; b.setAttribute('aria-label', 'Cor ' + (i + 1)); } }
for (const [id, l] of [['novo', 'Novo'], ['antes', 'Antes'], ['longe', 'De longe']]) button('opts', 'version', id, l); button('opts', 'night', '1', 'Noite');
$('bar').addEventListener('click', e => {
  const b = e.target.closest('button'), d = b?.dataset; if (!d) return;
  if (d.piece) { st.piece = d.piece; show(); frame(st.view === 'perto' || st.view === 'cima' ? 'tres' : st.view); b.scrollIntoView({ inline:'center', block:'nearest', behavior:reduce ? 'auto' : 'smooth' }); } else if (d.view) frame(d.view); else if (d.version) { st.version = d.version; show(); } else if (d.night) { st.night = !st.night; show(); } else if (d.color) { paint(st.piece, PAINTS[st.piece][+d.color]); mark(); }
});
const el = renderer.domElement, fingers = new Map(); let pinch = 0;
el.addEventListener('pointerdown', e => { fingers.set(e.pointerId, [e.clientX, e.clientY]); el.setPointerCapture(e.pointerId); goal = null; pinch = 0; });
el.addEventListener('pointermove', e => {
  const p = fingers.get(e.pointerId); if (!p) return; const dx = e.clientX - p[0], dy = e.clientY - p[1]; fingers.set(e.pointerId, [e.clientX, e.clientY]);
  if (fingers.size > 1) { const [a, b] = [...fingers.values()], d = Math.hypot(a[0] - b[0], a[1] - b[1]); if (pinch) zoom(pinch/d); pinch = d; return; }
  if (e.buttons & 2 || e.shiftKey) { const k = orb.dist*.0011; orb.at.x -= Math.cos(orb.yaw)*dx*k; orb.at.z += Math.sin(orb.yaw)*dx*k; orb.at.y = clamp(orb.at.y + dy*k, .4, 24); return; }
  orb.yaw -= dx*.0062; orb.pitch = clamp(orb.pitch + dy*.005, -.25, 1.45);
});
for (const n of ['pointerup', 'pointercancel']) el.addEventListener(n, e => { fingers.delete(e.pointerId); pinch = 0; });
const zoom = k => { goal = null; orb.dist = clamp(orb.dist*k, 3, 190); };
el.addEventListener('wheel', e => { e.preventDefault(); zoom(Math.exp(clamp(e.deltaY, -120, 120)*.0012)); }, { passive:false }); el.addEventListener('contextmenu', e => e.preventDefault());

function size() {
  const w = innerWidth, h = innerHeight, bar = $('bar').getBoundingClientRect().top, top = w <= 760 ? $('top').getBoundingClientRect().bottom : 0;
  renderer.setSize(w, h); camera.aspect = w/h; camera.setViewOffset(w, h, 0, h/2 - (top + bar)/2, w, h); camera.updateProjectionMatrix(); frame(st.view, true);
}
function draw(t, dt) {
  if (goal) { const k = 1 - Math.exp(-dt*5.5); orb.at.lerp(goal.at, k); for (const n of ['yaw', 'pitch', 'dist']) orb[n] += (goal[n] - orb[n])*k; if (Math.abs(goal.dist - orb.dist) < .02 && Math.abs(goal.yaw - orb.yaw) < .002) goal = null; }
  place(); town.visible = camera.position.z < 33; lightUp(t); renderer.render(scene, camera);
}
async function start() {
  try { await document.fonts.load('700 40px "Roboto Condensed"'); } catch {}
  const [geo, tex] = await Promise.all([fetch('rig.json').then(r => r.json()), new THREE.TextureLoader().loadAsync('boneco.png')]);
  tex.flipY = false; tex.colorSpace = THREE.SRGBColorSpace; const skin = new THREE.MeshStandardMaterial({ map:tex, roughness:.75, alphaTest:.1 }); dummy = new THREE.Group();
  for (const [n, x, y] of [['Torso', 0, 3], ['Head', 0, 4.5], ['Right Arm', 1.5, 3], ['Left Arm', -1.5, 3], ['Right Leg', .5, 1], ['Left Leg', -.5, 1]]) { const d = geo[n], g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(d.p, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(d.uv, 2)); g.setIndex(d.i); g.computeVertexNormals(); const m = new THREE.Mesh(g, n === 'Head' ? skin : new THREE.MeshStandardMaterial({ color:/Arm/.test(n) ? 0xb99a7e : n === 'Torso' ? 0x55606a : 0x3a3f45, roughness:.75 })); m.position.set(x, y, 0); m.castShadow = m.receiveShadow = true; dummy.add(m); }
  scene.add(dummy); addEventListener('resize', size); show(); size();
  const hot = window.claude?.hot, back = d => { if (!d?.piece || !(d.piece === 'rua' || PIECES[d.piece])) return; Object.assign(st, { piece:d.piece, version:CAPTION[d.version] ? d.version : 'novo', night:!!d.night }); show(); frame(VIEWS[d.view] ? d.view : 'tres', true); };
  hot?.snapshot?.(() => ({ piece:st.piece, view:st.view, version:st.version, night:st.night })); if (hot?.ready) hot.ready(back); else back(hot?.data);
  window.__rua = { st, show, frame, orb, PIECES, draw:() => draw(0, 1), size }; let last = performance.now();
  (function tick(t) { if (!window.__hold) draw(t/1000, Math.min(.05, Math.max(0, t - last)/1000)); last = t; requestAnimationFrame(tick); })(last);
  $('load').remove();
}
start().catch(e => { $('load').textContent = 'Não deu para abrir o 3D neste aparelho.'; console.error(e); });
