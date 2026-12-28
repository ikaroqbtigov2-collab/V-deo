// The fights as data: who stands where, when each blow lands and what it throws up. No drawing here: a scene is a sum of
// its frame, so it can be stopped, dragged and run backwards. Yaw 0 looks to -z; frames at 60 a second.
import { actor } from './colorado.js';

const D = Math.PI / 180, FLAT = -2.5;
const ahead = yaw => [-Math.sin(yaw * D), -Math.cos(yaw * D)];

// Two people and where they are, blow by blow.
export class Duel {
	constructor(all, o) {
		Object.assign(this, { all, yaw: 0, x: 0, y: 0, z: 0, fx: [], shakes: [], stops: [], marks: [], props: [], trails: [], cuts: [], h: { plays: [], path: [] }, g: { plays: [], path: [] } }, o);
	}
	play(who, f, id, from = 0, fade = 6, speed = 1) { this[who].plays.push([f, id, from, fade, speed]); }
	put(who, f, o) { this[who].path.push({ f, ...o }); }
	foe() { return { x: this.x, y: this.y, z: this.z, yaw: this.yaw + 180, pitch: 0 }; }
	him(gap) { const [a, b] = ahead(this.yaw); return { x: this.x - a * gap, y: this.y, z: this.z - b * gap, yaw: this.yaw, pitch: 0 }; }
	on(high = 3.2, back = 1) { const [a, b] = ahead(this.yaw); return [this.x - a * back, this.y + high, this.z - b * back]; }
	move(far) { const [a, b] = ahead(this.yaw); this.x += a * far; this.z += b * far; }
	mark(f, name, text) { this.marks.push([f, name, text]); }
	// A blow that lands at t. turn: he goes round the other one first; push, rise: how far it sends him.
	strike(t, id, { gap = 3.4, react = 'recuar', push = 1.6, rise = 0, turn = 0, speed = 1, high = 3.3, size = 1, fade = 5, still = .045, side = 0, down = false } = {}) {
		this.yaw += turn;
		const clip = this.all[id], [a, b] = ahead(this.yaw);
		this.play('h', t - clip.hit / speed, id, 0, fade, speed);
		this.put('h', t, this.him(gap)); this.put('g', t, this.foe());
		if (react) this.play('g', t, react, 0, 2);
		this.fx.push([t, 'Golpe', this.on(high), size, down ? [a * .5, -1, b * .5] : [a + b * side, side ? 0 : .12, b - a * side]]);
		this.shakes.push([t, .05 + .05 * size]); this.stops.push([t, still]);
		this.move(push); this.y += rise;
		if (push || rise) this.put('g', t + 9, { ...this.foe(), by: 'stop' });
	}
	// Thrown on his back over the ground, lies there, gets up.
	fall(t, far, frames, high = 1.6, up = 86) {
		const from = this.foe();
		this.move(far * .45); this.put('g', t + frames * .45, { ...this.foe(), y: from.y + high, pitch: -48 });
		this.move(far * .4); this.put('g', t + frames, { ...this.foe(), y: this.y - 1.6, pitch: -80, by: 'fall' });
		this.fx.push([t + frames, 'Land', [this.x, this.y + .1, this.z], .8]); this.shakes.push([t + frames, .16]);
		this.move(far * .15); this.put('g', t + frames + 11, { ...this.foe(), y: this.y + FLAT, pitch: -90, by: 'stop' });
		this.play('g', t, 'golpe_forte', 0, 2); this.play('g', t + 6, 'nocaute', 0, 9); this.play('g', t + frames - 2, 'tombo', 0, 10);
		this.put('g', t + frames + up - 34, { pitch: -90 }); this.put('g', t + frames + up, { ...this.foe() });
	}
	// Another moment, somewhere else: nothing blends across it.
	cut(f, o) { Object.assign(this, o); this.cuts.push(f); for (const w of ['h', 'g']) { const p = this[w].path; p.push({ ...p.reduce((a, k) => ({ ...a, ...k }), {}), f: f - .01, by: undefined }); } }
	done(len, o) {
		const sort = p => p.sort((a, b) => a.f - b.f);
		return { len, him: actor(this.all, sort(this.h.plays), sort(this.h.path)), foe: actor(this.all, sort(this.g.plays), sort(this.g.path)), fx: this.fx, shakes: this.shakes, stops: this.stops, marks: this.marks, props: this.props, trails: this.trails, cuts: this.cuts, ...o };
	}
}

