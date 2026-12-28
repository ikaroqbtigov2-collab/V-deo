// The advanced graphics menu: the Ajustes window, the dark, the lift that brings the dummy, and what each sign makes him
// do. The numbers are the game's own (capes, detail distance, how far the city is drawn, shadows, particles).
import * as THREE from './three.module.min.js';
import { avenue } from './graficos_rua.js';
import { MOVES, makeBody, player } from './graficos_boneco.js';
import { mantle } from './manto.js';

const $ = id => document.getElementById(id), clamp = (x, a, b) => Math.min(b, Math.max(a, x)), D = Math.PI / 180, calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
const ease = k => { const s = clamp(k, 0, 1); return s * s * (3 - 2 * s); }, near = a => ((a + 180) % 360 + 360) % 360 - 180;

// Signs ----------------------------------------------------------------------------------------------------------------
const SIGNS = [
	{ key: 'cape', name: 'Capas', options: [['simples', 'Simples'], ['normal', 'Normal'], ['detalhada', 'Detalhada']], notes: { simples: 'A capa fica dura, como era antes. É a mais leve.', normal: 'A capa balança com o vento e com o corpo.', detalhada: 'O pano ganha dobras pequenas e mais capas mexem ao mesmo tempo. Pesa mais.' } },
	{ key: 'detail', name: 'Distância do detalhe', min: 20, max: 160, step: 10, note: 'Até onde a rua usa o modelo completo. Aqui, o que está cinza é o modelo leve.' },
	{ key: 'draw', name: 'Distância de desenho', min: 300, max: 1500, step: 100, note: 'Até onde a cidade aparece. É o que mais pesa no celular.' },
	{ key: 'shadow', name: 'Sombras', options: [[false, 'Desligadas'], [true, 'Ligadas']], notes: { false: 'Ninguém faz sombra no chão. Ajuda bastante um celular fraco.', true: 'Sol e postes fazem sombra.' } },
	{ key: 'dust', name: 'Partículas', options: [[0, 'Poucas'], [1, 'Médias'], [2, 'Todas']], notes: { 0: 'Pouca poeira e poucos cacos em cada golpe.', 1: 'Metade da poeira e dos cacos.', 2: 'Poeira, cacos, vidro e fogo por inteiro.' } },
];
const DEFAULT = { cape: 'normal', detail: 60, draw: 900, shadow: true, dust: 2 }, set = { ...DEFAULT };
$('lista').innerHTML = SIGNS.map((s, i) => `<div class="placa" data-key="${s.key}" style="--i:${i + 1}"><div class="topo"><h2 id="n-${s.key}">${s.name}</h2>${s.options ? '' : '<output></output>'}</div>${s.options
	? `<div class="opcoes" role="radiogroup" aria-labelledby="n-${s.key}">${s.options.map(([, name], k) => `<button role="radio" data-n="${k}">${name}</button>`).join('')}</div>`
	: `<div class="regua" style="--n:${(s.max - s.min) / s.step}"><i></i><input id="${s.key}" type="range" min="${s.min}" max="${s.max}" step="${s.step}" aria-labelledby="n-${s.key}"></div>`}</div>`).join('');
function render(now) {
	if (now === null) $('nota').textContent = 'Mude um ajuste e ele mostra a diferença.';
	for (const s of SIGNS) {
		const e = document.querySelector(`[data-key=${s.key}]`), v = set[s.key];
		if (now !== undefined) e.classList.toggle('agora', s.key === now);
		if (s.key === now) $('nota').textContent = s.note ?? s.notes[v];
		if (s.options) e.querySelectorAll('button').forEach((b, k) => b.setAttribute('aria-checked', s.options[k][0] === v));
		else {
			e.querySelector('output').innerHTML = `${v} <small>studs</small>`;
			const r = e.querySelector('input');
			r.value = v; r.style.setProperty('--v', `${(v - s.min) / (s.max - s.min) * 100}%`);
		}
	}
}

