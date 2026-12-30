// A cape as the game moves it: the sums of Shared/Combat/CapeSim (same numbers, same steps) and the mesh with bones that goes to the
// game, moved the way the engine does it (one bone per loose point of the net, up to four per corner). `net` = the shape
// (sinister_net.js). Matrices are three.js columns; in the space of a torso the back is +z.
import * as THREE from './three.module.min.js';

const FEEL = { gravity: 40, push: 1.15, drag: .35, follow: .3, calm: 1.5, bend: .3, wave: .42, top: 60 }, STEP = 1 / 60, ROUNDS = 4;
const len = (x, y, z) => Math.sqrt(x * x + y * y + z * z);

export function wind(t, x, z, toward, force) {
	const dx = Math.sin(toward), dz = Math.cos(toward), along = (x * dx + z * dz) / 22, p = t * .9 - along;
	const gust = .5 + .5 * Math.sin(p) * Math.sin(p * .43 + 1.3) + .22 * Math.sin(p * 2.7 + .6), side = .3 * Math.sin(t * .61 - along * .7) + .12 * Math.sin(t * 1.9 + along);
	const f = force * (.45 + .75 * Math.max(gust, 0));
	return [(dx + dz * side) * f, f * .1 * Math.sin(t * 1.3 - along * 1.6), (dz - dx * side) * f];
}

