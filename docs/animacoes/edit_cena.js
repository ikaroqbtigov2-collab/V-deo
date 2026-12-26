// Draws what the edit emote needs besides the poses: the characters, the sets, the props, the cloth, the hearts, and the
// cuts between shots. Everything is a function of the time (edit.js); this file only builds and draws it.
import * as THREE from './three.module.min.js';
import { loadRig, body } from './elenco.js';
import { poseAt, placeAt, pictureAt, propsAt, clothAt, clothPoint, castAt, fxAt, SHOTS, CLOTH, FOV, FPS } from './edit.js';

const D = Math.PI / 180, V = (x, y, z) => new THREE.Vector3(x, y, z);
const rnd = i => { const s = Math.sin(i * 127.1 + 11.7) * 43758.5453; return s - Math.floor(s); };
const many = (n, make) => Array.from({ length: n }, (_, i) => make(i));
export const CAST = [['Fulgor', 'Fulgor', 0], ['Ima_Charlie', 'Charlie', 1.3], ['Fulgor_Pim', 'Pim', 1.5, .4, 1.1], ['Mascarado', 'Mascarado', 0], ['Mystic_Be', 'Mystic Bê', .7]]; // file, name, studs the camera steps back for a bigger head, studs it looks lower, studs the star goes forward

// ---------------------------------------------------------------- flat shapes
const heartPath = (c, s) => {
	for (let i = 0; i <= 40; i++) {
		const a = (i / 40) * Math.PI * 2, x = Math.sin(a) ** 3, y = (13 * Math.cos(a) - 5 * Math.cos(2 * a) - 2 * Math.cos(3 * a) - Math.cos(4 * a)) / 16;
		c[i ? 'lineTo' : 'moveTo'](x * s, y * s);
	}
};
const starPath = (c, s, n, inner) => {
	for (let i = 0; i <= n * 2; i++) {
		const a = (i / n) * Math.PI, r = i % 2 ? inner * s : s;
		c[i ? 'lineTo' : 'moveTo'](Math.sin(a) * r, Math.cos(a) * r);
	}
};
const shape = draw => { const s = new THREE.Shape(); draw(s); return s; };
const thick = (s, depth, bevel) => new THREE.ExtrudeGeometry(s, { depth, bevelEnabled: true, bevelSize: bevel, bevelThickness: bevel, bevelSegments: 2 }).translate(0, 0, -depth / 2);

// a painted wall, in studs: x from the middle, y from the floor up
function painted(wide, low, high, draw) {
	const tall = high - low, k = Math.min(2048 / wide, 1024 / tall), cv = document.createElement('canvas');
	cv.width = wide * k;
	cv.height = tall * k;
	const c = cv.getContext('2d'), fill = (x, y, turn, alpha, make) => { c.save(); c.translate((x + wide / 2) * k, (high - y) * k); c.rotate(-turn * D); c.scale(k, k); c.globalAlpha = alpha; make(); c.restore(); };
	draw({
		wash(...stops) {
			const g = c.createLinearGradient(0, 0, 0, cv.height);
			stops.forEach(([y, color]) => g.addColorStop(Math.min(1, Math.max(0, (high - y) / tall)), color));
			c.fillStyle = g;
			c.fillRect(0, 0, cv.width, cv.height);
		},
		rect: (x, y, w, h, color, alpha = 1, turn = 0) => fill(x, y, turn, alpha, () => { c.fillStyle = color; c.fillRect(-w / 2, -h / 2, w, h); }),
		oval: (x, y, w, h, color, alpha = 1, turn = 0) => fill(x, y, turn, alpha, () => { c.fillStyle = color; c.beginPath(); c.ellipse(0, 0, w / 2, h / 2, 0, 0, 7); c.fill(); }),
		glow: (x, y, w, h, color, alpha = 1, turn = 0) => fill(x, y, turn, alpha, () => {
			c.scale(w / 2, h / 2);
			const g = c.createRadialGradient(0, 0, 0, 0, 0, 1);
			g.addColorStop(0, color);
			g.addColorStop(.35, color + 'b0');
			g.addColorStop(.7, color + '38');
			g.addColorStop(1, color + '00');
			c.fillStyle = g;
			c.beginPath();
			c.arc(0, 0, 1, 0, 7);
			c.fill();
		}),
		heart: (x, y, s, color, alpha = 1, turn = 0) => fill(x, y, turn, alpha, () => { c.fillStyle = color; c.scale(1, -1); c.beginPath(); heartPath(c, s / 2); c.fill(); }),
	});
	const t = new THREE.CanvasTexture(cv);
	t.colorSpace = THREE.SRGBColorSpace;
	t.anisotropy = 4;
	return t;
}

// ---------------------------------------------------------------- solid pieces
const matte = (color, more) => new THREE.MeshStandardMaterial({ color, roughness: .86, ...more });
const plain = (color, more) => new THREE.MeshBasicMaterial({ color, side: THREE.DoubleSide, ...more });
const mesh = (g, m, x = 0, y = 0, z = 0, shade = true) => { const o = new THREE.Mesh(g, m); o.position.set(x, y, z); o.castShadow = o.receiveShadow = shade; return o; };
const box = (w, h, d, m, x, y, z) => mesh(new THREE.BoxGeometry(w, h, d), m, x, y, z);
const drum = (r, h, m, x, y, z, lie) => { const o = mesh(new THREE.CylinderGeometry(r, r, h, 28), m, x, y, z); if (lie) o.rotation.x = Math.PI / 2; return o; };
const ball = (r, m, x, y, z, sx = 1, sy = 1, sz = 1) => { const o = mesh(new THREE.SphereGeometry(r, 20, 14), m, x, y, z); o.scale.set(sx, sy, sz); return o; };
const turned = (o, x, y, z) => { o.rotation.set(x * D, y * D, z * D); return o; };
const group = (...parts) => { const g = new THREE.Group(); g.add(...parts.flat(3)); return g; };

