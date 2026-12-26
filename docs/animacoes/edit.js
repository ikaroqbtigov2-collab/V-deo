// The "edit" emote, for an R6 body: blocked by eye from an anime edit the owner sent (12.3 s, one cut a beat). The
// player who dances sees it through its own camera; everyone else sees the body, the props and the hearts.
//
// Time is counted in sixths of a beat ("n"). The song starts 0.355 s before its first beat, so beat k is at b(k).
// Space, keys and blocks of the body: see emote.js. Everything here is a function of the time alone.
import { makeDance, PARTS } from './emote.js';

export const FPS = 60;
export const LENGTH = 769; // 28 beats of 0.4577 s
export const BEAT = LENGTH / FPS / 28;
export const FIRST = 0.355; // seconds to the first beat
export const SONG_RATE = 1.08; // the edit plays the song this much faster
const STEP = (BEAT * FPS) / 6;
export const VIDEO_FPS = FPS / STEP;
const b = (k, o = 0) => (FIRST / BEAT) * 6 + 6 * k + o;
const END = LENGTH / STEP;
const sec = (k, o = 0) => FIRST + (k + o / 6) * BEAT;

// ---------------------------------------------------------------- arms, right side: [elbow], [hand]
const ARM = {
	heart: [[1.55, 0.0, -0.7], [0.36, 0.5, -1.75]],
	clasp: [[1.6, -0.15, -0.45], [0.2, 0.3, -1.35]],
	claspUp: [[1.6, 0.0, -0.5], [0.2, 0.55, -1.4]],
	loose: [[1.5, 0.97, 0], [1.8, -0.98, -0.1]],
	open: [[1.35, 0.75, 0], [2.45, -0.8, -0.35]],
	knees: [[1.2, 0.5, -0.35], [0.6, -1.1, -1.25]],
	reach: [[1.35, 0.35, -0.95], [1.2, 0.62, -2.85]],
	mic: [[1.45, 0.05, -0.65], [0.3, 1.1, -1.35]],
	micLow: [[1.5, -0.2, -0.55], [0.3, 0.6, -1.35]],
	neckHold: [[1.65, -0.1, -0.3], [2.5, 0.85, -1.35]], // the hand on the neck of an unseen bass
	hood: [[1.55, 0.95, -1.1], [0.85, 1.85, 0.05]],
	hoodUp: [[1.6, 1.15, -1.0], [0.9, 2.1, 0.15]],
	letGo: [[1.45, 0.8, -0.1], [2.35, 1.75, 0.85]],
	lips: [[1.4, -0.15, -0.8], [0.35, 1.02, -1.3]],
	fold: [[1.6, -0.25, -0.45], [0.25, -0.2, -1.25]],
	blow: [[1.35, 0.35, -0.85], [0.75, 1.0, -2.55]],
	chin: [[1.15, -0.5, -1.15], [0.42, 1.0, -1.05]],
	swingFront: [[1.5, 0.4, -0.45], [1.3, -0.45, -1.85]],
	swingBack: [[1.5, 0.45, 0.3], [1.65, -0.75, 1.35]],
	startle: [[1.55, -0.1, -0.6], [0.85, 0.75, -1.5]],
	berryChest: [[1.55, -0.2, -0.55], [0.75, 0.75, -1.4]],
	berryUp: [[1.75, 0.2, -0.45], [1.75, 1.75, -0.95]],
	berryOut: [[1.5, 0.3, -0.3], [2.75, 0.75, -1.05]],
	hip: [[2.2, 0.1, 0.1], [1.05, -0.8, -0.35]],
	across: [[1.6, -0.1, -0.45], [0.0, -0.35, -1.2]],
	eye: [[1.95, -0.3, -0.75], [0.72, 0.72, -1.3]],
	beside: [[1.75, -0.45, -0.6], [1.62, 1.0, -1.25]],
};