// The window of today ----------------------------------------------------------------------------------------------------
const pct = v => `${Math.round(v * 100)}%`, ROWS = [
	['Música', .6, 0, 1, .1, pct], ['Gráficos', ['Automático', 'Leve', 'Bonito']], ['Efeitos sonoros', .8, 0, 1, .1, pct], ['Detalhe dos carros', ['Automático', 'Leve', 'Médio', 'Máximo']], ['Tremor da câmera', 1, 0, 1, .25, pct], ['Menos clarões na tela', ['Desligado', 'Ligado']],
	['Sensibilidade do mouse', 1, .2, 3, .1, v => `${v.toFixed(1).replace('.', ',')}x`], ['Dicas do começo', ['Rever', 'Prontas']],
];
$('linhas').innerHTML = ROWS.map((r, i) => `<div class="linha">${r[0]}<div>${Array.isArray(r[1]) ? `<button class="giro" data-row="${i}">${r[1][0]}</button>` : `<button data-row="${i}" data-by="-1" aria-label="Menos">-</button><output>${r[5](r[1])}</output><button data-row="${i}" data-by="1" aria-label="Mais">+</button>`}</div></div>`).join('');
$('linhas').addEventListener('click', e => {
	const b = e.target.closest('[data-row]'), r = b && ROWS[b.dataset.row];
	if (!r) return;
	if (Array.isArray(r[1])) { r[1].push(r[1].shift()); b.textContent = r[1][0]; }
	else { r[1] = clamp(r[1] + b.dataset.by * r[4], r[2], r[3]); b.parentNode.querySelector('output').textContent = r[5](r[1]); }
});

// Stage ----------------------------------------------------------------------------------------------------------------
const renderer = new THREE.WebGLRenderer({ antialias: true }), NIGHT = 0x050606;
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
$('cena').append(renderer.domElement);
const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(34, 1, .3, 2600);
scene.background = new THREE.Color(NIGHT);
scene.fog = new THREE.Fog(NIGHT, 22, 40);
const spot = (color, power, angle, from, to = [0, 2, 0]) => { const l = new THREE.SpotLight(color, power, 0, angle, .9, 0); l.position.set(...from); l.target.position.set(...to); l.userData.power = power; scene.add(l, l.target); return l; };
const key = spot(0xffeed6, 3.5, .34, [9, 20, -15], [0, 1.6, 0]), rim = spot(0xa9c6e0, 3.1, .5, [-10, 12, 14]), side = spot(0xffd2a6, 1.3, .5, [14, 5, 7]), fill = spot(0xcfdbe4, .85, .5, [-7, 6, -18]);
key.castShadow = true;
key.shadow.mapSize.set(2048, 2048); key.shadow.radius = 5; key.shadow.bias = -.0004; key.shadow.normalBias = .03;
Object.assign(key.shadow.camera, { near: 6, far: 44 });

const steel = (c, r = .6) => new THREE.MeshStandardMaterial({ color: c, roughness: r, metalness: .15 }), brick = (w, h, d, x, y, z, m, into = scene) => { const o = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), m); o.position.set(x, y, z); o.receiveShadow = true; into.add(o); return o; };
const HOLE = 3.15, floor = steel(0x33383a, .9), kerb = steel(0x5d6462);
for (let x = -4; x < 4; x++) for (let z = -4; z < 4; z++) { // slabs, and a square hole for the lift
	const a = x * HOLE, b = z * HOLE;
	if (x >= -1 && x < 1 && z >= -1 && z < 1) continue;
	brick(HOLE - .05, .4, HOLE - .05, a + HOLE / 2, -.2, b + HOLE / 2, floor);
}
for (const s of [-1, 1]) { brick(HOLE * 2 + .5, .1, .25, 0, .03, s * (HOLE + .08), kerb); brick(.25, .1, HOLE * 2 + .5, s * (HOLE + .08), .03, 0, kerb); brick(HOLE * 2, 12, .2, 0, -6.2, s * HOLE, steel(0x1b1f1f)); brick(.2, 12, HOLE * 2, s * HOLE, -6.2, 0, steel(0x1b1f1f)); }
const lift = new THREE.Group(), plate = steel(0x4c5452, .5), tread = steel(0x656e6b, .45), BIG = HOLE - .12;
scene.add(lift);
brick(BIG * 2, .5, BIG * 2, 0, -.27, 0, plate, lift);
for (let i = 0; i < 9; i++) for (let j = 0; j < 9; j++) { const o = brick(.42, .05, .1, (i - 4) * .58, 0, (j - 4) * .58, tread, lift); o.rotation.y = (i + j) % 2 ? Math.PI / 4 : -Math.PI / 4; }
for (let i = 0; i < 14; i++) for (const s of [-1, 1]) for (const turn of [0, 1]) { const o = brick(BIG / 7 - .01, .06, .3, 0, 0, 0, steel(i % 2 ? 0xcfc7b3 : 0x7c332a), lift), a = (i - 6.5) * BIG / 7, b = s * (BIG - .16); o.position.set(turn ? b : a, 0, turn ? a : b); if (turn) o.rotation.y = Math.PI / 2; }
for (const x of [-1, 1]) for (const z of [-1, 1]) brick(.5, 9, .5, x * (BIG - .5), -5, z * (BIG - .5), plate, lift);

