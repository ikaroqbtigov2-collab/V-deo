// The page "Gente da rua": plays recordings of the game's own code (PedRules, PedMind, PedestrianService and
// PedestrianController, TrafficRules) on the street of the place. tools/gente/ makes the recordings.
import * as THREE from './three.module.min.js';
import { loadRig, body } from './elenco.js';

const $ = id => document.getElementById(id), clamp = (x, a, z) => Math.min(z, Math.max(a, x));
const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
const PAINT = [0x24262a, 0xb8b6af, 0x888b8f, 0x2a364c, 0x462224, 0x2e3c33, 0x5c5e62, 0x7d6c55], TAXI = 0xb98a2c, BUS = 0x86402e;
const LOW = { car: 2.35, taxi: 2.35 }, FEW = matchMedia('(max-width: 760px)').matches;

// at: what the camera looks at: a person of the recording, or a place. yaw, pitch, dist: from where.
const SCENES = {
	calmo: { seconds: 30, at: [8, 3, 12], cam: [2.35, .3, 34], parts: [
		{ t: 0, name: 'Na calçada', note: 'Cada um tem seu passo. Desviam uns dos outros, param na vitrine, olham o celular, andam em dupla e conversam.' }] },
	medo: { seconds: 50, at: [2, 3, 49], cam: [2.3, .42, 46], parts: [
		{ t: 0, name: 'Antes', note: 'Rua normal. Ninguém sabe o que vem.', who: 4568 },
		{ t: 3.6, name: 'Susto', note: 'A variante cai na rua. Quem está perto se assusta, vira para ela e só então corre.', who: 4568 },
		{ t: 7, name: 'Esconderijo', note: 'Cada um escolhe onde se esconder: atrás de carro, de banca, de árvore ou na esquina do prédio.', who: 4482, cam: [-2.5, .4, 26] },
		{ t: 17, name: 'Rodeia', note: 'A variante anda, e quem está atrás do carro dá a volta agachado para continuar fora da vista.', who: 4508, cam: [-2.2, .75, 34] },
		{ t: 24, name: 'Foi embora', note: 'Mesmo sem ver nada, esperam um pouco. Os medrosos esperam mais.', who: 4508, cam: [-2.6, .35, 24] },
		{ t: 34, name: 'Espia e volta', note: 'Espiam por cima, levantam, olham em volta e voltam para o caminho.', who: 4508, cam: [-2.6, .35, 26] }] },
	ossos: { seconds: 58, at: [-24, 3, 24], cam: [1.0, .4, 32], parts: [
		{ t: 0, name: 'Antes', note: 'Gente na calçada, cada um na sua.', who: 4482 },
		{ t: 3, name: 'Os golpes', note: 'Um soco joga a pessoa longe. A maioria sobrevive ao primeiro, com um ou mais ossos quebrados.', who: 4482 },
		{ t: 7.4, name: 'No chão', note: 'Quem bateu a cabeça fica desmaiado mais tempo. Depois se contorce segurando o que dói.', who: 4494, cam: [1.1, .5, 24] },
		{ t: 13.8, name: 'Perna quebrada', note: 'Não consegue mais andar direito: manca ou se arrasta até a parede e fica sentada ali.', who: 4494, cam: [1.1, .35, 24] },
		{ t: 20.5, name: 'Braço quebrado', note: 'Levanta e vai embora andando, segurando o braço. O osso continua quebrado.', who: 4505, cam: [2.7, .35, 22] },
		{ t: 32, name: 'Socorro', note: 'Quando o perigo passa, alguém com coragem se ajoelha ao lado e depois liga pedindo ajuda.', who: 4507, cam: [1.0, .35, 24] }] },
	curvas: { seconds: 54, at: [-2, 0, -31], cam: [2.36, .95, 92], parts: [
		{ t: 8, name: 'Táxi', note: 'O carro freia antes da esquina, faz a curva redonda com as rodas viradas e acelera na saída.' },
		{ t: 14.5, name: 'Curva fechada', note: 'Curva para o outro lado, mais fechada: mais devagar. A carroceria inclina um pouco e os freios acendem antes.' },
		{ t: 20, name: 'Sinal', note: 'No sinal vermelho param em fila; no verde aceleram aos poucos.' }] },
};
const DOING = {
	walk: 'andando', text: 'andando com o celular', hurry: 'com pressa', run: 'fugindo', limp: 'mancando', crawl: 'se arrastando', sneak: 'mudando de lado, agachada',
	hit: 'atingida', lie: 'desmaiada', writhe: 'com dor', rise: 'tentando levantar', sit: 'sentada, esperando ajuda', look: 'olhando em volta', startle: 'levando um susto',
	hide: 'escondida', peek: 'espiando', cower: 'encolhida de medo', film: 'filmando', help: 'socorrendo', call: 'chamando ajuda', stand: 'parada', phone: 'no celular',
	talk: 'conversando', window: 'olhando a vitrine', down: 'morta', gone: '',
};
const BONES = [[1, 'braço esquerdo'], [2, 'braço direito'], [4, 'perna esquerda'], [8, 'perna direita'], [16, 'costela'], [32, 'cabeça']];

