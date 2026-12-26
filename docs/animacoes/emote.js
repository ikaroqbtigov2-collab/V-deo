// The pose engine of the emotes: tables of keys in, the six R6 blocks out at any frame.
//
// Space: studs, floor at y = 0, +x = the dancer's right (screen left from the front), -z = where they face.
// The arm block is the FOREARM: every arm pose names the elbow end and the hand end, in torso space.
// The leg block is the SHIN: a foot is a point on the floor and the block aims at the hip, sliding into it.
// A key is [n, value]. The part travels to it, arrives at n, and rests there until it must leave for the next
// one; keys closer together than the travel time flow into each other.
import * as THREE from './three.module.min.js';

export const PARTS = ['Torso', 'Head', 'RightArm', 'LeftArm', 'RightLeg', 'LeftLeg'];
const V = (x, y, z) => new THREE.Vector3(x, y, z);
const D = Math.PI / 180;

// ---------------------------------------------------------------- smooth tracks
// Monotone cubic through the keys: speed is continuous, nothing overshoots a key, so nothing bounces.
function slopes(ts, vs) {
	const n = ts.length, m = new Array(n).fill(0);
	for (let i = 1; i < n - 1; i++) {
		const h0 = ts[i] - ts[i - 1], h1 = ts[i + 1] - ts[i];
		const d0 = (vs[i] - vs[i - 1]) / h0, d1 = (vs[i + 1] - vs[i]) / h1;
		if (d0 * d1 <= 0) continue;
		const w1 = 2 * h1 + h0, w2 = h1 + 2 * h0;
		m[i] = (w1 + w2) / (w1 / d0 + w2 / d1);
	}
	return m;
}
const SETTLE = 0.94; // a part arrives at 94% and eases into the rest while it is held
function track(step, keys, distance, { travel = 2.4, perStep = 55, lag = 0 } = {}) {
	// keys: [n, numbers[]]
	const ts = [], vs = [];
	const put = (t, v) => {
		if (ts.length && t - ts[ts.length - 1] < 0.15) return;
		ts.push(t);
		vs.push(v);
	};
	keys.forEach(([n, v], i) => {
		const prev = keys[i - 1], next = keys[i + 1];
		const need = next ? Math.max(travel, distance(v, next[1]) / perStep) : 0;
		const leaves = next ? next[0] - need : n;
		const held = next && leaves > n + 0.4;
		if (held && prev) {
			put(n, v.map((x, k) => prev[1][k] + (x - prev[1][k]) * SETTLE));
			put(leaves, v);
		} else if (held) {
			put(n, v);
			put(leaves, v);
		} else put(n, v);
	});
	const t60 = ts.map(t => t * step + lag);
	const width = vs[0].length, m = [];
	for (let k = 0; k < width; k++) m.push(slopes(t60, vs.map(v => v[k])));
	return f => {
		const last = t60.length - 1;
		if (f <= t60[0]) return vs[0].slice();
		if (f >= t60[last]) return vs[last].slice();
		let a = 0, b = last;
		while (b - a > 1) {
			const c = (a + b) >> 1;
			if (t60[c] <= f) a = c;
			else b = c;
		}
		const h = t60[b] - t60[a], s = (f - t60[a]) / h, s2 = s * s, s3 = s2 * s;
		return vs[a].map((x, k) => (2 * s3 - 3 * s2 + 1) * x + (s3 - 2 * s2 + s) * h * m[k][a] + (3 * s2 - 2 * s3) * vs[b][k] + (s3 - s2) * h * m[k][b]);
	};
}
const far = scale => (a, b) => Math.max(...a.map((x, i) => Math.abs(x - b[i]))) * scale;

