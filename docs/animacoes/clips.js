// Heróis vs Variantes — R6 clips.
//
// R6 has no elbow and no knee. The trick the good R6 animators use: the arm block is read as the
// FOREARM and the leg block as the SHIN. A limb turns about its joint and also slides a short way
// out of its socket (arms up to 1 stud, legs up to 1.5, mostly riding up into the torso), so the
// upper arm / thigh is implied and the block reads as the part below the elbow / knee.
//
// A pose is { Part: entry }. Entry: named angles in degrees, in the parent's space
//   Torso: lean (forward +), twist (left +), tilt (right +)     Head: nod (down +), turn, tilt
//   limbs: raise (forward/up +), spread (out +), swing (across the front +), twist
// pos = { forward, up, right } in studs (torso: against the root; limbs: the slide out of the
// socket). Legs with space: "root" hang from a pelvis that turns 35% with the chest; ground: true
// slides them up/down so the sole is on the floor.
//
// Frames are 60 fps. Locomotion (idle, walk, run, jump, fall) and the combat kit (guard, jab,
// cross, hook, uppercut, kick, dashes, block, hits) are the measured clips of the
// "ultimate-r6-animation-design" skill; the rest are new for this game, in the same grammar.

export const merge = (a = {}, b = {}) => {
	const o = {};
	for (const k of new Set([...Object.keys(a), ...Object.keys(b)])) {
		const x = a[k], y = b[k];
		if (!y) o[k] = x;
		else if (!x) o[k] = y;
		else o[k] = { ...x, ...y, pos: { ...(x.pos || {}), ...(y.pos || {}) } };
	}
	return o;
};
const leg = a => ({ ...a, space: 'root', ground: true });
const SWAP = { RightArm: 'LeftArm', LeftArm: 'RightArm', RightLeg: 'LeftLeg', LeftLeg: 'RightLeg' };
export const mirror = pose => {
	const o = {};
	for (const [k, e] of Object.entries(pose)) {
		const c = { ...e };
		if (c.pos) c.pos = { ...c.pos, right: c.pos.right ? -c.pos.right : 0 };
		if (k === 'Torso' || k === 'Head') for (const n of ['twist', 'turn', 'tilt']) if (c[n]) c[n] = -c[n];
		o[SWAP[k] || k] = c;
	}
	return o;
};

function clip(id, group, name, info, opts = {}) {
	const c = { id, group, name, info, loop: !!opts.loop, air: opts.air || 0, keys: [], leads: {}, hit: null, old: opts.old, tip: opts.tip || '' };
	c.key = (f, pose, ease = 'sineInOut') => (c.keys.push({ f, pose, ease }), c);
	c.lead = (part, n) => (c.leads[part] = n, c);
	return c;
}
const done = c => {
	c.keys.sort((a, b) => a.f - b.f);
	c.len = c.keys[c.keys.length - 1].f;
	return c;
};

// ---------------------------------------------------------------- locomotion (measured)
function cycle(c, table, total) {
	const half = total / 2;
	for (const [f, pose] of Object.entries(table)) {
		c.key(+f, pose, 'linear');
		c.key(+f + half, mirror(pose), 'linear');
	}
	c.key(total, table[0], 'linear');
	return done(c);
}
function keysOf(c, table, ease = 'linear', extra = {}) {
	for (const [f, pose] of Object.entries(table)) c.key(+f, merge(pose, extra), ease);
	return done(c);
}

// ---------------------------------------------------------------- combat kit (measured)
export const G = {
	Torso: { twist: -25, lean: 10, pos: { up: -0.35 } },
	Head: { nod: -2, turn: 12 },
	LeftArm: { raise: 138, swing: 32, pos: { forward: 0.2 } },
	RightArm: { raise: 150, swing: 62, pos: { forward: 0.15, right: -0.1 } },
	LeftLeg: leg({ raise: 14, spread: 4, twist: -10 }),
	RightLeg: leg({ raise: -16, spread: 6, twist: -25 }),
};