const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
renderer.setPixelRatio(Math.min(devicePixelRatio, FEW ? 1.6 : 2));
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
$('stage').append(renderer.domElement);
const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(38, 1, .5, 700);
scene.background = new THREE.Color(0xb4bcbd);
scene.fog = new THREE.Fog(0xb4bcbd, 120, 330);
scene.add(new THREE.HemisphereLight(0xeef3f5, 0x9a9384, 2.3));
const sun = new THREE.DirectionalLight(0xffedd2, 3.4);
sun.castShadow = true;
sun.shadow.mapSize.set(FEW ? 1536 : 3072, FEW ? 1536 : 3072);
sun.shadow.bias = -.0004;
sun.shadow.normalBias = .06;
Object.assign(sun.shadow.camera, { left: -46, right: 46, top: 46, bottom: -46, near: 10, far: 420 });
scene.add(sun, sun.target);

// Blocks: [x y z, quaternion, size, colour, kind, material] as one mesh for each kind of block.
const cube = new THREE.BoxGeometry(1, 1, 1), round = new THREE.CylinderGeometry(.5, .5, 1, 14).rotateZ(Math.PI / 2);
const wedge = (() => {
	const g = new THREE.BufferGeometry(), v = [[-.5, -.5, -.5], [.5, -.5, -.5], [.5, -.5, .5], [-.5, -.5, .5], [-.5, .5, .5], [.5, .5, .5]];
	const f = [0, 1, 2, 0, 2, 3, 3, 2, 5, 3, 5, 4, 0, 4, 5, 0, 5, 1, 0, 3, 4, 1, 5, 2];
	g.setAttribute('position', new THREE.Float32BufferAttribute(f.flatMap(i => v[i]), 3));
	g.computeVertexNormals();
	return g;
})();
const SHAPES = { 0: cube, 2: round, 3: wedge };
const matte = new THREE.MeshStandardMaterial({ roughness: .86 }), glossy = new THREE.MeshStandardMaterial({ roughness: .42, metalness: .08 });
const M = new THREE.Matrix4(), P = new THREE.Vector3(), Q = new THREE.Quaternion(), Z = new THREE.Vector3(), K = new THREE.Color();
function blocks(rows, material = matte, paint = 0xffffff, shadow = true) {
	const group = new THREE.Group();
	for (const kind of [0, 2, 3]) {
		const list = rows.filter(r => (SHAPES[r[11]] ? r[11] : 0) === kind);
		if (!list.length) continue;
		const mesh = new THREE.InstancedMesh(SHAPES[kind], material, list.length);
		list.forEach((r, i) => {
			mesh.setMatrixAt(i, M.compose(P.set(r[0], r[1], r[2]), Q.set(r[3], r[4], r[5], r[6]).normalize(), Z.set(r[7], r[8], r[9])));
			mesh.setColorAt(i, r[10] < 0 ? K.set(paint).multiplyScalar(-r[10]) : K.set(r[10]));
		});
		mesh.castShadow = shadow;
		mesh.receiveShadow = true;
		mesh.frustumCulled = false;
		group.add(mesh);
	}
	return group;
}

