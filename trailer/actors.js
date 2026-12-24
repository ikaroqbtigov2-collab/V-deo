// The rigs (models/rigs), posed the way the game poses them: R6 clips, plus hands that reach a point.
import * as T from 'three'; import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js'; import { V, clamp, lerp, smooth, dress, U } from './world.js';
const D = Math.PI/180, PARTS = ['T', 'H', 'RA', 'LA', 'RL', 'LL'], NODE = { T:'Torso', H:'Head', RA:'Right_Arm', LA:'Left_Arm', RL:'Right_Leg', LL:'Left_Leg' }, SIDE = { RA:1, LA:-1, RL:1, LL:-1 };
const SOCK = { H:[0, 1, 0], RA:[1, .5, 0], LA:[-1, .5, 0], RL:[1, -1, 0], LL:[-1, -1, 0] };
const mat = () => new T.Matrix4(), mv = (x, y, z) => mat().makeTranslation(x, y, z), rx = a => mat().makeRotationX(a), ry = a => mat().makeRotationY(a), rz = a => mat().makeRotationZ(a);
export let CLIPS; export const loadClips = async () => { CLIPS = await (await fetch('/data/clips.json')).json(); for (const c of Object.values(CLIPS)) prep(c); };

// keys -> channels, monotone cubic, never past a key
function prep(c) {
  const keys = c.loop && c.keys.at(-1).f === c.len ? c.keys.slice(0, -1) : c.keys, n = keys.length, fs = keys.map(k => k.f); c.tr = {};
  for (const p of PARTS) { c.tr[p] = {}; const names = new Set(keys.flatMap(k => Object.keys(k.p[p] || {}))); for (const ch of names) {
    const vs = keys.map(k => k.p[p]?.[ch] ?? (ch === 'hips' ? .35 : 0)), ms = vs.map((v, i) => { if (!c.loop && (i === 0 || i === n - 1)) return 0; const a = (i + n - 1) % n, b = (i + 1) % n, h0 = fs[i] - fs[a] + (i === 0 ? c.len : 0), h1 = fs[b] - fs[i] + (i === n - 1 ? c.len : 0), d0 = (v - vs[a])/h0, d1 = (vs[b] - v)/h1; return d0*d1 > 0 ? 3*(h0 + h1)/((2*h1 + h0)/d0 + (h1 + 2*h0)/d1) : 0; });
    c.tr[p][ch] = f => { if (c.loop) f = ((f % c.len) + c.len) % c.len; else f = clamp(f, fs[0], fs[n - 1]); let i = n - 1; while (i > 0 && fs[i] > f) i--; const j = i + 1 < n ? i + 1 : c.loop ? 0 : i; if (j === i) return vs[i]; const h = fs[j] - fs[i] + (j <= i ? c.len : 0), s = (f - fs[i])/h, s2 = s*s, s3 = s2*s; return (2*s3 - 3*s2 + 1)*vs[i] + (s3 - 2*s2 + s)*h*ms[i] + (-2*s3 + 3*s2)*vs[j] + (s3 - s2)*h*ms[j]; };
  } }
  return c;
}
export const keys = (...k) => prep({ len:k.at(-1)[0]*60, loop:false, keys:k.map(([t, p]) => ({ f:t*60, p })) });
export const still = p => keys([0, p], [1, p]);
const sample = (c, f) => { const e = {}; for (const p of PARTS) { e[p] = {}; for (const ch in c.tr[p]) e[p][ch] = c.tr[p][ch](f); } return e; };
const slide = v => mv(v.right || 0, v.up || 0, -(v.forward || 0)), body = (y, p, t) => ry((y || 0)*D).multiply(rx(-(p || 0)*D)).multiply(rz(-(t || 0)*D));
const limb = (p, v) => { const s = SIDE[p]; return ry((v.swing || 0)*s*D).multiply(rx((v.raise || 0)*D)).multiply(rz((v.spread || 0)*s*D)).multiply(ry((v.twist || 0)*s*D)); };
const PQ = m => { const p = V(), q = new T.Quaternion(), s = V(); m.decompose(p, q, s); return { p, q }; };
export function compose(e) {
  const t = slide(e.T).multiply(body(e.T.twist, e.T.lean, e.T.tilt)), o = { T:PQ(t) }; o.H = PQ(mv(...SOCK.H).multiply(slide(e.H)).multiply(body(e.H.turn, e.H.nod, e.H.tilt)));
  for (const p of ['RA', 'LA']) o[p] = PQ(mv(...SOCK[p]).multiply(slide(e[p])).multiply(limb(p, e[p])));
  for (const p of ['RL', 'LL']) { const v = e[p], turn = limb(p, v); let L = PQ(t.clone().multiply(mv(...SOCK[p])).multiply(slide(v)).multiply(turn)); const rw = clamp(v.root || 0);
    if (rw > 0) { const pel = mat().makeRotationFromQuaternion(new T.Quaternion().slerp(o.T.q, v.hips ?? .35)).setPosition(o.T.p), B = PQ(slide(v).multiply(pel).multiply(mv(...SOCK[p])).multiply(turn)); L.p.lerp(B.p, rw); L.q.slerp(B.q, rw); }
    const gw = clamp(v.ground || 0); if (gw > 0) { const sole = V(-.5*SIDE[p], -2, 0).applyQuaternion(L.q).add(L.p); L.p.y += (-3 - sole.y)*gw; } o[p] = L; }
  return o;
}
export const poseOf = (c, f) => compose(sample(typeof c === 'string' ? CLIPS[c] : c, f));
export const mixPose = (a, b, w) => { const o = {}; for (const p of PARTS) o[p] = { p:a[p].p.clone().lerp(b[p].p, w), q:a[p].q.clone().slerp(b[p].q, w) }; return o; };