const TOOLS = {
	guitar: (color = '#7d2f2a') => {
		const wood = matte(color), dark = matte('#2a2320'), pale = matte('#d9cfb8'), neck = matte('#7c5a3a');
		return group(turned(group(drum(.62, .26, wood, .35, -.05, 0, true), drum(.5, .26, wood, -.42, .02, 0, true), box(.7, .8, .25, wood, 0, 0, 0), turned(box(.5, .3, .25, wood, -.72, .42, 0), 0, 0, 24), turned(box(.42, .26, .25, wood, -.66, -.42, 0), 0, 0, -24),
			box(.62, .42, .03, pale, .12, -.18, -.15), box(.14, .4, .06, dark, .42, 0, -.16), box(.12, .36, .06, dark, -.16, 0, -.16),
			box(2.5, .17, .14, neck, -1.75, .02, -.06), box(2.5, .13, .03, dark, -1.75, .02, -.14), many(9, i => box(.025, .15, .02, pale, -.75 - i * .25, .02, -.155)), box(.55, .26, .12, wood, -3.2, .06, -.05), many(4, i => box(.05, .1, .05, pale, -3.02 - i * .12, .24, -.05))), 0, 0, -22));
	},
	bass: () => TOOLS.guitar('#c9bfa6'),
	drums: () => {
		const shell = matte('#5f2a2c'), skin = matte('#e4ddcd'), steel = matte('#8d9296', { roughness: .45, metalness: .5 }), brass = matte('#b99a4e', { roughness: .4, metalness: .55 });
		const tom = (r, h, x, y, z, lean) => turned(group(drum(r, h, shell, 0, 0, 0), drum(r * .98, .04, skin, 0, h / 2 + .01, 0), many(6, i => box(.05, h * .8, .05, steel, Math.sin(i * 1.05) * r, 0, Math.cos(i * 1.05) * r))), lean, 0, 0).translateX(x).translateY(y).translateZ(z);
		const plate = (x, y, z, lean) => [box(.06, y, .06, steel, x, y / 2, z), turned(drum(.72, .03, brass, x, y, z), lean, 0, lean / 2)];
		return group(drum(1.15, .95, shell, 0, 1.15, -2.1, true), drum(1.08, .06, skin, 0, 1.15, -2.6, true), tom(.52, .5, -.6, 2.5, -1.9, 0), tom(.52, .5, .6, 2.5, -1.9, 0), tom(.6, .4, 1.55, 1.75, -1.2, 0), tom(.7, .95, -1.6, 1.2, -1.1, 0), plate(1.9, 3.5, -2, -14), plate(-1.95, 3.7, -1.9, -16));
	},
	organ: () => {
		const wood = matte('#5d3524'), top = matte('#3f2419'), white = matte('#e9e3d5'), black = matte('#1d1a19');
		return group(box(3.7, 1.35, 1.3, wood, 0, 1.55, -1.95), box(3.9, .16, 1.5, top, 0, 2.28, -1.95), box(3.4, .1, .5, white, 0, 2.4, -1.5), many(14, i => i % 7 === 2 || i % 7 === 6 ? [] : box(.1, .08, .28, black, -1.5 + i * .23, 2.47, -1.62)), box(3.5, .5, .5, wood, 0, 2.6, -2.35), [-1.6, 1.6].map(x => box(.25, 1.5, .9, top, x, .75, -1.95)), box(3.1, .1, .5, top, 0, .55, -1.95));
	},
	mic: () => group(drum(.12, 1.0, matte('#26292c'), 0, .1, 0), drum(.16, .09, matte('#8f9599'), 0, .62, 0), ball(.24, matte('#62696d'), 0, .82, 0)),
	stand: () => group(drum(.55, .07, matte('#26292c'), 0, .04, 0), box(.07, 3.6, .07, matte('#3a3f42'), 0, 1.85, 0), turned(group(drum(.11, .7, matte('#26292c'), 0, 0, 0), ball(.22, matte('#62696d'), 0, .45, 0)).translateY(3.75).translateZ(.1), -62, 0, 0)),
	berry: () => group(mesh(new THREE.LatheGeometry([[0, -.5], [.12, -.44], [.24, -.26], [.33, 0], [.33, .16], [.24, .28], [0, .32]].map(p => new THREE.Vector2(...p)), 18), matte('#a92b2c', { roughness: .5 })),
		many(5, i => { const l = mesh(new THREE.ConeGeometry(.1, .36, 4), matte('#4c7a3a'), Math.sin(i * 1.257) * .17, .33, Math.cos(i * 1.257) * .17); l.rotation.set(1.25 * Math.cos(i * 1.257), 0, -1.25 * Math.sin(i * 1.257)); return l; }),
		many(16, i => { const y = .16 - (i % 4) * .15, a = i * 2.4, r = [.33, .32, .25, .15][i % 4]; return box(.04, .07, .04, matte('#e3c06a'), Math.sin(a) * r, y, Math.cos(a) * r); })),
	star: () => group(mesh(thick(shape(s => starPath(s, .47, 5, .5)), .1, .035), matte('#d9ad3a'))),
};
const STARS = ['#d9ad3a', '#a58bc4', '#7c4a35'];