const load = async (file, kind) => (await fetch(file).then(r => { if (!r.ok) throw Error(file); return r; }))[kind]();
let models, lots = [], cars = new Map(), rec = null, name = '', variant = null;

function vehicle(kind, paint) {
	const m = models[kind === 'taxi' ? 'car' : kind], root = new THREE.Group(), color = kind === 'taxi' ? TAXI : kind === 'bus' ? BUS : PAINT[(paint - 1) % PAINT.length];
	const low = LOW[kind] ?? 0, lean = new THREE.Group(), wheels = [];
	lean.position.y = low;
	lean.add(blocks(m.body, glossy, color));
	root.add(lean);
	for (const [x, y, z, front, rows] of m.wheels) {
		const w = new THREE.Group(), spin = new THREE.Group();
		w.position.set(x, y + low, z);
		spin.add(blocks(rows, matte));
		w.add(spin);
		root.add(w);
		wheels.push({ w, spin, front, radius: Math.max(...rows.map(r => r[8])) / 2 });
	}
	scene.add(root);
	return { root, lean, wheels, roll: 0, steer: 0, tilt: 0, last: null };
}

// People -----------------------------------------------------------------------------------------------------
const MOST = 3400, shapes = { mesh: null };
const LIMB = Array.from({ length: 6 }, () => new THREE.Matrix4()), LOCAL = new Map();
function people() {
	const mesh = (shapes.mesh = new THREE.InstancedMesh(cube, matte, MOST));
	mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
	mesh.setColorAt(0, K.set(0xffffff));
	mesh.castShadow = mesh.receiveShadow = true;
	mesh.frustumCulled = false;
	scene.add(mesh);
}
const pa = new THREE.Vector3(), pb = new THREE.Vector3(), qa = new THREE.Quaternion(), qb = new THREE.Quaternion(), ONE = new THREE.Vector3(1, 1, 1);
function limbs(a, b, k, out) { // six blocks between two frames of the recording
	const d = rec.data;
	for (let i = 0; i < 6; i++) {
		const x = a + i * 7, y = b < 0 ? x : b + i * 7;
		pa.set(d[x] / 200, d[x + 1] / 200, d[x + 2] / 200).lerp(pb.set(d[y] / 200, d[y + 1] / 200, d[y + 2] / 200), k);
		qa.set(d[x + 3], d[x + 4], d[x + 5], d[x + 6]).normalize().slerp(qb.set(d[y + 3], d[y + 4], d[y + 5], d[y + 6]).normalize(), k);
		out[i].compose(pa, qa, ONE);
	}
}
function figure(key) {
	let f = LOCAL.get(key);
	if (!f) {
		f = rec.figs[key].map(r => ({ limb: r[0], m: new THREE.Matrix4().compose(new THREE.Vector3(r[1], r[2], r[3]), new THREE.Quaternion(r[4], r[5], r[6], r[7]), new THREE.Vector3(r[8], r[9], r[10])), c: new THREE.Color(r[11]), phone: r[12] }));
		LOCAL.set(key, f);
	}
	return f;
}

