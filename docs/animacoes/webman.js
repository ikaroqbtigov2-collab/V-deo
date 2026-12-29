// Web-Man's page: what he does on the street and in the air, as data for briga_cena.js, and the webs that go with it.
// While he hangs from somebody who is flying the path is the game's own swing (teia.js), not a drawn curve.
import * as THREE from './three.module.min.js';
import { Duel } from './briga.js';
import { CLIPS } from './webman_clips.js';
import * as W from './teia.js';
import { webs } from './teia_desenho.js';
export const EXTRA = CLIPS;
const D = Math.PI / 180, FLAT = -2.5, ahead = yaw => [-Math.sin(yaw * D), -Math.cos(yaw * D)], CHEST = { on: 'g', part: 'Torso', at: [0, .2, 0] };

class Fight extends Duel {
	constructor(all, o) { super(all, o); this.webs = []; this.wraps = []; this.senses = []; }
	hit(t, id, fade = 5, lead = 99) { const at = this.all[id].hit, l = Math.min(at, lead); this.play('h', t - l, id, at - l, fade); }
	bang(t, at, size = 1, dir = [0, .1, -1], still = .045) { this.fx.push([t, 'Golpe', at, size, dir]); this.shakes.push([t, .05 + .05 * size]); this.stops.push([t, still]); }
	// a line from a hand to something: a point of the world, or a place on the other one
	web(from, to, hand, what, o = {}) { this.webs.push({ from, to, hand, what, seed: this.webs.length + 1, ...o }); }
	// thrown: over the ground in an arc, along it, and up again. face: 1 on the face, -1 on the back
	thrown(t, at, to, frames, { high = 1.8, face = -1, yaw = 180, size = .8, up = 80, tall = 0 } = {}) {
		const mid = k => ({ x: at.x + (to.x - at.x) * k, z: at.z + (to.z - at.z) * k });
		this.put('g', t + frames * .45, { ...mid(.45), y: Math.max(at.y ?? 0, tall) + high, pitch: 48 * face, yaw }); this.put('g', t + frames, { ...mid(.85), y: -1.6, pitch: 80 * face, by: 'fall' });
		this.put('g', t + frames + 11, { ...to, y: FLAT, pitch: 90 * face, by: 'stop' }); this.fx.push([t + frames, 'Land', [mid(.85).x, .1, mid(.85).z], size]); this.shakes.push([t + frames, .16]);
		this.play('g', t, 'golpe_forte', 0, 2); this.play('g', t + 6, 'nocaute', 0, 9); this.play('g', t + frames - 2, 'tombo', 0, 10); this.trails.push([t + 1, t + frames - 4]);
		this.put('g', t + frames + up - 34, { pitch: 90 * face }); this.put('g', t + frames + up, { ...to, y: 0, pitch: 0, yaw });
	}
	hole(t, x, z, size) { this.fx.push([t, 'Land', [x, .1, z], size]); this.props.push([t, 'cratera', [x, 0, z], size * .65]); this.shakes.push([t, .16 + size * .16]); this.stops.push([t, .04 + size * .03]); }
	end(len, o) { return this.done(len, { webs: this.webs, wraps: this.wraps, senses: this.senses, ...o }); }
}

const on = (side, id, name, title, foe) => ({ id, side, name, title, cast: ['Web_Man', foe] });
export const LIST = [
	on('chao', 'parado', 'Parado', 'Web-Man parado', 'Prisioneiro'), on('chao', 'combo', 'Combo', 'Web-Man: combo', 'Prisioneiro'), on('chao', 'pesado', 'Golpe pesado', 'Quebra a guarda', 'Invasor'),
	on('chao', 'danca', 'Dança', 'Q: Dança aracnídea', 'Mascarado'), on('chao', 'chicote', 'Chicote', 'E: Chicote de teia', 'Invasor'), on('chao', 'emboscada', 'Emboscada', 'R: Emboscada aracnídea', 'Prisioneiro'),
	on('chao', 'especial', 'Teia sem fim!', 'G: Teia sem fim!', 'Mascarado'), on('chao', 'sentido', 'Sentido', 'Sentido aracnídeo', 'Invasor'),
	on('ceu', 'combo_ar', 'Combo', 'Web-Man: combo no ar', 'Invasor'), on('ceu', 'pendurado', 'Pendurado', 'Pendurado na variante', 'Mascarado'), on('ceu', 'pesado_ar', 'Golpe pesado', 'Machado de calcanhar', 'Prisioneiro'),
	on('ceu', 'danca_ar', 'Dança', 'Q: Dança aracnídea', 'Mascarado'), on('ceu', 'chicote_ar', 'Chicote', 'E: Chicote de teia', 'Prisioneiro'), on('ceu', 'emboscada_ar', 'Emboscada', 'R: Emboscada aracnídea', 'Invasor'), on('ceu', 'especial_ar', 'Teia sem fim!', 'G: Teia sem fim!', 'Mascarado'),
];