// Dust: the game's own drawings of smoke, and small chips -------------------------------------------------------------------
const smoke = await new THREE.TextureLoader().loadAsync('fumaca.png');
smoke.colorSpace = THREE.SRGBColorSpace;
const PUFFS = [3, 8, 18], CHIPS = [6, 18, 46], puffs = Array.from({ length: PUFFS[2] }, () => {
	const map = smoke.clone(); map.repeat.set(.25, .25); map.needsUpdate = true;
	const s = new THREE.Sprite(new THREE.SpriteMaterial({ map, color: 0x9a948a, transparent: true, depthWrite: false, fog: false }));
	s.visible = false; scene.add(s);
	return { s, t: 9 };
}), chips = new THREE.InstancedMesh(new THREE.BoxGeometry(1, 1, 1), steel(0x7b7a74, .95), CHIPS[2]), bits = Array.from({ length: CHIPS[2] }, () => ({ t: 9 }));
chips.castShadow = true; chips.frustumCulled = false; scene.add(chips);
let shake = 0;
function burst() {
	const at = new THREE.Vector3(-.5, .1, -2.3).applyAxisAngle(new THREE.Vector3(0, 1, 0), root.rotation.y);
	puffs.forEach((p, i) => {
		p.on = i < PUFFS[set.dust]; if (!p.on) return;
		const a = i * 2.4 + Math.random() * .6, v = 3 + Math.random() * 4.5;
		Object.assign(p, { t: -i * .008, life: 1 + Math.random() * .7, x: at.x, y: .35, z: at.z, vx: Math.cos(a) * v, vz: Math.sin(a) * v, vy: .8 + Math.random() * 1.6, size: 1.7 + Math.random() * 1.6, turn: Math.random() * 6 });
	});
	bits.forEach((b, i) => {
		if (i >= CHIPS[set.dust]) return void (b.t = 9);
		const a = Math.random() * 6.28, v = 2 + Math.random() * 7;
		Object.assign(b, { t: 0, life: 1.3 + Math.random() * .8, x: at.x, y: .1, z: at.z, vx: Math.cos(a) * v, vz: Math.sin(a) * v, vy: 5 + Math.random() * 8, s: .07 + Math.random() * .17, r: Math.random() * 6, w: (Math.random() - .5) * 18 });
	});
	shake = 1;
}
const mat = new THREE.Matrix4(), qt = new THREE.Quaternion(), eu = new THREE.Euler(), v1 = new THREE.Vector3(), v2 = new THREE.Vector3();
function dust(dt) {
	for (const p of puffs) {
		p.t += dt;
		const k = p.on ? p.t / p.life : 1;
		p.s.visible = k > 0 && k < 1;
		if (!p.s.visible) continue;
		const slow = Math.exp(-p.t * 2.6);
		p.x += p.vx * slow * dt; p.z += p.vz * slow * dt; p.y += p.vy * slow * dt;
		p.s.position.set(p.x, p.y, p.z); p.s.scale.setScalar(p.size * (.6 + 1.2 * Math.sqrt(k)));
		const f = Math.min(15, Math.floor(k * 16)); p.s.material.map.offset.set((f % 4) / 4, .75 - Math.floor(f / 4) / 4);
		p.s.material.opacity = .62 * Math.min(1, k * 14) * (1 - k) ** .8; p.s.material.rotation = p.turn;
	}
	bits.forEach((b, i) => {
		b.t += dt;
		const left = b.t < b.life ? clamp((b.life - b.t) * 4, 0, 1) : 0;
		if (left) { b.vy -= 32 * dt; b.x += b.vx * dt; b.y += b.vy * dt; b.z += b.vz * dt; b.r += b.w * dt; if (b.y < b.s / 2) { b.y = b.s / 2; b.vy *= -.25; b.vx *= .5; b.vz *= .5; b.w *= .4; } }
		chips.setMatrixAt(i, mat.compose(v1.set(b.x || 0, b.y || -5, b.z || 0), qt.setFromEuler(eu.set(b.r || 0, b.r || 0, 0)), v2.setScalar(left * (b.s || .1) + 1e-5)));
	});
	chips.instanceMatrix.needsUpdate = true;
}

