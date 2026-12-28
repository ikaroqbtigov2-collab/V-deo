// The test dummy in his hero clothes: the body in blocks (one Part each in the game, no picture to upload) and his moves,
// written like the other clips: named angles, short slides, 60 frames a second. The arm block is the FOREARM, so an arm
// is said by where the elbow and the hand are (torso space: x right, y up, front -z).
import * as THREE from './three.module.min.js';
import { FPS, PARTS, poseNew, prepare } from './engine.js';

const D = Math.PI / 180, V = (x, y, z) => new THREE.Vector3(x, y, z);
const SKIN = 0xc9b083, SEAM = 0x6f5f44, SUIT = 0x42596a, FOLD = 0x334856, RED = 0x96392e, DARK = 0x24282b, SOLE = 0x15181a, CREAM = 0xddd5c1, BRASS = 0xa98a4e, BLACK = 0x121416;

// Body -----------------------------------------------------------------------------------------------------------------
function block(w, h, d, x, y, z, color, { r = .035, turn = [0, 0, 0] } = {}) { // a box with its edges broken, so that they catch the light
	const g = new THREE.BoxGeometry(1, 1, 1, 3, 3, 3), p = g.attributes.position, n = g.attributes.normal, half = [w / 2, h / 2, d / 2], e = Math.min(r, ...half.map(v => v * .8)), a = [0, 0, 0];
	for (let i = 0; i < p.count; i++) {
		const q = [p.getX(i), p.getY(i), p.getZ(i)], was = [n.getX(i), n.getY(i), n.getZ(i)];
		let l = 0;
		for (let k = 0; k < 3; k++) { const s = Math.sign(q[k]), at = Math.abs(q[k]) > .4; a[k] = at ? s : 0; q[k] = s * (half[k] - e); l += a[k] ** 2; }
		l = Math.sqrt(l) || 1;
		p.setXYZ(i, ...q.map((v, k) => v + a[k] / l * e));
		n.setXYZ(i, ...(l > 1 ? a.map(v => v / l) : was));
	}
	g.applyMatrix4(new THREE.Matrix4().compose(V(x, y, z), new THREE.Quaternion().setFromEuler(new THREE.Euler(...turn.map(v => v * D))), V(1, 1, 1)));
	return dye(g, color);
}
function dye(g, color) {
	const c = new THREE.Color(color), n = g.attributes.position.count;
	g.setAttribute('color', new THREE.BufferAttribute(Float32Array.from({ length: n * 3 }, (_, k) => [c.r, c.g, c.b][k % 3]), 3));
	g.deleteAttribute('uv');
	return g;
}
const lathe = (pts, color, x = 0, y = 0, z = 0) => dye(new THREE.LatheGeometry(pts.map(q => new THREE.Vector2(...q)), 40), color).translate(x, y, z);
const pill = (r, h, bevel) => [[0, -h / 2], ...[0, 1, 2, 3, 4, 5].map(k => { const a = k / 5 * Math.PI / 2; return [r - bevel + Math.sin(a) * bevel, -h / 2 + bevel - Math.cos(a) * bevel]; }), ...[5, 4, 3, 2, 1, 0].map(k => { const a = k / 5 * Math.PI / 2; return [r - bevel + Math.sin(a) * bevel, h / 2 - bevel + Math.cos(a) * bevel]; }), [0, h / 2]];
function join(list) {
	let verts = 0, idx = 0;
	for (const g of list) verts += g.attributes.position.count, idx += g.index.count;
	const P = new Float32Array(verts * 3), N = new Float32Array(verts * 3), C = new Float32Array(verts * 3), I = new Uint32Array(idx);
	let v = 0, i = 0;
	for (const g of list) {
		P.set(g.attributes.position.array, v * 3); N.set(g.attributes.normal.array, v * 3); C.set(g.attributes.color.array, v * 3);
		for (let k = 0; k < g.index.count; k++) I[i++] = g.index.getX(k) + v;
		v += g.attributes.position.count;
	}
	const g = new THREE.BufferGeometry();
	g.setAttribute('position', new THREE.BufferAttribute(P, 3)); g.setAttribute('normal', new THREE.BufferAttribute(N, 3)); g.setAttribute('color', new THREE.BufferAttribute(C, 3)); g.setIndex(new THREE.BufferAttribute(I, 1));
	return g;
}
// The mark of the crash tests, two dark quarters and two light ones, on a face of a part (axis = the way it looks).
function mark(axis, s, size, x, y, z) {
	const out = [], h = size / 2;
	for (const a of [-1, 1]) for (const b of [-1, 1]) {
		const c = a * b > 0 ? BLACK : CREAM;
		out.push(axis === 'x' ? block(.05, h, h, x, y + a * h / 2, z + b * h / 2 * s, c, { r: .008 }) : block(h, h, .05, x + b * h / 2 * s, y + a * h / 2, z, c, { r: .008 }));
	}
	return out;
}
const limb = {
	arm: s => [
		block(1, .5, 1, 0, .75, 0, SUIT, { r: .06 }), block(1.02, .09, 1.02, 0, .47, 0, FOLD), block(1, .62, 1, 0, .13, 0, SUIT, { r: .05 }),
		...mark('x', s, .44, s * .5, .74, 0),
		block(1.12, .14, 1.12, 0, -.2, 0, CREAM), block(1.09, .16, 1.09, 0, -.33, 0, RED), // cuff
		block(1.04, .6, 1.04, 0, -.68, 0, DARK, { r: .07 }), block(.18, .34, .7, s * .5, -.62, 0, 0x33393d),
		...[-.33, -.11, .11, .33].map(z => block(.9, .12, .17, 0, -.97, z, 0x33393d)), // knuckles
		block(.14, .3, .36, -s * .53, -.72, -.22, 0x33393d),
	],
	leg: s => [
		block(1, .78, 1, 0, .6, 0, SUIT, { r: .05 }), block(1.02, .08, 1.02, 0, .2, 0, FOLD), block(1, .34, 1, 0, 0, 0, SUIT, { r: .05 }),
		block(.16, .74, .5, s * .47, .6, 0, FOLD), block(.7, .46, .14, 0, .04, -.5, CREAM, { r: .05 }), block(.5, .1, .16, 0, .04, -.53, 0xb9af98), // knee pad
		block(1.12, .13, 1.12, 0, -.26, 0, CREAM), block(1.09, .13, 1.09, 0, -.38, 0, RED),
		block(1.05, .46, 1.05, 0, -.64, 0, DARK, { r: .05 }), block(1.02, .22, .3, 0, -.78, -.55, 0x33393d, { r: .06 }), block(1.09, .13, 1.32, 0, -.935, -.1, SOLE),
		...[-.62, -.48].map(y => block(.5, .05, .06, 0, y, -.54, 0x4a5156)),
	],
};
const BODY = {
	Torso: () => [
		block(2, 1.1, 1, 0, .4, 0, SUIT), block(2, .56, 1, 0, -.42, 0, SUIT), block(2.02, .3, 1.02, 0, -.85, 0, RED), // trunks
		block(2.08, .2, 1.1, 0, -.66, 0, DARK), block(.52, .32, .1, 0, -.66, -.57, BRASS), ...mark('z', 1, .22, 0, -.66, -.62), ...[-.72, .72].map(x => block(.3, .26, .14, x, -.67, -.56, 0x33393d)),
		...mark('z', 1, .5, 0, -.16, -.66),
		lathe([[0, 0], [.34, 0], [.34, .16], [0, .16]], SEAM, 0, .98, 0), // neck
	],
	Head: () => [
		lathe(pill(.6, 1.2, .2), SKIN), lathe([[.603, -.015], [.603, .015]], SEAM, 0, -.47, 0), // the seam of the two halves
		lathe([[.6, -.2], [.635, -.18], [.635, .2], [.6, .22]], RED, 0, .13, 0), // mask
		block(.24, .22, .14, 0, .13, .65, RED, { r: .05 }), block(.16, .5, .07, -.16, -.12, .7, RED, { turn: [-14, 0, -18] }), block(.16, .42, .07, .15, -.09, .71, RED, { turn: [-20, 0, 22] }), // its knot
		...[-1, 1].flatMap(s => mark('x', s, .26, s * .59, -.12, .02)),
		block(.17, .06, .17, 0, .6, 0, SEAM), block(.11, .06, .11, 0, .65, 0, BRASS), // the ring they hang him by
	],
	RightArm: () => limb.arm(1), LeftArm: () => limb.arm(-1), RightLeg: () => limb.leg(1), LeftLeg: () => limb.leg(-1),
};
export function makeBody() {
	const group = new THREE.Group(), meshes = {}, stuff = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: .68 }), plain = c => new THREE.MeshStandardMaterial({ color: c, roughness: .45 });
	for (const p of PARTS) {
		const m = (meshes[p] = new THREE.Mesh(join(BODY[p]()), stuff));
		m.matrixAutoUpdate = false; m.castShadow = m.receiveShadow = true; m.frustumCulled = false; m.name = p;
		group.add(m);
	}
	const eyes = [-1, 1].map(s => {
		const eye = new THREE.Group(), lens = new THREE.Mesh(block(.27, .27, .05, 0, 0, 0, CREAM, { r: .05 }), plain(0xe9e2d0)), ball = new THREE.Mesh(block(.12, .16, .05, 0, 0, -.015, BLACK, { r: .03 }), plain(BLACK)), brow = new THREE.Mesh(block(.34, .075, .09, 0, 0, 0, DARK), plain(0x5c1f19));
		eye.position.set(s * .23, .14, -.592); eye.rotation.y = -s * 21 * D; brow.position.set(s * .235, .345, -.6); brow.rotation.y = -s * 21 * D;
		eye.add(lens, ball); meshes.Head.add(eye, brow);
		return { s, eye, ball, brow };
	});
	const lips = [-2, -1, 0, 1, 2].map(i => { // the mouth: five pieces along the curve of the face, each one a Part in the game
		const m = new THREE.Mesh(block(.096, 1, .04, 0, 0, 0, BLACK, { r: .012 }), new THREE.MeshStandardMaterial({ color: 0x260e0c, roughness: 1 })), a = i * 7.6 * D;
		m.position.set(Math.sin(a) * .597, -.27, -Math.cos(a) * .597); m.rotation.y = -a;
		meshes.Head.add(m);
		return { i, m };
	});
	const parts = Object.fromEntries(PARTS.map(p => [p, meshes[p].matrix]));
	return {
		group, meshes: Object.values(meshes), parts,
		face({ open = 1, brow = 0, lift = 0, x = 0, y = 0, smile = 0, say = 0 }) {
			for (const { i, m } of lips) { const wide = Math.max(0, say), bend = smile * (1 - .55 * wide), tall = .042 + wide * .17 * (1 - i * i * .15); m.scale.y = tall; m.position.y = -.27 + bend * (i * i - 1.6) * .017 + Math.max(0, smile) * wide * (.212 - tall) / 2; // laughing, the upper edge stays straight
				 m.rotation.z = Math.atan(bend * i * .43) * (1 - wide); }
			for (const e of eyes) {
				e.eye.scale.y = Math.max(.07, open);
				e.ball.position.set(x * .065, y * .05, 0);
				e.brow.rotation.z = -e.s * brow * D; e.brow.position.y = .345 + lift * .09;
			}
		},
		update() { for (const m of Object.values(meshes)) m.updateMatrixWorld(true); },
	};
}