export function scenes(all) {
	const out = {};
	const meet = (o, from, run = 'correr') => {
		const d = new Fight(all, o), sky = d.y > 5;
		d.play('h', -60, sky ? 'web_ar_guarda' : run, 0, 0, sky ? 1 : 1.25); d.play('g', -60, sky ? 'ar_guarda' : 'guarda', 0, 0);
		d.put('h', 0, d.him(from)); d.put('g', 0, d.foe());
		return d;
	};
	const calm = (d, f, fade = 16) => d.play('h', f, 'web_guarda', 0, fade);
	// round somebody at `c`, from angle a to b, looking at them; r: how far, y(k): how high
	const circle = (d, f0, f1, c, a, b, r, y) => { for (let i = 0; i <= 12; i++) { const k = i / 12, q = a + (b - a) * k; d.put('h', f0 + (f1 - f0) * k, { x: c.x + Math.sin(q * D) * r, y: y(k), z: c.z + Math.cos(q * D) * r, yaw: q, pitch: 0, by: i ? 'line' : undefined }); } };

	out.parado = () => {
		const d = new Fight(all, { z: -4 });
		d.play('h', -420, 'web_parado', 0, 0); d.play('g', -60, 'guarda', 0, 0); d.put('h', 0, { x: 0, y: 0, z: 0, yaw: 0, pitch: 0 }); d.put('g', 0, { x: 0, y: 0, z: -40, yaw: 180, pitch: 0 });
		d.mark(0, 'Parado', 'Em pé e solto. O peso passa de uma perna para a outra e a cabeça olha a rua.');
		d.mark(166, 'Lançador', 'Testa o lançador no pulso, gira os ombros e volta. O ciclo fecha sem emenda.');
		d.play('h', 420, 'web_guarda', 0, 18); d.mark(420, 'Guarda', 'De lado, um pé na frente e outro atrás. A mão da frente nunca para.');
		return d.end(740, { camera: [[0, 205, 6, .74, 0], [210, 160, 5, .74, 0], [420, 200, 5, .74, 0], [740, 150, 6, .74, 0]] });
	};

	out.combo = () => {
		const d = meet({ z: -4 }, 17), t = 42;
		d.mark(0, 'Combo', 'Jab, cruzado, chute giratório e cambalhota com os dois calcanhares. Cada golpe já vira a carga do próximo.');
		d.strike(t, 'web_jab', { fade: 8, gap: 3.5, push: 1.4 }); d.strike(t + 19, 'web_cruzado', { react: 'girar', side: .5, gap: 3.6, push: 1.4 });
		d.strike(t + 38, 'web_giro', { react: 'girar', side: .9, gap: 3.5, high: 4, push: 1.6, size: 1.3 });
		d.strike(t + 64, 'web_mortal', { react: null, push: 0, gap: 4.1, size: 1.8, high: 3.6, still: .1, fade: 7 });
		d.mark(t + 50, 'Cambalhota', 'O último afasta: 7, 7, 7 e 12 de dano, o mesmo por segundo que os outros.');
		const p = d.foe(); d.thrown(t + 64, p, { x: 0, z: p.z - 17 }, 27); calm(d, t + 114);
		return d.end(t + 176, { camera: [[0, 74, 6, 1], [t + 50, 58, 6, .92], [t + 100, 56, 7, 1], [t + 176, 64, 8, 1.05]] });
	};

	out.pesado = () => {
		const d = meet({ z: -5 }, 15), t = 58;
		d.mark(0, 'Quem se defende', 'Contra quem só segura o bloqueio.');
		d.play('g', 20, 'guarda', 0, 6); d.put('h', t - 18, d.him(5)); d.hit(t, 'web_quebra', 8); d.put('h', t, d.him(3.8)); d.put('g', t, d.foe());
		d.mark(t - 20, 'Uma volta inteira', 'Gira e entra com a sola. Quebra a postura: o bloqueio cai.');
		d.bang(t, d.on(3.1), 1.9, [0, .1, -1], .1); d.play('g', t, 'recuar', 0, 2, .55); d.put('g', t + 16, { z: -9.5, by: 'stop' }); for (let k = 0; k < 3; k++) d.fx.push([t + 2 + k * 5, 'Scrape', [k % 2 ? .5 : -.5, .1, -6 - k * 1.2], .7]);
		d.play('g', t + 40, 'dobrar', 5, 14, .5); d.mark(t + 34, 'Aberto', 'Se errar, sobra ele de costas no meio do giro. É a hora de bater nele.');
		calm(d, t + 56); return d.end(t + 120, { camera: [[0, 70, 6, 1], [t, 60, 5, .9], [t + 120, 48, 7, 1]] });
	};

	out.danca = () => {
		const d = meet({ z: -6 }, 18), t = 44, z = -6;
		d.mark(0, 'Passo para o lado', 'Entra por fora do soco, com a sensação de quem já sabia.');
		d.put('h', t, d.him(8)); d.play('g', t - 4, 'soco1', 0, 6); d.play('h', t, 'web_passo', 0, 6); d.put('h', t + 8, { x: 2.1, z: z + 5.2, yaw: 14 }); d.put('h', t + 16, { x: 1.2, z: z + 3.3, yaw: 20, by: 'stop' });
		d.play('h', t + 14, 'web_dois', 0, 5); d.play('g', t + 19, 'golpeado', 0, 2); d.play('g', t + 26, 'dobrar', 0, 2); d.mark(t + 14, 'Dois no tronco', 'Rápidos, um de cada lado.');
		d.bang(t + 19, [.3, 2.8, z + 1], .7, [-.4, 0, -1], .03); d.bang(t + 26, [0, 2.8, z + 1], .8, [.4, 0, -1], .035); d.put('g', t + 26, { z }); d.put('g', t + 34, { z: z - .8, by: 'stop' });
		d.put('h', t + 30, { x: 1.2, z: z + 3.3, yaw: 20 }); d.play('h', t + 36, 'web_mao', 0, 7); d.put('h', t + 48, { x: .6, z: z + 2.5, yaw: 8 }); d.mark(t + 36, 'Mão no chão', 'O corpo inteiro passa por cima dela e a canela pega na altura da cabeça.');
		d.bang(t + 48, [0, 4.3, z - .2], 1.3, [1, -.1, -.3], .06); d.play('g', t + 48, 'girar', 0, 2); d.put('g', t + 48, { z: z - .8 }); d.put('g', t + 58, { x: .8, z: z - 1.6, by: 'stop' });
		const k = t + 74; d.play('h', k - 11, 'web_joelho', 0, 7); d.put('h', k - 10, { x: .6, z: z + 2.2, yaw: 0 }); d.put('h', k, { x: .7, z: z + 1.3 }); d.mark(k - 12, 'Joelho', 'Sai do chão com o joelho na frente. Lança para trás, mas perto: o M1 ainda alcança.');
		d.bang(k, [.8, 3.9, z - .9], 1.6, [0, .5, -1], .08); d.play('g', k, 'golpe_forte', 0, 2); d.put('g', k, { x: .8, z: z - 1.6 }); d.put('g', k + 9, { y: 1.6, z: z - 5, pitch: -26 }); d.put('g', k + 22, { y: 0, z: z - 8.4, pitch: -8, by: 'fall' }); d.play('g', k + 20, 'recuar', 0, 8, .7);
		const m = k + 44; d.put('h', k + 18, { x: .7, z: z - 1.4 }); d.put('h', m, { x: .8, z: z - 5 }); d.play('h', m - 8, 'web_jab', 0, 8); d.put('g', m, { y: 0, z: z - 8.6, pitch: 0 }); d.mark(m - 10, 'Continua', 'E o combo segue daqui.');
		d.bang(m, [.8, 3.9, z - 7.6], .9); d.play('g', m, 'recuar', 0, 2); d.play('h', m + 11, 'web_cruzado', 0, 5); d.put('h', m + 19, { x: .8, z: z - 6.6 }); d.put('g', m + 9, { z: z - 10, by: 'stop' }); d.bang(m + 19, [.8, 3.9, z - 9.2], 1); d.play('g', m + 19, 'girar', 0, 2);
		calm(d, m + 40); return d.end(m + 80, { camera: [[0, 72, 6, 1], [t + 14, 56, 5, .86], [t + 50, 74, 5, .9], [k, 84, 4, .9], [m, 66, 6, .95], [m + 80, 60, 7, 1]] });
	};

	out.chicote = () => {
		const z = -10, d = meet({ z }, 26), t = 40;
		d.mark(0, 'Duas teias', 'De longe: uma em cada mão, as duas no peito.');
		d.put('h', t - 6, d.him(17)); d.put('g', t + 22, d.foe()); d.play('h', t - 9, 'web_duas', 0, 8);
		for (const h of ['R', 'L']) d.web(t, t + 27, h, { ...CHEST, at: [h === 'R' ? -.45 : .45, .3, 0] });
		d.play('g', t + 4, 'golpeado', 0, 3, .6); d.mark(t + 8, 'Puxa', 'O corpo vai para trás e ela vem junto.');
		const k = t + 29, me = { x: 0, z: z + 17 }; d.play('g', t + 13, 'dobrar', 0, 4, .5); d.put('g', t + 13, { z, y: 0 }); d.put('g', k - 6, { z: z + 10.4, y: 1.3, pitch: 34 }); d.put('g', k, { z: me.z - 2.9, y: .5, pitch: 26 }); d.trails.push([t + 14, k - 2]);
		d.play('h', k - 7, 'web_joelhada', 0, 5); d.put('h', k, { ...me, y: 0 }); d.bang(k, [0, 3.9, me.z - 1.8], 1.5, [0, .6, -1], .08); d.play('g', k, 'recuar', 0, 2, .6); d.put('g', k + 12, { z: me.z - 4.6, y: 0, pitch: -6, by: 'stop' });
		// round them on the line
		const c = { x: 0, z: me.z - 4.6 }, a = k + 14, b = a + 32; d.web(k + 8, b + 4, 'R', { on: 'g', part: 'Torso', at: [0, .4, 0] }); d.web(k + 10, b + 4, 'L', { on: 'g', part: 'Torso', at: [.2, 0, 0] });
		d.play('h', a - 4, 'web_roda', 0, 9); circle(d, a, b, c, 0, 400, 5, q => 1.9 * Math.sin(Math.min(1, q * 1.35) * Math.PI * .74)); d.mark(a - 2, 'Dá a volta', 'Usa o próprio fio para girar em volta dela.');
		d.play('g', a, 'dobrar', 6, 8, .35); d.put('g', a, { yaw: 180, pitch: 0 }); d.put('g', b, { yaw: 520, pitch: 8 }); d.wraps.push({ from: a, to: b, end: b + 60, bands: 5, x: 1.07 });
		const e = b + 10; d.play('h', e - 10, 'web_longe', 0, 6); const [ax, az] = ahead(40); d.put('h', e, { x: c.x - ax * 3.9, z: c.z - az * 3.9, y: 0, yaw: 400 }); d.put('g', e, { yaw: 560, pitch: 0 }); d.mark(e - 6, 'Manda longe', '21 de dano somado. Solta o fio no chute: não segura ninguém para sempre.');
		d.bang(e, [c.x, 3.1, c.z], 1.9, [ax, .1, az], .11); d.thrown(e, { ...c, y: 0 }, { x: c.x + ax * 22, z: c.z + az * 22 }, 30, { yaw: 580 }); calm(d, e + 46);
		// too heavy to come: then it is he who goes
		const n = e + 104, zz = -14; d.cut(n, { x: 0, y: 0, z: zz, yaw: 0 }); d.mark(n, 'Pesado demais', 'Quando ela não sai do lugar, quem voa é ele.');
		d.play('h', n, 'web_guarda', 0, 0); d.play('g', n, 'guarda', 0, 0); d.put('h', n, { ...d.him(19), pitch: 0 }); d.put('g', n, d.foe()); d.play('h', n + 4, 'web_duas', 0, 6); for (const h of ['R', 'L']) d.web(n + 13, n + 41, h, { ...CHEST, at: [h === 'R' ? -.45 : .45, .3, 0] });
		d.put('h', n + 26, d.him(19)); d.play('h', n + 27, 'web_voadora', 0, 7); d.put('h', n + 34, { z: zz + 11.5, y: 1.9 }); const g = n + 43; d.put('h', g, { z: zz + 4.2, y: .9, by: 'line' }); d.play('h', g - 4, 'web_voadora_bate', 0, 3);
		d.bang(g, [0, 3.4, zz + 1], 1.7, [0, .05, -1], .1); d.play('g', g, 'recuar', 0, 2, .6); d.put('g', g, d.foe()); d.put('g', g + 14, { z: zz - 3.6, by: 'stop' }); d.put('h', g + 14, { z: zz + 6.6, y: 3.4 }); d.put('h', g + 32, { z: zz + 9, y: 0, by: 'fall' }); d.play('h', g + 31, 'web_pouso', 0, 5);
		return d.end(g + 84, { camera: [[0, 78, 6, 1], [t + 20, 74, 6, .95], [k + 6, 58, 5, .86], [b, 40, 10, .9], [e + 20, 20, 7, 1], [n - 1, 24, 7, 1], [n, 76, 6, 1], [g, 62, 5, .95], [g + 84, 58, 6, 1]] });
	};

	out.emboscada = () => {
		const x = -7, z = -15, d = meet({ x, z }, 24), t = 40, post = [-12.6, 14.95, -20];
		d.mark(0, 'Teia no poste', 'Procura uma superfície por perto: poste, parede, beirada.');
		d.put('h', t - 7, d.him(12)); d.play('h', t - 7, 'web_cima', 0, 7); d.web(t, t + 27, 'R', post, { normal: [0, -1, 0] }); d.put('h', t + 6, d.him(12)); d.put('g', t + 60, d.foe());
		d.put('h', t + 24, { x: x - 1.6, y: 10.6, z: z + 3.4 }); d.mark(t + 8, 'Por cima', 'O fio puxa, ele solta no alto e passa por cima da cabeça dela.');
		d.play('h', t + 25, 'web_sobre', 0, 7); d.put('h', t + 40, { x: x - .6, y: 11.2, z: z - 2.6, yaw: 40 }); const k = t + 63; d.play('h', k - 8, 'web_calcanhar', 0, 7); d.put('h', k - 8, { x, y: 5.2, z: z - 4, yaw: 172 }); d.put('h', k, { x, y: 1.6, z: z - 3.2, yaw: 180, by: 'fall' }); d.put('h', k + 12, { y: 0, z: z - 3.6, by: 'fall' });
		d.mark(k - 6, 'Nas costas', 'O calcanhar desce entre os ombros antes dela virar.'); d.bang(k, [x, 4.2, z - .8], 1.5, [0, -.8, .6], .08); d.play('g', k, 'dobrar', 0, 2, .6); d.put('g', k, d.foe()); d.put('g', k + 14, { z: z + 1.4, pitch: 14, by: 'stop' });
		const e = k + 34; d.play('h', e - 11, 'web_soco_longe', 0, 8); d.put('h', e - 10, { x, y: 0, z: z - 3 }); d.put('h', e, { x, z: z - 1.8 }); d.put('g', e, { x, z: z + 1.8, pitch: 10 }); d.mark(e - 8, 'Para a frente', 'O soco sai do chão e joga ela por cima da rua.');
		d.bang(e, [x, 3.2, z + 1], 2, [0, .15, 1], .11); d.thrown(e, { x, z: z + 1.8, y: 0 }, { x, z: z + 22 }, 30, { face: 1 }); calm(d, e + 48);
		// nothing to hold on to: their own shoulders do
		const n = e + 100, q = { x: 6, z: -22 }; d.cut(n, { ...q, y: 0, yaw: 0 }); d.mark(n, 'Sem superfície', 'Se não tiver onde prender, ele vai sem teia: corre e passa por cima.');
		d.play('h', n, 'correr', 0, 0, 1.4); d.play('g', n, 'guarda', 0, 0); d.put('h', n, { ...d.him(15), pitch: 0 }); d.put('g', n, d.foe()); d.play('h', n + 22, 'web_sobre', 4, 8); d.put('h', n + 22, d.him(5)); d.put('h', n + 34, { ...q, y: 5.6, z: q.z + .4 }); const g = n + 57;
		d.play('h', g - 8, 'web_calcanhar', 0, 7); d.put('h', g - 9, { y: 4.4, z: q.z - 3.4, yaw: 168 }); d.put('h', g, { y: 1.5, z: q.z - 3.2, yaw: 180, by: 'fall' }); d.put('h', g + 12, { y: 0, z: q.z - 3.6, by: 'fall' }); d.bang(g, [q.x, 4.2, q.z - .8], 1.5, [0, -.8, .6], .08); d.play('g', g, 'dobrar', 0, 2, .6); d.put('g', g, d.foe()); d.put('g', g + 16, { z: q.z + 2, pitch: 12, by: 'stop' }); calm(d, g + 40);
		return d.end(g + 74, { camera: [[0, 60, 5, 1], [t + 20, 70, 2, 1.05], [t + 45, 100, 3, 1], [k, 118, 6, .9], [e, 128, 6, .95], [e + 60, 150, 8, 1.05], [n - 1, 150, 8, 1.05], [n, 70, 6, 1], [g, 96, 6, .95], [g + 74, 112, 6, 1]] });
	};

	out.sentido = () => {
		const z = -5, d = meet({ z }, 6), t = 62;
		d.play('h', -40, 'web_guarda', 0, 0); d.put('h', t - 20, d.him(4)); d.mark(0, 'O aviso', 'Uns riscos curtos sobre a cabeça e um som, um instante antes do golpe que vem para ele.');
		d.senses.push(t - 20); d.play('g', t - 13, 'soco1', 0, 7); d.put('g', t - 13, { z: z - .6 }); d.put('g', t, { z: z + .7 }); d.play('h', t - 9, 'web_esquiva', 0, 4); d.put('h', t + 14, d.him(4));
		d.mark(t - 9, 'Na hora certa', 'O punho passa por cima do peito. Quem erra o tempo apanha normalmente: ele não bloqueia sozinho.');
		const k = t + 22; d.play('h', k - 8, 'web_contra', 0, 5); d.web(k, k + 24, 'R', { on: 'g', part: 'Head', at: [0, 0, -.4] }); d.play('g', k + 1, 'golpeado', 0, 4, .6); d.mark(k - 6, 'Contra-ataque', 'A esquiva perfeita já solta uma teia e dá um pouco de velocidade por um tempo curto.');
		d.play('g', k + 12, 'dobrar', 0, 3, .6); d.put('g', k + 10, { z: z + .7 }); d.put('g', k + 21, { z: z + 1.4, pitch: 12 });
		const m = k + 40; d.play('h', m - 11, 'web_joelho', 0, 7); d.put('h', m, { x: 0, z: z + 4 }); d.put('g', m, { z: z + 1.2, pitch: 0 }); d.bang(m, [0, 3.8, z + 2], 1.6, [0, .5, -1], .09); d.thrown(m, { x: 0, z: z + 1.2, y: 0 }, { x: 0, z: z - 14 }, 27); calm(d, m + 44);
		return d.end(m + 100, { camera: [[0, 78, 4, .86], [t, 84, 3, .8], [k + 10, 66, 4, .85], [m, 60, 5, .95], [m + 100, 56, 7, 1.05]] });
	};

	out.especial = () => {
		const x = -4, z = -12, d = meet({ x, z }, 26), t = 34;
		d.mark(0, 'Teia, teia, teia', 'Uma atrás da outra, das duas mãos.');
		d.put('h', t, d.him(16)); d.put('h', t + 60, d.him(16)); d.put('g', t + 58, d.foe()); d.play('h', t - 6, 'web_rajada', 0, 8, 1);
		const spots = [[-.6, .7], [.7, .5], [-.2, -.5], [.4, -.1], [-.9, 0], [.9, -.4]]; spots.forEach(([a, b], i) => { d.web(t + i * 7, t + 62, i % 2 ? 'L' : 'R', { on: 'g', part: 'Torso', at: [a, b, 0] }, { slack: .25 }); d.fx.push([t + i * 7 + 2, 'Golpe', [x + a, 3 + b, z + .6], .35, [0, 0, -1]]); });
		d.play('g', t + 3, 'golpeado', 0, 3, .5); d.play('g', t + 22, 'golpeado', 0, 5, .4);
		const y = t + 58; d.play('h', y - 12, 'web_puxao', 2, 7); d.play('g', y, 'dobrar', 0, 4, .5); d.mark(y - 10, 'Arranca', 'Puxa tudo de uma vez. O joelho espera no caminho.');
		const k = y + 20, m = z + 16; d.put('g', y + 10, { z: z + 8, y: 1.4, pitch: 30 }); d.put('g', k, { z: m - 2.6, y: .8, pitch: 24 }); d.trails.push([y + 1, k - 2]); d.play('h', k - 7, 'web_joelhada', 0, 5); d.put('h', k, d.him(16)); d.bang(k, [x, 4, m - 1.6], 1.8, [0, .6, -1], .1); d.play('g', k, 'recuar', 0, 2, .5); d.put('g', k + 14, { z: m - 5, y: 0, pitch: -6, by: 'stop' });
		// over them on a line from the lamp post, and hits from every side
		const c = { x, z: m - 5 }, a = k + 18; d.play('h', a - 5, 'web_cima', 0, 6); d.web(a + 2, a + 18, 'R', [-12.6, 14.95, 20], { normal: [0, -1, 0] }); d.put('h', a + 4, { x, y: 0, z: m }); d.put('h', a + 18, { x: x - 1, y: 8.4, z: c.z + 1 }); d.play('h', a + 17, 'web_sobre', 0, 6); d.put('h', a + 34, { x, y: 2.4, z: c.z - 3.8, yaw: 178 }); d.put('h', a + 40, { x, y: 0, z: c.z - 3.4, yaw: 180, by: 'fall' }); d.mark(a, 'De todos os lados', 'Passa por cima e bate girando em volta.');
		const s = a + 40; d.play('h', s - 1, 'web_dois', 0, 5); d.bang(s + 4, [x, 3, c.z - .8], .8, [.3, 0, 1], .03); d.bang(s + 11, [x, 3, c.z - .8], .9, [-.3, 0, 1], .03); d.play('g', s + 4, 'golpeado', 0, 2); d.play('g', s + 11, 'dobrar', 0, 2); d.put('g', s, { ...c, y: 0, pitch: 0, yaw: 180 });
		d.put('h', s + 14, { x, z: c.z - 3.4, yaw: 180 }); d.play('h', s + 16, 'web_mao', 0, 6); const at = q => { const [i, j] = ahead(q); return { x: c.x - i * 3.4, z: c.z - j * 3.4, yaw: q }; }; d.put('h', s + 28, at(250)); d.bang(s + 28, [x, 4.4, c.z], 1.3, [.6, 0, -1], .06); d.play('g', s + 28, 'girar', 0, 2);
		d.put('h', s + 38, at(262)); d.play('h', s + 44, 'web_giro', 0, 6); d.put('h', s + 52, at(330)); d.bang(s + 52, [x, 4.2, c.z], 1.4, [-1, 0, -.4], .06); d.play('g', s + 52, 'girar', 0, 2);
		// tied up
		const w = s + 68, e = w + 58; d.play('h', w - 4, 'web_enrola', 0, 9); d.put('h', w - 4, at(345)); circle(d, w, e, c, 360, 1080, 4.6, () => 0); d.play('g', w + 2, 'web_amarrado', 0, 14); d.put('g', w, { yaw: 180 }); d.put('g', e, { yaw: 180 }); d.wraps.push({ from: w + 4, to: e, end: 9999, bands: 16 }); d.web(w, e + 20, 'R', { on: 'g', part: 'Torso', at: [.4, 0, 0] }, { slack: .12 }); d.web(w + 5, e + 20, 'L', { on: 'g', part: 'Torso', at: [-.4, .4, 0] }, { slack: .12 }); d.mark(w, 'Amarra', 'Camada em cima de camada nos braços e no tronco.');
		// up, and down with everything
		const h = e + 52; d.put('h', e + 6, { x, z: c.z + 5.4, y: 0, yaw: 1080 }); d.play('h', e + 2, 'web_puxao', 2, 7); d.play('h', e + 20, 'web_martelo', 0, 8, .625); d.put('h', e + 20, { x, z: c.z + 6, y: 0 }); d.put('h', e + 40, { x, z: c.z + 3.2, y: 10.5 }); d.put('h', h, { x, z: c.z + 2.9, y: 1.2, by: 'fall' }); d.put('h', h + 6, { y: 0, by: 'fall' }); d.mark(e + 14, 'O último', 'Puxa a ligação e desce com o punho atrás da orelha.');
		d.put('g', h - 6, { ...c, y: 0, pitch: 0, yaw: 180 }); d.bang(h, [x, 4, c.z + .4], 2.4, [0, -1, -.2], .15); d.play('g', h, 'web_amarrado', 0, 0); d.put('g', h + 4, { y: FLAT, pitch: -90, z: c.z - 1.4, by: 'fall' }); d.hole(h + 4, x, c.z - 1, 1.7); d.put('g', h + 130, { pitch: -90 });
		return d.end(h + 124, { camera: [[0, 66, 6, 1], [t + 30, 40, 4, .9], [y - 1, 36, 4, .9], [y, 96, 5, .95], [k, 88, 4, .85], [a, 60, 3, .95], [a + 30, 110, 4, .95], [s + 20, 100, 6, .82], [s + 56, 30, 6, .82], [w - 1, 24, 7, .85], [w, 60, 14, .95], [e, 80, 10, .9], [e + 24, 84, 0, 1.05], [h, 70, 3, 1], [h + 40, 56, 9, 1], [h + 124, 44, 11, 1.05]] });
	};

	// In the air ----------------------------------------------------------------------------------------------------------
	const HIGH = 26;
	out.combo_ar = () => {
		const d = meet({ y: HIGH, z: -6 }, 16), t = 40;
		d.mark(0, 'Combo no ar', 'Soco reto e chute de lado para ficar colado.');
		d.play('h', 0, 'web_solta', 6, 0); d.put('h', 14, { ...d.him(11), y: HIGH + 2.4 });
		d.strike(t, 'web_ar_soco', { fade: 8, gap: 3.6, react: 'ar_recuar', push: 1.2 }); d.strike(t + 19, 'web_ar_lado', { gap: 3.9, react: 'ar_dobrar', push: 1, high: 3, size: 1.2 });
		const u = t + 38, z = d.z; d.play('h', u - 8, 'web_ar_passa', 0, 5); d.put('h', u, { x: 0, y: HIGH - 2.6, z: z + 1.8 }); d.put('h', u + 11, { x: 0, y: HIGH - 4.2, z: z - 2.6 }); d.put('g', u, d.foe()); d.bang(u, [0, HIGH + 1, z], .7, [0, -.6, -1], .04); d.play('g', u, 'golpeado', 0, 3); d.mark(u - 8, 'Por baixo', 'Passa por baixo dela, puxando uma perna no caminho.');
		const k = u + 28; d.play('h', k - 14, 'web_ar_sobe', 0, 6); d.put('h', k - 12, { y: HIGH - 5.6, z: z - 2.4, yaw: 150 }); d.put('h', k, { y: HIGH - 4.6, z: z - .3, yaw: 180 }); d.put('g', k, d.foe()); d.bang(k, [0, HIGH + 1.6, z], 1.9, [0, 1, 0], .1); d.mark(k - 12, 'Para cima', 'Os dois calcanhares sobem de baixo e lançam no ar.');
		d.play('g', k, 'ar_recuar', 0, 2); d.play('g', k + 7, 'nocaute', 0, 9); d.put('g', k + 34, { y: HIGH + 19, z: z + 2, pitch: -20, by: 'stop' }); d.trails.push([k + 1, k + 24]);
		const e = k + 46; d.play('h', e - 8, 'web_atira', 0, 8); d.put('h', e, { y: HIGH - 4, z: z - 1, yaw: 180 }); d.web(e, e + 40, 'R', CHEST); d.mark(e - 6, 'Atrás dela', 'E a teia já segue quem subiu.'); d.play('h', e + 10, 'web_recolhe', 0, 8); d.put('h', e + 10, { y: HIGH - 3 }); d.put('h', e + 40, { y: HIGH + 13, z: z + .5, yaw: 180 }); d.put('g', e + 40, { y: HIGH + 17.6, z: z + 2, pitch: 0 });
		return d.end(e + 44, { camera: [[0, 74, 5, 1], [t + 20, 62, 4, .92], [u + 14, 78, -4, .95], [k + 10, 88, -8, 1.05], [e + 44, 100, -6, 1.1]] });
	};

	out.pesado_ar = () => {
		const d = meet({ y: HIGH, z: -10 }, 15), t = 46, z = -10; d.mark(0, 'De cima', 'No ar o golpe pesado desce.');
		d.play('h', 0, 'web_solta', 4, 0); d.put('h', 16, { ...d.him(9), y: HIGH + 4 }); d.hit(t, 'web_ar_desce', 8); d.put('h', t, { ...d.him(3), y: HIGH + 2.2 }); d.put('g', t, d.foe()); d.mark(t - 14, 'Calcanhar', 'Uma perna sobe até a cabeça e desce no ombro. Ela vai para o chão.');
		d.bang(t, [0, HIGH + 4, z + .6], 1.9, [0, -1, -.1], .11); d.play('g', t, 'ar_dobrar', 0, 2); d.play('g', t + 6, 'nocaute', 0, 8); const l = t + 24; d.trails.push([t + 1, l]); d.put('g', l, { y: -1.8, z: z - 7, pitch: 70, by: 'line' }); d.hole(l, 0, z - 7, 1.3); d.play('g', l, 'tombo', 0, 5, .8); d.put('g', l + 5, { y: FLAT, pitch: 90, z: z - 7.6, by: 'stop' }); d.put('g', l + 80, { pitch: 90 });
		d.put('h', t + 14, { y: HIGH + 2.6, z: z + 2 }); d.play('h', t + 26, 'web_mergulho', 0, 14); d.put('h', t + 60, { y: 2, z: z - 2.2, by: 'fall' }); d.play('h', t + 60, 'web_pouso', 0, 4); d.put('h', t + 63, { y: 0 }); d.fx.push([t + 62, 'Land', [0, .1, z - 2.2], .6]);
		return d.end(t + 124, { camera: [[0, 70, 4, 1], [t, 62, 0, .92], [l, 54, 10, 1.1], [t + 124, 48, 8, 1]] });
	};

	out.danca_ar = () => {
		const d = meet({ y: HIGH, z: -8 }, 20), t = 34, z = -8; d.mark(0, 'Entra', 'Avanço rápido e uma sequência curta de socos.');
		d.play('h', 0, 'web_solta', 6, 0); d.put('h', 14, { ...d.him(12), y: HIGH + 1.5 }); d.put('h', t, d.him(3.5)); d.play('h', t - 5, 'web_ar_dois', 0, 7); for (const [f, k] of [[0, -.4], [7, .4]]) { d.bang(t + f, [0, HIGH + 3.4, z + 1], .8, [k, 0, -1], .03); d.play('g', t + f, f ? 'ar_dobrar' : 'ar_recuar', 0, 2); }
		d.put('h', t + 12, d.him(3.3)); d.put('g', t + 12, d.foe()); const u = t + 25; d.play('h', u - 8, 'web_ar_passa', 0, 5); d.put('h', u, { y: HIGH - 2.6, z: z + 1.6 }); d.put('h', u + 10, { y: HIGH - 4.6, z: z - 1.6 }); d.mark(u - 8, 'Vai para baixo', 'Uma cambalhota coloca ele embaixo dela.');
		const k = u + 26; d.play('h', k - 14, 'web_ar_sobe', 0, 6); d.put('h', k, { y: HIGH - 4.6, z: z - .3, yaw: 180 }); d.put('g', k, d.foe()); d.bang(k, [0, HIGH + 1.6, z], 1.4, [0, 1, 0], .07); d.play('g', k, 'ar_recuar', 0, 2); d.put('g', k + 14, { y: HIGH + 4.5, z: z + .4, by: 'stop' }); d.mark(k - 12, 'Chute para cima', 'Atinge de baixo.');
		const e = k + 34; d.play('h', e - 11, 'web_ar_empurra', 0, 8); d.put('h', e - 11, { y: HIGH + 3, z: z - 3.4, yaw: 180 }); d.put('h', e, { y: HIGH + 4.6, z: z - 3.4 }); d.put('g', e, { y: HIGH + 4.5, z: z + .6 }); d.bang(e, [0, HIGH + 7.6, z - .2], 1.8, [0, .1, 1], .1); d.mark(e - 10, 'Afasta', 'Os dois pés no peito. O impulso leva os dois, um para cada lado.');
		d.play('g', e, 'ar_dobrar', 0, 2); d.play('g', e + 6, 'nocaute', 0, 8); d.put('g', e + 28, { z: z + 24, y: HIGH + 3, by: 'stop' }); d.trails.push([e + 1, e + 24]); d.put('h', e + 30, { y: HIGH + 5, z: z - 10, by: 'stop' });
		d.play('g', e + 44, 'ar_guarda', 0, 18); return d.end(e + 64, { camera: [[0, 74, 5, 1], [t + 8, 60, 3, .88], [u + 10, 78, -5, .92], [k + 10, 90, -4, .95], [e, 100, 2, .95], [e + 64, 112, 4, 1.05]] });
	};

	out.chicote_ar = () => {
		const z = -14, d = meet({ y: HIGH, z }, 22), t = 28; d.mark(0, 'Duas teias', 'No ar ela não vem: é ele que chega.');
		d.put('h', t + 12, { ...d.him(20), y: HIGH - 1.4 }); d.play('h', t - 9, 'web_duas_ar', 0, 7); for (const h of ['R', 'L']) d.web(t, t + 66, h, { ...CHEST, at: [h === 'R' ? -.45 : .45, .2, 0] }); d.play('g', t + 4, 'golpeado', 0, 3, .6);
		const a = t + 30, b = a + 34, c = { x: 0, z }; d.play('h', a - 8, 'web_roda', 0, 10); d.put('h', a, { x: 0, y: HIGH, z: z + 5.4, yaw: 0 }); circle(d, a + 1, b, c, 6, 366, 5, q => HIGH + 1.6 * Math.sin(q * 6.28)); d.put('g', a, d.foe()); d.put('g', b, { yaw: 500 }); d.wraps.push({ from: a + 2, to: b, end: b + 70, bands: 5, x: 1.07 }); d.play('g', a, 'dobrar', 6, 9, .4); d.mark(a - 6, 'Gira no fio', 'Uma volta inteira em torno dela, com o corpo esticado.');
		const k = b + 10; d.play('h', k - 7, 'web_ar_chutes', 0, 5); d.put('h', k, { x: 0, z: z + 3.8, y: HIGH, yaw: 360 }); d.put('g', k, { yaw: 540 }); d.bang(k, [0, HIGH + 3, z + 1], 1.1, [-.6, 0, -1], .05); d.bang(k + 10, [0, HIGH + 3.2, z + 1], 1.2, [.6, 0, -1], .05); d.play('g', k, 'ar_recuar', 0, 2); d.play('g', k + 10, 'ar_dobrar', 0, 2); d.put('h', k + 12, { z: z + 3.8 }); d.put('g', k + 12, { z }); d.mark(k - 6, 'Dois chutes', 'Um de cada perna.');
		const e = k + 46; d.play('h', k + 20, 'web_ar_guarda', 0, 9); d.put('h', k + 26, { z: z + 10.5, y: HIGH + 4 }); d.web(k + 24, e - 12, 'R', CHEST); d.play('h', e - 20, 'web_voadora', 0, 8); d.put('h', e - 16, { z: z + 10, y: HIGH + 3.6 }); d.put('h', e, { z: z + 4.1, y: HIGH + .4, by: 'line' }); d.play('h', e - 4, 'web_voadora_bate', 0, 3); d.put('g', e, { z, y: HIGH }); d.mark(e - 22, 'Solta e voa', 'Larga o fio no meio do puxão e entra com a perna na frente.');
		d.bang(e, [0, HIGH + 3.2, z + 1], 2, [0, 0, -1], .11); d.play('g', e, 'ar_dobrar', 0, 2); d.play('g', e + 6, 'nocaute', 0, 8); d.put('g', e + 30, { z: z - 30, y: HIGH - 3, by: 'stop' }); d.trails.push([e + 1, e + 26]); d.put('h', e + 34, { z: z + 8, y: HIGH + 2, by: 'stop' });
		return d.end(e + 46, { camera: [[0, 76, 4, 1], [t + 14, 72, 3, .95], [a + 6, 50, 14, .9], [b, 34, 10, .88], [k + 12, 66, 3, .85], [e, 58, 3, .95], [e + 46, 40, 5, 1.1]] });
	};

	out.emboscada_ar = () => {
		const x = -6, z = -20, d = meet({ x, y: HIGH, z }, 22), t = 30, wall = [-22.9, HIGH + 13, z + 3]; d.mark(0, 'Muda de direção', 'Ela espera ele pela frente. A teia vai na parede do lado.');
		d.put('h', t, { ...d.him(15), y: HIGH - 1 }); d.play('h', t - 7, 'web_lado', 0, 7); d.webs.push({ from: t, to: t + 34, hand: 'R', what: wall, normal: [1, 0, 0], seed: 4 });
		// the swing itself: a pendulum from the wall, sampled
		d.put('h', t + 12, { x: x - 5.5, y: HIGH - 3.4, z: z + 9, yaw: 24 }); d.put('h', t + 24, { x: x - 8.6, y: HIGH - 3, z: z + .5, yaw: 0 }); d.put('h', t + 36, { x: x - 6, y: HIGH + 1.2, z: z - 6, yaw: -100 }); d.play('h', t + 30, 'web_ar_guarda', 0, 10);
		const k = t + 52; d.play('g', t + 34, 'ar_guarda', 0, 8); d.put('g', k + 2, d.foe()); d.play('h', k - 9, 'web_ar_joelho', 0, 7); d.put('h', k, { x, y: HIGH, z: z - 2.6, yaw: -180 }); d.mark(k - 14, 'Por trás', 'Joelho nas costas, depois o chute.'); d.bang(k, [x, HIGH + 3, z - .8], 1.3, [0, .2, 1], .06); d.play('g', k, 'ar_recuar', 0, 2);
		d.play('h', k + 11, 'web_ar_lado', 0, 6); d.put('h', k + 19, { x, y: HIGH, z: z - 3.6 }); d.put('g', k + 19, { x, z: z + .3, y: HIGH }); d.bang(k + 19, [x, HIGH + 3, z - .5], 1.3, [0, 0, 1], .06); d.play('g', k + 19, 'ar_dobrar', 0, 2);
		const e = k + 46; d.play('h', e - 11, 'web_ar_empurra', 0, 8); d.put('h', e, { x, y: HIGH, z: z - 3 }); d.put('g', e, { x, z: z + .9 }); d.bang(e, [x, HIGH + 3, z], 1.9, [0, .1, 1], .1); d.mark(e - 10, 'Repulsão', 'Ela vai para longe, ele volta para o ar.'); d.play('g', e, 'ar_recuar', 0, 2); d.play('g', e + 6, 'nocaute', 0, 8); d.put('g', e + 30, { z: z + 30, y: HIGH - 2, by: 'stop' }); d.trails.push([e + 1, e + 26]); d.put('h', e + 30, { z: z - 10, y: HIGH + 1, by: 'stop' });
		return d.end(e + 48, { camera: [[0, 60, 5, 1], [t + 10, 50, 5, 1.05], [t + 34, 84, 6, 1], [k, 118, 3, .9], [e, 122, 3, .95], [e + 48, 140, 6, 1.1]] });
	};

	// hanging from somebody in flight: the swing is worked out, not drawn
	out.pendurado = () => {
		const d = new Fight(all, { y: 34, z: 40 }); d.play('h', -60, 'web_queda', 0, 0); d.play('g', -60, 'voar', 0, 0);
		const f = W.newFoe([[2, 40, 62], [2, 42, -60], [2, 40, -400]], 36), b = W.newBody([4, 24, 74]); b.ground = false; b.v = [-4, 6, -34]; f.v = [0, 0, -36]; f.clock = 99;
		const S = 22, G = S + 92; let u = 0, held = 0;
		for (let q = 0; q <= G * 2; q++) {
			const fr = q / 2; if (q % 4 === 0) { d.put('g', fr, { x: f.p[0], y: f.p[1] - 3, z: f.p[2], yaw: 0, pitch: 0, by: 'line' }); d.put('h', fr, { x: b.p[0], y: b.p[1] - 3, z: b.p[2], yaw: 0, pitch: b.line ? W.WEB && Math.atan2(b.p[2] - f.p[2], f.p[1] - b.p[1]) / D * -.7 : 0, by: 'line' }); }
			if (fr === S) W.shoot(b, { at: f.p, normal: [0, -1, 0] }, f);
			W.fly(f, b, 1 / 120); if (!b.on) W.step(b, { move: [0, -1], reel: fr > S + 46 }, { boxes: [], floor: -500 }, 1 / 120); if (b.on && !held) held = fr;
		}
		const at = held || G, foe = k => ({ x: f.p[0], y: f.p[1] - 3 - (k - at) * .02, z: 0 }); // from here on they go together
		const z0 = d.g.path.filter(p => p.f <= at).at(-1).z, zz = k => z0 - (k - at) * .55; d.g.path = d.g.path.filter(p => p.f <= at); d.h.path = d.h.path.filter(p => p.f < at - 8);
		d.play('h', S - 8, 'web_atira', 0, 8); d.web(S, at - 2, 'R', { on: 'g', part: 'Torso', at: [0, -.7, 0] }); d.play('h', S + 8, 'web_balanco', 20, 9, .5); d.play('h', S + 46, 'web_recolhe', 0, 10); d.play('h', at - 7, 'web_agarrado', 0, 9);
		d.mark(0, 'Mira nela', 'A teia prende em quem está voando.'); d.mark(S, 'Vai junto', 'Ela continua voando e tentando se livrar. Ele balança no fio com o peso de verdade.'); d.mark(S + 46, 'Recolhe', 'Sobe pelo fio até as costas dela. O fio tem alcance e arrebenta: 6 segundos no máximo.');
		const jolts = [], jolt = k => jolts.reduce((s, [t, a, b]) => { const u = (k - t) / 16; return u > 0 && u < 3 ? [s[0] + a * u * Math.exp(1 - u * 1.6) * 1.3, s[1] + b * u * Math.exp(1 - u * 1.6) * 1.3] : s; }, [0, 0]), ride = (k, o = {}) => d.put('h', k, { x: f.p[0], y: foe(k).y + 1.5 - jolt(k)[0] * .05, z: zz(k) + .9, yaw: 0, pitch: 0, by: 'line', ...o }), T = at + 14, end = T + 190;
		jolts.push([T + 8, 9, -7], [T + 24, 10, -8], [T + 50, 5, 20], [T + 98, -16, 0], [T + 146, 24, 0]);
		for (let k = at; k <= end; k += 4) { ride(k, k === at ? { by: undefined } : {}); const [a, b] = jolt(k); if (k > at) d.put('g', k, { x: f.p[0] + Math.sin((k - at) * .035) * 1.2, y: foe(k).y - a * .06, z: zz(k), yaw: b, pitch: a, by: 'line' }); } d.h.path.forEach(p => { if (p.f >= at) p.x = f.p[0] + Math.sin((p.f - at) * .035) * 1.2; });
		const beat = (k, id, high, size, dir) => { d.hit(k, id, 6); d.bang(k, [f.p[0] + Math.sin((k - at) * .035) * 1.2, foe(k).y + high, zz(k) - .2], size, dir, .04); };
		d.mark(T - 8, 'Socos', 'Agarrado por um braço, bate com o outro.'); beat(T + 8, 'web_preso_soco', 4, .8, [.3, 0, -1]); beat(T + 24, 'web_preso_soco', 4, .9, [.3, 0, -1]);
		d.mark(T + 38, 'Chute de lado', 'Solta as pernas, dá a volta e a canela entra na costela.'); beat(T + 50, 'web_preso_lado', 3, 1.2, [-1, .1, -.2]);
		d.mark(T + 78, 'Puxa para o rosto', 'O fio no pescoço, os dois pés nas costas, e a testa encontra a nuca.'); d.web(T + 80, T + 104, 'R', { on: 'g', part: 'Head', at: [.4, -.3, 0] }); d.web(T + 80, T + 104, 'L', { on: 'g', part: 'Head', at: [-.4, -.3, 0] }); beat(T + 98, 'web_preso_puxa', 4.6, 1.3, [0, .2, -1]);
		d.mark(T + 124, 'Cambalhota', 'Passa por cima com o fio e cai com os calcanhares nos ombros.'); beat(T + 146, 'web_preso_mortal', 5, 1.4, [0, -1, 0]);
		// off, and back in on the line
		const o = end, K = o + 52, gx = f.p[0] + Math.sin((o - at) * .035) * 1.2; d.mark(o - 8, 'Chute de impulso', 'Solta, abre distância, a teia puxa de volta e a perna chega primeiro.');
		d.play('h', o - 2, 'web_ar_empurra', 6, 5); d.put('h', o + 20, { x: gx + 4, y: foe(o).y + 6, z: zz(o + 20) + 15, by: 'stop' }); d.play('h', o + 18, 'web_atira', 0, 8); d.web(o + 26, K - 8, 'R', { on: 'g', part: 'Torso', at: [0, .3, 0] }); d.play('h', o + 34, 'web_voadora', 0, 8); d.put('h', o + 32, { x: gx + 4, y: foe(o).y + 6.4, z: zz(o + 32) + 15 }); d.put('h', K, { x: gx + .4, y: foe(K).y + .8, z: zz(K) + 4.1, by: 'line' }); d.play('h', K - 4, 'web_voadora_bate', 0, 3); d.put('g', K, { x: gx, y: foe(K).y, z: zz(K), yaw: 0, pitch: 0, by: 'line' });
		d.bang(K, [gx, foe(K).y + 3.3, zz(K) + .8], 2, [0, -.2, -1], .11); d.play('g', K, 'ar_recuar', 0, 2); d.play('g', K + 6, 'nocaute', 0, 8); d.trails.push([K + 1, K + 34]); d.put('g', K + 36, { y: 8, z: zz(K) - 42, pitch: 70, by: 'fall' }); d.put('h', K + 36, { y: foe(K).y + 2, z: zz(K) + 1, by: 'stop' });
		return d.end(K + 44, { camera: [[0, 100, -2, 1, .5], [S + 30, 84, -3, 1.02, .5], [at, 62, 2, .95, .5], [T + 30, 108, 5, .86, .5], [T + 60, 150, 6, .86, .5], [T + 100, 96, 3, .84, .5], [T + 150, 70, 4, .9, .5], [o + 20, 84, 3, 1, .5], [K, 66, 3, .95, .5], [K + 44, 40, 10, 1.1, .5]] });
	};

	out.especial_ar = () => {
		const x = 0, z = -14, H = HIGH + 6, d = meet({ x, y: H, z }, 22), t = 28; d.mark(0, 'Teia, teia, teia', 'Pendurado no nada por um segundo, atirando com as duas mãos.');
		d.put('h', t + 50, { ...d.him(18), y: H - 1.5 }); d.play('h', t - 6, 'web_rajada_ar', 0, 8); [[-.6, .7], [.7, .5], [-.2, -.5], [.4, -.1], [-.9, 0], [.9, -.4]].forEach(([a, b], i) => { d.web(t + i * 7, t + 74, i % 2 ? 'L' : 'R', { on: 'g', part: 'Torso', at: [a, b, 0] }, { slack: .25 }); d.fx.push([t + i * 7 + 2, 'Golpe', [x + a, H + 3 + b, z + .6], .35, [0, 0, -1]]); }); d.play('g', t + 3, 'golpeado', 0, 3, .5);
		const y = t + 52; d.play('h', y - 12, 'web_puxao_ar', 2, 7); d.mark(y - 10, 'Puxa a si mesmo', 'Agora quem voa é ele, até as costas dela.'); d.put('h', y + 2, { ...d.him(17), y: H - 1 }); d.play('h', y + 6, 'web_voadora', 0, 9); d.put('h', y + 22, { x: 1.4, y: H + 1, z: z + 3, yaw: 0 }); d.play('g', y, 'ar_dobrar', 0, 6, .5);
		// round them, striking
		const c = { x, z }, a = y + 24, at = (q, r = 3.6) => { const [i, j] = ahead(q); return { x: c.x - i * r, z: c.z - j * r, yaw: q, y: H, pitch: 0 }; }; d.mark(a, 'Gira batendo', 'Um golpe de cada lado, sempre preso nela.');
		const seq = [[a + 6, 'web_ar_dois', 40, 5], [a + 24, 'web_ar_lado', 130, 8], [a + 42, 'web_ar_joelho', 220, 9], [a + 60, 'web_ar_soco', 320, 8]]; for (const [f, id, q] of seq) { d.hit(f, id, 6, 8); d.put('h', f, at(q, id === 'web_ar_lado' ? 3.9 : 3.4)); const [i, j] = ahead(q); d.bang(f, [c.x - i, H + 3.2, c.z - j], 1.1, [i, .1, j], .045); d.play('g', f, id === 'web_ar_joelho' ? 'ar_dobrar' : 'girar', 0, 2); } d.put('g', a, d.foe());
		const w = a + 72, e = w + 52; d.web(w - 6, w + 10, 'R', { on: 'g', part: 'Torso', at: [0, .9, 0] }); d.play('h', w - 4, 'web_sobre', 0, 6); d.put('h', w + 8, { x, y: H + 6.4, z: z + .5, yaw: 350 }); d.play('h', w + 20, 'web_enrola_ar', 0, 8); circle(d, w + 22, e, c, 360, 1080, 4.6, q => H + 2.2 - 3 * q); d.play('g', w + 8, 'web_amarrado', 0, 12); d.put('g', w, { yaw: 180 }); d.wraps.push({ from: w + 22, to: e, end: 9999, bands: 11 }); d.web(w + 20, e + 26, 'R', { on: 'g', part: 'Torso', at: [.4, 0, 0] }, { slack: .1 }); d.web(w + 24, e + 26, 'L', { on: 'g', part: 'Torso', at: [-.4, .4, 0] }, { slack: .1 }); d.mark(w, 'Por cima e amarra', 'Prende uma parte do corpo enquanto passa.');
		const v = e + 40; d.play('h', e, 'web_ar_guarda', 0, 8); d.put('h', e + 16, { x, y: H + 5, z: z + 13, yaw: 1080 }); d.play('h', v - 18, 'web_voadora', 0, 8); d.put('h', v - 12, { x, y: H + 4.6, z: z + 12 }); d.put('h', v, { x, y: H + .5, z: z + 4.1, by: 'line' }); d.play('h', v - 4, 'web_voadora_bate', 0, 3); d.put('g', v, { ...d.foe() }); d.bang(v, [x, H + 3.2, z + 1], 2.1, [0, 0, -1], .12); d.mark(v - 20, 'Voadora', 'Solta, ganha impulso e entra.'); d.put('g', v + 20, { z: z - 9, y: H + 1, pitch: -14, by: 'stop' });
		const h = v + 58; d.wraps.push({ from: v + 18, to: h - 8, end: 9999, bands: 9, legs: true }); d.play('h', v + 14, 'web_rajada_ar', 0, 10, 1.3); d.put('h', v + 20, { z: z + 7, y: H + 3, by: 'stop' }); for (let i = 0; i < 5; i++) d.web(v + 18 + i * 5, h + 1, i % 2 ? 'L' : 'R', { on: 'g', part: 'Torso', at: [i % 2 ? .5 : -.5, .6 - i * .3, 0] }, { slack: .1 }); d.play('h', h - 18, 'web_arremessa', 0, 7); d.put('h', h, { z: z + 6, y: H + 3.4 }); d.put('g', h - 8, { z: z - 9, y: H + 7, pitch: 10 }); d.put('g', h, { z: z - 8, y: H + 6.4, pitch: 30 }); d.mark(v + 16, 'Amarra tudo e arremessa', 'Mais teia nos braços e nas pernas, uma volta por cima da cabeça, e chão.');
		const l = h + 22; d.shakes.push([h, .2]); d.trails.push([h, l]); d.put('g', l, { x: 0, y: -1.8, z: z - 16, pitch: 80, by: 'line' }); d.hole(l, 0, z - 16, 1.9); d.bang(l, [0, 1.2, z - 16], 2.2, [0, 1, 0], .14); d.put('g', l + 4, { y: FLAT, pitch: 90 }); d.put('g', l + 90, { pitch: 90 }); d.play('h', h + 30, 'web_mergulho', 0, 14); d.put('h', h + 26, { y: H + 2, z: z + 4 }); d.put('h', l + 48, { y: .5, z: z - 6, by: 'fall' }); d.play('h', l + 47, 'web_pouso', 0, 4); d.put('h', l + 50, { y: 0 });
		return d.end(l + 104, { camera: [[0, 66, 4, 1], [t + 26, 34, 2, .9], [y - 1, 30, 3, .9], [y, 80, 4, 1], [a, 74, 8, .95], [a + 40, 56, 16, .95], [w - 1, 40, 10, .95], [w, 60, -2, .95], [e, 96, 12, .92], [e + 1, 96, 6, 1], [v, 76, 3, .95], [v + 30, 40, 2, .95], [h, 50, -4, 1.05], [l, 56, 14, 1.15], [l + 104, 40, 8, 1.05]] });
	};
	return out;
}

