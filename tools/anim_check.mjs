// Checks the ways in, out and the theft of van, truck and bus (ui/mockups/veiculos/) without a browser.
// Usage: node tools/anim_check.mjs [van,truck,bus] [v|n] [entrar,sair,roubar,motorista]   (v = every overlap, not only the largest)
// slides, speeds, seams, feet, and body blocks inside vehicle blocks
import * as THREE from '../docs/animacoes/three.module.min.js';
import * as V from '../ui/mockups/props/veiculos.js';
import fs from 'fs';
globalThis.THREE = THREE;
const U = new URL('../ui/mockups/', import.meta.url).pathname, src = ['carro/entrar.js', 'veiculos/poses.js', 'veiculos/roubar.js'].map(f => fs.readFileSync(U + f, 'utf8')).join('\n');
const { P, E } = new Function('THREE', src + '\nreturn {P:VEICULOS, E:ENTRAR};')(THREE);
const only = process.argv[2] ? process.argv[2].split(',') : ['van', 'truck', 'bus'], verbose = process.argv[3] === 'v';
const SIZE = { Torso:[2, 2, 1], Head:[1.2, 1.2, 1.2], 'Left Arm':[1, 2, 1], 'Right Arm':[1, 2, 1], 'Left Leg':[1, 2, 1], 'Right Leg':[1, 2, 1] };
const obb = (m, h) => { const e = m.elements; return { c:[e[12], e[13], e[14]], a:[0, 4, 8].map(i => { const l = Math.hypot(e[i], e[i + 1], e[i + 2]); return [e[i]/l, e[i + 1]/l, e[i + 2]/l]; }), h }; };
const dot = (a, b) => a[0]*b[0] + a[1]*b[1] + a[2]*b[2], cross = (a, b) => [a[1]*b[2] - a[2]*b[1], a[2]*b[0] - a[0]*b[2], a[0]*b[1] - a[1]*b[0]];
function depth(A, B) { const d = [0, 1, 2].map(i => B.c[i] - A.c[i]); let min = 9; const ax = [...A.a, ...B.a]; for (const x of A.a) for (const y of B.a) { const c = cross(x, y), l = Math.hypot(...c); if (l > .05) ax.push(c.map(v => v/l)); }
  for (const n of ax) { const r = A.h.reduce((s, h, i) => s + h*Math.abs(dot(A.a[i], n)), 0) + B.h.reduce((s, h, i) => s + h*Math.abs(dot(B.a[i], n)), 0), o = r - Math.abs(dot(d, n)); if (o <= 0) return 0; min = Math.min(min, o); } return min; }