// Moves ----------------------------------------------------------------------------------------------------------------
const T = new THREE.Matrix4(), TX = new THREE.Matrix4(), OFF = new THREE.Vector3();
function arm(s, elbow, hand, twist = 0) {
	const d = V(...hand).sub(V(...elbow)).normalize();
	let raise = Math.acos(Math.min(1, Math.max(-1, -d.y))), swing = Math.hypot(d.x, d.z) < .06 ? 0 : Math.atan2(-d.x * s, -d.z);
	if (d.z > .02 && d.y < .4) { raise = -raise; swing = Math.atan2(d.x * s, d.z); }
	T.makeRotationY(swing * s).multiply(TX.makeRotationX(raise)).multiply(TX.makeRotationY(twist * s * D));
	OFF.set(.5 * s, -.5, 0).applyMatrix4(T);
	const slide = V(...elbow).add(V(...hand)).multiplyScalar(.5).sub(V(s, .5, 0)).sub(OFF);
	return { raise: raise / D, swing: swing / D, twist, pos: { right: slide.x, up: slide.y, forward: -slide.z } };
}
const R = (e, h, t) => arm(1, e, h, t), L = (e, h, t) => arm(-1, [-e[0], e[1], e[2]], [-h[0], h[1], h[2]], t); // the left one is said as if it were the right one
const leg = (raise = 0, spread = 4, o = {}) => ({ raise, spread, space: 'root', ground: true, ...o });
const DOWN = [[1.56, .42, -.04], [1.66, -1.5, -.16]], HIPS = [[2.02, .02, .22], [1.12, -1.32, -.28]];
const CROSS = { RightArm: R([1.42, -.2, -.72], [-.42, .02, -1.12]), LeftArm: L([1.42, -.42, -.72], [-.36, -.34, -1.24]) };
const two = q => ({ RightArm: R(...q), LeftArm: L(...q) });
const S = { Torso: { pos: { up: -.02 } }, Head: {}, ...two(DOWN), RightLeg: leg(-4, 4), LeftLeg: leg(4, 4) }; // how he stands
const HERO = { ...S, Torso: { lean: -4 }, Head: { nod: -3 }, ...two(HIPS), RightLeg: leg(-3, 11), LeftLeg: leg(3, 11) };
const on = (base, o) => { const out = { ...base }; for (const k in o) out[k] = { ...base[k], ...o[k], pos: { ...base[k]?.pos, ...o[k].pos } }; return out; };
const swap = (base, o) => ({ ...base, ...o });