// ---------------------------------------------------------------- body
// one line a beat (or part of one): when, [right arm, left arm], torso [turn, lean, tilt], head [turn, nod, tilt], hips x
const LOOK = [
	[0, 'heart', 'heart', [0, 2, 0], [0, 6, 0], 0],
	[b(0, -1.2), 'heart', 'heart', [4, 0, 0], [0, 0, 0], 0],
	[b(0, 1.2), 'clasp', 'clasp', [22, -5, -5], [8, -11, -12], -0.12], // head thrown back, hands on the heart
	[b(1, 0.4), 'claspUp', 'claspUp', [16, -3, 6], [6, -9, 12], 0.12],
	[b(1, 3.6), 'clasp', 'clasp', [10, 0, 0], [2, 0, 3], 0.02],
	[b(2, 0.4), 'open', 'open', [0, 0, 0], [0, 4, 0], 0], // alone in the dark
	[b(3, -0.2), 'open', 'open', [0, 2, 0], [0, 0, 0], 0],
	[b(3, 3), 'loose', 'loose', [-4, 1, 0], [-2, -3, -3], 0],
	[b(4, 0.3), 'loose', 'loose', [-6, 3, -3], [10, 3, 9], 0], // eyes to the side
	[b(4, 4), 'loose', 'loose', [-6, 3, -3], [-8, 3, 9], 0],
	[b(5, 1), 'open', 'open', [0, -2, 0], [0, -4, 0], 0],
	[b(6, 0.2), 'loose', 'loose', [0, 0, 0], [0, 0, 0], 0], // straight, quiet
	[b(7, -0.4), 'loose', 'loose', [2, 0, 2], [0, 2, 3], 0.08],
	[b(7, 2.6), 'loose', 'loose', [0, 0, 0], [0, 2, -3], 0],
	[b(8, 0.2), 'knees', 'knees', [0, 34, 0], [0, -30, 0], 0], // leans in, looks up
	[b(8, 4), 'knees', 'knees', [0, 31, 3], [0, -29, 6], 0.04],
	[b(9, 0.4), 'loose', 'reach', [-12, 4, 3], [9, 1, 5], 0], // a hand for whoever is watching
	[b(9, 4.6), 'loose', 'reach', [-15, 7, 3], [12, 0, 7], 0.05],
	[b(10, 0.6), 'mic', 'neckHold', [8, 2, -4], [-4, 4, -4], -0.1], // sings
	[b(10, 3.4), 'mic', 'neckHold', [2, -3, 4], [0, -6, 4], 0.1],
	[b(11, 0.4), 'mic', 'micLow', [0, 5, 0], [0, 5, -5], 0],
	[b(11, 3.4), 'mic', 'micLow', [0, 0, 0], [0, -4, 5], 0.04],
	[b(12, 0.2), 'hood', 'fold', [6, -2, 0], [4, -6, 0], 0], // the wind takes the scarf
	[b(12, 4.4), 'hoodUp', 'fold', [6, -4, 0], [4, -9, 0], 0],
	[b(13, 1), 'hood', 'clasp', [10, 2, 0], [8, 8, 0], 0],
	[b(13, 5), 'hoodUp', 'claspUp', [8, 0, 0], [6, -3, 0], 0],
	[b(14, 0.8), 'hood', 'clasp', [4, 2, 0], [0, 4, 0], 0],
	[b(14, 3.6), 'letGo', 'letGo', [0, -5, 0], [0, -10, 0], 0],
	[b(15, 0.6), 'lips', 'fold', [6, -2, 0], [0, -14, 0], 0], // watches it go, blows a kiss
	[b(15, 3.4), 'blow', 'fold', [10, 4, 0], [-4, -6, 0], 0],
	[b(16, 0.6), 'lips', 'fold', [6, 2, 0], [6, 0, 4], 0],
	[b(16, 4.4), 'lips', 'fold', [2, 4, 0], [0, 6, 0], 0],
	[b(17, 0.2), 'chin', 'chin', [0, 10, 0], [-14, -2, 6], 0], // chin on the hands
	[b(17, 4.4), 'chin', 'chin', [0, 9, 0], [-20, 6, 9], 0],
	[b(18, 0.4), 'swingFront', 'swingBack', [8, 3, 0], [-4, -2, 0], 0], // walks
	[b(18, 3.4), 'swingBack', 'swingFront', [-8, 3, 0], [4, 0, 0], 0],
	[b(19, 0.4), 'loose', 'loose', [-6, 0, 0], [10, 2, 0], 0], // looks round, startled
	[b(19, 2.4), 'startle', 'loose', [14, -3, 0], [26, -3, 3], 0],
	[b(19, 5), 'startle', 'loose', [12, -1, 0], [25, 0, 5], 0],
	[b(20, 0.4), 'across', 'berryChest', [0, 0, 0], [0, 3, 3], 0.05], // the berry goes round
	[b(20, 3.6), 'berryUp', 'across', [-12, 0, 5], [6, 0, 8], 0.12],
	[b(21, 0.4), 'hip', 'berryUp', [12, 0, -5], [-6, 0, -8], -0.12],
	[b(21, 3.6), 'berryOut', 'hip', [-8, 0, 5], [-10, 3, 6], 0.12],
	[b(22, 0.4), 'hip', 'berryUp', [-6, 0, -3], [4, 0, -4], -0.06],
	[b(22, 5), 'hip', 'berryUp', [-4, 0, -4], [2, 2, -7], -0.08],
	[b(23, 1.6), 'loose', 'eye', [4, 0, 2], [-3, 0, 4], 0], // the star over one eye
	[b(24, 0.4), 'loose', 'eye', [0, 2, -4], [0, 2, -9], -0.08],
	[b(24, 4.4), 'loose', 'eye', [0, 1, -3], [0, 0, -7], -0.05],
	[b(25, 0.4), 'loose', 'eye', [0, 0, 3], [0, 2, 8], 0.06],
	[b(25, 3.8), 'loose', 'beside', [-6, -2, 4], [5, -3, 11], 0.08], // and off it: the wink
	[b(26, 0.6), 'loose', 'beside', [-5, -1, 3], [4, -1, 9], 0.06],
	[END - 1.6, 'heart', 'heart', [0, 2, 0], [0, 7, 0], 0],
	[END, 'heart', 'heart', [0, 2, 0], [0, 6, 0], 0],
];
const HANDS = LOOK.map(([n, r, l]) => [n, r, l]);
const TORSO = LOOK.map(k => [k[0], k[3]]);
const HEAD = LOOK.map(k => [k[0], k[4]]);
// the hips go with the look and dip a little on every beat
const hipsAt = n => {
	let i = LOOK.length - 1;
	while (i > 0 && LOOK[i][0] > n) i--;
	return LOOK[i][5];
};
const DEEP = { 0: 0.1, 8: 0.2, 10: 0.12, 11: 0.1, 18: 0.1, 20: 0.1, 21: 0.1 };
const PELVIS = [[0, [0, 1.98, 0]]];
for (let k = 0; k < 27; k++) {
	const dip = DEEP[k] ?? 0.05;
	PELVIS.push([b(k, 1.4), [hipsAt(b(k, 1.4)), 2 - dip, k === 8 ? 0.45 : 0]], [b(k, 4.4), [hipsAt(b(k, 4.4)), k === 8 ? 1.83 : 1.99, k === 8 ? 0.45 : 0]]);
}
PELVIS.push([END, [0, 1.98, 0]]);

