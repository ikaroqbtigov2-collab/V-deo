// The mantle that is in the game (models/cape.bin) and the sums that move it: a port of CapeSim.luau, with the same net,
// steps and numbers. It is told where the body is and how the air blows; it never reads an animation.
import * as THREE from './three.module.min.js';

const COLS = 5, ROWS = 7, PINNED = 2, SEWN = COLS * PINNED, COUNT = COLS * ROWS;
const SHAPE = [[.55, 1, .7, .66], [.1, 1.06, .73, .67], [-.45, 1.14, .82, .68], [-1.05, 1.3, .93, .68], [-1.65, 1.5, 1.04, .66], [-2.25, 1.73, 1.17, .62], [-2.8, 2.06, 1.34, .56]];
const REST = SHAPE.flatMap(([y, w, mid, edge]) => [-1, -.5, 0, .5, 1].map(u => [u * w, y, mid + (edge - mid) * u * u]));
const FEEL = { gravity: 40, push: 1.15, drag: .35, follow: .3, calm: 1.5, bend: .3, wave: .42, top: 60 };
const STEP = 1 / 60, ROUNDS = 4, SKIN = .2;
const len = (x, y, z) => Math.sqrt(x * x + y * y + z * z), clamp = (x, a, b) => Math.min(b, Math.max(a, x));
const gap = (a, b) => len(REST[a][0] - REST[b][0], REST[a][1] - REST[b][1], REST[a][2] - REST[b][2]);
const links = [], rope = [];
for (let j = 0; j < ROWS; j++) for (let i = 0; i < COLS; i++) {
	const n = j * COLS + i, tie = (a, b, k) => { const wa = a < SEWN ? 0 : 1, wb = b < SEWN ? 0 : 1; if (wa + wb) links.push([a * 3, b * 3, gap(a, b), k * wa / (wa + wb), k * wb / (wa + wb)]); };
	if (i + 1 < COLS) tie(n, n + 1, 1);
	if (j + 1 < ROWS) tie(n, n + COLS, 1);
	if (i + 1 < COLS && j + 1 < ROWS) { tie(n, n + COLS + 1, .5); tie(n + 1, n + COLS, .5); }
	if (i + 2 < COLS) tie(n, n + 2, FEEL.bend);
	if (j + 2 < ROWS) tie(n, n + 2 * COLS, FEEL.bend);
	rope[n] = n < SEWN ? 0 : rope[n - COLS] + gap(n, n - COLS);
}