function track(list, loop) { // [frame, number]: at rest at each key, no overshoot
	return f => {
		if (!list) return 0;
		let i = 0;
		while (i < list.length - 1 && list[i + 1][0] <= f) i++;
		const [a, x] = list[i], [b, y] = list[i + 1] ?? list[i];
		if (f <= a || a === b) return x;
		const k = Math.min(1, (f - a) / (b - a));
		return x + (y - x) * k * k * (3 - 2 * k);
	};
}
// What the mouth does in each move: [frame, smile (-1 to 1), how open (0 to 1)]. He rests with half a smile.
const REST = .45, MOUTH = {
	subir: [[0, 0, 0], [176, 0, 0], [196, .9, 0], [280, .9, 0]], capa_normal: [[30, REST, 0], [54, 1, .35], [130, 1, .2], [170, REST, 0]], capa_detalhada: [[10, 0, 0], [40, 1, .7], [96, 1, .9], [200, 1, .9], [236, .9, 0], [300, .9, 0], [322, REST, 0]],
	capa_simples: [[36, REST, 0], [84, REST, 0], [104, -.6, 0], [170, -.6, 0], [208, -.8, 0], [256, -.8, 0], [280, REST, 0]], longe: [[30, 0, 0], [170, 0, 0], [200, REST, 0]], binoculo: [[30, REST, 0], [56, .4, .45], [190, .4, .45], [214, REST, 0]],
	sombra_on: [[14, 0, 0], [36, 1, .3], [84, 1, .3], [108, REST, 0]], sombra_off: [[8, 0, 0], [22, -.4, .7], [86, -.4, .7], [112, -.7, .1], [180, -.7, 0], [204, REST, 0]], poeira: [[10, -.5, 0], [30, -.6, .6], [56, -.8, .5], [100, -.4, 0], [128, .9, 0], [160, .9, 0], [184, REST, 0]],
	acenar: [[8, REST, 0], [22, 1, .5], [70, 1, .5], [96, REST, 0]], cabeca: [[0, -.8, .6], [40, -1, .2], [60, -.8, 0], [88, REST, 0]], musculo: [[14, -.4, 0], [40, .9, 0], [104, 1, .25], [126, REST, 0]], pulinho: [[8, REST, 0], [22, 1, 1], [46, 1, .8], [76, REST, 0]],
	susto: [[0, -.3, 1], [44, -.3, .8], [70, REST, 0]], bravo: [[0, 0, 0], [14, -1, 0], [196, -1, 0], [222, REST, 0]], gola: [[0, REST, 0], [20, -.3, 0], [56, -.3, 0], [84, REST, 0]], espiar: [[0, REST, 0], [20, -.2, 0], [150, -.2, 0], [176, REST, 0]],
	cansado: [[0, REST, 0], [24, -.5, .6], [190, -.5, .5], [226, REST, 0]], soco: [[0, REST, 0], [20, 1, 0], [80, 1, .4], [104, REST, 0]], padrao: [[0, 0, 0], [60, 0, 0], [78, REST, 0]], descer: [[0, REST, 0], [18, .7, 0]], parado: [[0, REST, 0]],
};
function move(id, poses, o = {}) {
	const c = { id, loop: !!o.loop, leads: { Head: 2, ...o.leads }, keys: Object.entries(poses).map(([f, pose]) => ({ f: +f, pose })) };
	c.len = Math.max(...c.keys.map(k => k.f));
	prepare(c);
	const yaw = track(o.yaw), up = track(o.up), eye = Object.fromEntries(['open', 'brow', 'lift', 'x', 'y'].map(k => [k, o.eyes ? track(o.eyes.map(([f, e]) => [f, e[k] ?? (k === 'open' ? 1 : 0)])) : () => (k === 'open' ? 1 : 0)]));
	eye.smile = track(MOUTH[id].map(m => [m[0], m[1]])); eye.say = track(MOUTH[id].map(m => [m[0], m[2]]));
	return { ...c, ...o, id, len: c.len, clip: c, mouth: MOUTH[id], yawAt: yaw, upAt: up, eyesAt: f => Object.fromEntries(Object.entries(eye).map(([k, t]) => [k, t(f)])) };
}
const sway = (k, base) => on(base, { Torso: { tilt: 9 * k, twist: 7 * k, pos: { right: .2 * k, up: -.12 } }, Head: { tilt: -9 * k }, RightLeg: { spread: 5 - 9 * k, raise: -2 }, LeftLeg: { spread: 5 + 9 * k, raise: 2 } });
const BACK = swap(S, { RightArm: R([1.72, .3, .02], [2.0, -1.45, -.12]), LeftArm: L([1.72, .3, .02], [2.0, -1.45, -.12]), RightLeg: leg(-2, 6), LeftLeg: leg(2, 6) });
const PEEK = { turn: -64, nod: 4, tilt: -4 }; // over his right shoulder
const LOOK = swap(S, { Torso: { lean: 13, pos: { up: -.1, forward: .15 } }, Head: { nod: -9 }, RightArm: R([1.86, .74, -.66], [.74, 1.94, -.72]), LeftArm: L(...HIPS), RightLeg: leg(-16, 6), LeftLeg: leg(17, 6) });
const GLASS = swap(S, { Torso: { lean: -3, pos: { up: 0 } }, Head: { nod: -5 }, RightArm: R([1.62, .5, -.82], [.42, 1.6, -1.18]), LeftArm: L([1.62, .5, -.82], [.42, 1.6, -1.18]), RightLeg: leg(-6, 9), LeftLeg: leg(6, 9) });
const SAIL = swap(BACK, { ...two([[1.72, .62, .02], [3.42, 1.0, .12]]), Torso: { lean: 9, pos: { up: -.08 } }, Head: { nod: -16 }, RightLeg: leg(-10, 7), LeftLeg: leg(12, 7) }); // facing the wind
const KNEES = swap(S, { Torso: { lean: 34, pos: { up: -.32, forward: -.12 } }, Head: { nod: -4 }, ...two([[1.62, -.05, -.05], [1.0, -1.42, -1.0]]), RightLeg: leg(8, 11), LeftLeg: leg(8, 11) });
const PUNCH = swap(S, { Torso: { twist: 26, lean: 8, pos: { up: -.12, forward: .3 } }, Head: { turn: -20 }, RightArm: R([1.12, .42, -1.0], [.62, .5, -2.9]), RightLeg: leg(-14, 6), LeftLeg: leg(14, 6) });
const CROUCH = o => swap(S, { Torso: { lean: 32, pos: { up: -.85, forward: .05 } }, Head: { nod: -14 }, RightLeg: leg(-24, 6), LeftLeg: leg(26, 6), ...o });
const FIST = CROUCH({ Torso: { lean: 58, twist: 22, tilt: 10, pos: { up: -1.25, forward: .45 } }, Head: { nod: -22, turn: -12 }, RightArm: R([1.2, .15, -.7], [.75, -.95, -2.3]), LeftArm: L([1.5, .4, .35], [2.1, -.5, 2.0]), RightLeg: leg(-52, 8), LeftLeg: leg(46, 8) });