async function open(which) {
	name = which;
	mark('[data-scene]', e => e.dataset.scene === which);
	$('load').hidden = false;
	$('load').textContent = 'Carregando a cena';
	const cached = open[which] ??= Promise.all([load(which + '.json', 'json'), load(which + '.bin', 'arrayBuffer')]).then(([j, b]) => ({ ...j, data: new Int16Array(b) }));
	const got = await cached;
	if (name !== which) return;
	rec = got;
	LOCAL.clear();
	for (const c of cars.values()) scene.remove(c.root);
	cars.clear();
	rec.parked.forEach((p, i) => {
		const c = vehicle('car', p[0]);
		c.root.position.set(p[1], 0, p[2]);
		c.root.rotation.y = p[3];
		cars.set('p' + i, c);
	});
	$('load').hidden = true;
	st.t = SCENES[which].parts[0].t;
	st.who = null;
	st.free = st.moved = false;
	st.part = -1;
	const [yaw, pitch, dist] = SCENES[which].cam;
	Object.assign(orb, { yaw, pitch, dist: dist * wide() });
	at.set(...SCENES[which].at);
	$('scrub').max = rec.idx.length - 1;
	$('parts').innerHTML = SCENES[which].parts.length > 1 ? SCENES[which].parts.map((p, i) => `<button data-part="${i}">${p.name}</button>`).join('') : '';
	$('parts').hidden = SCENES[which].parts.length < 2;
	play(!reduce);
}
const st = { t: 0, play: false, slow: false, who: null, free: false, part: -1 }, orb = { yaw: 0, pitch: .4, dist: 40 }, at = new THREE.Vector3();
const wide = () => clamp(1.35 / camera.aspect, 1, 1.7);
function mark(sel, on) {
	for (const e of document.querySelectorAll(sel)) {
		e.classList.toggle('on', on(e));
		e.setAttribute('aria-pressed', on(e));
	}
}
function play(on) {
	st.play = on;
	$('play').textContent = on ? 'Pausar' : 'Tocar';
}

const seen = new Map(), eye = new THREE.Vector3(), UP = new THREE.Vector3(0, 1, 0);
let variantPose = null;
function draw(dt) {
	const last = rec.idx.length - 1, f = clamp(st.t * rec.hz, 0, last), a = Math.floor(f), b = Math.min(a + 1, last), k = f - a;
	const next = new Map(), mesh = shapes.mesh;
	for (let i = 0, o = rec.idx[b][0]; i < rec.idx[b][1]; i++, o += 47) next.set(rec.data[o], o);
	let n = 0;
	seen.clear();
	for (let i = 0, o = rec.idx[a][0]; i < rec.idx[a][1]; i++, o += 47) {
		const d = rec.data, to = next.get(d[o]);
		limbs(o + 5, to === undefined ? -1 : to + 5, k, LIMB);
		seen.set(rec.ids[d[o]], { pos: new THREE.Vector3().setFromMatrixPosition(LIMB[0]), head: new THREE.Vector3().setFromMatrixPosition(LIMB[1]), mode: rec.modes[d[o + 3]], bones: d[o + 4] });
		for (const p of figure(rec.keys[d[o + 1]])) {
			if ((p.phone && !d[o + 2]) || n >= MOST) continue;
			mesh.setMatrixAt(n, M.multiplyMatrices(LIMB[p.limb], p.m));
			mesh.setColorAt(n++, p.c);
		}
	}
	mesh.count = n;
	mesh.instanceMatrix.needsUpdate = true;
	if (mesh.instanceColor) mesh.instanceColor.needsUpdate = true;
	// the variant
	variant.group.visible = rec.va[a] >= 0;
	if (rec.va[a] >= 0) {
		limbs(rec.va[a], rec.va[b], k, LIMB);
		['Torso', 'Head', 'LeftArm', 'RightArm', 'LeftLeg', 'RightLeg'].forEach((p, i) => variantPose[p].copy(LIMB[i]));
		variant.set(variantPose);
	}
	// cars
	const now = new Map(rec.cars[b].map(c => [c[0], c]));
	for (const [id, c] of cars) if (typeof id === 'number') c.root.visible = false;
	for (const c of rec.cars[a]) {
		const [kind, paint] = rec.kinds[c[0] - 1], to = now.get(c[0]) ?? c;
		let v = cars.get(c[0]);
		if (!v) cars.set(c[0], (v = vehicle(kind, paint)));
		v.root.visible = true;
		const turn = Math.atan2(Math.sin(to[3] - c[3]), Math.cos(to[3] - c[3])), x = c[1] + (to[1] - c[1]) * k, z = c[2] + (to[2] - c[2]) * k;
		v.root.position.set(x, 0, z);
		v.root.rotation.y = c[3] + turn * k;
		const moved = v.last ? Math.hypot(x - v.last[0], z - v.last[1]) : 0, step = Math.hypot(to[1] - c[1], to[2] - c[2]);
		v.last = [x, z];
		const base = kind === 'bus' ? 18 : kind === 'truck' ? 14.3 : 10.1, want = step > .05 ? clamp(Math.atan(turn / step * base), -.7, .7) : v.steer, soft = 1 - Math.exp(-dt * 8);
		v.steer += (want - v.steer) * soft;
		if (moved < 6) v.roll -= moved;
		v.tilt += (clamp(-turn * 1.1, -.045, .045) - v.tilt) * (1 - Math.exp(-dt * 5));
		v.lean.rotation.z = v.tilt;
		for (const w of v.wheels) {
			w.spin.rotation.x = v.roll / w.radius;
			w.w.rotation.y = w.front ? v.steer : 0;
		}
	}
	return a;
}