const loader = new GLTFLoader();
export class Actor {
  constructor(name, file, o = {}) { this.name = name; this.file = file; this.o = o; this.k = o.k || 1; this.root = new T.Group(); this.u = { uDirt:{ value:0 }, uFill:{ value:new T.Vector3(.0, .0, .0) }, uFillD:{ value:V(0, 0, 1) } }; }
  async load() {
    const g = await loader.loadAsync(`/rigs/${this.file}.glb`); this.model = g.scene; this.root.add(g.scene); this.n = {}; this.meshes = [];
    g.scene.traverse(x => { for (const p of PARTS) if (x.name === NODE[p]) this.n[p] = x;
      if (x.isMesh) { const s = x.material, m = new T.MeshLambertMaterial({ name:s.name, map:s.map, color:s.color, vertexColors:s.vertexColors, side:s.side, transparent:false, alphaTest:s.alphaTest || (s.transparent ? .5 : 0) }); if (s.map) s.map.anisotropy = 4; x.material = this.dress(m); x.castShadow = x.receiveShadow = true; x.frustumCulled = false; this.meshes.push(x); } });
    g.scene.updateMatrixWorld(true); this.rest = {}; for (const p of PARTS) { this.rest[p] = this.n[p].getWorldPosition(V()); } this.torsoRest = this.rest.T; this.base = this.n.T.parent; this.baseRest = this.base.getWorldPosition(V()); return this;
  }
  dress(m) { return dress(m, { key:'actor' + this.name, rim:.6, uniforms:this.u, fhead:'uniform float uDirt; uniform vec3 uFill,uFillD;', frag:'{ float n=texture2D(uNoise,vL.xy*.13+vL.z*.07).r, m=texture2D(uNoise,vL.zy*.31+.4).a; diffuseColor.rgb*=1.-uDirt*.75*smoothstep(.42,.75,n*.6+m*.4); diffuseColor.rgb=mix(diffuseColor.rgb,vec3(dot(diffuseColor.rgb,vec3(.3,.6,.1)))*vec3(.9,.82,.74),uDirt*.28); gEmit=diffuseColor.rgb*uFill*max(dot(inverseTransformDirection(normalize(vNormal),viewMatrix),uFillD)*.6+.4,0.); }' }); }
  // position of the ground under the feet, yaw (0 looks to -z), then pitch and roll about the hips, for flying
  place(p, yaw = 0, pitch = 0, roll = 0) { this.root.position.copy(p); const h = 3*this.k, q = new T.Quaternion().setFromEuler(new T.Euler(0, yaw + Math.PI, 0)).multiply(new T.Quaternion().setFromEuler(new T.Euler(pitch, 0, roll, 'YXZ'))); this.root.quaternion.copy(q); this.root.position.add(V(0, h, 0)).sub(V(0, h, 0).applyQuaternion(q)); return this; }
  pose(o) {                                             // game space (-z front) to the file's space (+z front): half a turn
    this.last = o; const k = this.k, flip = v => V(-v.x*k, v.y*k, -v.z*k), fq = q => new T.Quaternion(-q.x, q.y, -q.z, q.w), hip = V(0, 3*k, 0);
    const Tq = fq(o.T.q), Tp = flip(o.T.p).add(hip); this.n.T.position.copy(Tp).sub(this.baseRest); this.n.T.quaternion.copy(Tq);
    const off = p => this.rest[p].clone().sub(this.torsoRest).sub(V(-SOCK[p][0]*k, SOCK[p][1]*k, 0));      // a rig whose shoulder is not where the block's is
    for (const p of ['H', 'RA', 'LA']) { this.n[p].position.copy(flip(o[p].p)).add(off(p)); this.n[p].quaternion.copy(fq(o[p].q)); }
    const inv = Tq.clone().invert(); for (const p of ['RL', 'LL']) { this.n[p].position.copy(flip(o[p].p).add(hip).sub(Tp).applyQuaternion(inv)).add(off(p)); this.n[p].quaternion.copy(inv).multiply(fq(o[p].q)); }
    this.root.updateMatrixWorld(true); return this;
  }
  act(clip, f) { return this.pose(poseOf(clip, f)); }
  blend(a, fa, b, fb, w) { return this.pose(w <= 0 ? poseOf(a, fa) : w >= 1 ? poseOf(b, fb) : mixPose(poseOf(a, fa), poseOf(b, fb), w)); }
  at(p, x = 0, y = 0, z = 0) { return V(x, y, z).applyMatrix4(this.n[p].matrixWorld); }                  // a point of a part, in the world
  // the hand (the arm's lower end) goes to a world point; the shoulder slides at most `max` studs
  reach(p, w, amount = 1, o = {}) {
    const n = this.n[p], par = n.parent, len = (o.len ?? 1.42)*this.k, x = (o.x ?? -.5*SIDE[p])*this.k, t = par.worldToLocal(w.clone()), from = n.position.clone(), q0 = n.quaternion.clone(), hand = V(x, -len, 0), d = t.clone().sub(from), rest = V(x, -len, 0).normalize();
    const q = new T.Quaternion().setFromUnitVectors(rest.clone().applyQuaternion(q0), d.clone().normalize()).multiply(q0); if (o.roll) q.multiply(new T.Quaternion().setFromAxisAngle(V(0, 1, 0), o.roll)); const gap = t.clone().sub(hand.clone().applyQuaternion(q)).sub(from), max = (o.max ?? 1)*this.k; if (gap.length() > max) gap.setLength(max);
    n.quaternion.copy(q0).slerp(q, amount); n.position.copy(from).addScaledVector(gap, amount); n.updateMatrixWorld(true); return gap.length();
  }
  look(w, amount = 1, max = 75, tilt = 0) {             // the head turns to a world point
    const n = this.n.H, d = n.parent.worldToLocal(w.clone()).sub(n.position).sub(V(0, .5*this.k, 0)), yaw = clamp(Math.atan2(d.x, d.z)/D, -max, max)*D, pitch = clamp(Math.atan2(-d.y, Math.hypot(d.x, d.z))/D, -55, 60)*D; n.quaternion.slerp(new T.Quaternion().setFromEuler(new T.Euler(pitch, yaw, tilt, 'YXZ')), amount); n.updateMatrixWorld(true);
  }
}

