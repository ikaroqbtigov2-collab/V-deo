// Unbreakable's page: his combo and his four moves, on the street and in the air, as data for briga_cena.js. The times are
// the ones of UnbreakableKit, and whoever he holds goes the way the game takes them (unbreakable_paths.js).
import { Duel } from './briga.js';
import { CLIPS } from './unbreakable_clips.js';
import { BEFORE } from './unbreakable_antes.js';
import { PATHS } from './unbreakable_paths.js';
export const EXTRA = CLIPS;
export const OLD = { ...BEFORE, unb_guarda: null }; // the button "Antes"; null: the guard everybody has (guarda)

const D = Math.PI / 180, FLAT = -2.5, FIST = 3.2;
const ahead = yaw => [-Math.sin(yaw * D), -Math.cos(yaw * D)];

// GrabPaths.at, in the page's own terms: { y, z, pitch, turn } at frame f
function held(id, f) {
	const k = PATHS[id], n = k.length;
	f = Math.min(Math.max(f, 0), k[n - 1].t);
	let i = 0;
	while (i < n - 2 && f > k[i + 1].t) i++;
	const a = k[i], b = k[i + 1], p = k[i - 1], q = k[i + 2], span = b.t - a.t, u = (f - a.t) / span, u2 = u * u, u3 = u2 * u;
	const slope = (x, y, z, tx, ty, tz) => { const l = (y - x) / (ty - tx), r = (z - y) / (tz - ty); return l * r <= 0 ? 0 : 2 * l * r / (l + r); };
	const v = c => {
		const va = a[c] ?? 0, vb = b[c] ?? 0, ma = p ? slope(p[c] ?? 0, va, vb, p.t, a.t, b.t) : 0, mb = q ? slope(va, vb, q[c] ?? 0, a.t, b.t, q.t) : (vb - va) / span;
		return (2 * u3 - 3 * u2 + 1) * va + (u3 - 2 * u2 + u) * span * ma + (3 * u2 - 2 * u3) * vb + (u3 - u2) * span * mb;
	};
	return { y: v('y'), z: v('z'), pitch: v('pitch'), turn: v('turn') };
}
const LONG = id => PATHS[id].at(-1).t;

class Fight extends Duel {
	// a clip whose blow falls on frame t, started `lead` frames before it as the game does
	hit(t, id, lead, fade = 5) { const at = this.all[id].hit; this.play('h', t - lead, id, Math.max(0, at - lead), fade); }
	// from f0 to f1 he is where me(f) says, with somebody in his hands
	carry(f0, f1, id, me) {
		const one = f => {
			const m = me(f), o = held(id, f - f0), yaw = m.yaw + o.turn, [a, b] = ahead(yaw);
			this.put('h', f, { pitch: 0, ...m, by: 'line' });
			this.last = { x: m.x - a * o.z, y: m.y + o.y, z: m.z - b * o.z, yaw: yaw + 180, pitch: -o.pitch };
			this.put('g', f, { ...this.last, by: 'line' });
		};
		for (let f = f0; f < f1; f += 2) one(f);
		one(f1);
	}
	bang(t, at, size, dir, shake = .06 + .06 * size, still = .05) { this.fx.push([t, 'Golpe', at, size, dir]); this.shakes.push([t, shake]); this.stops.push([t, still]); }
	hole(t, x, z, size) { this.fx.push([t, 'Land', [x, .1, z], size]); this.props.push([t, 'cratera', [x, 0, z], size * .65]); this.shakes.push([t, .16 + size * .16]); this.stops.push([t, .04 + size * .03]); }
	// on the back on the street at t, and up again
	lie(t, at, stay = 60, up = 34) { this.put('g', t, { ...at, y: FLAT, by: at.by }); this.play('g', t, 'tombo', 0, 6, .8); this.put('g', t + stay, { pitch: at.pitch }); this.put('g', t + stay + up, { y: 0, pitch: Math.round(at.pitch / 360) * 360 }); }
}