export function build(loco) {
	const L = [];
	const add = c => (L.push(c), c);

	// ===== Locomoção
	add(keysOf(clip('parado', 'Andar', 'Parado', 'Respira, o peso troca de perna. Braços soltos mas não grudados no corpo.', { loop: true, old: 'idle' }), { ...loco.IDLE, 113: loco.IDLE[0] }, 'sineInOut'));
	add(cycle(clip('andar', 'Andar', 'Andar', 'O braço que vai para a frente desce meio stud: o ombro fica no meio do tronco e o bloco vira antebraço. A perna de trás sobe para dentro do quadril e dobra como canela.', { loop: true, old: 'walk', tip: 'Braço: 24° + desliza 0,25 para a frente e 0,28 para baixo' }), loco.WALK, 50));
	add(cycle(clip('correr', 'Andar', 'Correr', 'Corrida inclinada, braços curtos e dobrados: o bloco gira pouco e escorrega bastante, por isso parece cotovelo. A perna de trás passa da horizontal com o topo ainda embaixo do corpo.', { loop: true, old: 'run' }), loco.RUN, 38));
	add(keysOf(clip('pulo', 'Andar', 'Pulo', 'Agacha, empurra e recolhe as pernas: as canelas sobem para dentro do quadril em vez de girar inteiras.', { air: 0.6, old: [[0, 'Jump'], [26, 'Jump']] }), loco.JUMP));
	add(keysOf(clip('queda', 'Andar', 'Queda', 'Pernas pedalando no ar, braços abertos se equilibrando.', { loop: true, air: 1.2, old: [[0, 'Fall'], [81, 'Fall']] }), loco.FALL));

	// ===== Combate
	const guard = clip('guarda', 'Combate', 'Guarda', 'Punhos no queixo: o braço gira 138–150° e o bloco fica como antebraço na frente do rosto, ombro deslizado 0,2 para a frente.', { loop: true, old: [[0, 'Stance'], [80, 'Stance']] });
	guard.key(0, G).key(40, merge(G, { Torso: { lean: 12, pos: { up: -0.42 } }, LeftArm: { raise: 135, pos: { forward: 0.24 } }, RightArm: { raise: 147 } })).key(80, G);
	add(done(guard));

	{
		const c = clip('soco1', 'Combate', 'M1 · Soco 1 (jab)', 'Jab com o braço da frente: o tronco gira 50°, o corpo avança e o ombro é jogado 0,75 stud na direção do soco.', { old: [[0, 'Stance'], [7, 'Jab1Wind'], [10, 'Jab1'], [18, 'Jab1'], [30, 'Stance']] });
		c.key(0, G, 'snap');
		const chamber = merge(G, { Torso: { twist: -12, lean: 4, pos: { up: -0.5, forward: -0.25 } }, LeftArm: { raise: 120, swing: 40, pos: { forward: -0.15, up: -0.05 } }, Head: { nod: 10, turn: 8 } });
		c.key(4, chamber);
		c.key(7, merge(chamber, { Torso: { twist: -9, lean: 2, pos: { up: -0.53, forward: -0.3 } }, LeftArm: { pos: { forward: -0.2 } } }), 'snap');
		const contact = merge(G, {
			Torso: { twist: -50, lean: 22, pos: { up: -0.42, forward: 0.55 } }, Head: { nod: 4, turn: 26 },
			LeftArm: { raise: 134, swing: -32, pos: { forward: 0.75 } }, RightArm: { raise: 158, swing: 70, pos: { forward: 0.1, right: -0.15 } },
			LeftLeg: leg({ raise: 24, spread: 4, twist: -12 }), RightLeg: leg({ raise: -28, spread: 6, twist: -40, pos: { forward: -0.25 } }),
		});
		c.key(10, contact, { settle: 0.12 });
		c.key(18, merge(contact, { Torso: { twist: -53, lean: 24, pos: { up: -0.44, forward: 0.6 } }, LeftArm: { pos: { forward: 0.82 } } }), 'snap');
		c.key(24, merge(G, { Torso: { twist: -30, lean: 12 } }), { settle: 0.1 });
		c.key(30, G);
		c.lead('Torso', 1).lead('Head', -2);
		c.hit = 10;
		add(done(c));
	}
	{
		const c = clip('soco2', 'Combate', 'M1 · Soco 2 (direto)', 'Direto com o braço de trás: o quadril e o tronco giram 60° para o outro lado, a perna de trás empurra e o ombro desliza 0,85.', { old: [[0, 'Stance'], [7, 'Jab2Wind'], [11, 'Jab2'], [19, 'Jab2'], [32, 'Stance']] });
		c.key(0, G, 'quadOut');
		const chamber = merge(G, { Torso: { twist: -42, lean: 8, pos: { up: -0.48, forward: -0.15 } }, RightArm: { raise: 128, swing: 66, pos: { forward: -0.2 } }, Head: { nod: 9, turn: 18 } });
		c.key(4, chamber);
		c.key(7, merge(chamber, { Torso: { twist: -45, pos: { up: -0.5, forward: -0.18 } } }), 'snap');
		const contact = merge(G, {
			Torso: { twist: 60, lean: 22, pos: { up: -0.45, forward: 0.6 } }, Head: { nod: 4, turn: -24 },
			RightArm: { raise: 134, swing: -30, pos: { forward: 0.85 } }, LeftArm: { raise: 150, swing: 60, pos: { forward: 0.05, right: 0.15 } },
			LeftLeg: leg({ raise: 24, spread: 6, twist: 10 }), RightLeg: leg({ raise: -30, spread: 8, twist: 40, pos: { forward: -0.3 } }),
		});
		c.key(11, contact, { settle: 0.12 });
		c.key(19, merge(contact, { Torso: { twist: 63, lean: 24, pos: { forward: 0.65 } }, RightArm: { pos: { forward: 0.9 } } }), { recover: 0.1 });
		c.key(32, G);
		c.lead('Torso', 1).lead('LeftArm', -1).lead('Head', -2);
		c.hit = 11;
		add(done(c));
	}
	{
		const c = clip('soco3', 'Combate', 'M1 · Soco 3 (gancho)', 'Gancho: o braço abre de lado (spread 100) e varre o arco na altura do queixo, com o ombro deslizando para dentro do golpe.', { old: [[0, 'Stance'], [8, 'Hook3Wind'], [12, 'Hook3'], [19, 'Hook3'], [32, 'Stance']] });
		c.key(0, G);
		const chamber = merge(G, { Torso: { twist: 5, lean: 10, pos: { up: -0.5, forward: -0.1 } }, LeftArm: { raise: 30, spread: 80, swing: 5, pos: { right: -0.25 } }, Head: { nod: 8, turn: 0 } });
		c.key(5, chamber);
		c.key(8, merge(chamber, { Torso: { twist: 9 } }), 'snap');
		const contact = merge(G, {
			Torso: { twist: -50, lean: 16, pos: { up: -0.45, forward: 0.4 } }, Head: { nod: 4, turn: 24 },
			LeftArm: { raise: 15, spread: 100, swing: 52, pos: { forward: 0.55, right: 0.2 } },
			LeftLeg: leg({ raise: 18, spread: 6, twist: -30 }), RightLeg: leg({ raise: -22, spread: 8, twist: -35 }),
		});
		c.key(12, contact, { settle: 0.1 });
		c.key(19, merge(contact, { Torso: { twist: -60, lean: 17 }, LeftArm: { swing: 72 } }), { recover: 0.1 });
		c.key(32, G);
		c.lead('Torso', 1).lead('RightArm', -1).lead('Head', -2);
		c.hit = 12;
		add(done(c));
	}
	{
		const c = clip('chute', 'Combate', 'M1 · Final: chute', 'A perna sobe com o giro do quadril e estala: o bloco é a canela, a coxa fica implícita porque a perna desliza 0,6 para fora do quadril.', { old: [[0, 'Stance'], [6, 'KickWind'], [12, 'Kick'], [20, 'Kick'], [40, 'Stance']] });
		c.key(0, G);
		c.key(6, merge(G, { Torso: { twist: -12, lean: -6, pos: { up: -0.25 } }, RightLeg: { raise: 70, spread: 4, ground: false, space: '', pos: { up: 0.3 } }, LeftArm: { raise: 145, swing: 30 } }), 'snap');
		const contact = merge(G, {
			Torso: { twist: 6, lean: -22, pos: { up: -0.15, forward: 0.25 } }, Head: { nod: 14, turn: 4 },
			RightLeg: { raise: 100, spread: 2, twist: 6, ground: false, space: '', pos: { forward: 0.6, up: 0.1 } },
			LeftArm: { raise: -30, spread: 22, pos: { forward: -0.2 } }, RightArm: { raise: 150, swing: 55 },
			LeftLeg: leg({ raise: 4, spread: 6, twist: -10 }),
		});
		c.key(12, contact, { settle: 0.1 });
		c.key(20, merge(contact, { Torso: { lean: -24 }, RightLeg: { raise: 102 } }), 'quadInOut');
		c.key(28, merge(G, { RightLeg: { raise: 45, spread: 6, ground: false, space: '', pos: { up: 0.25 } }, Torso: { lean: 4, twist: -16, pos: { up: -0.3 } } }), { recover: 0.08 });
		c.key(34, merge(G, { RightLeg: leg({ raise: -10, spread: 6, twist: -20 }), Torso: { lean: 4, twist: -20, pos: { up: -0.2 } } }));
		c.key(40, G);
		c.lead('Torso', 1).lead('LeftArm', -2).lead('Head', -2);
		c.hit = 12;
		add(done(c));
	}
	{
		const c = clip('gancho', 'Combate', 'M1 · Final: gancho para cima', 'Agacha fundo (a perna da frente sobe para dentro do tronco), depois explode para cima: o braço sobe como antebraço e o ombro desliza 0,55 para a frente e 0,35 para cima.', { old: [[0, 'Stance'], [9, 'UppercutWind'], [13, 'Uppercut'], [21, 'Uppercut'], [38, 'Stance']] });
		c.key(0, G);
		const chamber = merge(G, {
			Torso: { twist: -35, lean: 28, pos: { up: -0.9, forward: 0.1 } }, RightArm: { raise: 20, spread: 10, pos: { up: -0.25 } }, Head: { nod: 14, turn: 14 },
			LeftLeg: leg({ raise: 30, spread: 4, twist: -10 }), RightLeg: leg({ raise: -52, spread: 6, twist: -25 }),
		});
		c.key(6, chamber);
		c.key(9, merge(chamber, { Torso: { twist: -38, lean: 30, pos: { up: -0.95 } } }), 'snap');
		const contact = merge(G, {
			Torso: { twist: 40, lean: -8, pos: { up: -0.05, forward: 0.45 } }, Head: { nod: -6, turn: -14 },
			RightArm: { raise: 142, swing: 12, pos: { forward: 0.55, up: 0.35 } }, LeftArm: { raise: 145, swing: 55, pos: { forward: 0.05 } },
			LeftLeg: leg({ raise: 18, spread: 6 }), RightLeg: leg({ raise: -24, spread: 8, twist: 28, pos: { forward: -0.2 } }),
		});
		c.key(13, contact, { settle: 0.12 });
		c.key(21, merge(contact, { Torso: { twist: 43, lean: -10, pos: { up: 0 } }, RightArm: { raise: 146, pos: { up: 0.42 } } }), { recover: 0.12 });
		c.key(38, G);
		c.lead('Torso', 1).lead('LeftArm', -1).lead('Head', -2);
		c.hit = 13;
		add(done(c));
	}
	{
		const c = clip('martelo', 'Combate', 'M1 · Final: martelo', 'Novo. As duas mãos sobem juntas por cima da cabeça, ficam um instante lá e descem com tudo: o tronco dobra 38°, os antebraços batem na frente do peito e a perna da frente absorve.', { old: [[0, 'Stance'], [10, 'SlamWind'], [15, 'Slam'], [24, 'Slam'], [42, 'Stance']] });
		c.key(0, G);
		const up = {
			Torso: { twist: -4, lean: -14, pos: { up: -0.15, forward: -0.25 } }, Head: { nod: -14, turn: 4 },
			RightArm: { raise: 168, swing: 24, pos: { up: 0.45, forward: -0.15, right: -0.1 } },
			LeftArm: { raise: 168, swing: 24, pos: { up: 0.45, forward: -0.15, right: 0.1 } },
			LeftLeg: leg({ raise: 16, spread: 4 }), RightLeg: leg({ raise: -20, spread: 5 }),
		};
		c.key(8, up);
		c.key(11, merge(up, { Torso: { lean: -17 }, RightArm: { raise: 172 }, LeftArm: { raise: 172 } }), 'quadIn');
		const hit = {
			Torso: { twist: 0, lean: 38, pos: { up: -0.95, forward: 0.55 } }, Head: { nod: -20, turn: 0 },
			RightArm: { raise: 66, swing: 26, pos: { forward: 0.65, up: -0.55, right: -0.1 } },
			LeftArm: { raise: 66, swing: 26, pos: { forward: 0.65, up: -0.55, right: 0.1 } },
			LeftLeg: leg({ raise: 30, spread: 4 }), RightLeg: leg({ raise: -46, spread: 6, pos: { forward: -0.2 } }),
		};
		c.key(15, hit, { settle: 0.12 });
		c.key(24, merge(hit, { Torso: { lean: 40, pos: { up: -1.0 } }, RightArm: { raise: 62 }, LeftArm: { raise: 62 } }), { recover: 0.1 });
		c.key(42, G);
		c.lead('Torso', 1).lead('Head', -2);
		c.hit = 15;
		add(done(c));
	}

	// ===== Defesa e reações
	{
		const c = clip('bloquear', 'Defesa', 'Bloquear', 'Antebraços cruzados na frente do rosto: os dois braços giram 160° e deslizam para a frente e para cima; os olhos aparecem por cima.', { loop: true, old: [[0, 'Block'], [60, 'Block']] });
		const hold = merge(G, {
			Torso: { twist: -10, lean: 16, pos: { up: -0.45 } }, Head: { nod: -6, turn: 6 },
			LeftArm: { raise: 160, swing: 70, pos: { forward: 0.35, up: 0.1 } }, RightArm: { raise: 165, swing: 75, pos: { forward: 0.3, up: 0.15 } },
			LeftLeg: leg({ raise: 16, spread: 4, twist: -10 }), RightLeg: leg({ raise: -40, spread: 6, twist: -15 }),
		});
		c.key(0, hold).key(30, merge(hold, { Torso: { lean: 17.5, pos: { up: -0.5 } } })).key(60, hold);
		add(done(c));
	}
	{
		const c = clip('golpeado', 'Defesa', 'Levou um soco', 'A cabeça vai primeiro, o tronco recua e os braços abrem soltos.', { old: [[0, 'Stance'], [3, 'Hurt'], [16, 'Hurt'], [24, 'Stance']] });
		const struck = merge(G, {
			Torso: { twist: -10, lean: -14, pos: { up: -0.35, forward: -0.35 } }, Head: { nod: -26, turn: 12 },
			LeftArm: { raise: 40, spread: 26, pos: { forward: -0.25 } }, RightArm: { raise: 30, spread: 32, pos: { forward: -0.25 } },
		});
		c.key(0, struck, 'quadOut');
		c.key(4, merge(struck, { Torso: { twist: -8, lean: -18, pos: { forward: -0.42 } }, Head: { nod: -32 } }));
		c.key(9, merge(struck, { Torso: { twist: -12, lean: -10, pos: { forward: -0.3 } }, Head: { nod: -14, turn: 8 } }), { recover: 0.1 });
		c.key(24, G);
		c.lead('Head', 1);
		add(done(c));
	}
	{
		const c = clip('golpe_forte', 'Defesa', 'Levou golpe forte', 'Jogado para trás, depois recupera o peso caindo para a frente na perna da frente.', { old: [[0, 'Stance'], [3, 'Hurt'], [30, 'Hurt'], [40, 'Stance']] });
		const struck = merge(G, {
			Torso: { twist: 12, lean: -30, pos: { up: -0.5, forward: -0.8 } }, Head: { nod: -36, turn: -12 },
			LeftArm: { raise: 75, spread: 45, pos: { forward: -0.4, up: 0.2 } }, RightArm: { raise: 60, spread: 50, pos: { forward: -0.4, up: 0.2 } },
			LeftLeg: leg({ raise: 36, spread: 8 }),
		});
		c.key(0, struck, 'quadOut');
		c.key(6, merge(struck, { Torso: { twist: 14, lean: -34, pos: { up: -0.55, forward: -0.9 } }, Head: { nod: -40 } }), 'quadInOut');
		c.key(16, merge(G, { Torso: { twist: -12, lean: 26, pos: { up: -0.65, forward: 0.15 } }, Head: { nod: 20 }, LeftLeg: { raise: 18 }, RightLeg: { raise: -48 } }), { recover: 0.12 });
		c.key(40, G);
		c.lead('Head', 2).lead('LeftArm', -2).lead('RightArm', -3);
		add(done(c));
	}
	{
		const c = clip('guarda_quebrada', 'Defesa', 'Guarda quebrada', 'Novo. Os antebraços são arrancados para cima e para fora, o corpo cambaleia para trás e fica tonto (balança de lado) antes de voltar.', { old: [[0, 'Block'], [4, 'GuardBroken'], [56, 'GuardBroken'], [70, 'Stance']] });
		const blockPose = merge(G, { Torso: { twist: -10, lean: 16, pos: { up: -0.45 } }, LeftArm: { raise: 160, swing: 70, pos: { forward: 0.35, up: 0.1 } }, RightArm: { raise: 165, swing: 75, pos: { forward: 0.3, up: 0.15 } } });
		c.key(0, blockPose, 'quadOut');
		const open = {
			Torso: { twist: 6, lean: -26, pos: { up: -0.35, forward: -0.55 } }, Head: { nod: -30, turn: -6 },
			RightArm: { raise: 150, spread: 42, swing: -12, pos: { up: 0.35, forward: -0.3 } },
			LeftArm: { raise: 140, spread: 48, swing: -12, pos: { up: 0.3, forward: -0.3 } },
			LeftLeg: leg({ raise: 30, spread: 6 }), RightLeg: leg({ raise: -22, spread: 7 }),
		};
		c.key(5, open, { settle: 0.12 });
		const dizzy = {
			Torso: { twist: 2, lean: 6, tilt: 8, pos: { up: -0.55, forward: 0 } }, Head: { nod: 18, tilt: -10 },
			RightArm: { raise: 20, spread: 22, pos: { forward: 0.15, up: -0.3 } }, LeftArm: { raise: 14, spread: 26, pos: { forward: 0.1, up: -0.25 } },
			LeftLeg: leg({ raise: 12, spread: 6 }), RightLeg: leg({ raise: -14, spread: 7 }),
		};
		c.key(18, dizzy);
		c.key(34, merge(dizzy, { Torso: { tilt: -8 }, Head: { tilt: 10, nod: 14 } }));
		c.key(50, merge(dizzy, { Torso: { tilt: 5 }, Head: { tilt: -6 } }), { recover: 0.1 });
		c.key(70, G);
		c.lead('Head', 2).lead('LeftArm', -2).lead('RightArm', -3);
		add(done(c));
	}
	{
		const c = clip('nocaute', 'Defesa', 'Arremessado (no ar)', 'Novo. Voando para trás depois de um finalizador: tronco jogado para trás, braços largados, uma canela dobrada (a perna sobe 0,6 para dentro do quadril).', { loop: true, air: 1.5, old: [[0, 'Knocked'], [60, 'Knocked']] });
		const a = {
			Torso: { lean: -42, twist: 8, pos: { forward: -0.4 } }, Head: { nod: -26, turn: 10 },
			RightArm: { raise: 95, spread: 50, pos: { forward: -0.35, up: 0.3 } }, LeftArm: { raise: 70, spread: 60, pos: { forward: -0.3, up: 0.25 } },
			RightLeg: { raise: 64, spread: 6, pos: { up: 0.6, forward: 0.3 } }, LeftLeg: { raise: 22, spread: 4, pos: { up: 0.25 } },
		};
		c.key(0, a).key(30, merge(a, { Torso: { twist: -4, lean: -48 }, RightArm: { raise: 110, spread: 44 }, LeftArm: { raise: 82 }, RightLeg: { raise: 52 }, LeftLeg: { raise: 34, pos: { up: 0.45 } } })).key(60, a);
		add(done(c));
	}

	// ===== Dashes (measured)
	// dashes are gameplay-timed bursts (0.2 s): faster turns allowed, never more than 2.5x longer
	const dashStart = (c, crouch = {}) => {
		c.maxTurn = 20;
		c.maxGrow = 3;
		c.key(0, G, 'quadIn');
		c.key(3, merge(G, merge({ Torso: { lean: 16, twist: -16, pos: { up: -0.6 } }, LeftArm: { raise: 70, swing: 15, pos: { forward: 0.05 } }, RightArm: { raise: 80, swing: 30 } }, crouch)), 'snap');
	};
	{
		const c = clip('dash_frente', 'Dash', 'Dash para a frente', 'Corpo jogado 45° para a frente, braços para trás deslizando 0,5 (parecem dobrados), perna de trás esticada.', { old: [[0, 'Stance'], [6, 'DashF'], [14, 'DashF'], [26, 'Stance']] });
		dashStart(c);
		const launch = {
			Torso: { lean: 45, twist: -6, pos: { up: -0.7, forward: 0.6 } }, Head: { nod: -28 },
			RightArm: { raise: -60, spread: 18, pos: { forward: -0.5, up: 0.05 } }, LeftArm: { raise: -52, spread: 20, pos: { forward: -0.45, up: 0.05 } },
			LeftLeg: leg({ raise: 40, spread: 4 }), RightLeg: leg({ raise: -50, spread: 6, pos: { forward: -0.3 } }),
		};
		c.key(6, launch);
		c.key(14, merge(launch, { Torso: { lean: 40, twist: -8, pos: { up: -0.62, forward: 0.5 } }, LeftLeg: { raise: 32 }, RightArm: { raise: -66 }, LeftArm: { raise: -58 } }), { recover: 0.12 });
		c.key(26, G);
		c.lead('Torso', 1).lead('RightArm', -2).lead('LeftArm', -2).lead('Head', -1);
		add(done(c));
	}
	{
		const c = clip('dash_tras', 'Dash', 'Dash para trás', 'Recua e cai num joelho: uma mão toca o chão, a outra é jogada para trás.', { old: [[0, 'Stance'], [6, 'DashB'], [26, 'DashB'], [40, 'Stance']] });
		dashStart(c, { Torso: { lean: 10 } });
		c.key(6, {
			Torso: { lean: 14, twist: -18, pos: { up: -0.55, forward: 0.1 } }, Head: { nod: 8 },
			LeftArm: { raise: 55, spread: 15, pos: { forward: 0.3 } }, RightArm: { raise: 45, spread: 20, pos: { forward: 0.25 } },
			LeftLeg: leg({ raise: 26, spread: 8 }), RightLeg: leg({ raise: -30, spread: 10 }),
		});
		const kneel = {
			Torso: { lean: 30, twist: -15, pos: { up: -1.15, forward: 0.1 } }, Head: { nod: -10, turn: 10 },
			LeftArm: { raise: 18, spread: 18, swing: 8, pos: { forward: 0.15, up: -0.55 } }, RightArm: { raise: -55, spread: 25, pos: { forward: -0.4, up: -0.1 } },
			LeftLeg: leg({ raise: 50, spread: 6, twist: -10 }), RightLeg: leg({ raise: -62, spread: 8, twist: -20 }),
		};
		c.key(16, kneel, { settle: 0.1 });
		c.key(26, merge(kneel, { Torso: { lean: 32, pos: { up: -1.18 } }, LeftArm: { raise: 15 } }), { recover: 0.12 });
		c.key(40, G);
		c.lead('Torso', 1).lead('RightArm', -2).lead('LeftArm', -2).lead('Head', -1);
		add(done(c));
	}
	for (const [id, name, side, old] of [['dash_esq', 'Dash para a esquerda', -1, 'DashL'], ['dash_dir', 'Dash para a direita', 1, 'DashR']]) {
		const c = clip(id, 'Dash', name, 'O corpo inclina para o lado do dash, a perna da frente abre, os braços ficam para trás.', { old: [[0, 'Stance'], [6, old], [14, old], [26, 'Stance']] });
		dashStart(c);
		const lead = side > 0 ? 'RightLeg' : 'LeftLeg', trail = side > 0 ? 'LeftLeg' : 'RightLeg';
		const leadArm = side > 0 ? 'RightArm' : 'LeftArm', trailArm = side > 0 ? 'LeftArm' : 'RightArm';
		const launch = {
			Torso: { tilt: 22 * side, lean: 16, twist: -16, pos: { up: -0.6, right: 0.35 * side } }, Head: { tilt: -14 * side, nod: -6 },
			[leadArm]: { raise: -40, spread: 12, pos: { forward: -0.35 } }, [trailArm]: { raise: -30, spread: 50, pos: { forward: -0.25, right: -0.3 * side } },
			[lead]: leg({ spread: 36, raise: 6 }), [trail]: leg({ spread: -6, raise: -6 }),
		};
		c.key(6, launch);
		c.key(10, merge(launch, { [leadArm]: { raise: -48 }, [trailArm]: { raise: -36, spread: 56 } }));
		c.key(14, merge(launch, { Torso: { tilt: 18 * side, lean: 13, twist: -16, pos: { up: -0.55, right: 0.3 * side } } }), { recover: 0.12 });
		c.key(26, G);
		c.lead('Torso', 1).lead(leadArm, -2).lead(trailArm, -2).lead('Head', -1);
		add(done(c));
	}

	// ===== Voo (new)
	{
		const c = clip('levitar', 'Voo', 'Levitar (parado, de lado, para trás)', 'Novo. Em pé no ar como no "parado": antebraços soltos um pouco à frente (braço gira 28° e desce 0,3), um joelho dobrado (a perna sobe 0,55 para dentro do quadril e vira canela), o corpo sobe e desce devagar.', { loop: true, air: 2.2, old: 'hover' });
		const a = {
			Torso: { lean: 4, pos: { up: 0 } }, Head: { nod: 2 },
			RightArm: { raise: 28, spread: 10, swing: 8, pos: { forward: 0.22, up: -0.3 } }, LeftArm: { raise: 22, spread: 12, swing: 6, pos: { forward: 0.18, up: -0.3 } },
			RightLeg: { raise: 34, spread: 2, pos: { up: 0.55, forward: 0.22 } }, LeftLeg: { raise: -8, spread: 3, pos: { up: 0.1 } },
		};
		const b = merge(a, {
			Torso: { lean: 6, pos: { up: 0.28 } }, Head: { nod: 4 },
			RightArm: { raise: 34, pos: { up: -0.34 } }, LeftArm: { raise: 28, pos: { up: -0.34 } },
			RightLeg: { raise: 28, pos: { up: 0.5 } }, LeftLeg: { raise: -4 },
		});
		c.key(0, a).key(70, b).key(140, a);
		c.lead('Torso', 2).lead('RightArm', -3).lead('LeftArm', -4).lead('RightLeg', -4).lead('LeftLeg', -6);
		add(done(c));
	}
	{
		const c = clip('voar', 'Voo', 'Voar para a frente', 'Novo. Deitado na direção do voo (o jogo já inclina o corpo para cima e para baixo): um punho na frente, o outro braço junto do corpo, uma perna esticada e a outra com a canela dobrada.', { loop: true, air: 2.2, old: [[0, 'FlyFast'], [80, 'FlyFast']] });
		const a = {
			Torso: { lean: 82 }, Head: { nod: -62 },
			RightArm: { raise: 176, swing: 4, pos: { up: 0.35, forward: 0.05 } },
			LeftArm: { raise: 8, spread: 10, pos: { up: 0.3, forward: -0.1 } },
			RightLeg: { raise: -6, spread: 2, pos: { up: 0.1 } },
			LeftLeg: { raise: 42, spread: 3, pos: { up: 0.65, forward: 0.3 } },
		};
		c.key(0, a).key(40, merge(a, { Torso: { lean: 84, tilt: 3 }, LeftArm: { raise: 14, spread: 14 }, LeftLeg: { raise: 36, pos: { up: 0.6 } }, RightLeg: { raise: -10 } })).key(80, a);
		c.lead('LeftArm', -3).lead('LeftLeg', -5).lead('RightLeg', -7);
		add(done(c));
	}
	{
		const c = clip('impulso', 'Voo', 'Impulso', 'Novo. Os dois punhos juntos na frente, corpo reto como uma flecha, pernas juntas: tudo desliza para fora do encaixe na direção do voo.', { loop: true, air: 2.2, old: [[0, 'FlyBoost'], [24, 'FlyBoost']] });
		const a = {
			Torso: { lean: 86 }, Head: { nod: -66 },
			RightArm: { raise: 178, swing: 10, pos: { up: 0.55, right: -0.12 } }, LeftArm: { raise: 178, swing: 10, pos: { up: 0.55, right: 0.12 } },
			RightLeg: { raise: -3, spread: -1, pos: { up: -0.15 } }, LeftLeg: { raise: -3, spread: -1, pos: { up: -0.15 } },
		};
		c.key(0, a, 'linear').key(12, merge(a, { Torso: { tilt: 1.5 }, RightLeg: { raise: -6 }, LeftLeg: { raise: 0 } }), 'linear').key(24, a);
		add(done(c));
	}
	{
		const c = clip('voo_lado', 'Voo', 'Flutuar de lado', 'Novo. Indo para a direita sem deitar: o corpo inclina para o lado da direção, os antebraços abrem para equilibrar, as pernas ficam para trás do movimento.', { loop: true, air: 2.2, old: 'hover' });
		const a = {
			Torso: { lean: 2, tilt: 14, pos: { up: 0.1 } }, Head: { tilt: -10, turn: -6 },
			RightArm: { raise: 26, spread: 34, pos: { forward: 0.1, up: -0.2 } }, LeftArm: { raise: 34, spread: 40, pos: { forward: 0.15, up: -0.15 } },
			RightLeg: { raise: 24, spread: -4, pos: { up: 0.45, forward: 0.15 } }, LeftLeg: { raise: -6, spread: -10, pos: { up: 0.1 } },
		};
		c.key(0, a).key(60, merge(a, { Torso: { tilt: 17, pos: { up: 0.3 } }, LeftArm: { spread: 46 }, RightLeg: { raise: 30 } })).key(120, a);
		c.lead('Torso', 2).lead('LeftArm', -3).lead('RightArm', -4).lead('RightLeg', -5);
		add(done(c));
	}

	// ===== Habilidades e outros (new)
	{
		const c = clip('carregar', 'Habilidades', 'Carregar carro', 'Novo. Os dois braços sobem até o fim e deslizam 0,6 para cima, como se os cotovelos estivessem travados; o corpo afunda e a perna da frente segura o peso.', { loop: true, old: [[0, 'Carry'], [60, 'Carry']] });
		const a = {
			Torso: { lean: -4, pos: { up: -0.35 } }, Head: { nod: -14 },
			RightArm: { raise: 172, spread: 12, pos: { up: 0.6, forward: -0.05 } }, LeftArm: { raise: 172, spread: 12, pos: { up: 0.6, forward: -0.05 } },
			LeftLeg: leg({ raise: 14, spread: 4 }), RightLeg: leg({ raise: -20, spread: 5 }),
		};
		c.key(0, a).key(30, merge(a, { Torso: { lean: -6, pos: { up: -0.42 } }, RightArm: { pos: { up: 0.55 } }, LeftArm: { pos: { up: 0.55 } } })).key(60, a);
		add(done(c));
	}
	{
		const c = clip('investida', 'Habilidades', 'Investida', 'Novo. Arma o punho bem atrás (o ombro recua 0,4) e se joga: o tronco avança 0,9, o braço sai como um soco longo e o outro vai para trás.', { old: [[0, 'Stance'], [10, 'LungeWind'], [14, 'Lunge'], [26, 'Lunge'], [44, 'Stance']] });
		c.key(0, G);
		const wind = {
			Torso: { twist: 30, lean: 12, pos: { up: -0.55, forward: -0.3 } }, Head: { nod: 6, turn: -20 },
			RightArm: { raise: 62, spread: 14, swing: 26, pos: { forward: -0.4 } }, LeftArm: { raise: 120, swing: 40, pos: { forward: 0.2 } },
			LeftLeg: leg({ raise: 22, spread: 4 }), RightLeg: leg({ raise: -30, spread: 6 }),
		};
		c.key(8, wind);
		c.key(11, merge(wind, { Torso: { twist: 33, pos: { forward: -0.35 } } }), 'snap');
		const hit = {
			Torso: { twist: -32, lean: 34, pos: { up: -0.7, forward: 0.9 } }, Head: { nod: -12, turn: 22 },
			RightArm: { raise: 102, swing: -8, pos: { forward: 0.95 } }, LeftArm: { raise: -32, spread: 22, pos: { forward: -0.45 } },
			LeftLeg: leg({ raise: 34, spread: 4 }), RightLeg: leg({ raise: -52, spread: 6, pos: { forward: -0.3 } }),
		};
		c.key(15, hit, { settle: 0.12 });
		c.key(26, merge(hit, { Torso: { lean: 36, pos: { forward: 0.95 } } }), { recover: 0.1 });
		c.key(44, G);
		c.lead('Torso', 1).lead('LeftArm', -2).lead('Head', -2);
		c.hit = 15;
		add(done(c));
	}
	{
		const c = clip('apontar', 'Habilidades', 'Disparo (apontar)', 'Novo. Gira o ombro direito para a frente e estica o braço apontando; a outra mão segura o pulso. Recuo curto no disparo.', { old: [[0, 'Stance'], [10, 'PointWind'], [14, 'Point'], [34, 'Point'], [48, 'Stance']] });
		c.key(0, G);
		const aim = {
			Torso: { twist: 34, lean: 8, pos: { up: -0.4, forward: 0.15 } }, Head: { nod: 2, turn: -30 },
			RightArm: { raise: 92, swing: -4, pos: { forward: 0.7 } }, LeftArm: { raise: 96, swing: 58, pos: { forward: 0.6, right: 0.2 } },
			LeftLeg: leg({ raise: 20, spread: 4, twist: 10 }), RightLeg: leg({ raise: -26, spread: 6, twist: 30 }),
		};
		c.key(10, aim, { settle: 0.1 });
		c.key(16, merge(aim, { Torso: { lean: 4, pos: { forward: -0.05 } }, RightArm: { raise: 100, pos: { forward: 0.45 } }, LeftArm: { raise: 102, pos: { forward: 0.4 } } }), { settle: 0.15 });
		c.key(34, aim, { recover: 0.1 });
		c.key(48, G);
		c.lead('Torso', 1).lead('Head', -2);
		c.hit = 16;
		add(done(c));
	}
	{
		const c = clip('puxar', 'Habilidades', 'Puxar', 'Novo. Estica a mão, agarra e puxa com o corpo inteiro: o tronco gira e recua, o braço volta deslizando 0,6 para trás (cotovelo implícito atrás do corpo).', { old: [[0, 'Stance'], [10, 'YankWind'], [20, 'Yank'], [32, 'Yank'], [46, 'Stance']] });
		c.key(0, G);
		const reach = {
			Torso: { twist: 28, lean: 18, pos: { up: -0.5, forward: 0.45 } }, Head: { turn: -20 },
			RightArm: { raise: 96, swing: -2, pos: { forward: 0.85 } }, LeftArm: { raise: 120, swing: 40, pos: { forward: 0.2 } },
			LeftLeg: leg({ raise: 26, spread: 4 }), RightLeg: leg({ raise: -34, spread: 6 }),
		};
		c.key(10, reach, { settle: 0.08 });
		c.key(14, merge(reach, { RightArm: { raise: 92 } }), 'quadIn');
		const pull = {
			Torso: { twist: -36, lean: -8, pos: { up: -0.45, forward: -0.45 } }, Head: { nod: 4, turn: 24 },
			RightArm: { raise: 44, spread: 18, swing: -24, pos: { forward: -0.6, up: -0.1 } }, LeftArm: { raise: 70, spread: 20, pos: { forward: 0.2 } },
			LeftLeg: leg({ raise: 30, spread: 6 }), RightLeg: leg({ raise: -24, spread: 6 }),
		};
		c.key(20, pull, { settle: 0.12 });
		c.key(32, merge(pull, { Torso: { twist: -38 } }), { recover: 0.1 });
		c.key(46, G);
		c.lead('Torso', 1).lead('LeftArm', -2).lead('Head', -2);
		c.hit = 20;
		add(done(c));
	}
	{
		const c = clip('poder', 'Habilidades', 'Concentrar poder', 'Novo. Fecha o corpo (ombros sobem, antebraços duros nas laterais, agacha) e explode abrindo tudo, peito para cima.', { old: [[0, 'Stance'], [16, 'PowerUpWind'], [26, 'PowerUp'], [50, 'PowerUp'], [64, 'Stance']] });
		c.key(0, G);
		const tense = {
			Torso: { lean: 20, pos: { up: -0.75 } }, Head: { nod: 16 },
			RightArm: { raise: 22, spread: 26, swing: 10, pos: { up: 0.25, forward: 0.1 } }, LeftArm: { raise: 22, spread: 26, swing: 10, pos: { up: 0.25, forward: 0.1 } },
			LeftLeg: leg({ raise: 20, spread: 5 }), RightLeg: leg({ raise: -36, spread: 6 }),
		};
		c.key(14, tense, 'heavyIn');
		c.key(18, merge(tense, { Torso: { lean: 22, pos: { up: -0.8 } } }), 'snap');
		const burst = {
			Torso: { lean: -16, pos: { up: -0.15 } }, Head: { nod: -26 },
			RightArm: { raise: 30, spread: 62, pos: { up: 0.2, forward: -0.15 } }, LeftArm: { raise: 30, spread: 62, pos: { up: 0.2, forward: -0.15 } },
			LeftLeg: leg({ raise: 10, spread: 10 }), RightLeg: leg({ raise: -14, spread: 10 }),
		};
		c.key(24, burst, { settle: 0.15 });
		c.key(50, merge(burst, { Torso: { lean: -14 } }), { recover: 0.1 });
		c.key(64, G);
		c.lead('Torso', 1).lead('Head', -2);
		c.hit = 24;
		add(done(c));
	}
	{
		const c = clip('deslizar', 'Habilidades', 'Carrinho (deslizar)', 'Novo. Cai para trás deslizando: a perna da frente estica rente ao chão, a de trás dobra embaixo do corpo (sobe 0,9 como canela), uma mão apoia atrás.', { old: [[0, 'Stance'], [8, 'LungeWind'], [14, 'Slide'], [36, 'Slide'], [52, 'Stance']] });
		c.key(0, G);
		c.key(7, merge(G, { Torso: { lean: 18, pos: { up: -0.7, forward: 0.3 } }, LeftLeg: leg({ raise: 30 }), RightLeg: leg({ raise: -40 }) }));
		const slide = {
			Torso: { lean: -52, twist: -6, pos: { up: -1.55, forward: 0.2 } }, Head: { nod: 34 },
			RightLeg: { raise: 84, spread: 4, pos: { up: 0.35, forward: 0.4 } }, LeftLeg: { raise: 18, spread: 6, pos: { up: 0.9, forward: 0.25 } },
			RightArm: { raise: -30, spread: 34, pos: { forward: -0.35, up: -0.25 } }, LeftArm: { raise: 105, spread: 38, swing: -10, pos: { forward: 0.15, up: 0.15 } },
		};
		c.key(14, slide, { settle: 0.1 });
		c.key(36, merge(slide, { Torso: { lean: -50 } }), { recover: 0.1 });
		c.key(52, G);
		c.lead('Torso', 1).lead('Head', -2);
		c.hit = 14;
		add(done(c));
	}
	{
		const c = clip('pancada_chao', 'Habilidades', 'Pancada no chão', 'Novo. Sobe com os dois punhos atrás da cabeça, desce num joelho e bate os antebraços no chão.', { old: [[0, 'Stance'], [12, 'SlamAbWind'], [18, 'SlamAb'], [34, 'SlamAb'], [52, 'Stance']] });
		c.key(0, G);
		const up = {
			Torso: { lean: -20, pos: { up: 0.1, forward: -0.3 } }, Head: { nod: -18 },
			RightArm: { raise: 176, swing: 26, pos: { up: 0.55, forward: -0.25, right: -0.1 } }, LeftArm: { raise: 176, swing: 26, pos: { up: 0.55, forward: -0.25, right: 0.1 } },
			LeftLeg: leg({ raise: 8, spread: 5 }), RightLeg: leg({ raise: -10, spread: 5 }),
		};
		c.key(11, up, 'heavyIn');
		c.key(14, merge(up, { Torso: { lean: -23 } }), 'quadIn');
		const down = {
			Torso: { lean: 46, pos: { up: -1.25, forward: 0.45 } }, Head: { nod: -22 },
			RightArm: { raise: 40, swing: 22, pos: { forward: 0.55, up: -0.7, right: -0.1 } }, LeftArm: { raise: 40, swing: 22, pos: { forward: 0.55, up: -0.7, right: 0.1 } },
			LeftLeg: leg({ raise: 46, spread: 5 }), RightLeg: leg({ raise: -64, spread: 7 }),
		};
		c.key(18, down, { settle: 0.12 });
		c.key(34, merge(down, { Torso: { lean: 44 } }), { recover: 0.1 });
		c.key(52, G);
		c.lead('Torso', 1).lead('Head', -2);
		c.hit = 18;
		add(done(c));
	}
	// ---------------------------------------------------------------- heróis: laser nos olhos e magnetismo
	{
		const c = clip('laser_rajada', 'Heróis', 'Rajada dos olhos', 'Novo. O queixo recolhe e a cabeça estala para a frente: quem atira é o rosto, então os braços vão para trás e o peito avança.');
		c.key(0, G);
		const wind = {
			Torso: { lean: -10, twist: 10, pos: { up: -0.3, forward: -0.25 } }, Head: { nod: 24, turn: -8 },
			RightArm: { raise: 58, spread: 16, swing: 30, pos: { forward: 0.1, up: 0.1 } }, LeftArm: { raise: 52, spread: 16, swing: 28, pos: { forward: 0.1, up: 0.1 } },
			LeftLeg: leg({ raise: 14, spread: 5 }), RightLeg: leg({ raise: -20, spread: 6 }),
		};
		c.key(5, wind, 'heavyIn');
		const fire = {
			Torso: { lean: 20, pos: { up: -0.5, forward: 0.4 } }, Head: { nod: -20, pos: { forward: 0.12 } },
			RightArm: { raise: -28, spread: 24, pos: { up: 0.15, forward: -0.35 } }, LeftArm: { raise: -28, spread: 24, pos: { up: 0.15, forward: -0.35 } },
			LeftLeg: leg({ raise: 28, spread: 5 }), RightLeg: leg({ raise: -36, spread: 7 }),
		};
		c.key(8, fire, { settle: 0.08 });
		c.key(38, merge(fire, { Torso: { lean: 16, pos: { forward: 0.25 } } }), { recover: 0.1 });
		c.key(52, G);
		c.lead('Head', 1).lead('RightArm', -2).lead('LeftArm', -2);
		c.hit = 8;
		add(done(c));
	}
	{
		const c = clip('laser_raio', 'Heróis', 'Raio contínuo', 'Novo. Base larga e baixa, punhos fechados atrás do corpo; o corpo treme segurando a força do raio. A cabeça segue a mira no jogo.', { loop: true });
		const a = {
			Torso: { lean: 18, pos: { up: -0.7, forward: 0.2 } }, Head: { nod: -18, pos: { forward: 0.1 } },
			RightArm: { raise: -14, spread: 30, pos: { up: 0.2, forward: -0.25 } }, LeftArm: { raise: -14, spread: 30, pos: { up: 0.2, forward: -0.25 } },
			LeftLeg: leg({ raise: 30, spread: 8 }), RightLeg: leg({ raise: -38, spread: 9 }),
		};
		const b = merge(a, { Torso: { lean: 20, pos: { up: -0.74, forward: 0.14 } }, RightArm: { spread: 33 }, LeftArm: { spread: 32 } });
		c.key(0, a).key(4, b).key(9, merge(a, { Torso: { lean: 17 } })).key(13, b).key(18, a);
		add(done(c));
	}
	{
		const c = clip('laser_propulsao', 'Heróis', 'Propulsão', 'Novo. Olhando para o chão, pendurado nos próprios raios: tronco curvado, braços abertos para trás, canelas recolhidas em alturas diferentes.', { loop: true, air: 2.4 });
		const a = {
			Torso: { lean: 26, pos: { up: 0.05 } }, Head: { nod: 44 },
			RightArm: { raise: -20, spread: 46, pos: { up: 0.15, forward: -0.2 } }, LeftArm: { raise: -20, spread: 46, pos: { up: 0.15, forward: -0.2 } },
			RightLeg: { raise: 22, spread: 5, pos: { up: 0.6, forward: 0.1 } }, LeftLeg: { raise: -26, spread: 5, pos: { up: 0.25, forward: -0.1 } },
		};
		const b = merge(a, {
			Torso: { lean: 30, pos: { up: 0.22 } }, RightArm: { spread: 54, raise: -26 }, LeftArm: { spread: 52, raise: -24 },
			RightLeg: { raise: 14, pos: { up: 0.5 } }, LeftLeg: { raise: -34 },
		});
		c.key(0, a).key(16, b).key(34, a);
		c.lead('RightArm', -2).lead('LeftArm', -3).lead('RightLeg', -4).lead('LeftLeg', -5);
		add(done(c));
	}
	{
		const c = clip('laser_cego', 'Heróis', 'Olhos queimados', 'Novo. As duas mãos sobem até o rosto (antebraços na frente dos olhos), corpo encolhido e balançando.', { loop: true });
		const a = {
			Torso: { lean: 26, twist: 6, pos: { up: -0.45, forward: 0.1 } }, Head: { nod: 22, turn: -6 },
			RightArm: { raise: 142, swing: 40, pos: { forward: 0.35, up: 0.1, right: -0.15 } }, LeftArm: { raise: 146, swing: 38, pos: { forward: 0.35, up: 0.1, right: 0.15 } },
			LeftLeg: leg({ raise: 16, spread: 4 }), RightLeg: leg({ raise: -18, spread: 5 }),
		};
		c.key(0, a).key(24, merge(a, { Torso: { lean: 31, twist: -7, tilt: 5 }, Head: { nod: 28, turn: 8 } })).key(46, merge(a, { Torso: { lean: 24, twist: 2, tilt: -4 } })).key(70, a);
		c.lead('Head', -3);
		add(done(c));
	}
	{
		const c = clip('ima_segurar', 'Heróis', 'Segurar metal no ar', 'Novo. A mão direita aponta o peso no ar, o ombro desliza para a frente; a esquerda abre atrás para equilibrar.', { loop: true });
		const a = {
			Torso: { twist: 26, lean: 4, pos: { up: -0.45 } }, Head: { turn: -22, nod: -8 },
			RightArm: { raise: 122, spread: 8, pos: { forward: 0.5, up: 0.3 } }, LeftArm: { raise: 26, spread: 44, pos: { up: 0.1, forward: -0.15 } },
			LeftLeg: leg({ raise: 22, spread: 5 }), RightLeg: leg({ raise: -28, spread: 7, twist: 20 }),
		};
		c.key(0, a).key(28, merge(a, { Torso: { lean: 1, twist: 29, pos: { up: -0.52 } }, RightArm: { raise: 127, pos: { up: 0.36 } }, LeftArm: { spread: 50 } })).key(58, a);
		c.lead('RightArm', -3).lead('LeftArm', -4);
		add(done(c));
	}
	{
		const c = clip('ima_lancar', 'Heróis', 'Lançar metal', 'Novo. A mão puxa o peso para trás do ombro e empurra o ar para a frente com o corpo inteiro.');
		c.key(0, G);
		const wind = {
			Torso: { twist: -44, lean: -10, pos: { up: -0.45, forward: -0.35 } }, Head: { turn: 36, nod: -2 },
			RightArm: { raise: 118, spread: 36, swing: -30, pos: { forward: -0.45, up: 0.2 } }, LeftArm: { raise: 84, swing: 6, pos: { forward: 0.4 } },
			LeftLeg: leg({ raise: 20, spread: 5 }), RightLeg: leg({ raise: -20, spread: 8, twist: 24 }),
		};
		c.key(8, wind, 'heavyIn');
		const push = {
			Torso: { twist: 42, lean: 24, pos: { up: -0.6, forward: 0.65 } }, Head: { turn: -34, nod: -14 },
			RightArm: { raise: 96, swing: -6, pos: { forward: 0.9 } }, LeftArm: { raise: -10, spread: 34, pos: { forward: -0.35, up: 0.15 } },
			LeftLeg: leg({ raise: 36, spread: 5 }), RightLeg: leg({ raise: -44, spread: 8, twist: 26 }),
		};
		c.key(12, push, { settle: 0.12 });
		c.key(26, merge(push, { Torso: { lean: 21 } }), { recover: 0.1 });
		c.key(42, G);
		c.lead('Torso', 1).lead('Head', -2).lead('LeftArm', -2);
		c.hit = 12;
		add(done(c));
	}
	{
		const c = clip('ima_bola', 'Heróis', 'Juntar a esfera', 'Novo. Os dois braços abertos em V seguram uma massa enorme sobre a cabeça; joelhos cedendo ao peso.', { loop: true });
		const a = {
			Torso: { lean: -12, pos: { up: -0.55 } }, Head: { nod: -30 },
			RightArm: { raise: 158, spread: 34, pos: { up: 0.5 } }, LeftArm: { raise: 158, spread: 34, pos: { up: 0.5 } },
			LeftLeg: leg({ raise: 24, spread: 9 }), RightLeg: leg({ raise: -26, spread: 10 }),
		};
		const b = merge(a, { Torso: { lean: -15, pos: { up: -0.72 } }, RightArm: { spread: 29, pos: { up: 0.4 } }, LeftArm: { spread: 29, pos: { up: 0.4 } } });
		c.key(0, a).key(10, b).key(19, merge(a, { Torso: { tilt: 3 } })).key(30, b).key(40, a);
		add(done(c));
	}
	{
		const c = clip('ima_arremesso', 'Heróis', 'Arremessar a esfera', 'Novo. Do alto da cabeça para a frente: o quadril puxa, o tronco dobra e os braços chegam por último.');
		c.key(0, G);
		const up = {
			Torso: { lean: -26, pos: { up: -0.25, forward: -0.45 } }, Head: { nod: -20 },
			RightArm: { raise: 186, spread: 22, pos: { up: 0.55, forward: -0.3 } }, LeftArm: { raise: 186, spread: 22, pos: { up: 0.55, forward: -0.3 } },
			LeftLeg: leg({ raise: 18, spread: 7 }), RightLeg: leg({ raise: -14, spread: 8 }),
		};
		c.key(9, up, 'heavyIn');
		const down = {
			Torso: { lean: 40, pos: { up: -0.85, forward: 0.7 } }, Head: { nod: -30 },
			RightArm: { raise: 92, spread: 8, pos: { forward: 0.85 } }, LeftArm: { raise: 92, spread: 8, pos: { forward: 0.85 } },
			LeftLeg: leg({ raise: 42, spread: 6 }), RightLeg: leg({ raise: -52, spread: 8 }),
		};
		c.key(14, down, { settle: 0.12 });
		c.key(30, merge(down, { Torso: { lean: 37 } }), { recover: 0.1 });
		c.key(48, G);
		c.lead('Torso', 2).lead('Head', -2);
		c.hit = 14;
		add(done(c));
	}
	{
		const c = clip('ima_surf', 'Heróis', 'Em pé no carro', 'Novo. De lado como num skate: joelhos dobrados (canelas dentro do quadril), braços abertos corrigindo o equilíbrio, rosto para onde vai.', { loop: true, air: 1.6 });
		const a = {
			Torso: { twist: -52, lean: 14, pos: { up: -0.55 } }, Head: { turn: 48, nod: -4 },
			RightArm: { raise: 34, spread: 52, pos: { up: 0.1 } }, LeftArm: { raise: 58, spread: 40, pos: { up: 0.1, forward: 0.15 } },
			LeftLeg: leg({ raise: 26, spread: 14, twist: 30 }), RightLeg: leg({ raise: -24, spread: 16, twist: 40 }),
		};
		const b = merge(a, { Torso: { lean: 18, tilt: 5, pos: { up: -0.68 } }, RightArm: { spread: 62, raise: 28 }, LeftArm: { spread: 34, raise: 64 } });
		c.key(0, a).key(26, b).key(50, merge(a, { Torso: { tilt: -4 } })).key(78, a);
		c.lead('RightArm', -4).lead('LeftArm', -5).lead('Head', -2);
		add(done(c));
	}
	{
		const c = clip('ima_predios', 'Heróis', 'Arrancar e derrubar prédios', 'Novo. Agacha com as mãos no chão, arranca o peso para cima tremendo, segura no alto e derruba com os dois braços.');
		c.key(0, G);
		const low = {
			Torso: { lean: 48, pos: { up: -1.15, forward: 0.3 } }, Head: { nod: -34 },
			RightArm: { raise: 20, spread: 30, pos: { up: -0.4 } }, LeftArm: { raise: 20, spread: 30, pos: { up: -0.4 } },
			LeftLeg: leg({ raise: 46, spread: 10 }), RightLeg: leg({ raise: -48, spread: 11 }),
		};
		c.key(14, low, { settle: 0.1 });
		c.key(30, merge(low, { Torso: { lean: 40, pos: { up: -1.0 } }, RightArm: { spread: 42, raise: 36 }, LeftArm: { spread: 42, raise: 36 } }), 'heavyIn');
		const high = {
			Torso: { lean: -20, pos: { up: -0.25, forward: -0.2 } }, Head: { nod: -30 },
			RightArm: { raise: 160, spread: 44, pos: { up: 0.55 } }, LeftArm: { raise: 160, spread: 44, pos: { up: 0.55 } },
			LeftLeg: leg({ raise: 18, spread: 10 }), RightLeg: leg({ raise: -22, spread: 11 }),
		};
		c.key(62, high, { settle: 0.1 });
		c.key(84, merge(high, { Torso: { lean: -24, pos: { up: -0.35 } }, RightArm: { spread: 50 }, LeftArm: { spread: 50 } }), 'quadIn');
		const down = {
			Torso: { lean: 44, pos: { up: -1.1, forward: 0.5 } }, Head: { nod: -30 },
			RightArm: { raise: 58, spread: 6, swing: 14, pos: { forward: 0.6, up: -0.4 } }, LeftArm: { raise: 58, spread: 6, swing: 14, pos: { forward: 0.6, up: -0.4 } },
			LeftLeg: leg({ raise: 46, spread: 8 }), RightLeg: leg({ raise: -58, spread: 9 }),
		};
		c.key(90, down, { settle: 0.12 });
		c.key(116, merge(down, { Torso: { lean: 41 } }), { recover: 0.1 });
		c.key(136, G);
		c.lead('Head', -2);
		c.hit = 90;
		add(done(c));
	}
	// ---- the variants' entrance (Shared/Lobby/VariantEntrance): falls feet first, lands low on one fist, stands up
	{
		const c = clip('entrada', 'Voo', 'Entrada da variante', 'Cai em pé com os braços atrás do corpo, pousa baixo com um punho no chão, levanta o rosto primeiro e só depois o corpo. O corpo não passa do ponto e volta: ele freia e assenta.', { air: 0 });
		const cair = {
			Torso: { lean: 10, twist: -8 }, Head: { nod: 16 },
			RightArm: { raise: -34, spread: 34, pos: { up: -0.1 } }, LeftArm: { raise: -26, spread: 42, pos: { up: -0.1 } },
			RightLeg: { raise: 46, spread: 3, pos: { up: 0.7, forward: 0.25 } }, LeftLeg: { raise: -10, spread: 3 },
		};
		const chegar = merge(cair, {
			Torso: { lean: 16 }, RightArm: { raise: 20, spread: 30 }, LeftArm: { raise: -40, spread: 48 },
			RightLeg: { raise: 26, pos: { up: 0.35, forward: 0.2 } }, LeftLeg: { raise: -4 },
		});
		const toque = {
			Torso: { lean: 26, twist: 8, pos: { up: -0.7, forward: 0.1 } }, Head: { nod: 14 },
			RightArm: { raise: 34, spread: 14 }, LeftArm: { raise: -40, spread: 40 },
			RightLeg: leg({ raise: 30, spread: 6 }), LeftLeg: leg({ raise: -30, spread: 5 }),
		};
		const fundo = {
			Torso: { lean: 50, twist: 16, tilt: 4, pos: { up: -1.3, forward: 0.35 } }, Head: { nod: 6, turn: -8 },
			RightArm: { raise: 46, spread: 8, swing: 6, pos: { up: -0.35 } }, LeftArm: { raise: -48, spread: 34, pos: { up: 0.05 } },
			RightLeg: leg({ raise: 44, spread: 10 }), LeftLeg: leg({ raise: -52, spread: 7 }),
		};
		const olhar = merge(fundo, { Torso: { lean: 47, pos: { up: -1.26 } }, Head: { nod: -40, turn: -12 }, LeftArm: { raise: -44 } });
		const meio = {
			Torso: { lean: 24, twist: 10, pos: { up: -0.6, forward: 0.2 } }, Head: { nod: -20, turn: -8 },
			RightArm: { raise: 16, spread: 14, pos: { up: -0.12 } }, LeftArm: { raise: -20, spread: 22 },
			RightLeg: leg({ raise: 24, spread: 8 }), LeftLeg: leg({ raise: -30, spread: 6 }),
		};
		const dePe = {
			Torso: { lean: 1, twist: 6, pos: { up: -0.08 } }, Head: { nod: 3, turn: -5 },
			RightArm: { raise: 6, spread: 13, swing: 6, pos: { up: -0.06, forward: 0.06 } }, LeftArm: { raise: 3, spread: 14, swing: 6, pos: { up: -0.06, forward: 0.04 } },
			RightLeg: leg({ raise: 6, spread: 8 }), LeftLeg: leg({ raise: -10, spread: 7 }),
		};
		c.key(0, cair).key(40, merge(cair, { Torso: { lean: 13 }, RightArm: { raise: -28 }, LeftArm: { raise: -32 } })).key(48, chegar).key(52, toque).key(59, fundo).key(74, merge(fundo, { Torso: { lean: 49, pos: { up: -1.29 } } })).key(92, olhar).key(114, meio).key(138, dePe)
			.key(196, merge(dePe, { Torso: { lean: 0, pos: { up: -0.05 } }, Head: { nod: 1 }, RightArm: { raise: 4 }, LeftArm: { raise: 5 } }));
		c.hit = 52; c.fixedTiming = true; c.maxGrow = 1; // the camera and the dust follow this clock
		c.lead('RightArm', -1).lead('LeftArm', -3);
		add(done(c));
	}

	return L;
}

