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
	openUp: [[1.4, 0.8, 0], [2.6, -0.35, -0.5]],
	knees: [[1.2, 0.5, -0.35], [0.6, -1.1, -1.25]],
	reach: [[1.35, 0.35, -0.95], [1.2, 0.62, -2.85]],
	reachUp: [[1.35, 0.5, -0.95], [1.1, 1.0, -2.85]],
	strumUp: [[1.8, -0.15, -0.35], [0.42, -0.2, -1.4]],
	strumDown: [[1.8, -0.2, -0.35], [0.34, -0.68, -1.4]],
	drumUp: [[1.6, 0.1, -0.6], [1.1, 0.95, -1.6]],
	drumDown: [[1.6, -0.1, -0.7], [0.9, -0.1, -2.1]],
	keyUp: [[1.4, -0.3, -0.6], [1.0, 0.1, -2.15]],
	keyDown: [[1.4, -0.35, -0.6], [0.8, -0.25, -2.2]],
	mic: [[1.5, -0.2, -0.7], [0.34, 0.78, -1.45]],
	micLow: [[1.5, -0.45, -0.6], [0.36, 0.3, -1.45]],
	neckHold: [[1.65, -0.1, -0.3], [2.5, 0.85, -1.35]], // the hand on the neck of an unseen bass
	hood: [[1.55, 0.95, -1.1], [0.85, 1.85, 0.05]],
	hoodUp: [[1.6, 1.15, -1.0], [0.9, 2.1, 0.15]],
	nape: [[1.6, -0.35, -0.6], [1.15, 0.7, 0.2]],
	letGo: [[1.45, 0.8, -0.1], [2.35, 1.75, 0.85]],
	lips: [[1.4, -0.15, -0.8], [0.35, 1.02, -1.3]],
	fold: [[1.6, -0.25, -0.45], [0.25, -0.2, -1.25]],
	offer: [[1.5, 0.35, -0.6], [1.7, 1.35, -2.1]],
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
// one line a pose: when, [right arm, left arm], torso [turn, lean, tilt], head [turn, nod, tilt], hips x
// A pose arrives on the cut, so the picture changes and the body is already there; the second line of a shot is where it
// drifts to while the shot lasts.
const LOOK = [
	[0, 'heart', 'heart', [0, 2, 0], [0, 6, 0], 0],
	[b(0, -1.4), 'heart', 'heart', [3, 0, 0], [0, 2, 0], 0],
	[b(0, 0.6), 'clasp', 'clasp', [24, -7, -7], [8, -13, -14], -0.16], // head thrown back, hands on the heart
	[b(1, 0.2), 'claspUp', 'claspUp', [14, -5, 7], [6, -10, 13], 0.16],
	[b(1, 4.2), 'clasp', 'clasp', [20, -6, -4], [6, -12, -8], -0.08],
	[b(2), 'open', 'open', [0, 0, 0], [0, 6, 0], 0], // in the dark
	[b(2, 4.4), 'openUp', 'openUp', [-3, -2, 0], [0, -3, 0], 0],
	[b(3), 'open', 'open', [-4, 2, 0], [0, 0, -2], 0],
	[b(3, 4.4), 'loose', 'loose', [-6, 0, 0], [2, -4, -5], 0],
	[b(4), 'loose', 'loose', [-6, 4, -4], [14, 4, 10], 0], // eyes to the side
	[b(4, 4.4), 'loose', 'loose', [-6, 3, -3], [-12, 2, 8], 0],
	[b(5), 'openUp', 'openUp', [0, -4, 0], [0, -7, 0], 0],
	[b(5, 4.2), 'open', 'open', [0, 0, 0], [0, 0, 0], 0],
	[b(6), 'loose', 'loose', [0, 0, 0], [0, 0, 0], 0], // straight, quiet
	[b(7), 'loose', 'loose', [3, 0, 3], [0, 3, 5], 0.1],
	[b(7, 4.4), 'loose', 'loose', [-2, 0, -2], [0, 2, -5], -0.04],
	[b(8), 'knees', 'knees', [0, 34, 0], [0, -32, 0], 0], // leans in, looks up
	[b(8, 4.2), 'knees', 'knees', [2, 30, 5], [0, -29, 10], 0.08],
	[b(9), 'loose', 'reach', [-14, 6, 4], [10, 2, 6], 0], // a hand for whoever is watching
	[b(9, 4.2), 'loose', 'reachUp', [-18, 9, 4], [15, 0, 9], 0.06],
	[b(10), 'strumUp', 'neckHold', [8, 2, -5], [-10, 5, -5], -0.12], // the band
	[b(10, 1.5), 'strumDown', 'neckHold', [5, 5, -2], [-7, 9, -2], -0.04],
	[b(10, 3), 'strumUp', 'neckHold', [1, -3, 5], [0, -8, 6], 0.12],
	[b(10, 4.5), 'strumDown', 'neckHold', [4, 4, 2], [-4, 7, 0], 0.04],
	[b(11, 0.2), 'mic', 'micLow', [0, 6, -2], [0, 7, -8], 0],
	[b(11, 3), 'mic', 'micLow', [0, -4, 2], [0, -9, 7], 0.05],
	[b(12), 'hoodUp', 'nape', [5, -5, 0], [2, -9, 0], 0], // the wind takes the cloth
	[b(12, 4.2), 'hood', 'nape', [8, -2, 0], [4, -4, 0], 0],
	[b(13), 'hoodUp', 'nape', [12, 0, 0], [8, 6, 0], 0],
	[b(13, 4.2), 'hood', 'nape', [8, 2, 0], [12, 9, 4], 0],
	[b(14), 'hoodUp', 'nape', [4, 0, 0], [0, 2, 0], 0],
	[b(14, 2.8), 'letGo', 'letGo', [0, -7, 0], [0, -14, 0], 0],
	[b(15), 'offer', 'fold', [8, -3, 0], [0, -15, 0], 0], // watches it go, a kiss after it
	[b(15, 4), 'blow', 'fold', [12, 4, 0], [-4, -8, 0], 0],
	[b(16), 'lips', 'fold', [6, 6, 0], [0, 4, 4], 0],
	[b(16, 4.2), 'lips', 'fold', [2, 9, 0], [-4, 8, 6], 0],
	[b(17), 'chin', 'chin', [0, 15, 0], [-12, -6, 9], 0], // chin on the hands
	[b(17, 4.2), 'chin', 'chin', [0, 13, 0], [-20, 4, 14], 0],
	[b(18), 'swingFront', 'swingBack', [10, 3, 0], [-6, -2, 0], 0], // walks
	[b(18, 3), 'swingBack', 'swingFront', [-10, 3, 0], [6, 0, 0], 0],
	[b(18, 5.4), 'swingFront', 'swingBack', [6, 3, 0], [2, 0, 0], 0],
	[b(19, 0.8), 'startle', 'loose', [14, -4, 0], [28, -5, 3], 0], // looks round, startled
	[b(19, 4.4), 'startle', 'loose', [10, 0, 0], [25, 1, 7], 0],
	[b(20), 'berryUp', 'across', [-14, 0, 6], [8, 0, 9], 0.12], // the berry goes round
	[b(20, 3), 'berryChest', 'berryUp', [14, 0, -6], [-8, 0, -9], -0.12],
	[b(21), 'across', 'berryChest', [0, 2, 0], [0, 4, 4], 0.05],
	[b(21, 3), 'berryOut', 'hip', [-10, 0, 6], [-12, 3, 7], 0.12],
	[b(22), 'hip', 'berryUp', [-6, 0, -4], [4, 0, -5], -0.06],
	[b(22, 4.4), 'hip', 'berryUp', [-3, 0, -6], [2, 3, -10], -0.1],
	[b(23), 'loose', 'eye', [2, 0, 3], [-2, 0, 5], 0], // the star over one eye
	[b(23, 3), 'loose', 'eye', [0, 2, -3], [0, 2, -5], -0.05],
	[b(24), 'loose', 'eye', [3, 0, 3], [-3, 2, 6], 0.05],
	[b(24, 3), 'loose', 'eye', [-2, 1, -4], [2, 0, -8], -0.06],
	[b(25), 'loose', 'eye', [0, 0, 3], [0, 3, 9], 0.06],
	[b(25, 3), 'loose', 'beside', [-6, -2, 5], [5, -4, 13], 0.09], // and off it: the wink
	[b(26), 'loose', 'beside', [-5, -1, 3], [4, -1, 9], 0.06],
	[b(26, 2.4), 'open', 'open', [2, 0, 0], [0, 6, 0], 0],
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
	rightFoot: RIGHT_FOOT, leftFoot: LEFT_FOOT, rightYaw: RIGHT_YAW, leftYaw: LEFT_YAW, facing: 'auto', swing: true, hips: 0.5, loop: true,
});
for (const [name, keys] of Object.entries({ PELVIS, HANDS, RIGHT_FOOT, LEFT_FOOT })) {
	for (let i = 1; i < keys.length; i++) if (keys[i][0] <= keys[i - 1][0]) throw new Error(`edit ${name}: ${keys[i - 1][0]} then ${keys[i][0]}`);
}