// The camera, the label of whoever it follows and what people say ----------------------------------------------------
const screen = new THREE.Vector3(), W = { x: 1, y: 1 };
function place(el, pos, up) {
	screen.copy(pos);
	screen.y += up;
	screen.project(camera);
	const on = screen.z < 1 && Math.abs(screen.x) < 1.1 && Math.abs(screen.y) < 1.1;
	el.style.visibility = on ? '' : 'hidden';
	if (on) {
		const w = el.offsetWidth / 2, y = (1 - screen.y) / 2 * W.y - el.offsetHeight, plate = $('top').getBoundingClientRect(), left = y < plate.bottom && plate.width < W.x * .6 ? plate.right + 8 : 6;
		el.style.transform = `translate(${clamp((screen.x + 1) / 2 * W.x - w, left, W.x - w * 2 - 6)}px,${y}px)`;
	}
}
let labels = [], tagText = '';
function words() {
	const who = seen.get(st.who), tag = $('tag');
	tag.hidden = !who;
	if (who) {
		const broken = BONES.filter(([b]) => who.bones & b).map(([, n]) => n), text = `${DOING[who.mode] ?? ''}|${broken.join(', ')}`;
		if (text !== tagText) {
			tagText = text;
			const line = document.createElement('b'), more = document.createElement('span');
			line.textContent = DOING[who.mode][0].toUpperCase() + DOING[who.mode].slice(1);
			more.textContent = broken.length ? (broken.length === 1 && broken[0] === 'cabeça' ? 'Bateu a cabeça' : `Quebrou: ${broken.join(', ')}`) : '';
			tag.replaceChildren(line, more);
		}
		place(tag, who.head, 1.6);
	}
	const talk = rec.says.filter(([t, id]) => st.t >= t && st.t < t + 2 && seen.has(id));
	while (labels.length < talk.length) {
		const e = document.createElement('div');
		e.className = 'say';
		$('says').append(e);
		labels.push(e);
	}
	labels.forEach((e, i) => {
		e.hidden = !talk[i];
		if (!talk[i]) return;
		if (e.textContent !== talk[i][2]) e.textContent = talk[i][2];
		place(e, seen.get(talk[i][1]).head, talk[i][1] === st.who ? 4.2 : 1.8);
	});
}
const target = new THREE.Vector3();
function look(dt) {
	if (st.goal) for (const n of ['yaw', 'pitch', 'dist']) orb[n] += (st.goal[n] - orb[n]) * (1 - Math.exp(-dt * 1.8));
	const who = !st.free && seen.get(st.who);
	if (who) target.copy(who.pos).setY(Math.max(who.pos.y, 2.4)); else target.set(...SCENES[name].at);
	at.lerp(target, 1 - Math.exp(-dt * 3.2));
	eye.set(Math.sin(orb.yaw) * Math.cos(orb.pitch), Math.sin(orb.pitch), Math.cos(orb.yaw) * Math.cos(orb.pitch)).multiplyScalar(orb.dist).add(at);
	eye.y = Math.max(eye.y, 1.6);
	camera.position.copy(eye);
	camera.lookAt(at);
	// a building the camera is in, or behind, is not drawn
	for (const l of lots) {
		let hide = false;
		for (let i = 0; i <= 12 && !hide; i++) {
			const x = at.x + (eye.x - at.x) * i / 12, z = at.z + (eye.z - at.z) * i / 12, y = at.y + (eye.y - at.y) * i / 12;
			hide = Math.abs(x - l.x) < 103 && Math.abs(z - l.z) < 103 && y < 90;
		}
		l.group.visible = !hide;
	}
	sun.target.position.copy(at);
	sun.position.copy(at).add(P.set(95, 190, 110));
}
function part() {
	const list = SCENES[name].parts;
	let i = list.length - 1;
	while (i > 0 && list[i].t > st.t + .01) i--;
	if (i === st.part) return;
	st.part = i;
	$('now').textContent = list[i].name;
	$('note').textContent = list[i].note;
	if (!st.chosen) st.who = list[i].who ?? null;
	const cam = list[i].cam ?? SCENES[name].cam;
	st.goal = st.moved || st.free || st.chosen ? null : { yaw: cam[0], pitch: cam[1], dist: cam[2] * wide() };
	mark('[data-part]', e => +e.dataset.part === i);
	const row = $('parts'), b = row.children[i];
	if (b) row.scrollTo({ left: b.offsetLeft - row.offsetLeft - row.clientWidth / 2 + b.offsetWidth / 2, behavior: reduce ? 'auto' : 'smooth' });
}