// ---------------------------------------------------------------- feet
const K0 = [0, 0, 0], KNEE = [0, -0.3, -0.25];
const at = (n, x, z, y = 0, k = K0) => [n, [x, y, z], k];
const RIGHT_FOOT = [
	at(0, 0.42, 0), at(b(0, -0.6), 0.42, 0), at(b(0, 0.4), 0.5, -0.25, 0.12), at(b(0, 1.4), 0.55, -0.35), at(b(1, 4.6), 0.55, -0.35), at(b(1, 5.4), 0.45, -0.1, 0.1), at(b(2, 0.4), 0.42, 0),
	at(b(7, 4.4), 0.42, 0), at(b(8, 0), 0.5, 0.05, 0.08), at(b(8, 0.8), 0.55, 0.05), at(b(9, -0.8), 0.55, 0.05), at(b(9, 0), 0.5, 0.1, 0.1), at(b(9, 0.8), 0.48, 0.25), at(b(10, -0.8), 0.48, 0.25), at(b(10, 0), 0.65, 0.1, 0.12), at(b(10, 0.8), 0.72, 0),
	at(b(11, 4.6), 0.72, 0), at(b(11, 5.4), 0.55, 0, 0.1), at(b(12, 0.2), 0.4, 0.1), at(b(17, 4), 0.4, 0.1),
	at(b(18, -0.6), 0.42, -0.35, 0.35, KNEE), at(b(18, 0.6), 0.42, -0.75), at(b(18, 2.4), 0.42, 0.35), at(b(18, 3.4), 0.42, 0.75, 0.5, KNEE), at(b(18, 4.8), 0.42, 0.1, 0.4, KNEE), at(b(19, 0.4), 0.42, -0.1), at(b(19, 4.8), 0.42, -0.1),
	at(b(20, -0.4), 0.46, 0, 0.1), at(b(20, 0.4), 0.45, 0), at(b(20, 2.6), 0.45, 0), at(b(20, 3.2), 0.6, 0.05, 0.12), at(b(20, 3.9), 0.7, 0), at(b(22, -0.6), 0.7, 0), at(b(22, 0), 0.55, 0, 0.1), at(b(22, 0.7), 0.45, 0),
	at(END, 0.42, 0),
];
const LEFT_FOOT = [
	at(0, -0.42, 0), at(b(0, 0.8), -0.42, 0), at(b(1, 5), -0.42, 0), at(b(7, 5), -0.42, 0), at(b(8, 0.6), -0.52, 0.05, 0.08), at(b(8, 1.4), -0.55, 0.05), at(b(9, -1.2), -0.55, 0.05), at(b(9, -0.4), -0.5, -0.4, 0.14), at(b(9, 0.5), -0.48, -0.65), at(b(9, 4.8), -0.48, -0.65),
	at(b(10, -0.4), -0.6, -0.3, 0.12), at(b(10, 0.5), -0.7, -0.05), at(b(11, 5), -0.7, -0.05), at(b(12, -0.4), -0.5, 0, 0.1), at(b(12, 0.4), -0.4, -0.1), at(b(18, -1.4), -0.4, -0.1),
	at(b(18, -0.2), -0.42, 0.65), at(b(18, 0.8), -0.42, 0.8, 0.5, KNEE), at(b(18, 2.2), -0.42, -0.2, 0.4, KNEE), at(b(18, 3.4), -0.42, -0.75), at(b(18, 5.2), -0.42, -0.1), at(b(20, 0.4), -0.42, 0), at(b(20, 5.6), -0.42, 0),
	at(b(21, 0), -0.6, 0.05, 0.12), at(b(21, 0.7), -0.7, 0), at(b(22, 0.4), -0.7, 0), at(b(22, 1.2), -0.55, 0, 0.1), at(b(22, 2), -0.45, 0), at(END, -0.42, 0),
];
const RIGHT_YAW = [[0, 0], [b(0, -0.6), 0], [b(0, 1.4), 18], [b(1, 4.6), 18], [b(2, 0.4), 0], [END, 0]];
const LEFT_YAW = [[0, 0], [b(0, 0.8), 0], [b(0, 2), 12], [b(1, 4.6), 12], [b(2, 0.4), 0], [END, 0]];