// ---------------------------------------------------------------- the sets
// Built in the space of the shot: x to the right of the picture, y up, z toward the camera, the dancer at 0.
// light: key = where it comes from, k = how strong, c = colour, amb = the light that is everywhere, sky / low = its colours
// dark = how much the corners darken
const wallOf = (g, map, wide, low, high, z, lit = true) => { const m = mesh(new THREE.PlaneGeometry(wide, high - low), lit ? matte('#ffffff', { map, roughness: 1 }) : plain('#ffffff', { map }), 0, (low + high) / 2, z, false); m.receiveShadow = lit; g.add(m); return m; };
const floorOf = (g, color, y = .02) => { const f = mesh(new THREE.PlaneGeometry(90, 90), matte(color, { roughness: 1 }), 0, y, 0, false); f.rotation.x = -Math.PI / 2; f.receiveShadow = true; g.add(f); return f; };
const speckled = (p, n, color, w, y0, y1) => many(n, i => p.oval((rnd(i) - .5) * w, y0 + rnd(i + 70) * (y1 - y0), .12 + rnd(i + 7) * .3, .1 + rnd(i + 3) * .2, color, .55 + rnd(i + 5) * .35, rnd(i) * 180));
const clouds = (p, list) => list.forEach(([x, y, s, tone = '#e9efec'], n) => {
	many(9, i => p.glow(x + (rnd(n * 20 + i) - .5) * 9 * s, y - .6 * s + (rnd(n * 20 + i + 9) - .5) * 1.2 * s, (4 + rnd(i + n) * 4) * s, (1 + rnd(i + n + 3)) * s, '#8fa9ad', .75));
	many(11, i => p.glow(x + (rnd(n * 30 + i + 50) - .5) * 8.5 * s, y + (rnd(n * 30 + i + 80) - .35) * 1.3 * s, (3 + rnd(i + n + 5) * 4) * s, (.8 + rnd(i + n + 7) * 1.1) * s, tone, .85));
});
const SETS = {
	sonho: {
		light: { key: [2, 9, 12], k: 1.6, c: '#fff4f8', amb: 2.4, sky: '#ffffff', low: '#f0d5e4' }, dark: .12,
		build(g) {
			wallOf(g, painted(48, -7, 17, p => {
				p.wash([17, '#efe0ee'], [6, '#fbf3f4'], [-7, '#efdccb']);
				[[-13, 12, 22, 16, '#c77fc0'], [14, 13, 20, 15, '#8d74bd'], [-15, 0, 20, 18, '#e0bd58'], [15, -1, 22, 16, '#d57bb0'], [7, 4, 12, 9, '#e7cf7e'], [-5, 9, 14, 7, '#b58fd2'], [0, 4, 17, 15, '#ffffff'], [0, 5, 11, 11, '#ffffff']].forEach(q => p.glow(...q, .72));
				many(70, i => p.heart(-23 + (i % 10) * 5.1 + (Math.floor(i / 10) % 2) * 2.5, -5 + Math.floor(i / 10) * 3.3, 1.0, '#b64c9c', .13));
			}), 48, -7, 17, -7, false);
		},
	},
	noite: {
		light: { key: [-1.5, 11, 8], k: 2.7, c: '#f4f1ea', amb: .8, sky: '#8ea3a6', low: '#0f1414' }, dark: .55,
		build(g) {
			wallOf(g, painted(48, 0, 22, p => { p.wash([22, '#050708'], [0, '#0b0f10']); p.glow(0, 4, 26, 14, '#16201f', .9); }), 48, 0, 22, -11, false);
			floorOf(g, '#15191a');
			const pool = mesh(new THREE.PlaneGeometry(13, 13), plain('#ffffff', { map: painted(12, 0, 12, p => p.glow(0, 6, 12, 12, '#c9d3cd', .5)), transparent: true, depthWrite: false, opacity: .5 }), 0, .04, 0, false);
			pool.rotation.x = -Math.PI / 2;
			const teal = [matte('#2b7f72', { emissive: '#12423b' }), matte('#5ab7a4', { emissive: '#1d5a4f' })], cord = matte('#1f4f48'), star = thick(shape(s => starPath(s, .42, 5, .45)), .08, .03), hung = [];
			many(17, i => { const x = -10.5 + i * 1.3 + rnd(i) * .7, z = -1.5 - rnd(i + 4) * 7.5, y = 6.2 + rnd(i + 8) * 3.4, s = mesh(star, teal[i % 2], 0, 0, 0); const h = group(box(.025, 14, .025, cord, 0, 7, 0), s); s.position.y = -.35; h.position.set(x, y, z); hung.push(h); });
			g.add(pool, ...hung);
			return t => hung.forEach((h, i) => { h.rotation.y = t * (i % 2 ? .8 : -.6) + i; h.children[1].rotation.z = Math.sin(t * 2 + i) * .15; });
		},
	},
	aurora: {
		light: { key: [-3, 9, 7], k: 2.3, c: '#d7efe8', amb: 1.0, sky: '#4c9c90', low: '#0d2f2c' }, dark: .5,
		build(g) {
			wallOf(g, painted(48, -7, 17, p => { p.wash([17, '#04100f'], [5, '#0f3a37'], [-7, '#04100f']); [[-9, 8, 20, 10], [10, 4, 22, 9], [2, 10, 18, 7], [-4, 1, 20, 7]].forEach(q => p.glow(...q, '#1d6d64', .85)); }), 48, -7, 17, -13, false);
			const tones = [plain('#2f8f80'), plain('#79c6b5'), plain('#d5ebe3')], rays = many(110, i => { const r = mesh(new THREE.BoxGeometry(.06, .06, 2.6 + rnd(i) * 3), tones[i % 7 === 0 ? 2 : i % 3 === 0 ? 1 : 0], 0, 0, 0, false); g.add(r); return r; });
			return (t, s) => rays.forEach((r, i) => { // they run past the camera while it backs away
				const a = rnd(i + 30) * 6.283, w = (rnd(i + 60) + s * 1.5) % 1, far = 2.4 + rnd(i + 90) * 7;
				r.position.set(Math.cos(a) * far, 4 + Math.sin(a) * far, -12 + w * 20);
				r.scale.set(.5 + w, .5 + w, 1);
			});
		},
	},
	mostarda: {
		light: { key: [-5, 8.5, 9], k: 2.7, c: '#fff1d2', amb: 1.15, sky: '#fff3d8', low: '#9a7a35' }, dark: .3,
		build(g) {
			wallOf(g, painted(48, 0, 18, p => { p.wash([18, '#a97f28'], [8, '#c9a045'], [0, '#b98f36']); p.glow(1, 5, 24, 15, '#e0bd68', .75); speckled(p, 120, '#8a651c', 46, .5, 17); }), 48, 0, 18, -2.6);
			floorOf(g, '#b08838');
			const lip = matte('#d9b765');
			g.add(box(48, .5, .3, lip, 0, .25, -2.45));
		},
	},
	creme: {
		light: { key: [4, 10, 8], k: 2.3, c: '#fff6de', amb: 1.5, sky: '#fffaf0', low: '#cbb260' }, dark: .22,
		build(g) {
			wallOf(g, painted(40, -2, 16, p => { p.wash([16, '#a88b22'], [6, '#c9aa3e'], [-2, '#d8c069']); p.glow(0, 5, 22, 12, '#e2cb74', .8); speckled(p, 90, '#94761a', 38, 2, 15); p.rect(0, 15, 40, 1.8, '#efe5c8'); }), 40, -2, 16, -4);
			floorOf(g, '#e9dfc4');
			const foam = matte('#f3ecd9'), more = matte('#e6dbbd'), drops = many(26, i => { const d = ball(.09 + rnd(i) * .13, foam, 0, 0, 0); d.castShadow = false; g.add(d); return d; });
			g.add(...many(30, i => { const a = -1 + (i / 29) * 2, back = i % 2, r = .75 + rnd(i) * .75; return ball(r, i % 3 ? foam : more, a * 9 + rnd(i + 2) * .6, .1 + rnd(i + 5) * .35, back ? -2.6 + rnd(i) * .5 : 2.1 + Math.abs(a) * -.8, 1.1, .8, 1); }));
			return (t, s) => drops.forEach((d, i) => { const w = s * 2.1 + rnd(i) * .5, side = i % 2 ? 1 : -1, out = 2.2 + rnd(i + 3) * 4; d.position.set(side * (out + w * 2), Math.max(.2, 1 + w * (5 + rnd(i + 6) * 4) - 7 * w * w), -1.5 + rnd(i + 9) * 2.4); });
		},
	},
	estudio: {
		light: { key: [-5, 13, 10], k: 1.9, c: '#ffffff', amb: 1.95, sky: '#ffffff', low: '#d8d5cf' }, dark: .16,
		build(g) {
			wallOf(g, painted(60, 0, 24, p => { p.wash([24, '#d3d3d1'], [10, '#f1f1ef'], [0, '#dededb']); [[-15, 7.5, 5.5, '#c4868a', -8], [15, 7.5, 5.5, '#c4868a', 8], [-15, 7.4, 4.2, '#d9a5a4', -8], [15, 7.4, 4.2, '#d9a5a4', 8]].forEach(([x, y, s, c, r]) => p.heart(x, y, s, c, .9, r)); }), 60, 0, 24, -9);
			floorOf(g, '#d9d8d4');
			g.add(group(box(12.5, 1.7, 4.8, matte('#eceae5'), 0, .85, -4.9), box(12.7, .14, 5, matte('#bdb8ae'), 0, 1.68, -4.9), many(9, i => box(.05, 1.5, .06, matte('#d3cec4'), -5.6 + i * 1.4, .85, -2.5))));
		},
	},
	ceu: {
		light: { key: [6, 9, -3], k: 2.4, c: '#eef5ee', amb: 1.25, sky: '#a9cfd0', low: '#2c3b2a' }, dark: .34,
		build(g) {
			const sky = wallOf(g, painted(190, -8, 34, p => { p.wash([34, '#1a4a57'], [16, '#3c7a7e'], [2, '#7fb0a9'], [-8, '#7fb0a9']); clouds(p, [[-34, 19, 2.6], [-8, 23, 2.8], [20, 18, 2.6], [44, 23, 2.8], [-20, 11, 1.7], [6, 12.5, 1.9], [32, 9.5, 1.6], [-46, 9, 1.6], [-4, 6.5, 1.2], [18, 5.5, 1.1], [68, 20, 2.6], [-62, 22, 2.8], [58, 11, 1.8], [-72, 11, 1.7], [84, 13, 2]]); }), 190, -8, 34, -34, false);
			const grass = matte('#26351f', { roughness: 1 }), light = matte('#c3bd93');
			g.add(ball(40, grass, 6, -39.95, -4, 1.5, 1, 1), ball(30, matte('#2f4227', { roughness: 1 }), -26, -28.4, -22, 1.6, 1, .7), turned(box(60, .05, 1.6, light, 14, .35, -19), 0, 6, 1.5));
			g.add(...many(60, i => turned(box(.05, .35 + rnd(i) * .5, .05, i % 3 ? matte('#3a4d2a') : matte('#55653a'), (rnd(i + 1) - .5) * 22, .12, -5 + rnd(i + 2) * 8), 0, 0, -24 - rnd(i) * 20)));
			return t => (sky.position.x = ((t * 1.6) % 12) - 6);
		},
	},
	mar: {
		light: { key: [5, 8, 1], k: 2.2, c: '#e6eff0', amb: 1.15, sky: '#a8c3ca', low: '#23404c' }, dark: .42,
		build(g) {
			wallOf(g, painted(96, -4, 20, p => { p.wash([20, '#7f979e'], [9, '#c5d1d2'], [6.4, '#3b6272'], [-4, '#122c38']); clouds(p, [[-12, 14, 1.3], [12, 12, 1.5], [-34, 13, 1.6], [34, 14, 1.4]]); many(60, i => p.glow((rnd(i) - .5) * 94, 6.2 - rnd(i + 4) * 7, 4 + rnd(i) * 4, .25, '#a8c6c9', .5)); }), 96, -4, 20, -14, false);
			const dots = many(30, i => { const d = mesh(new THREE.CircleGeometry(.3 + rnd(i) * .5, 28), plain(i % 3 ? '#9fc0c5' : '#dfe9e4', { transparent: true, opacity: .1 + rnd(i + 5) * .16, depthWrite: false }), (rnd(i + 8) - .5) * 20, 1 + rnd(i + 12) * 4.6, -4 - rnd(i + 3) * 7, false); g.add(d); return d; });
			return t => dots.forEach((d, i) => (d.position.y += 0, d.scale.setScalar(1 + Math.sin(t * 3 + i) * .06)));
		},
	},
	anil: {
		light: { key: [7, 5, 7], k: 2.6, c: '#dbe7ec', amb: 1.3, sky: '#456f88', low: '#0b1b26' }, dark: .5,
		build(g) {
			wallOf(g, painted(60, -8, 22, p => { p.wash([22, '#081826'], [9, '#123a50'], [2, '#2a5c66'], [-8, '#0c1f28']); [[16, 5, 12, 1.6], [10, 3, 16, 1.4], [20, 2, 10, 1], [-14, 3, 14, 1.1]].forEach(([x, y, w, h]) => { p.glow(x, y, w, h * 2, '#5d7d68', .7); p.glow(x + 1, y + .2, w * .5, h, '#c6c98f', .8); }); many(40, i => p.oval((rnd(i) - .5) * 58, 9 + rnd(i + 40) * 12, .1, .1, '#cfe0e4', .5)); }), 60, -8, 22, -18, false);
		},
	},
	bolo: {
		light: { key: [-5, 10, 10], k: 2.4, c: '#ffefd4', amb: 1.3, sky: '#fff1dc', low: '#8a6428' }, dark: .3,
		build(g) {
			const crumb = map => matte('#ffffff', { map, roughness: 1 }), sponge = (a, b) => painted(40, 0, 6, p => { p.wash([6, a], [0, b]); many(170, i => p.oval((rnd(i) - .5) * 40, rnd(i + 90) * 6, .1 + rnd(i + 4) * .3, .08 + rnd(i + 6) * .16, i % 3 ? '#8a601f' : '#e0bb74', .4, rnd(i) * 90)); });
			const low = crumb(sponge('#b98a3e', '#a8782f')), up = crumb(sponge('#8d5f28', '#a97a38')), cream = matte('#f0e2c2'), z = -3.4;
			g.add(mesh(new THREE.BoxGeometry(46, 2.4, 2), low, 0, 1.2, z), mesh(new THREE.BoxGeometry(46, 6, 2), up, 0, 10.4, z), box(46, 5, 1.6, cream, 0, 4.9, z));
			g.add(...many(16, i => ball(1.1 + rnd(i) * .5, cream, -21 + i * 2.8, 7.4 - rnd(i + 3) * .35, z + .75, 1.5, .55, .5)), ...many(16, i => ball(1.1 + rnd(i + 5) * .4, cream, -20 + i * 2.8, 2.45 + rnd(i + 8) * .2, z + .75, 1.5, .45, .5)));
			// cut strawberries pressed into the cream
			const skin = matte('#9c3b38'), flesh = matte('#d79a8c'), heart = matte('#efdcc8'), seed = matte('#e9c4b4');
			g.add(...many(9, i => turned(group(ball(1.5, skin, 0, 0, 0, 1, 1.12, .3), ball(1.32, flesh, 0, -.02, .12, 1, 1.12, .3), ball(.62, heart, 0, -.05, .36, .8, 1.35, .2), many(14, k => turned(box(.045, .5, .04, seed, 0, 0, 0), 0, 0, -k * 25.7).translateY(.98).translateZ(.44))).translateX(-16.4 + i * 4.1).translateY(4.75).translateZ(z + .8), 0, 0, (rnd(i) - .5) * 16)));
			floorOf(g, '#a97c35');
			g.add(box(46, .3, 1.2, matte('#d8bb7a'), 0, .15, z + 1.4));
		},
	},
	listras: {
		light: { key: [-6, 7, 9], k: 3.1, c: '#fff6ee', amb: 1.0, sky: '#ffffff', low: '#b6a6c0' }, dark: .3,
		build(g) {
			wallOf(g, painted(40, 0, 16, p => { p.wash([16, '#e6dfe6'], [0, '#d6ccd8']); many(25, i => (p.rect(-19.2 + i * 1.6, 8, .78, 16, i % 2 ? '#8567a0' : '#9177aa'), p.rect(-19.2 + i * 1.6 + .3, 8, .08, 16, '#6f5389', .4))); many(26, i => p.glow((rnd(i) - .5) * 40, rnd(i + 5) * 16, 5, 7, i % 2 ? '#ffffff' : '#77608a', .16)); }), 40, 0, 16, -1.7);
			floorOf(g, '#a598b0');
		},
	},
	rosa: {
		light: { key: [-6.5, 6.5, 8], k: 3.1, c: '#fff1ea', amb: 1.0, sky: '#ffeae4', low: '#b57f7c' }, dark: .34,
		build(g) {
			wallOf(g, painted(40, 0, 16, p => { p.wash([16, '#cf938f'], [0, '#c07d7a']); p.glow(-3, 6, 22, 16, '#efc3ba', .85); many(40, i => p.glow((rnd(i) - .5) * 38, rnd(i + 5) * 16, 4 + rnd(i) * 4, 3, i % 2 ? '#f3d2c8' : '#a96664', .14)); }), 40, 0, 16, -1.5);
			floorOf(g, '#a96b69');
		},
	},
	amarelo: {
		light: { key: [-5.5, 7, 8], k: 3.0, c: '#fff3cf', amb: .9, sky: '#fff0c0', low: '#6b571b' }, dark: .62,
		build(g) {
			wallOf(g, painted(40, 0, 16, p => { p.wash([16, '#8d7625'], [0, '#6e5a1a']); p.glow(0, 5, 20, 15, '#e3cf6d', .95); many(30, i => p.glow((rnd(i) - .5) * 38, rnd(i + 5) * 16, 5, 3, '#4b3b0f', .16)); }), 40, 0, 16, -1.7);
			floorOf(g, '#6e5a1a');
		},
	},
};

