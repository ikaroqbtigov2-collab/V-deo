// A city without an end for the web swing: blocks worked out from their place in the grid, drawn round the player and
// rebuilt when he goes into the next one. Windows are drawn by the walls' own shader, everything else is boxes.
import * as THREE from './three.module.min.js';
export const PITCH = 168, HALF = 22; // from one street to the next, and half a street with its kerb
const RADIUS = 3, V = (x, y, z) => new THREE.Vector3(x, y, z);
const WALLS = [0x9a9288, 0x877a6e, 0x858c8c, 0x978776, 0x7d837d, 0xa29a90, 0x8f8375, 0x767d80], CARS = [0x4b4f52, 0x7a7d7c, 0x5c3b38, 0x3d4a55, 0xa3a29a, 0x4d5447];
const rnd = (i, j) => { let s = ((i * 73856093) ^ (j * 19349663) ^ 0x5bd1e995) & 0x7fffffff || 1; const f = (a = 0, b = 1) => { s = s * 16807 % 2147483647; return a + (b - a) * (s / 2147483647); }; f(); f(); return f; };

const known = new Map();
function block(i, j) { // { solid: boxes for the sums, shells: walls, bits: the rest } in the world
	const key = i + ',' + j; let o = known.get(key); if (o) return o;
	if (known.size > 400) known.clear();
	const r = rnd(i, j), x = i * PITCH + HALF, z = j * PITCH + HALF, S = PITCH - HALF * 2, solid = [], shells = [], bits = [];
	const bit = (x0, y0, z0, x1, y1, z1, c) => bits.push([x0, y0, z0, x1, y1, z1, c]);
	solid.push([x, -2, z, x + S, .6, z + S]); bit(x, 0, z, x + S, .6, z + S, 0x8e908b); bit(x - .5, 0, z - .5, x + S + .5, .5, z + S + .5, 0xa6a49b);
	const tower = (x0, z0, x1, z1, h, c) => {
		shells.push([x0, .6, z0, x1, h, z1, c]); solid.push([x0, 0, z0, x1, h, z1]);
		bit(x0 - .7, h - .4, z0 - .7, x1 + .7, h + 1, z1 + .7, 0x9d9a90); bit(x0 + .8, h + 1, z0 + .8, x1 - .8, h + 1.1, z1 - .8, 0x5f6263);
		bit(x0 - .5, 11.4, z0 - .5, x1 + .5, 12.4, z1 + .5, 0x9d9a90);
	};
	const roof = (x0, z0, x1, z1, h) => {
		const w = x1 - x0, d = z1 - z0; bit(x0 + w * .2, h + 1, z0 + d * .2, x0 + w * .2 + 9, h + 9, z0 + d * .2 + 11, 0x7a7469); bit(x0 + w * .2 - .4, h + 9, z0 + d * .2 - .4, x0 + w * .2 + 9.4, h + 9.6, z0 + d * .2 + 11.4, 0x9d9a90);
		for (let k = 0, n = 2 + r(0, 2.9) | 0; k < n; k++) { const a = r(x0 + w * .5, x1 - 9), b = r(z0 + 4, z1 - 9); bit(a, h + 1, b, a + r(3, 5), h + r(3, 4.4), b + r(3, 6), [0x8c908f, 0x777b7b][k % 2]); }
		if (r() < .4) { const a = x1 - 13, b = z1 - 13; for (const [p, q] of [[0, 0], [7, 0], [0, 7], [7, 7]]) bit(a + p, h + 1, b + q, a + p + .8, h + 7, b + q + .8, 0x4b4f50); bit(a - .8, h + 7, b - .8, a + 8.6, h + 16, b + 8.6, 0x6b5445); bit(a - 1.2, h + 9, b - 1.2, a + 9, h + 9.5, b + 9, 0x4e3f36); bit(a - 1.2, h + 13, b - 1.2, a + 9, h + 13.5, b + 9, 0x4e3f36); bit(a + .4, h + 16, b + .4, a + 7.4, h + 17.6, b + 7.4, 0x574539); }
	};
	const kind = r(), m = 9; // the pavement round the block
	if (kind < .1) { // a square with trees
		bit(x + m, .6, z + m, x + S - m, .75, z + S - m, 0x6d7061); for (let k = 0; k < 14; k++) tree(x + r(m + 6, S - m - 6), z + r(m + 6, S - m - 6));
	} else {
		const lots = kind < .3 ? [[0, 0, 1, 1]] : kind < .62 ? [[0, 0, .5, 1], [.5, 0, 1, 1]] : [[0, 0, .5, .5], [.5, 0, 1, .5], [0, .5, .5, 1], [.5, .5, 1, 1]], L = S - 2 * m;
		for (const [a, b, c, d] of lots) {
			const x0 = x + m + a * L, z0 = z + m + b * L, x1 = x + m + c * L - (c < 1 ? .4 : 0), z1 = z + m + d * L - (d < 1 ? .4 : 0), h = 12 * Math.round(r(6, lots.length === 1 ? 17 : 14)) + 3, c0 = WALLS[Math.floor(r(0, 7.99))];
			tower(x0, z0, x1, z1, h, c0);
			if (h > 130 && r() < .7) { const e = 11, up = h + 12 * Math.round(r(2, 5)); tower(x0 + e, z0 + e, x1 - e, z1 - e, up, c0); bits.pop(); roof(x0 + e, z0 + e, x1 - e, z1 - e, up); } else roof(x0, z0, x1, z1, h);
		}
	}
	function tree(a, b) { bit(a - .45, .6, b - .45, a + .45, 6.6, b + .45, 0x5b4a3c); const g = [0x4c5a3c, 0x55633f, 0x465338][Math.floor(r(0, 2.99))]; bit(a - 3, 5.4, b - 2.6, a + 2.8, 9, b + 2.8, g); bit(a - 2, 8, b - 2.2, a + 2.4, 11.4, b + 1.8, new THREE.Color(g).multiplyScalar(1.1).getHex()); bit(a - 3.8, 6.4, b - 1.4, a - 2, 8.6, b + 1.6, new THREE.Color(g).multiplyScalar(.9).getHex()); }
	for (let k = 0; k < 4; k++) { // along the kerbs: trees, lamp posts, parked cars
		const t = 18 + k * 30;
		for (const s of [0, 1]) {
			const edge = s ? S - 3.4 : 3.4; if (r() < .7) tree(x + t, z + edge); if (r() < .7) tree(x + edge, z + t);
			const e = s ? S - 1.4 : 1.4, w = s ? 1 : -1, q = t + 14;
			if (k % 2 === 0) { bit(x + e - .25, .6, z + q - .25, x + e + .25, 15.4, z + q + .25, 0x4b5053); bit(Math.min(x + e, x + e + 5 * w), 15.1, z + q - .22, Math.max(x + e, x + e + 5 * w), 15.5, z + q + .22, 0x4b5053); bit(x + e + 4 * w - 1.1, 14.7, z + q - .5, x + e + 4 * w + 1.1, 15.1, z + q + .5, 0xcfc9b6); }
			if (r() < .55) car(x + (s ? S + 4.6 : -4.6), z + t, 0); if (r() < .55) car(x + t, z + (s ? S + 4.6 : -4.6), 1);
		}
	}
	function car(a, b, turn) { const c = CARS[Math.floor(r(0, 5.99))], put = (l0, l1, w, y0, y1, col) => turn ? bit(a + l0, y0, b - w, a + l1, y1, b + w, col) : bit(a - w, y0, b + l0, a + w, y1, b + l1, col); put(-7, 7, 2.9, 1.1, 3, c); put(-6.6, -4.2, 2.8, 3, 3.3, c); put(-3.8, 4.6, 2.5, 3, 4.9, 0x2f373c); put(-3.2, 4, 2.55, 4.7, 5.1, c); put(-5.4, -3, 3, 0, 1.9, 0x24282a); put(3, 5.4, 3, 0, 1.9, 0x24282a); put(-7.15, -6.9, 2.6, 1.9, 2.5, 0xb9b5a4); put(6.9, 7.15, 2.6, 1.9, 2.5, 0x6b3a36); }
	// this block's half of the streets on its low sides
	const X = i * PITCH, Z = j * PITCH; for (let t = HALF + 8; t < PITCH - HALF; t += 20) { bit(X - .22, 0, Z + t, X + .22, .06, Z + t + 9, 0xaaa79c); bit(X + t, 0, Z - .22, X + t + 9, .06, Z + .22, 0xaaa79c); }
	for (let t = -18; t < 18; t += 5) { bit(X + t, 0, Z + HALF - 1, X + t + 2.6, .05, Z + HALF + 6, 0xa19f95); bit(X + HALF - 1, 0, Z + t, X + HALF + 6, .05, Z + t + 2.6, 0xa19f95); }
	o = { solid, shells, bits }; known.set(key, o); return o;
}

