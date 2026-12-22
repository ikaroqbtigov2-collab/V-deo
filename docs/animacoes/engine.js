// R6 pose engine: named angles plus limb slides, smooth tracks, timing, the game's old poses.
import * as THREE from './three.module.min.js';
import { OLD } from './clips.js';

const D = Math.PI / 180;
export const FPS = 60;
export const PARTS = ['Torso', 'Head', 'RightArm', 'LeftArm', 'RightLeg', 'LeftLeg'];
export const MESH = { Torso: 'Torso', Head: 'Head', RightArm: 'Right Arm', LeftArm: 'Left Arm', RightLeg: 'Right Leg', LeftLeg: 'Left Leg' };
// joint position in the parent, joint position in the part (Roblox R6 Motor6D C0 / C1)
export const JOINT = {
	Torso: [[0, 0, 0], [0, 0, 0]],
	Head: [[0, 1, 0], [0, -0.5, 0]],
	RightArm: [[1, 0.5, 0], [-0.5, 0.5, 0]],
	LeftArm: [[-1, 0.5, 0], [0.5, 0.5, 0]],
	RightLeg: [[1, -1, 0], [0.5, 1, 0]],
	LeftLeg: [[-1, -1, 0], [-0.5, 1, 0]],
};
const SIDE = { RightArm: 1, LeftArm: -1, RightLeg: 1, LeftLeg: -1 };
export const LIMBS = ['RightArm', 'LeftArm', 'RightLeg', 'LeftLeg'];

const M = () => new THREE.Matrix4();
const T = (x, y, z) => M().makeTranslation(x, y, z);
const Tv = v => T(v[0], v[1], v[2]);
const Tn = v => T(-v[0], -v[1], -v[2]);

// ---------------------------------------------------------------- smooth tracks
// Every channel (each named angle, each slide axis, the pelvis and floor weights) is a monotone
// cubic (PCHIP) through its keys: the speed is continuous through every key, nothing overshoots a
// key (no bounce, no elastic arrival), and a channel only reverses where a key turns it round.
// One-shots start and end at rest; loops are periodic, so the seam is seamless.
const ANG = ['lean', 'twist', 'tilt', 'nod', 'turn', 'raise', 'spread', 'swing'];
const AX = ['forward', 'up', 'right'];
const CHANNELS = [...ANG, ...AX.map(a => 'pos.' + a), 'rootW', 'groundW', 'hips'];
function channelValue(e = {}, ch) {
	if (ch.startsWith('pos.')) return e.pos?.[ch.slice(4)] || 0;
	if (ch === 'rootW') return e.space === 'root' ? 1 : 0;
	if (ch === 'groundW') return e.ground ? 1 : 0;
	if (ch === 'hips') return e.hips ?? 0.35;
	return e[ch] || 0;
}
function pchip(fs, vs, loop, period) {
	const n = fs.length, ms = new Array(n).fill(0);
	const at = i => {
		if (!loop) return [fs[i], vs[i]];
		const k = ((i % n) + n) % n, wrap = Math.floor(i / n);
		return [fs[k] + wrap * period, vs[k]];
	};
	for (let i = 0; i < n; i++) {
		if (!loop && (i === 0 || i === n - 1)) continue; // flat lead-in and lead-out
		const [f0, v0] = at(i - 1), [f1, v1] = at(i), [f2, v2] = at(i + 1);
		const h0 = f1 - f0, h1 = f2 - f1;
		if (h0 <= 0 || h1 <= 0) continue;
		const d0 = (v1 - v0) / h0, d1 = (v2 - v1) / h1;
		if (d0 * d1 <= 0) continue; // a turning point: stop there, no overshoot
		const w1 = 2 * h1 + h0, w2 = h1 + 2 * h0;
		ms[i] = (w1 + w2) / (w1 / d0 + w2 / d1);
	}
	return ms;
}
function hermite(t, f0, f1, v0, v1, m0, m1) {
	const h = f1 - f0;
	if (h <= 0) return v1;
	const s = (t - f0) / h, s2 = s * s, s3 = s2 * s;
	return (2 * s3 - 3 * s2 + 1) * v0 + (s3 - 2 * s2 + s) * h * m0 + (-2 * s3 + 3 * s2) * v1 + (s3 - s2) * h * m1;
}
export function prepare(clip) {
	const keys = clip.keys.slice().sort((a, b) => a.f - b.f);
	// a loop's last key repeats its first: the periodic spline closes the seam itself
	const ks = clip.loop && keys.length > 1 && keys[keys.length - 1].f === clip.len ? keys.slice(0, -1) : keys;
	const fs = ks.map(k => k.f);
	clip.tracks = {};
	for (const p of PARTS) {
		const tr = {};
		for (const ch of CHANNELS) {
			const vs = ks.map(k => channelValue(k.pose[p], ch));
			tr[ch] = { vs, ms: pchip(fs, vs, clip.loop, clip.len), flat: vs.every(v => v === vs[0]) };
		}
		clip.tracks[p] = tr;
	}
	clip.fs = fs;
	return clip;
}
function sampleTrack(clip, tr, t) {
	if (tr.flat) return tr.vs[0];
	const fs = clip.fs, n = fs.length;
	if (clip.loop) {
		t = ((t % clip.len) + clip.len) % clip.len;
		let i = n - 1;
		while (i > 0 && fs[i] > t) i--;
		if (t < fs[0]) i = n - 1;
		const j = (i + 1) % n;
		let f0 = fs[i], f1 = fs[j];
		if (j === 0) f1 += clip.len;
		if (t < f0) t += clip.len;
		return hermite(t, f0, f1, tr.vs[i], tr.vs[j], tr.ms[i], tr.ms[j]);
	}
	if (t <= fs[0]) return tr.vs[0];
	if (t >= fs[n - 1]) return tr.vs[n - 1];
	let i = 0;
	while (i < n - 2 && fs[i + 1] <= t) i++;
	return hermite(t, fs[i], fs[i + 1], tr.vs[i], tr.vs[i + 1], tr.ms[i], tr.ms[i + 1]);
}
function partAt(clip, part, f) {
	const tr = clip.tracks[part];
	const t = f + (clip.leads[part] || 0);
	const o = { pos: {} };
	for (const ch of ANG) o[ch] = sampleTrack(clip, tr[ch], t);
	for (const a of AX) o.pos[a] = sampleTrack(clip, tr['pos.' + a], t);
	o.rootW = Math.min(1, Math.max(0, sampleTrack(clip, tr.rootW, t)));
	o.groundW = Math.min(1, Math.max(0, sampleTrack(clip, tr.groundW, t)));
	o.hips = sampleTrack(clip, tr.hips, t);
	return o;
}