// The webs of a scene, for the page to draw after the bodies -----------------------------------------------------------------
export function attach(scene) {
	const w = webs(scene), v = (x, y, z) => new THREE.Vector3(x, y, z), ARM = { R: 'RightArm', L: 'LeftArm' };
	const draw = (now, f, him, foe, camera) => {
		w.begin(camera);
		const same = g => !now.cuts.some(c => g < c && f >= c), who = { h: him, g: foe };
		for (const l of now.webs ?? []) {
			if (f < l.from || f > l.to + 16 || !same(l.from)) continue;
			const from = v(0, -1.02, 0).applyMatrix4(him.parts[ARM[l.hand]]), body = l.what.on && who[l.what.on], to = body ? v(...l.what.at) : v(...l.what), chest = v().setFromMatrixPosition(him.parts.Torso);
			let normal;
			if (body) { const m = body.parts[l.what.part], back = chest.clone().applyMatrix4(m.clone().invert()).z; to.z = l.what.at[2] + (back > 0 ? .54 : -.54); to.applyMatrix4(m); normal = v(0, 0, back > 0 ? 1 : -1).transformDirection(m); } else normal = v(...(l.normal ?? [0, 1, 0]));
			const age = (f - l.from) / 60;
			w.line(from, to, { age, slack: l.slack ?? 0, gone: Math.max(0, (f - l.to) / 16), seed: l.seed });
			w.splat(to, normal, { age: age - from.distanceTo(to) / 420, size: body ? .75 : 1.5, seed: l.seed + 3 });
		}
		for (const r of now.wraps ?? []) if (f >= r.from && f < r.end && same(r.from)) { const how = Math.min(1, (f - r.from) / (r.to - r.from)); w.wrap(foe.parts.Torso, how, { bands: r.bands, seed: r.from, ...(r.x ? { x: r.x, z: .56, low: -.6, top: .5 } : {}), ...(r.legs ? { top: -1.35, low: -2.75, legs: true } : {}) }); }
		for (const s of now.senses ?? []) w.sense(v(0, 0, 0).applyMatrix4(him.parts.Head), (f - s) / 60);
		w.end();
	};
	draw.webs = w; return draw;
}
