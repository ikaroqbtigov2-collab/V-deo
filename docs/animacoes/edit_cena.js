// What the edit emote needs besides the body: its camera, the painted wall and floor, the props, the scarf, the hearts.
// All of it is a function of the time (see edit.js); this file only draws it.
import * as THREE from './three.module.min.js';
import { cameraAt, propsAt, scarfAt, fxAt, SHOTS, SETS, FOV, FPS } from './edit.js';

const D = Math.PI / 180, WALL = 6; // studs from the dancer to the wall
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

function paint(set) {
	const cv = document.createElement('canvas'), W = (cv.width = 1840), H = (cv.height = 800), c = cv.getContext('2d');
	const wash = c.createLinearGradient(0, 0, 0, H);
	wash.addColorStop(0, set.base[0]);
	wash.addColorStop(1, set.base[1]);
	c.fillStyle = wash;
	c.fillRect(0, 0, W, H);
	for (const [kind, x, y, w, h, color, alpha, turn = 0] of set.shapes) {
		c.save();
		c.translate(x * W, y * H);
		c.rotate(turn * D);
		c.globalAlpha = alpha;
		c.fillStyle = color;
		if (kind === 'r') c.fillRect((-w * W) / 2, (-h * H) / 2, w * W, h * H);
		else {
			c.scale((w * W) / 2, (h * H) / 2);
			c.beginPath();
			if (kind === 'heart') c.scale(1, -1), heartPath(c, 1);
			else if (kind === 'star') starPath(c, 1, 5, .45);
			else c.arc(0, 0, 1, 0, 7);
			if (kind === 'g') {
				const g = c.createRadialGradient(0, 0, 0, 0, 0, 1);
				g.addColorStop(0, color);
				g.addColorStop(.5, color + '88');
				g.addColorStop(1, color + '00');
				c.fillStyle = g;
			}
			c.fill();
		}
		c.restore();
	}
	const t = new THREE.CanvasTexture(cv);
	t.colorSpace = THREE.SRGBColorSpace;
	return t;
}

