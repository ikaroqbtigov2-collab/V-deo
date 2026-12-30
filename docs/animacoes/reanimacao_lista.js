// What the page "Animações refeitas" shows: every clip of the three, each in the moment it belongs to (reanimacao.js draws it).
// A line: [id, name, kind, options]. Kinds: solo; hit (a blow, the other one flinches); big (thrown away); down (put on the
// street); grab / hold / throw (somebody in his hands, by the paths of the game); dash (a loop that travels); back (on the
// back of somebody in flight); swing (on a line). air: up there. from: frame in which the hands close.
import { Duel } from './briga.js';
import { PATHS as P1 } from './unbreakable_paths.js';
import { PATHS as P2 } from './sinister_paths.js';
const PATHS = { ...P1, ...P2 }, D = Math.PI / 180, FLAT = -2.5, HIGH = 9;
const A = { air: 1 };

export const CAST = {
	unbreakable: { name: 'Unbreakable', rig: 'Unbreakable', foe: 'Invasor', guard: 'unb_guarda', hover: 'levitar', groups: [
		['Parado', [['unb_parado', 'Parado'], ['unb_guarda', 'Guarda'], ['unb_vitoria', 'Vitória']]],
		['Combo', [['combo', 'Combo inteiro', 'combo', { list: [['unb_soco1'], ['unb_gancho', { react: 'girar', side: .7, gap: 3.3 }], ['unb_ombro', { react: 'dobrar', gap: 3 }], ['unb_voador', { gap: 3.7 }]] }], ['unb_soco1', 'Soco por cima', 'hit'], ['unb_gancho', 'Gancho de esquerda', 'hit', { react: 'girar' }], ['unb_ombro', 'Ombro', 'hit', { react: 'dobrar', gap: 3 }], ['unb_voador', 'Soco com salto', 'big', { gap: 3.7 }]]],
		['Quebra-órbita', [['unb_orbita', 'Gancho que sai do chão', 'big', { up: 16, gap: 3 }], ['unb_giro', 'Giro no ar', 'big', { ...A }]]],
		['Perseguição implacável', [['unb_arranque', 'Arranque', 'solo'], ['unb_deslize', 'Rente ao chão', 'dash', { speed: .9 }], ['unb_desequilibra', 'Ombro que desequilibra', 'hit', { react: 'dobrar', gap: 3 }], ['unb_extra', 'Golpe a mais', 'hit', { react: 'girar' }], ['unb_derrapa', 'Derrapa quando erra', 'solo'], ['unb_lanca', 'Voo de punho', 'dash', { ...A, speed: 1.2 }], ['unb_corpo', 'Choque no ar', 'big', { ...A, gap: 3 }], ['unb_extra_ar', 'Golpe a mais no ar', 'hit', { ...A }]]],
		['Devolução expressa', [['unb_agarra', 'Abre os braços e fecha', 'grab', { path: 'scrape', from: 14 }], ['unb_arrasta', 'Arrasta pela rua', 'hold', { path: 'scrape', speed: .6 }], ['unb_devolve', 'Devolve para cima', 'throw', { path: 'yank', out: [0, 17, -6] }], ['unb_agarra_ar', 'Abre os braços no ar', 'grab', { ...A, path: 'clinch', from: 14 }], ['unb_curva', 'Curva com alguém nas mãos', 'hold', { ...A, path: 'clinch', speed: .7 }], ['unb_arremessa', 'Arremessa para baixo', 'throw', { ...A, path: 'hurl', out: [0, -9, -16] }]]],
		['Não vou parar!', [['unb_rodopio', 'Gira e joga para cima', 'throw', { path: 'spin', out: [0, 17, -5] }], ['unb_rodopio_ar', 'Gira e joga para baixo', 'throw', { ...A, path: 'spin_down', out: [0, -9, -14] }], ['unb_costas', 'Cotovelada pelas costas', 'hit', { ...A, gap: 3, away: 1 }], ['unb_subida', 'Sobe segurando', 'hold', { ...A, path: 'collar', rise: .5 }], ['unb_mergulho', 'Mergulho com socos', 'hold', { ...A, path: 'clinch', rise: -.25, speed: .3 }], ['unb_final', 'O último na rua', 'down', { gap: 2.6 }]]],
	] },
	webman: { name: 'Web-Man', rig: 'Web_Man', foe: 'Invasor', guard: 'web_guarda', hover: 'web_ar_guarda', groups: [
		['Parado', [['web_parado', 'Parado'], ['web_guarda', 'Guarda'], ['web_ar_guarda', 'Guarda no ar', 'solo', A]]],
		['Combo', [['combo', 'Combo inteiro', 'combo', { list: [['web_jab', { gap: 3.5 }], ['web_cruzado', { react: 'girar', side: .5, gap: 3.6 }], ['web_giro', { react: 'girar', side: .9, gap: 3.5 }], ['web_mortal', { gap: 4.1 }]] }], ['web_jab', 'Jab', 'hit', { gap: 3.5 }], ['web_cruzado', 'Cruzado', 'hit', { react: 'girar', gap: 3.6 }], ['web_giro', 'Chute giratório', 'hit', { react: 'girar', gap: 3.5 }], ['web_mortal', 'Mortal para trás', 'big', { gap: 4.1, up: 5 }], ['web_quebra', 'Golpe pesado', 'big', { gap: 3.8 }]]],
		['Combo no ar', [['combo_ar', 'Combo inteiro', 'combo', { ...A, list: [['web_ar_soco', { gap: 3.6 }], ['web_ar_lado', { react: 'ar_dobrar', gap: 3.9 }], ['web_ar_passa', { react: 'ar_girar', gap: 3 }], ['web_ar_sobe', { gap: 2.6 }]] }], ['web_ar_soco', 'Soco', 'hit', { ...A, gap: 3.6 }], ['web_ar_lado', 'Chute de lado', 'hit', { ...A, react: 'ar_dobrar', gap: 3.9 }], ['web_ar_passa', 'Passa por baixo', 'hit', { ...A, react: 'ar_girar', gap: 2.6, low: 2.4 }], ['web_ar_sobe', 'Calcanhares no queixo', 'big', { ...A, up: 14, gap: 1.6, low: 4.4 }], ['web_ar_desce', 'Machado de calcanhar', 'big', { ...A, up: -9, gap: 3 }]]],
		['Dança aracnídea', [['web_passo', 'Passo para o lado', 'solo'], ['web_dois', 'Dois socos', 'hit', { react: 'dobrar' }], ['web_mao', 'Giro com a mão no chão', 'hit', { react: 'girar', gap: 3.6 }], ['web_joelho', 'Joelhada com salto', 'big', { up: 7, gap: 3 }], ['web_ar_dois', 'Dois socos no ar', 'hit', { ...A, react: 'ar_dobrar' }], ['web_ar_joelho', 'Joelhada no ar', 'hit', { ...A, gap: 3 }], ['web_ar_empurra', 'Empurra com os dois pés', 'big', { ...A, gap: 3.8 }]]],
		['Chicote de teia', [['web_duas', 'Duas teias', 'solo', { foe: 8, line: [9, 40, 'RL'] }], ['web_roda', 'Gira no fio', 'solo', { ...A, foe: 8, line: [0, 999, 'RL'] }], ['web_longe', 'Chute que manda longe', 'big', { gap: 3.8 }], ['web_ar_chutes', 'Dois chutes no ar', 'hit', { ...A, react: 'ar_girar', gap: 3.8 }], ['web_voadora', 'Voadora', 'dash', { ...A, speed: 1 }], ['web_voadora_bate', 'Voadora acerta', 'big', { ...A, gap: 4.1 }], ['web_joelhada', 'Joelhada no rosto', 'hit', { gap: 3 }], ['web_duas_ar', 'Duas teias no ar', 'solo', { ...A, foe: 8, line: [9, 40, 'RL'] }]]],
		['Emboscada aracnídea', [['web_cima', 'Teia para cima', 'solo', { line: [7, 60, 'R', [2, 26, -8]] }], ['web_lado', 'Teia para o lado', 'solo', { ...A, line: [7, 60, 'R', [1, 18, -30]] }], ['web_sobre', 'Passa por cima', 'solo', A], ['web_calcanhar', 'Calcanhar nas costas', 'hit', { gap: 3.2, away: 1 }], ['web_soco_longe', 'Soco que lança', 'big', { gap: 4 }]]],
		['Teia sem fim!', [['web_rajada', 'Rajada de teias', 'solo', { foe: 8, line: [0, 999, 'T'] }], ['web_puxao', 'Puxão', 'solo', { foe: 8, line: [0, 24, 'RL'], pull: 14 }], ['web_enrola', 'Amarra o alvo', 'solo', { foe: 6, line: [0, 999, 'RL'], tied: 1 }], ['web_martelo', 'Soco na rua', 'down', { gap: 2.9 }], ['web_rajada_ar', 'Rajada no ar', 'solo', { ...A, foe: 8, line: [0, 999, 'T'] }], ['web_puxao_ar', 'Puxão no ar', 'solo', { ...A, foe: 8, line: [0, 24, 'RL'], pull: 14 }], ['web_enrola_ar', 'Amarra no ar', 'solo', { ...A, foe: 6, line: [0, 999, 'RL'], tied: 1 }], ['web_arremessa', 'Arremessa para a rua', 'solo', { ...A, foe: 5, line: [0, 24, 'RL'], fling: 18 }]]],
		['Sentido aracnídeo', [['web_esquiva', 'Esquiva perfeita', 'solo', { foe: 3.6, threat: 9 }], ['web_contra', 'Contra-ataque', 'solo', { foe: 5, line: [8, 40, 'R'] }]]],
		['Balanço', [['web_balanco', 'Balanço', 'swing'], ['web_atira', 'Atira a teia', 'solo', { ...A, line: [8, 60, 'R', [1, 24, -14]] }], ['web_solta', 'Solta a teia', 'solo', A], ['web_queda', 'Queda', 'solo', A], ['web_mergulho', 'Mergulho', 'solo', A], ['web_recolhe', 'Recolhe a teia', 'solo', { ...A, line: [0, 999, 'RL', [0, 26, -2]] }], ['web_pouso', 'Pouso', 'solo'], ['web_rola', 'Pouso com rolamento', 'solo', { speed: .22 }]]],
		['Agarrado na variante', [['web_agarrado', 'Agarrado', 'back'], ['web_preso_soco', 'Soco', 'back', { react: 'ar_recuar' }], ['web_preso_lado', 'Chute de lado', 'back', { react: 'ar_girar' }], ['web_preso_puxa', 'Puxa a cabeça', 'back', { react: 'ar_recuar' }], ['web_preso_mortal', 'Mortal nos ombros', 'back', { react: 'ar_dobrar' }]]],
	] },
	sinister: { name: 'Sinister', rig: 'Sinister', foe: 'Fulgor', guard: 'sin_guarda', hover: 'levitar', cape: 1, groups: [
		['Parado', [['sin_parado', 'Parado'], ['sin_guarda', 'Guarda'], ['sin_vitoria', 'Vitória']]],
		['Combo', [['combo', 'Combo inteiro', 'combo', { list: [['sin_garganta', { gap: 3.5 }], ['sin_canela', { react: 'dobrar', gap: 3.4 }], ['sin_cotovelo', { react: 'girar', side: .7, gap: 2.9 }], ['sin_crava', { gap: 3 }]], down: 1 }], ['sin_garganta', 'Mão na garganta', 'hit', { gap: 3.5 }], ['sin_canela', 'Chute na canela', 'hit', { react: 'dobrar' }], ['sin_cotovelo', 'Cotovelada', 'hit', { react: 'girar', gap: 2.9 }], ['sin_crava', 'Rosto na rua', 'down', { gap: 3 }]]],
		['Arrastão', [['sin_bote', 'Bote', 'solo'], ['sin_investida', 'Investida', 'dash', { speed: .8 }], ['sin_arrasta', 'Arrasta pelo rosto', 'hold', { path: 'face', pose: 'sin_arrastado', speed: .7 }], ['sin_larga', 'Arremessa', 'throw', { path: 'face_throw', out: [0, 1, -20] }], ['sin_parede', 'Cabeça na parede', 'throw', { path: 'face_wall', wall: 1 }], ['sin_investida_ar', 'Investida no ar', 'dash', { ...A, speed: 1 }], ['sin_arrasta_ar', 'Arrasta no ar', 'hold', { ...A, path: 'face_air', pose: 'sin_arrastado', speed: .9 }], ['sin_larga_ar', 'Arremessa no ar', 'throw', { ...A, path: 'face_throw', out: [0, -3, -22] }]]],
		['Quebra-defesa', [['quebra', 'Os três golpes', 'combo', { every: [24, 24], list: [['sin_quebra1', { react: 'recuar', gap: 3.3 }], ['sin_quebra2', { react: 'girar', gap: 3.2 }], ['sin_quebra3', { gap: 3.4 }]] }], ['sin_quebra1', 'Primeiro', 'hit'], ['sin_quebra2', 'Segundo', 'hit', { react: 'girar' }], ['sin_quebra3', 'Terceiro', 'big'], ['sin_quebra1_ar', 'Primeiro no ar', 'hit', A], ['sin_quebra2_ar', 'Segundo no ar', 'hit', { ...A, react: 'ar_girar' }], ['sin_quebra3_ar', 'Terceiro no ar', 'big', A]]],
		['Caçada', [['sin_marca', 'Marca a presa', 'solo', { foe: 8.5 }], ['sin_salto', 'Salto', 'dash', { ...A, speed: .8, rise: .25 }], ['sin_cai', 'Cai em cima', 'throw', { path: 'pin', stay: 1 }], ['sin_marca_ar', 'Marca no ar', 'solo', { ...A, foe: 8.5 }], ['sin_pisa_ar', 'Dois pés nas costas', 'big', { ...A, up: -9, gap: 1.2, low: -4.2 }]]],
		['Execução aérea', [['sin_agarra', 'Agarra pela garganta', 'grab', { path: 'throat', pose: 'sin_suspenso', from: 10 }], ['sin_agarra_ar', 'Agarra no ar', 'grab', { ...A, path: 'throat', pose: 'sin_suspenso', from: 10 }], ['sin_subida', 'Sobe segurando', 'hold', { ...A, path: 'throat', pose: 'sin_suspenso', rise: .5 }], ['sin_arremessa', 'Joga contra a rua', 'throw', { ...A, path: 'throat_down', out: [0, -10, -5] }], ['sin_mergulho', 'Mergulho em pé', 'dash', { ...A, speed: 0, rise: -.33 }], ['sin_pisa', 'Cai com os dois pés', 'solo']]],
	] },
};