// ---------------------------------------------------------------- timing
// Weight: the wind-up and the recovery are stretched (slow - fast - slow); then a speed limit:
// any part turning faster than MAX_TURN degrees per 60 fps frame gets its segment lengthened, so
// nothing snaps. (Xyzin's house rule: <= 35 deg per 30 fps frame per part.)
export const MAX_TURN = 15;
function stretch(clip, from, factor, until = Infinity) {
	let shift = 0, prev = null;
	for (const k of clip.keys) {
		const orig = k.f;
		if (prev !== null && prev >= from && prev < until) shift += (orig - prev) * (factor - 1);
		prev = orig;
		k.f = orig + shift;
		k._o = k._o ?? orig;
	}
}
function turnSpeed(a, b) {
	// largest rotation between two poses, any part, degrees
	let worst = 0;
	const qa = new THREE.Quaternion(), qb = new THREE.Quaternion(), v = new THREE.Vector3();
	for (const p of PARTS) {
		a.parts[p].decompose(v, qa, v.clone());
		b.parts[p].decompose(v, qb, v.clone());
		worst = Math.max(worst, (qa.angleTo(qb) * 180) / Math.PI);
	}
	return worst;
}
export function retime(clip) {
	clip.keys.sort((a, b) => a.f - b.f);
	const hitKey = clip.hit != null ? clip.keys.find(k => k.f === clip.hit) : null;
	if (!clip.loop && hitKey && !clip.fixedTiming) {
		const i = clip.keys.indexOf(hitKey);
		const strikeFrom = clip.keys[Math.max(0, i - 1)].f;
		stretch(clip, 0, 1.25, strikeFrom); // wind-up
		const recoverFrom = clip.keys[Math.min(clip.keys.length - 1, i + 1)].f;
		stretch(clip, recoverFrom, 1.45); // recovery
	}
	if (clip.loop) {
		clip.len = clip.keys[clip.keys.length - 1].f;
		return prepare(clip);
	}
	// measure each part in its own time: leads only shift parts, they never make them faster
	const leads = clip.leads;
	clip.leads = {};
	const orig = clip.keys.map(k => k.f);
	for (let pass = 0; pass < 6; pass++) {
		clip.len = clip.keys[clip.keys.length - 1].f;
		prepare(clip);
		let changed = false;
		for (let s = 0; s < clip.keys.length - 1; s++) {
			const a = clip.keys[s].f, b = clip.keys[s + 1].f;
			let peak = 0;
			for (let f = a; f < b; f += 0.5) peak = Math.max(peak, turnSpeed(poseNew(clip, f), poseNew(clip, f + 0.5)) * 2);
			const room = (orig[s + 1] - orig[s]) * (clip.maxGrow || 6) - (b - a); // never slower than maxGrow x
			const cap = clip.maxTurn || MAX_TURN;
			if (peak > cap * 1.02 && room > 0.01) {
				const grow = Math.min(room, (b - a) * (peak / cap - 1));
				for (let k = s + 1; k < clip.keys.length; k++) clip.keys[k].f += grow;
				changed = true;
			}
		}
		if (!changed) break;
	}
	clip.leads = leads;
	clip.len = clip.keys[clip.keys.length - 1].f;
	if (hitKey) clip.hit = hitKey.f;
	return prepare(clip);
}

