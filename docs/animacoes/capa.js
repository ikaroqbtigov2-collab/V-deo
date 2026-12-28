// The cape, as code only: it never reads an animation. It is told where the body is, how it moved and how the wind blows,
// and a small net of points (7 x 8) hung from the shoulders finds its own way. No drawing here, so the game can have the
// same sums (Luau). Lengths are studs, matrices are three.js columns, the back of a body is +z of its torso.

export const COLS = 7, ROWS = 8, PINNED = 2; // the first rows are sewn under the collar
// how the cape of the game's model hangs at rest, row by row: height, half width, depth in the middle, depth at the edge
const SHAPE = [[.55, .95, .7, .68], [.15, 1.02, .73, .68], [-.3, 1.13, .8, .68], [-.8, 1.28, .86, .68], [-1.3, 1.42, .93, .7], [-1.8, 1.56, 1.02, .72], [-2.3, 1.78, 1.18, .72], [-2.8, 1.95, 1.38, .68]];
export const REST = [];
for (const [y, w, mid, edge] of SHAPE) for (let i = 0; i < COLS; i++) {
	const u = (i / (COLS - 1)) * 2 - 1;
	REST.push([u * w, y, mid + (edge - mid) * u * u]);
}

export const FEEL = {
	gravity: 40, // heavy cloth: falls soon, no floating
	push: 1.15, // how much the air pushes the face of the cloth
	drag: .35, // and slides along it
	follow: .3, // share of the body's own movement the cloth gets for free (less whip on a dash)
	calm: 1.5, // how fast a swing dies
	bend: .34, // how much a fold resists
	wave: .42, // ripples that run down the cloth when air passes
	top: 60, // air faster than this (studs/s) pushes no harder
};
const STEP = 1 / 120, ROUNDS = 5, SKIN = .1;

const len = (x, y, z) => Math.sqrt(x * x + y * y + z * z);
const clamp = (x, a, b) => Math.min(b, Math.max(a, x));

// Wind at a place: a steady part and gusts that travel with it. `from` = the way it blows to, in radians about y (0 = +z).
export function wind(t, x, z, toward, force, out = [0, 0, 0]) {
	const dx = Math.sin(toward), dz = Math.cos(toward), along = (x * dx + z * dz) / 22;
	const p = t * .9 - along;
	const gust = .5 + .5 * Math.sin(p) * Math.sin(p * .43 + 1.3) + .22 * Math.sin(p * 2.7 + .6);
	const side = .3 * Math.sin(t * .61 - along * .7) + .12 * Math.sin(t * 1.9 + along);
	const f = force * (.45 + .75 * Math.max(gust, 0));
	out[0] = (dx + dz * side) * f;
	out[1] = f * .1 * Math.sin(t * 1.3 - along * 1.6);
	out[2] = (dz - dx * side) * f;
	return out;
}