// Where the held body is `f` frames after the hands close (GrabPaths.at): the way the game carries it
export function held(id, f) {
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
	const t = v('turn') * D, x = v('x'), z = v('z');
	return { x: x * Math.cos(t) + z * Math.sin(t), y: v('y'), z: -x * Math.sin(t) + z * Math.cos(t), yaw: v('turn') + 180, pitch: -v('pitch') };
}

// One entry as a scene: { len, him, foe, lines, stops, wall, him/foe: actor }. `all` = the clips (the new ones or the old ones)
export function build(all, who, [id, , kind = 'solo', o = {}]) {
	const y = o.air ? HIGH : 0, rest = o.air ? who.hover : who.guard, c = all[id], S = 26, d = new Duel(all, { z: 0, y });
	const lines = [], out = { lines, travel: 0 }, foeRest = o.air ? 'ar_guarda' : 'guarda', end = (len, more) => Object.assign(d.done(len), out, more);
	const start = (gap = null, from = 0) => { d.play('h', -300, rest, 0, 0); d.play('g', -300, foeRest, 0, 0); d.put('h', 0, { x: 0, y, z: from, yaw: 0, pitch: 0 }); d.put('g', 0, gap === null ? { x: 0, y: -90, z: 0, yaw: 180, pitch: 0 } : { x: 0, y: y + (o.low ?? 0), z: -gap + from, yaw: 180 + (o.away ? 180 : 0), pitch: 0 }); };
	const thrown = (t, at, [dx, dy, dz], frames = 30) => { // away, and on the street if there is one under them
		d.play('g', t, 'golpe_forte', 0, 2); d.play('g', t + 6, 'nocaute', 0, 9);
		if (y || dy > 10) return d.put('g', t + frames, { ...at, x: at.x + dx, y: at.y + dy, z: at.z + dz, pitch: dy > 0 ? -30 : -60, by: 'stop' });
		d.put('g', t + frames * .45, { ...at, y: 1.6 + dy, z: at.z + dz * .45, pitch: -48 }); d.put('g', t + frames, { ...at, y: -1.6, z: at.z + dz * .85, pitch: -80, by: 'fall' });
		d.put('g', t + frames + 11, { ...at, y: FLAT, z: at.z + dz, pitch: -90, by: 'stop' }); d.play('g', t + frames - 2, 'tombo', 0, 10, .4);
	};
	const floored = (t, at) => { d.play('g', t - 1, 'golpe_forte', 0, 3); d.play('g', t + 3, 'tombo', 0, 5, .5); d.put('g', t - 1, at); d.put('g', t + 5, { ...at, y: FLAT, z: at.z - .6, pitch: -90, by: 'fall' }); };
	const back = f => d.play('h', f, rest, 0, 14);

	if (kind === 'combo') {
		start(null); d.h.path = []; d.g.path = [];
		let t = 40; d.put('h', 0, d.him(9)); d.put('g', 0, d.foe()); d.h.plays[0] = [-60, o.air ? 'web_ar_guarda' : 'correr', 0, 0, 1.2];
		const n = o.list.length; d.yaw = 0;
		o.list.forEach(([m, k = {}], i) => {
			const last = i === n - 1;
			d.strike(t, m, { react: o.air ? 'ar_recuar' : 'recuar', push: 1.4, fade: i ? 5 : 9, ...k, ...(last && { react: null, push: 0 }) });
			if (!last) t += o.every?.[i] ?? (i === n - 2 ? 26 : 19);
		});
		const m = o.list[n - 1][0], at = d.foe(); if (o.down) floored(t, at); else thrown(t, at, o.air ? [0, 14, -3] : [0, 0, -17]);
		const l = t + all[m].len - all[m].hit; back(l - 4);
		return end(l + 46, { travel: 1 });
	}
	if (kind === 'swing') { // a pendulum on 24 studs of line
		start(null); d.h.plays = [[-300, 'web_atira', 16, 0, 1]]; d.h.path = [];
		const R = 21, T = 74, top = [0, 34, 0], a = f => 52 * Math.cos(Math.PI * f / T);
		for (let f = 0; f <= T; f += 2) d.put('h', f, { x: 0, y: top[1] - R * Math.cos(a(f) * D) - 3, z: R * Math.sin(a(f) * D), yaw: 0, pitch: a(f) * -1, by: 'line' });
		d.play('h', 2, id, 0, 10, 60 / (T - 2)); lines.push([0, T, 'R', top]);
		const v = d.h.path.at(-1); d.play('h', T, 'web_solta', 0, 5); d.put('h', T + 50, { x: 0, y: v.y + 6, z: v.z - 22, yaw: 0, pitch: 0, by: 'stop' });
		return end(T + 50);
	}
	if (kind === 'back') {
		start(null); d.g.plays = [[-300, 'levitar', 0, 0, 1]]; d.h.plays = [[-300, 'web_agarrado', 0, 0, 1]]; d.h.path = []; d.g.path = [];
		d.put('g', 0, { x: 0, y: HIGH, z: 0, yaw: 0, pitch: 0 }); d.put('h', 0, { x: 0, y: HIGH + 1.5, z: .9, yaw: 0, pitch: 0 });
		if (c.loop) return end(c.len * 3);
		d.play('h', S, id, 0, 4); d.play('h', S + c.len - 4, 'web_agarrado', 0, 8); const t = S + c.hit; d.play('g', t, o.react, 0, 2); d.play('g', t + 30, 'levitar', 0, 14); d.stops.push([t, .045]);
		return end(S + c.len + 30);
	}
	if (kind === 'dash' || kind === 'hold') {
		const len = Math.max(c.len * Math.ceil(100 / c.len), 90), v = o.speed ?? 0, u = o.rise ?? 0, base = u < 0 ? 40 : y;
		start(null); d.h.plays = [[-300, id, 0, 0, 1]]; d.h.path = [];
		d.put('h', 0, { x: 0, y: base, z: 24, yaw: 0, pitch: 0 }); d.put('h', len, { x: 0, y: base + u * len, z: 24 - v * len, yaw: 0, pitch: 0, by: 'line' });
		if (kind === 'hold') { const h = held(o.path, 99), p = f => ({ ...h, y: base + u * f + h.y, z: 24 - v * f + h.z }); d.g.plays = [[-300, o.pose ?? 'levado', 0, 0, 1]]; d.g.path = []; d.put('g', 0, p(0)); d.put('g', len, { ...p(len), by: 'line' }); }
		return end(len, { travel: 1 });
	}
	if (kind === 'grab') {
		start(3.4); d.g.path = []; const t = S + o.from, h0 = held(o.path, 0), put = (f, h, m) => d.put('g', f, { ...h, y: y + h.y, ...m }); put(0, h0); put(t, h0);
		d.play('h', S, id, 0, 6); d.play('g', t, o.pose ?? 'levado', 0, 6); const L = Math.max(...PATHS[o.path].map(k => k.t));
		for (let f = 2; f <= L; f += 2) put(t + f, held(o.path, f), { by: 'line' }); d.stops.push([t, .045]);
		return end(S + c.len + 6);
	}
	if (kind === 'throw') { // already in his hands: from there, away
		start(null); d.h.plays = []; d.g.path = []; const L = Math.max(...PATHS[o.path].map(k => k.t)), put = (f, m) => { const h = held(o.path, f - S); d.last = { ...h, y: y + h.y }; d.put('g', f, { ...d.last, ...m }); };
		d.g.plays = [[-300, o.pose ?? 'levado', 0, 0, 1]]; d.play('h', -300, id, 0, 0, 1e-5); d.play('h', S, id, 0, 0); put(0); put(S);
		for (let f = 2; f <= L; f += 2) put(S + f, { by: 'line' }); d.stops.push([S + L, .07]);
		const at = { ...d.last };
		if (o.wall) { out.wall = -5.3; d.play('g', S + L, 'recuar', 0, 3, .6); d.put('g', S + L + 26, { ...at, y: 0, pitch: 0, by: 'fall' }); d.play('g', S + L + 40, 'dobrar', 5, 12, .5); d.put('g', S + L + 70, { ...at, y: -1.2, pitch: 0 }); }
		else if (o.stay) { d.play('g', S + L, 'tombo', 0, 6, .4); }
		else thrown(S + L, at, o.out);
		back(S + c.len - 6);
		return end(S + c.len + 24);
	}
	const t = S + (c.hit ?? 0), hitting = kind !== 'solo', gap = hitting ? o.gap ?? 3.4 : o.foe ?? null;
	start(gap);
	if (c.loop && !hitting) { d.h.plays = [[-300, id, 0, 0, 1]]; }
	else { d.play('h', S, id, 0, 6); back(S + c.len - 4); if (o.speed) { d.put('h', S, { z: 0 }); d.put('h', S + c.len, { z: -o.speed * c.len, by: 'line' }); } }
	const at = gap === null ? null : { x: 0, y: y + (o.low ?? 0), z: -gap, yaw: 180 + (o.away ? 180 : 0), pitch: 0 }, L = c.loop ? Math.max(c.len * Math.ceil(120 / c.len), c.len) : S + c.len + 34;
	if (at) d.put('g', Math.max(t, 1), at);
	if (kind === 'hit') { d.play('g', t, o.react ?? (y ? 'ar_recuar' : 'recuar'), 0, 2); d.put('g', t + 9, { ...at, z: at.z - 1.4, by: 'stop' }); d.stops.push([t, .045]); }
	if (kind === 'big') { d.stops.push([t, .09]); thrown(t, at, [0, o.up ?? 0, o.up ? -7 : -17]); }
	if (kind === 'down') { d.stops.push([t, .09]); floored(t, at); }
	if (o.pull) { d.play('g', S + o.pull, 'golpeado', 0, 3); d.put('g', S + o.pull, at); d.put('g', S + o.pull + 14, { ...at, z: -4, by: 'stop' }); }
	if (o.fling) { d.g.path = []; const k = S + o.fling; d.put('g', 0, at); d.put('g', S, at); d.put('g', S + 10, { ...at, y: y + 5, z: 1 }); d.put('g', k, { ...at, y: y + 1, z: -4.5 }); thrown(k, { ...at, y: y + 1, z: -4.5 }, [0, -9, -14]); }
	if (o.tied) d.g.plays = [[-300, 'web_amarrado', 0, 0, 1]];
	if (o.threat) { d.play('g', S + o.threat - 9, 'calvo_soco1', 5, 5); d.play('g', S + 40, foeRest, 0, 12); }
	if (o.line) { const [a, b, hands, to] = o.line, f0 = c.loop ? 0 : S; for (const h of hands === 'T' ? 'RL' : hands) lines.push([f0 + a, Math.min(f0 + b, c.loop ? L : Math.max(S + c.len - 8, f0 + a + 10)), h, to ? [to[0], y + to[1], to[2]] : null, hands === 'T' ? (h === 'R' ? 0 : 10) : null]); }
	return end(L);
}