export function makeCape({ COLS, ROWS, PINNED, SKIN = .2, REST }) {
	const N = COLS * ROWS, SEWN = COLS * PINNED, p = new Float64Array(N * 3), old = new Float64Array(N * 3), links = [], rope = [];
	const gap = (a, b) => len(REST[a][0] - REST[b][0], REST[a][1] - REST[b][1], REST[a][2] - REST[b][2]);
	const link = (a, b, k) => { const wa = a < SEWN ? 0 : 1, wb = b < SEWN ? 0 : 1; if (wa + wb) links.push([a * 3, b * 3, gap(a, b), k * wa / (wa + wb), k * wb / (wa + wb)]); };
	for (let j = 0; j < ROWS; j++) for (let i = 0; i < COLS; i++) {
		const n = j * COLS + i;
		if (i < COLS - 1) link(n, n + 1, 1);
		if (j < ROWS - 1) { link(n, n + COLS, 1); if (i < COLS - 1) link(n, n + COLS + 1, .5), link(n + 1, n + COLS, .5); }
		if (i < COLS - 2) link(n, n + 2, FEEL.bend);
		if (j < ROWS - 2) link(n, n + 2 * COLS, FEEL.bend);
		rope[n] = n < SEWN ? 0 : rope[n - COLS] + gap(n, n - COLS);
	}
	let last = null, was = [], left = 0, time = 0;
	const pin = (m, n) => { const r = REST[n]; for (let a = 0; a < 3; a++) p[n * 3 + a] = m[a] * r[0] + m[4 + a] * r[1] + m[8 + a] * r[2] + m[12 + a]; };
	function reset(torso) { for (let n = 0; n < N; n++) pin(torso, n); old.set(p); last = Float64Array.from(torso); was = []; left = 0; }
	function tick(m, blocks, blow, floor) {
		time += STEP;
		const keep = Math.exp(-FEEL.calm * STEP), sq = STEP * STEP;
		for (let j = PINNED; j < ROWS; j++) for (let i = 0; i < COLS; i++) {
			const c = j * COLS + i, n = c * 3, l = (i ? c - 1 : c) * 3, r = (i < COLS - 1 ? c + 1 : c) * 3, u = (c - COLS) * 3, d = (j < ROWS - 1 ? c + COLS : c) * 3;
			const ax = p[r] - p[l], ay = p[r + 1] - p[l + 1], az = p[r + 2] - p[l + 2], bx = p[d] - p[u], by = p[d + 1] - p[u + 1], bz = p[d + 2] - p[u + 2];
			let nx = ay * bz - az * by, ny = az * bx - ax * bz, nz = ax * by - ay * bx;
			const nn = len(nx, ny, nz) || 1; nx /= nn; ny /= nn; nz /= nn;
			const vx = (p[n] - old[n]) * keep, vy = (p[n + 1] - old[n + 1]) * keep, vz = (p[n + 2] - old[n + 2]) * keep;
			let rx = blow[0] - vx / STEP, ry = blow[1] - vy / STEP, rz = blow[2] - vz / STEP, speed = len(rx, ry, rz);
			if (speed > FEEL.top) { const k = FEEL.top / speed; rx *= k; ry *= k; rz *= k; speed = FEEL.top; }
			const face = rx * nx + ry * ny + rz * nz, row = j / (ROWS - 1), ripple = FEEL.wave * speed * row * Math.sin(row * 6.5 - time * (3.2 + speed * .16) + (i + 1) * .75);
			const f = (FEEL.push * face * (1 + Math.abs(face) / 34) + ripple) * sq, s = FEEL.drag * sq;
			old[n] = p[n]; old[n + 1] = p[n + 1]; old[n + 2] = p[n + 2];
			p[n] += vx + nx * f + rx * s; p[n + 1] += vy + ny * f + ry * s - FEEL.gravity * sq; p[n + 2] += vz + nz * f + rz * s;
		}
		for (let n = 0; n < SEWN; n++) { for (let a = 0; a < 3; a++) old[n * 3 + a] = p[n * 3 + a]; pin(m, n); }
		const bx = m[8], by = m[9], bz = m[10], inv = d => Math.abs(d) > 1e-3 ? 1 / d : 1e3;
		const walls = blocks.map(([b, h]) => [0, 1, 2].map(a => { const half = h[a] + SKIN, i = inv(bx * b[a * 4] + by * b[a * 4 + 1] + bz * b[a * 4 + 2]); return [b[a * 4], b[a * 4 + 1], b[a * 4 + 2], half, i, i > 0 ? half : -half, b[12 + a]]; }));
		for (let round = 1; round <= ROUNDS; round++) {
			for (const [a, b, rest, ka, kb] of links) {
				const x = p[b] - p[a], y = p[b + 1] - p[a + 1], z = p[b + 2] - p[a + 2], d = len(x, y, z), e = (d - rest) / (d + 1e-9);
				p[a] += x * e * ka; p[a + 1] += y * e * ka; p[a + 2] += z * e * ka; p[b] -= x * e * kb; p[b + 1] -= y * e * kb; p[b + 2] -= z * e * kb;
			}
			if (round % 2) continue;
			for (let c = SEWN; c < N; c++) {
				const n = c * 3, top = (SEWN - COLS + c % COLS) * 3;
				for (const w of walls) {
					const x = p[n] - w[0][6], y = p[n + 1] - w[1][6], z = p[n + 2] - w[2][6]; let move = .9, inside = true;
					for (const [ax, ay, az, half, i, e] of w) { const q = x * ax + y * ay + z * az; if (q >= half || q <= -half) { inside = false; break; } move = Math.min(move, (e - q) * i); }
					if (inside) { p[n] += bx * move; p[n + 1] += by * move; p[n + 2] += bz * move; for (let a = 0; a < 3; a++) old[n + a] += (p[n + a] - old[n + a]) * .2; }
				}
				let x = p[n] - p[top], y = p[n + 1] - p[top + 1], z = p[n + 2] - p[top + 2];
				const high = x * m[4] + y * m[5] + z * m[6] - len(x, y, z) * .3;
				if (high > 0) { p[n] -= m[4] * high; p[n + 1] -= m[5] * high; p[n + 2] -= m[6] * high; }
				const front = -.3 - (x * bx + y * by + z * bz);
				if (front > 0) { p[n] += bx * front; p[n + 1] += by * front; p[n + 2] += bz * front; }
				x = p[n] - p[top]; y = p[n + 1] - p[top + 1]; z = p[n + 2] - p[top + 2];
				const far = len(x, y, z);
				if (far > rope[c]) { const k = rope[c] / far; p[n] = p[top] + x * k; p[n + 1] = p[top + 1] + y * k; p[n + 2] = p[top + 2] + z * k; }
				if (p[n + 1] < floor) { p[n + 1] = floor; old[n] += (p[n] - old[n]) * .3; old[n + 2] += (p[n + 2] - old[n + 2]) * .3; }
			}
		}
	}
	const mix = (a, b, k) => a.map((v, n) => v + (b[n] - v) * k);
	return { points: p, reset, step(dt, torso, blocks, air, floor = -1e9) {
		if (!last || len(torso[12] - last[12], torso[13] - last[13], torso[14] - last[14]) > 25) return reset(torso);
		left = Math.min(left + dt, 1 / 20);
		const ticks = Math.floor(left / STEP + 1e-6);
		if (!ticks) return;
		left -= ticks * STEP;
		const go = [0, 1, 2].map(a => (torso[12 + a] - last[12 + a]) * FEEL.follow / ticks), from = Array.from(last), to = Array.from(torso);
		for (let k = 1; k <= ticks; k++) {
			for (let n = SEWN * 3; n < N * 3; n++) { p[n] += go[n % 3]; old[n] += go[n % 3]; }
			tick(mix(from, to, k / ticks), blocks.map(([b, h], i) => [was[i] ? mix(was[i], b, k / ticks) : b, h]), air, floor);
		}
		was = blocks.map(([b]) => Array.from(b)); last.set(torso);
	} };
}