export const LIST = [
	{ id: 'calvo', side: 'chao', name: 'Calvo', title: 'Calvo: boxe', cast: ['Calvo', 'Fulgor'] },
	{ id: 'prisioneiro', side: 'chao', name: 'Prisioneiro', title: 'Prisioneiro: peso', cast: ['Prisioneiro', 'El_Colorado'] },
	{ id: 'mascarado', side: 'chao', name: 'Mascarado', title: 'Mascarado: chutes', cast: ['Mascarado', 'Ima'] },
	{ id: 'invasor', side: 'chao', name: 'Invasor', title: 'Invasor: colado', cast: ['Invasor', 'El_Colorado'] },
	{ id: 'baixo', side: 'ceu', name: 'Final para baixo', title: 'Combo no ar', cast: ['Calvo', 'Fulgor'] },
	{ id: 'cima', side: 'ceu', name: 'Final para cima', title: 'Combo no ar', cast: ['Calvo', 'Fulgor'] },
	{ id: 'frente', side: 'ceu', name: 'Final para a frente', title: 'Combo no ar', cast: ['Calvo', 'Fulgor'] },
	{ id: 'troca', side: 'ceu', name: 'Troca de golpes', title: 'Troca de golpes', cast: ['Calvo', 'Fulgor'] },
];

