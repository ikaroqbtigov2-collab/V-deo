// A street of the city for the pages of fights: shared by El Colorado's moves and by the fights in the air and on the ground.
import * as THREE from './three.module.min.js';
const V = (x, y, z) => new THREE.Vector3(x, y, z);

// The street: a road with its kerbs, a row of fronts on the left and at the end, an open square on the right -------------
export function street(scene) {
	const list = [], add = (x0, x1, y0, y1, z0, z1, c) => list.push([(x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2, x1 - x0, y1 - y0, z1 - z0, c]);
	let seed = 5;
	const rnd = () => (seed = seed * 16807 % 2147483647) / 2147483647;
	const NEAR = 90, FAR = -170;
	for (let z = NEAR; z > FAR; z -= 10) for (let x = -14; x < 14; x += 7) add(x, x + 7, -.5, 0, z - 10, z, [0x5d6163, 0x5a5e60, 0x606466][Math.floor(rnd() * 3)]);
	for (let z = NEAR - 4; z > FAR; z -= 20) add(-.2, .2, 0, .025, z - 9, z, 0xb4b1a6);
	for (const s of [-1, 1]) {
		for (let z = NEAR; z > FAR; z -= 4) {
			add(s > 0 ? 14 : -14.6, s > 0 ? 14.6 : -14, -.5, .62, z - 3.94, z, 0xa6a49b);
			for (let k = 0; k < (s > 0 ? 9 : 2); k++) { const x = 14.6 + k * 4; add(s > 0 ? x : -x - 3.94, s > 0 ? x + 3.94 : -x, -.5, .6, z - 3.94, z, [0x8e908b, 0x92948f, 0x8a8c87][Math.floor(rnd() * 3)]); }
		}
		add(s > 0 ? 14.6 : -23, s > 0 ? 51 : -14.6, -.5, .57, FAR, NEAR, 0x6d706c);
	}
	const front = (along, at, side, wide, floors, wall) => { // side: which way it looks (+x or +z)
		const put = (a0, a1, y0, y1, d0, d1, c) => side === 'x' ? add(at + Math.min(d0, d1), at + Math.max(d0, d1), y0, y1, along + a0, along + a1, c) : add(along + a0, along + a1, y0, y1, at + Math.min(d0, d1), at + Math.max(d0, d1), c);
		const high = floors * 12 + 3, cols = Math.round(wide / 7.5), w = wide / cols, trim = 0x9d9a90, low = new THREE.Color(wall).multiplyScalar(.72).getHex();
		put(0, wide - .3, 0, high, 0, -26, wall);
		put(-.3, wide, high, high + 1.4, .7, -26, trim); put(0, wide - .3, high - 1.2, high - .8, .35, 0, trim);
		put(0, wide - .3, .6, 2, .3, 0, low); put(0, wide - .3, 11.4, 12.4, .55, 0, trim);
		for (let c = 0; c < cols; c++) {
			const a = c * w + 1.5, b = (c + 1) * w - 1.8, m = (a + b) / 2;
			for (let f = 1; f < floors; f++) {
				const y = f * 12 + 3.6;
				put(a, b, y, y + 5.8, .05, 0, rnd() < .18 ? 0x8b8a78 : 0x39444a);
				put(a - .35, b + .35, y - .55, y, .55, 0, trim); put(a - .35, b + .35, y + 5.8, y + 6.3, .35, 0, trim);
				put(m - .1, m + .1, y, y + 5.8, .2, 0, 0x6d6b64); put(a, b, y + 3.7, y + 3.9, .2, 0, 0x6d6b64);
			}
			if (c % 3 === 1) { put(m - 1.9, m + 1.9, .6, 9.6, .22, 0, 0x4a3b30); put(m - 1.5, m + 1.5, 5, 8.8, .3, 0, 0x5b4a3c); put(m - 1.5, m + 1.5, 1.4, 4.4, .3, 0, 0x5b4a3c); }
			else { put(a, b, 2.4, 9, .05, 0, 0x333d42); for (let q = 0; q < 6; q++) put(a - .4, b + .4, 9.9 - q * .3, 10.3 - q * .3, q * .5 + .5, q * .5, [0x6a4640, 0x4c5a50, 0x505a66][Math.floor((along + 900) / 30) % 3]); }
		}
	};
	const WALLS = [0x9a9288, 0x877a6e, 0x858c8c, 0x978776, 0x7d837d, 0xa29a90];
	for (let z = NEAR, i = 0; z > FAR; i++) { const w = [30, 37.5, 30, 45][i % 4]; z -= w; front(z, -23, 'x', w, 4 + Math.floor(rnd() * 5), WALLS[i % 6]); }
	for (let x = -30, i = 0; x < 120; i++) { const w = [37.5, 30, 45][i % 3]; front(x, -172, 'z', w, 5 + Math.floor(rnd() * 5), WALLS[(i + 2) % 6]); x += w; }
	for (let x = -40, i = 0; x < 120; i++) { const w = [30, 45, 37.5][i % 3]; const n = list.length; front(x, -92, 'z', w, 5 + Math.floor(rnd() * 4), WALLS[(i + 1) % 6]); for (const o of list.slice(n)) o[2] = -o[2]; x += w; }
	for (let z = NEAR, i = 0; z > FAR; i++) { const w = [37.5, 30, 45][i % 3]; z -= w; front(z, 118, 'x', w, 4 + Math.floor(rnd() * 5), WALLS[(i + 4) % 6]); }
	for (let z = 60; z > FAR; z -= 40) { // lamp posts
		const x = -15.8;
		add(x - .5, x + .5, .6, 2, z - .5, z + .5, 0x42474a); add(x - .22, x + .22, 2, 15.4, z - .22, z + .22, 0x4b5053);
		add(x - .2, x + 4.4, 15.2, 15.6, z - .2, z + .2, 0x4b5053); add(x + 2.4, x + 4.8, 14.9, 15.25, z - .5, z + .5, 0x35393b); add(x + 2.6, x + 4.6, 14.8, 14.92, z - .35, z + .35, 0xd9d3c0);
	}
	for (const [x, z] of [[-19, 26], [-19, -14], [-19, -54], [-19, -94], [21, -62], [21, -88], [21, -114], [21, -140], [60, -30], [64, 0], [58, -64]]) { add(x - 2.4, x + 2.4, .5, .72, z - 2.4, z + 2.4, 0x5a5046); add(x - .45, x + .45, .7, 7, z - .45, z + .45, 0x5c4b3d); for (let q = 0; q < 13; q++) { const a = q * 2.4, r = 1.1 + (q % 4) * .75, h = 7.4 + (q % 5) * 1.2, s = 1.5 + rnd() * 1.5; add(x + Math.cos(a) * r - s, x + Math.cos(a) * r + s, h - s * .7, h + s * .7, z + Math.sin(a) * r - s, z + Math.sin(a) * r + s, [0x56694a, 0x4d6043, 0x617353][q % 3]); } }
	const mesh = new THREE.InstancedMesh(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshStandardMaterial({ roughness: .95 }), list.length), m = new THREE.Matrix4(), q = new THREE.Quaternion(), c = new THREE.Color();
	list.forEach(([x, y, z, sx, sy, sz, hex], i) => { mesh.setMatrixAt(i, m.compose(V(x, y, z), q, V(sx, sy, sz))); mesh.setColorAt(i, c.set(hex)); });
	mesh.castShadow = mesh.receiveShadow = true;
	mesh.frustumCulled = false;
	scene.add(mesh);
}