export function cena({ scene, rig }) {
	const flat = color => new THREE.MeshBasicMaterial({ color, side: THREE.DoubleSide, fog: false, toneMapped: false });
	const matte = color => new THREE.MeshStandardMaterial({ color, roughness: .8 });
	// ------------------------------------------------ set
	const wall = new THREE.Mesh(new THREE.PlaneGeometry(1, 1), flat('#ffffff')), floor = new THREE.Mesh(new THREE.BoxGeometry(60, .06, 60), matte('#ffffff'));
	floor.position.y = .0;
	floor.receiveShadow = true;
	const paints = {};
	scene.add(wall, floor);
	// ------------------------------------------------ props
	const props = {}, part = (g, m, x, y, z) => { const o = new THREE.Mesh(g, m); o.position.set(x, y, z); o.castShadow = true; return o; };
	const group = (...parts) => { const g = new THREE.Group(); g.add(...parts); g.visible = false; scene.add(g); return g; };
	props.mic = group(part(new THREE.CylinderGeometry(.13, .1, 1.05, 12), matte('#26292c'), 0, .1, 0), part(new THREE.CylinderGeometry(.17, .17, .1, 12), matte('#8f9599'), 0, .64, 0), part(new THREE.SphereGeometry(.25, 14, 10), matte('#6d7377'), 0, .84, 0));
	const seeds = Array.from({ length: 16 }, (_, i) => { const y = .16 - (i % 4) * .15, a = i * 2.4, r = [.33, .32, .25, .15][i % 4]; return part(new THREE.BoxGeometry(.04, .07, .04), matte('#e3c06a'), Math.sin(a) * r, y, Math.cos(a) * r); });
	props.berry = group(part(new THREE.LatheGeometry([[0, -.5], [.12, -.44], [.24, -.26], [.33, 0], [.33, .16], [.24, .28], [0, .32]].map(p => new THREE.Vector2(...p)), 14), matte('#b3322f'), 0, 0, 0),
		...Array.from({ length: 5 }, (_, i) => { const l = part(new THREE.ConeGeometry(.1, .36, 4), matte('#4c7a3a'), Math.sin(i * 1.257) * .17, .33, Math.cos(i * 1.257) * .17); l.rotation.set(1.25 * Math.cos(i * 1.257), 0, -1.25 * Math.sin(i * 1.257)); return l; }), ...seeds);
	const starGeo = new THREE.ExtrudeGeometry(shape(s => starPath(s, .52, 5, .5)), { depth: .12, bevelEnabled: true, bevelSize: .04, bevelThickness: .04, bevelSegments: 2 });
	props.star = group(part(starGeo, matte('#e0b13c'), 0, 0, -.06));
	const last = new THREE.Vector3(), aim = new THREE.Vector3(), UP = new THREE.Vector3(0, 1, 0), q = new THREE.Quaternion();
	function hold(name, arm) {
		const g = props[name], hand = last.set(0, -1, 0).applyMatrix4(rig[arm].matrix);
		g.visible = true;
		rig.Head.matrix.decompose(aim, q, new THREE.Vector3());
		if (name === 'mic') {
			aim.add(new THREE.Vector3(0, -.2, -.95).applyQuaternion(q)).sub(hand).normalize();
			g.quaternion.setFromUnitVectors(UP, aim);
			g.position.copy(hand).addScaledVector(aim, .1);
		} else if (name === 'berry') {
			g.position.copy(hand).add(new THREE.Vector3(0, .5, -.05).applyQuaternion(q));
			g.quaternion.copy(q);
		} else {
			g.quaternion.copy(q);
			g.position.copy(hand).add(new THREE.Vector3(.3, .76, -.1).applyQuaternion(q));
		}
	}
	// ------------------------------------------------ scarf: a ribbon through the points
	const N = 15, ribbon = new THREE.BufferGeometry();
	ribbon.setAttribute('position', new THREE.BufferAttribute(new Float32Array(N * 2 * 3), 3));
	ribbon.setIndex(Array.from({ length: N - 1 }, (_, i) => [i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2]).flat());
	const scarf = new THREE.Mesh(ribbon, new THREE.MeshStandardMaterial({ color: '#a33b3b', roughness: .9, side: THREE.DoubleSide }));
	scarf.frustumCulled = false;
	scarf.castShadow = true;
	scene.add(scarf);
	function wind(points) {
		scarf.visible = !!points;
		if (!points) return;
		const a = ribbon.attributes.position;
		points.forEach((p, i) => {
			const next = points[Math.min(i + 1, N - 1)], back = points[Math.max(i - 1, 0)], l = Math.hypot(next.y - back.y, next.z - back.z) || 1;
			const ny = (next.z - back.z) / l, nz = -(next.y - back.y) / l, tilt = Math.sin(i * .5) * .25;
			a.setXYZ(i * 2, p.x + tilt, p.y + (ny * p.w) / 2, p.z + (nz * p.w) / 2);
			a.setXYZ(i * 2 + 1, p.x - tilt, p.y - (ny * p.w) / 2, p.z - (nz * p.w) / 2);
		});
		a.needsUpdate = true;
		ribbon.computeVertexNormals();
	}
	// ------------------------------------------------ hearts
	const GEO = { heart: new THREE.ShapeGeometry(shape(s => heartPath(s, .5))), dash: new THREE.PlaneGeometry(1, 1), spark: new THREE.ShapeGeometry(shape(s => starPath(s, .5, 4, .16))) };
	const mats = {}, pool = [], field = new THREE.Group();
	scene.add(field);
	function hearts(list, yaw) {
		field.rotation.y = yaw + Math.PI;
		list.forEach(([kind, x, y, z, size, turn, color, long], i) => {
			const m = (pool[i] ??= field.add(new THREE.Mesh()).children.at(-1));
			m.visible = size > .01;
			m.geometry = GEO[kind];
			m.material = mats[color] ??= flat(color);
			m.position.set(x, y, z);
			m.rotation.z = turn * D;
			m.scale.set(Math.max(long ?? size, .001), Math.max(size, .001), 1);
		});
		for (let i = list.length; i < pool.length; i++) pool[i].visible = false;
	}

	const free = [];
	return {
		// the platform of the page steps aside while the painted set is on
		hide(...objects) { free.push(...objects); },
		// f: frame; camera: the page's camera when the emote drives it, else null
		frame(f, camera, aspect) {
			const t = f / FPS, c = cameraAt(t), s = SHOTS[c.shot], base = (s.from.a + s.to.a) / 2;
			for (const p of Object.values(props)) p.visible = false;
			for (const [name, arm] of propsAt(t)) hold(name, arm);
			wind(scarfAt(t));
			hearts(fxAt(t), base * D);
			wall.visible = floor.visible = !!camera;
			for (const o of free) o.visible = !camera;
			if (!camera) return;
			const set = SETS[s.set];
			wall.material = paints[s.set] ??= Object.assign(flat('#ffffff'), { map: paint(set) });
			floor.material.color.set(set.base[2]);
			// yaw 0 = in front of the face, which looks to -z
			const dir = (a, up) => new THREE.Vector3(-Math.sin(a * D) * Math.cos(up * D), Math.sin(up * D), -Math.cos(a * D) * Math.cos(up * D));
			const far = Math.max(s.from.d, s.to.d) * 1.35 + WALL, tall = 2 * Math.tan((FOV * D) / 2) * far * 1.15, back = dir(base, 0);
			wall.scale.set(tall * 2.3, tall, 1);
			wall.position.set((s.from.p[0] + s.to.p[0]) / 2, (s.from.p[1] + s.to.p[1]) / 2, (s.from.p[2] + s.to.p[2]) / 2).addScaledVector(back, -WALL);
			wall.lookAt(wall.position.clone().add(back));
			const at = new THREE.Vector3(...c.p);
			camera.position.copy(at).addScaledVector(dir(c.a, c.up), c.d);
			camera.position.y = Math.max(.35, camera.position.y);
			camera.up.set(0, 1, 0);
			camera.lookAt(at);
			camera.rotateZ(c.roll * D);
			camera.fov = FOV + c.blur * 7;
			camera.aspect = aspect;
			camera.updateProjectionMatrix();
		},
	};
}
