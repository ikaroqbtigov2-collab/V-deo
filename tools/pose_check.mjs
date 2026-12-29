// Is the body put together right, and does it stand straight? Every frame of the clips of a page, without a browser.
// Usage: node tools/pose_check.mjs <module in docs/animacoes, or "base"> [clip,clip] [v]
//   fura   how far the top of a leg comes out of the chest (studs)     solta  the gap between a leg and the hip
//   torto  how far the chest falls to a side, seen from behind          cruza  how far the feet pass each other sideways
//   chao   how deep the lowest corner of a foot goes into the street
import * as THREE from '../docs/animacoes/three.module.min.js';
import * as C from '../docs/animacoes/colorado.js';
import fs from 'fs';
const [name = 'webman_clips.js', only, verbose] = process.argv.slice(2);
const all = name === 'base' ? JSON.parse(fs.readFileSync(new URL('../docs/animacoes/briga_base.json', import.meta.url))) : (await import('../docs/animacoes/' + name)).CLIPS;
const V = (x, y, z) => new THREE.Vector3(x, y, z), root = { p: V(0, 3, 0), q: new THREE.Quaternion() }, deg = 57.2958;
export function look(m) {
	const back = m.T.clone().invert(), up = V(0, 1, 0).transformDirection(m.T), front = V(0, 0, -1).transformDirection(m.T), o = { up: up.y, torto: Math.asin(up.x) * deg, turn: Math.atan2(-front.x, -front.z) * deg, fura: 0, solta: 0, chao: 0 }, feet = {};
	for (const k of ['RL', 'LL']) {
		let top = -9;
		for (const x of [-.5, .5]) for (const z of [-.5, .5]) {
			const a = V(x, 1, z).applyMatrix4(m[k]).applyMatrix4(back), out = Math.hypot(Math.max(0, Math.abs(a.x) - 1), Math.max(0, Math.abs(a.z) - .5));
			if (a.y > -.95) o.fura = Math.max(o.fura, Math.min(out, a.y + 1)); top = Math.max(top, a.y);
			o.chao = Math.min(o.chao, V(x, -1, z).applyMatrix4(m[k]).y);
		}
		const hip = V(0, 1, 0).applyMatrix4(m[k]).applyMatrix4(back); o.solta = Math.max(o.solta, -1 - top, Math.abs(hip.x) - 1.05, -.95 + (k === 'RL' ? -hip.x : hip.x) + .7);
		feet[k] = V(0, -1, 0).applyMatrix4(m[k]);
	}
	const c = Math.cos(o.turn / deg * .5), s = Math.sin(o.turn / deg * .5); o.cruza = Math.max(0, -((feet.RL.x - feet.LL.x) * c - (feet.RL.z - feet.LL.z) * s));
	return o;
}
const rows = [];
for (const [id, c] of Object.entries(all)) {
	if (only && only !== 'v' && !only.split(',').includes(id)) continue; const w = { fura: [0, 0], solta: [0, 0], torto: [0, 0], cruza: [0, 0], chao: [0, 0] };
	for (let f = 0; f <= c.len; f++) { const o = look(C.blocks(C.jointsAt(c, f), root)); if (o.up < .55) continue; for (const k in w) if (Math.abs(o[k]) > Math.abs(w[k][0])) w[k] = [o[k], f]; }
	rows.push([id, w]);
}
const LIMIT = { fura: .42, solta: .3, torto: 14, cruza: .15, chao: .3 }; let bad = 0;
for (const [id, w] of rows) { const over = Object.keys(w).filter(k => Math.abs(w[k][0]) > LIMIT[k]); bad += !!over.length; if (over.length || verbose || only === 'v') console.log((over.length ? '!! ' : '   ') + id.padEnd(24), Object.entries(w).map(([k, [v, f]]) => `${k} ${v.toFixed(k === 'torto' ? 0 : 2)}@${f}`.padEnd(16)).join(' ')); }
console.log(`${rows.length} clipes, ${bad} fora da régua`);