// ---------------------------------------------------------------- arms: centre and turn of the block
const UP = V(0, 1, 0);
function blockTurn(dir, front) {
	// the block hangs along dir (its -y); its front face stays as close to `front` as it can
	const y = dir.clone().negate();
	const z = front.clone().negate();
	z.addScaledVector(y, -z.dot(y)).normalize();
	const x = new THREE.Vector3().crossVectors(y, z);
	return new THREE.Quaternion().setFromRotationMatrix(new THREE.Matrix4().makeBasis(x, y, z));
}
const quarter = [0, 1, 2, 3].map(i => new THREE.Quaternion().setFromAxisAngle(UP, (i * Math.PI) / 2));
// The block is square, so each pose can be reached by four equal turns. Pick, over the whole dance, the ones that
// spin the arm least and keep its front to the front (quarter turn 0) whenever that costs little.
// loop: the last pose is the first one again, so it must end on the quarter turn it began with.
function leastTwist(poses, loop, begin = -1) {
	const off = [0, 90, 180, 90], angle = (a, b) => (2 * Math.acos(Math.min(1, Math.abs(a.dot(b))))) / D;
	if (loop && begin < 0) return off.map((_, i) => leastTwist(poses, true, i)).reduce((a, b) => (b.cost < a.cost ? b : a));
	let cost = off.map((o, i) => (begin < 0 || i === begin ? o : Infinity));
	const from = [];
	for (let i = 1; i < poses.length; i++) {
		const time = poses[i].n - poses[i - 1].n, pick = [];
		cost = poses[i].turns.map((q, k) => {
			const ways = poses[i - 1].turns.map((p, j) => cost[j] + angle(p, q) ** 2 / (100 * Math.min(time, 4)));
			pick[k] = ways.indexOf(Math.min(...ways));
			return ways[pick[k]] + off[k] * 0.1;
		});
		from.push(pick);
	}
	let k = begin < 0 ? cost.indexOf(Math.min(...cost)) : begin;
	const total = cost[k];
	const chosen = [k];
	for (let i = from.length - 1; i >= 0; i--) chosen.unshift((k = from[i][k]));
	let last = null;
	const keys = poses.map(({ n, c, turns }, i) => {
		const q = turns[chosen[i]].clone();
		if (last && q.dot(last) < 0) q.set(-q.x, -q.y, -q.z, -q.w);
		last = q;
		return [n, [...c, q.x, q.y, q.z, q.w]];
	});
	return Object.assign(keys, { cost: total });
}
function armKeys(side, { poses, hands, facing, rolling, loop }) {
	const keys = [];
	const auto = [];
	let last = null;
	for (const [n, r, l] of hands) {
		const p = side > 0 ? r : l;
		if (p === null) continue;
		const e = poses[p] ? V(...poses[p][0]) : p.e.clone();
		const h = poses[p] ? V(...poses[p][1]) : p.h.clone();
		e.x *= side;
		h.x *= side;
		const dir = h.clone().sub(e).normalize();
		const c = e.add(h).multiplyScalar(0.5);
		const flat = Math.abs(dir.z) > 0.72 || p.side;
		// fore and aft swings keep the block's side facing out; the rest keep its front facing front
		// while the fists roll the front of the forearm stays on top, so the block never spins on itself
		const rolls = n > rolling[0] && n < rolling[1];
		const front = rolls ? V(0, 1, 0.3) : flat ? new THREE.Vector3().crossVectors(V(1, 0, 0), dir.clone().negate()).negate() : V(0, 0, -1);
		const base = blockTurn(dir, front);
		if (facing === 'auto') {
			auto.push({ n, c: [c.x, c.y, c.z], turns: quarter.map(s => base.clone().multiply(s)) });
			continue;
		}
		let q = base;
		if (last && !facing.includes(n) && !rolls) {
			// the block is square: of its four equal turns take the one nearest to where it was
			let best = -1;
			for (const s of quarter) {
				const t = base.clone().multiply(s), d = Math.abs(t.dot(last));
				if (d > best + 1e-4) (best = d), (q = t);
			}
		}
		q = q.clone();
		if (last && q.dot(last) < 0) q.set(-q.x, -q.y, -q.z, -q.w);
		last = q;
		keys.push([n, [c.x, c.y, c.z, q.x, q.y, q.z, q.w]]);
	}
	return facing === 'auto' ? leastTwist(auto, loop) : keys;
}
const turned = (a, b) => (2 * Math.acos(Math.min(1, Math.abs(a[3] * b[3] + a[4] * b[4] + a[5] * b[5] + a[6] * b[6])))) / D + 14 * Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]);

const smooth = s => s * s * (3 - 2 * s);

const M = () => new THREE.Matrix4();
const move = v => M().makeTranslation(v.x, v.y, v.z);
const turn = (yaw, lean, tilt) => M().makeRotationY(yaw * D).multiply(M().makeRotationX(-lean * D)).multiply(M().makeRotationZ(-tilt * D));

// how a leg block turns: either its front faces `yaw` as well as it can, or it swings there from hanging straight
// down (needed when a shin goes level behind the body, where "facing front" stops meaning anything)
function shinTurn(dir, yaw, swing) {
	if (!swing) return blockTurn(dir, V(0, 0, -1).applyAxisAngle(UP, yaw * D));
	const down = dir.clone().applyAxisAngle(UP, -yaw * D);
	return new THREE.Quaternion().setFromAxisAngle(UP, yaw * D).multiply(new THREE.Quaternion().setFromUnitVectors(V(0, -1, 0), down));
}
function legAt(foot, yaw, hip, frame, swing) {
	const f = V(foot[0], 0, foot[2]);
	const aim = hip.clone().add(V(foot[3], foot[4], foot[5]).applyAxisAngle(UP, frame));
	const sole = V(f.x, foot[1], f.z);
	const dir = sole.clone().sub(aim).normalize();
	const q = shinTurn(dir, yaw, swing);
	const m = M().makeRotationFromQuaternion(q);
	const c = sole.clone().addScaledVector(dir, -1);
	// the lowest corner of the shoe is what touches the floor
	let low = Infinity;
	for (const x of [-0.5, 0.5]) for (const z of [-0.5, 0.5]) low = Math.min(low, V(x, -1, z).applyMatrix4(m).y);
	c.y += Math.max(0, foot[1] - (c.y + low));
	return move(c).multiply(m);
}

