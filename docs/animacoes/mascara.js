// The cloth of the Masked variant's mask, as code only: it never reads an animation. It is told where the head, the torso
// and the arms are and how the wind blows, and a small net of points (9 x 7) hung from the nose finds its own way; the
// model's own corners ride on the net. No drawing here, so the game can have the same sums (Luau). Lengths are studs,
// matrices are three.js columns, the face looks to -z of the head.

export const COLS = 9, ROWS = 7, PINNED = 2; // the first rows are the tight part, over the nose
export const TOP = .02; // above this height the mask is tight on the head and never moves
const D = Math.PI / 180, R = .65; // the mask goes round the head as a tube of this radius
const clamp = (x, a, b) => Math.min(b, Math.max(a, x)), len = (x, y, z) => Math.sqrt(x * x + y * y + z * z);
// The shape it hangs in, fitted to the model: round the head at the nose, nearly flat in front of the chest at the torn
// edge. u from -1 to 1 across, v = the row.
const plan = (u, v) => {
	const t = clamp((v - 1) / (ROWS - 2), 0, 1), k = Math.min(1, t * 1.25), a = u * (72 - 22 * t) * D;
	return [R * Math.sin(a) * (1 - k) + .5 * u * k, -R * Math.cos(a) * (1 - k) - (.665 - .1 * u * u) * k];
};
const height = (u, v) => v <= 1 ? TOP - .15 * v : -.13 + (-.92 + .27 * u * u) * (v - 1) / (ROWS - 2);
export const REST = [];
for (let j = 0; j < ROWS; j++) for (let i = 0; i < COLS; i++) {
	const u = (i / (COLS - 1)) * 2 - 1, [x, z] = plan(u, j);
	REST.push([x, height(u, j), z]);
}

export const FEEL = {
	gravity: 46,
	push: 2.6, // how much the air pushes the face of the cloth
	drag: .5, // and slides along it
	follow: .35, // share of the head's own movement the cloth gets for free
	calm: 2.4, // how fast a swing dies
	bend: .22, // how much a fold resists
	wave: .9, // ripples that run down to the torn edge when air passes
	flap: .85, // and how much the torn edge beats when the air holds the cloth against him
	lee: .6, // air that comes from behind the head reaches the cloth this much
	top: 48, // air faster than this (studs/s) pushes no harder
	shape: [0, 0, .05, .018, .008, .004, .002], // how much each row keeps the shape it was sewn in, per tick
};
const STEP = 1 / 120, ROUNDS = 5;
const HEAD = { r: .587 + .06, low: -.62, chin: -.46 }, SKIN = .09, EDGE = .1; // his head is a tube with the chin cut at 45 degrees (from -.38; the cloth goes round that corner, not through it)