export const MOVES = Object.fromEntries([
	move('subir', { 0: swap(S, { ...CROSS, Head: { nod: 20 }, RightLeg: leg(-2, 9), LeftLeg: leg(2, 9) }), 134: swap(S, { ...CROSS, Head: { nod: 20 }, RightLeg: leg(-2, 9), LeftLeg: leg(2, 9) }), 146: swap(S, { ...CROSS, Torso: { lean: 5, pos: { up: -.24 } }, Head: { nod: 24 }, RightLeg: leg(-5, 9), LeftLeg: leg(5, 9) }), 170: swap(S, { ...CROSS, Head: { nod: -2 }, RightLeg: leg(-2, 9), LeftLeg: leg(2, 9) }), 188: swap(S, { ...CROSS, Head: { nod: -3, tilt: 5 }, RightLeg: leg(-2, 9), LeftLeg: leg(2, 9) }), 216: HERO, 268: on(HERO, { Torso: { lean: -6 }, Head: { nod: -5 } }), 300: S },
		{ eyes: [[0, { open: .1 }], [158, { open: .1 }], [168, { open: 1.05 }], [184, { open: .55, brow: -12 }], [262, { open: .6, brow: -12 }], [286, {}]] }),
	move('capa_normal', { 0: S, 26: BACK, 40: on(BACK, { Head: PEEK }), 56: sway(1, on(BACK, { Head: PEEK })), 74: sway(-1, on(BACK, { Head: PEEK })), 92: sway(1, on(BACK, { Head: PEEK })), 110: sway(-1, on(BACK, { Head: PEEK })), 128: sway(.8, on(BACK, { Head: PEEK })), 146: on(BACK, { Head: PEEK }), 172: BACK, 202: S },
		{ yaw: [[4, 0], [36, 180], [160, 180], [194, 360]], eyes: [[36, {}], [48, { x: -1, open: .8 }], [120, { x: -1, open: .8 }], [132, { x: -1, open: .12 }], [140, { x: -1, open: .9 }], [160, {}]] }),
	move('capa_detalhada', { 0: S, 14: on(S, { Torso: { twist: -24, lean: 5, pos: { up: -.2 } }, ...two([[1.5, .2, -.1], [.9, -1.3, -.9]]) }), 40: swap(BACK, { ...two([[1.62, .56, .1], [3.1, 1.2, .5]]), Torso: { lean: -5 } }), 66: swap(BACK, { ...two([[1.62, .56, .1], [3.1, 1.2, .5]]), Torso: { lean: -5 } }), 92: SAIL, 122: on(SAIL, { Torso: { tilt: 5 }, Head: { tilt: 5 } }), 152: on(SAIL, { Torso: { tilt: -5 }, Head: { tilt: -5 } }), 182: on(SAIL, { Torso: { tilt: 5 }, Head: { tilt: 5 } }), 208: SAIL, 232: BACK, 262: HERO, 296: HERO, 322: S },
		{ yaw: [[10, 0], [92, 540], [222, 540], [254, 720]], eyes: [[10, { brow: -10, open: .7 }], [96, { open: .12, lift: .8 }], [206, { open: .12, lift: .8 }], [222, {}], [262, { brow: -12, open: .6 }], [296, { brow: -12, open: .6 }], [312, {}]] }),
	move('capa_simples', { 0: S, 26: BACK, 42: sway(1.1, on(BACK, { Head: PEEK })), 60: sway(-1.1, on(BACK, { Head: PEEK })), 78: sway(1.1, on(BACK, { Head: PEEK })), 96: on(BACK, { Head: { turn: -70, nod: 16 } }), 118: on(BACK, { Head: { turn: -74, nod: 24 }, Torso: { twist: -10 } }),
		134: swap(on(BACK, { Head: { turn: -74, nod: 20 }, Torso: { twist: -12 } }), { RightArm: R([1.86, -.2, .5], [.98, -.72, 2.1]) }), 141: swap(on(BACK, { Head: { turn: -74, nod: 20 }, Torso: { twist: -12 } }), { RightArm: R([1.84, -.2, .3], [.86, -.72, 1.72]) }), 149: swap(on(BACK, { Head: { turn: -74, nod: 20 }, Torso: { twist: -12 } }), { RightArm: R([1.86, -.2, .5], [.98, -.72, 2.1]) }), 156: swap(on(BACK, { Head: { turn: -74, nod: 20 }, Torso: { twist: -12 } }), { RightArm: R([1.84, -.2, .3], [.86, -.72, 1.72]) }), 172: swap(on(BACK, { Head: { turn: -66, nod: 6 } }), { RightArm: R([1.86, -.2, .5], [1.4, -1.1, 1.7]) }),
		200: S, 218: swap(S, { ...two([[1.46, -.2, -.24], [2.72, .36, -1.02]]), Head: { tilt: 14, nod: 3 }, Torso: { pos: { up: .02 } } }), 252: swap(S, { ...two([[1.46, -.16, -.24], [2.74, .42, -1.0]]), Head: { tilt: 15, nod: 3 }, Torso: { pos: { up: .04 } } }), 280: S },
		{ yaw: [[4, 0], [36, 180], [170, 180], [202, 360]], eyes: [[36, { x: -1 }], [88, { x: -1 }], [100, { x: -1, y: -.6, lift: 1, open: 1.12 }], [160, { x: -1, y: -.6, lift: 1, open: 1.12 }], [200, { lift: .6 }], [250, { lift: .8, open: .8 }], [268, {}]] }),
	move('longe', { 0: S, 24: S, 44: LOOK, 74: on(LOOK, { Head: { turn: 22 } }), 118: on(LOOK, { Head: { turn: -20 }, Torso: { lean: 16 } }), 164: on(LOOK, { Head: { turn: 22 } }), 194: S, 206: S }, { yaw: [[4, 0], [36, 180], [170, 180], [204, 360]], hold: [74, 164], eyes: [[40, { open: .6 }], [170, { open: .6 }], [190, {}]] }),
	move('binoculo', { 0: S, 22: S, 46: GLASS, 80: on(GLASS, { Torso: { twist: 16 }, Head: { turn: 6 } }), 130: on(GLASS, { Torso: { twist: -16 }, Head: { turn: -6 } }), 180: on(GLASS, { Torso: { twist: 16 }, Head: { turn: 6 } }), 212: S, 222: S }, { yaw: [[4, 0], [36, 180], [186, 180], [220, 360]], hold: [80, 180] }),
	move('sombra_on', { 0: S, 18: on(S, { Head: { turn: 34, nod: 30 }, Torso: { twist: 12, lean: 6 } }), 40: swap(on(S, { Head: { turn: 34, nod: 28 }, Torso: { twist: 12, lean: 4 } }), { LeftArm: L([1.56, .34, -.2], [2.6, 1.95, -.4]) }), 54: swap(on(S, { Head: { turn: 34, nod: 28 }, Torso: { twist: 12, lean: 4 } }), { LeftArm: L([1.5, .42, -.2], [1.72, 2.4, -.4]) }), 68: swap(on(S, { Head: { turn: 34, nod: 28 }, Torso: { twist: 12, lean: 4 } }), { LeftArm: L([1.56, .34, -.2], [2.7, 1.86, -.4]) }), 82: swap(on(S, { Head: { turn: 34, nod: 28 }, Torso: { twist: 12, lean: 4 } }), { LeftArm: L([1.5, .42, -.2], [1.72, 2.4, -.4]) }), 112: S },
		{ eyes: [[0, {}], [16, { y: -1, x: .6 }], [90, { y: -1, x: .6, lift: .6 }], [106, {}]] }),
	move('sombra_off', { 0: S, 18: on(S, { Head: { turn: 34, nod: 30 }, Torso: { twist: 12, lean: 6 } }), 44: on(S, { Head: { turn: 34, nod: 34 }, Torso: { twist: 12, lean: 12 } }), 66: on(S, { Head: { turn: -34, nod: 34 }, Torso: { twist: -12, lean: 12 } }), 84: on(S, { Head: { turn: -34, nod: 34 }, Torso: { twist: -12, lean: 12 } }), 104: swap(on(S, { Head: { nod: 34, turn: -10 }, Torso: { lean: 14, tilt: -5 } }), { RightLeg: { raise: 62, spread: 5, space: 'root', pos: { up: .55, forward: .35 } } }), 124: swap(on(S, { Head: { nod: 34, turn: -10 }, Torso: { lean: 14, tilt: -5 } }), { RightLeg: { raise: 62, spread: 5, space: 'root', pos: { up: .55, forward: .35 } } }), 148: swap(S, { ...two([[1.46, -.2, -.24], [2.72, .36, -1.02]]), Head: { tilt: 14 } }), 178: swap(S, { ...two([[1.46, -.16, -.24], [2.74, .4, -1.0]]), Head: { tilt: 14 } }), 204: S },
		{ eyes: [[0, {}], [16, { y: -1, lift: .8, open: 1.12 }], [126, { y: -1, lift: .8, open: 1.12 }], [148, { lift: .8 }], [190, {}]] }),
	move('poeira', { 0: S, 14: CROUCH(two([[1.6, .2, .4], [1.9, -1.0, 1.6]])), 24: swap(S, { ...two([[1.5, .8, -.1], [2.0, 2.5, -.3]]), RightLeg: { raise: 34, spread: 4, space: 'root', pos: { up: .5 } }, LeftLeg: { raise: -18, spread: 4, space: 'root', pos: { up: .15 } } }), 38: swap(S, { RightArm: R([1.7, 1.0, .5], [1.5, 2.6, 1.4]), LeftArm: L([1.4, .5, -.4], [1.6, .2, -2.1]), Torso: { twist: -20, lean: -8 }, RightLeg: { raise: 40, spread: 4, space: 'root', pos: { up: .6 } }, LeftLeg: { raise: -26, spread: 4, space: 'root', pos: { up: .1 } } }), 52: FIST, 58: on(FIST, { Torso: { pos: { up: -1.32 } } }), 96: on(FIST, { Head: { nod: -34 } }), 128: HERO, 158: HERO, 184: S },
		{ up: [[16, 0], [34, 1.7], [50, 0]], cues: [[51, 'dust']], eyes: [[14, { brow: -14, open: .7 }], [60, { brow: -16, open: .55 }], [98, { brow: -14, open: .7 }], [158, { brow: -10, open: .7 }], [176, {}]] }),
	move('padrao', { 0: S, 18: swap(S, { RightArm: R([1.86, .74, -.5], [.76, 1.96, -.62]), Torso: { lean: -3 }, RightLeg: leg(0, 2), LeftLeg: leg(0, 2) }), 54: swap(S, { RightArm: R([1.86, .74, -.5], [.76, 1.96, -.62]), Torso: { lean: -3 }, RightLeg: leg(0, 2), LeftLeg: leg(0, 2) }), 78: S }, { eyes: [[0, {}], [16, { brow: -8, open: .85 }], [56, { brow: -8, open: .85 }], [70, {}]] }),
	move('descer', { 0: S, 18: swap(S, { RightArm: R([1.86, .74, -.5], [.76, 1.96, -.62]), Torso: { lean: -3 }, RightLeg: leg(0, 2), LeftLeg: leg(0, 2) }), 240: swap(S, { RightArm: R([1.86, .74, -.5], [.76, 1.96, -.62]), Torso: { lean: -3 }, RightLeg: leg(0, 2), LeftLeg: leg(0, 2) }) }, { eyes: [[0, {}], [16, { brow: -8, open: .85 }]] }),
	// touched ------------------------------------------------------------------
	move('acenar', { 0: S, 18: swap(on(S, { Torso: { tilt: -4 }, Head: { tilt: 7 } }), { RightArm: R([1.56, .34, -.2], [2.66, 1.9, -.4]) }), 31: swap(on(S, { Torso: { tilt: -4 }, Head: { tilt: 7 } }), { RightArm: R([1.5, .42, -.2], [1.62, 2.4, -.4]) }), 44: swap(on(S, { Torso: { tilt: -4 }, Head: { tilt: 7 } }), { RightArm: R([1.56, .34, -.2], [2.7, 1.86, -.4]) }), 57: swap(on(S, { Torso: { tilt: -4 }, Head: { tilt: 7 } }), { RightArm: R([1.5, .42, -.2], [1.62, 2.4, -.4]) }), 70: swap(on(S, { Torso: { tilt: -3 }, Head: { tilt: 6 } }), { RightArm: R([1.56, .34, -.2], [2.5, 2.0, -.4]) }), 98: S }, { eyes: [[0, {}], [18, { lift: .8 }], [72, { lift: .8, open: .8 }], [90, {}]] }),
	move('cabeca', { 0: S, 6: on(S, { Head: { nod: 26, tilt: 6 }, Torso: { lean: 7, pos: { up: -.14 } } }), 22: swap(on(S, { Head: { nod: 14, tilt: 8 }, Torso: { lean: 6, pos: { up: -.12 } } }), { RightArm: R([1.72, 1.05, -.3], [.36, 2.42, -.1]), LeftArm: L([1.72, 1.05, -.3], [.3, 2.4, .1]) }), 34: swap(on(S, { Head: { nod: 12, tilt: -7 }, Torso: { lean: 6, pos: { up: -.12 } } }), { RightArm: R([1.72, 1.05, -.3], [.36, 2.42, -.2]), LeftArm: L([1.72, 1.05, -.3], [.3, 2.4, .2]) }), 46: swap(on(S, { Head: { nod: 12, tilt: 7 }, Torso: { lean: 6, pos: { up: -.12 } } }), { RightArm: R([1.72, 1.05, -.3], [.36, 2.42, 0]), LeftArm: L([1.72, 1.05, -.3], [.3, 2.4, 0]) }), 72: on(S, { Head: { nod: 0, tilt: -6 } }), 90: S }, { leads: { Head: 0 }, eyes: [[0, { open: .1 }], [36, { open: .1, brow: 10 }], [52, { open: .9, brow: 14 }], [80, {}]] }),
	move('musculo', { 0: S, 16: swap(S, { ...two([[1.7, -.2, -.4], [1.0, -1.0, -1.6]]), Torso: { lean: 10, pos: { up: -.22 } }, Head: { nod: 8 } }), 38: swap(HERO, { ...two([[1.76, .42, -.16], [1.66, 2.36, -.3]]), Torso: { lean: -7 }, Head: { nod: -4 } }), 56: swap(HERO, { ...two([[1.76, .42, -.16], [1.5, 2.34, -.3]]), Torso: { lean: -8, twist: 16 }, Head: { turn: -8 } }), 76: swap(HERO, { ...two([[1.76, .42, -.16], [1.5, 2.34, -.3]]), Torso: { lean: -8, twist: -16 }, Head: { turn: 34, nod: -4 } }), 100: swap(HERO, { ...two([[1.76, .42, -.16], [1.5, 2.34, -.3]]), Torso: { lean: -8, twist: -14 }, Head: { turn: 38, nod: -4 } }), 128: S }, { eyes: [[14, { brow: -12, open: .6 }], [72, { brow: -12, open: .6 }], [84, { x: .8, lift: .8 }], [104, { x: .8, lift: .8 }], [122, {}]] }),
	move('pulinho', { 0: S, 12: CROUCH(two([[1.6, .2, .3], [1.9, -1.2, 1.3]])), 24: swap(S, { ...two([[1.6, .7, 0], [2.9, 1.9, -.1]]), RightLeg: { raise: 22, spread: 14, space: 'root', pos: { up: .5 } }, LeftLeg: { raise: -14, spread: 14, space: 'root', pos: { up: .5 } } }), 38: swap(S, { ...two([[1.6, .6, 0], [2.8, 1.5, -.1]]), RightLeg: { raise: 6, spread: 6, space: 'root', pos: { up: .1 } }, LeftLeg: { raise: -4, spread: 6, space: 'root', pos: { up: .1 } } }), 50: CROUCH(two([[1.7, .4, -.2], [2.6, -.6, -.7]])), 78: S }, { yaw: [[12, 0], [44, 360]], up: [[12, 0], [28, 1.5], [44, 0]], eyes: [[12, {}], [24, { lift: 1, open: 1.1 }], [60, { lift: .6 }], [74, {}]] }),
	move('susto', { 0: BACK, 7: swap(on(BACK, { Torso: { lean: -6, pos: { up: .08 } }, Head: { nod: -10 } }), two([[1.6, .5, -.2], [2.6, .9, -.9]])), 18: swap(on(BACK, { Torso: { lean: -6, pos: { up: .04 } }, Head: { nod: -10 } }), two([[1.6, .5, -.2], [2.6, .8, -.9]])), 44: swap(on(S, { Torso: { lean: 4 } }), two([[1.6, .1, -.3], [1.7, -.4, -1.9]])), 72: S }, { eyes: [[0, { open: 1.2, lift: 1 }], [44, { open: 1.2, lift: 1 }], [66, {}]] }),
	move('bravo', { 0: S, 20: swap(S, { ...CROSS, Head: { nod: 6 }, Torso: { lean: 3 } }), 40: swap(S, { ...CROSS, Head: { nod: 6, tilt: -4 }, Torso: { lean: 3 } }), 70: swap(S, { ...CROSS, Head: { nod: -8 }, Torso: { lean: -4 }, RightLeg: leg(10, 8) }), 84: swap(S, { ...CROSS, Head: { nod: -8 }, Torso: { lean: -4 }, RightLeg: { ...leg(20, 8), pos: { up: .16 } } }), 98: swap(S, { ...CROSS, Head: { nod: -8 }, Torso: { lean: -4 }, RightLeg: leg(10, 8) }), 112: swap(S, { ...CROSS, Head: { nod: -8 }, Torso: { lean: -4 }, RightLeg: { ...leg(20, 8), pos: { up: .16 } } }), 126: swap(S, { ...CROSS, Head: { nod: -8 }, Torso: { lean: -4 }, RightLeg: leg(10, 8) }), 160: swap(S, { ...CROSS, Head: { turn: -66, nod: 4 } }), 190: swap(S, { ...CROSS, Head: { turn: -66, nod: 4 } }), 222: S }, { yaw: [[40, 0], [68, 180], [196, 180], [220, 360]], hold: [70, 126], eyes: [[0, {}], [12, { brow: -20, open: .5 }], [150, { brow: -20, open: .5 }], [170, { x: -1, open: .8, brow: -6 }], [214, {}]] }),
	// alone ----------------------------------------------------------------------
	move('gola', { 0: S, 24: swap(on(S, { Head: { nod: -8 } }), two([[1.62, .1, -.7], [.62, 1.0, -1.02]])), 38: swap(on(S, { Head: { nod: -8, turn: 12 }, Torso: { lean: -3 } }), two([[1.7, .02, -.72], [.78, .8, -1.04]])), 52: swap(on(S, { Head: { nod: -8, turn: -12 }, Torso: { lean: -3 } }), two([[1.62, .1, -.7], [.62, 1.0, -1.02]])), 84: S }),
	move('soco', { 0: S, 12: on(S, { Torso: { twist: -10 } }), 28: PUNCH, 46: on(PUNCH, { Head: { tilt: 8 } }), 54: on(PUNCH, { Torso: { pos: { forward: .16 } } }), 64: on(PUNCH, { Head: { tilt: 8 } }), 80: on(PUNCH, { Head: { nod: 8 } }), 106: S }, { eyes: [[0, {}], [22, { lift: .6 }], [84, { lift: .6 }], [100, {}]] }),
	move('cansado', { 0: S, 28: KNEES, 48: on(KNEES, { Torso: { lean: 30, pos: { up: -.24 } } }), 68: KNEES, 88: on(KNEES, { Torso: { lean: 30, pos: { up: -.24 } } }), 108: KNEES, 134: swap(S, { RightArm: R([1.8, 1.0, -.5], [.5, 1.98, -.86]), Torso: { lean: 4 }, Head: { nod: 4 } }), 160: swap(S, { RightArm: R([1.9, .9, -.4], [1.3, 1.98, -.8]), Torso: { lean: 2 }, Head: { nod: 2, tilt: -4 } }), 190: on(S, { Head: { nod: 4 } }), 222: S }, { eyes: [[0, {}], [24, { brow: 14, open: .5 }], [170, { brow: 14, open: .5 }], [200, {}]] }),
	move('espiar', { 0: S, 26: on(S, { Head: { turn: 46, nod: -4 }, Torso: { twist: 10 } }), 70: on(S, { Head: { turn: 46, nod: -4 }, Torso: { twist: 10 } }), 104: on(S, { Head: { turn: -46, nod: -2 }, Torso: { twist: -10 } }), 146: on(S, { Head: { turn: -46, nod: -2 }, Torso: { twist: -10 } }), 176: S }, { eyes: [[0, {}], [14, { x: 1 }], [66, { x: 1 }], [88, { x: -1 }], [144, { x: -1 }], [160, {}]] }),
].map(m => [m.id, m]));

