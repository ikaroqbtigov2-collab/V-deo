// The whole film: time in, picture out. The only cut is at CUT.
import { build, set, U, S } from './stage.js'; import * as A from './scene1.js'; import * as B from './scene2.js'; import { cast } from './stage.js';
const q = new URLSearchParams(location.search), W = +q.get('w') || 1280, takes = q.get('takes') || '12'; await build(W, takes); if (takes.includes('1')) await A.setup(); if (takes.includes('2')) await B.setup();
export const CUT = A.LEN, END = CUT + B.LEN, FPS = 24; let side = '';
window.info = { CUT, END, FPS }; console.log('cut', CUT, 'end', END);
window.shot = (t, o = {}) => { const s = t < CUT - 1e-6 ? 'A' : 'B', M = s === 'A' ? A : B, x = s === 'A' ? t : t - CUT; if (s !== side) { for (const a of Object.values(cast)) a.root.visible = false; A.show?.(s === 'A'); B.show?.(s === 'B'); side = s; } U.uTime.value = t; S.clear(); const r = M.frame(x, 1/FPS, o); const n = set.film.render(...r); if (o.log) console.log(t, 'sprites', n, JSON.stringify(M.note || '')); return document.getElementById('c').toDataURL(o.jpg ? 'image/jpeg' : 'image/png', .96); };
window.ok = true;