// Peak turn speed (deg per 30 fps frame, the house unit) and jerk, for the readout and checks.
export function metrics(clip) {
	let peak = 0, jerk = 0, prevSpeed = null;
	let prev = poseNew(clip, 0);
	for (let f = 0.5; f <= clip.len; f += 0.5) {
		const cur = poseNew(clip, f);
		const speed = turnSpeed(prev, cur) * 4; // per 1/120 s -> per 1/30 s
		if (prevSpeed !== null) jerk = Math.max(jerk, Math.abs(speed - prevSpeed));
		peak = Math.max(peak, speed);
		prevSpeed = speed;
		prev = cur;
	}
	return { peak, jerk };
}

function rot(part, a) {
	const m = M();
	if (part === 'Torso' || part === 'Head') {
		m.makeRotationY((part === 'Torso' ? a.twist : a.turn) * D);
		m.multiply(M().makeRotationX(-(part === 'Torso' ? a.lean : a.nod) * D));
		m.multiply(M().makeRotationZ(-a.tilt * D));
	} else {
		const s = SIDE[part];
		m.makeRotationY(a.swing * s * D);
		m.multiply(M().makeRotationX(a.raise * D));
		m.multiply(M().makeRotationZ(a.spread * s * D));
		m.multiply(M().makeRotationY(a.twist * s * D));
	}
	return m;
}
const off = a => T(a.pos.right, a.pos.up, -a.pos.forward);

// Part matrices in root space (HumanoidRootPart at the origin, floor at y = -3), plus the socket
// each limb hangs from, so the slide can be drawn.
export function poseNew(clip, f) {
	const e = {};
	for (const p of PARTS) e[p] = partAt(clip, p, f);
	const out = {}, socket = {};
	const torso = off(e.Torso).multiply(rot('Torso', e.Torso));
	out.Torso = torso;
	for (const p of ['Head', 'RightArm', 'LeftArm']) {
		const [jp, jc] = JOINT[p];
		out[p] = torso.clone().multiply(Tv(jp)).multiply(off(e[p])).multiply(rot(p, e[p])).multiply(Tn(jc));
		socket[p] = new THREE.Vector3(...jp).applyMatrix4(torso);
	}
	const tPos = new THREE.Vector3(), tQ = new THREE.Quaternion(), tS = new THREE.Vector3();
	torso.decompose(tPos, tQ, tS);
	for (const p of ['RightLeg', 'LeftLeg']) {
		const a = e[p], [jp, jc] = JOINT[p];
		const local = torso.clone().multiply(Tv(jp)).multiply(off(a)).multiply(rot(p, a)).multiply(Tn(jc));
		let m = local;
		if (a.rootW > 0) {
			const pq = new THREE.Quaternion().slerp(tQ, a.hips);
			const pel = T(tPos.x, tPos.y, tPos.z).multiply(M().makeRotationFromQuaternion(pq));
			const rooted = off(a).multiply(pel).multiply(Tv(jp)).multiply(rot(p, a)).multiply(Tn(jc));
			m = blend(local, rooted, a.rootW);
		}
		if (a.groundW > 0) {
			const sole = new THREE.Vector3(0, -1, 0).applyMatrix4(m);
			m = T(0, (-3 - sole.y) * a.groundW, 0).multiply(m);
		}
		out[p] = m;
		socket[p] = new THREE.Vector3(...jp).applyMatrix4(torso);
	}
	return { parts: out, socket };
}
function blend(a, b, w) {
	if (w >= 1) return b;
	const pa = new THREE.Vector3(), qa = new THREE.Quaternion(), s = new THREE.Vector3();
	const pb = new THREE.Vector3(), qb = new THREE.Quaternion();
	a.decompose(pa, qa, s);
	b.decompose(pb, qb, s);
	return M().compose(pa.lerp(pb, w), qa.slerp(qb, w), new THREE.Vector3(1, 1, 1));
}