// ---------------------------------------------------------------- the last step: blur of the moves, the next picture, dark corners
const LENS = {
	vertexShader: 'varying vec2 at; void main() { at = uv; gl_Position = vec4(position.xy, 0., 1.); }',
	fragmentShader: `varying vec2 at; uniform sampler2D now, next; uniform float zoom, pan, dark, darkNext, w; uniform int kind;
vec3 moved(sampler2D map, vec2 p, float z, vec2 by) {
	if (abs(z) + abs(by.x) + abs(by.y) < .004) return texture2D(map, p).rgb;
	vec3 sum = vec3(0.); float all = 0., grain = fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453) * .7;
	for (int i = 0; i < 18; i++) {
		float s = (float(i) + grain) / 18. - .5, k = 1. - abs(s) * .9;
		sum += texture2D(map, clamp((p - .5) * (1. + z * s) + .5 + by * s, .002, .998)).rgb * k; all += k;
	}
	return sum / all;
}
vec3 corners(vec3 c, vec2 p, float d) { vec2 q = (p - .5) * vec2(1.25, 1.1); return c * (1. - d * smoothstep(.22, .95, length(q) * 1.25)); }
void main() {
	vec2 slide = kind == 2 ? vec2(0., w) : vec2(0.);
	float rush = kind == 0 ? 0. : 4. * w * (1. - w);
	vec3 c = corners(moved(now, at - slide, zoom + (kind == 1 ? rush * .12 : 0.), vec2(pan, kind == 2 ? rush * .22 : 0.)), at - slide, dark);
	if (kind == 1) { // opens from the middle
		vec2 q = abs(at - .5), h = vec2(mix(.1, .53, w)); vec2 e = smoothstep(h, h - .012, q);
		vec2 p = (at - .5) / (h * 2.) + .5;
		c = mix(c * (1. - .3 * w), corners(moved(next, p, rush * .1, vec2(0.)), p, darkNext), e.x * e.y * smoothstep(0., .12, w));
	} else if (kind == 2) { // comes up from below
		vec2 p = at + vec2(0., 1. - w);
		if (p.y < 1.) c = corners(moved(next, p, 0., vec2(0., rush * .22)), p, darkNext);
	} else if (kind == 3) { // closes in from the sides
		float h = mix(.52, .0, w), e = smoothstep(h - .015, h + .015, abs(at.x - .5));
		c = mix(c, corners(moved(next, at, 0., vec2(rush * .16, 0.)), at, darkNext), e);
	}
	c = mix(vec3(dot(c, vec3(.299, .587, .114))), c, .9);
	c = c * c * (3. - 2. * c) * .28 + c * .72;
	gl_FragColor = vec4(c, 1.);
	#include <colorspace_fragment>
}`,
};