export const PARTS_OF_DANCE = [
	{ n: 0, name: 'Coração', note: 'As mãos fazem o coração, a câmera recua e ele se abre em corações menores.' },
	{ n: b(2), name: 'No escuro', note: 'Sozinho no palco escuro; corta para o rosto, para os olhos e volta.' },
	{ n: b(6), name: 'Grupo', note: 'O elenco inteiro de frente. Depois só quem dança, que inclina e olha para cima.' },
	{ n: b(9), name: 'Mão estendida', note: 'Estende a mão para a câmera.' },
	{ n: b(10), name: 'Banda', note: 'O elenco toca junto no estúdio branco, depois a câmera entra no microfone.' },
	{ n: b(12), name: 'Pano ao vento', note: 'De lado, segura o pano no vento até soltar.' },
	{ n: b(15), name: 'Beijo', note: 'Olha o pano ir embora, sopra um beijo e apoia o queixo nas mãos.' },
	{ n: b(18), name: 'Passeio', note: 'O elenco anda em fila na frente do bolo, depois vira o rosto com susto.' },
	{ n: b(20), name: 'Morango', note: 'Poses rápidas com o morango, trocando de pessoa a cada meia batida.' },
	{ n: b(23), name: 'Estrela', note: 'Cobre um olho com a estrela, que muda de cor e de dono. Tira no fim e as mãos voltam ao coração.' },
];