// Him ------------------------------------------------------------------------------------------------------------------
const body = makeBody(), root = new THREE.Object3D(), cape = await mantle('manto.bin', 0xa03c30), road = await avenue();
scene.add(body.group, cape.mesh, road.group);
const act = player((cue, id) => { if (cue === 'dust') burst(); });
let mode = 'fora', clock = 0, high = -8.8, spin = 0, spun = 0, show = null, showUntil = 0, seen = 20, dim = 0, fidget = 8, before = 'normal';
const MOVE = { cape: () => `capa_${set.cape}`, detail: () => 'longe', draw: () => 'binoculo', shadow: () => `sombra_${set.shadow ? 'on' : 'off'}`, dust: () => 'poeira' };
function change(k, value) {
	const same = set[k] === value;
	set[k] = value;
	render(k);
	if (mode !== 'menu') return;
	if (k === 'detail' || k === 'draw') {
		show = k; showUntil = clock + 2.6;
		if (act.id !== MOVE[k]() || !act.held) act.play(MOVE[k](), { hold: true });
	} else {
		show = null; act.hold(false);
		if (k === 'dust' && act.id === 'poeira' && act.frame < 50 && !same) return; // he is already on his way down
		act.play(MOVE[k](), { blendIn: k === 'cape' ? 16 : 12 });
	}
	spun = 0;
}
$('lista').addEventListener('click', e => { const b = e.target.closest('.opcoes button'); if (b) { const s = SIGNS.find(s => s.key === b.closest('.placa').dataset.key); change(s.key, s.options[b.dataset.n][0]); } });
$('lista').addEventListener('input', e => change(e.target.id, +e.target.value));
$('lista').addEventListener('keydown', e => { // arrows go through the options
	const b = e.target.closest('.opcoes button'), by = { ArrowRight: 1, ArrowLeft: -1 }[e.key];
	if (!b || !by) return;
	const all = [...b.parentNode.children], to = all[(all.indexOf(b) + by + all.length) % all.length];
	to.focus(); to.click();
});
$('padrao').onclick = () => { Object.assign(set, DEFAULT); render(null); show = null; act.hold(false); act.play('padrao'); };

// Touching him: each part has its own answer, and he only takes so much of it
let taps = [], first = true;
function poke(part) {
	if (mode !== 'menu') return;
	first = false;
	if (act.id === 'bravo' && act.held) { showUntil = clock + 1.6; return; }
	if (act.id !== 'parado' && act.frame < 12) return;
	taps = taps.filter(t => clock - t < 6).concat(clock);
	show = null;
	const back = Math.abs(near(act.state.yaw + spin)) > 105;
	spun = 0;
	if (taps.length > 6) { taps = []; act.play('bravo', { hold: true }); showUntil = clock + 2.8; return; }
	act.play(back ? 'susto' : { Head: 'cabeca', Torso: 'musculo', RightArm: 'acenar', LeftArm: 'acenar', RightLeg: 'pulinho', LeftLeg: 'pulinho' }[part], { blendIn: back ? 20 : part === 'Head' ? 5 : 12 });
}
const ray = new THREE.Raycaster(), hand = new THREE.Vector2(), eyeTo = { x: 0, y: 0 }, cena = $('cena');
let down = null, spinAt = 0;
cena.addEventListener('pointerdown', e => { cena.setPointerCapture(e.pointerId); down = { x: e.clientX, y: e.clientY, far: 0 }; });
cena.addEventListener('pointermove', e => {
	eyeTo.x = clamp((e.clientX - area.x) / 300, -1, 1); eyeTo.y = clamp((area.y - 60 - e.clientY) / 260, -1, 1); eyeAt = clock;
	if (!down) return;
	const by = e.clientX - down.x;
	down.far += Math.abs(by) + Math.abs(e.clientY - down.y); down.x = e.clientX; down.y = e.clientY;
	if (down.far > 9 && mode === 'menu') { spun += by * .6; spinAt = clock; }
});
let eyeAt = -9;
cena.addEventListener('pointerup', e => {
	if (down && down.far <= 9) {
		hand.set(e.clientX / innerWidth * 2 - 1, 1 - e.clientY / innerHeight * 2);
		ray.setFromCamera(hand, camera);
		const hit = ray.intersectObjects(body.meshes, true)[0];
		if (hit) poke(hit.object.name || (hit.object.parent.name || 'Head'));
	}
	down = null;
});
cena.addEventListener('pointercancel', () => (down = null));
cena.addEventListener('keydown', e => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); poke(['Head', 'Torso', 'RightArm', 'RightLeg'][Math.floor(Math.random() * 4)]); } });

