// Taking a car from the driver: two people on one timeline. Same space, rules and solver as entrar.js (load it, then
// sair.js, first). The thief's way to the door and into the seat is the entry's own; between the two, the pull.
//  - The door is thrown open, a hand goes in and takes the driver by the jacket. The pull is the thief's whole
//    body: weight back, chest turning out to the road, the feet giving ground. The driver holds the wheel until
//    the arm gives, comes out leg first, stumbles past and runs.
//  - The hands on the driver are contacts in the driver's own space: they stay on the cloth until they let go.
const ROUBAR = (() => {
const { REST } = ENTRAR, SHIFT = 108, FROM = 94, LEN = ENTRAR.LEN + SHIFT;
const PHASES = [[0, 40, 'Chega'], [40, 82, 'Abre a porta'], [82, 108, 'Agarra'], [108, 152, 'Puxa para fora'], [152, 202, 'Solta'], [202, 258, 'Senta'], [258, 330, 'Fecha a porta'], [330, LEN, 'Dá a partida']];
const after = (keys, from = FROM) => keys.filter(k => k[0] >= from).map(k => [k[0] + SHIFT, ...k.slice(1)]);
const contacts = (keys, from) => keys.filter(k => k[0] >= from).map(k => [k[0] + SHIFT, k[1] + SHIFT, ...k.slice(2)]);
const wheelTurn = f => f < SHIFT ? 0 : ENTRAR.wheelTurn(f - SHIFT);

// the driver ------------------------------------------------------------------------------------------------
const RUN_FROM = 214, pace = .3;                                          // studs per frame once running
const MAN_BODY = [
  [0, .53, 2.95, -1.25, 0, -13, 0], [50, .53, 2.95, -1.25, 0, -13, 0], [64, .54, 2.95, -1.18, -7, -11, 3], [84, .56, 2.95, -1.05, -15, -9, 8], [98, .56, 2.94, -1.1, -18, -7, 5],
  [107, .56, 2.93, -1.4, -26, -2, -4], [117, .52, 2.88, -2.4, -44, 12, -8], [129, .32, 2.84, -3.9, -60, 25, -6], [142, .02, 2.8, -5.5, -74, 34, -3], [154, -.1, 2.72, -6.95, -84, 41, 0],
  [167, -.1, 2.6, -8.4, -92, 44, 3], [182, -.3, 2.58, -10.0, -100, 38, 2], [198, -1.0, 2.72, -11.5, -116, 27, -1], [RUN_FROM, -2.7, 2.84, -13.1, -138, 18, -3]
];
for (let f = RUN_FROM + 16; f < LEN + 16; f += 16) { const n = (f - RUN_FROM)/16; MAN_BODY.push([Math.min(f, LEN + 15), -2.7 - pace*16*n*Math.min(1, .82 + n*.06), 2.84, -13.1 - 1.9*(1 - Math.exp(-n*.6)), -138 - 38*(1 - Math.exp(-n*.7)), 15, 0]); }
const MAN_LOOK = [[0, 14, 4.1, -1.25], [46, 12, 4, -1.6], [62, 1.2, 3.6, -5], [90, -.4, 3.4, -5], [112, -1, 3.0, -6], [140, -1, 1.4, -10], [170, -1.4, .8, -13], [200, -6, 2.4, -16], [230, -20, 3.6, -16], [LEN, -90, 3.6, -16]];
const lerpBody = (f, ch) => { let i = 0; while (i < MAN_BODY.length - 2 && MAN_BODY[i + 1][0] <= f) i++; const a = MAN_BODY[i], b = MAN_BODY[i + 1], s = Math.min(1, Math.max(0, (f - a[0])/(b[0] - a[0]))); return a[ch] + (b[ch] - a[ch])*s; };
const MAN_FEET = { L:[[0, 100, 'car', [2.32, 1.3, -1.76]], [119, 137, 'car', [.35, 0, -4.8], [-.2, .8, -.3]]], R:[[0, 110, 'car', [2.36, 1.3, -.9]], [138, 149, 'car', [-.15, 0, -6.5], [-.5, .75, .1]]] };
const MAN_HANDS = {
  L:[[0, 58, 'wheel', [-84]], [80, 98, 'body', [-1.15, .15, 1.35], [0, .15, 0]], [120, 132, 'body', [-1.5, -.2, 1.35]], [152, 158, 'body', [-1.55, -.75, 1.35]], [172, 178, 'body', [-1.6, -.9, 1.0]]],
  R:[[0, 112, 'wheel', [84]], [134, 140, 'body', [1.5, .25, 1.45], [0, .3, 0]], [156, 164, 'body', [1.5, -.6, 1.5]], [176, 180, 'body', [1.6, -.8, .9]]]
};
{ // the stumble and the run: steps laid under the way the body goes, shorter first, then even
  let side = 0;
  for (let f = 152; f < LEN + 12; side ^= 1) {
    const step = f < 196 ? 13 : 12, on = f < 196 ? 12 : 8, mid = f + on*.62, h = lerpBody(mid, 4)*Math.PI/180, s = side ? 1 : -1, k = side ? 'R' : 'L';
    const lead = f < 196 ? .75 : .25, wide = .42*s;
    MAN_FEET[k].push([f, f + on, 'car', [lerpBody(mid, 1) + Math.cos(h)*lead - Math.sin(h)*wide, 0, lerpBody(mid, 3) + Math.sin(h)*lead + Math.cos(h)*wide], [0, f < 196 ? .45 : 1.05, 0]]);
    if (f > 184) { MAN_HANDS.L.push([f + 4, f + 4, 'body', side ? [-1.5, -.35, 1.3] : [-1.55, -.75, -.55]]); MAN_HANDS.R.push([f + 4, f + 4, 'body', side ? [1.55, -.75, -.55] : [1.5, -.35, 1.3]]); }
    f += step;
  }
}
const MAN = ENTRAR.make({ LEN, PHASES, BODY:MAN_BODY, LOOK:MAN_LOOK, DOOR:[[0, 0], [LEN, 0]], LEG_UP:[[0, .36], [98, .36], [128, .2], [146, 0], [LEN, 0]], ARM_IN:[[0, .6, .08], [70, .6, .08], [110, .2, .08], [140, 0, 0], [LEN, 0, 0]], HANDS:MAN_HANDS, FEET:MAN_FEET, wheelTurn:() => 0 });

// the thief -------------------------------------------------------------------------------------------------
const BODY = [
  ...ENTRAR.BODY.filter(k => k[0] <= 38), [47, -1.15, 2.92, -4.92, 74, 9, 1], [56, -1.32, 2.89, -5.05, 73, -3, 0], [66, -1.42, 2.88, -5.15, 68, -6, -1], [78, -.8, 2.86, -4.85, 66, 6, 1],
  [90, -.1, 2.8, -4.45, 70, 16, 3], [99, .08, 2.78, -4.3, 70, 19, 3], [107, -.05, 2.76, -4.45, 65, 11, 1], [121, -.6, 2.8, -4.95, 50, -5, -4], [137, -1.65, 2.84, -5.5, 16, -10, -6],
  [152, -2.4, 2.87, -5.6, -24, -2, -2], [164, -2.55, 2.9, -5.5, -38, 6, 1], [178, -2.05, 2.93, -5.35, -20, 4, 1], [191, -1.15, 2.94, -5.1, 10, 4, 0], ...after(ENTRAR.BODY)
];
const LOOK = [...ENTRAR.LOOK.filter(k => k[0] <= 52), [66, 1.0, 3.2, -3.2], [92, .5, 3.4, -1.6], [116, .3, 3.2, -3.4], [140, 0, 2.6, -7], [158, 0, 1.8, -10], [174, .6, 2.4, -7], [190, 1.6, 2.4, -3], ...after(ENTRAR.LOOK, 100)];
const DOOR = [[0, 0], [47, 0], [52, 5], [66, 44], [80, 68], [90, 71], ...after(ENTRAR.DOOR, 106)];
const HANDS = {
  L:[...ENTRAR.HANDS.L.filter(k => k[0] < 40), [43, 72, 'door', [.06, 2.64, -3.8], [0, .1, 0]], [96, 150, 'man', [-.62, .52, -.5], [-.1, .25, 0]], [167, 169, 'body', [-1.5, -.6, 1.15]], [182, 184, 'body', [-1.55, -.92, .2]], ...contacts(ENTRAR.HANDS.L, 92)],
  R:[...ENTRAR.HANDS.R.filter(k => k[0] < 40), [44, 58, 'body', [1.55, -.98, .15]], [84, 108, 'car', [-.72, 3.75, -3.62], [0, .2, -.2]], [126, 153, 'man', [-1.35, .35, .45], [-.2, .2, -.2]], [170, 171, 'body', [1.5, -.45, 1.3]], [186, 188, 'body', [1.6, -.92, .3]], ...contacts(ENTRAR.HANDS.R, 100)]
};
const FEET = {
  L:[...ENTRAR.FEET.L.filter(k => k[0] < 30), [34, 76, 'car', [-.78, 0, -5.12], [0, .42, 0]], [92, 111, 'car', [.55, 0, -5.2], [0, .3, 0]], [129, 162, 'car', [-2.35, 0, -6.2], [0, .3, 0]], [177, 182, 'car', [-1.7, 0, -5.95], [0, .3, 0]], ...contacts(ENTRAR.FEET.L, 97)],
  R:[...ENTRAR.FEET.R.filter(k => k[0] < 10), [18, 64, 'car', [-1.74, 0, -4.84], [0, .32, 0]], [80, 119, 'car', [-.5, 0, -3.95], [0, .3, 0]], [140, 170, 'car', [-2.3, 0, -4.8], [0, .35, 0]], [189, 193, 'car', [-1.25, 0, -4.75], [0, .3, 0]], ...contacts(ENTRAR.FEET.R, 124)]
};
const YOU = ENTRAR.make({ LEN, PHASES, BODY, LOOK, DOOR, LEG_UP:[[0, 0], [104 + SHIFT, 0], ...after(ENTRAR.LEG_UP, 150)], ARM_IN:[[0, 0, 0], [150 + SHIFT, 0, 0], ...after(ENTRAR.ARM_IN, 186)], HANDS, FEET, wheelTurn, man:f => MAN.solve(f).parts.Torso });
return { ...YOU, man:MAN, RUN_FROM };
})();