export { PARTS };
export const poseAt = makeDance({
	step: STEP, pelvis: PELVIS, torso: TORSO, head: HEAD, poses: ARM, hands: HANDS,
	rightFoot: RIGHT_FOOT, leftFoot: LEFT_FOOT, rightYaw: RIGHT_YAW, leftYaw: LEFT_YAW, facing: 'auto', swing: true, hips: 0.5,
});
for (const [name, keys] of Object.entries({ PELVIS, HANDS, RIGHT_FOOT, LEFT_FOOT })) {
	for (let i = 1; i < keys.length; i++) if (keys[i][0] <= keys[i - 1][0]) throw new Error(`edit ${name}: ${keys[i - 1][0]} then ${keys[i][0]}`);
}

export const PARTS_OF_DANCE = [
	{ n: 0, name: 'Coração', note: 'As mãos fazem o coração, a câmera recua e ele se abre em corações menores.' },
	{ n: b(2), name: 'No escuro', note: 'Sozinho no palco escuro; corta para o rosto, para os olhos e volta.' },
	{ n: b(6), name: 'Mostarda', note: 'Parado de frente, depois inclina e olha para cima.' },
	{ n: b(9), name: 'Mão estendida', note: 'Estende a mão para a câmera.' },
	{ n: b(10), name: 'Microfone', note: 'Canta no estúdio branco e a câmera entra.' },
	{ n: b(12), name: 'Lenço ao vento', note: 'De lado, segura o lenço no vento até soltar.' },
	{ n: b(15), name: 'Beijo', note: 'Olha o lenço ir embora, sopra um beijo e apoia o queixo nas mãos.' },
	{ n: b(18), name: 'Passeio', note: 'Dois passos de perfil e vira o rosto, com susto.' },
	{ n: b(20), name: 'Morango', note: 'Quatro poses rápidas com o morango, trocando de mão.' },
	{ n: b(23), name: 'Estrela', note: 'Cobre um olho com a estrela, tira no fim e as mãos voltam ao coração.' },
];