// The poses the game uses today (Poses.luau): rotation only, every limb turning about its joint.
// Vector3(x, y, z) in degrees: x swings forward (+), z sideways to the right (+), y twists.
export const OLD = {
	Stance: { root: [-6, 14, 0], neck: [0, -14, 0], rs: [72, 0, -22], ls: [84, 0, 26] },
	Jab1Wind: { root: [-4, 18, 0], rs: [40, 0, 10], ls: [80, 0, 26] },
	Jab1: { root: [-10, -26, 0], neck: [0, 22, 0], rs: [96, 0, -6], ls: [58, 0, 22] },
	Jab2Wind: { root: [-4, -18, 0], ls: [40, 0, -10], rs: [76, 0, -24] },
	Jab2: { root: [-10, 26, 0], neck: [0, -22, 0], ls: [96, 0, 6], rs: [56, 0, -22] },
	Hook3Wind: { root: [-6, 34, 0], rs: [70, 0, 60], ls: [70, 0, 24] },
	Hook3: { root: [-14, -42, 0], neck: [0, 30, 0], rs: [92, 0, -44], ls: [50, 0, 18] },
	KickWind: { root: [6, 10, 0], rh: [-30, 0, 0], rs: [30, 0, 40], ls: [30, 0, -40] },
	Kick: { root: [14, -10, 0], rh: [98, 0, 0], lh: [-12, 0, 0], rs: [18, 0, 46], ls: [24, 0, -42] },
	UppercutWind: { root: [-18, 16, 0], rs: [-20, 0, 10], rh: [30, 0, 0], lh: [-20, 0, 0] },
	Uppercut: { root: [8, -22, 0], neck: [18, 0, 0], rs: [172, 0, -8], ls: [40, 0, 22] },
	SlamWind: { root: [10, 0, 0], rs: [170, 0, -14], ls: [170, 0, 14] },
	Slam: { root: [-34, 0, 0], neck: [-14, 0, 0], rs: [62, 0, -12], ls: [62, 0, 12] },
	Block: { root: [-6, 0, 0], neck: [-10, 0, 0], rs: [98, 0, -56], ls: [98, 0, 56] },
	Carry: { neck: [-10, 0, 0], rs: [170, 0, -14], ls: [170, 0, 14] },
	Hurt: { root: [14, 0, 0], neck: [16, 0, 0], rs: [28, 0, 36], ls: [28, 0, -36] },
	GuardBroken: { root: [20, 0, 0], neck: [22, 0, 0], rs: [120, 0, 70], ls: [120, 0, -70] },
	Knocked: { root: [24, 0, 0], neck: [20, 0, 0], rs: [12, 0, 72], ls: [12, 0, -72], rh: [24, 0, 6], lh: [-12, 0, -6] },
	DashF: { root: [-28, 0, 0], neck: [14, 0, 0], rs: [-42, 0, 10], ls: [-42, 0, -10], rh: [-24, 0, 0], lh: [30, 0, 0] },
	DashB: { root: [16, 0, 0], rs: [36, 0, 26], ls: [36, 0, -26], rh: [22, 0, 0], lh: [-8, 0, 0] },
	DashL: { root: [-6, 0, -20], rs: [10, 0, 44], ls: [10, 0, -16], rh: [0, 0, 18] },
	DashR: { root: [-6, 0, 20], ls: [10, 0, -44], rs: [10, 0, 16], lh: [0, 0, -18] },
	FlyFast: { root: [-80, 0, 0], neck: [58, 0, 0], rs: [170, 0, -4], ls: [-12, 0, -8], rh: [-6, 0, 2], lh: [-14, 0, -2] },
	FlyHover: { root: [-8, 0, 0], rs: [16, 0, 20], ls: [16, 0, -20], rh: [-14, 0, 0], lh: [20, 0, 0] },
	FlyBoost: { root: [-84, 0, 0], neck: [62, 0, 0], rs: [176, 0, -4], ls: [176, 0, 4], rh: [-4, 0, 0], lh: [-4, 0, 0] },
	Jump: { rs: [-20, 0, 18], ls: [-20, 0, -18], rh: [34, 0, 0], lh: [-10, 0, 0] },
	Fall: { rs: [40, 0, 62], ls: [40, 0, -62], rh: [12, 0, 0], lh: [-22, 0, 0] },
	LungeWind: { root: [6, 20, 0], rs: [20, 0, 20], ls: [60, 0, 20] },
	Lunge: { root: [-32, -20, 0], neck: [20, 16, 0], rs: [102, 0, -4], ls: [-20, 0, -14], rh: [-26, 0, 0], lh: [28, 0, 0] },
	SlamAbWind: { root: [12, 0, 0], rs: [168, 0, -20], ls: [168, 0, 20] },
	SlamAb: { root: [-30, 0, 0], neck: [-12, 0, 0], rs: [50, 0, -30], ls: [50, 0, 30], rh: [-20, 0, 0], lh: [20, 0, 0] },
	PointWind: { root: [0, 30, 0], rs: [60, 0, 30], ls: [40, 0, -10] },
	Point: { root: [-4, -36, 0], neck: [0, 30, 0], rs: [92, 0, 0], ls: [24, 0, -18] },
	YankWind: { root: [-6, -20, 0], rs: [96, 0, 0] },
	Yank: { root: [12, 30, 0], neck: [8, -20, 0], rs: [24, 0, 30], ls: [30, 0, -20] },
	PowerUpWind: { root: [-14, 0, 0], neck: [-20, 0, 0], rs: [40, 0, -20], ls: [40, 0, 20] },
	PowerUp: { root: [8, 0, 0], neck: [16, 0, 0], rs: [26, 0, 70], ls: [26, 0, -70] },
	Slide: { root: [52, 0, 0], neck: [-30, 0, 0], rh: [86, 0, 0], lh: [12, 0, 0], rs: [-30, 0, 40], ls: [-30, 0, -40] },
};