function makeCape() {
	const p = new Float64Array(COUNT * 3), old = new Float64Array(COUNT * 3), M = new Float64Array(16);
	let last = null, left = 0, time = 0;
	const put = (m, r, k) => { for (let a = 0; a < 3; a++) p[k + a] = m[a] * r[0] + m[4 + a] * r[1] + m[8 + a] * r[2] + m[12 + a]; };
	function reset(torso) {
		REST.forEach((r, n) => put(torso, r, n * 3));
		old.set(p);
		last = Float64Array.from(torso);
	}
	function tick(m, blocks, blow, floor, wave) {
		time += STEP;
		const sq = STEP * STEP, keep = Math.exp(-FEEL.calm * STEP);
		for (let j = PINNED; j < ROWS; j++) for (let i = 0; i < COLS; i++) {
			const n = (j * COLS + i) * 3, l = i > 0 ? n - 3 : n, r = i < COLS - 1 ? n + 3 : n, u = n - COLS * 3, d = j < ROWS - 1 ? n + COLS * 3 : n;
			const ax = p[r] - p[l], ay = p[r + 1] - p[l + 1], az = p[r + 2] - p[l + 2], bx = p[d] - p[u], by = p[d + 1] - p[u + 1], bz = p[d + 2] - p[u + 2];
			let nx = ay * bz - az * by, ny = az * bx - ax * bz, nz = ax * by - ay * bx;
			const nn = len(nx, ny, nz) || 1;
			nx /= nn; ny /= nn; nz /= nn;
			const vx = (p[n] - old[n]) * keep, vy = (p[n + 1] - old[n + 1]) * keep, vz = (p[n + 2] - old[n + 2]) * keep;
			let rx = blow[0] - vx / STEP, ry = blow[1] - vy / STEP, rz = blow[2] - vz / STEP;
			const fast = len(rx, ry, rz), cut = Math.min(1, FEEL.top / (fast || 1)), air = fast * cut;
			rx *= cut; ry *= cut; rz *= cut;
			const face = rx * nx + ry * ny + rz * nz, row = j / (ROWS - 1);
			const ripple = wave * air * row * Math.sin(row * 6.5 - time * (3.2 + air * .16) + i * .75);
			const f = (FEEL.push * face * (1 + Math.abs(face) / 34) + ripple) * sq, s = FEEL.drag * sq;
			old[n] = p[n]; old[n + 1] = p[n + 1]; old[n + 2] = p[n + 2];
			p[n] += vx + nx * f + rx * s; p[n + 1] += vy + ny * f + ry * s - FEEL.gravity * sq; p[n + 2] += vz + nz * f + rz * s;
		}
		for (let n = 0; n < SEWN; n++) {
			for (let a = 0; a < 3; a++) old[n * 3 + a] = p[n * 3 + a];
			put(m, REST[n], n * 3);
		}
		for (let round = 1; round <= ROUNDS; round++) {
			for (const [a, b, rest, ka, kb] of links) {
				const x = p[b] - p[a], y = p[b + 1] - p[a + 1], z = p[b + 2] - p[a + 2], d = len(x, y, z), e = (d - rest) / (d + 1e-9);
				p[a] += x * e * ka; p[a + 1] += y * e * ka; p[a + 2] += z * e * ka;
				p[b] -= x * e * kb; p[b + 1] -= y * e * kb; p[b + 2] -= z * e * kb;
			}
			if (round % 2) continue;
			for (let k = SEWN; k < COUNT; k++) {
				const n = k * 3, top = (SEWN - COLS + k % COLS) * 3;
				for (const [bm, h] of blocks) {
					const x = p[n] - bm[12], y = p[n + 1] - bm[13], z = p[n + 2] - bm[14];
					let move = .9, inside = true;
					for (let a = 0; a < 3 && inside; a++) {
						const q = x * bm[a * 4] + y * bm[a * 4 + 1] + z * bm[a * 4 + 2], half = h[a] + SKIN, d = m[8] * bm[a * 4] + m[9] * bm[a * 4 + 1] + m[10] * bm[a * 4 + 2];
						if (q >= half || q <= -half) inside = false;
						else if (Math.abs(d) > 1e-3) move = Math.min(move, ((d > 0 ? half : -half) - q) / d);
					}
					if (inside) for (let a = 0; a < 3; a++) { p[n + a] += m[8 + a] * move; old[n + a] += (p[n + a] - old[n + a]) * .2; }
				}
				let x = p[n] - p[top], y = p[n + 1] - p[top + 1], z = p[n + 2] - p[top + 2];
				const high = x * m[4] + y * m[5] + z * m[6] - len(x, y, z) * .3;
				if (high > 0) for (let a = 0; a < 3; a++) p[n + a] -= m[4 + a] * high;
				const front = -.3 - ((p[n] - p[top]) * m[8] + (p[n + 1] - p[top + 1]) * m[9] + (p[n + 2] - p[top + 2]) * m[10]);
				if (front > 0) for (let a = 0; a < 3; a++) p[n + a] += m[8 + a] * front;
				x = p[n] - p[top]; y = p[n + 1] - p[top + 1]; z = p[n + 2] - p[top + 2];
				const long = len(x, y, z);
				if (long > rope[k]) { const e = rope[k] / long; p[n] = p[top] + x * e; p[n + 1] = p[top + 1] + y * e; p[n + 2] = p[top + 2] + z * e; }
				if (p[n + 1] < floor) { p[n + 1] = floor; old[n] += (p[n] - old[n]) * .3; old[n + 2] += (p[n + 2] - old[n + 2]) * .3; }
			}
		}
	}
	return {
		p, reset,
		step(dt, torso, blocks, blow, floor, wave = FEEL.wave) {
			if (!last || len(torso[12] - last[12], torso[13] - last[13], torso[14] - last[14]) > 25) return reset(torso);
			left = Math.min(left + dt, 1 / 20);
			const ticks = Math.floor(left / STEP + 1e-6);
			if (!ticks) return;
			left -= ticks * STEP;
			const go = [0, 1, 2].map(a => (torso[12 + a] - last[12 + a]) * FEEL.follow / ticks);
			for (let k = 1; k <= ticks; k++) {
				for (let a = 0; a < 16; a++) M[a] = last[a] + (torso[a] - last[a]) * k / ticks;
				for (let n = SEWN * 3; n < COUNT * 3; n++) { p[n] += go[n % 3]; old[n] += go[n % 3]; }
				tick(M, blocks, blow, floor, wave);
			}
			last.set(torso);
		},
	};
}

// How the net is turned at a point, as a matrix.
const X = new THREE.Vector3(), Y = new THREE.Vector3(), Z = new THREE.Vector3();
function facing(p, n, out) {
	const i = n % COLS, j = Math.floor(n / COLS), k = n * 3, l = i > 0 ? k - 3 : k, r = i < COLS - 1 ? k + 3 : k, u = k - COLS * 3, d = j < ROWS - 1 ? k + COLS * 3 : k;
	Y.set(p[u] - p[d], p[u + 1] - p[d + 1], p[u + 2] - p[d + 2]).normalize();
	X.set(p[r] - p[l], p[r + 1] - p[l + 1], p[r + 2] - p[l + 2]);
	X.addScaledVector(Y, -X.dot(Y)).normalize();
	Z.crossVectors(X, Y);
	return out.makeBasis(X, Y, Z).setPosition(p[k], p[k + 1], p[k + 2]);
}