export function city(scene) {
	const geo = new THREE.BoxGeometry(1, 1, 1), m4 = new THREE.Matrix4(), q = new THREE.Quaternion(), c = new THREE.Color();
	const wall = new THREE.MeshStandardMaterial({ roughness: .92 });
	wall.onBeforeCompile = s => {
		s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vP;varying vec3 vF;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvP=(modelMatrix*instanceMatrix*vec4(position,1.)).xyz;vF=normal;');
		s.fragmentShader = s.fragmentShader.replace('#include <common>', `#include <common>
			varying vec3 vP;varying vec3 vF;
			float chance(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
			float inside(vec2 p,vec2 a,vec2 b,vec2 w){vec2 s=smoothstep(a-w,a+w,p)*(1.-smoothstep(b-w,b+w,p));return s.x*s.y;}`)
			.replace('#include <color_fragment>', `#include <color_fragment>
			if(abs(vF.y)<.5){
				float along=abs(vF.x)>.5?vP.z:vP.x; vec2 g=vec2(along/7.5,(vP.y-3.6)/12.); vec2 id=floor(g),p=(g-id)*vec2(7.5,12.),w=max(vec2(fwidth(along),fwidth(vP.y)),vec2(.01))*.7;
				vec3 trim=vec3(.337,.323,.279),glass=vec3(.041,.058,.068); float far=1.-smoothstep(1.2,3.5,max(w.x,w.y));
				if(vP.y>12.4){
					float lit=step(.84,chance(id+floor(vF.xz*2.+.5))); glass=mix(glass,vec3(.258,.254,.188),lit); glass*=.8+.05*p.y;
					float sill=inside(p,vec2(1.15,-.55+12.*step(p.y,-1.)),vec2(6.05,0.),w)+inside(p,vec2(1.15,5.8),vec2(6.05,6.3),w)+inside(p,vec2(1.15,11.45),vec2(6.05,12.1),w);
					float win=inside(p,vec2(1.5,0.),vec2(5.7,5.8),w),bar=inside(p,vec2(3.5,0.),vec2(3.7,5.8),w)+inside(p,vec2(1.5,3.7),vec2(5.7,3.9),w);
					diffuseColor.rgb=mix(diffuseColor.rgb,trim,clamp(sill,0.,1.)*.9); diffuseColor.rgb=mix(diffuseColor.rgb,glass,win); diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.15,.147,.127),clamp(bar,0.,1.)*far);
				}else{
					float door=step(.7,chance(id)); vec2 h=vec2(p.x,vP.y); float shop=inside(h,vec2(1.,2.4),vec2(6.5,9.),w);
					diffuseColor.rgb*=vP.y<2.?.62:.92; diffuseColor.rgb=mix(diffuseColor.rgb,mix(glass,vec3(.07,.044,.03),door),shop);
					float awn=inside(h,vec2(.7,8.8),vec2(6.8,10.5),w); diffuseColor.rgb=mix(diffuseColor.rgb,mix(vec3(.14,.06,.052),vec3(.08,.105,.13),chance(floor(id/4.))),awn);
				}
			}`);
	};
	const make = (mat, most) => { const m = new THREE.InstancedMesh(geo, mat, most); m.instanceMatrix.setUsage(THREE.DynamicDrawUsage); m.setColorAt(0, c); m.castShadow = m.receiveShadow = true; m.frustumCulled = false; scene.add(m); return m; };
	const shells = make(wall, 700), bits = make(new THREE.MeshStandardMaterial({ roughness: .95 }), 16000);
	const road = new THREE.Mesh(new THREE.PlaneGeometry(2400, 2400), new THREE.MeshStandardMaterial({ color: 0x5c6062, roughness: 1 })); road.rotation.x = -Math.PI / 2; road.receiveShadow = true; scene.add(road);
	let ci = NaN, cj = NaN; const world = { boxes: [], floor: 0 };
	const fill = (mesh, list) => { list.forEach(([x0, y0, z0, x1, y1, z1, hex], n) => { mesh.setMatrixAt(n, m4.compose(V((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), q, V(x1 - x0, y1 - y0, z1 - z0))); mesh.setColorAt(n, c.set(hex)); }); mesh.count = list.length; mesh.instanceMatrix.needsUpdate = mesh.instanceColor.needsUpdate = true; };
	return {
		world,
		around(x, z) {
			const i = Math.floor(x / PITCH), j = Math.floor(z / PITCH); if (i === ci && j === cj) return; ci = i; cj = j;
			const a = [], b = []; world.boxes = [];
			for (let p = -RADIUS; p <= RADIUS; p++) for (let k = -RADIUS; k <= RADIUS; k++) { const o = block(i + p, j + k); a.push(...o.shells); b.push(...o.bits); if (Math.abs(p) < 2 && Math.abs(k) < 2) world.boxes.push(...o.solid); }
			fill(shells, a); fill(bits, b.slice(0, 16000)); road.position.set(x, 0, z);
		},
	};
}
export const solids = (x, z) => { const i = Math.floor(x / PITCH), j = Math.floor(z / PITCH), out = []; for (let p = -1; p < 2; p++) for (let k = -1; k < 2; k++) out.push(...block(i + p, j + k).solid); return { boxes: out, floor: 0 }; };
