// After the cut: Charlie on his knees with Mystic Bê in his arms. One take, t in seconds from the cut.
import * as T from 'three'; import { V, clamp, lerp, smooth, hash } from './world.js'; import { still, keys, compose, poseOf, mixPose } from './actors.js';
const D = Math.PI/180; export const PLACE = V(125, .4, 190), YAW = 210.5*D;
export const E = { look:3.4, raise:6.2, touch:8.4, slip:14.2, fall:15.4, dead:16.6, bow:18.2, cry:19.6, away:22.3, end:35.5 };
const local = (x, y, z) => V(x, y, z).applyAxisAngle(V(0, 1, 0), YAW).add(PLACE);
const legs = { LL:{ raise:-88, spread:3, up:-.52, forward:.1, root:1, hips:0 }, RL:{ raise:6, spread:12, forward:1.15, up:1.0, right:.15, root:1, ground:1, hips:0 } }, arms = { RA:{ raise:55, swing:18, spread:4 }, LA:{ raise:60, swing:12, spread:6 } };
const kneel = still({ T:{ up:-1.02, lean:5, twist:8 }, H:{ nod:14 }, ...arms, ...legs }), bowed = still({ T:{ up:-1.08, lean:19, twist:12, forward:.1 }, H:{ nod:26, tilt:-4 }, ...arms, ...legs });
const lying = still({ T:{}, H:{ nod:4 }, RA:{ raise:26, swing:24, spread:-4, forward:.3 }, LA:{ raise:16, spread:7 }, RL:{ raise:60, spread:3 }, LL:{ raise:50, spread:5 } });
export function farewell(t, charlie, be, tears) {
  const e = E, breath = Math.sin(t*2.1)*.5 + .5, bow = smooth(e.bow, e.bow + 2.6, t), cry = smooth(e.cry, e.cry + 1.6, t), sob = cry*(Math.max(0, Math.sin(t*5.3))**2*.7 + Math.max(0, Math.sin(t*3.1 + 1))**3*.6 + .12*Math.sin(t*17)), dead = smooth(e.slip, e.dead, t);
  const cp = mixPose(poseOf(kneel, 0), poseOf(bowed, 0), bow); cp.T.p.y += .03*breath*(1 - cry) + sob*.075; cp.T.q.multiply(new T.Quaternion().setFromAxisAngle(V(1, 0, 0), -sob*.045)); charlie.place(PLACE, YAW).pose(cp);
  // the body in his arms: head to his left, legs over his right knee, chest up
  const th = lerp(47, 41, dead)*D, ph = lerp(4, -6, dead)*D, u = V(-Math.cos(th), Math.sin(th), .06).normalize(), f0 = V(Math.sin(th)*Math.cos(ph), Math.cos(th)*Math.cos(ph), Math.sin(ph)), x = u.clone().cross(f0).normalize(), f = x.clone().cross(u), R = new T.Matrix4().makeBasis(x, u, f), q = new T.Quaternion().setFromAxisAngle(V(0, 1, 0), YAW).multiply(new T.Quaternion().setFromRotationMatrix(R));
  const mid = local(-.05, 2.12 - .06*dead - .04*bow + .02*breath*(1 - dead) + sob*.05, -1.95 + .06*bow); be.root.quaternion.copy(q); be.root.position.copy(mid).sub(V(0, 1.65, 0).applyQuaternion(q)); be.pose(poseOf(lying, 0));
  charlie.look(be.at('H', 0, .9, .3), .72 + .1*bow, 58, 0); charlie.n.H.rotateX(-.04*sob); charlie.n.H.rotateZ(.035*Math.sin(t*3.1)*cry); charlie.n.H.updateMatrixWorld(true);
  // his head: away at first, turns to Charlie, and rolls back at the end
  const look = smooth(e.look, e.look + 1.8, t); be.look(charlie.at('H', 0, 1.1, .8), look*.62, 80, 0); const roll = smooth(e.fall - .1, e.dead + .3, t); if (roll) be.n.H.quaternion.slerp(new T.Quaternion().setFromEuler(new T.Euler(-.30, .34, .16, 'YXZ')), roll); be.n.H.updateMatrixWorld(true);
  const weak = (1 - dead)*(.012*Math.sin(t*9) + .006*Math.sin(t*23));
  // the hand goes up to the cheek, strokes it slowly, loses strength and drops
  const up = smooth(e.raise, e.touch, t), stroke = smooth(e.touch, e.touch + 1.7, t) - smooth(e.touch + 2, e.touch + 3.8, t)*.9 + smooth(e.touch + 4, e.slip, t)*.6, down = smooth(e.slip, e.fall + .45, t);
  const P = tears.path[-1], g = lerp(3.4, 8.6, stroke), gi = Math.floor(g), cl = P[gi].clone().lerp(P[gi + 1], g - gi), cheek = charlie.at('H', cl.x - .04, cl.y, cl.z + .05), restH = be.at('LA', .0, -1.1, 0), hang = be.at('T', .85, -1.2, -.75), out = charlie.at('T', -1.1, .3, 2.6).sub(charlie.at('T', 0, 0, 1)).multiplyScalar(.3);
  const mid2 = restH.clone().lerp(cheek, .5).add(out), path = w => restH.clone().lerp(mid2, w).lerp(mid2.clone().lerp(cheek, w), w); let hand = path(up); hand.y += weak*up;
  if (down > 0) { const g = down*down*(1.6 - .6*down), m = cheek.clone().lerp(hang, .5).add(out); hand = cheek.clone().lerp(m, g).lerp(m.lerp(hang, g), g); }
  if (up > 0) be.reach('LA', hand, Math.max(up, .001), { len:1.12, x:.02, max:1.0 });
  charlie.reach('LA', be.at('T', .1, .5, -.40), 1, { max:.95 }); charlie.reach('RA', be.at('RL', 0, -.55, 0).add(V(0, -.8, 0)), 1, { max:.9 });
  return { shut:clamp(blink(t, [2.2, 7.1, 11.8]) + smooth(e.bow + .6, e.bow + 2.2, t)*.92), cry, sob, dead, lids:clamp(.3 + .12*Math.sin(t*.9) + blink(t, [1.4, 2.9, 5.4, 10.6, 12.9]) + .3*smooth(e.touch + 3, e.slip, t) + smooth(e.fall - .3, e.dead - .1, t)), touch:hand.distanceTo(cheek), arm:be.at('LA', .02, -1.12, 0).distanceTo(hand) };
}
const blink = (t, at) => at.reduce((s, a) => s + Math.max(0, 1 - Math.abs(t - a)/.13), 0);