// ---------------------------------------------------------------- the others: the band and the group round the player
// Only the dancer's own camera sees them. Slot 0 is the player; 1 and 2 take the smallest of the others, 3 and 4 the rest.
const still = (arms, torso = [0, 0, 0], head = [0, 0, 0], sit = 0) => ({ pelvis: [[0, [0, 2 - sit, 0]]], torso: [[0, torso]], head: [[0, head]], hands: [[0, arms, arms]] });
const role = ({ pelvis, torso, head, hands }, feet = 0) => makeDance({
	step: STEP, pelvis, torso, head, poses: ARM, hands, rightFoot: [[0, [0.42 + feet * 0.3, 0, -feet], K0]], leftFoot: [[0, [-0.42 - feet * 0.3, 0, -feet], K0]],
	rightYaw: [[0, 0]], leftYaw: [[0, 0]], facing: 'auto', swing: true, hips: 0.5,
});
const halves = make => Array.from({ length: 13 }, (_, i) => make(b(9.5) + i * 1.5, i));
export const ROLES = {
	stand: role(still('loose', [0, 0, 0], [0, 0, 0])),
	hands: role(still('clasp', [0, 0, 0], [0, 5, 0])),
	guitar: role({
		pelvis: halves((n, i) => [n, [i % 4 < 2 ? 0.1 : -0.1, i % 2 ? 1.9 : 1.99, 0]]), torso: halves((n, i) => [n, [i % 4 < 2 ? 8 : -4, i % 2 ? 9 : 0, i % 4 < 2 ? 4 : -4]]),
		head: halves((n, i) => [n, [0, i % 2 ? 14 : -4, 0]]), hands: halves((n, i) => [n, i % 2 ? 'strumDown' : 'strumUp', 'neckHold']),
	}, 0.15),
	drums: role({
		pelvis: halves((n, i) => [n, [0, 1.55, 0]]), torso: halves((n, i) => [n, [i % 2 ? 10 : -10, 6, 0]]),
		head: halves((n, i) => [n, [0, i % 2 ? 12 : -2, i % 4 < 2 ? 5 : -5]]), hands: halves((n, i) => [n, i % 2 ? 'drumDown' : 'drumUp', i % 2 ? 'drumUp' : 'drumDown']),
	}, 0.9),
	keys: role({
		pelvis: halves((n, i) => [n, [i % 4 < 2 ? 0.12 : -0.12, 1.95, 0]]), torso: halves((n, i) => [n, [i % 4 < 2 ? 7 : -7, 10, 0]]),
		head: halves((n, i) => [n, [i % 4 < 2 ? 6 : -6, i % 2 ? 10 : 0, 0]]), hands: halves((n, i) => [n, i % 2 ? 'keyDown' : 'keyUp', i % 2 ? 'keyUp' : 'keyDown']),
	}),
};
// [slot, role ('dance' = the player's own dance), x, z, turn (degrees), up, tool]
const GROUP = [[1, 'stand', 2.05, -0.5, -8], [2, 'stand', -2.05, -0.55, 8], [3, 'stand', 2.95, 1.2, -5], [4, 'stand', -2.95, 1.2, 5]];
const BAND = [[1, 'keys', 2.9, 4.4, -18, 1.7, 'organ'], [2, 'drums', -2.9, 4.6, 14, 1.7, 'drums'], [3, 'guitar', 5.6, 0.1, -24, 0, 'guitar'], [4, 'guitar', -5.6, 0.1, 24, 0, 'bass']];
const LINE = [1, 2, 3, 4].map(i => [i, 'dance', 0, i * 2.7 - (i < 3 ? 0.3 : 0), 0]);
export const castAt = (list, f) => list.map(([slot, name, x, z, turn, up = 0, tool]) => ({ slot, pose: name === 'dance' ? poseAt(f) : ROLES[name](f), x, z, turn, up, tool }));