// ---------------------------------------------------------------- camera: one shot a line
// a = way round, degrees (0 = in front of the face, + to the dancer's left); up = degrees above; d = studs away;
// p = the point it looks at; roll in degrees. `to` = where it ends. enter / leave: how much farther (+) or nearer (-)
// it starts and ends, the whip between two shots. set = the painted wall behind.
const S = (k, set, from, to = {}, enter = 0.35, leave = 0) => ({ t: k < 0 ? 0 : sec(k), set, from, to: { ...from, ...to }, enter, leave });
export const SHOTS = [
	S(-1, 'sonho', { a: 0, up: 4, d: 3.7, p: [0, 3.5, -1.7], roll: 0 }, { d: 3.45 }, 0, -0.55),
	S(0, 'sonho', { a: 8, up: 3, d: 11.6, p: [0, 3.25, 0], roll: -3 }, { a: 14, d: 10.4, roll: 2 }, -0.75, -0.3),
	S(2, 'noite', { a: -6, up: 2, d: 13.5, p: [0.9, 3.1, 0], roll: 0 }, { a: 0, d: 11.6, p: [0.3, 3.1, 0] }, 0.5, -0.4),
	S(3, 'noite', { a: 0, up: 0, d: 4.7, p: [0, 4.35, 0], roll: 0 }, { d: 4.35 }, 0.7, -0.35),
	S(4, 'noite', { a: 5, up: 3, d: 2.5, p: [0, 4.62, 0], roll: 9 }, { a: -4, d: 2.35, roll: 11 }, 0.5, 0.25),
	S(5, 'aurora', { a: 0, up: -2, d: 4.6, p: [0, 4.2, 0], roll: 0 }, { d: 7.2, p: [0, 3.9, 0] }, -0.4, 0),
	S(6, 'mostarda', { a: 0, up: 2, d: 9.4, p: [0, 3.45, 0], roll: 0 }, { d: 8.9 }, -0.45, -0.25),
	S(7, 'mostarda', { a: 3, up: 0, d: 6.0, p: [0, 3.95, 0], roll: 0 }, { a: 0, d: 5.5 }, 0.3, 0),
	S(8, 'creme', { a: 0, up: 13, d: 6.9, p: [0, 3.35, -0.7], roll: 0 }, { d: 6.4 }, 0.25, 0),
	S(9, 'mostarda', { a: 7, up: 2, d: 7.4, p: [-0.2, 3.7, -0.8], roll: 0 }, { a: 10, d: 6.7, roll: -2 }, 0.3, 0.35),
	S(10, 'estudio', { a: -10, up: 1, d: 11.2, p: [-0.1, 3.3, 0], roll: 3 }, { a: -3, d: 10.2, roll: 0 }, 0.45, -0.45),
	S(11, 'estudio', { a: -6, up: 0, d: 5.0, p: [0, 4.25, -0.3], roll: 0 }, { a: 2, d: 4.7, roll: -3 }, 0.6, 0),
	S(12, 'ceu', { a: 72, up: -3, d: 12.6, p: [0, 3.9, 2.0], roll: 0 }, { a: 76, d: 11.6 }, 0.3, -0.4),
	S(13, 'mar', { a: 56, up: 2, d: 6.6, p: [0, 4.3, 0.5], roll: 0 }, { a: 64, d: 6.0 }, 0.5, -0.4),
	S(14, 'ceu', { a: 84, up: 2, d: 7.4, p: [0, 4.6, 1.4], roll: 0 }, { a: 78, d: 8.0 }, 0.35, 0.25),
	S(15, 'anil', { a: -62, up: -6, d: 9.4, p: [0, 4.2, -1.9], roll: 0 }, { a: -56, d: 8.6 }, 0.4, 0),
	S(16, 'bolo', { a: -52, up: 2, d: 7.4, p: [0, 3.95, -0.6], roll: 0 }, { a: -46, d: 6.9 }, 0.3, -0.4),
	S(17, 'bolo', { a: -42, up: 1, d: 4.9, p: [0, 4.3, -0.4], roll: 0 }, { a: -36, d: 4.6, roll: 3 }, 0.45, -0.35),
	S(18, 'bolo', { a: 62, up: 3, d: 9.8, p: [0, 3.2, 1.2], roll: 0 }, { a: 56, p: [0, 3.2, -0.6], d: 9.2 }, 0.45, -0.4),
	S(19, 'bolo', { a: 52, up: 0, d: 5.6, p: [0, 4.3, -0.4], roll: 0 }, { a: 44, d: 4.9 }, 0.5, 0.3),
	S(20, 'listras', { a: 0, up: 1, d: 10.0, p: [0.6, 3.5, 0], roll: 0 }, { d: 9.7 }, -0.4, 0),
	S(20.5, 'listras', { a: 4, up: 1, d: 9.2, p: [0.5, 3.6, 0], roll: 0 }, { d: 9.0 }, 0.12, 0),
	S(21, 'listras', { a: -4, up: 1, d: 9.2, p: [-0.4, 3.6, 0], roll: 0 }, { d: 9.0 }, 0.12, 0),
	S(21.5, 'listras', { a: 6, up: 1, d: 9.2, p: [0.5, 3.6, 0], roll: 0 }, { d: 8.8 }, 0.12, 0),
	S(22, 'rosa', { a: 0, up: 1, d: 9.6, p: [0, 3.5, 0], roll: 0 }, { d: 9.1 }, 0.25, -0.35),
	S(23, 'rosa', { a: 2, up: 0, d: 5.4, p: [0, 4.35, 0], roll: 0 }, { a: 0, d: 5.0 }, 0.5, 0),
	S(24, 'rosa', { a: -5, up: 0, d: 5.0, p: [0, 4.35, 0], roll: -3 }, { a: -2, d: 4.7 }, 0.2, 0),
	S(25, 'amarelo', { a: 3, up: 1, d: 5.6, p: [-0.1, 4.3, 0], roll: 2 }, { a: 0, d: 5.2, roll: 0 }, 0.3, 0),
	S(26, 'noite', { a: 0, up: 1, d: 8.4, p: [0, 3.9, 0], roll: 0 }, { up: 4, d: 3.7, p: [0, 3.5, -1.7] }, 0.1, 0),
];
export const FOV = 40;
const mix = (x, y, s) => x + (y - x) * s;
const smooth = s => { const k = Math.min(1, Math.max(0, s)); return k * k * (3 - 2 * k); };
const settle = s => 1 - (1 - Math.min(1, Math.max(0, s))) ** 3;
const WHIP_IN = 0.24, WHIP_OUT = 0.11;
export function shotAt(t) {
	let i = SHOTS.length - 1;
	while (i > 0 && SHOTS[i].t > t + 1e-6) i--;
	return i;
}
// { a, up, d, p, roll, blur, set }: blur = 0..1, how hard it whips
export function cameraAt(t) {
	const i = shotAt(t), s = SHOTS[i], till = SHOTS[i + 1]?.t ?? LENGTH / FPS;
	const w = (t - s.t) / (till - s.t), k = i === SHOTS.length - 1 ? smooth(w) : w;
	const inn = 1 - settle((t - s.t) / WHIP_IN), out = s.leave ? Math.min(1, Math.max(0, 1 - (till - t) / WHIP_OUT)) ** 2 : 0;
	const c = { set: s.set, shot: i, blur: Math.min(1, Math.abs(s.enter) * inn ** 2 * 1.5 + Math.abs(s.leave) * out * 1.5) };
	for (const q of ['a', 'up', 'd', 'roll']) c[q] = mix(s.from[q], s.to[q], k);
	c.p = s.from.p.map((v, j) => mix(v, s.to.p[j], k));
	c.d *= (1 + s.enter * inn) * (1 + s.leave * out);
	return c;
}