// ---------------------------------------------------------------- the game's current poses
const OLDJ = { Torso: 'root', Head: 'neck', RightArm: 'rs', LeftArm: 'ls', RightLeg: 'rh', LeftLeg: 'lh' };
const BASE_STANCE = new Set(['Combate', 'Defesa', 'Dash', 'Habilidades']);
function oldAngles(clip, f) {
	const t = f / FPS;
	const z = { root: [0, 0, 0], neck: [0, 0, 0], rs: [0, 0, 0], ls: [0, 0, 0], rh: [0, 0, 0], lh: [0, 0, 0] };
	if (clip.old === 'idle') {
		const b = Math.sin(t * 1.6) * 2;
		return { ...z, rs: [0, 0, 3 + b], ls: [0, 0, -3 - b] };
	}
	if (clip.old === 'walk' || clip.old === 'run') {
		const run = clip.old === 'run', speed = run ? 26 : 16;
		const ph = t * (run ? 6 + speed * 0.3 : 4 + speed * 0.42), s = Math.sin(ph);
		if (run) return { ...z, rs: [-62 * s + 8, 0, 6], ls: [62 * s + 8, 0, -6], rh: [58 * s, 0, 0], lh: [-58 * s, 0, 0], root: [-16, Math.cos(ph) * 6, 0], neck: [10, 0, 0] };
		const amp = Math.min(speed / 18, 1.3) * 38;
		return { ...z, rs: [-amp * s, 0, 4], ls: [amp * s, 0, -4], rh: [amp * s, 0, 0], lh: [-amp * s, 0, 0], root: [-speed * 0.35, 0, 0] };
	}
	if (clip.old === 'hover') {
		const h = OLD.FlyHover, bob = Math.sin(t * 2.4) * 4;
		return { ...z, ...h, rh: [h.rh[0] + bob, 0, 0], lh: [h.lh[0] - bob, 0, 0] };
	}
	const seq = clip.old;
	const base = BASE_STANCE.has(clip.group) && clip.id !== 'carregar' ? OLD.Stance : {};
	const at = name => {
		const p = OLD[name] || {};
		const o = {};
		for (const j of Object.keys(z)) o[j] = p[j] || base[j] || [0, 0, 0];
		return o;
	};
	let i = 0;
	while (i < seq.length - 2 && seq[i + 1][0] <= f) i++;
	const [fa, na] = seq[i], [fb, nb] = seq[i + 1] || seq[i];
	const u0 = fb > fa ? Math.min(Math.max((f - fa) / (fb - fa), 0), 1) : 0;
	const u = u0 * u0 * (3 - 2 * u0);
	const A = at(na), B = at(nb), o = {};
	for (const j of Object.keys(z)) o[j] = A[j].map((v, k) => v + (B[j][k] - v) * u);
	return o;
}
export function poseOld(clip, f) {
	const a = oldAngles(clip, f);
	const R = v => M().makeRotationX(v[0] * D).multiply(M().makeRotationY(v[1] * D)).multiply(M().makeRotationZ(v[2] * D));
	const torso = R(a.root);
	const out = { Torso: torso };
	for (const p of PARTS.slice(1)) {
		const [jp, jc] = JOINT[p];
		out[p] = torso.clone().multiply(Tv(jp)).multiply(R(a[OLDJ[p]])).multiply(Tn(jc));
	}
	return { parts: out, socket: {} };
}