// ---------------------------------------------------------------- camera: one shot a line
// a = way round, degrees (0 = in front of the face, + to the dancer's left); up = degrees above; d = studs away;
// p = the point it looks at (x, y, z of the dancer); roll in degrees. The shot goes from `from` to `from` + `to`.
// by = how the picture gets here from the one before:
//   ['push', x, y]  the last shot runs x of its distance forward (- = back), this one arrives from y farther
//   ['whip', turn]  both swing `turn` degrees sideways, blurred
//   ['window', s]   the next picture opens from the middle during the last s seconds of this one
//   ['rise', s]     the next picture comes up from below
//   ['sides', s]    the next picture closes in from both sides behind the dancer
//   ['cut']
// who = the slot that dances in this shot; cast = the others; face = way round of the set, when it is not the camera's.
const S = (k, set, from, to = {}, by = ['cut'], more = {}) => ({ t: k < 0 ? 0 : sec(k), set, from: { up: 0, roll: 0, ...from }, to: { up: 0, roll: 0, ...from, ...to }, by, who: 0, cast: [], ...more });
export const SHOTS = [
	S(-1, 'sonho', { a: 0, up: 3, d: 3.3, p: [0, 3.35, -1.7] }, { d: 2.9 }),
	S(0, 'sonho', { a: 6, up: 1, d: 8.6, p: [0, 3.35, 0], roll: -4 }, { a: 14, d: 7.7, roll: 3 }, ['push', 0.72, -0.55]),
	S(2, 'noite', { a: -4, up: 1, d: 11.6, p: [1.1, 3.2, 0] }, { a: 0, d: 9.6, p: [0.3, 3.3, 0] }, ['window', 0.3], { cast: [[1, 'hands', 3.3, 0.5, -10]] }),
	S(3, 'noite', { a: 0, d: 4.4, p: [0, 4.2, 0] }, { d: 3.9, roll: 2 }, ['push', 0.4, 0.5]),
	S(4, 'noite', { a: 5, up: 2, d: 2.25, p: [0, 4.62, 0], roll: 10 }, { a: -4, d: 2.05, roll: 13 }, ['push', 0.35, 0.4]),
	S(5, 'aurora', { a: 0, up: -3, d: 3.6, p: [0, 4.35, 0], roll: -4 }, { d: 7.0, p: [0, 3.9, 0], roll: 0 }, ['push', -0.3, -0.35]),
	S(6, 'mostarda', { a: 0, up: 1, d: 8.4, p: [0, 3.35, 0] }, { d: 7.9 }, ['rise', 0.24], { cast: GROUP }),
	S(7, 'mostarda', { a: 3, d: 4.6, p: [0, 4.0, 0] }, { a: 0, d: 4.15, p: [0, 4.1, 0] }, ['push', 0.42, 0.35]),
	S(8, 'creme', { a: 0, up: 9, d: 5.6, p: [0, 3.5, -0.9] }, { d: 5.0, roll: 2 }, ['push', 0.25, -0.3]),
	S(9, 'mostarda', { a: 7, up: 1, d: 5.4, p: [-0.35, 3.85, -0.7] }, { a: 11, d: 4.8, roll: -3 }, ['push', 0.3, 0.3]),
	S(10, 'estudio', { a: -7, up: 7, d: 13.6, p: [0, 3.2, 0], roll: 2 }, { a: 1, d: 12.0, roll: 0 }, ['sides', 0.28], { cast: BAND }),
	S(11, 'estudio', { a: -6, d: 4.1, p: [0, 4.2, -0.3], roll: 2 }, { a: 2, d: 3.6, roll: -3 }, ['push', 0.5, 0.55]),
	S(12, 'ceu', { a: 74, up: -4, d: 11.4, p: [0, 4.2, 2.8] }, { a: 78, d: 10.4 }, ['whip', 38]),
	S(13, 'mar', { a: 54, d: 5.0, p: [0, 4.4, 0.4] }, { a: 62, d: 4.5 }, ['push', 0.42, 0.45]),
	S(14, 'ceu', { a: 96, up: 1, d: 5.6, p: [0, 4.7, 1.6] }, { a: 88, d: 6.6 }, ['whip', 36]),
	S(15, 'anil', { a: -66, up: -7, d: 7.6, p: [0, 4.6, -1.7] }, { a: -58, d: 6.8 }, ['push', -0.25, 0.3]),
	S(16, 'bolo', { a: -46, up: 1, d: 6.8, p: [0.4, 4.0, -0.7] }, { a: -40, d: 6.2 }, ['push', 0.3, -0.25]),
	S(17, 'bolo', { a: -26, d: 3.9, p: [0, 4.15, -0.7], roll: 2 }, { a: -21, d: 3.5, roll: 5 }, ['push', 0.4, 0.45]),
	S(18, 'bolo', { a: 74, up: 1, d: 11.6, p: [0, 3.0, 4.6] }, { a: 70, p: [0, 3.0, 3.0], d: 11.0 }, ['window', 0.24], { cast: LINE, face: 86 }),
	S(19, 'bolo', { a: 46, d: 4.3, p: [0, 4.3, -0.2] }, { a: 38, d: 3.7, roll: 2 }, ['whip', -36]),
	S(20, 'listras', { a: 5, up: 1, d: 7.4, p: [1.3, 3.75, 0] }, { d: 7.1 }, ['window', 0.24]),
	S(20.5, 'listras', { a: 2, up: 1, d: 6.6, p: [1.0, 3.7, 0] }, { d: 6.3 }, ['cut'], { who: 1 }),
	S(21, 'listras', { a: -3, up: 1, d: 6.6, p: [-1.0, 3.7, 0] }, { d: 6.3 }, ['cut'], { who: 2 }),
	S(21.5, 'listras', { a: 4, up: 1, d: 6.8, p: [-0.9, 3.7, 0] }, { d: 6.4 }),
	S(22, 'rosa', { a: 2, up: 1, d: 7.6, p: [-0.2, 3.6, 0] }, { a: 0, d: 7.0 }, ['push', 0.12, 0.3]),
	S(23, 'rosa', { a: 2, d: 4.3, p: [-0.1, 4.25, 0] }, { d: 4.1 }, ['push', 0.42, 0.45]),
	S(23.5, 'rosa', { a: 0, d: 3.9, p: [-0.1, 4.3, 0], roll: -2 }, { d: 3.75 }),
	S(24, 'rosa', { a: -4, d: 4.2, p: [-0.1, 4.25, 0], roll: 2 }, { d: 4.0 }, ['cut'], { who: 3 }),
	S(24.5, 'rosa', { a: 2, d: 3.8, p: [-0.1, 4.3, 0], roll: -2 }, { d: 3.6 }),
	S(25, 'amarelo', { a: 3, up: 1, d: 4.6, p: [-0.2, 4.2, 0], roll: 2 }, { a: 0, d: 4.2, roll: 0 }, ['push', 0.1, 0.35]),
	S(26, 'sonho', { a: 0, d: 7.0, p: [0, 3.8, 0] }, { up: 3, d: 3.3, p: [0, 3.35, -1.7] }, ['push', -0.3, 0.4], { ease: true }),
];
export const FOV = 40;
const mix = (x, y, s) => x + (y - x) * s;
const smooth = s => { const k = Math.min(1, Math.max(0, s)); return k * k * (3 - 2 * k); };
const settle = s => 1 - (1 - Math.min(1, Math.max(0, s))) ** 3;
const IN = 0.26, OUT = 0.13; // seconds a push or a whip takes to arrive and to leave
export function shotAt(t) {
	let i = SHOTS.length - 1;
	while (i > 0 && SHOTS[i].t > t + 1e-6) i--;
	return i;
}
// where shot i puts the camera at t: { a, up, d, p, roll, pan } (pan = degrees it is turned off its point, sideways)
export function placeAt(i, t) {
	const s = SHOTS[i], next = SHOTS[i + 1], till = next?.t ?? LENGTH / FPS, w = Math.min(1, Math.max(0, (t - s.t) / (till - s.t))), k = s.ease ? smooth(w) : w;
	const c = { pan: 0 };
	for (const q of ['a', 'up', 'd', 'roll']) c[q] = mix(s.from[q], s.to[q], k);
	c.p = s.from.p.map((v, j) => mix(v, s.to.p[j], k));
	const inn = 1 - settle((t - s.t) / IN), out = Math.min(1, Math.max(0, 1 - (till - t) / OUT)) ** 2;
	if (s.by[0] === 'push') c.d *= 1 + s.by[2] * inn;
	if (s.by[0] === 'whip') c.pan -= s.by[1] * inn;
	if (next?.by[0] === 'push') c.d *= 1 - next.by[1] * out;
	if (next?.by[0] === 'whip') c.pan += next.by[1] * out;
	return c;
}
// what the screen shows at t: { shot, blur, next } - blur: { zoom, pan }, how much the picture moves in a thirtieth of a
// second; next: { shot, kind, w }: the picture on its way in, w from 0 to 1
export function pictureAt(t) {
	const shot = shotAt(t), next = SHOTS[shot + 1], c = placeAt(shot, t);
	const e = placeAt(shot, Math.max(SHOTS[shot].t, t - 1 / 60)), g = placeAt(shot, Math.min((next?.t ?? LENGTH / FPS) - 1e-4, t + 1 / 60));
	const out = { shot, blur: { zoom: g.d / e.d - 1, pan: g.pan - e.pan }, next: null };
	if (Math.abs(out.blur.zoom) < 0.02) out.blur.zoom = 0;
	const long = next && ['window', 'rise', 'sides'].includes(next.by[0]) ? next.by[1] : 0;
	if (long && t > next.t - long) out.next = { shot: shot + 1, kind: next.by[0], w: smooth((t - next.t + long) / long) };
	return out;
}