// ---------------------------------------------------------------- what is in the hands: [name, arm, from, to] in seconds
export const PROPS = [
	['mic', 'RightArm', sec(9, 4.4), sec(12, -1)],
	['berry', 'LeftArm', sec(19, 5), sec(20, 2)], ['berry', 'RightArm', sec(20, 2), sec(21, -1)], ['berry', 'LeftArm', sec(21, -1), sec(21, 2)], ['berry', 'RightArm', sec(21, 2), sec(22, -1)], ['berry', 'LeftArm', sec(22, -1), sec(23, 0.8)],
	['star', 'LeftArm', sec(23, 0.8), sec(26, 2.6)],
];
export const propsAt = t => PROPS.filter(p => t >= p[2] && t < p[3]);
// The scarf: a ribbon held at the neck, blowing back; let go it folds up and leaves. Points in the body's space, or null.
const TAKE = sec(12, -1.6), GO = sec(14, 3), GONE = sec(15, 5);
export function scarfAt(t) {
	if (t < TAKE || t > GONE) return null;
	const grown = smooth((t - TAKE) / 0.3), away = Math.max(0, t - GO), free = smooth(away / 0.25);
	const pts = [];
	for (let i = 0; i <= 14; i++) {
		const u = i / 14, wave = Math.sin(u * 5.2 - t * 9) * (0.16 + u * 0.55) + Math.sin(u * 9 - t * 13) * 0.12 * u;
		const long = 8.5 * grown * (1 - 0.86 * smooth(away / 0.4));
		pts.push({
			x: Math.sin(u * 4 - t * 6) * 0.3 * u + free * Math.sin(t * 5) * 0.3,
			y: 4.9 + u * 1.9 * grown + wave + away * 4.2 * (1 - away * 0.35), z: 0.7 + u * long + away * 15 * (1 - Math.min(away, 0.5) * 0.6),
			w: mix(0.35, 1.15, Math.min(1, u * 2.2)) * mix(1, 0.6, free),
		});
	}
	// the last look at it, far off in front of the face
	const z0 = pts[0].z;
	if (t > sec(15)) for (const p of pts) {
		const s = t - sec(15), u = (p.z - z0) / 2.6;
		Object.assign(p, { x: Math.sin(t * 7 + p.w * 9) * 0.12 });
		p.z = -4.4 - s * 2.2 + Math.cos(t * 6) * 0.2 - u * 2.6; p.y = 5.5 + s * 1.3 + Math.sin(t * 9 - u * 6) * 0.3; p.w *= 1.15;
	}
	return pts;
}

