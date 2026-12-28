// The avenue behind the dummy, in the game's own measures: road 28 studs, sidewalks 6, a crossing every 250. Its pieces
// are the models of the game, the full one and the light one, so "how far the detail goes" is shown by the real thing.
// Night light is baked in the colours (no lamps to pay for): `full` and `reach` only say how many of each are drawn.
import * as THREE from './three.module.min.js';
import * as cars from './pecas/veiculos.js';
import * as street from './pecas/rua.js';
import * as far from './pecas/longe.js';

export const SIZE = { detail: [20, 160], draw: [300, 1500] };
const START = 12.6, END = 1500, POST = 40; // where the road begins, where it ends, a street lamp every so many studs
const box = new THREE.BoxGeometry(1, 1, 1), round = new THREE.CylinderGeometry(.5, .5, 1, 14).rotateZ(Math.PI / 2);
// each face a little darker than the last, as if lit from above and from the viewer
for (const g of [box, round]) {
	const n = g.attributes.normal, c = new Float32Array(n.count * 3);
	for (let i = 0; i < n.count; i++) c.fill(.62 + .3 * Math.max(0, n.getY(i)) - .3 * Math.max(0, -n.getY(i)) + .2 * Math.max(0, -n.getZ(i)) - .12 * Math.max(0, n.getZ(i)), i * 3, i * 3 + 3);
	g.setAttribute('color', new THREE.BufferAttribute(c, 3));
}
const paint = new THREE.MeshBasicMaterial({ vertexColors: true }), light = new THREE.MeshBasicMaterial({ toneMapped: false }), glass = new THREE.MeshBasicMaterial({ vertexColors: true, transparent: true, opacity: .5, depthWrite: false });
const M = new THREE.Matrix4(), Q = new THREE.Quaternion(), P = new THREE.Vector3(), S = new THREE.Vector3(), C = new THREE.Color(), I = new THREE.Quaternion();

function lit(x, y, z, c) { // what the lamps do to a colour at a place
	let l = 0;
	const k = Math.round((z - 22) / POST);
	for (let a = k - 1; a <= k + 1; a++) for (const s of [-1, 1]) {
		if (a < 0) continue;
		const d = Math.hypot(x - s * 12, (y - 8) * .55, z - (22 + a * POST));
		l += 1 / (1 + (d / 8.5) ** 3);
	}
	return c.setRGB(c.r * (.3 + l * 1.15), c.g * (.34 + l * .98), c.b * (.42 + l * .74));
}

