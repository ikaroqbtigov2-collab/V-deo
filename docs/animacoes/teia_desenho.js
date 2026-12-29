// What a web looks like: three thin twisted threads, matte, the colour of raw cotton. No light of its own, no rings.
// Everything is a strip turned to the camera, rebuilt every frame from the age it is given, so a timeline can go back.
import * as THREE from './three.module.min.js';
const V = (x = 0, y = 0, z = 0) => new THREE.Vector3(x, y, z), clamp = (x, a, b) => Math.min(b, Math.max(a, x)), MOST = 26000;
const PALE = [.80, .79, .75], DARK = [.47, .47, .46];
const rand = seed => { let s = (Math.floor(seed * 9301) + 49297) % 233280 || 7; s = s * 16807 % 2147483647; return (a = 0, b = 1) => { s = s * 16807 % 2147483647; return a + (b - a) * (s / 2147483647); }; };

export function webs(scene) {
	const pos = new Float32Array(MOST * 3), col = new Float32Array(MOST * 3), idx = new Uint32Array(MOST * 3), g = new THREE.BufferGeometry();
	g.setAttribute('position', new THREE.BufferAttribute(pos, 3).setUsage(THREE.DynamicDrawUsage)); g.setAttribute('color', new THREE.BufferAttribute(col, 3).setUsage(THREE.DynamicDrawUsage)); g.setIndex(new THREE.BufferAttribute(idx, 1).setUsage(THREE.DynamicDrawUsage));
	const mesh = new THREE.Mesh(g, new THREE.MeshBasicMaterial({ vertexColors: true, side: THREE.DoubleSide }));
	mesh.frustumCulled = false; scene.add(mesh);
	let n = 0, m = 0; const eye = V(), a = V(), b = V(), c = V();
	// a thread through the points: `wide` studs, never thinner than about a pixel and a half on the screen
	function thread(pts, wide, tint = PALE, shade = DARK) {
		if (pts.length < 2 || n + pts.length * 3 > MOST) return;
		const from = n;
		pts.forEach((p, i) => {
			a.subVectors(pts[Math.min(i + 1, pts.length - 1)], pts[Math.max(i - 1, 0)]); b.subVectors(eye, p); const far = b.length();
			c.crossVectors(a, b); if (c.lengthSq() < 1e-9) c.set(1, 0, 0); c.normalize(); if (c.y < 0) c.negate();
			const w = Math.max(wide, far * .0014) / 2, thin = Math.min(1, wide / (far * .0014)) * .35 + .65;
			for (const [k, t] of [[1, tint], [.1, tint], [-1, shade]]) { const o = n * 3; pos[o] = p.x + c.x * w * k; pos[o + 1] = p.y + c.y * w * k; pos[o + 2] = p.z + c.z * w * k; for (let q = 0; q < 3; q++) col[o + q] = t[q] * thin; n++; }
			if (i) { const o = from + (i - 1) * 3; for (const [x, y, z] of [[0, 1, 3], [1, 4, 3], [1, 2, 4], [2, 5, 4]]) { idx[m++] = o + x; idx[m++] = o + y; idx[m++] = o + z; } }
		});
	}
	const self = {
		mesh, thread,
		begin(camera) { n = m = 0; eye.setFromMatrixPosition(camera.matrixWorld); },
		end() { g.setDrawRange(0, m); for (const k of ['position', 'color']) g.attributes[k].needsUpdate = true; g.index.needsUpdate = true; mesh.visible = m > 0; },
		// from the hand to where it sticks. age in s: it flies out first. slack 0..1: how much it hangs. gone 0..1: let go, it falls away from the hand.
		line(from, to, { age = 9, slack = 0, gone = 0, seed = 1, wide = .075, speed = 420 } = {}) {
			const far = from.distanceTo(to), out = clamp(age * speed / Math.max(far, 1), 0, 1), end = V().lerpVectors(from, to, out), start = gone ? V().lerpVectors(from, to, gone * .75) : from, d = V().subVectors(end, start), L = d.length();
			if (L < .1 || gone >= 1) return;
			d.normalize(); const u = V().crossVectors(d, Math.abs(d.y) > .95 ? V(1, 0, 0) : V(0, 1, 0)).normalize(), v = V().crossVectors(u, d), N = clamp(Math.round(L / 2.4), 14, 40), whip = Math.exp(-age * 9) * Math.min(1.6, L * .05), r = rand(seed);
			for (let k = 0; k < 3; k++) {
				const pts = [], ph = k * 2.094 + r(0, 1), turns = L / 7;
				for (let i = 0; i <= N; i++) {
					const t = i / N, belly = Math.sin(Math.PI * t), p = V().lerpVectors(start, end, t), ang = ph + t * turns * 6.283, w = .055 + .06 * belly;
					p.addScaledVector(u, Math.cos(ang) * w + Math.sin(t * 9 - age * 40) * whip * belly).addScaledVector(v, Math.sin(ang) * w + Math.cos(t * 7 - age * 33 + 1) * whip * belly);
					p.y -= belly * (slack * L * .16 + gone * Math.min(5, L * .35) * (1 - t));
					pts.push(p);
				}
				thread(pts, wide * (k ? .8 : 1));
			}
			// a few loose ends near the wrist
			for (let i = 0; i < 3 && !gone; i++) { const q = r(.5, 1.6), p = V().copy(start).addScaledVector(d, q), e = V().copy(p).addScaledVector(d, r(.4, .9)).addScaledVector(u, r(-.22, .22)).addScaledVector(v, r(-.25, .1)); thread([p, V().lerpVectors(p, e, .5).addScaledVector(v, -.04), e], wide * .5); }
		},
		// where it sticks: threads run out over the surface, a few cross from one to the next
		splat(at, normal, { size = 1, age = 9, seed = 3 } = {}) {
			const k = 1 - Math.exp(-age * 22); if (age <= 0) return;
			const u = V().crossVectors(normal, Math.abs(normal.y) > .9 ? V(1, 0, 0) : V(0, 1, 0)).normalize(), v = V().crossVectors(normal, u), r = rand(seed), arms = [];
			for (let i = 0; i < 8; i++) arms.push([i / 8 * 6.283 + r(-.3, .3), r(.55, 1.3) * size * k]);
			const spot = (ang, far) => V().copy(at).addScaledVector(u, Math.cos(ang) * far).addScaledVector(v, Math.sin(ang) * far).addScaledVector(normal, .05 + .12 * size * Math.max(0, 1 - far / (.5 * size)));
			for (const [ang, far] of arms) thread([spot(ang, 0), spot(ang + .05, far * .5), spot(ang, far)], .07);
			for (let i = 0; i < 8; i++) { const [p, q] = [arms[i], arms[(i + 1) % 8]], turn = q[0] < p[0] ? q[0] + 6.283 : q[0]; for (const w of i % 3 ? [.42] : [.38, .7]) thread([spot(p[0], p[1] * w), spot((p[0] + turn) / 2, Math.min(p[1], q[1]) * w * .82), spot(q[0], q[1] * w)], .05); }
		},
		// bands round a body: m = the torso's matrix, how 0..1 of `bands` of them. They follow the block of the chest and the arms.
		wrap(m4, how, { bands = 12, seed = 5, top = .85, low = -1.05, x = 2.06, z = .6, legs = false } = {}) {
			const r = rand(seed), q = how * bands;
			for (let i = 0; i < Math.min(bands, Math.ceil(q)); i++) {
				const t = bands > 1 ? (i * 5 % bands) / (bands - 1) : .5, y = top + (low - top) * t + r(-.05, .05), tip = r(-.32, .32), part = clamp(q - i, 0, 1), sx = legs ? 1.06 : x + r(0, .04), sz = z + r(0, .06), from = r(0, 4);
				for (let k = 0; k < 4; k++) {
					const pts = [], dy = (k - 1.5) * .075 + r(-.02, .02), N = 28;
					for (let j = 0; j <= N * part; j++) {
						const e = (from + j / N * 4) % 4, s = Math.floor(e), f = e - s, [px, pz] = s === 0 ? [-1 + 2 * f, -1] : s === 1 ? [1, -1 + 2 * f] : s === 2 ? [1 - 2 * f, 1] : [-1, 1 - 2 * f];
						const round = .94 + .06 * Math.min(1, 4 * Math.min(f, 1 - f)) ** .5; pts.push(V(px * sx * round, y + dy + tip * px, pz * sz * round).applyMatrix4(m4));
					}
					thread(pts, .085);
				}
			}
		},
		// the head knows first: a few short shaky strokes over it, gone in a third of a second
		sense(head, age) {
			if (age < 0 || age > .42) return;
			const u = V().subVectors(eye, head).setY(0).normalize(), side = V(u.z, 0, -u.x), k = Math.min(1, age / .07), left = 1 - clamp((age - .2) / .22, 0, 1);
			for (let i = 0; i < 7; i++) { // long loose waves close to the skull, each with its own length; they shorten where they stand
				const ang = (i - 3) * .4, pts = [], tall = [.34, .5, .62, .7, .6, .52, .36][i] * k * left, near = .82 + .05 * Math.abs(i - 3);
				for (let j = 0; j <= 12; j++) { const t = j / 12, far = near + t * tall, w = Math.sin(t * 7.5 + i * 2.2 - age * 30) * .06 * Math.sin(Math.PI * Math.min(1, t * 1.4 + .1)); pts.push(V().copy(head).addScaledVector(side, Math.sin(ang) * far + Math.cos(ang) * w).add(V(0, Math.cos(ang) * far - Math.sin(ang) * w, 0))); }
				if (left > .22) thread(pts, .06, [.93, .92, .88], [.62, .62, .6]);
			}
		},
	};
	return self;
}