// ---------------------------------------------------------------- hearts, dots and sparkles
// [kind, x, y, z, size, turn (degrees), colour, length]: x across, y up, z toward the camera, seen from the shot's own
// side. A dash is `length` long and `size` thick; the rest have no length.
export const PINK = ['#b43a97', '#c65aa9', '#a02c84', '#d98cc0'];
const curve = a => [Math.sin(a) ** 3, (13 * Math.cos(a) - 5 * Math.cos(2 * a) - 2 * Math.cos(3 * a) - Math.cos(4 * a)) / 16];
const rnd = i => { const s = Math.sin(i * 127.1 + 11.7) * 43758.5453; return s - Math.floor(s); };
const RING = 40;
export function fxAt(t) {
	const out = [], T = LENGTH / FPS;
	// drawn round the hands at the end of a turn, whole at the start of the next, then it opens
	const draw = t > T - 0.3 ? smooth((t - T + 0.3) / 0.26) : t < 1.4 ? 1 : 0;
	if (draw > 0) {
		const o = t > 2 ? 0 : settle((t - 0.3) / 0.42), slow = t > 2 ? 0 : Math.max(0, t - 0.6);
		const gone = t > 2 ? 0 : smooth((t - 1.05) / 0.3);
		const R = mix(1.02, 2.95, o) + slow * 0.75, size = mix(0.1, 0.62, o) * (1 - gone), split = t < 2 && t > 0.44;
		for (let i = 0; i < RING * draw; i++) {
			if (split && i % 2) continue; // half of them: room between the hearts
			const a = (i / RING) * Math.PI * 2, [x, y] = curve(a);
			const z = mix(2.7, -1.4, o), up = mix(3.5, 3.35, o);
			if (split) out.push(['heart', x * R, up + y * R, z, size, -x * 14, PINK[i % 4 === 0 ? 0 : 1]]);
			else {
				const [x3, y3] = curve(((i + 1) / RING) * Math.PI * 2);
				out.push(['dash', ((x + x3) / 2) * R, up + ((y + y3) / 2) * R, z, size * mix(1, 0.5, o), (Math.atan2(y3 - y, x3 - x) * 180) / Math.PI, PINK[0], Math.hypot(x3 - x, y3 - y) * R + 0.05]);
			}
		}
	}
	// loose hearts and sparkles while it is open
	if (t > 0.4 && t < 1.5) for (let i = 0; i < 16; i++) {
		const s = (t - 0.4 - rnd(i) * 0.25) / 0.85;
		if (s <= 0 || s >= 1) continue;
		const big = Math.sin(Math.min(1, s * 1.25) * Math.PI * 0.8);
		const side = i % 2 ? 1 : -1, x = side * (1.7 + rnd(i + 40) * 4.2), y = 1.2 + rnd(i + 80) * 4.6 + s * 0.9;
		if (i < 11) out.push(['heart', x, y, -0.6 - rnd(i + 9) * 1.6, (0.34 + rnd(i + 3) * 0.4) * big, side * 12 + s * 10, PINK[i % 4]]);
		else out.push(['spark', x * 0.9, y, -0.4, (0.9 + rnd(i) * 0.8) * Math.sin(s * Math.PI), 0, '#ffffff']);
	}
	// from the open hand, and from the wink
	const puff = (from, x, y, z, count, seed, way) => {
		for (let i = 0; i < count; i++) {
			const s = (t - from - i * 0.045) / (0.62 + rnd(seed + i) * 0.2);
			if (s <= 0 || s >= 1) continue;
			const a = mix(-0.9, 0.9, (i + 0.5) / count) + way, far = settle(s) * (1.1 + rnd(seed + i + 30) * 0.9);
			out.push(['heart', x + Math.sin(a) * far, y + Math.cos(a) * far * 0.9, z, (0.16 + rnd(seed + i + 60) * 0.14) * Math.sin(Math.min(1, s * 1.15) * Math.PI * 0.87), Math.sin(a) * 24, PINK[(seed + i) % 4]]);
		}
	};
	puff(sec(9, 1), 1.0, 3.85, 2.5, 6, 200, 0);
	puff(sec(15, 2.4), 0, 4.4, 0, 5, 260, 1.1);
	puff(sec(25, 3.4), 1.35, 4.75, 1.1, 8, 300, 0.25);
	return out;
}

// ---------------------------------------------------------------- the painted walls
// base = [top, bottom, floor]; shapes in the wall's own space (0..1 from the top left): [kind, x, y, w, h, colour, alpha, turn]
// kinds: r rectangle, c ellipse, g soft glow, star, heart
const many = (n, make) => Array.from({ length: n }, (_, i) => make(i));
const cloud = (x, y, s) => [['g', x, y, 0.34 * s, 0.13 * s, '#e6ecea', 0.85], ['g', x + 0.1 * s, y + 0.02, 0.26 * s, 0.1 * s, '#d3dedd', 0.8], ['g', x - 0.12 * s, y + 0.025, 0.22 * s, 0.08 * s, '#c3d2d2', 0.8]];
const berries = [['r', 0.5, 0.2, 1, 0.4, '#7a5423', 1], ['r', 0.5, 0.56, 1, 0.3, '#ead9b4', 1], ['r', 0.5, 0.88, 1, 0.3, '#b08a34', 1], ...many(9, i => ['c', i / 8, 0.41 + (i % 2) * 0.012, 0.15, 0.06, i % 2 ? '#ead9b4' : '#e2cfa6', 1]),
	...many(5, i => ['c', 0.08 + i * 0.21, 0.6, 0.15, 0.27, '#a8493a', 1]), ...many(5, i => ['c', 0.08 + i * 0.21, 0.615, 0.115, 0.21, '#cf8168', 1]), ...many(5, i => ['c', 0.08 + i * 0.21, 0.635, 0.04, 0.1, '#ead0b4', 1]), ['r', 0.5, 0.78, 1, 0.08, '#c9a44a', 1]];