// vehicles and people, from the game's own voxel data ------------------------------------------------------------------
export function carRows(data, paint, lit) {
  const rows = [], c = new T.Color(), P = new T.Color(paint), add = (list, off = [0, 0, 0], turn = 0) => { for (const l of list) { const v = l.slice(0, 6).map(Number); let i = 6, tok = l[i++], q = [0, 0, 0, 1], k = 0, mt = 0, glow = 0; const rest = l.slice(i), num = rest.filter(x => !isNaN(+x)).map(Number); const m = /^(.*?)([*ow]+)$/.exec(tok); if (m && m[1]) { tok = m[1]; rest.push(...m[2]); } if (rest.includes('o')) k = 2; if (rest.includes('w')) k = 3; if (rest.includes('*')) continue; if (num.length >= 4) q = num.slice(0, 4);
    if (tok[0] === 'p') { c.copy(P).multiplyScalar(+tok.slice(1)/100); mt = 5; } else if (tok === 'g') { c.set(0x1c2226); mt = 5; } else if (tok === 'h') { c.set(0xd8d2c0); mt = lit ? 3 : 0; } else if (tok === 't') { c.set(0x8c1f1a); mt = lit ? 3 : 0; } else if (tok === 'a') c.set(0xa8622a); else c.set('#' + tok);
    const s = c.clone().convertLinearToSRGB(); const p = V(v[3], v[4], v[5]); if (turn) { p.set(-p.x, p.y, -p.z); } rows.push(p.x + off[0], p.y + off[1], p.z + off[2], ...q, v[0], v[1], v[2], s.r, s.g, s.b, 0, k, mt); } };
  const d = data.detail; add(d.body); const door = { frontLeft:[-3.3, -2.35, -2.55], rearLeft:[-3.3, -2.35, .56], frontRight:[3.3, -2.35, -2.55], rearRight:[3.3, -2.35, .56] }; for (const k in door) add(d[k], door[k]); [[2.98, -1.05, -5.2], [-2.98, -1.05, -5.2], [2.98, -1.05, 4.9], [-2.98, -1.05, 4.9]].forEach((o, i) => add(d.wheel, o, i % 2)); add(d.steer, [-1.25, .89, -1.66]); return new Float32Array(rows);
}
export function kitRows(K, paint) {
  const rows = [], c = new T.Color(), P = new T.Color(paint); for (const b of K.blocks) { let mt = 0; if (b.c.p !== undefined) { c.copy(P).multiplyScalar(b.c.p); mt = 5; } else c.set(b.c); if (b.m === 'G') { c.set(0x1c262b); mt = 5; } const s = c.clone().convertLinearToSRGB(), o = b.g ? K.groups[b.g] : [0, 0, 0]; rows.push(b.p[0] + o[0], b.p[1] + o[1], b.p[2] + o[2], ...(b.q || [0, 0, 0, 1]), ...b.s, s.r, s.g, s.b, 0, b.k === 'c' ? 2 : 0, mt); } return new Float32Array(rows);
}