const HALF = { Torso: [1, 1, .5], RightArm: [.5, 1, .5], LeftArm: [.5, 1, .5], RightLeg: [.5, 1, .5], LeftLeg: [.5, 1, .5] };

// The mantle on a body. `quality`: simples (one hard piece, as it was), normal (as it is), detalhada (small folds too).
export async function mantle(url, color) {
	const file = await fetch(url).then(r => r.arrayBuffer()), head = new DataView(file), verts = head.getUint32(0, true), faces = head.getUint32(4, true), c = [8, 12, 16].map(o => head.getFloat32(o, true));
	let o = 20;
	const take = (T, n) => { const a = new T(file.slice(o, o + n * T.BYTES_PER_ELEMENT)); o += n * T.BYTES_PER_ELEMENT; return a; };
	const P = Float32Array.from(take(Int16Array, verts * 3), (v, k) => v / 32767 * 4 + c[k % 3]), N = Float32Array.from(take(Int8Array, verts * 3), v => v / 127), shade = take(Uint8Array, verts), bone = take(Uint8Array, verts * 4), weight = Float32Array.from(take(Uint8Array, verts * 4), v => v / 255), F = take(Uint16Array, faces * 3);
	const g = new THREE.BufferGeometry();
	g.setAttribute('position', new THREE.BufferAttribute(P, 3));
	g.setAttribute('normal', new THREE.BufferAttribute(N, 3));
	g.setAttribute('color', new THREE.BufferAttribute(Float32Array.from({ length: verts * 3 }, (_, k) => (shade[Math.floor(k / 3)] / 255) ** 1.6), 3));
	g.setAttribute('skinIndex', new THREE.BufferAttribute(bone, 4));
	g.setAttribute('skinWeight', new THREE.BufferAttribute(weight, 4));
	g.setIndex(new THREE.BufferAttribute(F, 1));
	const mesh = new THREE.SkinnedMesh(g, new THREE.MeshStandardMaterial({ color, roughness: .86, side: THREE.DoubleSide, vertexColors: true }));
	const bones = Array.from({ length: COUNT - SEWN + 1 }, () => new THREE.Bone());
	for (const b of bones) b.matrixWorldAutoUpdate = b.matrixAutoUpdate = false;
	mesh.bind(new THREE.Skeleton(bones, bones.map(() => new THREE.Matrix4())), new THREE.Matrix4());
	mesh.bindMode = 'detached';
	mesh.frustumCulled = false;
	mesh.castShadow = mesh.receiveShadow = true;
	const flat = REST.flat(), home = REST.map((_, n) => n < SEWN ? null : facing(flat, n, new THREE.Matrix4()).invert());
	const cape = makeCape(), shown = new Float64Array(COUNT * 3), m = new THREE.Matrix4();
	let time = 0, stiff = 0;
	return {
		mesh, reset: () => (stiff = 0, cape.reset(cape.last ?? new THREE.Matrix4().elements)),
		step(dt, parts, blow, floor, quality) {
			time += dt;
			const torso = parts.Torso, fine = quality === 'detalhada';
			cape.step(dt, torso.elements, Object.keys(HALF).map(k => [parts[k].elements, HALF[k]]), blow, floor, fine ? .7 : undefined);
			stiff = clamp(stiff + (quality === 'simples' ? dt : -dt) * 3.2, 0, 1); // it hardens, and lets go
			const k = stiff * stiff * (3 - 2 * stiff), e = torso.elements, p = cape.p;
			for (let n = 0; n < COUNT; n++) {
				const r = REST[n], j = Math.floor(n / COLS), row = Math.max(0, j - 1) / (ROWS - 2);
				const fold = fine ? .11 * row * Math.sin(time * 7.5 - j * 1.9 + (n % COLS) * 2.4) + .055 * row * Math.sin(time * 12.3 + j * 2.7 - (n % COLS) * 1.6) : 0;
				for (let a = 0; a < 3; a++) {
					const hard = e[a] * r[0] + e[4 + a] * r[1] + e[8 + a] * r[2] + e[12 + a];
					shown[n * 3 + a] = p[n * 3 + a] + (hard - p[n * 3 + a]) * k + e[8 + a] * fold;
				}
			}
			bones[0].matrixWorld.copy(torso);
			for (let n = SEWN; n < COUNT; n++) bones[n - SEWN + 1].matrixWorld.copy(facing(shown, n, m)).multiply(home[n]);
		},
	};
}