export function makeCape() {
	const N = COLS * ROWS, p = new Float64Array(N * 3), old = new Float64Array(N * 3), links = [];
	const gap = (a, b) => len(REST[a][0] - REST[b][0], REST[a][1] - REST[b][1], REST[a][2] - REST[b][2]);
	const id = (i, j) => j * COLS + i;
	for (let j = 0; j < ROWS; j++) for (let i = 0; i < COLS; i++) {
		if (i + 1 < COLS) links.push([id(i, j), id(i + 1, j), 1]);
		if (j + 1 < ROWS) links.push([id(i, j), id(i, j + 1), 1]);
		if (i + 1 < COLS && j + 1 < ROWS) links.push([id(i, j), id(i + 1, j + 1), .5], [id(i + 1, j), id(i, j + 1), .5]);
		if (i + 2 < COLS) links.push([id(i, j), id(i + 2, j), FEEL.bend]);
		if (j + 2 < ROWS) links.push([id(i, j), id(i, j + 2), FEEL.bend]);
	}
	const net = links.filter(l => l[1] >= COLS * PINNED || l[0] >= COLS * PINNED).map(([a, b, k]) => ({ a, b, k, d: gap(a, b), wa: a < COLS * PINNED ? 0 : 1, wb: b < COLS * PINNED ? 0 : 1 }));
	// how far down its column each point is: the cloth never gets longer than this
	const rope = REST.map((_, n) => { let s = 0; for (let k = n; k >= COLS * PINNED; k -= COLS) s += gap(k, k - COLS); return s; });
	let last = null, left = 0, time = 0, W = [0, 0, 0];
	const M = new Float64Array(16);

	const put = (m, r, o, k) => { for (let a = 0; a < 3; a++) o[k + a] = m[a] * r[0] + m[4 + a] * r[1] + m[8 + a] * r[2] + m[12 + a]; };
	function reset(torso) {
		for (let n = 0; n < N; n++) put(torso, REST[n], p, n * 3);
		old.set(p);
		last = Float64Array.from(torso);
	}

	// pushes a point out of a block (centre and turn in m, half sizes h), towards the back of the body
	function out(n, m, h, bx, by, bz) {
		const x = p[n] - m[12], y = p[n + 1] - m[13], z = p[n + 2] - m[14];
		let best = 1e9;
		for (let a = 0; a < 3; a++) {
			const q = x * m[a * 4] + y * m[a * 4 + 1] + z * m[a * 4 + 2], half = h[a] + SKIN;
			if (q > half || q < -half) return;
			const d = bx * m[a * 4] + by * m[a * 4 + 1] + bz * m[a * 4 + 2];
			if (Math.abs(d) > 1e-3) best = Math.min(best, ((d > 0 ? half : -half) - q) / d);
		}
		best = Math.min(best, .5);
		p[n] += bx * best; p[n + 1] += by * best; p[n + 2] += bz * best;
		// cloth on the body drags instead of sliding
		for (let a = 0; a < 3; a++) old[n + a] += (p[n + a] - old[n + a]) * .12;
	}

	function tick(m, blocks, blow, floor) {
		time += STEP;
		const G = FEEL.gravity * STEP * STEP, keep = Math.exp(-FEEL.calm * STEP);
		for (let j = PINNED; j < ROWS; j++) for (let i = 0; i < COLS; i++) {
			const n = id(i, j) * 3, l = id(Math.max(i - 1, 0), j) * 3, r = id(Math.min(i + 1, COLS - 1), j) * 3, u = id(i, j - 1) * 3, d = id(i, Math.min(j + 1, ROWS - 1)) * 3;
			// which way the cloth faces here
			const ax = p[r] - p[l], ay = p[r + 1] - p[l + 1], az = p[r + 2] - p[l + 2], bx = p[d] - p[u], by = p[d + 1] - p[u + 1], bz = p[d + 2] - p[u + 2];
			let nx = ay * bz - az * by, ny = az * bx - ax * bz, nz = ax * by - ay * bx;
			const nn = len(nx, ny, nz) || 1;
			nx /= nn; ny /= nn; nz /= nn;
			const vx = (p[n] - old[n]) * keep, vy = (p[n + 1] - old[n + 1]) * keep, vz = (p[n + 2] - old[n + 2]) * keep;
			let rx = blow[0] - vx / STEP, ry = blow[1] - vy / STEP, rz = blow[2] - vz / STEP;
			const fast = len(rx, ry, rz), cut = Math.min(1, FEEL.top / (fast || 1));
			rx *= cut; ry *= cut; rz *= cut;
			const air = fast * cut, face = rx * nx + ry * ny + rz * nz;
			const row = j / (ROWS - 1), ripple = FEEL.wave * air * row * Math.sin(row * 6.5 - time * (3.2 + air * .16) + i * .5);
			const f = (FEEL.push * face * (1 + Math.abs(face) / 34) + ripple) * STEP * STEP, s = FEEL.drag * STEP * STEP;
			old[n] = p[n]; old[n + 1] = p[n + 1]; old[n + 2] = p[n + 2];
			p[n] += vx + nx * f + rx * s; p[n + 1] += vy + ny * f + ry * s - G; p[n + 2] += vz + nz * f + rz * s;
		}
		for (let n = 0; n < COLS * PINNED; n++) {
			for (let a = 0; a < 3; a++) old[n * 3 + a] = p[n * 3 + a];
			put(m, REST[n], p, n * 3);
		}
		for (let round = 0; round < ROUNDS; round++) {
			for (const c of net) {
				const a = c.a * 3, b = c.b * 3, x = p[b] - p[a], y = p[b + 1] - p[a + 1], z = p[b + 2] - p[a + 2], d = len(x, y, z) || 1e-6;
				const e = ((d - c.d) / d) * c.k / (c.wa + c.wb);
				if (c.wa) { p[a] += x * e; p[a + 1] += y * e; p[a + 2] += z * e; }
				if (c.wb) { p[b] -= x * e; p[b + 1] -= y * e; p[b + 2] -= z * e; }
			}
			for (let k = COLS * PINNED; k < N; k++) {
				const n = k * 3, top = (COLS * (PINNED - 1) + (k % COLS)) * 3;
				for (const [bm, h] of blocks) out(n, bm, h, m[8], m[9], m[10]);
				let x = p[n] - p[top], y = p[n + 1] - p[top + 1], z = p[n + 2] - p[top + 2];
				const d = len(x, y, z);
				// in the body's own directions: it stays behind, and never turns over the head
				let ly = x * m[4] + y * m[5] + z * m[6], lz = x * m[8] + y * m[9] + z * m[10];
				const up = ly - d * .3, front = -.3 - lz;
				if (up > 0) { p[n] -= m[4] * up; p[n + 1] -= m[5] * up; p[n + 2] -= m[6] * up; }
				if (front > 0) { p[n] += m[8] * front; p[n + 1] += m[9] * front; p[n + 2] += m[10] * front; }
				x = p[n] - p[top]; y = p[n + 1] - p[top + 1]; z = p[n + 2] - p[top + 2];
				const now = len(x, y, z);
				if (now > rope[k]) { const e = rope[k] / now; p[n] = p[top] + x * e; p[n + 1] = p[top + 1] + y * e; p[n + 2] = p[top + 2] + z * e; }
				if (p[n + 1] < floor + .04) { p[n + 1] = floor + .04; old[n] += (p[n] - old[n]) * .3; old[n + 2] += (p[n + 2] - old[n + 2]) * .3; }
			}
		}
	}

	return {
		points: p, reset,
		// torso: its matrix now. blocks: [matrix, half sizes] of what the cloth must not cross. air: the wind at the body.
		step(dt, torso, blocks, air, floor = -1e9) {
			if (!last || len(torso[12] - last[12], torso[13] - last[13], torso[14] - last[14]) > 9) return reset(torso); // born or teleported
			left = Math.min(left + dt, 1 / 20);
			const ticks = Math.floor(left / STEP);
			if (ticks === 0) return;
			left -= ticks * STEP;
			W[0] = air[0]; W[1] = air[1]; W[2] = air[2];
			const mx = (torso[12] - last[12]) * FEEL.follow / ticks, my = (torso[13] - last[13]) * FEEL.follow / ticks, mz = (torso[14] - last[14]) * FEEL.follow / ticks;
			for (let k = 1; k <= ticks; k++) {
				for (let a = 0; a < 16; a++) M[a] = last[a] + (torso[a] - last[a]) * (k / ticks);
				for (let n = COLS * PINNED; n < N; n++) { p[n * 3] += mx; p[n * 3 + 1] += my; p[n * 3 + 2] += mz; old[n * 3] += mx; old[n * 3 + 1] += my; old[n * 3 + 2] += mz; }
				tick(M, blocks, W, floor);
			}
			last.set(torso);
		},
	};
}

