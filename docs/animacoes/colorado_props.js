// What El Colorado holds (the sums of the game's ColoradoVfx: same pieces, same colours) and what his moves throw up:
// dust, a short flash, sparks and bits of the ground. Every effect is a sum of its age, so the timeline can go back.
import * as THREE from './three.module.min.js';

const RED = 0xba1a1c, RED_LOW = 0x961216, YELLOW = 0xf0b824, YELLOW_LOW = 0xce9418, BRASS = 0xd6a442, BRASS_LOW = 0x9e7028, RUBBER = 0x1e1c1e, DARK = 0x22100a;
const clamp = (x, a, b) => Math.min(b, Math.max(a, x)), V = (x, y, z) => new THREE.Vector3(x, y, z);

function join(list) { // geometries with one colour each -> one
	const P = [], N = [], C = [], I = [], c = new THREE.Color();
	for (const [g, color] of list) {
		const p = g.attributes.position, n = g.attributes.normal, from = P.length / 3;
		c.set(color);
		for (let i = 0; i < p.count; i++) { P.push(p.getX(i), p.getY(i), p.getZ(i)); N.push(n.getX(i), n.getY(i), n.getZ(i)); C.push(c.r, c.g, c.b); }
		for (const i of g.index.array) I.push(i + from);
	}
	const out = new THREE.BufferGeometry();
	out.setAttribute('position', new THREE.Float32BufferAttribute(P, 3));
	out.setAttribute('normal', new THREE.Float32BufferAttribute(N, 3));
	out.setAttribute('color', new THREE.Float32BufferAttribute(C, 3));
	out.setIndex(I);
	return out;
}
const solid = list => {
	const m = new THREE.Mesh(join(list), new THREE.MeshStandardMaterial({ vertexColors: true, roughness: .55 }));
	m.castShadow = m.receiveShadow = true; m.matrixAutoUpdate = false; m.visible = false; m.frustumCulled = false;
	return m;
};
export const HAMMER = 1.4, GRIP = .46;
export function newHammer() { // origin in the hands, the head along x, up the handle = +y
	const s = HAMMER, all = [];
	const up = (a, b, r, c) => all.push([new THREE.CylinderGeometry(r * s, r * s, (b - a) * s, 20).translate(0, ((a + b) / 2 - GRIP) * s, 0), c]);
	const across = (a, b, r, c) => all.push([new THREE.CylinderGeometry(r * s, r * s, (b - a) * s, 26).rotateZ(Math.PI / 2).translate((a + b) / 2 * s, (2.04 - GRIP) * s, 0), c]);
	up(.04, .16, .1, YELLOW_LOW); up(.1, .86, .08, YELLOW_LOW);
	for (let i = 0; i < 6; i++) up(.2 + i * .125 - .03, .2 + i * .125 + .03, .098, YELLOW);
	up(.86, 1.1, .115, YELLOW); up(1.08, 1.36, .134, YELLOW); up(1.34, 2.53, .152, YELLOW);
	across(-.33, .33, .36, RED_LOW);
	all.push([new THREE.BoxGeometry(.34 * s, .8 * s, .8 * s).translate(0, (2.04 - GRIP) * s, 0), RED]);
	for (const k of [-1, 1]) {
		const part = (a, b, r, c) => across(Math.min(a * k, b * k), Math.max(a * k, b * k), r, c);
		part(.2, .36, .415, RED); part(.28, .34, .448, RED_LOW); part(.34, .885, .405, RED);
		for (const x of [.43, .52, .605, .69, .78]) part(x - .022, x + .022, .438, RED_LOW);
		part(.88, .912, .388, RED); part(.9, .93, .35, RED_LOW);
	}
	return solid(all);
}
export function newHorn() { // the cornet to -z, the bulb behind
	const tubes = [], t = (a, b, r, c) => tubes.push([new THREE.CylinderGeometry(r, r, b - a, 22).rotateX(Math.PI / 2).translate(0, 0, -(a + b) / 2), c]);
	t(-.62, -.44, .2, BRASS_LOW); t(-.5, .62, .115, BRASS); t(-.1, -.02, .165, BRASS_LOW); t(.5, .58, .165, BRASS_LOW);
	[.15, .185, .23, .29, .37, .48, .62].forEach((r, i) => t(.6 + i * .115, .6 + (i + 1) * .115 + .01, r, i % 2 ? BRASS : 0xcc9c3d));
	t(1.4, 1.46, .67, BRASS); t(1.455, 1.475, .54, DARK);
	const horn = solid(tubes), bulb = solid([[new THREE.SphereGeometry(.5, 20, 14), RUBBER]]);
	return {
		meshes: [horn, bulb],
		set(m, squeeze, on) {
			horn.visible = bulb.visible = on;
			if (!on) return;
			horn.matrix.copy(m); horn.matrixWorldNeedsUpdate = bulb.matrixWorldNeedsUpdate = true;
			const k = clamp(squeeze, 0, 1);
			bulb.matrix.copy(m).multiply(new THREE.Matrix4().compose(V(0, 0, .98), new THREE.Quaternion(), V(.92 * (1 - .42 * k), .92 * (1 + .12 * k), 1.02 * (1 + .16 * k))));
		},
	};
}
const col = (m, i) => new THREE.Vector3().setFromMatrixColumn(m, i), spot = (m, y) => V(0, y, 0).applyMatrix4(m);
// Where the hammer is in the hands. two: both hold it; roll: turn about the handle; tip: how far it leans back from the forearms.
export function inHands(right, left, two, roll, tip) {
	let hand = spot(right, -.84), down = col(right, 1).negate(), front = col(right, 2).negate();
	if (two) {
		const other = spot(left, -.84);
		if (other.distanceTo(hand) < 3) {
			hand.add(other).multiplyScalar(.5);
			const d = down.clone().sub(col(left, 1)), f = front.clone().sub(col(left, 2));
			if (d.length() > .3) down = d.normalize();
			if (f.length() > .3) front = f.normalize();
		}
	}
	front.addScaledVector(down, -front.dot(down)).normalize();
	const a = tip * Math.PI / 180, up = down.clone().multiplyScalar(Math.cos(a)).addScaledVector(front, Math.sin(a)), face = front.clone().multiplyScalar(Math.cos(a)).addScaledVector(down, -Math.sin(a));
	return new THREE.Matrix4().makeBasis(face, up, face.clone().cross(up)).setPosition(hand).multiply(new THREE.Matrix4().makeRotationY(roll * Math.PI / 180));
}
// the head lies on the floor, never in it
export function overFloor(m, front) {
	const s = HAMMER, long = 1.58 * s, up = col(m, 1), side = col(m, 0), pos = V().setFromMatrixPosition(m), least = (.45 * s + .93 * s * Math.abs(side.y) - pos.y) / long;
	if (up.y >= least) return m;
	const y = clamp(least, -.98, .98), flat = V(up.x, 0, up.z);
	if (flat.length() > .05) flat.normalize(); else flat.set(front.x, 0, front.z).normalize();
	const turned = flat.multiplyScalar(Math.sqrt(1 - y * y)).add(V(0, y, 0)), q = new THREE.Quaternion().setFromUnitVectors(up, turned);
	return new THREE.Matrix4().makeRotationFromQuaternion(q).multiply(new THREE.Matrix4().extractRotation(m)).setPosition(pos);
}
export function hornAt(right) {
	const at = spot(right, -.84), back = col(right, 1), up = col(right, 2).negate(), x = up.clone().cross(back).normalize(), y = back.clone().cross(x);
	return new THREE.Matrix4().makeBasis(x, y, back).setPosition(at).multiply(new THREE.Matrix4().makeTranslation(-.05, .05, -1.4));
}