$('moves').onclick = e => { const b = e.target.closest('button'); if (b) { st.chosen = false; start(b.dataset.scene); } };
$('parts').onclick = e => { const b = e.target.closest('button'); if (b) { st.chosen = st.free = st.moved = false; st.part = -1; st.t = SCENES[name].parts[b.dataset.part].t; mark('#free', () => false); } };
$('play').onclick = () => play(!st.play);
$('slow').onclick = () => { st.slow = !st.slow; mark('#slow', () => st.slow); };
$('free').onclick = () => { st.free = !st.free; st.goal = null; st.moved = false; st.chosen = true; if (st.free) { st.who = null; orb.dist = SCENES[name].cam[2] * 1.7 * wide(); orb.pitch = .7; } else { st.chosen = false; st.part = -1; [orb.yaw, orb.pitch, orb.dist] = SCENES[name].cam; } mark('#free', () => st.free); };
$('follow').onclick = () => {
	const ids = [...seen].filter(([, w]) => Math.hypot(w.pos.x, w.pos.z) < 75).map(([id]) => id), i = ids.indexOf(st.who);
	if (!ids.length) return;
	Object.assign(st, { who: ids[(i + 1) % ids.length], chosen: true, free: false, goal: null });
	orb.dist = Math.min(orb.dist, 26 * wide());
	mark('#free', () => false);
};
$('scrub').oninput = () => { st.t = $('scrub').value / rec.hz; play(false); };
addEventListener('keydown', e => {
	if (e.target !== document.body) return;
	if (e.code === 'Space') e.preventDefault(), play(!st.play);
	if (e.code === 'ArrowRight' || e.code === 'ArrowLeft') play(false), (st.t = clamp(st.t + (e.code === 'ArrowRight' ? .1 : -.1), 0, SCENES[name].seconds));
});
const pts = new Map(), cv = renderer.domElement, gap = () => { const [a, z] = [...pts.values()]; return Math.hypot(a[0] - z[0], a[1] - z[1]); };
cv.addEventListener('pointerdown', e => { pts.set(e.pointerId, [e.clientX, e.clientY]); cv.setPointerCapture(e.pointerId); });
cv.addEventListener('pointermove', e => {
	const p = pts.get(e.pointerId);
	if (!p) return;
	st.moved = true;
	st.goal = null;
	const before = pts.size === 2 ? gap() : 0;
	pts.set(e.pointerId, [e.clientX, e.clientY]);
	if (pts.size === 2) return void (orb.dist = clamp(orb.dist * before / Math.max(gap(), 1), 8, 150));
	orb.yaw -= (e.clientX - p[0]) * .006;
	orb.pitch = clamp(orb.pitch + (e.clientY - p[1]) * .005, .02, 1.5);
});
for (const n of ['pointerup', 'pointercancel']) cv.addEventListener(n, e => pts.delete(e.pointerId));
cv.addEventListener('wheel', e => { e.preventDefault(); st.moved = true; st.goal = null; orb.dist = clamp(orb.dist * (1 + Math.sign(e.deltaY) * .09), 8, 150); }, { passive: false });
function size() {
	W.x = innerWidth;
	W.y = innerHeight;
	renderer.setSize(W.x, W.y);
	camera.aspect = W.x / W.y;
	// the picture sits above the bar
	const bar = $('bar').getBoundingClientRect().height, off = W.x > W.y * 1.6 ? bar * .3 : bar * .35;
	camera.setViewOffset(W.x, W.y, 0, off, W.x, W.y);
	camera.updateProjectionMatrix();
}
addEventListener('resize', size);