export function makeMask() {
	const N = COLS * ROWS, FREE = COLS * PINNED, p = new Float64Array(N * 3), old = new Float64Array(N * 3), links = [];
	const gap = (a, b) => len(REST[a][0] - REST[b][0], REST[a][1] - REST[b][1], REST[a][2] - REST[b][2]), id = (i, j) => j * COLS + i;
	const tie = (a, b, k) => { if (b >= FREE) links.push({ a, b, k, d: gap(a, b), wa: a < FREE ? 0 : 1, wb: 1 }); };
	for (let j = 0; j < ROWS; j++) for (let i = 0; i < COLS; i++) {
		if (i + 1 < COLS) tie(id(i, j), id(i + 1, j), 1);
		if (j + 1 < ROWS) tie(id(i, j), id(i, j + 1), 1);
		if (i + 1 < COLS && j + 1 < ROWS) { tie(id(i, j), id(i + 1, j + 1), .5); tie(id(i + 1, j), id(i, j + 1), .5); }
		if (i + 2 < COLS) tie(id(i, j), id(i + 2, j), FEEL.bend);
		if (j + 2 < ROWS) tie(id(i, j), id(i, j + 2), FEEL.bend);
	}
	// how far down its column each point is: the cloth never gets longer than this
	const rope = REST.map((_, n) => { let s = 0; for (let k = n; k >= FREE; k -= COLS) s += gap(k, k - COLS); return s; });
	let last = null, left = 0, time = 0;
	const now = [0, 0, 0, 0].map(() => new Float64Array(16)), was = now.map(() => new Float64Array(16)), hands = [now[2], now[3]]; // head, torso, arms
	const W = [0, 0, 0], g = [0, 0, 0];
	const put = (m, r, o, k) => { for (let a = 0; a < 3; a++) o[k + a] = m[a] * r[0] + m[4 + a] * r[1] + m[8 + a] * r[2] + m[12 + a]; };
	// moves point n by (x, y, z) of the body m; what it slid along the body in this tick is mostly lost
	function shove(n, m, x, y, z, rub) {
		for (let a = 0; a < 3; a++) {
			p[n + a] += m[a] * x + m[4 + a] * y + m[8 + a] * z;
			old[n + a] += (p[n + a] - old[n + a]) * rub;
		}
	}
	const local = (m, n) => {
		const x = p[n] - m[12], y = p[n + 1] - m[13], z = p[n + 2] - m[14];
		for (let a = 0; a < 3; a++) g[a] = x * m[a * 4] + y * m[a * 4 + 1] + z * m[a * 4 + 2];
	};
	function face(n, m) {
		local(m, n);
		if (g[1] < HEAD.low || g[1] > .6) return;
		const r = len(g[0], 0, g[2]) || 1e-6, wall = HEAD.r - Math.max(0, HEAD.chin - g[1]);
		if (r < wall) { const e = Math.min(wall - r, .2) / r; shove(n, m, g[0] * e, 0, g[2] * e, .25); }
	}
	function chest(n, m) {
		local(m, n);
		if (Math.abs(g[0]) > 1 + SKIN || g[1] < -1 || g[1] > 1 + SKIN || g[2] > .5 || g[2] < -.5 - SKIN) return;
		const front = g[2] + .5 + SKIN, top = 1 + SKIN - g[1]; // it lies on the chest or on the shoulders
		if (front < EDGE && top < EDGE) { // round the collar, or the cloth would jump from one side of the edge to the other
			const z = EDGE - front, y = EDGE - top, d = Math.hypot(z, y), e = (EDGE - d) / d;
			if (e > 0) shove(n, m, 0, y * e, -z * e, .2);
		} else if (front < top + .3 && Math.abs(g[0]) < .7) shove(n, m, 0, 0, -Math.min(front, .2), .2);
		else shove(n, m, 0, Math.min(top, .2), 0, .2);
	}
	function arm(n, m) { // a hand that passes takes the cloth with it, gently
		local(m, n);
		const h = [.5 + SKIN, 1 + SKIN, .5 + SKIN];
		let best = 9, axis = 0;
		for (let a = 0; a < 3; a++) { const e = h[a] - Math.abs(g[a]); if (e <= 0) return; if (e < best) best = e, axis = a; }
		const e = Math.min(best, .035) * Math.sign(g[axis] || 1);
		shove(n, m, axis === 0 ? e : 0, axis === 1 ? e : 0, axis === 2 ? e : 0, .1);
	}

	function tick(m, torso, arms) {
		time += STEP;
		const keep = Math.exp(-FEEL.calm * STEP), G = FEEL.gravity * STEP * STEP;
		for (let j = PINNED; j < ROWS; j++) for (let i = 0; i < COLS; i++) {
			const n = id(i, j) * 3, l = id(Math.max(i - 1, 0), j) * 3, r = id(Math.min(i + 1, COLS - 1), j) * 3, u = id(i, j - 1) * 3, d = id(i, Math.min(j + 1, ROWS - 1)) * 3;
			const ax = p[r] - p[l], ay = p[r + 1] - p[l + 1], az = p[r + 2] - p[l + 2], bx = p[d] - p[u], by = p[d + 1] - p[u + 1], bz = p[d + 2] - p[u + 2];
			let nx = ay * bz - az * by, ny = az * bx - ax * bz, nz = ax * by - ay * bx;
			const nn = len(nx, ny, nz) || 1;
			nx /= nn; ny /= nn; nz /= nn;
			const vx = (p[n] - old[n]) * keep, vy = (p[n + 1] - old[n + 1]) * keep, vz = (p[n + 2] - old[n + 2]) * keep;
			let rx = W[0] - vx / STEP, ry = W[1] - vy / STEP, rz = W[2] - vz / STEP;
			// the head stands between the cloth and what blows from behind
			const back = -(rx * m[8] + ry * m[9] + rz * m[10]);
			if (back > 0) { const e = back * (1 - FEEL.lee); rx += m[8] * e; ry += m[9] * e; rz += m[10] * e; }
			const fast = len(rx, ry, rz), cut = Math.min(1, FEEL.top / (fast || 1));
			rx *= cut; ry *= cut; rz *= cut;
			const air = fast * cut, side = rx * nx + ry * ny + rz * nz, row = (j - 1) / (ROWS - 2);
			const ripple = (FEEL.wave * air * row + FEEL.flap * FEEL.push * Math.abs(side) * row * row) * (Math.sin(row * 5.5 - time * (5 + air * .3) + i * .8) + .45 * Math.sin(row * 3 - time * (8.3 + air * .41) - i * 1.7));
			const f = (FEEL.push * side * (1 + Math.abs(side) / 34) + ripple) * STEP * STEP, s = FEEL.drag * STEP * STEP;
			old[n] = p[n]; old[n + 1] = p[n + 1]; old[n + 2] = p[n + 2];
			p[n] += vx + nx * f + rx * s; p[n + 1] += vy + ny * f + ry * s - G; p[n + 2] += vz + nz * f + rz * s;
			const k = FEEL.shape[j], q = REST[id(i, j)];
			for (let a = 0; a < 3; a++) p[n + a] += (m[a] * q[0] + m[4 + a] * q[1] + m[8 + a] * q[2] + m[12 + a] - p[n + a]) * k;
		}
		for (let n = 0; n < FREE; n++) { for (let a = 0; a < 3; a++) old[n * 3 + a] = p[n * 3 + a]; put(m, REST[n], p, n * 3); }
		for (let round = 0; round < ROUNDS; round++) {
			for (const c of links) {
				const a = c.a * 3, b = c.b * 3, x = p[b] - p[a], y = p[b + 1] - p[a + 1], z = p[b + 2] - p[a + 2], d = len(x, y, z) || 1e-6;
				const e = ((d - c.d) / d) * c.k / (c.wa + c.wb);
				if (c.wa) { p[a] += x * e; p[a + 1] += y * e; p[a + 2] += z * e; }
				p[b] -= x * e; p[b + 1] -= y * e; p[b + 2] -= z * e;
			}
			for (let k = FREE; k < N; k++) {
				const n = k * 3, top = (COLS * (PINNED - 1) + (k % COLS)) * 3;
				if (k >= COLS * 4) for (const q of arms) arm(n, q); // not by the jaw: there it has no room between the two
				chest(n, torso);
				face(n, m);
				let x = p[n] - p[top], y = p[n + 1] - p[top + 1], z = p[n + 2] - p[top + 2];
				const over = x * m[4] + y * m[5] + z * m[6] + rope[k] * .12; // it may lift till it stands out in front, but never covers his eyes
				if (over > 0) { p[n] -= m[4] * over; p[n + 1] -= m[5] * over; p[n + 2] -= m[6] * over; x -= m[4] * over; y -= m[5] * over; z -= m[6] * over; }
				const now = len(x, y, z);
				if (now > rope[k]) { const e = rope[k] / now; p[n] = p[top] + x * e; p[n + 1] = p[top + 1] + y * e; p[n + 2] = p[top + 2] + z * e; }
			}
		}
	}

	function reset(bodies) {
		for (let n = 0; n < N; n++) put(bodies[0], REST[n], p, n * 3);
		old.set(p);
		bodies.forEach((m, k) => was[k].set(m));
		last = was[0];
	}
	return {
		points: p,
		// head, torso, arms: their matrices now. air: the wind there.
		step(dt, head, torso, arms, air) {
			const bodies = [head, torso, ...arms];
			if (!last || len(head[12] - last[12], head[13] - last[13], head[14] - last[14]) > 9) return reset(bodies); // born or teleported
			left = Math.min(left + dt, 1 / 20);
			const ticks = Math.floor(left / STEP);
			if (ticks === 0) return;
			left -= ticks * STEP;
			for (let a = 0; a < 3; a++) {
				W[a] = air[a];
				const e = (head[12 + a] - last[12 + a]) * FEEL.follow;
				for (let n = FREE; n < N; n++) { p[n * 3 + a] += e; old[n * 3 + a] += e; }
			}
			for (let k = 1; k <= ticks; k++) {
				// all of them on the way at the same time: a chest that is ahead of the head would kick the cloth every frame
				bodies.forEach((m, b) => { for (let a = 0; a < 16; a++) now[b][a] = was[b][a] + (m[a] - was[b][a]) * (k / ticks); });
				tick(now[0], now[1], arms.length ? hands : arms);
			}
			bodies.forEach((m, b) => was[b].set(m));
		},
	};
}