export async function cena({ scene, rig }) {
	const pageLights = scene.children.filter(o => o.isLight), stagehand = new THREE.Group(), free = [];
	scene.add(stagehand);
	// ------------------------------------------------ characters: the one who dances first, the rest as they arrive
	const rigs = {}, bodies = {};
	let who = CAST[0][0];
	const bring = async name => {
		rigs[name] = await loadRig(`elenco/${name}.glb`);
		bodies[name] = body(rigs[name]);
		bodies[name].group.visible = false;
		scene.add(bodies[name].group);
	};
	await bring(who);
	const rest = Promise.all(CAST.slice(1).map(([n]) => bring(n))).catch(() => {});
	for (const m of Object.values(rig)) m.visible = false;
	// slot 0 = the dancer; then the others, the smallest first
	const slots = () => [who, ...CAST.map(c => c[0]).filter(n => n !== who && bodies[n]).sort((a, b) => (rigs[a].size < 1 ? 0 : 1) - (rigs[b].size < 1 ? 0 : 1))];

	// ------------------------------------------------ light of the sets
	const key = new THREE.DirectionalLight('#ffffff', 2), air = new THREE.HemisphereLight('#ffffff', '#888888', 1);
	key.castShadow = true;
	key.shadow.mapSize.set(2048, 2048);
	key.shadow.radius = 4;
	key.shadow.bias = -.0006;
	key.shadow.normalBias = .03;
	Object.assign(key.shadow.camera, { left: -10, right: 10, top: 10, bottom: -8, near: 1, far: 40 });
	stagehand.add(key, key.target, air);
	const built = {}, setOf = name => {
		if (built[name]) return built[name];
		const g = new THREE.Group(), live = SETS[name].build(g);
		scene.add(g);
		return (built[name] = { g, live });
	};

	// ------------------------------------------------ props, in the hands or beside the others
	const props = {}, tool = (name, slot) => (props[name + slot] ??= (o => (scene.add(o), o))(TOOLS[name]()));
	const hand = V(0, 0, 0), aim = V(0, 0, 0), q = new THREE.Quaternion(), one = V(0, 0, 0), UP = V(0, 1, 0);
	function hold(name, arm, kind, parts, size, slot) {
		const g = tool(name, slot);
		g.visible = true;
		g.scale.setScalar(size);
		if (arm === 'Torso') {
			parts.Torso.decompose(aim, q, one);
			g.quaternion.copy(q);
			g.position.copy(V(.1, -.55, -.8).applyMatrix4(parts.Torso));
			return;
		}
		hand.set(0, -1, 0).applyMatrix4(parts[arm]);
		parts.Head.decompose(aim, q, one);
		if (name === 'mic') {
			aim.add(V(0, -.2, -.95).applyQuaternion(q).multiplyScalar(size)).sub(hand).normalize();
			g.quaternion.setFromUnitVectors(UP, aim);
			g.position.copy(hand).addScaledVector(aim, .15 * size);
		} else {
			if (name === 'star') g.children[0].material.color.set(STARS[kind]);
			g.quaternion.copy(q);
			g.position.copy(hand).add((name === 'star' ? V(.3, .74, -.12) : V(0, .5, -.05)).applyQuaternion(q).multiplyScalar(size));
		}
	}
	// ------------------------------------------------ cloth
	const [NU, NV] = CLOTH, sheet = new THREE.PlaneGeometry(1, 1, NU, NV), cloth = mesh(sheet, matte('#ece7db', { side: THREE.DoubleSide, roughness: 1, emissive: '#6f6b62' }));
	cloth.frustumCulled = false;
	scene.add(cloth);
	function wind(t, parts) {
		const c = clothAt(t);
		cloth.visible = !!c;
		if (!c) return;
		const ends = ['RightArm', 'LeftArm'].map(a => hand.set(0, -.9, 0).applyMatrix4(parts[a]).toArray()), a = sheet.attributes.position;
		for (let j = 0; j <= NV; j++) for (let i = 0; i <= NU; i++) a.setXYZ(j * (NU + 1) + i, ...clothPoint(c, i / NU, j / NV, t, ends));
		a.needsUpdate = true;
		sheet.computeVertexNormals();
	}
	// ------------------------------------------------ hearts
	const GEO = { heart: new THREE.ShapeGeometry(shape(s => heartPath(s, .5))), dash: new THREE.PlaneGeometry(1, 1), spark: new THREE.ShapeGeometry(shape(s => starPath(s, .5, 4, .13))) };
	const mats = {}, pool = [], field = new THREE.Group();
	scene.add(field);
	function hearts(list, yaw, size) {
		field.rotation.y = yaw + Math.PI;
		field.scale.setScalar(size);
		list.forEach(([kind, x, y, z, s, turn, color, long], i) => {
			const m = (pool[i] ??= field.add(new THREE.Mesh()).children.at(-1));
			m.visible = s > .01;
			m.geometry = GEO[kind];
			m.material = mats[color] ??= plain(color);
			m.position.set(x, y, z);
			m.rotation.z = turn * D;
			m.scale.set(Math.max(long ?? s, .001), Math.max(s, .001), 1);
		});
		for (let i = list.length; i < pool.length; i++) pool[i].visible = false;
	}

	// ------------------------------------------------ puts everything in its place for shot i at time t (i = null: seen from outside)
	const camera = new THREE.PerspectiveCamera(FOV, 1, .1, 200);
	const dir = (a, up) => V(-Math.sin(a * D) * Math.cos(up * D), Math.sin(up * D), -Math.cos(a * D) * Math.cos(up * D));
	function arrange(i, t, aspect) {
		const s = i === null ? null : SHOTS[i], f = t * FPS, order = slots(), pose = poseAt(f), solo = order[s?.who ?? 0] ?? who, lead = bodies[solo], k = lead.size;
		for (const b of Object.values(bodies)) b.group.visible = false;
		for (const p of Object.values(props)) p.visible = false;
		for (const b of Object.values(built)) b.g.visible = false;
		lead.group.visible = true;
		lead.set(pose);
		for (const [name, arm, , , kind] of propsAt(t)) {
			hold(name, arm, kind, lead.parts, k, 0);
			if (name === 'star') tool(name, 0).position.add(V(.15, .62, -1).multiplyScalar(CAST.find(q => q[0] === solo)[4] ?? 0).applyQuaternion(q)); // in front of a round head
		}
		wind(t, lead.parts);
		const base = s ? (s.from.a + s.to.a) / 2 : 0, tall = k === 1 ? Math.max(1, (lead.top - .35) / 5.15) : lead.top / 5.15; // the camera goes by how high the head is
		hearts(fxAt(t), base * D, k);
		stagehand.visible = !!s;
		for (const o of [...free, ...pageLights]) o.visible = !s;
		if (!s) return;
		for (const c of castAt(s.cast, f)) {
			const name = order[c.slot], b = bodies[name];
			if (!b) continue;
			b.group.visible = true;
			b.set(c.pose, c.x, c.z, c.turn);
			if (c.up) { b.group.position.y = c.up; b.group.updateMatrixWorld(); } else b.group.position.y = 0;
			if (c.tool === 'guitar' || c.tool === 'bass') hold(c.tool, 'Torso', 0, b.parts, b.size, c.slot);
			else if (c.tool) {
				const o = tool(c.tool, c.slot);
				o.visible = true;
				o.position.set(c.x, c.up, c.z);
				o.rotation.y = c.turn * D;
				o.scale.setScalar(b.size === 1 ? 1 : b.size * 1.12);
			}
		}
		if (s.set === 'estudio' && i === SHOTS.findIndex(x => x.set === 'estudio')) { const o = tool('stand', 0); o.visible = true; o.position.set(0, 0, -1.75 * k); o.rotation.y = Math.PI; o.scale.setScalar(k * 1.12); }
		const set = setOf(s.set), l = SETS[s.set].light;
		set.g.visible = true;
		set.g.rotation.y = (s.face ?? base) * D + Math.PI;
		set.live?.(t, t - s.t);
		stagehand.rotation.y = set.g.rotation.y;
		key.position.set(...l.key).multiplyScalar(1.3);
		key.target.position.set(0, 3, 0);
		key.intensity = l.k * 1.22;
		key.color.set(l.c);
		air.intensity = l.amb * 1.2;
		air.color.set(l.sky);
		air.groundColor.set(l.low);
		const c = placeAt(i, t), size = CAST.find(q => q[0] === solo), at = V(c.p[0] * tall, c.p[1] * tall - (c.d < 5 && !s.cast.length ? size[3] ?? 0 : 0), c.p[2] * (s.cast.length ? 1 : tall));
		camera.position.copy(at).addScaledVector(dir(c.a, c.up), s.cast.length ? c.d * Math.max(tall, .95) : c.d * tall + size[2]);
		camera.position.y = Math.max(.3, camera.position.y);
		camera.up.set(0, 1, 0);
		camera.lookAt(at);
		camera.rotateOnWorldAxis(UP, -c.pan * D);
		camera.rotateZ(c.roll * D);
		camera.aspect = aspect;
		// a narrow picture sees a little more, so the group still fits
		camera.fov = 2 * Math.atan(Math.tan((FOV * D) / 2) * Math.max(1, 1.45 / aspect)) / D;
		camera.updateProjectionMatrix();
		return SETS[s.set].dark;
	}

	// ------------------------------------------------ the two pictures and the lens
	const film = () => new THREE.WebGLRenderTarget(4, 4, { type: THREE.HalfFloatType, samples: 4 }), A = film(), B = film();
	const BEHIND = { ceu: 0x4a7f82, mar: 0x35566a, anil: 0x173a4c }; // where a fast turn sees past the painted wall
	const lens = new THREE.ShaderMaterial({ ...LENS, depthTest: false, depthWrite: false, uniforms: { now: { value: A.texture }, next: { value: B.texture }, zoom: { value: 0 }, pan: { value: 0 }, dark: { value: 0 }, darkNext: { value: 0 }, w: { value: 0 }, kind: { value: 0 } } });
	const screen = new THREE.Scene(), flat = new THREE.Camera();
	screen.add(Object.assign(new THREE.Mesh(new THREE.PlaneGeometry(2, 2), lens), { frustumCulled: false }));
	const touch = matchMedia('(pointer: coarse)').matches;
	return {
		hide(...objects) { free.push(...objects); },
		rest,
		who: () => CAST.find(c => c[0] === who)[1],
		change() {
			const here = CAST.map(c => c[0]).filter(n => bodies[n]);
			who = here[(here.indexOf(who) + 1) % here.length];
		},
		// everything drawn once, very small, so the first turn does not stop at each new set
		warm(renderer) {
			for (const s of SHOTS) this.draw(renderer, (s.t + .01) * FPS, { x: 0, y: 0, w: 16, h: 9 });
		},
		outside(f) { arrange(null, f / FPS, 1); },
		draw(renderer, f, view) {
			const t = Math.min(f / FPS, SHOTS.at(-1).t + 9), p = pictureAt(t), u = lens.uniforms, r = Math.min(renderer.getPixelRatio(), touch ? 1.5 : 2), aspect = view.w / view.h, back = [scene.background, scene.fog];
			scene.background = scene.fog = null;
			for (const X of [A, B]) X.setSize(Math.round(view.w * r), Math.round(view.h * r));
			renderer.setScissorTest(false);
			const shoot = (i, time, to) => { const dark = arrange(i, time, aspect); renderer.setRenderTarget(to); renderer.setClearColor(BEHIND[SHOTS[i].set] ?? 0x111514); renderer.clear(); renderer.render(scene, camera); return dark; };
			u.dark.value = shoot(p.shot, t, A);
			u.kind.value = p.next ? { window: 1, rise: 2, sides: 3 }[p.next.kind] : 0;
			u.w.value = p.next?.w ?? 0;
			if (p.next) u.darkNext.value = shoot(p.next.shot, SHOTS[p.next.shot].t + .001, B); // already in the pose it opens with
			u.zoom.value = Math.max(-.5, Math.min(.5, p.blur.zoom * .9));
			u.pan.value = Math.max(-.35, Math.min(.35, p.blur.pan / (FOV * aspect))) * .8;
			renderer.setRenderTarget(null);
			renderer.setViewport(0, 0, innerWidth, innerHeight);
			renderer.setClearColor(0x111514);
			renderer.clear();
			renderer.setViewport(view.x, view.y, view.w, view.h);
			renderer.setScissor(view.x, view.y, view.w, view.h);
			renderer.setScissorTest(true);
			renderer.render(screen, flat);
			renderer.setScissorTest(false);
			[scene.background, scene.fog] = back;
		},
	};
}