// ---------------------------------------------------------------- what is in the hands: [name, arm, from, to, kind] in seconds
const CUT = [23, 23.5, 24, 24.5, 25].map(k => sec(k));
export const PROPS = [
	['bass', 'Torso', sec(10, -0.8), sec(11, -0.9)], ['mic', 'RightArm', sec(11, -0.9), sec(12, -0.8)],
	['berry', 'RightArm', sec(20, -0.6), sec(20.5)], ['berry', 'LeftArm', sec(20.5), sec(21.5)], ['berry', 'RightArm', sec(21.5), sec(22, -0.6)], ['berry', 'LeftArm', sec(22, -0.6), sec(23, -0.4)],
	['star', 'LeftArm', sec(23, -0.4), CUT[1], 0], ['star', 'LeftArm', CUT[1], CUT[2], 1], ['star', 'LeftArm', CUT[2], CUT[3], 2], ['star', 'LeftArm', CUT[3], CUT[4], 1], ['star', 'LeftArm', CUT[4], sec(26, 0.8), 0],
];
export const propsAt = t => PROPS.filter(p => t >= p[2] && t < p[3]);
// The cloth: held by the two hands behind the head, blowing back; let go it folds up and leaves.
// { hold, grow, away, far }: hold = still in the hands; grow 0..1; away = seconds since it left; far = seconds of the last
// look at it, off in front of the face (-1 before that)
const TAKE = sec(12, -1.4), GO = sec(14, 2.4), GONE = sec(16, -0.4);
export function clothAt(t) {
	if (t < TAKE || t > GONE) return null;
	return { hold: 1 - smooth((t - GO) / 0.12), grow: smooth((t - TAKE) / 0.26), away: Math.max(0, t - GO), far: t < sec(15) ? -1 : t - sec(15) };
}
export const CLOTH = [28, 14]; // cells along and across
// a point of it: u along (0 = at the hands), v across (0 = right hand, 1 = left hand); hands = the two points
export function clothPoint({ hold, grow, away, far }, u, v, t, [r, l]) {
	if (far >= 0) {
		const x = u - 0.5, y = v - 0.5, s = 0.72 - far * 0.35, flap = Math.sin(t * 15 + u * 4) * 0.45 * Math.abs(x) * 2;
		return [Math.sin(t * 4) * 0.25 + y * 0.5 * s, 5.75 + far * 2.1 + Math.sin(t * 6) * 0.12 + (flap + x * 0.5 - y * 0.7) * s, -3.9 - far * 2.6 + (x * 1.7 + y * 0.4) * s];
	}
	const long = 12.5 * grow * mix(0.55, 1, hold), tall = (0.5 + 3.4 * Math.sqrt(u) * (1 - 0.25 * u)) * grow, side = r.map((x, i) => mix(x, l[i], v));
	const wave = Math.sin(u * 7 - t * 11 + v * 1.4) * 0.85 * u + Math.sin(u * 15 - t * 17 + v * 3) * 0.24 * u;
	const fold = (Math.sin(v * 15 + u * 5 - t * 6) * 0.34 + Math.sin(v * 26 - u * 9) * 0.1) * Math.min(1, u * 3);
	const gone = away * 15;
	return [side[0] * (1 - 0.8 * u) + wave * 0.8 + fold + (v - 0.5) * u * 0.8, side[1] + (0.5 - v) * tall + u * u * 2.2 * grow + wave * 0.55 + away * 5, side[2] + 0.35 + u * long + gone];
}

