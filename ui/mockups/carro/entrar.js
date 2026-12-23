// R6 driver gets into the car: the keys and the pose solver. No scene, no DOM. sair.js holds the way out and uses
// the same solver (ENTRAR.make).
//
// Car space, in studs: X forward, Y up from the road, Z to the right. The driver's door is on the left (-Z).
// Frames are 60 per second. R6 has six blocks and no elbow or knee: a limb turns and slides a short way out of
// its socket, so the block reads as the forearm or the shin.
//  - The body, head and door are smooth curves through their keys (monotone cubic: no overshoot, no bounce).
//  - Hands and feet are contacts: each key says WHAT they hold (road, door, wheel, own body) and where. While the
//    contact is the same they do not move against it at all, so nothing skates and the hand stays on the handle.
//    Between two contacts they travel in an arc that starts and ends at rest.
// Reference: the usual driver's entry (inner leg in while the outer one carries the weight, sit on the edge of the
// seat, bring the outer leg in). In the game the root is moved by code along BODY and these six joints are baked.
const ENTRAR = (() => {
const V3 = (x, y, z) => new THREE.Vector3(x, y, z), D = Math.PI/180;
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const LEN = 312;
const HINGE = [2.55, -3.3];
const PHASES = [[0, 40, 'Chega'], [40, 96, 'Abre a porta'], [96, 150, 'Senta'], [150, 178, 'Puxa a perna'], [178, 222, 'Fecha a porta'], [222, 250, 'Volante'], [250, LEN, 'Dá a partida']];

// torso centre x y z, heading (0 = car's forward, 90 = facing the car from outside), lean forward, tilt right
const BODY = [
  [0, -2.75, 3.00, -6.15, 54, 1, 0], [9, -2.5, 2.95, -5.95, 56, 5, 1.5], [18, -2.05, 2.93, -5.6, 61, 6, -1], [27, -1.6, 2.92, -5.2, 67, 6, -1.5], [38, -1.25, 2.95, -4.98, 72, 6, 0],
  [48, -1.15, 2.92, -4.92, 74, 9, 1], [58, -1.22, 2.9, -5.0, 74, 3, 0], [70, -1.32, 2.9, -5.12, 71, -3, -1], [80, -1.15, 2.92, -5.1, 60, 2, 0],
  [94, -.3, 2.95, -4.85, 32, 6, 0], [106, .42, 2.95, -4.4, 13, 7, 2], [120, .64, 2.92, -3.75, 5, 12, 11], [134, .69, 2.93, -2.85, -4, 14, 15], [148, .72, 2.9, -2.15, -13, 6, 8],
  [164, .68, 2.92, -1.8, -9, -3, -1], [178, .62, 2.94, -1.6, -15, -1, -12], [190, .6, 2.94, -1.58, -17, 0, -15], [204, .57, 2.95, -1.36, -7, -7, -5], [218, .54, 2.95, -1.26, -1, -12, 0], [234, .53, 2.95, -1.25, 0, -13, 0],
  [256, .55, 2.95, -1.22, 4, -11, 2], [272, .54, 2.95, -1.24, 2, -12, 1], [290, .53, 2.95, -1.25, 0, -13, 0], [LEN, .53, 2.95, -1.25, 0, -13, 0]
];
// where the eyes rest: they get there before the body does
const LOOK = [[0, 0, 3.4, -3.4], [24, .1, 2.7, -3.6], [52, .4, 2.8, -4], [68, 1.0, 2.9, -4.6], [84, 1.5, 2.6, -3.2], [100, 1.7, 1.8, -1.8], [124, 2.6, 2.5, -1.1], [146, 3.2, 2.6, -1.8], [160, 2.2, 1.9, -3.2], [176, 1.7, 2.5, -4.6], [196, 1.6, 2.6, -4.0], [214, 3.2, 3.0, -2.2], [236, 9, 3.9, -1.3], [246, 2.3, 2.7, -.8], [260, 2.4, 2.8, -.8], [276, 12, 4, -1.2], [LEN, 14, 4.1, -1.25]];
const DOOR = [[0, 0], [47, 0], [53, 3], [80, 42], [106, 71], [188, 71], [196, 65], [205, 38], [212, 10], [216, 0], [LEN, 0]];
const LEG_UP = [[0, 0], [104, 0], [150, .28], [174, .36], [LEN, .36]];                            // thighs folded: the legs ride up into the torso
const ARM_IN = [[0, 0, 0], [150, 0, 0], [186, .15, .05], [212, .6, .08], [236, .6, .08], [LEN, .6, .08]];     // shoulders drawn in, left and right: the door is close

// contacts: [arrives, leaves, holds, [point], arc of the way there, how late the arc peaks]
const REST = s => [s*1.56, -1.0, .1];
const HANDS = {
  L:[[0, 0, 'body', REST(-1)], [10, 10, 'body', [-1.55, -.92, .75]], [24, 26, 'body', [-1.55, -.95, -.2]], [43, 76, 'door', [.06, 2.64, -3.8], [0, .1, 0]], [92, 126, 'door', [-.42, 3.42, -3.1], [-.1, .45, -.35]],
     [148, 162, 'body', [-1.35, -.55, 1.0], [0, .15, 0]], [182, 214, 'door', [1.0, 2.5, -2.55], [0, .1, 0]], [236, LEN, 'wheel', [-84], [-.1, .1, 0]]],
  R:[[0, 0, 'body', REST(1)], [10, 10, 'body', [1.55, -.95, -.55]], [26, 26, 'body', [1.55, -.92, .6]], [44, 62, 'body', [1.55, -.98, .15]], [78, 80, 'body', [1.6, -.95, .35]],
     [100, 104, 'body', [1.6, -.75, .7]], [128, 132, 'wheel', [58], [-.2, .35, 0]], [176, 204, 'car', [1.4, 1.92, -.12], [.5, .1, .3]], [230, 238, 'wheel', [84], [-.1, .15, 0]], [253, 264, 'car', [1.86, 2.8, -.85], [-.15, .05, 0]], [282, LEN, 'wheel', [84], [-.1, .1, 0]]]
};
const FEET = {
  L:[[0, 17, 'car', [-2.34, 0, -6.44]], [34, 80, 'car', [-.78, 0, -5.12], [0, .42, 0]], [97, 146, 'car', [.56, 0, -4.66], [0, .38, -.1]], [174, LEN, 'car', [2.32, 1.3, -1.76], [-.1, .85, -.35]]],
  R:[[0, 2, 'car', [-3.16, 0, -5.86]], [18, 53, 'car', [-1.74, 0, -4.84], [0, .32, 0]], [66, 84, 'car', [-2.0, 0, -5.24], [0, .2, 0]], [124, 130, 'car', [1.62, 1.14, -2.3], [1, .55, -.1]], [152, LEN, 'car', [2.36, 1.3, -.9], [0, .14, 0]]]
};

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
const reach = s => s*s*s*(s*(s*6 - 15) + 10);                                                    // how a hand really travels: rest to rest

function wheelTurn(f) { return f < 284 ? 0 : 5*Math.sin((f - 284)/60*1.5)*clamp((f - 284)/30); }        // small corrections at the end

// A set of keys becomes something that can be posed at any frame.
function make({ LEN, PHASES, BODY, LOOK, DOOR, LEG_UP, ARM_IN, HANDS, FEET, wheelTurn, man, HINGE:hinge = HINGE, WHEEL }) {     // man(f): the torso of someone else these hands hold on to
const doorAngle = f => pchip(DOOR, 1, f);

function solve(f) {
  const [x, y, z, h, lean, tilt] = [1, 2, 3, 4, 5, 6].map(c => pchip(BODY, c, f));
  const breathe = Math.sin(f/60*1.7)*.35;
  const yaw = new THREE.Matrix4().makeBasis(V3(-Math.sin(h*D), 0, Math.cos(h*D)), V3(0, 1, 0), V3(-Math.cos(h*D), 0, -Math.sin(h*D)));
  const torso = yaw.clone().multiply(new THREE.Matrix4().makeRotationX(-(lean + breathe)*D)).multiply(new THREE.Matrix4().makeRotationZ(-tilt*D)).setPosition(x, y, z);
  const q = new THREE.Quaternion().setFromRotationMatrix(torso), qi = q.clone().invert(), at = (px, py, pz) => V3(px, py, pz).applyMatrix4(torso);
  const pelvis = new THREE.Quaternion().setFromRotationMatrix(yaw).slerp(q, .35);                 // hips follow the chest only partly
  const th = doorAngle(f)*D, turn = wheelTurn(f), out = { door:th, wheel:turn*D, parts:{}, slide:{} };

  const world = (k) => {
    const p = k[3];
    if (k[2] === 'car') return V3(...p);
    if (k[2] === 'body') return V3(p[0], p[1], -p[2]).applyQuaternion(q).add(V3(x, y, z));        // [right, up, forward]
    if (k[2] === 'man') return V3(...p).applyMatrix4(man(f));
    if (k[2] === 'door') { const dx = p[0] - hinge[0], dz = p[2] - hinge[1], c = Math.cos(th), s = Math.sin(th); return V3(hinge[0] + dx*c - dz*s, p[1], hinge[1] + dx*s + dz*c); }
    const W = WHEEL || CARRO.WHEEL, a = (p[0] + turn)*D;                                                  // wheel: degrees from the top
    return V3(-.12, Math.cos(a)*W.r, Math.sin(a)*W.r).applyEuler(new THREE.Euler(0, 0, W.tilt)).add(V3(...W.at));
  };
  const contact = keys => {
    let i = 0; while (i < keys.length - 1 && f >= keys[i + 1][0]) i++;
    const a = keys[i], n = keys[i + 1]; if (!n || f <= a[1]) return world(a);
    const s = clamp((f - a[1])/(n[0] - a[1])), e = reach(s), arc = n[4] || [0, 0, 0], up = Math.sin(Math.PI*Math.pow(e, n[5] || 1));
    return world(a).lerp(world(n), e).add(V3(arc[0]*up, arc[1]*up, arc[2]*up));
  };
  // a limb: from its anchor on the body to the hand / foot. Shortest turn from hanging straight down.
  const limb = (name, anchor, end, base, long) => {
    const dir = end.clone().sub(anchor), d = dir.length(); dir.divideScalar(d);
    const r = new THREE.Quaternion().setFromUnitVectors(V3(0, -1, 0).applyQuaternion(base), dir).multiply(base);
    out.parts[name] = new THREE.Matrix4().compose(end.clone().addScaledVector(dir, -1), r, V3(1, 1, 1)); out.slide[name] = d - long;
    return r;
  };
  out.parts.Torso = torso;
  const up = pchip(LEG_UP, 1, f);
  for (const [s, k] of [[-1, 'L'], [1, 'R']]) {
    limb(k === 'L' ? 'Left Arm' : 'Right Arm', at(s*(1.5 - pchip(ARM_IN, s < 0 ? 1 : 2, f)), .5, 0), contact(HANDS[k]), q, 1.5);
    const hip = at(s*.5, -1 + up, 0).lerp(V3(s*.5, -1 + up, 0).applyQuaternion(pelvis).add(V3(x, y, z)), .5);
    const sole = contact(FEET[k]), name = k === 'L' ? 'Left Leg' : 'Right Leg'; let foot = sole.clone();
    for (let i = 0; i < 3; i++) { const r = limb(name, hip, foot, pelvis, 2), ex = V3(1, 0, 0).applyQuaternion(r), ez = V3(0, 0, 1).applyQuaternion(r); foot.y = sole.y + .5*(Math.abs(ex.y) + Math.abs(ez.y)); }   // its lowest corner touches, never sinks
    limb(name, hip, foot, pelvis, 2);
  }
  // head: on the neck, turned to what it looks at, inside a human range
  const look = V3(pchip(LOOK, 1, f), pchip(LOOK, 2, f), pchip(LOOK, 3, f)).sub(at(0, 1.6, 0)).applyQuaternion(qi);
  const t = clamp(Math.atan2(-look.x, -look.z), -62*D, 62*D), n = clamp(Math.atan2(look.y, Math.hypot(look.x, look.z)), -20*D, 26*D);
  const hq = q.clone().multiply(new THREE.Quaternion().setFromEuler(new THREE.Euler(n, t, tilt*.45*D, 'YXZ')));
  out.parts.Head = new THREE.Matrix4().compose(at(0, 1, 0).add(V3(0, .5, 0).applyQuaternion(hq)), hq, V3(1, 1, 1));
  return out;
}
// The seat moves the root in the game: joints relative to a root that follows BODY's place and heading.
function root(f) { const h = pchip(BODY, 4, f)*D; return new THREE.Matrix4().makeBasis(V3(-Math.sin(h), 0, Math.cos(h)), V3(0, 1, 0), V3(-Math.cos(h), 0, -Math.sin(h))).setPosition(pchip(BODY, 1, f), pchip(BODY, 2, f), pchip(BODY, 3, f)); }
return { LEN, PHASES, BODY, LOOK, DOOR, LEG_UP, HANDS, FEET, ARM_IN, solve, root, doorAngle, wheelTurn };
}
return { ...make({ LEN, PHASES, BODY, LOOK, DOOR, LEG_UP, ARM_IN, HANDS, FEET, wheelTurn }), make, REST, LOOK, DOOR, LEG_UP };
})();
