// The lift: a hero who flies on a car (Ímã) offers a hand, pulls a hero who cannot fly up to the roof, and flies with
// him holding on; then he hops off. Two R6 bodies and the car. No scene, no DOM: solve(frame) gives world matrices.
//
// Same method as entrar.js. Car space in studs: X forward, Y up from the car's wheels, Z to the right. 60 frames a second.
//  - Bodies are smooth curves through their keys (monotone cubic: no overshoot, no bounce).
//  - Hands and feet are contacts. A key says WHAT they hold: 'road' (the street), 'car' (the roof), 'body' (own
//    torso: right, up, forward), 'clasp' (the grip both share) or 'mate' (the other one's torso). While a contact
//    lasts it does not slide.
//  - In the air both bodies answer to the real acceleration of the car's path. The passenger answers later and
//    more than the pilot. It is a plain smoothing filter: it arrives and stops, it never swings back.
const CARONA = (() => {
const V3 = (x, y, z) => new THREE.Vector3(x, y, z), M4 = () => new THREE.Matrix4(), D = Math.PI/180;
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const ease = s => { s = clamp(s); return s*s*s*(s*(s*6 - 15) + 10); };
const ROOF = 5.74, RIM = 5.54;                                                                    // the roof's deck, and its lower edge
const GO = 210, BACK = 826, OUT = 968, LEN = 1010;                                                // takes off, hovers again, leaves
const PHASES = [
  [0, 62, 'Oferece', 'O Ímã desce ao lado, agacha na borda do teto e estende a mão.'],
  [62, 104, 'Aceita', 'O Fulgor chega perto, dobra os joelhos e ergue o braço.'],
  [104, 128, 'Firma a mão', 'Um segura o antebraço do outro. O peso passa para o braço antes do puxão.'],
  [128, 176, 'Puxa', 'O Ímã se levanta puxando. O Fulgor salta junto e pisa na borda do teto.'],
  [176, GO, 'Se ajeita', 'A mão vai para o ombro do Ímã. Os dois baixam o corpo.'],
  [GO, 360, 'Sobe', 'O carro arranca. O passageiro fica para trás um instante e se aproxima.'],
  [360, 474, 'Curva', 'Os dois inclinam para dentro. O passageiro responde um pouco depois.'],
  [474, 604, 'Impulso', 'No Impulso ele segura com as duas mãos e baixa atrás do Ímã.'],
  [604, BACK, 'Desce', 'Freia, volta para a rua e para no ar, baixo.'],
  [BACK, OUT, 'Solta', 'Ele avisa com a mão, salta para o lado e amortece a queda.'],
  [OUT, LEN, 'Segue', 'O Ímã continua o voo.']
];

function pchip(keys, ch, f) {
  const n = keys.length; if (f <= keys[0][0]) return keys[0][ch]; if (f >= keys[n - 1][0]) return keys[n - 1][ch];
  let i = 0; while (keys[i + 1][0] <= f) i++;
  const m = k => {
    if (k === 0 || k === n - 1) return 0;
    const h0 = keys[k][0] - keys[k - 1][0], h1 = keys[k + 1][0] - keys[k][0], d0 = (keys[k][ch] - keys[k - 1][ch])/h0, d1 = (keys[k + 1][ch] - keys[k][ch])/h1;
    if (d0*d1 <= 0) return 0; const w1 = 2*h1 + h0, w2 = h1 + 2*h0; return (w1 + w2)/(w1/d0 + w2/d1);
  };
  const h = keys[i + 1][0] - keys[i][0], s = (f - keys[i][0])/h, s2 = s*s, s3 = s2*s;
  return (2*s3 - 3*s2 + 1)*keys[i][ch] + (s3 - 2*s2 + s)*h*m(i) + (-2*s3 + 3*s2)*keys[i + 1][ch] + (s3 - s2)*h*m(i + 1);
}

// ---------------------------------------------------------------- the car's flight
const ARRIVE = [[0, -30, 7.5], [72, 0, .12], [GO, 0, .12]];
const LEAVE = [[0, 0, 3.1], [OUT - BACK - 18, 0, 3.1], [LEN - BACK + 30, 74, 19]];
const PATH = new THREE.CatmullRomCurve3([[0, .12, 0], [16, 1.6, 0], [44, 8, -1], [80, 17, 3], [108, 22, 20], [114, 25, 46], [94, 26, 66], [60, 25, 68], [24, 23, 58], [-14, 22, 60], [-52, 21, 72], [-90, 19, 68], [-112, 17, 46], [-108, 13, 18], [-84, 9, 3], [-52, 5.6, 0], [-20, 3.5, 0], [0, 3.1, 0]].map(p => V3(...p)), false, 'centripetal');
PATH.arcLengthDivisions = 900;
const SPEED = [[0, 0], [.1, .62], [.24, .95], [.34, .86], [.43, .9], [.49, 2.1], [.58, 2.0], [.67, 1.0], [.78, .8], [.9, .42], [1, 0]];
const S = [0]; { const N = BACK - GO; for (let i = 1; i <= N; i++) S.push(S[i - 1] + pchip(SPEED, 1, (i - .5)/N)); const t = S[N]; for (let i = 0; i <= N; i++) S[i] /= t; }
function place(f) {
  if (f <= GO) return V3(pchip(ARRIVE, 1, f), pchip(ARRIVE, 2, f), 0);
  if (f >= BACK) return V3(pchip(LEAVE, 1, f - BACK), pchip(LEAVE, 2, f - BACK), 0);
  const i = Math.floor(f - GO), w = f - GO - i; return PATH.getPointAt(clamp(S[i] + ((S[i + 1] ?? 1) - S[i])*w));
}
// everything the bodies answer to, baked once per frame
const N = LEN + 1, P = [], track = {};
for (let i = -1; i <= N; i++) P.push(place(Math.max(i, 0)));
const at = i => P[clamp(i, -1, N) + 1];
const smooth = (a, tau, passes = 2) => { let r = a; for (let k = 0; k < passes; k++) { let v = r[0]; r = r.map(x => v += (x - v)*(1 - Math.exp(-1/tau))); } return r; };
const centred = (a, r) => a.map((_, i) => { let s = 0, w = 0; for (let k = -r; k <= r; k++) { const g = Math.exp(-4.5*k*k/(r*r)); s += a[clamp(i + k, 0, a.length - 1)]*g; w += g; } return s/w; });
{
  const yaw = [], pitch = [], ax = [], az = [], ay = [], sp = []; let y0 = 0;
  for (let i = 0; i < N; i++) {
    const v = at(i + 1).clone().sub(at(i - 1)).multiplyScalar(30), h = Math.hypot(v.x, v.z);
    if (h > 2) { let y = Math.atan2(v.z, v.x); y += Math.round((y0 - y)/(2*Math.PI))*2*Math.PI; y0 = y; }
    yaw.push(y0); sp.push(v.length()); pitch.push(Math.atan2(v.y, Math.max(h, 14)));
    const a = at(i + 1).clone().add(at(i - 1)).addScaledVector(at(i), -2).multiplyScalar(3600), c = Math.cos(y0), s = Math.sin(y0);
    ax.push(a.x*c + a.z*s); az.push(-a.x*s + a.z*c); ay.push(a.y);
  }
  const turn = Math.round(yaw[N - 1]/(2*Math.PI))*2*Math.PI; track.turn = turn;                      // one full lap: same street, same heading
  track.yaw = centred(yaw, 14); track.pitch = centred(pitch, 22); track.speed = centred(sp, 10);
  const long = centred(ax, 16), side = centred(az, 22), up = centred(ay, 16);
  track.roll = side.map(x => clamp(x*.0036, -.3, .3)); track.long = long; track.side = side;
  track.pilot = { long:smooth(long, 3), side:smooth(side, 3), up:smooth(up, 3) }; track.mate = { long:smooth(long, 6), side:smooth(side, 6.5), up:smooth(up, 5) };
}
const read = (a, f) => { const i = clamp(Math.floor(f), 0, N - 1), w = f - i; return a[i] + ((a[i + 1] ?? a[i]) - a[i])*w; };
const bob = f => .05*Math.sin(f/60*1.9) + .02*Math.sin(f/60*3.1 + 1) + .04;
function carAt(f) {
  const p = place(f); p.y += bob(f)*clamp(f/60);
  const q = new THREE.Quaternion().setFromEuler(new THREE.Euler(read(track.roll, f) + .012*Math.sin(f/60*1.3), -read(track.yaw, f), read(track.pitch, f)*.62, 'YZX'));
  return M4().compose(p, q, V3(1, 1, 1));
}
const M_UP = carAt(150), M_OFF = carAt(890);                                                        // where the car waits, for the feet on the road

// ---------------------------------------------------------------- the two bodies, in car space
// torso centre x y z, heading (0 = car's forward, 90 = its right side), lean forward, tilt right
const SURF = [.3, ROOF + 2.42, 0, 30, 14, 0];
const PILOT = [
  [0, ...SURF], [22, .15, ROOF + 2.46, .1, 44, 11, 0], [46, -.5, ROOF + 1.7, 1.15, 80, 32, 4], [62, -.68, ROOF + 1.3, 1.62, 86, 46, 9], [84, -.68, ROOF + 1.34, 1.6, 86, 44, 8], [104, -.72, ROOF + 1.2, 1.78, 88, 50, 12],
  [116, -.72, ROOF + 1.12, 1.74, 88, 50, 12], [128, -.7, ROOF + 1.2, 1.5, 87, 42, 9], [142, -.5, ROOF + 1.95, .78, 80, 12, -2], [156, -.08, ROOF + 2.5, .15, 62, -5, -5], [172, .18, ROOF + 2.5, 0, 44, 4, -2], [192, .29, ROOF + 2.38, 0, 32, 13, 0],
  [GO, ...SURF], [474, ...SURF], [500, .4, ROOF + 2.12, 0, 26, 24, 0], [580, .4, ROOF + 2.14, 0, 26, 23, 0], [620, .28, ROOF + 2.42, 0, 31, 12, 0], [BACK, ...SURF],
  [850, .3, ROOF + 2.48, 0, 32, 8, 0], [886, .32, ROOF + 2.5, 0, 38, 8, 1], [908, .28, ROOF + 2.5, 0, 58, 9, 2], [930, .2, ROOF + 2.5, 0, 72, 10, 3], [958, .22, ROOF + 2.46, 0, 60, 11, 1], [982, ...SURF], [LEN, ...SURF]
];
const RIDE = [-2.5, ROOF + 2.3, -.55, 6, 17, 0];
const MATE = [
  [0, -3.5, 3.0, 7.6, -128, 0, 0], [30, -3.5, 3.0, 7.55, -120, 0, 0], [50, -3.4, 2.98, 7.4, -104, 3, 0], [66, -2.9, 2.96, 6.5, -95, 7, 1], [82, -2.3, 2.95, 5.4, -91, 3, -1], [94, -2.2, 2.62, 5.2, -90, 6, -3], [104, -2.12, 3.1, 4.95, -90, -5, -11],
  [114, -2.1, 2.92, 4.94, -89, -3, -10], [126, -2.1, 2.72, 4.94, -88, 0, -8], [134, -2.12, 3.45, 4.9, -88, -5, -9], [142, -2.18, 5.45, 4.68, -86, -4, -9], [150, -2.3, 7.35, 4.05, -80, 10, -5], [160, -2.72, 8.35, 2.75, -62, 16, 0], [172, -2.95, ROOF + 2.4, 1.1, -34, 16, 2], [188, -2.58, ROOF + 2.12, -.3, -6, 20, 2],
  [GO, ...RIDE], [474, ...RIDE], [500, -2.3, ROOF + 1.95, -.5, 12, 30, 0], [580, -2.3, ROOF + 1.97, -.5, 12, 29, 0], [624, -2.5, ROOF + 2.3, -.55, 6, 15, 0], [BACK, ...RIDE],
  [848, -2.6, ROOF + 2.42, -.5, 10, 9, 0], [866, -2.95, ROOF + 2.4, -.35, 24, 10, 2], [882, -3.0, ROOF + 1.96, .75, 62, 22, 3], [892, -2.75, ROOF + 2.5, 2.1, 78, 18, 1], [902, -2.6, ROOF + 2.72, 3.9, 80, 4, 0], [914, -2.25, 6.4, 5.7, 84, 1, 0], [923, -2.2, 2.6, 6.9, 88, 8, 0],
  [930, -2.2, -.92, 7.5, 90, 26, 1], [938, -2.18, -1.22, 7.7, 91, 31, 2], [952, -2.1, -.5, 7.75, 84, 17, 1], [970, -1.95, -.12, 7.75, 58, 3, 0], [988, -1.85, -.1, 7.75, 40, 0, 0], [LEN, -1.85, -.1, 7.75, 36, 0, 0]
];

// ---------------------------------------------------------------- contacts: [arrives, leaves, holds, [point], arc of the way there, how late the arc peaks]
const CLASP = [[104, -1.6, 5.62, 3.72], [116, -1.6, 5.5, 3.74], [128, -1.6, 5.58, 3.7], [140, -1.6, 6.75, 3.3], [150, -1.55, 7.95, 2.6], [162, -1.3, 8.65, 1.95], [172, -1.2, 8.8, 1.8]];      // the shared grip, car space
const FOOT_P = { L:[1.1, ROOF, -.5], R:[-.62, ROOF, .62] }, FOOT_M = { R:[-1.95, ROOF, .12], L:[-3.0, ROOF, -1.2] };
const PILOT_HANDS = {
  L:[[0, 0, 'body', [-2.35, -.35, .75]], [40, 44, 'body', [-2.3, -.5, -.1]], [62, 100, 'body', [-1.95, -.62, .75], [-.2, 0, 0]], [116, 128, 'body', [-1.8, -.55, .85]], [146, 150, 'body', [-2.5, -.2, -.35], [-.3, .1, 0]], [186, 474, 'body', [-2.35, -.35, .75]],
     [498, 582, 'body', [-2.05, -.72, .1]], [622, BACK, 'body', [-2.35, -.35, .75]], [856, 940, 'body', [-2.1, -.75, .35]], [984, LEN, 'body', [-2.35, -.35, .75]]],
  R:[[0, 16, 'body', [2.3, -.55, .35]], [44, 50, 'body', [1.9, -.55, .9]], [66, 80, 'car', [-1.95, 6.05, 3.35], [-.2, .1, .2]], [104, 160, 'clasp', [-1], [0, .12, .1]], [184, 474, 'body', [2.25, -.6, .95], [.5, -.1, .9]],
     [498, 582, 'body', [1.95, -.8, .75]], [622, BACK, 'body', [2.25, -.6, .95]], [866, 900, 'body', [1.5, -.85, 1.2]], [934, 946, 'body', [1.7, 1.1, 1.25], [.4, .2, 0]], [980, LEN, 'body', [2.2, -.6, .6], [.3, 0, 0]]]
};
const PILOT_FEET = {
  L:[[0, 24, 'car', FOOT_P.L], [44, 138, 'car', [.55, ROOF, .9], [0, .3, 0]], [160, LEN, 'car', FOOT_P.L, [0, .35, 0]]],
  R:[[0, 18, 'car', FOOT_P.R], [36, 142, 'car', [-1.3, ROOF, 1.75], [0, .3, 0]], [170, LEN, 'car', FOOT_P.R, [0, .35, 0]]]
};
const MATE_HANDS = {
  R:[[0, 40, 'body', [1.6, -1.0, .05]], [60, 64, 'body', [1.65, -.95, -.35]], [80, 82, 'body', [1.75, -.85, .75]], [104, 162, 'clasp', [1], [.35, 0, -.55]], [192, 846, 'mate', [.42, .74, .92], [-.5, .25, -.5]], [856, 859, 'mate', [.42, .8, 1.35]], [865, 866, 'mate', [.42, .74, .92]],
     [898, 899, 'body', [2.2, -.4, .6], [1.1, .4, .9]], [909, 914, 'body', [2.4, .35, -.1]], [934, 946, 'body', [2.1, -.75, .7]], [972, LEN, 'body', [1.6, -1.0, .05]]],
  L:[[0, 40, 'body', [-1.6, -1.0, .1]], [62, 66, 'body', [-1.65, -.9, .55]], [82, 88, 'body', [-1.65, -.9, -.3]], [104, 126, 'body', [-1.95, -.8, -.45]], [138, 142, 'body', [-2.0, -.6, .7]], [156, 160, 'body', [-2.45, .1, .5], [-.2, .2, 0]], [192, 464, 'body', [-2.35, -.45, -.35], [-.1, 0, 0]],
     [510, 578, 'mate', [-.6, .15, .92], [-.3, -.5, -1.1]], [636, 846, 'body', [-2.35, -.45, -.35], [-.3, -.5, -1.1]], [880, 889, 'body', [-1.5, -.8, .6]], [911, 914, 'body', [-2.4, .4, 0]], [932, 942, 'body', [-2.05, -.6, .75]], [972, LEN, 'body', [-1.6, -1.0, .1], [-.2, 0, 0]]]
};
const MATE_FEET = {
  L:[[0, 34, 'road', [-3.75, 0, 7.05]], [50, 72, 'road', [-3.3, 0, 6.85], [0, .3, 0]], [88, 130, 'road', [-2.72, 0, 5.4], [0, .35, 0]], [140, 150, 'body', [-.65, -2.8, -.5]], [178, 868, 'car', FOOT_M.L, [0, .5, .35]], [890, 893, 'car', [-2.95, RIM, 2.0], [.2, .55, 0]], [904, 921, 'body', [-.62, -2.75, .4]], [928, 956, 'road', [-1.62, 0, 7.45], [0, .3, 0]], [972, LEN, 'road', [-1.4, 0, 7.5], [0, .16, 0]]],
  R:[[0, 44, 'road', [-3.3, 0, 8.05]], [66, 78, 'road', [-2.5, 0, 6.2], [0, .4, 0]], [94, 127, 'road', [-1.72, 0, 5.15], [0, .28, 0]], [139, 141, 'body', [.62, -2.45, .4]], [154, 163, 'car', [-1.82, RIM, 2.52], [0, .15, .2]], [180, 868, 'car', FOOT_M.R, [0, .3, 0]], [882, 895, 'car', [-2.1, RIM, 2.4], [0, .3, 0]], [908, 921, 'body', [.62, -2.9, -.1]], [928, 962, 'road', [-2.8, 0, 7.0], [0, 0, 0]], [980, LEN, 'road', [-2.3, 0, 8.05], [0, .16, 0]]]
};
// where the eyes rest: 'mate' = the other's head, 'ahead' = down the car's nose
const PILOT_LOOK = [[0, 8, 'ahead'], [30, 118, 'mate'], [140, 172, 'mate'], [200, 832, 'ahead'], [856, 944, 'mate'], [980, LEN, 'ahead']];
const MATE_LOOK = [[0, 134, 'mate'], [150, 162, 'car', [-1.4, 5.7, .6]], [184, 852, 'ahead'], [874, 884, 'car', [-2, -3, 8]], [900, 930, 'car', [-1.6, -4, 11]], [960, LEN, 'mate']];

// ---------------------------------------------------------------- solver
const parts = ['Torso', 'Head', 'Left Arm', 'Right Arm', 'Left Leg', 'Right Leg'];
function follow(keys, f, world) {
  let i = 0; while (i < keys.length - 1 && f >= keys[i + 1][0]) i++;
  const a = keys[i], n = keys[i + 1]; if (!n || f <= a[1]) return world(a);
  const s = clamp((f - a[1])/(n[0] - a[1])), e = ease(s), arc = n[4] || [0, 0, 0], up = Math.sin(Math.PI*Math.pow(e, n[5] || 1));
  return world(a).lerp(world(n), e).add(V3(arc[0]*up, arc[1]*up, arc[2]*up));
}
const LIFT = { pilot:[[0, 0], [24, 0], [56, .85], [128, .85], [150, 0], [LEN, 0]], mate:[[0, 0], [140, 0], [154, .35], [176, .12], [GO, .1], [474, .1], [498, .3], [582, .3], [622, .1], [866, .1], [882, .75], [900, .1], [926, .1], [938, .45], [972, 0], [LEN, 0]] };

// frame = the matrix the keys are written in; sway = the answer to the flight, 0..1
function body(who, f, frame, sway, spaces) {
  const mate = who === 'mate', keys = mate ? MATE : PILOT;
  const [x, y, z, h, lean, tilt] = [1, 2, 3, 4, 5, 6].map(c => pchip(keys, c, f));
  const breath = Math.sin(f/60*(mate ? 1.9 : 1.6) + (mate ? 1.3 : 0)), T = mate ? track.mate : track.pilot;
  // braced against the acceleration: the body tips about its feet, sinks when pressed down
  const gain = mate ? 1.3 : 1, along = clamp(read(T.long, f)*.0042*gain, -.3, .3)*sway, across = clamp(read(T.side, f)*.0021*gain, -.22, .22)*sway, sink = clamp(read(T.up, f)*.004*gain, -.22, .3)*sway;
  const wind = clamp(read(track.speed, f)/110)*sway, shake = .012*wind*(Math.sin(f*.61 + (mate ? 2 : 0)) + .6*Math.sin(f*.97));
  const yaw = M4().makeBasis(V3(-Math.sin(h*D), 0, Math.cos(h*D)), V3(0, 1, 0), V3(-Math.cos(h*D), 0, -Math.sin(h*D)));
  const local = yaw.clone().multiply(M4().makeRotationX(-(lean + breath*.6)*D)).multiply(M4().makeRotationZ(-tilt*D)).setPosition(x, y - sink + shake + breath*.015, z);
  const foot = V3(x, ROOF, z), tip = M4().makeTranslation(foot.x, foot.y, foot.z).multiply(M4().makeRotationFromEuler(new THREE.Euler(across, 0, along*(mate ? 1 : .8), 'ZXY'))).multiply(M4().makeTranslation(-foot.x, -foot.y, -foot.z));
  const torso = frame.clone().multiply(tip).multiply(local), out = { parts:{ Torso:torso }, slide:{} };
  const q = new THREE.Quaternion().setFromRotationMatrix(torso), qi = q.clone().invert(), on = (a, b, c) => V3(a, b, c).applyMatrix4(torso);
  const up = V3(0, 1, 0).applyQuaternion(new THREE.Quaternion().setFromRotationMatrix(frame)), pelvis = new THREE.Quaternion().setFromRotationMatrix(frame.clone().multiply(yaw)).slerp(q, .35);
  const world = k => {
    const p = k[3];
    if (k[2] === 'road') return V3(...p);
    if (k[2] === 'car') return V3(...p).applyMatrix4(spaces.car);
    if (k[2] === 'body') return on(p[0], p[1] + .03*breath, -p[2]);
    if (k[2] === 'mate') return V3(...p).applyMatrix4(spaces.other);
    if (k[2] === 'clasp') return spaces.clasp(p[0]);
  };
  const limb = (name, anchor, end, base, long) => {
    const dir = end.clone().sub(anchor), d = dir.length(); dir.divideScalar(d);
    const r = new THREE.Quaternion().setFromUnitVectors(V3(0, -1, 0).applyQuaternion(base), dir).multiply(base);
    out.parts[name] = M4().compose(end.clone().addScaledVector(dir, -1), r, V3(1, 1, 1)); out.slide[name] = d - long; return r;
  };
  const hands = mate ? MATE_HANDS : PILOT_HANDS, feet = mate ? MATE_FEET : PILOT_FEET, lift = pchip(LIFT[who], 1, f);
  for (const [s, k, side] of [[-1, 'L', 'Left'], [1, 'R', 'Right']]) {
    const palm = follow(hands[k], f, world), root = V3(s*1.5, .5, 0), aim = palm.clone().applyMatrix4(torso.clone().invert()).sub(root);
    // the shoulder follows a far reach a little, so the arm does not just grow out of its socket
    const give = clamp((aim.length() - 1.6)*.25, 0, .35); root.addScaledVector(aim.normalize(), give);
    limb(side + ' Arm', on(root.x, root.y, root.z), palm, q, 1.5); out.slide[side + ' Arm'] += give;
    const hip = on(s*.5, -1 + lift, 0).lerp(V3(s*.5, -1 + lift, 0).applyQuaternion(pelvis).add(on(0, 0, 0)), .5), sole = follow(feet[k], f, world); let to = sole.clone();
    for (let i = 0; i < 3; i++) { const r = limb(side + ' Leg', hip, to, pelvis, 2), ex = V3(1, 0, 0).applyQuaternion(r).dot(up), ez = V3(0, 0, 1).applyQuaternion(r).dot(up); to = sole.clone().addScaledVector(up, .5*(Math.abs(ex) + Math.abs(ez))); }
    limb(side + ' Leg', hip, to, pelvis, 2);
  }
  // the head looks somewhere, inside a human range
  const eye = k => {
    const to = (k[2] === 'mate' ? spaces.face.clone() : V3(...(k[2] === 'ahead' ? [40, 7.5, .5] : k[3])).applyMatrix4(spaces.car)).sub(on(0, 1.6, 0)).applyQuaternion(qi);
    return V3(clamp(Math.atan2(-to.x, -to.z), -72*D, 72*D), clamp(Math.atan2(to.y, Math.hypot(to.x, to.z)), -32*D, 34*D), 0);
  };
  const { x:t, y:n } = follow(mate ? MATE_LOOK : PILOT_LOOK, f, eye);
  const hq = q.clone().multiply(new THREE.Quaternion().setFromEuler(new THREE.Euler(n, t, 0, 'YXZ')));
  out.parts.Head = M4().compose(on(0, 1, 0).add(V3(0, .5, 0).applyQuaternion(hq)), hq, V3(1, 1, 1));
  return out;
}
const mix = (a, b, w) => { if (w <= 0) return a.clone(); if (w >= 1) return b.clone(); const pa = V3(), pb = V3(), qa = new THREE.Quaternion(), qb = qa.clone(), s = V3(); a.decompose(pa, qa, s); b.decompose(pb, qb, s); return M4().compose(pa.lerp(pb, w), qa.slerp(qb, w), V3(1, 1, 1)); };
const torsoOf = (keys, f, frame) => { const [x, y, z] = [1, 2, 3].map(c => pchip(keys, c, f)); return V3(x, y + 1.6, z).applyMatrix4(frame); };

function solve(f) {
  f = clamp(f, 0, LEN); const car = carAt(f);
  // on the street the passenger's keys belong to where the car waits; on the roof, to the car itself
  const frame = f < 400 ? mix(M_UP, car, ease((f - 134)/30)) : mix(car, M_OFF, ease((f - 892)/26));
  if (f < 400 && f < 134) frame.setPosition(0, 0, 0); else if (f < 164) { const p = V3().setFromMatrixPosition(frame); frame.setPosition(p.x, p.y*ease((f - 134)/30), p.z); }
  const fly = ease((f - GO + 6)/40)*(1 - ease((f - BACK + 8)/34)), grip = V3(...[1, 2, 3].map(c => pchip(CLASP, c, f))).applyMatrix4(car);
  const clasp = side => {                                                                          // two forearms side by side, each hand past the other's wrist
    const a = V3(-.9, 0, 0).applyQuaternion(new THREE.Quaternion().setFromRotationMatrix(car)), to = V3(0, -.55, .83).applyQuaternion(new THREE.Quaternion().setFromRotationMatrix(car));
    return grip.clone().addScaledVector(a, side < 0 ? .52 : -.52).addScaledVector(to, side < 0 ? .34 : -.34);
  };
  const pilot = body('pilot', f, car, Math.max(fly, ease((f - OUT + 20)/40)), { car, clasp, face:torsoOf(MATE, f, frame) });
  const mate = body('mate', f, frame, fly, { car, clasp, other:pilot.parts.Torso, face:V3().setFromMatrixPosition(pilot.parts.Head) });
  return { car, pilot, mate, speed:read(track.speed, f), yaw:read(track.yaw, f), fly };
}
return { LEN, PHASES, GO, BACK, OUT, ROOF, PATH, track, parts, solve };
})();