const time = s => s.toFixed(1).replace('.', ',');
let before = performance.now();
function step(dt) {
	if (st.play) {
		st.t += dt * (st.slow ? .3 : 1);
		if (st.t >= (rec.idx.length - 1) / rec.hz) st.t = SCENES[name].parts[0].t;
	}
	part();
	draw(dt);
	look(dt);
	words();
	$('scrub').value = st.t * rec.hz;
	$('clock').textContent = `${time(st.t)} / ${time((rec.idx.length - 1) / rec.hz)} s`;
	renderer.render(scene, camera);
}
function loop(now) {
	const dt = Math.min((now - before) / 1000, .1);
	before = now;
	if (rec && !window.hold) step(dt);
	requestAnimationFrame(loop);
}
const fail = () => { $('load').hidden = false; $('load').textContent = 'A cena não carregou. Feche e abra a página de novo.'; };
const start = which => open(which).then(size).catch(e => { console.error(e); fail(); });
window.page = { st, orb, start, step, at, get rec() { return rec; } };

(async () => {
	size();
	const [set, rig] = await Promise.all([load('cena.json', 'json'), loadRig('elenco/Calvo.glb')]);
	models = set.cars;
	// ground and street furniture stay; each block's buildings can step aside for the camera
	const tall = [], rest = [];
	for (const r of set.rows) (r[1] + r[8] / 2 > 4 && Math.abs(((r[0] - 118 + 125) % 250 + 250) % 250 - 125) < 104 && Math.abs(((r[2] + 150 + 125) % 250 + 250) % 250 - 125) < 104 ? tall : rest).push(r);
	scene.add(blocks(rest));
	// tall buildings throw no shadow: the street stays readable from every side
	for (const i of [-1, 0]) for (const j of [0, 1]) {
		const x = i * 250 + 118, z = j * 250 - 150, group = blocks(tall.filter(r => Math.abs(r[0] - x) < 125 && Math.abs(r[2] - z) < 125), matte, 0xffffff, false);
		scene.add(group);
		lots.push({ x, z, group });
	}
	people();
	variant = body(rig);
	variantPose = Object.fromEntries(Object.keys(variant.parts).map(p => [p, new THREE.Matrix4()]));
	scene.add(variant.group);
	const asked = location.hash.slice(1);
	await start(SCENES[asked] ? asked : 'medo');
	requestAnimationFrame(loop);
})().catch(e => { console.error(e); fail(); });