export const SETS = {
	sonho: { base: ['#f3e6ef', '#f0e3d2', '#e7d6dc'], shapes: [['g', 0.12, 0.7, 0.5, 0.8, '#e2c25a', 0.75], ['g', 0.88, 0.2, 0.5, 0.7, '#8d6bc0', 0.6], ['g', 0.2, 0.15, 0.5, 0.5, '#d77fb8', 0.6], ['g', 0.85, 0.85, 0.5, 0.6, '#d77fb8', 0.55], ['g', 0.5, 0.45, 0.6, 0.8, '#ffffff', 0.9]] },
	noite: { base: ['#0b0e0f', '#0d1112', '#0a0d0e'], shapes: many(9, i => [['r', 0.05 + i * 0.112, 0.06 + rnd(i) * 0.07, 0.0016, 0.12 + rnd(i) * 0.14, '#2c6d62', 0.7], ['star', 0.05 + i * 0.112, 0.13 + rnd(i) * 0.14, 0.034, 0.06, i % 3 ? '#2f8f7f' : '#55c0aa', 0.95]]).flat() },
	aurora: { base: ['#0a1a1b', '#0d2a29', '#0a1718'], shapes: [['g', 0.3, 0.4, 0.7, 0.5, '#1c6f66', 0.7], ['g', 0.75, 0.45, 0.6, 0.6, '#17544f', 0.8], ...many(26, i => ['r', rnd(i), 0.12 + rnd(i + 50) * 0.75, 0.02 + rnd(i + 9) * 0.05, 0.003 + rnd(i + 3) * 0.004, i % 3 ? '#4fae9d' : '#a9d8cc', 0.75, (Math.atan2((rnd(i + 50) * 0.75 - 0.38) * 0.56, rnd(i) - 0.5) * 180) / Math.PI])] },
	mostarda: { base: ['#b98f34', '#c59d42', '#a9822f'], shapes: [['g', 0.5, 0.45, 0.9, 0.9, '#d8b75e', 0.8], ...many(30, i => ['c', rnd(i + 5), rnd(i + 70), 0.006 + rnd(i) * 0.012, 0.012 + rnd(i + 2) * 0.018, '#8f6a20', 0.75, 20])] },
	creme: { base: ['#c3a02f', '#c8a83c', '#ded3b4'], shapes: [['r', 0.5, 0.02, 1, 0.09, '#e9dfc2', 1], ...many(26, i => ['c', rnd(i + 5), 0.1 + rnd(i + 70) * 0.55, 0.008 + rnd(i) * 0.014, 0.014 + rnd(i + 2) * 0.02, '#a98521', 0.8, 20]), ...many(12, i => ['c', i / 11, 0.87 + (i % 3) * 0.02, 0.14, 0.2, '#eee6cf', 1]), ...many(22, i => ['c', rnd(i + 31), 0.55 + rnd(i + 12) * 0.25, 0.006 + rnd(i) * 0.008, 0.011 + rnd(i) * 0.014, '#f2ecd8', 0.95])] },
	estudio: { base: ['#dfdfdd', '#eeeeec', '#d6d6d3'], shapes: [['r', 0.5, 0.8, 1, 0.42, '#cfcfcd', 1], ['g', 0.5, 0.4, 0.9, 0.8, '#ffffff', 0.9], ['heart', 0.12, 0.42, 0.13, 0.23, '#cf8d93', 1, -8], ['heart', 0.88, 0.42, 0.13, 0.23, '#cf8d93', 1, 8]] },
	ceu: { base: ['#24505a', '#5f9793', '#2b3a29'], shapes: [...cloud(0.2, 0.22, 1.3), ...cloud(0.7, 0.14, 1.5), ...cloud(0.9, 0.36, 1.1), ...cloud(0.42, 0.42, 1), ['r', 0.5, 0.9, 1.1, 0.42, '#2b3a29', 1, -3], ['r', 0.6, 0.76, 0.9, 0.022, '#c9c59e', 0.9, -2]] },
	mar: { base: ['#b9c9cc', '#24495c', '#1d3338'], shapes: [...cloud(0.25, 0.2, 1.8), ...cloud(0.8, 0.28, 1.8), ['g', 0.5, 0.75, 1.4, 0.7, '#1f4256', 0.9], ...many(24, i => ['c', rnd(i + 3), 0.52 + rnd(i + 44) * 0.42, 0.03 + rnd(i) * 0.03, 0.053 + rnd(i) * 0.053, '#7fa7ae', 0.22])] },
	anil: { base: ['#10283f', '#1f4a5e', '#14242c'], shapes: [['g', 0.85, 0.6, 0.35, 0.12, '#7f9c7a', 0.6], ['g', 0.65, 0.75, 0.45, 0.14, '#7f9c7a', 0.5], ['g', 0.2, 0.3, 0.6, 0.5, '#0c2034', 0.9]] },
	bolo: { base: ['#7a5423', '#b08a34', '#8d6b27'], shapes: berries },
	listras: { base: ['#dcd3e0', '#e9e4ea', '#c9c0cf'], shapes: [...many(13, i => ['r', i / 12, 0.5, 0.04, 1, i % 2 ? '#8d6ba0' : '#a083b1', 1]), ['g', 0.45, 0.45, 0.8, 0.9, '#ffffff', 0.35]] },
	rosa: { base: ['#c98a88', '#d8a09c', '#b87c7b'], shapes: [['g', 0.45, 0.4, 1, 1, '#eec6bf', 0.85], ['g', 0.02, 0.95, 0.6, 0.6, '#a05f60', 0.6], ['g', 0.98, 0.95, 0.6, 0.6, '#a05f60', 0.6]] },
	amarelo: { base: ['#8d741f', '#a68a2c', '#75601a'], shapes: [['g', 0.5, 0.35, 0.95, 1, '#dcc862', 0.95], ['g', 0.0, 1, 0.8, 0.9, '#3d300c', 0.8], ['g', 1, 1, 0.8, 0.9, '#3d300c', 0.8]] },
};