export function scenes(all) {
	const out = {};
	// He comes running; the first blow lands at t.
	const meet = (o, t, from, run = 'correr') => {
		const d = new Duel(all, o);
		d.play('h', -60, run, 0, 0, 1.25); d.play('g', -60, 'guarda', 0, 0);
		d.put('h', 0, d.him(from)); d.put('g', 0, d.foe());
		return d;
	};
	const calm = (d, f, id = 'guarda', fade = 18) => d.play('h', f, id, 0, fade);

	out.calvo = () => {
		const d = meet({ z: -4 }, 44, 17), t = 44;
		d.mark(0, 'Combo', 'Quatro golpes de mão e perna, 7 / 7 / 7 / 12. O mesmo ritmo de hoje.');
		d.strike(t, 'calvo_soco1', { fade: 9 });
		d.strike(t + 19, 'calvo_soco2', { react: 'girar', side: .5 });
		d.strike(t + 38, 'calvo_corpo', { react: 'dobrar', high: 2.7, size: 1.2 });
		d.strike(t + 61, 'calvo_chute', { react: null, push: 0, size: 1.9, still: .1, high: 3.4 });
		d.mark(t + 58, 'Final', 'O chute joga longe. Aqui a luta respira.');
		d.trails.push([t + 62, t + 84]); d.fall(t + 61, 15, 27, 1.6, 66);
		calm(d, t + 104);
		const c = t + 156, g = c + 34;
		d.cut(c, { x: 0, y: 0, z: -6, yaw: 0 });
		d.mark(c, 'R no chão', 'Rompe-céus com o pé no chão vira Cravada: o golpe não precisa mais subir.');
		d.play('h', c, 'correr', 4, 0, 1.25); d.play('g', c, 'guarda', 0, 0);
		d.put('h', c, d.him(13)); d.put('g', c, d.foe());
		d.play('h', g - 10, 'variante_agarrar', 0, 7); d.put('h', g, d.him(3)); d.put('g', g, d.foe());
		d.play('g', g, 'recuar', 2, 4); d.fx.push([g, 'Golpe', d.on(3.4), .5, [0, .2, -1]]);
		d.play('h', g + 2, 'calvo_cravar', 0, 8); d.play('g', g + 16, 'erguido', 0, 14);
		const s = g + 58, me = d.him(3), at = z => ({ x: me.x, z: me.z + z, yaw: 180 });
		d.put('g', g + 16, { ...at(-2.8), y: -.4, pitch: -6 }); d.put('g', g + 26, { ...at(-2.5), y: 1.9, pitch: -56 }); d.put('g', g + 37, { ...at(-.2), y: 3.35, pitch: -88 }); d.put('g', g + 48, { ...at(.4), y: 3.4, pitch: -92 });
		d.put('g', s, { ...at(-3.3), y: FLAT, pitch: -90, by: 'fall' }); d.put('g', s + 60, { pitch: -90 }); d.put('g', s + 94, { y: 0, pitch: 0 });
		d.put('h', s + 40, me); d.put('h', s + 78, { ...me, z: me.z + 3 });
		d.play('g', s, 'tombo', 0, 5, .9); d.mark(g + 30, 'Crava', '21 de dano, como hoje. Abre um buraco no asfalto.');
		d.fx.push([s, 'Land', [me.x, .1, me.z - 3.6], 1.05], [s, 'Golpe', [me.x, 1.2, me.z - 3.4], 1.6, [0, 1, 0]]);
		d.props.push([s, 'cratera', [me.x, 0, me.z - 3.7], 1]); d.shakes.push([s, .5]); d.stops.push([s, .12]);
		calm(d, s + 66);
		return d.done(s + 100, { camera: [[0, 74, 6, 1], [t + 60, 58, 6, .95], [t + 100, 58, 7, 1], [c, 52, 7, 1], [g, 66, 6, .92], [s, 78, 9, 1.05], [s + 100, 84, 9, 1.1]] });
	};

	out.prisioneiro = () => {
		const d = meet({ z: -4 }, 52, 14), t = 52;
		d.mark(0, 'Combo', 'Golpes mais lentos e mais fortes, 8 / 8 / 9 / 14. O dano por segundo é o mesmo.');
		d.strike(t, 'pris_braco', { react: 'girar', push: 2.2, size: 1.4, gap: 3.6, side: .8, still: .06, fade: 10 });
		d.strike(t + 27, 'pris_costas', { react: 'girar', push: 2, size: 1.4, gap: 3.7, side: -.8, still: .06 });
		d.strike(t + 54, 'pris_cabeca', { react: 'recuar', push: .8, size: 1.5, gap: 3.1, high: 4.2, still: .07 });
		d.strike(t + 88, 'pris_martelo', { react: null, push: 0, size: 2, gap: 3.6, high: 2.9, down: true, still: .12 });
		const l = t + 93;
		d.mark(t + 78, 'Final', 'Os dois punhos enterram o herói no chão. Ele não voa longe: fica ali.');
		d.play('g', t + 88, 'dobrar', 0, 2); d.play('g', l, 'tombo', 0, 7, .85);
		d.put('g', l, { ...d.foe(), y: FLAT, pitch: 88, by: 'fall' }); d.put('g', l + 62, { pitch: 88 }); d.put('g', l + 96, { y: 0, pitch: 0 });
		const [px, , pz] = d.on(0, -.6);
		d.fx.push([l, 'Land', [px, .1, pz], 1]); { const b = d.h.path.at(-1); d.put('h', l + 52, { ...b, f: l + 52 }); d.put('h', l + 82, { ...b, f: l + 82, z: b.z + 3.2 }); } d.props.push([l, 'cratera', [px, 0, pz], .9]); d.shakes.push([l, .45]);
		calm(d, l + 66);
		const c = l + 104, g = c + 26, w = g + 32;
		d.cut(c, { x: 3, y: 0, z: -4, yaw: 90 });
		d.mark(c, 'R no chão', 'Queda meteórica com o pé no chão vira Carga: ombro na frente, sem parar.');
		d.play('h', c, 'pris_carga', 0, 0, 1.15); d.play('g', c, 'guarda', 0, 0);
		d.put('h', c, { ...d.him(15.5), y: .57 }); d.put('h', c + 9, { x: 14.3, y: .57 }); d.put('h', c + 13, { y: 0 }); d.put('g', c, d.foe());
		d.put('h', g, d.him(2.9)); d.put('g', g, d.foe());
		d.fx.push([g, 'Golpe', d.on(3, -.4), 1.5, [-1, .1, 0]]); d.stops.push([g, .08]); d.shakes.push([g, .22]);
		d.play('g', g, 'dobrar', 0, 2); d.play('g', g + 7, 'levado', 0, 9);
		d.mark(g - 4, 'Leva junto', '23 de dano. Quem estiver na frente vai no ombro dele.');
		// up the kerb with him, and into the front of the building
		const X = -20.9;
		d.put('g', g + 5, { x: 1.6, y: .9, z: -4, yaw: -90, by: 'line' }); d.put('h', g + 5, { x: 3.3, y: 0, z: -4, yaw: 90, by: 'line' });
		d.put('h', g + 23, { x: -13.6, by: 'line' }); d.put('g', g + 23, { x: -15.4, y: 1, by: 'line' });
		d.put('h', w, { x: X + 1.9, y: .57, by: 'line' }); d.put('g', w, { x: X - .5, y: .9, by: 'line' });
		for (let k = 0; k < 5; k++) d.fx.push([g + 3 + k * 7, 'Scrape', [4 - k * 4.4, k > 3 ? .7 : .1, -4 + (k % 2 ? .6 : -.6)], .8]);
		d.play('h', w, 'pris_parede', 0, 3); d.play('g', w, 'recuar', 0, 2, .6); d.play('g', w + 40, 'dobrar', 5, 12, .7); d.play('g', w + 66, 'tombo', 0, 14, .8);
		d.put('g', w + 5, { x: X - .8, y: .7, pitch: -8, by: 'stop' }); d.put('g', w + 34, { pitch: -8 }); d.put('g', w + 50, { y: .3, pitch: 24, x: X - .3 }); d.put('g', w + 68, { y: FLAT + .57, pitch: 88, x: X + .8, by: 'fall' }); d.put('g', w + 110, { pitch: 88 });
		d.put('h', w + 30, { x: X + 1.9 }); d.put('h', w + 60, { x: X + 6.4 });
		d.mark(w - 4, 'Parede', 'Bateu em parede: mais dano e a parede abre. Na rua aberta, ele larga depois de 30 studs.');
		d.fx.push([w, 'Parede', [-22.7, 3.8, -4], 1.5, [1, .25, 0]], [w, 'Golpe', [-21.6, 3.8, -4], 2, [1, .1, 0]], [w + 68, 'Land', [X + .8, .7, -4], .6]);
		d.props.push([w, 'furo', [-22.94, 3.9, -4], 1]); d.shakes.push([w, .6], [w + 68, .1]); d.stops.push([w, .12]);
		calm(d, w + 52);
		return d.done(w + 112, { camera: [[0, 72, 6, 1.02], [t + 80, 56, 6, .98], [l + 90, 50, 9, 1.05], [c, 20, 8, 1.05], [g, 16, 7, 1], [w - 4, 26, 8, 1.1], [w + 50, 46, 8, 1.1], [w + 112, 54, 9, 1.15]] });
	};

	out.mascarado = () => {
		const d = meet({ z: -4 }, 40, 20), t = 40;
		d.mark(0, 'Combo', 'Quatro chutes rápidos, 6 / 6 / 6 / 12. O mais veloz dos quatro.');
		d.strike(t, 'masc_baixo', { react: 'golpeado', push: 1, high: 1.4, gap: 3.3, side: .8, fade: 9 });
		d.strike(t + 16, 'masc_sola', { react: 'dobrar', push: 2.4, high: 2.9, gap: 4 });
		d.strike(t + 35, 'masc_giro', { react: 'recuar', push: 2.4, high: 3.3, size: 1.3, gap: 4.1, fade: 6 });
		d.strike(t + 62, 'masc_machado', { react: null, push: 0, size: 1.8, gap: 3.7, high: 3.5, down: true, still: .1, fade: 10 });
		const l = t + 67;
		d.mark(t + 52, 'Final', 'O calcanhar sobe acima da cabeça e desce no ombro.');
		d.play('g', t + 62, 'dobrar', 0, 2); d.play('g', l, 'tombo', 0, 7, .9);
		d.put('g', l, { ...d.foe(), y: FLAT, pitch: 88, by: 'fall' }); d.put('g', l + 58, { pitch: 88 }); d.put('g', l + 90, { y: 0, pitch: 0 });
		const [px, , pz] = d.on(0, -.6);
		d.fx.push([l, 'Land', [px, .1, pz], .8]); d.shakes.push([l, .24]); { const b = d.h.path.at(-1); d.put('h', l + 44, { ...b, f: l + 44 }); d.put('h', l + 72, { ...b, f: l + 72, z: b.z + 3.4 }); }
		calm(d, l + 54);
		const c = l + 96, g = c + 40;
		d.cut(c, { x: 0, y: 0, z: -8, yaw: 0 });
		d.mark(c, 'Q no chão', 'Rasante com o pé no chão vira Rasteira: passa por baixo do soco e do bloqueio.');
		d.play('h', c, 'correr', 0, 0, 1.4); d.play('g', c, 'guarda', 0, 0); d.play('g', g - 20, 'soco1', 0, 7);
		d.put('h', c, d.him(21)); d.put('g', c, d.foe()); d.put('h', g - 20, d.him(11.5));
		d.play('h', g - 20, 'masc_rasteira', 0, 6); d.put('h', g, { ...d.him(2.6), x: 1.2 }); d.put('g', g, d.foe());
		d.mark(g - 14, 'Derruba', '14 de dano. O herói cai na hora e quem vier depois acerta.');
		d.fx.push([g, 'Golpe', [0, 1, -7.4], 1.2, [-1, .2, 0]], [g - 12, 'Scrape', [.4, .1, -2.5], 1], [g - 5, 'Scrape', [.4, .1, -4.8], 1], [g + 6, 'Scrape', [.6, .1, -8.6], 1]); d.stops.push([g, .07]); d.shakes.push([g, .1]);
		d.play('g', g, 'erguido', 10, 5); d.play('g', g + 19, 'tombo', 0, 6);
		// the legs go away from under him: turns over his own middle and comes down on his back
		d.put('g', g + 9, { y: -.1, pitch: -50, z: -7.4 }); d.put('g', g + 20, { y: FLAT, pitch: -90, z: -6.6, by: 'fall' }); d.put('g', g + 72, { pitch: -90 }); d.put('g', g + 104, { y: 0, pitch: 0 });
		d.fx.push([g + 20, 'Land', [0, .1, -6.4], .6]); d.shakes.push([g + 20, .18]);
		d.put('h', g + 22, { x: 2, z: -13.4, yaw: 0, by: 'stop' }); d.put('h', g + 34, { yaw: 40 }); d.put('h', g + 58, { yaw: 172 });
		calm(d, g + 52);
		return d.done(g + 106, { camera: [[0, 72, 5, 1], [t + 60, 60, 5, .98], [l + 80, 54, 7, 1.05], [c, 40, 6, 1], [g - 6, 62, 4, .95], [g + 20, 74, 6, 1], [g + 106, 84, 8, 1.1]] });
	};

	out.invasor = () => {
		const d = meet({ z: -4 }, 42, 13, 'guarda'), t = 42;
		d.h.plays[0] = [-60, 'dash_frente', -60, 0, 1]; d.play('h', 8, 'dash_frente', 4, 8, 1);
		d.mark(0, 'Combo', 'Cotovelo, joelho, cotovelo e palmas, 7 / 7 / 7 / 12. Tudo colado no herói.');
		d.strike(t, 'inv_cotovelo', { react: 'girar', push: .9, gap: 2.9, high: 4, side: .7, fade: 8 });
		d.strike(t + 19, 'inv_joelho', { react: 'dobrar', push: .5, gap: 3, high: 2.6, size: 1.2 });
		d.strike(t + 38, 'inv_cotovelo_alto', { react: 'recuar', push: .8, gap: 2.9, high: 4.4 });
		d.strike(t + 64, 'inv_palmas', { react: null, push: 0, gap: 3.9, high: 3.2, size: 1.7, still: .1 });
		d.mark(t + 56, 'Final', 'As palmas empurram o herói para trás de pé, já perto da parede.');
		d.play('g', t + 64, 'dobrar', 0, 2, .55); d.move(13); d.put('g', t + 96, { ...d.foe(), by: 'stop' });
		for (let k = 0; k < 4; k++) d.fx.push([t + 67 + k * 5, 'Scrape', [k % 2 ? .5 : -.5, .1, d.z + 11 - k * 3], .8]);
		calm(d, t + 100); d.play('g', t + 128, 'guarda', 0, 12);
		const c = t + 146, g = c + 30, s = g + 34;
		d.cut(c, { x: 0, y: 0, z: -6, yaw: 0 });
		d.mark(c, 'R no chão', 'Interceptação contra quem está no chão vira Captura: pega até no meio do soco.');
		d.play('h', c, 'guarda', 0, 0); d.play('g', c, 'guarda', 0, 0); d.play('g', g - 14, 'soco1', 0, 6);
		d.put('h', c, d.him(6.4)); d.put('g', c, d.foe()); d.put('h', g - 12, d.him(5.6)); d.put('g', g - 12, d.foe());
		d.play('h', g - 5, 'inv_captura', 0, 6, 1);
		const hit = g - 5 + 34;
		d.put('h', g, { ...d.him(3.4), x: .5 }); d.put('g', g, d.foe());
		d.fx.push([g, 'Golpe', [.4, 4, -4.6], .5, [0, .2, 1]]); d.stops.push([g, .06]);
		// his back to him, under the arm, and over the shoulder he goes
		d.put('h', g + 12, { x: .1, z: -4.4, yaw: 172 }); d.put('h', hit, { x: 0, z: -4.2, yaw: 180 }); d.put('h', hit + 50, { yaw: 180 });
		d.play('g', g + 6, 'erguido', 0, 9);
		d.put('g', g + 12, { x: 0, y: 1, z: -6, yaw: 180, pitch: 26 }); d.put('g', g + 20, { y: 3.6, z: -4.4, pitch: 110 }); d.put('g', g + 25, { y: 2.2, z: -1.6, pitch: 188 }); d.put('g', hit, { y: FLAT, z: -.4, pitch: 270, by: 'line' });
		d.put('g', hit + 62, { pitch: 270 }); d.put('g', hit + 96, { y: 0, pitch: 360 }); d.play('g', hit, 'tombo', 0, 5, .9);
		d.mark(g + 6, 'Por cima', '22 de dano. Por cima do ombro e de costas no asfalto.');
		d.fx.push([hit, 'Land', [0, .1, .2], 1.3], [hit, 'Golpe', [0, 1, 0], 1.3, [0, 1, 0]]); d.props.push([hit, 'cratera', [0, 0, .4], .75]); d.shakes.push([hit, .42]); d.stops.push([hit, .1]);
		calm(d, hit + 58);
		return d.done(hit + 98, { camera: [[0, 74, 6, .96], [t + 50, 60, 6, .92], [t + 110, 56, 6, 1], [c, 58, 6, .95], [g, 66, 6, .92], [hit, 82, 7, 1], [hit + 98, 92, 8, 1.08]] });
	};

	// In the air ---------------------------------------------------------------------------------------------------------
	const sky = (turn, o) => {
		const d = new Duel(all, { x: 5, y: 33, z: -8, ...o }), t = 50;
		d.play('h', -60, 'impulso', 0, 0); d.play('g', -60, 'ar_guarda', 0, 0);
		d.put('h', 0, { ...d.him(46), y: d.y + 5 }); d.put('g', 0, d.foe());
		d.mark(0, 'Combo', 'Ombro, joelho, chute girando. Os dois andam pelo céu a cada golpe.');
		d.strike(t, 'ar_ombro', { react: 'ar_recuar', push: 5, rise: 1.2, gap: 4, size: 1.3, fade: 8 });
		d.strike(t + 19, 'ar_joelho', { react: 'ar_dobrar', push: 3, rise: 1.6, gap: 3.1, high: 2.9, turn: turn / 3, size: 1.2 });
		d.strike(t + 40, 'ar_chute', { react: 'ar_girar', push: 4.5, rise: .8, gap: 3.7, high: 3.9, turn: turn / 3, size: 1.4, side: .8 });
		return [d, t + 40];
	};
	out.baixo = () => {
		const [d, k] = sky(36), t = k + 27, l = t + 27;
		d.strike(t, 'ar_baixo', { react: null, push: 0, gap: 3.4, high: 2.5, down: true, turn: 12, size: 2, still: .12 });
		d.mark(t - 12, 'Final para baixo', 'Mirando para baixo. A vítima atravessa o ar e abre a rua.');
		d.play('g', t, 'ar_dobrar', 0, 2); d.play('g', t + 6, 'nocaute', 0, 9); d.trails.push([t + 1, l]);
		d.move(9); d.y = 0; d.put('g', l, { ...d.foe(), y: -1.6, pitch: -80, by: 'line' }); d.put('g', l + 5, { y: FLAT, pitch: -90 });
		d.play('g', l, 'tombo', 0, 6, .7); d.put('g', l + 104, { pitch: -90 }); d.put('g', l + 140, { y: 0, pitch: 0 });
		d.fx.push([l, 'Land', [d.x, .1, d.z], 2.4]); d.props.push([l, 'cratera', [d.x, 0, d.z], 1.5]); d.shakes.push([l, .55]);
		const n = l + 52, me = d.him(8);
		d.mark(l + 10, 'Desce atrás', 'Quem acertou pode mergulhar junto e continuar no chão, com o combo de chão dele.');
		d.play('h', l + 14, 'variante_mergulho', 0, 14); d.put('h', l + 8, { ...d.h.path.at(-1), f: undefined }); d.h.path.at(-1).f = l + 8;
		d.put('h', n, { ...me, y: 0, by: 'fall' }); d.play('h', n - 4, 'variante_pouso', 0, 4); d.fx.push([n, 'Land', [me.x, .1, me.z], 1.1]); d.shakes.push([n, .2]);
		calm(d, n + 34);
		return d.done(l + 142, { camera: [[0, 60, 2, 1], [50, 80, 3, 1], [t, 118, 2, 1], [l - 4, 112, 10, 1.7, .85], [l + 24, 106, 10, 1.4, .8], [n, 100, 8, 1.1], [l + 142, 92, 8, 1.15]] });
	};
	out.cima = () => {
		const [d, k] = sky(30, { y: 26 }), t = k + 27, b = t + 58, l = b + 34;
		d.strike(t, 'ar_cima', { react: null, push: 0, gap: 3.1, high: 4.6, turn: 10, size: 1.9, still: .11 });
		d.mark(t - 12, 'Final para cima', 'Mirando para cima.');
		d.play('g', t, 'ar_recuar', 0, 2); d.play('g', t + 6, 'nocaute', 0, 9); d.trails.push([t + 1, t + 30]);
		d.move(5); d.y += 24; d.put('g', t + 40, { ...d.foe(), pitch: -20, by: 'stop' }); d.put('g', b, { ...d.foe(), y: d.y + .3 }); d.y += .3;
		d.mark(t + 16, 'Persegue', 'Esquiva logo depois do final: ele voa atrás e chega antes. Uma vez por sequência, com 60% do dano.');
		d.play('h', t + 16, 'impulso', 0, 10); d.put('h', t + 12, { ...d.him(3.1), y: d.y - 23.6, x: d.h.path.at(-1).x, z: d.h.path.at(-1).z });
		const up = d.him(7); d.put('h', t + 40, { ...up, y: d.y + 7, pitch: -34 });
		d.put('h', b - 13, { ...d.him(4), y: d.y + 3.4, pitch: 0 });
		d.play('h', b - 17, 'ar_baixo', 0, 7); d.put('h', b, { ...d.him(3.3), y: d.y + .8 });
		d.fx.push([b, 'Golpe', d.on(3), 2.1, [0, -1, 0]]); d.shakes.push([b, .2]); d.stops.push([b, .12]);
		d.mark(b - 14, 'Bate de novo', 'Dois punhos para baixo, com a rua toda embaixo.');
		d.play('g', b, 'ar_dobrar', 0, 2); d.play('g', b + 6, 'nocaute', 0, 9); d.trails.push([b + 1, l]);
		d.move(6); d.y = 0; d.put('g', l, { ...d.foe(), y: -1.6, pitch: -80, by: 'line' }); d.put('g', l + 5, { y: FLAT, pitch: -90 }); d.play('g', l, 'tombo', 0, 6, .7);
		d.fx.push([l, 'Land', [d.x, .1, d.z], 2.6]); d.props.push([l, 'cratera', [d.x, 0, d.z], 1.6]); d.shakes.push([l, .5]);
		d.play('h', b + 40, 'ar_guarda', 0, 20);
		return d.done(l + 76, { camera: [[0, 62, 2, 1], [50, 80, 3, 1], [t, 100, 0, 1], [t + 24, 108, -6, 1], [t + 42, 114, -4, 1], [b, 122, 4, 1], [b + 14, 120, 14, 1.9, .8], [l, 116, 12, 2, .95], [l + 76, 108, 10, 1.7, 1]] });
	};
	out.frente = () => {
		const [d, k] = sky(60, { x: 9 }), t = k + 27, w = t + 17;
		d.strike(t, 'ar_frente', { react: null, push: 0, gap: 3.8, high: 3.2, turn: 30, size: 2, still: .12 });
		d.mark(t - 12, 'Final para a frente', 'Sem mirar em nada. Se tiver prédio atrás, ele vai no prédio.');
		d.play('g', t, 'ar_dobrar', 0, 2); d.play('g', t + 6, 'nocaute', 0, 6); d.trails.push([t + 1, w]);
		d.x = -21.9; d.put('g', w, { ...d.foe(), pitch: -14, by: 'line' });
		d.fx.push([w, 'Parede', [-22.7, d.y + 3.2, d.z], 1.8, [1, .15, 0]], [w, 'Golpe', [-21.4, d.y + 3.2, d.z], 1.8, [1, 0, 0]]); d.props.push([w, 'furo', [-22.94, d.y + 3.2, d.z], 1.1]); d.shakes.push([w, .5]); d.stops.push([w, .1]);
		d.play('g', w, 'ar_recuar', 0, 2, .6); d.put('g', w + 16, { pitch: -10 });
		d.y -= 9; d.x += 3; d.put('g', w + 46, { ...d.foe(), pitch: 26, by: 'fall' });
		d.play('g', w + 18, 'ar_dobrar', 4, 12, .7); d.play('g', w + 44, 'ar_frear', 0, 8);
		d.x += 2; d.y += 1; d.put('g', w + 72, d.foe());
		d.mark(w + 38, 'Recompõe', 'A vítima aperta Esquiva, para no ar e está pronta. Recarga de 4 s.');
		d.play('h', w + 24, 'voar', 0, 14); d.put('h', w + 14, { ...d.h.path.at(-1), f: undefined }); d.h.path.at(-1).f = w + 14;
		d.put('h', w + 66, { ...d.him(9), y: d.y + .6 }); d.play('h', w + 54, 'ar_guarda', 0, 16);
		return d.done(w + 130, { camera: [[0, 60, 2, 1], [50, 84, 3, 1], [t, 150, 3, 1], [w, 142, 3, 1], [w + 60, 146, 4, 1], [w + 130, 150, 4, 1]] });
	};
	out.troca = () => {
		const d = new Duel(all, { x: 5, y: 33, z: -8 }), t = 44, e = t + 112, gap = 7;
		const pair = (f, yaw, apart, rise = 0, by) => { const [a, b] = ahead(yaw), h = apart / 2; d.put('h', f, { x: 5 - a * h, y: 33 + rise, z: -8 - b * h, yaw, by }); d.put('g', f, { x: 5 + a * h, y: 33 + rise, z: -8 + b * h, yaw: yaw + 180, by }); };
		d.mark(0, 'De frente', 'Os dois vão para cima ao mesmo tempo.');
		d.play('h', -60, 'impulso', 0, 0); d.play('g', -60, 'impulso', 6, 0); pair(0, 0, 88); pair(t, 0, gap);
		d.play('h', t - 9, 'ar_ombro', 0, 8); d.play('g', t - 9, 'ar_ombro_esq', 0, 8);
		const lift = f => 3.4 * Math.min(1, Math.max(0, (f - t - 16) / (e - t - 30)));
		const hit = (f, size, k) => { d.fx.push([f, 'Golpe', [5 + k * .4, 36.5 + lift(f), -8], size, [k * .6, .6, .3]]); d.shakes.push([f, .04 + size * .05]); };
		d.fx.push([t, 'Golpe', [5, 36.7, -8], 2.2, [.4, .8, 0]]); d.shakes.push([t, .4]); d.stops.push([t, .16]);
		d.mark(t - 4, 'Punho no punho', 'Se os dois acertam quase juntos, os punhos se chocam.');
		pair(t + 16, 3, gap); d.play('h', t + 14, 'ar_troca', 3, 6, 1.1); d.play('g', t + 14, 'ar_troca', 13, 6, 1.1);
		d.mark(t + 16, 'Troca', '1,6 s de golpes rápidos. Cada um aperta no ritmo.');
		for (let k = 0; k * 9.09 + t + 20 < e - 14; k++) hit(Math.round(t + 20.5 + k * 9.09), .75 + (k % 4 === 3 ? .4 : 0), k % 2 ? 1 : -1);
		pair(t + 40, 12, gap - .3, lift(t + 40), 'line'); pair(t + 70, 25, gap - .1, lift(t + 70), 'line'); pair(e - 14, 36, gap - .4, 3.4, 'line');
		d.yaw = 42; { const [a, b] = ahead(42); d.x = 5 + a * 2; d.z = -8 + b * 2; } d.y = 36.6;
		d.strike(e, 'ar_ombro', { react: null, push: 0, gap: 4, size: 2, still: .12 });
		d.mark(e - 10, 'Quem ganha', 'Acertou mais, arremessa o outro. Empate empurra os dois. Espera de 12 s.');
		d.play('g', e, 'ar_recuar', 0, 2); d.play('g', e + 6, 'nocaute', 0, 8); d.trails.push([e + 1, e + 26]);
		d.move(30); d.y += 2; d.put('g', e + 34, { ...d.foe(), pitch: -14, by: 'stop' }); d.play('g', e + 28, 'ar_frear', 0, 10); d.put('g', e + 60, d.foe()); d.play('h', e + 26, 'ar_guarda', 0, 20);
		return d.done(e + 90, { camera: [[0, 90, 3, .8], [t, 84, 3, .9], [t + 60, 104, 5, .9], [e, 126, 4, .95], [e + 40, 128, 3, .95], [e + 90, 124, 3, .95]] });
	};
	return out;
}
