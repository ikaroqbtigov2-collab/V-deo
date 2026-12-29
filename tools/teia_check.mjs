// Checks the sums of the web swing (docs/animacoes/teia.js): node tools/teia_check.mjs
import * as T from '../docs/animacoes/teia.js';
let bad = 0; const ok = (what, yes, say = '') => { if (!yes) bad++; console.log(yes ? 'ok  ' : 'ERRO', what, say); };
const { WEB: W, size, add } = T, dt = 1 / 120, still = { move: [0, 0] }, open = { boxes: [], floor: -500 };
const energy = b => size(b.v) ** 2 / 2 + W.gravity * b.p[1];
{ // a plain pendulum: the period and the energy
	const w = { ...W, drag: 0, tidy: 0 }, b = T.newBody([0, 0, 0]); b.ground = false; const a = [0, 60, 0];
	b.p = [60 * Math.sin(.3), 60 - 60 * Math.cos(.3), 0]; T.shoot(b, { at: a, normal: [0, -1, 0] }, null, null, w);
	const e = energy(b); let t = 0, cross = [], last = b.p[0], worst = 0;
	while (t < 12) { T.step(b, still, open, dt, w); t += dt; if (last > 0 && b.p[0] <= 0 || last < 0 && b.p[0] >= 0) cross.push(t); last = b.p[0]; worst = Math.max(worst, Math.abs(size(add(b.p, a, -1)) - 60)); }
	const period = 2 * (cross.at(-1) - cross[0]) / (cross.length - 1), real = 2 * Math.PI * Math.sqrt(60 / W.gravity) * (1 + .3 ** 2 / 16);
	ok('período do pêndulo', Math.abs(period / real - 1) < .02, `${period.toFixed(2)} s, conta ${real.toFixed(2)} s`);
	ok('energia em 12 s', Math.abs(energy(b) - e) < .08 * W.gravity * 60 * (1 - Math.cos(.3)), `${((energy(b) - e) / (W.gravity * 60 * (1 - Math.cos(.3))) * 100).toFixed(1)}% da altura`);
	ok('a linha não estica', worst < .35, worst.toFixed(3));
}
{ // reeling in: goes faster as it gets shorter
	const w = { ...W, drag: 0, tidy: 0, gravity: 0 }, b = T.newBody([0, 0, 0]); b.ground = false; b.p = [60, 0, 0]; b.v = [0, 0, 50]; T.shoot(b, { at: [0, 0, 0], normal: [0, 1, 0] }, null, null, w);
	for (let t = 0; t < .6; t += dt) T.step(b, { move: [0, 0], reel: true }, open, dt, w);
	const r = size(b.p), side = Math.abs(b.v[2] * b.p[0] - b.v[0] * b.p[2]) / r; ok('recolher acelera (momento angular)', Math.abs(side * r / 3000 - 1) < .03, `${r.toFixed(0)} studs, ${side.toFixed(0)} studs/s`);
}
{ // letting go keeps everything
	const b = T.newBody([0, 0, 0]); b.ground = false; b.v = [30, 20, -70]; b.line = {}; const v = [...b.v]; T.letGo(b); ok('soltar conserva a velocidade', size(add(b.v, v, -1)) === 0);
	ok('intervalo entre teias', !T.shoot(b, { at: [0, 50, 0] }), `${W.pause} s`);
}
// streets of towers: from standing on the road, jump, and keep the button down as a player would. Twenty ways of doing it
const street = s => { const boxes = []; for (let z = 0; z > -5000; z -= 96) for (const x of [-1, 1]) boxes.push([x > 0 ? 22 : -100, 0, z - 80, x > 0 ? 100 : -22, 90 + (Math.abs(z * 7 + x * 31 + s * 37) % 70), z]); return { boxes, floor: 0 }; };
{
	const far = [], floor = [], tops = [], highs = []; let inside = 0;
	for (let s = 0; s < 5; s++) for (const up of [.2, .35]) for (const off of [.5, .62]) {
		const city = street(s), b = T.newBody([0, 3, 0]), a = T.unit([0, up, -1]); let touched = 0, top = 0, high = 0; T.jump(b);
		for (let t = 0; t < 20; t += dt) {
			if (!b.line && b.v[1] < 25 && !b.ground) { const h = Math.hypot(b.v[0], b.v[2]), to = h > 20 ? [b.v[0] / h, b.v[2] / h] : [0, -1]; T.shoot(b, T.anchor(city, b.p, a, to, b.side), null, to); }
			if (b.line) { const r = add(b.p, b.line.at, -1); if (b.v[1] > 0 && -r[2] / size(r) > off) T.letGo(b, true); }
			if (b.ground && t > .1) { touched++; T.jump(b); }
			T.step(b, { move: [0, -1] }, city, dt); b.said.length = 0; top = Math.max(top, size(b.v)); high = Math.max(high, b.p[1]);
			for (const q of city.boxes) if (b.p[0] > q[0] + .01 && b.p[0] < q[3] - .01 && b.p[1] > q[1] && b.p[1] < q[4] && b.p[2] > q[2] + .01 && b.p[2] < q[5] - .01) inside++;
		}
		far.push(-b.p[2]); floor.push(touched); tops.push(top); highs.push(high);
	}
	const mean = l => l.reduce((x, y) => x + y) / l.length;
	ok('balança pela rua sem parar (20 vezes, 20 s cada)', mean(far) > 1200, `média ${(mean(far) / 20).toFixed(0)} studs/s, máxima ${Math.max(...tops).toFixed(0)}`);
	ok('quase não toca o chão', mean(floor) < 1 && Math.max(...floor) <= 3, `${mean(floor).toFixed(1)} vez em 20 s, no pior caso ${Math.max(...floor)}`); ok('altura', Math.max(...highs) < 300, `até ${Math.max(...highs).toFixed(0)} studs`); ok('não entra em parede', inside === 0);
}
{ // hanging on a variant
	const f = T.newFoe([[0, 80, -60], [0, 100, -300], [0, 70, -600]]), b = T.newBody([0, 60, 0]); b.ground = false; T.shoot(b, { at: f.p, normal: [0, 1, 0] }, f);
	let t = 0; const s = []; while (t < 9 && b.line) { T.fly(f, b, dt); T.step(b, still, { boxes: [], floor: 0 }, dt); s.push(size(add(b.p, f.p, -1))); t += dt; }
	ok('pendurado na variante: vai junto e a linha arrebenta', t < W.hold && t > 2 && b.p[2] < -60, `${t.toFixed(1)} s, linha até ${Math.max(...s).toFixed(0)} studs`);
	const c = T.newBody(add(f.p, [20, -30, 25])); c.ground = false; T.shoot(c, { at: f.p, normal: [0, 1, 0] }, f); let u = 0; while (u < 6 && !c.on) { T.fly(f, c, dt); T.step(c, { move: [0, 0], reel: true }, { boxes: [], floor: 0 }, dt); u += dt; }
	ok('recolher chega no corpo dela', !!c.on, `${u.toFixed(1)} s`); let q = 0; while (c.on && q < 9) { T.fly(f, c, dt); T.step(c, still, { boxes: [], floor: 0 }, dt); q += dt; } ok('ela se livra dele', q < W.body + .1, `${q.toFixed(1)} s`);
}
console.log(bad ? `${bad} com erro` : 'tudo certo'); process.exit(bad ? 1 : 0);