// In and out -----------------------------------------------------------------------------------------------------------
const wait = s => new Promise(r => setTimeout(r, s * 1000)), RISE = 2.3;
let moved = 0;
async function enter() {
	$('preto').classList.add('on');
	await wait(calm ? .1 : .55);
	$('saguao').hidden = true; $('palco').hidden = false;
	size(); render(null);
	mode = 'sobe'; moved = 0; high = -8.8; dim = 0; show = null; seen = 20; spin = spun = 0; road.group.visible = false;
	act.play('subir', { blendIn: 1 });
	step(1 / 60); cape.reset(); step(1 / 60);
	$('preto').classList.remove('on');
	await wait(calm ? .1 : RISE + .75);
	$('poste').classList.remove('fora');
	await wait(calm ? 0 : .9);
	$('poste').classList.add('pronto');
	mode = 'menu'; fidget = clock + 8;
}
async function leave() {
	if (mode !== 'menu') return;
	mode = 'desce'; moved = 0; show = null; spun = 0;
	$('poste').classList.remove('pronto'); $('poste').classList.add('fora');
	act.play('descer');
	await wait(calm ? .2 : 2.3);
	$('preto').classList.add('on');
	await wait(.5);
	mode = 'fora';
	$('palco').hidden = true; $('saguao').hidden = false;
	$('preto').classList.remove('on');
	$('abrir').focus({ preventScroll: true });
}
$('abrir').onclick = () => mode === 'fora' && enter();
$('pronto').onclick = leave;
addEventListener('keydown', e => e.key === 'Escape' && leave());

// Camera ---------------------------------------------------------------------------------------------------------------
const area = { x: 0, y: 0, w: 1, h: 1 }, CAM = { base: [[-1.3, 4.3, -13], [0, 2.75, 0]], detail: [[-2.6, 11, -18], [-4.6, 2, 30]], draw: [[-2.6, 8.4, -19], [-6, 9.5, 90]] }, at = new THREE.Vector3(...CAM.base[0]), to = new THREE.Vector3(...CAM.base[1]);
let far = 1;
function size() {
	const w = innerWidth, h = innerHeight, tall = matchMedia('(max-width:760px) and (orientation:portrait)').matches, box = $('poste').getBoundingClientRect();
	Object.assign(area, tall ? { x: w / 2, y: (h - box.height) / 2, w, h: h - box.height } : { x: (w - box.width) / 2, y: h / 2, w: w - box.width, h });
	renderer.setSize(w, h);
	camera.aspect = w / h;
	const t = 2 * Math.tan(camera.fov * D / 2);
	far = Math.max(7.9 * h / (t * area.h), 6.4 * h / (t * area.w)) / 13;
	camera.setViewOffset(w, h, w / 2 - area.x, h / 2 - area.y, w, h);
	camera.updateProjectionMatrix();
	Object.assign($('dica').style, { left: `${area.x}px`, top: `${area.y - area.h * .46}px` });
}
addEventListener('resize', () => mode !== 'fora' && size());