export const LIST = [
	{ id: 'parado', side: 'chao', name: 'Parado', title: 'Unbreakable parado', cast: ['Unbreakable', 'Prisioneiro'], old: true },
	{ id: 'combo', side: 'chao', name: 'Combo', title: 'Unbreakable: combo', cast: ['Unbreakable', 'Prisioneiro'], old: true },
	{ id: 'orbita', side: 'chao', name: 'Quebra-órbita', title: 'Q: Quebra-órbita', cast: ['Unbreakable', 'Mascarado'] },
	{ id: 'persegue', side: 'chao', name: 'Perseguição', title: 'E: Perseguição implacável', cast: ['Unbreakable', 'Invasor'] },
	{ id: 'devolve', side: 'chao', name: 'Devolução', title: 'R: Devolução expressa', cast: ['Unbreakable', 'Mascarado'] },
	{ id: 'especial', side: 'chao', name: 'Não vou parar!', title: 'G: Não vou parar!', cast: ['Unbreakable', 'Prisioneiro'] },
	{ id: 'combo_ar', side: 'ceu', name: 'Combo', title: 'Unbreakable: combo no ar', cast: ['Unbreakable', 'Invasor'] },
	{ id: 'orbita_ar', side: 'ceu', name: 'Quebra-órbita', title: 'Q: Quebra-órbita', cast: ['Unbreakable', 'Prisioneiro'] },
	{ id: 'persegue_ar', side: 'ceu', name: 'Perseguição', title: 'E: Perseguição implacável', cast: ['Unbreakable', 'Mascarado'] },
	{ id: 'devolve_ar', side: 'ceu', name: 'Devolução', title: 'R: Devolução expressa', cast: ['Unbreakable', 'Invasor'] },
	{ id: 'especial_ar', side: 'ceu', name: 'Não vou parar!', title: 'G: Não vou parar!', cast: ['Unbreakable', 'Prisioneiro'] },
];