const loco = await fetch('loco.json').then(r => r.json());
MOVES.parado = move('parado', { ...loco.IDLE, 113: loco.IDLE[0] }, { loop: true });

const p0 = V(0, 0, 0), p1 = V(0, 0, 0), q0 = new THREE.Quaternion(), q1 = new THREE.Quaternion(), s0 = V(1, 1, 1), ONE = V(1, 1, 1), near = a => ((a + 180) % 360 + 360) % 360 - 180;
const ease = k => k * k * (3 - 2 * k);

// Plays the moves one after the other, always passing from the pose he is in to the next one.
export function player(onCue) {
	let now = MOVES.parado, f = 0, from = null, mix = 1, twist = 0, high = 0, held = false, stride = 0, lastYaw = 0, was = null, blink = 2;
	const out = Object.fromEntries(PARTS.map(p => [p, new THREE.Matrix4()])), state = { yaw: 0, up: 0, eyes: {}, idle: 1 };
	return {
		out, state,
		get id() { return now.id; }, get frame() { return f; }, get held() { return held; },
		play(id, { hold = false, blendIn = 14 } = {}) {
			const next = MOVES[id];
			from = Object.fromEntries(PARTS.map(p => [p, out[p].clone()])); was = state.eyes;
			twist = near(state.yaw - next.yawAt(0)); high = state.up - next.upAt(0);
			now = next; f = 0; mix = 0; held = hold; this.speed = 1 / blendIn;
		},
		speed: 1 / 14,
		hold(v) { held = v; },
		step(dt) {
			const before = f;
			f += dt * FPS;
			for (const [at, cue] of now.cues ?? []) if (before < at && f >= at) onCue(cue);
			if (now.hold && held && f >= now.hold[1]) f = now.hold[0] + (f - now.hold[1]);
			if (!now.loop && f >= now.len) { const id = now.id; this.play('parado', { blendIn: 26 }); onCue('fim', id); }
			mix = Math.min(1, mix + dt * FPS * this.speed);
			const k = ease(mix), pose = poseNew(now.clip, f).parts;
			state.idle += ((now.id === 'parado' ? 1 : 0) - state.idle) * (1 - Math.exp(-dt * 6));
			state.yaw = now.yawAt(f) + twist * (1 - k);
			state.up = now.upAt(f) + high * (1 - k);
			for (const p of PARTS) {
				if (from && k < 1) {
					from[p].decompose(p0, q0, s0); pose[p].decompose(p1, q1, s0);
					out[p].compose(p0.lerp(p1, k), q0.slerp(q1, k), ONE);
				} else out[p].copy(pose[p]);
			}
			// turning on the spot: the feet come up in turns
			const turned = Math.abs(near(state.yaw - lastYaw)); lastYaw = state.yaw;
			stride += turned / 62;
			const rate = Math.min(1, turned / Math.max(dt, .001) / 220) * (state.up > .05 ? 0 : 1), lift = Math.sin(stride * Math.PI);
			out.RightLeg.elements[13] += Math.max(0, lift) * .3 * rate; out.LeftLeg.elements[13] += Math.max(0, -lift) * .3 * rate;
			const e = now.eyesAt(f);
			if (was && k < 1) for (const n in e) e[n] = (was[n] ?? e[n]) + (e[n] - (was[n] ?? e[n])) * k;
			state.eyes = e;
			blink -= dt;
			state.blink = blink < .13 ? Math.abs(blink - .065) / .065 : 1;
			if (blink <= 0) blink = 1.8 + Math.random() * 3.4;
		},
	};
}