// Effects --------------------------------------------------------------------------------------------------------------
const MOST = 420, BITS = 260;
const HAZE = [.86, .82, .74], PALE = [.5, .46, .41], GOLD = [1, .75, .3], ORANGE = [.95, .45, .16], CREAM = [1, .94, .8];
const RUBBLE = [0x5c544c, 0x80766a, 0x46403a, 0xa89e8e];
const rand = seed => { let s = (seed * 9301 + 49297) % 233280 || 7; return (a = 0, b = 1) => { s = (s * 16807 + 11) % 2147483647; return a + (b - a) * (s / 2147483647); }; };
export async function effects(scene, more) {
	const load = f => new THREE.TextureLoader().loadAsync(f).then(t => { t.colorSpace = THREE.SRGBColorSpace; return t; });
	const [smoke, star, glow] = await Promise.all(['fx/smoke.png', 'fx/star.png', 'fx/glow.png'].map(load));
	const quad = new THREE.PlaneGeometry(1, 1), layers = [];
	const layer = (map, add, grid = 1) => { // grid: pictures a side in the sheet, played once over a life
		const g = new THREE.InstancedBufferGeometry();
		g.index = quad.index; g.attributes.position = quad.attributes.position; g.attributes.uv = quad.attributes.uv;
		const a = { at: 3, box: 4, tint: 4, cell: 2 }, buf = {};
		for (const k in a) g.setAttribute(k, (buf[k] = new THREE.InstancedBufferAttribute(new Float32Array(MOST * a[k]), a[k]).setUsage(THREE.DynamicDrawUsage)));
		// box: width, height, turn, how much it is lit from above
		const mat = new THREE.ShaderMaterial({
			uniforms: { map: { value: map } }, transparent: true, depthWrite: false, blending: add ? THREE.AdditiveBlending : THREE.NormalBlending,
			vertexShader: `attribute vec3 at;attribute vec4 box;attribute vec4 tint;attribute vec2 cell;varying vec2 vUv;varying vec4 vC;varying vec2 vQ;
				void main(){vUv=(uv+cell)/${grid.toFixed(1)};vC=tint;float c=cos(box.z),s=sin(box.z);vec2 q=mat2(c,s,-s,c)*(position.xy*box.xy);vQ=box.w>0.?mat2(c,s,-s,c)*position.xy:vec2(0.,.5);
				vec4 p=viewMatrix*vec4(at,1.);p.xy+=q;p.z+=min(box.x,1.6)*.35;gl_Position=projectionMatrix*p;}`,
			fragmentShader: `uniform sampler2D map;varying vec2 vUv;varying vec4 vC;varying vec2 vQ;void main(){vec4 t=texture2D(map,vUv);float a=t.a*vC.a;if(a<.004)discard;gl_FragColor=vec4(t.rgb*vC.rgb*(.74+.4*vQ.y),a);
				#include <colorspace_fragment>
			}`,
		});
		const mesh = new THREE.Mesh(g, mat);
		mesh.frustumCulled = false; mesh.renderOrder = add ? 3 : 2;
		scene.add(mesh);
		const l = { n: 0, put(p, w, h, turn, lit, c, alpha, age = 0) { if (l.n >= MOST || alpha <= .004) return; const i = l.n++; buf.at.setXYZ(i, p.x, p.y, p.z); buf.box.setXYZW(i, w, h, turn, lit); buf.tint.setXYZW(i, c[0], c[1], c[2], alpha); const n = Math.min(grid * grid - 1, Math.floor(age * grid * grid)); buf.cell.setXY(i, n % grid, grid - 1 - Math.floor(n / grid)); }, done() { g.instanceCount = l.n; for (const k in buf) buf[k].needsUpdate = true; } };
		layers.push(l);
		return l;
	};
	const S = layer(smoke, false, 4), W = layer(glow, false), F = layer(star, true), G = layer(glow, true);
	const bits = new THREE.InstancedMesh(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshStandardMaterial({ roughness: .95 }), BITS), M = new THREE.Matrix4(), Q = new THREE.Quaternion(), E = new THREE.Euler(), C = new THREE.Color();
	bits.castShadow = true; bits.frustumCulled = false; scene.add(bits);
	bits.setColorAt(0, C); // makes the buffer
	let nb = 0;
	const bit = (p, x, y, z, a, b, c, hex) => { if (nb >= BITS || p.distanceToSquared(cam.position) < 30) return; bits.setMatrixAt(nb, M.compose(p, Q.setFromEuler(E.set(a, b, c)), V(x, y, z))); bits.setColorAt(nb++, C.set(hex)); };
	const lerp = (a, b, k) => a.map((v, i) => v + (b[i] - v) * k);

	const dust = (r, at, t, n, from, to, speed, life, o = {}) => { // low and wide, slows down, thins out
		for (let i = 0; i < n; i++) {
			const a = r(0, 6.283), u = r(.25, 1), L = life * r(.7, 1.25), k = t / L, turn = r(0, 6.28), s = r(.75, 1.25), lift = r(.1, 1), spin = r(-.5, .5), c = r();
			if (k >= 1 || k < 0) continue;
			const far = speed * u * (1 - Math.exp(-3.4 * t)) / 3.4, p = V(at.x + Math.cos(a) * far, at.y + (o.flat ? .35 : 0) + lift * (o.flat ? 1.5 : .8) * t * (o.rise ?? 1) + (o.flat ? 0 : Math.sin(a * 3) * far * .6), at.z + Math.sin(a) * far);
			const w = (from + (to - from) * (1 - (1 - k) ** 2)) * s * 1.5; // the drawing does not fill its square
			S.put(p, w, w, turn + spin * t, 1, lerp(HAZE, PALE, c * .7), (o.alpha ?? .5) * Math.min(1, k * 9) * (1 - k) ** 1.1, k);
		}
	};
	const sparks = (r, at, t, n, len, speed, life, dir) => {
		for (let i = 0; i < n; i++) {
			const a = r(0, 6.283), z = r(-1, 1), q = Math.sqrt(1 - z * z), d = V(Math.cos(a) * q, z, Math.sin(a) * q), L = life * r(.6, 1), k = t / L, v = speed * r(.5, 1);
			if (dir) d.multiplyScalar(.7).add(dir).normalize();
			if (k >= 1) continue;
			const p = V().copy(at).addScaledVector(d, v * (1 - Math.exp(-5 * t)) / 5); p.y -= 18 * t * t;
			const o = V().copy(d).transformDirection(cam.matrixWorldInverse);
			G.put(p, len * (1 - k * .5), .13 * (1 - k), Math.atan2(o.y, o.x), 0, lerp(CREAM, ORANGE, k), .9 * (1 - k * k));
		}
	};
	const flash = (r, at, t, size, life = .1) => { const k = t / life; if (k < 1) F.put(at, size * (.7 + .5 * k), size * (.7 + .5 * k), r(0, 6), 0, lerp(CREAM, GOLD, k), .85 * (1 - k)); };
	const shine = (at, t, size, life = .16) => { const k = t / life; if (k < 1) G.put(at, size * (1 - .4 * k), size * (1 - .4 * k), 0, 0, lerp(GOLD, ORANGE, k), .42 * (1 - k)); };
	const chips = (r, at, t, n, size, speed, life, floor = .1) => {
		for (let i = 0; i < n; i++) {
			const a = r(0, 6.283), v = speed * r(.35, 1), up = speed * r(.35, .85), L = life * r(.8, 1.3), s = size * r(.5, 1.2), sx = r(.7, 1.4), sy = r(.5, 1), w = r(-9, 9), hex = RUBBLE[Math.floor(r(0, 3.99))];
			if (t >= L) continue;
			const g = 90, y0 = at.y - floor, land = (up + Math.sqrt(up * up + 2 * g * Math.max(y0, 0))) / g, air = Math.min(t, land), far = v * air + v * .16 * (1 - Math.exp(-7 * Math.max(0, t - land)));
			const shrink = clamp((L - t) / (L * .3), 0, 1);
			bit(V(at.x + Math.cos(a) * far, Math.max(floor + s * sy * .4, at.y + up * air - g / 2 * air * air), at.z + Math.sin(a) * far), s * sx * shrink, s * sy * shrink, s * shrink, w * air, a + w * .7 * air, w * .4 * air, hex);
		}
	};
	let cam = null;
	const KINDS = {
		Pop: (r, p, t) => dust(r, p, t, 5, .4, 1.7, 3, .4, { alpha: .4 }),
		Whoosh: (r, p, t, s, d) => { dust(r, p, t, 5, .8, 2.6, 7, .45, { alpha: .32 }); },
		Whiff: (r, p, t) => { for (let i = 0; i < 6; i++) { const y = r(-.7, .7), x = r(-.8, .8), L = r(.2, .34), k = t / L, w = r(1.6, 3); if (k >= 1) continue; const at = V(p.x + x, p.y + y, p.z + 3 * (1 - (1 - k) ** 2)), o = V(0, 0, 1).transformDirection(cam.matrixWorldInverse); W.put(at, w * (.6 + k), .34, Math.atan2(o.y, o.x), 0, HAZE, .42 * (1 - k)); } },
		Scrape: (r, p, t, s) => { dust(r, p, t, 9, .6, 2.6 * s, 9, .6, { flat: true }); chips(r, p, t, 5, .2, 13, .45); },
		Tap: (r, p, t) => { flash(r, p, t, 6.4); shine(p, t, 6, .14); sparks(r, p, t, 9, 1.5, 34, .26); dust(r, p, t, 5, .8, 2.4, 9, .4, { alpha: .4 }); },
		Kept: (r, p, t) => { dust(r, p, t, 4, .3, 1.5, 3, .4, { alpha: .5 }); sparks(r, p, t, 4, .6, 13, .2); },
		Catch: (r, p, t) => { dust(r, p, t, 7, .5, 2, 7, .4, { alpha: .45 }); sparks(r, p, t, 4, .8, 16, .2); },
		Lock: (r, p, t) => { shine(p, t, 8, .2); dust(r, p, t, 9, .8, 3, 7, .8); },
		Release: (r, p, t) => { flash(r, p, t, 17, .12); shine(p, t, 18, .22); sparks(r, p, t, 28, 2.6, 88, .42); dust(r, p, t, 16, 2, 6, 30, .85); chips(r, p, t, 22, .45, 30, 1.1); },
		Land: (r, p, t, s) => { dust(r, p, t, Math.round(18 * s), 1.4 * s, 5.2 * s, 24 * s, 1.1, { flat: true }); chips(r, p, t, Math.round(18 * s), .38 * s, 25 * s, 1); },
		// the push of the horn: air sent one way, no hoops
		Wave: (r, p, t, s, d) => {
			for (let i = 0; i < 26; i++) {
				const a = r(0, 6.283), q = r(0, .3), v = r(50, 125), L = r(.3, .5), k = t / L, turn = r(0, 6), w = r(.8, 1.2);
				if (k >= 1) continue;
				const side = V(d.z, 0, -d.x), way = V().copy(d).addScaledVector(side, Math.cos(a) * q).add(V(0, Math.sin(a) * q, 0)).normalize(), at = V().copy(p).addScaledVector(way, v * (1 - Math.exp(-2.6 * t)) / 2.6);
				const wide = (.8 + 4.2 * k) * w;
				S.put(at, wide, wide, turn, 1, HAZE, .5 * Math.min(1, k * 6) * (1 - k), k);
			}
			sparks(r, p, t, 10, 1.4, 90, .3, d);
		},
	};
	// a page can bring kinds of its own, drawn with the same dust, sparks and rubble
	if (more) Object.assign(KINDS, more({ dust, sparks, flash, shine, chips, bit, lerp, S, W, G, HAZE, PALE, CREAM, ORANGE, RUBBLE, cam: () => cam }));
	return {
		begin(camera) { cam = camera; for (const l of layers) l.n = 0; nb = 0; },
		// kind, where, seconds since it began, size, the way it points
		play(kind, at, t, seed, size = 1, dir) { if (t >= 0 && t < 1.8) KINDS[kind](rand(seed + 3), at, t, size, dir); },
		// the hammer in the air leaves a pale streak that closes behind it
		streak(points) { for (const [p, k, turn, w] of points) W.put(p, w, .9 * k + .25, turn, 0, HAZE, .26 * k); },
		// the air stands still round whoever is caught: haze and bits of rubble, one more for each blow kept
		hold(at, t, hits, left) {
			const r = rand(91), n = 9 + hits * 3, jolt = .01 + .09 * (1 - left) ** 2;
			for (let i = 0; i < n; i++) {
				const a = r(0, 6.283), q = r(1.9, 3.4), y = r(-2.4, 2.6), s = [r(.14, .42), r(.12, .3), r(.14, .36)], e = [r(0, 6), r(0, 6), r(0, 6)], ph = r(0, 6), hex = RUBBLE[Math.floor(r(0, 3.99))], b = a + t * .15;
				bit(V(at.x + Math.cos(b) * q + Math.sin(t * 47 + ph) * jolt, at.y + y + Math.sin(t * .9 + ph) * .12 + Math.sin(t * 53 + ph * 2) * jolt, at.z + Math.sin(b) * q + Math.sin(t * 43 + ph * 3) * jolt), ...s, e[0], e[1] + t * .15, e[2], hex);
			}
			for (let i = 0; i < 9; i++) { const q = rand(300 + i), L = 1.2, off = q(0, L), k = ((t + off) % L) / L, a = q(0, 6.283) + Math.floor((t + off) / L) * 2.4; S.put(V(at.x + Math.cos(a) * 1.5, at.y + q(-1.8, 1.8), at.z + Math.sin(a) * 1.5), 2.2 + k * 1.4, 2.2 + k * 1.4, a + t * .1, 1, HAZE, .3 * Math.sin(k * Math.PI), k); }
		},
		end() { for (const l of layers) l.done(); bits.count = nb; bits.visible = nb > 0; bits.instanceMatrix.needsUpdate = true; bits.instanceColor.needsUpdate = true; },
	};
}