// step: frames (60 a second) in one unit of n. Tables: pelvis, torso, head, hands (names from `poses`), feet and
// the way each shoe points. Options:
//   facing   moments when the arm faces front again, whatever turned it before, or 'auto' (see leastTwist)
//   rolling  [from, to] while the fists roll: the front of the forearm stays on top, so the block never spins on itself
//   spin     [a, b, c, d]: from b to c the feet turn with the body (a..b and c..d blend in and out)
//   swing    shins swing from the hip instead of keeping their front to the front (see shinTurn)
//   hips     share of the torso's turn that the hips take over the shoes (1 = all of it)
//   loop     the last pose of the table is the first one again (only 'auto' needs to know)
export function makeDance({ step, pelvis, torso, head, poses, hands, rightFoot, leftFoot, rightYaw, leftYaw, facing = [], rolling = [0, 0], spin = null, swing = false, hips = 1, loop = false }) {
	const arms = { poses, hands, facing, rolling, loop };
	const flatFeet = keys => keys.map(k => [k[0], [...k[1], ...k[2]]]), single = keys => keys.map(k => [k[0], [k[1]]]);
	const T = {
		pelvis: track(step, pelvis, far(90), { travel: 1.8, perStep: 40 }),
		torso: track(step, torso, far(1), { travel: 2, perStep: 25 }),
		head: track(step, head, far(1), { travel: 2.2, perStep: 20, lag: 1.5 }),
		rightArm: track(step, armKeys(1, arms), turned, { travel: 1.9, lag: 1 }),
		leftArm: track(step, armKeys(-1, arms), turned, { travel: 1.9, lag: 1 }),
		rightFoot: track(step, flatFeet(rightFoot), far(60), { travel: 1.6 }),
		leftFoot: track(step, flatFeet(leftFoot), far(60), { travel: 1.6 }),
		rightYaw: track(step, single(rightYaw), far(1), { travel: 1.8, perStep: 60 }),
		leftYaw: track(step, single(leftYaw), far(1), { travel: 1.8, perStep: 60 }),
	};
	function spinning(f) {
		if (!spin) return 0;
		const n = f / step, [a, b, c, d] = spin;
		if (n <= a || n >= d) return 0;
		if (n < b) return smooth((n - a) / (b - a));
		if (n > c) return 1 - smooth((n - c) / (d - c));
		return 1;
	}
	// the whole body at a frame
	return function poseAt(f) {
		const p = V(...T.pelvis(f)), [yaw, lean, tilt] = T.torso(f), h = T.head(f);
		const torso = move(p).multiply(turn(yaw, lean, tilt)).multiply(M().makeTranslation(0, 1, 0));
		const parts = { Torso: torso };
		parts.Head = torso.clone().multiply(M().makeTranslation(0, 1, 0)).multiply(turn(h[0], h[1], h[2])).multiply(M().makeTranslation(0, 0.5, 0));
		for (const [name, side] of [['RightArm', 'rightArm'], ['LeftArm', 'leftArm']]) {
			const a = T[side](f);
			const q = new THREE.Quaternion(a[3], a[4], a[5], a[6]).normalize();
			parts[name] = torso.clone().multiply(M().compose(V(a[0], a[1], a[2]), q, V(1, 1, 1)));
		}
		const w = spinning(f), shoes = (T.rightYaw(f)[0] + T.leftYaw(f)[0]) / 2;
		const body = (hips === 1 ? yaw : shoes + (yaw - shoes) * hips) * D;
		for (const [name, t, y, side] of [['RightLeg', 'rightFoot', 'rightYaw', 1], ['LeftLeg', 'leftFoot', 'leftYaw', -1]]) {
			const foot = T[t](f), fy = T[y](f)[0];
			if (w > 0) {
				// a planted foot keeps its own direction; a lifted one goes round with the body
				const around = V(foot[0], 0, foot[2]).applyAxisAngle(UP, (side < 0 ? fy : yaw) * D).add(V(p.x, 0, p.z));
				foot[0] += (around.x - foot[0]) * w;
				foot[2] += (around.z - foot[2]) * w;
			}
			const hip = p.clone().add(V(side * 0.5, 0, 0).applyAxisAngle(UP, body));
			parts[name] = legAt(foot, side > 0 && w > 0 ? fy + (yaw - fy) * w : fy, hip, body, swing);
		}
		return parts;
	};
}