const world = new THREE.Matrix4(), neck = new THREE.Vector3(), air = [0, 0, 0], gaze = { x: 0, y: 0 }, look = new THREE.Matrix4();
function step(dt) {
	clock += dt; moved += dt;
	if (mode === 'sobe') high = -8.8 * (1 - ease(moved / RISE));
	else if (mode === 'desce') high = -8.8 * ease((moved - .55) / 1.7);
	else high = 0;
	dim += ((mode === 'desce' ? ease(1 - (moved - 1.2) / .9) : ease(moved / 1.1 + (mode === 'menu' ? 1 : 0))) - dim) * (1 - Math.exp(-dt * 8));
	if (mode === 'menu') {
		if ((show || act.id === 'bravo') && clock > showUntil && !document.querySelector('input:active')) { show = null; act.hold(false); }
		if (act.id !== 'parado' || down) fidget = clock + 6 + Math.random() * 5;
		else if (clock > fidget && !calm) act.play(Math.random() < .5 ? 'gola' : 'espiar', { blendIn: 20 });
		if (spinAt && clock - spinAt > 3 && !down) { spun = 0; spinAt = 0; }
	}
	if (Math.abs(spun) > 360 && !down) { spin -= Math.trunc(spun / 360) * 360; spun %= 360; }
	spin += (spun - spin) * (1 - Math.exp(-dt * (down ? 18 : 5)));

	// body
	act.step(dt);
	lift.position.y = high;
	root.position.set(0, 3 + high + act.state.up, 0);
	root.rotation.y = (act.state.yaw + spin) * D;
	root.updateMatrix();
	for (const p in act.out) body.parts[p].multiplyMatrices(root.matrix, act.out[p]);
	const free = act.state.idle, facing = Math.abs(near(act.state.yaw + spin)) < 70, on = clock - eyeAt < 3 && facing ? free : 0;
	gaze.x += (eyeTo.x * on - gaze.x) * (1 - Math.exp(-dt * 5)); gaze.y += (eyeTo.y * on - gaze.y) * (1 - Math.exp(-dt * 5));
	if (Math.abs(gaze.x) + Math.abs(gaze.y) > .002) {
		neck.set(0, 1, 0).applyMatrix4(body.parts.Torso);
		look.makeTranslation(neck.x, neck.y, neck.z).multiply(world.makeRotationY(gaze.x * 32 * D)).multiply(world.makeRotationX(gaze.y * 16 * D)).multiply(world.makeTranslation(-neck.x, -neck.y, -neck.z));
		body.parts.Head.premultiply(look);
	}
	const e = act.state.eyes;
	body.face({ ...e, open: e.open * (e.open > .4 ? act.state.blink : 1), x: e.x + gaze.x * .9, y: e.y + gaze.y * .9 });
	body.update();

	// the air comes from his front and from one side, so the cape shows from wherever he is seen
	const gust = 9 + 4 * Math.sin(clock * 1.1) + 2 * Math.sin(clock * 2.7), a = root.rotation.y + .95 + .4 * Math.sin(clock * .5);
	air[0] = Math.sin(a) * gust; air[1] = 0; air[2] = Math.cos(a) * gust;
	cape.step(dt, body.parts, air, high + .05, set.cape);
	for (const m of body.meshes) m.castShadow = set.shadow;
	cape.mesh.castShadow = chips.castShadow = set.shadow;
	dust(dt);

	// the avenue lights up from here to the end, and goes dark again
	const goal = show ? set.draw + 30 : 20;
	seen += (goal - seen) * (1 - Math.exp(-dt * (show ? 3.4 : 5)));
	road.group.visible = seen > 34;
	if (road.group.visible) road.set(set.detail, seen);
	road.line.visible = show === 'detail';
	scene.fog.near = 20 + Math.max(0, seen - 40) * .3; scene.fog.far = 38 + Math.max(0, seen - 20);
	const down1 = show ? .55 : 1;
	for (const l of [key, rim, side, fill]) l.intensity += (l.userData.power * dim * (l === key ? down1 : 1) - l.intensity) * (1 - Math.exp(-dt * 9));

	$('dica').style.opacity = mode === 'menu' && first && !show && act.id === 'parado' ? 1 : 0;

	// camera
	const [p, q] = CAM[show ?? 'base'], k = 1 - Math.exp(-dt * 2.9), wide = show ? Math.min(1, area.w / 680) : 1, z = act.id.startsWith('capa') ? .93 : 1;
	at.lerp(v1.set(p[0] * far * z * wide, (p[1] - 2.75) * far * z + 2.75, p[2] * far * z), k); to.lerp(v2.set(q[0] * wide, q[1] + (show ? (wide - 1) * (show === 'draw' ? 24 : 13) : act.state.up * .45), q[2]), k);
	shake = Math.max(0, shake - dt * 3);
	camera.position.copy(at); camera.position.y += Math.sin(clock * 55) * .07 * shake * shake * (calm ? 0 : 1);
	camera.lookAt(to);
}
render(null);
let last = performance.now();
renderer.setAnimationLoop(now => {
	const dt = Math.min((now - last) / 1000, .05);
	last = now;
	if (mode === 'fora' || window.__hold) return;
	step(dt);
	renderer.render(scene, camera);
});
window.__g = { step, draw: () => renderer.render(scene, camera), act, set, change, poke, enter, leave, MOVES, renderer, at, to, CAM, go: m => (mode = m), get mode() { return mode; } };