const toV = new THREE.Matrix4().set(0, 0, 1, 0, 0, 1, 0, 0, -1, 0, 0, 0, 0, 0, 0, 1);                       // solver space -> vehicle space (x = right, -z = forward)
const ways = (process.argv[4] || 'entrar,sair,roubar,motorista').split(',');
for (const k of only) for (const way of ways) {
  const clip = way === 'motorista' ? { ...P[k].roubar.man, solve:f => ({ ...P[k].roubar.man.solve(f), door:P[k].roubar.doorAngle(f)*Math.PI/180 }) } : P[k][way], model = V[k](), hits = {}, slide = {}, speed = {}, turn = {}, fixed = [], moving = [];
  for (const b of model.blocks) { if (b.lamp && b.s[0]*b.s[1]*b.s[2] < .01) continue; const q = new THREE.Quaternion(...(b.q || [0, 0, 0, 1])), m = new THREE.Matrix4().compose(new THREE.Vector3(...b.p), q, new THREE.Vector3(1, 1, 1)), h = b.s.map(v => v/2), g = b.g || ''; if (/^(door$|leafA)/.test(g)) moving.push({ g, m, h }); else { const o = model.groups[g]; if (o) m.premultiply(new THREE.Matrix4().makeTranslation(...o)); fixed.push({ o:obb(m, h), n:`${b.p.map(v => v.toFixed(1))}|${b.s.map(v => v.toFixed(1))}` }); } }
  let last = null;
  for (let f = 0; f <= clip.LEN; f += 1) {
    const r = clip.solve(f), now = {};
    for (const n in r.slide) { const s = r.slide[n], t = slide[n] ||= [9, 0, -9, 0]; if (s < t[0]) t[0] = s, t[1] = f; if (s > t[2]) t[2] = s, t[3] = f; }
    const list = f % 2 ? [] : fixed.concat(moving.map(b => { const M = new THREE.Matrix4().makeTranslation(...model.groups[b.g]); const a = b.g === 'door' ? -r.door : b.g.endsWith('0') ? -r.door : r.door; M.multiply(new THREE.Matrix4().makeRotationY(b.g === 'door' ? -r.door*1 : a)).multiply(b.m); return { o:obb(M, b.h), n:b.g + ' ' + b.h.map(v => (v*2).toFixed(1)) }; }));
    for (const n in r.parts) {
      const m = toV.clone().multiply(r.parts[n]), p = new THREE.Vector3(), q = new THREE.Quaternion(); m.decompose(p, q, new THREE.Vector3()); now[n] = { p, q };
      if (last) { const v = p.distanceTo(last[n].p), w = 2*Math.acos(Math.min(1, Math.abs(q.dot(last[n].q))))*57.3; const a = speed[n] ||= [0, 0], b = turn[n] ||= [0, 0]; if (v > a[0]) a[0] = v, a[1] = f; if (w > b[0]) b[0] = w, b[1] = f; }
      if (f % 2) continue; const B = obb(m, SIZE[n].map(v => v/2 - .06));
      for (const o of list) { const d2 = Math.hypot(o.o.c[0] - B.c[0], o.o.c[1] - B.c[1], o.o.c[2] - B.c[2]), R = Math.hypot(...o.o.h) + Math.hypot(...B.h); if (d2 > R) continue; const d = depth(B, o.o); if (d > .12) { const h = hits[n + ' × ' + o.n] ||= { a:f, z:f, d:0 }; h.z = f; if (d > h.d) h.d = d, h.f = f; } }
    }
    if (way === 'roubar' && !(f % 2)) { const m = P[k].roubar.man.solve(f).parts; for (const n in r.parts) for (const q in m) { const d = depth(obb(r.parts[n], SIZE[n].map(v => v/2 - .06)), obb(m[q], SIZE[q].map(v => v/2 - .06))); if (d > .12) { const h = hits[n + ' × MAN ' + q] ||= { a:f, z:f, d:0 }; h.z = f; if (d > h.d) h.d = d, h.f = f; } } }
    last = now;
  }
  console.log(`\n== ${k} ${way} (${clip.LEN})`);
  console.log(' limbs', Object.entries(slide).map(([n, s]) => `${n.replace(/(\w)\w+ /, '$1')} ${s[0].toFixed(2)}@${s[1]}..${s[2].toFixed(2)}@${s[3]}`).join('  '));
  console.log(' turn°/f', Object.entries(turn).map(([n, s]) => `${n.replace(/(\w)\w+ /, '$1')} ${s[0].toFixed(1)}@${s[1]}`).join('  '), '| studs/f', Math.max(...Object.values(speed).map(s => s[0])).toFixed(2));
  const list = Object.entries(hits).sort((a, b) => b[1].d - a[1].d); for (const [n, h] of list.slice(0, verbose ? 60 : 14)) console.log(`  ${h.d.toFixed(2)} f${h.a}-${h.z} (max ${h.f}) ${n}`);
}
if (!process.argv[2]) { const s = {}; global.CARRO = { WHEEL:{ at:[1.66, 3.24, -1.25], r:.52, tilt:-.42 } }; for (let f = 0; f <= E.LEN; f++) { const r = E.solve(f); for (const n in r.slide) { const t = s[n] ||= [9, -9]; t[0] = Math.min(t[0], r.slide[n]); t[1] = Math.max(t[1], r.slide[n]); } } console.log('\ncarro (aprovado)', JSON.stringify(s, (k, v) => typeof v === 'number' ? +v.toFixed(2) : v)); }