// ---------------------------------------------------------------- hearts, dots and sparkles
// [kind, x, y, z, size, turn (degrees), colour, length]: x across, y up, z toward the camera, seen from the shot's own
// side. A dash is `length` long and `size` thick; the rest have no length.
export const PINK = ['#b43a97', '#c65aa9', '#a02c84', '#d98cc0'];
const curve = a => [Math.sin(a) ** 3, (13 * Math.cos(a) - 5 * Math.cos(2 * a) - 2 * Math.cos(3 * a) - Math.cos(4 * a)) / 16];
const rnd = i => { const s = Math.sin(i * 127.1 + 11.7) * 43758.5453; return s - Math.floor(s); };
const RING = 40;
export function fxAt(t) {
	const out = [], T = LENGTH / FPS, first = sec(0);
	// drawn round the hands at the end of a turn and whole at the start of the next
	const draw = t > T - 0.36 ? smooth((t - T + 0.36) / 0.3) : t < first ? 1 : 0;
	for (let i = 0; i < RING * draw; i++) {
		const a = (i / RING) * Math.PI * 2, c = (i + 1) / RING * Math.PI * 2, [x, y] = curve(a), [x2, y2] = curve(c), R = 1.02, turn = (Math.atan2(y2 - y, x2 - x) * 180) / Math.PI, long = Math.hypot(x2 - x, y2 - y) * R;
		out.push(['dash', ((x + x2) / 2) * R, 3.45 + ((y + y2) / 2) * R, 2.7, 0.17, turn, PINK[0], long + 0.09]);
		out.push(['dash', ((x + x2) / 2) * R, 3.45 + ((y + y2) / 2) * R, 2.72, 0.055, turn, PINK[3], long + 0.03]);
	}
	// then it opens: a chain of hearts round the body that keeps growing until it leaves the picture, and one more behind it
	const s = t - first;
	if (s > 0 && t < sec(2)) for (const [late, count, size, z] of [[0, 30, 0.95, -1.2], [0.3, 26, 0.7, -2.2], [0.58, 24, 0.6, -3]]) {
		const w = s - late;
		if (w <= 0) continue;
		const R = mix(0.7, 2.75, settle(w / 0.3)) + Math.max(0, w - 0.16) * 3.1, near = Math.min(1, w / 0.12);
		for (let i = 0; i < count; i++) {
			const a = ((i + 0.5) / count) * Math.PI * 2, [x, y] = curve(a);
			out.push(['heart', x * R, 3.35 + y * R, z - (i % 2) * 0.05, size * near * mix(1, 1.25, Math.min(1, w)) * (i % 2 ? 1 : 0.86), -x * 16, PINK[late ? 1 + ((i + count) % 3) : i % 3 === 0 ? 2 : i % 3 - 1]]);
		}
	}
	// loose hearts and sparkles while it is open
	if (t > 0.4 && t < sec(2)) for (let i = 0; i < 26; i++) {
		const s = (t - 0.4 - rnd(i) * 0.25) / 0.95;
		if (s <= 0 || s >= 1) continue;
		const big = Math.sin(Math.min(1, s * 1.25) * Math.PI * 0.8);
		const side = i % 2 ? 1 : -1, x = side * (1.7 + rnd(i + 40) * 4.2), y = 1.2 + rnd(i + 80) * 4.6 + s * 0.9;
		if (i < 14) out.push(['heart', x, y, -0.6 - rnd(i + 9) * 1.6, (0.34 + rnd(i + 3) * 0.4) * big, side * 12 + s * 10, PINK[i % 4]]);
		else out.push(['spark', x * 0.9, y, -0.4, (0.8 + rnd(i) * 1.1) * Math.sin(s * Math.PI), 0, '#ffffff']);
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