// The model's own cape on the net ------------------------------------------------------------------------------
const spline = (t, o) => { const a = t * t, b = a * t; o[0] = -.5 * t + a - .5 * b; o[1] = 1 - 2.5 * a + 1.5 * b; o[2] = .5 * t + 2 * a - 1.5 * b; o[3] = -.5 * a + .5 * b; };
const slope = (t, o) => { const a = t * t; o[0] = -.5 + 2 * t - 1.5 * a; o[1] = -5 * t + 4.5 * a; o[2] = .5 + 4 * t - 4.5 * a; o[3] = -t + 1.5 * a; };
const A = [0, 0, 0, 0], B = [0, 0, 0, 0], dA = [0, 0, 0, 0], dB = [0, 0, 0, 0];

// Where (u, v) of the net is and how it is turned: [place, across, down, out] in f.
function surface(q, u, v, f) {
	const x = clamp(u, 0, COLS - 1.0001), y = clamp(v, 0, ROWS - 1.0001), i = Math.floor(x), j = Math.floor(y);
	spline(x - i, A); slope(x - i, dA); spline(y - j, B); slope(y - j, dB);
	f.fill(0);
	for (let b = 0; b < 4; b++) for (let a = 0; a < 4; a++) {
		// past an edge the net goes on straight
		let ci = i + a - 1, cj = j + b - 1, wi = 1;
		const i0 = clamp(ci, 0, COLS - 1), j0 = clamp(cj, 0, ROWS - 1), i1 = clamp(2 * i0 - ci, 0, COLS - 1), j1 = clamp(2 * j0 - cj, 0, ROWS - 1);
		const n = (j0 * COLS + i0) * 3, m = (j1 * COLS + i1) * 3, out = ci !== i0 || cj !== j0;
		for (let k = 0; k < 3; k++) {
			const s = out ? 2 * q[n + k] - q[m + k] : q[n + k];
			f[k] += s * A[a] * B[b]; f[3 + k] += s * dA[a] * B[b]; f[6 + k] += s * A[a] * dB[b];
		}
	}
	let [ax, ay, az, bx, by, bz] = [f[3], f[4], f[5], f[6], f[7], f[8]], l = len(ax, ay, az) || 1;
	ax /= l; ay /= l; az /= l;
	let nx = ay * bz - az * by, ny = az * bx - ax * bz, nz = ax * by - ay * bx;
	l = len(nx, ny, nz) || 1; nx /= l; ny /= l; nz /= l;
	f[3] = ax; f[4] = ay; f[5] = az; f[9] = nx; f[10] = ny; f[11] = nz;
	f[6] = ny * az - nz * ay; f[7] = nz * ax - nx * az; f[8] = nx * ay - ny * ax;
}