// The model's own corners on the net -----------------------------------------------------------------------------------
const spline = (t, o) => { const a = t * t, b = a * t; o[0] = -.5 * t + a - .5 * b; o[1] = 1 - 2.5 * a + 1.5 * b; o[2] = .5 * t + 2 * a - 1.5 * b; o[3] = -.5 * a + .5 * b; };
const slope = (t, o) => { const a = t * t; o[0] = -.5 + 2 * t - 1.5 * a; o[1] = -5 * t + 4.5 * a; o[2] = .5 + 4 * t - 4.5 * a; o[3] = -t + 1.5 * a; };
const A = [0, 0, 0, 0], B = [0, 0, 0, 0], dA = [0, 0, 0, 0], dB = [0, 0, 0, 0];

// Where (u, v) of the net is and how it is turned: [place, across, down, out] in f.
function surface(q, u, v, f) {
	const x = clamp(u, 0, COLS - 1.0001), y = clamp(v, 0, ROWS - 1.0001), i = Math.floor(x), j = Math.floor(y);
	spline(x - i, A); slope(x - i, dA); spline(y - j, B); slope(y - j, dB);
	f.fill(0);
	for (let b = 0; b < 4; b++) for (let a = 0; a < 4; a++) {
		const ci = i + a - 1, cj = j + b - 1; // past an edge the net goes on straight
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

// Sews the corners of the model (head space) to the net. Returns a function that writes them where the head and the net
// are now. At rest every corner is exactly where the model has it.
export function sew(points, normals) {
	const flat = new Float64Array(REST.flat()), f = new Float64Array(12), seams = [];
	for (let n = 0; n < points.length; n += 3) {
		const at = [points[n], points[n + 1], points[n + 2]], q = [normals[n], normals[n + 1], normals[n + 2]];
		if (at[1] >= TOP) { seams.push({ at, q }); continue; }
		const a = Math.atan2(at[0], -at[2]);
		let u = 0, v = 0;
		for (let k = 0; k < 12; k++) {
			let lo = -1, hi = 1; // the place across that is seen under the same angle from the middle of the head
			for (let i = 0; i < 24; i++) { u = (lo + hi) / 2; const [x, z] = plan(u, v); if (Math.atan2(x, -z) < a) lo = u; else hi = u; }
			v = at[1] > height(u, 1) ? (TOP - at[1]) / .15 : clamp(1 + (at[1] + .13) / (height(u, ROWS - 1) + .13) * (ROWS - 2), 1, ROWS - 1);
		}
		u = (u + 1) / 2 * (COLS - 1);
		surface(flat, u, v, f);
		const o = at.map((c, k) => c - f[k]), turn = r => [3, 6, 9].map(k => r[0] * f[k] + r[1] * f[k + 1] + r[2] * f[k + 2]);
		seams.push({ u, v, at: turn(o), q: turn(q) });
	}
	return (net, m, place, facing) => {
		seams.forEach((s, n) => {
			const at = n * 3, [x, y, z] = s.at, [a, b, c] = s.q;
			if (s.u === undefined) for (let k = 0; k < 3; k++) {
				place[at + k] = m[k] * x + m[4 + k] * y + m[8 + k] * z + m[12 + k];
				facing[at + k] = m[k] * a + m[4 + k] * b + m[8 + k] * c;
			} else {
				surface(net, s.u, s.v, f);
				for (let k = 0; k < 3; k++) {
					place[at + k] = f[k] + f[3 + k] * x + f[6 + k] * y + f[9 + k] * z;
					facing[at + k] = f[3 + k] * a + f[6 + k] * b + f[9 + k] * c;
				}
			}
		});
	};
}
