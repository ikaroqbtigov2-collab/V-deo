// The same mask with bones, as it goes to the game (tools/mask_mesh.py -> mask.bin), moved the way the engine does it: one bone per loose point
// of the net and up to four bones per corner. The same sums as MaskSim.pose.
import * as THREE from './three.module.min.js';
import { COLS, PINNED, REST, ROWS } from './mascara.js';

const FREE = COLS * PINNED, N = COLS * ROWS;
export async function gameMask(url, paint) {
	const d = new DataView(await fetch(url).then(r => r.arrayBuffer())), nv = d.getUint32(0, true), nf = d.getUint32(4, true), mid = [8, 12, 16].map(o => d.getFloat32(o, true));
	const p = 20, q = p + nv * 6, c = q + nv * 3, b = c + nv * 8, w = b + nv * 4, f = w + nv * 4;
	const at = new Float32Array(nv * 3), out = new Float32Array(nv * 3), uv = new Float32Array(nv * 2), index = [];
	for (let i = 0; i < nv * 3; i++) { at[i] = d.getInt16(p + i * 2, true) / 32767 * 2 + mid[i % 3]; out[i] = d.getInt8(q + i) / 127; }
	for (let i = 0; i < nv * 2; i++) uv[i] = d.getFloat32(c + i * 4, true);
	for (let i = 0; i < nf * 3; i++) index.push(d.getUint16(f + i * 2, true));
	const g = new THREE.BufferGeometry(), place = new Float32Array(nv * 3), facing = new Float32Array(nv * 3);
	for (const [name, list, size] of [['position', place, 3], ['normal', facing, 3], ['uv', uv, 2]]) g.setAttribute(name, new THREE.BufferAttribute(list, size));
	g.setIndex(index);
	const mesh = new THREE.Mesh(g, paint);
	mesh.frustumCulled = false;
	mesh.castShadow = mesh.receiveShadow = true;
	const x = new THREE.Vector3(), y = new THREE.Vector3(), z = new THREE.Vector3(), a = new THREE.Vector3(), e = new THREE.Vector3();
	function turned(net, n, m) {
		const i = n % COLS, j = (n - i) / COLS, get = (k, v) => v.fromArray(net, k * 3);
		x.subVectors(get(i + 1 < COLS ? n + 1 : n, a), get(i ? n - 1 : n, e));
		y.subVectors(get(n - COLS, a), get(j + 1 < ROWS ? n + COLS : n, e)).normalize();
		x.addScaledVector(y, -x.dot(y)).normalize();
		return m.makeBasis(x, y, z.crossVectors(x, y)).setPosition(net[n * 3], net[n * 3 + 1], net[n * 3 + 2]);
	}
	const flat = REST.flat(), home = [], bones = [new THREE.Matrix4()];
	for (let n = FREE; n < N; n++) { home.push(turned(flat, n, new THREE.Matrix4()).invert()); bones.push(new THREE.Matrix4()); }
	return { mesh, pose(net, head) {
		bones[0].fromArray(head);
		for (let n = FREE; n < N; n++) turned(net, n, bones[n - FREE + 1]).multiply(home[n - FREE]);
		place.fill(0); facing.fill(0);
		for (let i = 0; i < nv; i++) {
			const k = i * 3, [X, Y, Z] = [at[k], at[k + 1], at[k + 2]], [A, B, C] = [out[k], out[k + 1], out[k + 2]];
			for (let s = 0; s < 4; s++) {
				const share = d.getUint8(w + i * 4 + s) / 255;
				if (!share) continue;
				const m = bones[d.getUint8(b + i * 4 + s)].elements;
				for (let r = 0; r < 3; r++) {
					place[k + r] += share * (m[r] * X + m[4 + r] * Y + m[8 + r] * Z + m[12 + r]);
					facing[k + r] += share * (m[r] * A + m[4 + r] * B + m[8 + r] * C);
				}
			}
		}
		g.attributes.position.needsUpdate = g.attributes.normal.needsUpdate = true;
	} };
}