// Sews points of the model (torso space) to the net. Returns a function that writes them where the net is now.
export function sew(points, normals) {
	const flat = new Float64Array(REST.flat()), f = new Float64Array(12), seams = [];
	for (let n = 0; n < points.length; n += 3) {
		const x = points[n], y = points[n + 1], z = points[n + 2];
		let v = 0;
		while (v < ROWS - 1 && SHAPE[v + 1][0] > y) v++;
		const nx = Math.min(v + 1, ROWS - 1), s = nx === v ? 0 : clamp((SHAPE[v][0] - y) / (SHAPE[v][0] - SHAPE[nx][0]), 0, 1), w = SHAPE[v][1] + (SHAPE[nx][1] - SHAPE[v][1]) * s;
		const u = (clamp(x / w, -1, 1) + 1) / 2 * (COLS - 1);
		surface(flat, u, v + s, f);
		const o = [x - f[0], y - f[1], z - f[2]], q = [normals[n], normals[n + 1], normals[n + 2]], turn = r => [3, 6, 9].map(k => r[0] * f[k] + r[1] * f[k + 1] + r[2] * f[k + 2]);
		seams.push([u, v + s, ...turn(o), ...turn(q)]);
	}
	return (net, place, facing) => {
		for (let n = 0; n < seams.length; n++) {
			const s = seams[n], at = n * 3;
			surface(net, s[0], s[1], f);
			for (let k = 0; k < 3; k++) {
				place[at + k] = f[k] + f[3 + k] * s[2] + f[6 + k] * s[3] + f[9 + k] * s[4];
				facing[at + k] = f[3 + k] * s[5] + f[6 + k] * s[6] + f[9 + k] * s[7];
			}
		}
	};
}