export function scenes(all) {
	const out = {};
	const meet = (o, from, run = 'correr') => {
		const d = new Fight(all, o), sky = d.y > 5;
		d.play('h', -60, sky ? 'impulso' : run, 0, 0, sky ? 1 : 1.25); d.play('g', -60, sky ? 'ar_guarda' : 'guarda', 0, 0);
		d.put('h', 0, d.him(from)); d.put('g', 0, d.foe());
		return d;
	};
	const past = all.unb_soco1 === BEFORE.unb_soco1; // the button "Antes"
	out.parado = () => {
		const d = new Fight(all, { z: -4 });
		d.play('h', -540, 'unb_parado', 0, 0); d.play('g', -60, 'guarda', 0, 0); d.put('h', 0, { x: 0, y: 0, z: 0, yaw: 0, pitch: 0 }); d.put('g', 0, { x: 0, y: 0, z: -40, yaw: 180, pitch: 0 });
		d.mark(0, 'Parado', past ? 'Como estava: quase sem se mexer.' : 'Peso numa perna, depois na outra. A respiração começa no peito e passa para os ombros e as mãos.');
		if (!past) d.mark(186, 'Estala o pescoço', 'Sobe o ombro direito, joga para trás e estala o pescoço.');
		if (!past) d.mark(312, 'Punho na palma', 'Não sabe esperar. Depois volta e o ciclo recomeça sem emenda.');
		d.play('h', 540, 'unb_guarda', 0, 14); d.mark(540, 'Guarda', past ? 'Como estava: a guarda igual para todos os personagens.' : 'Depois de lutar fica assim por alguns segundos: um punho armado na costela, a outra mão na frente.');
		return d.done(924, { camera: [[0, 200, 5, .72, 0], [300, 160, 5, .72, 0], [540, 200, 5, .72, 0], [924, 160, 5, .72, 0]] });
	};
	const rest = (d, f, fade = 20) => d.play('h', f, 'unb_parado', 0, fade);

	out.combo = () => {
		const d = meet({ z: -4 }, 17), t = 44;
		d.mark(0, 'Combo', past ? 'Como estava. Mesmo dano e mesmo tempo.' : 'Por cima, gancho, ombro e soco voando. O fim de cada golpe já é a carga do próximo, e ele anda para a frente em cada um. Dano e tempo não mudaram.');
		d.strike(t, 'unb_soco1', { fade: 9, push: 1.4, size: 1.1 });
		d.strike(t + 19, 'unb_gancho', { react: 'girar', side: .7, gap: 3.3, push: 1.2, size: 1.1 });
		d.strike(t + 38, 'unb_ombro', { react: 'dobrar', high: 2.8, gap: 3, push: 1.8, size: 1.3 });
		d.strike(t + 64, 'unb_voador', { react: null, push: 0, gap: 3.6, size: 1.9, still: .1 });
		d.mark(t + 56, 'Final', 'Joga longe. Cada golpe que entra enche a barra de impulso.');
		d.trails.push([t + 65, t + 88]); d.fall(t + 64, 16, 27, 1.6, 66);
		d.play('h', t + 64 + 56, 'unb_guarda', 0, 14);
		return d.done(t + 168, { camera: [[0, 74, 6, 1], [t + 50, 60, 6, .95], [t + 100, 56, 7, 1], [t + 168, 62, 8, 1.05]] });
	};

	out.orbita = () => {
		const d = meet({ z: -6 }, 17), t = 46, top = t + 42;
		d.mark(0, 'Avança', 'Com o pé no chão é um gancho que nasce nos joelhos.');
		d.hit(t, 'unb_orbita', 17, 8); d.put('h', t - 17, d.him(12)); d.put('h', t, d.him(3)); d.put('g', t, d.foe());
		d.bang(t, d.on(3.9), 2, [0, 1, -.1], .24, .11); d.hole(t, 0, -6, .75);
		d.mark(t - 6, 'Para cima', '21 de dano. O chão cede embaixo e quem está colado também sente.');
		d.play('g', t, 'ar_recuar', 0, 2); d.play('g', t + 7, 'nocaute', 0, 9); d.trails.push([t + 1, t + 28]);
		d.put('g', top, { ...d.foe(), y: 25, z: -8, pitch: -24, by: 'stop' });
		// after them, while they are still up there
		const b = top + 14, l = b + 32;
		d.mark(t + 30, 'Continua no ar', 'Dá tempo de subir atrás e emendar o combo do ar.');
		d.play('h', t + 26, 'impulso', 0, 9); d.put('h', t + 24, { ...d.him(3) }); d.put('h', b - 6, { x: 0, y: 23, z: -3.5 });
		d.put('g', b, { y: 24, z: -8.4, pitch: -10 });
		d.y = 24; d.z = -8.4; d.strike(b, 'ar_frente', { react: null, push: 0, gap: 3.6, size: 1.9, still: .1, fade: 7 });
		d.play('g', b, 'ar_dobrar', 0, 2); d.play('g', b + 6, 'nocaute', 0, 8); d.trails.push([b + 1, l]);
		d.put('g', l, { ...d.foe(), y: -1.6, z: -40, pitch: -80, by: 'fall' }); d.fx.push([l, 'Land', [0, .1, -40], 1.2]); d.shakes.push([l, .25]);
		d.lie(l + 6, { x: 0, z: -43, yaw: 180, pitch: -90, by: 'stop' }, 80); d.play('h', b + 40, 'ar_guarda', 0, 20);
		// and what a miss costs
		const c = l + 56, g = c + 34;
		d.cut(c, { x: 0, y: 0, z: -6, yaw: 0 });
		d.mark(c, 'Se errar', 'Quase um segundo de braço no ar. É a hora de bater nele.');
		d.play('h', c, 'correr', 0, 0, 1.25); d.play('g', c, 'guarda', 0, 0); d.put('h', c, { ...d.him(14), pitch: 0 }); d.put('g', c, d.foe());
		d.hit(g, 'unb_orbita', 17, 8); d.put('h', g - 17, d.him(9)); d.put('h', g, d.him(3)); d.put('h', g + 44, d.him(3));
		d.put('g', g - 14, d.foe()); d.play('g', g - 16, 'dash_frente', 4, 5, 1.1); d.put('g', g + 4, { x: 8, z: -7, yaw: 180, by: 'stop' }); d.put('g', g + 16, { x: 8, z: -7, yaw: 100 });
		d.play('g', g + 14, 'correr', 0, 9, 1.2); d.put('g', g + 36, { x: 3.4, z: -3.2, yaw: 88, by: 'line' });
		d.play('g', g + 34, 'masc_giro', 0, 5); d.bang(g + 44, [.9, 3.2, -3.1], 1.5, [-1, .1, 0]); d.play('h', g + 44, 'girar', 0, 3);
		d.put('h', g + 60, { x: -3, z: -3, by: 'stop' }); d.play('g', g + 74, 'guarda', 0, 14); d.play('h', g + 76, 'unb_parado', 0, 16);
		return d.done(g + 104, { camera: [[0, 66, 5, 1], [t, 60, 2, 1], [top, 66, -2, 1.05], [b, 74, 2, 1], [l, 66, 8, 1.1], [c, 66, 6, 1], [g, 50, 7, 1], [g + 104, 40, 8, 1.05]] });
	};

	out.persegue = () => {
		const d = new Fight(all, { z: -22 }), t0 = 34, t = t0 + 7 + 17;
		d.play('h', -60, 'unb_parado', 0, 0); d.play('g', -60, 'guarda', 0, 0); d.put('h', 0, d.him(36)); d.put('g', 0, d.foe());
		d.mark(0, 'Escolhe', 'Um alvo na mira, a até 46 studs.');
		d.play('h', t0 - 16, 'unb_arranque', 0, 9); d.put('h', t0, d.him(36)); d.play('h', t0 + 5, 'unb_deslize', 0, 7); d.put('h', t - 2, { ...d.him(4), by: 'line' });
		d.mark(t0, 'Desliza', '104 studs por segundo, raspando a rua. Ele vira pouco: uma esquiva para o lado no fim escapa.');
		for (let k = 0; k < 7; k++) d.fx.push([t0 + 6 + k * 3, 'Scrape', [k % 2 ? .6 : -.6, .1, 11 - k * 4.8], 1]);
		d.hit(t, 'unb_desequilibra', 5, 3); d.put('h', t, { ...d.him(2.9), by: 'line' }); d.put('g', t, d.foe());
		d.bang(t, d.on(3, .5), 1.7, [0, .15, -1], .2, .09); d.play('g', t, 'dobrar', 0, 2);
		d.mark(t - 4, 'Ombro', '17 de dano e o alvo fica dobrado, sem reação.');
		d.move(2.4); d.put('g', t + 12, { ...d.foe(), by: 'stop' }); d.put('h', t + 14, { ...d.him(3.3), by: 'stop' });
		const e = t + 24;
		d.hit(e, 'unb_extra', 7, 5); d.put('h', e, d.him(3)); d.put('g', e, d.foe());
		d.bang(e, d.on(3.4), 1.6, [0, .2, -1], .16, .08); d.trails.push([e + 1, e + 22]); d.mark(e - 6, 'Mais um', 'A tecla de novo: um golpe rápido a mais, só um.');
		d.fall(e, 17, 27, 1.7, 60); rest(d, e + 34);
		const c = e + 96, g = c + 26 + 14;
		d.cut(c, { x: 0, y: 0, z: -14, yaw: 0 });
		d.mark(c, 'Se errar', 'Passa direto e ainda precisa frear: meio segundo aberto.');
		d.play('h', c, 'unb_deslize', 0, 0); d.play('g', c, 'guarda', 0, 0); d.put('h', c, { ...d.him(34), pitch: 0 }); d.put('g', c, { ...d.foe(), pitch: 0 });
		d.play('g', c + 9, 'dash_frente', 4, 5, 1.1); d.put('g', c + 9, d.foe()); d.put('g', c + 26, { x: 9, z: -14.5, by: 'stop' }); d.put('g', c + 50, { x: 9, z: -15, yaw: 60 }); d.play('g', c + 48, 'guarda', 0, 14);
		d.put('h', c + 25, { x: 0, z: -22, by: 'line' }); d.play('h', c + 25, 'unb_derrapa', 0, 5); d.put('h', c + 48, { x: 0, z: -33, by: 'stop' }); d.put('h', c + 66, { yaw: 0 }); d.put('h', c + 92, { yaw: -150 }); rest(d, c + 74);
		for (let k = 0; k < 9; k++) d.fx.push([c + 4 + k * 4, 'Scrape', [k % 2 ? .7 : -.7, .1, 15 - k * 5.7], 1]);
		return d.done(c + 116, { camera: [[0, 28, 8, .8], [t0, 34, 6, .8], [t, 70, 5, 1], [e, 62, 6, .98], [e + 60, 58, 8, 1.05], [c, 40, 9, .8], [g, 52, 8, .8], [c + 116, 74, 8, .95]] });
	};

	out.devolve = () => {
		const d = meet({ z: 6 }, 26), t = 48, g = t + 12, w = g + 33, h = w + 14;
		d.mark(0, 'Chega correndo', 'Quanto mais rápido ele vem, mais forte termina: até 40% a mais, e nunca passa disso.');
		d.play('h', t - 14, 'unb_agarra', 0, 7); d.put('h', t - 14, d.him(13)); d.put('h', t, d.him(9)); d.put('h', g, { ...d.him(2.8), by: 'line' }); d.put('g', g, d.foe());
		d.mark(t - 16, 'Braços abertos', 'Aqui dá para parar: qualquer golpe nele nesse instante corta o agarrão. Bloquear não adianta.');
		d.fx.push([g, 'Golpe', d.on(3, -1), .5, [0, .2, -1]]); d.stops.push([g, .06]); d.play('g', g, 'recuar', 2, 3); d.play('g', g + 4, 'levado', 0, 7);
		d.play('h', g + 4, 'unb_arrasta', 0, 8, 1.4); d.mark(g + 6, 'Arrasta', 'De costas no asfalto, 33 studs.');
		const from = d.him(2.8), me = f => ({ ...from, z: from.z - Math.min(f - g, 33) - Math.max(f - w, 0) * .23 });
		d.carry(g, w, 'scrape', me);
		for (let k = 0; k < 9; k++) d.fx.push([g + 9 + k * 3, 'Scrape', [k % 2 ? .8 : -.8, .1, me(g + 9 + k * 3).z - 4.6], 1.1]);
		d.hit(h, 'unb_devolve', 14, 6); d.carry(w, h, 'yank', me);
		const p = d.last;
		d.bang(h, [p.x, 3.4, p.z + .6], 2.1, [0, 1, -.2], .26, .12); d.mark(h - 8, 'Para cima', '25 de dano, ou 35 vindo na velocidade máxima.');
		d.play('g', h, 'ar_dobrar', 0, 2); d.play('g', h + 7, 'nocaute', 0, 9); d.trails.push([h + 1, h + 28]);
		d.put('g', h + 38, { x: 0, y: 21, z: p.z - 8, yaw: 180, pitch: -30, by: 'stop' }); d.put('g', h + 74, { y: -1.6, z: p.z - 14, pitch: -84, by: 'fall' });
		d.fx.push([h + 74, 'Land', [0, .1, p.z - 14], 1.1]); d.shakes.push([h + 74, .22]); d.lie(h + 80, { x: 0, z: p.z - 15.5, yaw: 180, pitch: -90, by: 'stop' }, 50);
		d.put('h', h + 40, me(h)); rest(d, h + 48);
		return d.done(h + 160, { camera: [[0, 60, 6, .9], [t, 64, 5, .95], [g + 6, 74, 5, 1.05], [w, 78, 4, 1.05], [h, 66, 3, 1], [h + 38, 60, 0, 1.1], [h + 80, 56, 8, 1.05], [h + 160, 56, 8, 1.1]] });
	};

	// two people come down together and the street takes it
	const crash = (d, l, x, z, yaw) => {
		const [a, b] = ahead(yaw), hx = x - a * 2.4, hz = z - b * 2.4;
		d.hole(l, x, z, 2.3); d.bang(l, [x, 1.4, z], 2.2, [0, -1, 0], .5, .16);
		d.put('h', l, { x: hx, y: 0, z: hz, yaw, by: 'fall' }); d.put('g', l, { x, y: FLAT, z, yaw: yaw + 180, pitch: -90, by: 'fall' });
		d.put('h', l + 60, { x: hx, z: hz }); d.put('h', l + 104, { x: hx - a * 1.9 - b * .9, z: hz - b * 1.9 + a * .9 }); d.play('g', l, 'tombo', 0, 5, .45);
		d.play('h', l + 82, 'unb_vitoria', 0, 22, .8);
	};

	out.especial = () => {
		const d = new Fight(all, { z: 8 }), t = 56, NOW = { gap: 3, size: 1.5 };
		d.play('h', -60, 'unb_parado', 0, 0); d.play('g', -60, 'guarda', 0, 0); d.put('h', 0, d.him(30)); d.put('g', 0, d.foe());
		d.play('h', 20, 'unb_arranque', 0, 8); d.put('h', 34, d.him(30)); d.play('h', 38, 'unb_deslize', 0, 6);
		d.mark(0, 'Arranca', 'Um alvo só. Se ele não alcançar ninguém, 40% da carga volta.');
		for (let k = 0; k < 5; k++) d.fx.push([38 + k * 4, 'Scrape', [k % 2 ? .6 : -.6, .1, 32 - k * 5], 1]);
		d.hit(t, 'unb_desequilibra', 5, 3); d.put('h', t, { ...d.him(2.9), by: 'line' }); d.put('g', t, d.foe());
		d.bang(t, d.on(3, .5), 1.8, [0, .12, -1], .2, .09); d.play('g', t, 'dobrar', 0, 2); d.mark(t - 4, '1. Ombro', 'Joga para trás, de pé.');
		d.move(11); d.put('g', t + 20, { ...d.foe(), by: 'stop' }); for (let k = 0; k < 3; k++) d.fx.push([t + 3 + k * 5, 'Scrape', [0, .1, 5 - k * 3], .8]);
		const a = t + 30;
		d.play('h', t + 11, 'unb_deslize', 0, 6); d.put('h', t + 8, { z: 9.4 }); d.put('h', a - 8, d.him(3.6)); d.mark(a - 10, '2. Alcança', 'Dois socos antes de ele se firmar.');
		d.strike(a, 'unb_soco1', { ...NOW, react: 'recuar', push: .7 }); d.strike(a + 13, 'unb_gancho', { ...NOW, react: 'girar', side: .7, push: .5, speed: 1.1 });
		const g = a + 24, s = g + LONG('spin');
		d.mark(g - 2, '3 e 4. Agarra e gira', 'Uma volta inteira de braço esticado, e para cima.');
		const me = d.him(2.9); d.play('h', g, 'unb_rodopio', 0, 6); d.play('g', g, 'levado', 0, 7); d.carry(g, s, 'spin', () => me);
		for (let k = 0; k < 6; k++) d.fx.push([g + 9 + k * 3, 'Scrape', [me.x + Math.sin(k * 1.1) * 3.4, .1, me.z - Math.cos(k * 1.1) * 3.4], .8]);
		const p = d.last; d.bang(s, [p.x, p.y + 3, p.z], 1.7, [0, 1, 0], .2, .08); d.trails.push([s + 1, s + 24]);
		d.play('g', s, 'ar_recuar', 0, 3); d.play('g', s + 7, 'nocaute', 0, 9);
		const top = s + 34, X = me.x, Z = me.z - 5;
		d.put('g', top, { x: X, y: 23, z: Z, yaw: 180, pitch: -30, by: 'stop' }); d.play('h', s + 16, 'impulso', 0, 8); d.put('h', s + 12, me); d.put('h', top - 2, { x: X, y: 27, z: Z + 3.4, yaw: 0 });
		const f = top + 16, l = f + 13;
		d.mark(s + 6, '5. Desce em cima', 'Sobe atrás, os dois punhos, e os dois juntos até a rua.');
		d.hit(f, 'unb_final', 20, 8); d.put('h', f, { x: X, y: 24.6, z: Z + 2.3 }); d.put('g', f, { y: 22.8, pitch: -74 }); d.bang(f, [X, 25.6, Z], 2.2, [0, -1, 0], .22, .12); d.trails.push([f + 1, l]);
		d.play('g', f, 'levado', 0, 5); crash(d, l, X, Z, 0); d.mark(l - 1, 'Asfalto', '36 no alvo, 14 em quem estiver a até 14 studs.');
		return d.done(l + 200, { camera: [[0, 50, 7, .85], [t, 70, 5, 1], [a, 62, 5, .95], [g, 50, 8, .98], [s, 60, 3, 1.05], [top, 74, 0, 1], [f, 78, 4, .95], [l, 70, 9, 1.2], [l + 80, 100, 8, 1.15], [l + 200, 138, 6, .95]] });
	};

	// In the air ------------------------------------------------------------------------------------------------------------
	out.combo_ar = () => {
		const d = meet({ x: 5, y: 33, z: -4 }, 46), t = 50, e = t + 67, l = e + 27;
		d.mark(0, 'Combo', 'Ombro, joelho, chute girando. No quarto golpe ele escolhe: para cima, para a frente ou para baixo.');
		d.strike(t, 'ar_ombro', { react: 'ar_recuar', push: 5, rise: 1.2, gap: 4, size: 1.3, fade: 8 });
		d.strike(t + 19, 'ar_joelho', { react: 'ar_dobrar', push: 3, rise: 1.6, gap: 3.1, high: 2.9, turn: 14, size: 1.2 });
		d.strike(t + 40, 'ar_chute', { react: 'ar_girar', push: 4.5, rise: .8, gap: 3.7, high: 3.9, turn: 12, size: 1.4, side: .8 });
		d.strike(e, 'ar_baixo', { react: null, push: 0, gap: 3.4, high: 2.5, down: true, turn: 10, size: 2, still: .12 });
		d.mark(e - 12, 'Para baixo', 'A vítima abre a rua. Quem voa pode mergulhar atrás.');
		d.play('g', e, 'ar_dobrar', 0, 2); d.play('g', e + 6, 'nocaute', 0, 9); d.trails.push([e + 1, l]);
		d.move(9); d.y = 0; d.put('g', l, { ...d.foe(), y: -1.6, pitch: -80, by: 'line' }); d.hole(l, d.x, d.z, 2.1); d.lie(l + 5, { ...d.foe(), pitch: -90 }, 90);
		d.play('h', e + 34, 'ar_guarda', 0, 20);
		return d.done(l + 90, { camera: [[0, 60, 2, 1], [50, 80, 3, 1], [e, 108, 2, 1], [l, 104, 10, 1.6, .9], [l + 90, 96, 9, 1.4, .9]] });
	};

	out.orbita_ar = () => {
		const d = meet({ x: 9, y: 32, z: -6, yaw: 40 }, 34), t = 52, w = t + 20;
		d.mark(0, 'Avança', 'No ar o corpo inteiro gira antes do soco.');
		d.hit(t, 'unb_giro', 20, 8); d.put('h', t - 20, d.him(15)); d.put('h', t, d.him(3.2)); d.put('g', t, d.foe());
		const [a, b] = ahead(40);
		d.bang(t, d.on(3.4), 2.2, [a, .05, b], .26, .12); d.mark(t - 16, 'Manda longe', '22 de dano. Com prédio no caminho, ele abre a parede.');
		d.play('g', t, 'ar_dobrar', 0, 2); d.play('g', t + 6, 'nocaute', 0, 8); d.trails.push([t + 1, w]);
		const far = (d.x + 21.9) / -a; d.move(far); d.put('g', w, { ...d.foe(), pitch: -14, by: 'line' });
		d.fx.push([w, 'Parede', [-22.7, d.y + 3.2, d.z], 1.8, [1, .15, 0]], [w, 'Golpe', [-21.4, d.y + 3.2, d.z], 1.8, [1, 0, 0]]); d.props.push([w, 'furo', [-22.94, d.y + 3.2, d.z], 1.1]); d.shakes.push([w, .5]); d.stops.push([w, .1]);
		d.play('g', w, 'ar_recuar', 0, 2, .6); d.y -= 8; d.x += 3; d.put('g', w + 44, { ...d.foe(), pitch: 22, by: 'fall' }); d.play('g', w + 40, 'ar_frear', 0, 8); d.put('g', w + 76, d.foe());
		d.play('h', t + 56, 'ar_guarda', 0, 18);
		return d.done(w + 100, { camera: [[0, 96, 2, .95], [t, 128, 2, .95], [w, 142, 3, 1], [w + 100, 150, 5, 1]] });
	};

	out.persegue_ar = () => {
		const d = new Fight(all, { x: 6, y: 30, z: -20, yaw: 0 }), t0 = 30, t = t0 + 7 + 19;
		d.play('h', -60, 'ar_guarda', 0, 0); d.play('g', -60, 'impulso', 0, 0); d.put('h', 0, { x: -10, y: 24, z: 34, yaw: -10 }); d.put('g', 0, { x: 24, y: 28, z: -14, yaw: 78 });
		d.mark(0, 'Intercepta', 'Vai para onde o alvo está indo, até 75 studs, a 165 por segundo.');
		d.put('g', t, { ...d.foe(), yaw: 78 }); d.put('h', t0, { x: -10, y: 24, z: 34, yaw: -14 }); d.play('h', t0 - 4, 'unb_lanca', 0, 9);
		const yaw = -16, [a, b] = ahead(yaw), hit = { x: 6 - a * 2.9, y: 30, z: -20 - b * 2.9, yaw };
		d.put('h', t, { ...hit, by: 'line' }); d.hit(t, 'unb_corpo', 5, 3); d.trails.push([t + 1, t + 5]);
		d.bang(t, [6, 33, -19.4], 1.9, [a, .1, b], .22, .1); d.play('g', t, 'ar_dobrar', 0, 2); d.mark(t - 4, 'Corpo', '17 de dano, com o corpo todo, cruzando a trajetória dele.');
		d.yaw = yaw; d.move(5); d.put('g', t + 14, { ...d.foe(), yaw: yaw + 180, by: 'stop' }); d.put('h', t + 14, { ...d.him(3.2), by: 'stop' });
		const e = t + 25;
		d.hit(e, 'unb_extra_ar', 7, 5); d.put('h', e, d.him(3)); d.put('g', e, d.foe()); d.bang(e, d.on(3.4), 1.7, [a, .15, b], .18, .09); d.mark(e - 6, 'Mais um', 'A tecla de novo, e manda embora.');
		d.play('g', e, 'ar_recuar', 0, 2); d.play('g', e + 6, 'nocaute', 0, 8); d.trails.push([e + 1, e + 24]);
		d.move(30); d.y += 3; d.put('g', e + 32, { ...d.foe(), pitch: -16, by: 'stop' }); d.play('g', e + 28, 'ar_frear', 0, 10); d.put('g', e + 62, d.foe()); d.play('h', e + 30, 'ar_guarda', 0, 18);
		return d.done(e + 96, { camera: [[0, 64, 3, .75], [t0, 66, 3, .75], [t, 82, 2, .95], [e, 74, 3, 1], [e + 40, 62, 4, .95], [e + 96, 58, 4, .95]] });
	};

	out.devolve_ar = () => {
		const d = meet({ x: -13, y: 26, z: 0 }, 40), t = 46, g = t + 11, w = g + 33, h = w + 16;
		d.mark(0, 'Chega voando', 'A velocidade da chegada vira impacto, até o limite.');
		d.play('h', t - 14, 'unb_agarra_ar', 0, 8); d.put('h', t - 14, d.him(24)); d.put('h', t, d.him(14)); d.put('h', g, { ...d.him(2.8), by: 'line' }); d.put('g', g, d.foe());
		d.mark(t - 16, 'Captura', 'Um golpe nele antes de fechar os braços corta tudo.');
		d.fx.push([g, 'Golpe', d.on(3, -1), .6, [0, .2, -1]]); d.stops.push([g, .06]); d.play('g', g, 'ar_recuar', 2, 3); d.play('g', g + 4, 'levado', 0, 7); d.play('h', g + 3, 'unb_curva', 0, 8);
		// UnbreakableRules.curve, 112 studs a second
		const at = [], c = { ...d.him(2.8) };
		for (let f = 0; f <= 33; f++) { const u = f / 33, q = -150 * D * u, y = .75 - 1.05 * u, n = Math.hypot(1, y), v = 112 / 60; at.push({ ...c, yaw: q / D }); c.x -= Math.sin(q) / n * v; c.z -= Math.cos(q) / n * v; c.y += y / n * v; }
		const me = f => { const i = Math.min(33, Math.floor(f - g)); return { ...at[i], y: at[i].y + Math.max(0, f - w) * .2 }; };
		d.carry(g, w, 'clinch', me); d.mark(g + 6, 'Curva', 'Sobe, vira 150 graus e baixa o nariz com o alvo nas mãos.');
		d.hit(h, 'unb_arremessa', 16, 6); d.carry(w, h, 'hurl', me);
		const p = d.last, [a, b] = ahead(-150), l = h + 13;
		d.bang(h, [p.x, p.y + 3, p.z], 2, [a * .3, -1, b * .3], .22, .11); d.mark(h - 8, 'Contra a rua', '25 de dano, ou 35 na velocidade máxima, e a rua abre.');
		d.play('g', h, 'nocaute', 0, 8); d.trails.push([h + 1, l]); const end = { x: p.x + a * 5, z: p.z + b * 5, yaw: p.yaw };
		d.put('g', l, { ...end, y: -1.6, pitch: -84, by: 'line' }); d.hole(l, end.x, end.z, 2.1); d.lie(l + 5, { ...end, pitch: -90 }, 80); d.play('h', h + 36, 'ar_guarda', 0, 20);
		d.put('h', h + 30, { ...me(h) });
		return d.done(l + 90, { camera: [[0, 70, 3, .9], [t, 74, 3, .95], [g, 80, 3, 1], [w, 100, 5, 1.05], [h, 104, 4, 1.05], [l, 106, 10, 1.5, .75], [l + 90, 112, 9, 1.35, .85]] });
	};

	out.especial_ar = () => {
		const d = meet({ x: 5, y: 27, z: 6 }, 44), t = 46;
		d.play('h', 10, 'unb_lanca', 0, 9); d.mark(0, 'Arranca', 'No ar a sequência é outra.');
		d.strike(t, 'ar_ombro', { react: 'ar_recuar', push: 2.4, gap: 3.4, size: 1.3, fade: 6 }); d.strike(t + 12, 'ar_joelho', { react: 'ar_dobrar', push: 2, gap: 3.1, high: 2.9, size: 1.3 });
		d.mark(t - 6, '1. Entra socando', 'Dois golpes sem parar de voar.');
		const q = t + 38, at = d.foe();
		d.put('h', t + 18, d.him(3.4)); d.put('h', t + 22, { ...d.him(1), x: at.x + 2.6, y: at.y + 1.6 }); d.put('h', t + 27, { ...d.him(-6), y: at.y + 1.5, yaw: 0 }); d.play('h', t + 16, 'impulso', 0, 6);
		d.mark(t + 16, '2. Pelas costas', 'Passa por cima e bate de novo do outro lado.'); d.yaw = 180;
		d.put('h', t + 32, { ...d.him(5), yaw: 172 }); d.hit(q, 'unb_costas', 9, 5); d.put('h', q, d.him(3)); d.put('g', q, { ...at });
		d.bang(q, d.on(3.4), 1.7, [0, .1, 1], .18, .09); d.play('g', q, 'recuar', 2, 2); d.put('g', q + 8, { ...at, z: at.z + 1, by: 'stop' });
		const g = q + 13, w = g + 25, s = w + LONG('spin_down'), base = { x: at.x, y: at.y, z: at.z + 1 - 2.8, yaw: 180 };
		d.put('g', g, { ...at, z: at.z + 1, yaw: at.yaw }); const from = { ...base };
		d.play('h', g, 'unb_subida', 0, 8); d.play('g', g + 2, 'erguido', 0, 7); d.mark(g - 2, '3. Sobe', 'Pela gola, 47 studs em menos de meio segundo.');
		const up = f => ({ ...from, y: from.y + Math.min(f - g, 25) * 1.88, z: from.z + Math.min(f - g, 25) * .63 });
		d.carry(g, w, 'collar', up); d.trails.push([g + 2, w]);
		d.play('h', w, 'unb_rodopio_ar', 0, 6); d.play('g', w, 'levado', 0, 9); d.carry(w, s, 'spin_down', () => up(w)); d.mark(w - 2, '4. Gira e joga', 'Uma volta, e para baixo.');
		const p = d.last, m = up(w), f = s + 34, l = f + 14, X = p.x, Z = p.z + 6;
		d.bang(s, [p.x, p.y + 3, p.z], 1.9, [0, -1, .2], .2, .1); d.trails.push([s + 1, l]); d.play('g', s, 'nocaute', 0, 8);
		d.put('g', f, { x: X, y: 22, z: Z, yaw: 0, pitch: -74, by: 'line' }); d.play('h', s + 7, 'unb_mergulho', 0, 8); d.put('h', s + 5, m);
		d.put('h', s + 20, { x: X, y: 47, z: Z - 3, yaw: 180 }); d.put('h', f - 6, { x: X, y: 31, z: Z - 2.6 }); d.mark(s + 6, '5. Mergulha socando', 'Alcança o alvo na queda e não para de bater.');
		for (let k = 0; k < 2; k++) { const y = 41 - k * 11; d.fx.push([s + 20 + k * 7, 'Golpe', [X, y, Z], 1, [0, -1, 0]]); d.shakes.push([s + 20 + k * 7, .1]); }
		d.hit(f, 'unb_final', 14, 6); d.put('h', f, { x: X, y: 24, z: Z - 2.3 }); d.bang(f, [X, 24.8, Z], 2.2, [0, -1, 0], .22, .12); d.play('g', f, 'levado', 0, 5);
		crash(d, l, X, Z, 180); d.mark(l - 1, 'Asfalto', '36 no alvo, 14 em quem estiver a até 14 studs.');
		return d.done(l + 200, { camera: [[0, 74, 3, .9], [t, 84, 3, .95], [q, 100, 4, .95], [g, 108, 2, 1], [w, 112, -2, 1], [s, 116, 2, 1], [f, 112, 6, 1], [l, 116, 9, 1.2], [l + 80, 80, 8, 1.15], [l + 200, 42, 6, .95]] });
	};
	return out;
}