// The mesh with its bones (tools/sinister_cape.py -> sinister_capa.bin), painted with the model's own picture.
export async function gameCape(url, paint, { COLS, ROWS, PINNED, REST }) {
	const FREE = COLS * PINNED, N = COLS * ROWS, d = new DataView(await fetch(url).then(r => r.arrayBuffer())), nv = d.getUint32(0, true), nf = d.getUint32(4, true), mid = [8, 12, 16].map(o => d.getFloat32(o, true));
	const p = 20, q = p + nv * 6, c = q + nv * 3, b = c + nv * 8, w = b + nv * 4, f = w + nv * 4;
	const at = new Float32Array(nv * 3), out = new Float32Array(nv * 3), uv = new Float32Array(nv * 2), bone = new Uint8Array(nv * 4), share = new Float32Array(nv * 4), index = new Uint16Array(nf * 3);
	for (let i = 0; i < nv * 3; i++) { at[i] = d.getInt16(p + i * 2, true) / 32767 * 3 + mid[i % 3]; out[i] = d.getInt8(q + i) / 127; }
	for (let i = 0; i < nv * 2; i++) uv[i] = d.getFloat32(c + i * 4, true);
	for (let i = 0; i < nv * 4; i++) { bone[i] = d.getUint8(b + i); share[i] = d.getUint8(w + i) / 255; }
	for (let i = 0; i < nf * 3; i++) index[i] = d.getUint16(f + i * 2, true);
	const g = new THREE.BufferGeometry();
	for (const [name, list, size] of [['position', at, 3], ['normal', out, 3], ['uv', uv, 2], ['skinIndex', bone, 4], ['skinWeight', share, 4]]) g.setAttribute(name, new THREE.BufferAttribute(list, size));
	g.setIndex(new THREE.BufferAttribute(index, 1));
	const bones = [new THREE.Bone()], home = [], flat = REST.flat(), one = new THREE.Matrix4(), v = [0, 1, 2, 3, 4].map(() => new THREE.Vector3());
	function turned(net, n, m) {
		const i = n % COLS, j = (n - i) / COLS, get = (k, to) => to.fromArray(net, k * 3), [x, y, z, a, e] = v;
		x.subVectors(get(i + 1 < COLS ? n + 1 : n, a), get(i ? n - 1 : n, e));
		y.subVectors(get(n - COLS, a), get(j + 1 < ROWS ? n + COLS : n, e)).normalize();
		x.addScaledVector(y, -x.dot(y)).normalize();
		return m.makeBasis(x, y, z.crossVectors(x, y)).setPosition(net[n * 3], net[n * 3 + 1], net[n * 3 + 2]);
	}
	for (let n = FREE; n < N; n++) { home.push(turned(flat, n, new THREE.Matrix4()).invert()); bones.push(new THREE.Bone()); }
	for (const o of bones) o.matrixAutoUpdate = o.matrixWorldAutoUpdate = false;
	const mesh = new THREE.SkinnedMesh(g, paint);
	mesh.bind(new THREE.Skeleton(bones, bones.map(() => new THREE.Matrix4())), one);
	mesh.bindMode = 'detached'; mesh.frustumCulled = false; mesh.castShadow = mesh.receiveShadow = true;
	return { mesh, pose(net, torso) {
		bones[0].matrixWorld.fromArray(torso);
		for (let n = FREE; n < N; n++) turned(net, n, bones[n - FREE + 1].matrixWorld).multiply(home[n - FREE]);
	} };
}