export async function avenue() {
	const group = new THREE.Group(), car = await fetch('carro.json').then(r => r.json());
	const sets = []; // { near mesh list, far mesh list, places }
	const model = l => l.map(([a, b, c, x, y, z, r, g, h, ...q]) => ({ s: [a, b, c], p: [x, y, z], q: q.length ? q : undefined, rgb: [r, g, h], m: 'V' }));
	const block = (o, body) => o.rgb ? C.setRGB(...o.rgb) : o.c.p ? C.set(body).multiplyScalar(o.c.p) : C.set(o.c);

	function put(full, simple, places, body) { // places nearest first
		const make = (blocks, order, grey) => {
			const kinds = new Map(), out = [];
			for (const o of blocks) {
				const key = o.lamp ? 'L' : o.m === 'G' ? 'G' : o.k ?? 'b';
				if (!kinds.has(key)) kinds.set(key, []);
				kinds.get(key).push(o);
			}
			for (const [key, list] of kinds) {
				const mesh = new THREE.InstancedMesh(key === 'c' ? round : box, key === 'L' ? light : key === 'G' && !grey ? glass : paint, list.length * order.length), turn = new THREE.Quaternion(), up = new THREE.Vector3(0, 1, 0);
				let n = 0;
				for (const [x, y, z, ry] of order) {
					turn.setFromAxisAngle(up, ry);
					for (const o of list) {
						P.set(...o.p).applyQuaternion(turn).add(S.set(x, y, z));
						Q.copy(turn).multiply(o.q ? I.set(...o.q) : I.identity());
						mesh.setMatrixAt(n, M.compose(P, Q, S.set(...o.s)));
						block(o, body);
						if (grey) { const v = (C.r * .3 + C.g * .59 + C.b * .11) * .5 + .1; C.setRGB(v, v * 1.02, v * 1.05); if (o.lamp) C.setRGB(.5, .5, .5); }
						if (o.lamp) C.multiplyScalar(grey ? .5 : 1); else lit(P.x, P.y, P.z, C);
						mesh.setColorAt(n++, C);
					}
				}
				mesh.frustumCulled = false;
				group.add(mesh);
				out.push([mesh, list.length]);
			}
			return out;
		};
		sets.push({ near: make(full, places, false), far: make(simple, places.slice().reverse(), true), z: places.map(p => p[2]) });
	}
	const both = f => [1, -1].flatMap(f);
	const row = (list) => list.sort((a, b) => a[2] - b[2]);
	const W = .6;
	put(model(car.cheio), model(car.leve), row([[10, 0, 31, Math.PI / 2], [-10, 0, 43, Math.PI / 2], [10, 0, 62, Math.PI / 2], [-10, 0, 88, Math.PI / 2], [10, 0, 112, Math.PI / 2], [-10, 0, 150, Math.PI / 2], [10, 0, 176, Math.PI / 2], [-10, 0, 206, Math.PI / 2]]));
	put(cars.van().blocks, far.van().blocks, row([[-10, 0, 65, 0], [10, 0, 134, 0], [-10, 0, 180, 0]]), 0xb4b2aa);
	put(cars.truck().blocks, far.truck().blocks, row([[10, 0, 81, 0], [-10, 0, 118, 0]]), 0x5d2c2c);
	const posts = [];
	for (let z = 22; z < 262; z += POST) posts.push(...both(s => [[s * 15.6, W, z, s * Math.PI / 2]]));
	put(street.lamp().blocks, far.lamp().blocks, row(posts));
	put(street.tree().blocks, far.tree().blocks, row(both(s => [36, 68, 100, 156, 188, 228].map(z => [s * 17, W, z + (s > 0 ? 6 : 0), z]))));
	put(street.bench().blocks, far.bench().blocks, row(both(s => [30, 92, 148, 200].map(z => [s * 17.4, W, z, s * Math.PI / 2]))));
	put(street.bin().blocks, far.bin().blocks, row(both(s => [36, 62, 98, 142, 192].map(z => [s * 15.8, W, z - 3, s * Math.PI / 2]))));
	put(street.busStop().blocks, far.busStop().blocks, [[17, W, 58, Math.PI / 2], [-17, W, 134, -Math.PI / 2]]);
	put(street.newsstand().blocks, far.newsstand().blocks, [[-18, W, 50, -Math.PI / 2], [18, W, 120, Math.PI / 2]]);
	put(street.hydrant().blocks, far.hydrant().blocks, [[15.8, W, 33, Math.PI / 2], [-15.8, W, 74, 0], [15.8, W, 106, 0]]);

	// ground, buildings and their windows, nearest first
	const solid = [], glow = [];
	let seed = 11;
	const rnd = () => (seed = seed * 16807 % 2147483647) / 2147483647;
	const add = (list, x0, x1, y0, y1, z0, z1, c, k = 0) => list.push({ s: [x1 - x0, y1 - y0, z1 - z0], p: [(x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2], c, k, z: z0 });
	for (let z = START; z < END; z += 10) {
		const e = Math.min(z + 10, END), cross = Math.abs((z + 5 - 260) % 250) < 14 && z > 200;
		for (let x = -14; x < 14; x += 7) add(solid, x, x + 7, -.4, 0, z, e, 0x4a4d50);
		for (const s of [-1, 1]) {
			if (!cross) { add(solid, s > 0 ? 14 : -20, s > 0 ? 20 : -14, -.4, W, z, e, 0x7c7a74); add(solid, s > 0 ? 14 : -14.5, s > 0 ? 14.5 : -14, -.4, W + .02, z, e, 0x97948c); }
			else add(solid, s > 0 ? 14 : -60, s > 0 ? 60 : -14, -.4, 0, z, e, 0x4a4d50);
		}
		if ((z - START) % 20 === 0) add(solid, -.22, .22, 0, .03, z + 3, z + 11, 0xa8a59b);
	}
	for (let k = 0; 22 + k * POST < END; k++) if (22 + k * POST > 262) for (const s of [-1, 1]) {
		const z = 22 + k * POST;
		add(solid, s * 15.6 - .3, s * 15.6 + .3, W, 15.5, z - .3, z + .3, 0x3a3b3d);
		add(solid, Math.min(s * 11.4, s * 15.6), Math.max(s * 11.4, s * 15.6), 15.2, 15.6, z - .4, z + .4, 0x3a3b3d);
		add(glow, s * 12 - 1, s * 12 + 1, 14.9, 15.2, z - .6, z + .6, 0xf0dcae, 1);
	}
	const WALLS = [0x8d8a82, 0x857468, 0x74797c, 0x927d6a, 0x6f756f, 0x9a938a, 0x6c5f5a];
	for (const s of [-1, 1]) for (let z = START + 8; z < END;) {
		const lot = (z - 10) % 250, room = 250 - 14 - lot, deep = Math.min(room, 34 + Math.floor(rnd() * 4) * 7);
		if (deep < 26) { z += room + 28; continue; }
		const tower = rnd() < .16 && z > 160, floors = tower ? 17 + Math.floor(rnd() * 9) : 4 + Math.floor(rnd() * 8), high = floors * 12 + 4, x = s * 20, out = s * (20 + 30), wall = WALLS[Math.floor(rnd() * WALLS.length)];
		add(solid, Math.min(x, out), Math.max(x, out), 0, high, z, z + deep - 1.5, wall);
		add(solid, Math.min(x - s * .6, out), Math.max(x - s * .6, out), high, high + 1.6, z - .5, z + deep - 1, 0xa7a49b);
		add(solid, Math.min(x - s * .5, x), Math.max(x - s * .5, x), 11.2, 12.4, z, z + deep - 1.5, 0xa7a49b);
		const cols = Math.max(2, Math.round(deep / 8)), w = (deep - 1.5) / cols, near = z < 420, close = z < 210;
		for (let f = 0; f < floors; f++) {
			for (let c = 0; c < cols; c++) { // the side that looks to the road
				const on = f === 0 ? rnd() < .5 : rnd() < .34, a = z + c * w + 1.3, y = f * 12 + (f ? 4.4 : 2.2), tone = on ? [0xd8b778, 0xc9a262, 0xb9c0b8, 0xe0c690][Math.floor(rnd() * 4)] : 0x20282d;
				add(glow, Math.min(x - s * .12, x), Math.max(x - s * .12, x), y, y + (f ? 5.4 : 8), a, a + w - 2.6, tone, on ? .72 : .5);
				if (near && f) add(solid, Math.min(x - s * .5, x), Math.max(x - s * .5, x), y - .6, y, a - .4, a + w - 2.2, 0xa7a49b);
			}
			if (f && (tower || lot < 2 || z < 30)) for (let c = 0; c < 3; c++) { const on = rnd() < .3, a = s * (23 + c * 9); add(glow, Math.min(a, a + s * 5.5), Math.max(a, a + s * 5.5), f * 12 + 4.4, f * 12 + 9.8, z - .12, z, on ? 0xd8b778 : 0x20282d, on ? .72 : .5); }
		}
		if (close) { // what is seen up close: window bars, a dark foot, a door, awnings over the shops
			add(solid, Math.min(x - s * .3, x), Math.max(x - s * .3, x), W, W + 1.5, z, z + deep - 1.5, 0x4c4a48);
			const cloth = [0x5c3330, 0x38483f, 0x3b4652, 0x5a4c38][Math.floor(rnd() * 4)];
			for (let c = 0; c < cols; c++) {
				const a = z + c * w + 1.3, b = a + w - 2.6, m = (a + b) / 2;
				for (let f = 1; f < floors; f++) { const y = f * 12 + 4.4; add(solid, Math.min(x - s * .26, x), Math.max(x - s * .26, x), y, y + 5.4, m - .11, m + .11, 0x55534e); add(solid, Math.min(x - s * .26, x), Math.max(x - s * .26, x), y + 3.4, y + 3.62, a, b, 0x55534e); }
				if (c % 3 === 1) { add(solid, Math.min(x - s * .3, x), Math.max(x - s * .3, x), W, 9, m - 1.7, m + 1.7, 0x3d3129); add(solid, Math.min(x - s * .42, x), Math.max(x - s * .42, x), 4.4, 5, m + .9, m + 1.2, 0xa98a4e); }
				else for (let q = 0; q < 6; q++) add(solid, Math.min(x - s * (q * .55 + .55), x - s * q * .55), Math.max(x - s * (q * .55 + .55), x - s * q * .55), 9.9 - q * .3, 10.3 - q * .3, a - .4, b + .4, q % 2 ? cloth : 0x9b958a);
			}
		}
		if (tower) add(solid, s * 34 - .4, s * 34 + .4, high, high + 26, z + deep / 2 - .4, z + deep / 2 + .4, 0x3a3b3d);
		z += deep;
	}
	const flat = [solid, glow].map((list, g) => {
		list.sort((a, b) => a.z - b.z);
		const mesh = new THREE.InstancedMesh(box, g ? light : paint, list.length);
		list.forEach((o, i) => {
			mesh.setMatrixAt(i, M.compose(P.set(...o.p), I.identity(), S.set(...o.s)));
			C.set(o.c);
			if (g) C.multiplyScalar(o.k); else lit(...o.p, C);
			mesh.setColorAt(i, C);
		});
		mesh.frustumCulled = false;
		group.add(mesh);
		return [mesh, list.map(o => o.z)];
	});
	const count = (zs, d) => { let a = 0, b = zs.length; while (a < b) { const m = (a + b) >> 1; if (zs[m] <= d) a = m + 1; else b = m; } return a; };

	// where the full models end: a painted line across the road, from kerb to kerb, and its number
	const line = new THREE.Group(), stripe = new THREE.Mesh(new THREE.BoxGeometry(28, .06, .7), new THREE.MeshBasicMaterial({ color: 0xe6e0d2 })), sheet = document.createElement('canvas'), pen = sheet.getContext('2d');
	sheet.width = 512; sheet.height = 256;
	const ink = new THREE.CanvasTexture(sheet), number = new THREE.Mesh(new THREE.PlaneGeometry(7, 10.5).applyMatrix4(M.makeBasis(new THREE.Vector3(-1, 0, 0), new THREE.Vector3(0, 0, 1), new THREE.Vector3(0, 1, 0))), new THREE.MeshBasicMaterial({ map: ink, transparent: true, depthWrite: false }));
	ink.colorSpace = THREE.SRGBColorSpace; ink.anisotropy = 8;
	number.position.set(3.7, .06, -5.8);
	line.add(stripe, number); group.add(line);
	let written = 0;
	const write = n => { if (n === written) return; written = n; pen.clearRect(0, 0, 512, 256); pen.fillStyle = '#e6e0d2'; pen.font = '700 236px "Roboto Condensed","Arial Narrow",sans-serif'; pen.textAlign = 'center'; pen.textBaseline = 'middle'; pen.fillText(n, 256, 140); ink.needsUpdate = true; };

	// the light each pair of lamps throws on the road
	const spill = document.createElement('canvas'), brush = spill.getContext('2d'), poolZ = [];
	spill.width = spill.height = 128;
	const fade = brush.createRadialGradient(64, 64, 0, 64, 64, 64);
	for (const [at, a] of [[0, 1], [.25, .72], [.5, .34], [.75, .1], [1, 0]]) fade.addColorStop(at, `rgba(255,214,150,${a})`);
	brush.fillStyle = fade; brush.fillRect(0, 0, 128, 128);
	for (let z = 22; z < END; z += POST) poolZ.push(z, z);
	const pools = new THREE.InstancedMesh(new THREE.PlaneGeometry(1, 1).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial({ map: new THREE.CanvasTexture(spill), transparent: true, opacity: .3, depthWrite: false, blending: THREE.AdditiveBlending }), poolZ.length);
	poolZ.forEach((z, i) => pools.setMatrixAt(i, M.compose(P.set((i % 2 ? -1 : 1) * 9, .05, z), I.identity(), S.set(30, 1, 34))));
	pools.frustumCulled = false; group.add(pools);

	// a car that drives away: it changes from the full model to the light one as it goes over the line
	const drive = new THREE.Group(), kids = group.children.length;
	const red = l => l.map(o => { const [r, g, b] = o.rgb; if (r > .055 && r < .17 && g / r > .98 && g / r < 1.12 && b / r > 1.05) o.rgb = [r * 1.9, g * .42, b * .3]; return o; }); // its paint, so that it stands out from the parked ones
	put(red(model(car.cheio)), model(car.leve), [[0, 0, 26, -Math.PI / 2]]);
	const wheels = sets.pop(), old = group.children.slice(kids);
	for (const m of old) { m.position.z = -26; drive.add(m); }
	group.add(drive); drive.visible = false;
	for (const [m, k] of [...wheels.near, ...wheels.far]) m.count = k;
	let gone = -1;
	group.visible = false;
	return {
		group, line,
		// a car every few seconds: from beside him, into its lane and away
		traffic(dt, on, detail, draw) {
			gone = on ? gone < 0 ? 0 : gone + dt : -1;
			if (gone > 6.5) gone = 0;
			const z = -34 + Math.max(0, gone - .35) * 46, k = Math.min(1, Math.max(0, z / 34)), e = k * k * (3 - 2 * k);
			drive.visible = gone > .35 && z < draw;
			drive.position.set(-7.6 + 3.9 * e, 0, z); drive.rotation.y = Math.atan2(3.9 * 6 * k * (1 - k), 34);
			const full = z < detail;
			for (const [m] of wheels.near) m.visible = full;
			for (const [m] of wheels.far) m.visible = !full;
		},
		// detail, draw: studs from the dummy
		set(detail, draw) {
			for (const s of sets) {
				const n = count(s.z, detail), all = count(s.z, draw);
				for (const [mesh, k] of s.near) mesh.count = n * k, mesh.visible = n > 0;
				for (const [mesh, k] of s.far) mesh.count = (s.z.length - n) * k, mesh.visible = n < s.z.length && all > 0;
			}
			for (const [mesh, zs] of flat) mesh.count = count(zs, draw);
			pools.count = count(poolZ, draw);
			line.position.set(0, .05, detail); write(detail); number.visible = detail > 23;
		},
	};
}
