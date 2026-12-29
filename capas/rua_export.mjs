// The street's detailed models (ui/mockups/props) as rows for kit.py: pos3 quat4 size3 rgb3 0 kind mat; paint = -shade in r.
// node capas/rua_export.mjs  ->  capas/material/rua.json
import fs from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url)), dir = path.join(here, '../ui/mockups/props');
const [v, s] = await Promise.all(['veiculos.js', 'rua.js'].map(f => import('file://' + path.join(dir, f)))); const out = {};
for (const [name, f] of [...['van', 'truck', 'bus'].map(n => [n, v[n]]), ...['lamp', 'traffic', 'busStop', 'newsstand', 'bench', 'bin', 'hydrant', 'sign'].map(n => [n, s[n]])]) {
  const K = f(); out[name] = K.blocks.map(o => { const g = K.groups[o.g] || [0, 0, 0], c = o.c.p ? [-o.c.p, 0, 0] : [o.c >> 16 & 255, o.c >> 8 & 255, o.c & 255].map(x => x/255);
    return [...o.p.map((x, i) => x + g[i]), ...(o.q || [0, 0, 0, 1]), ...o.s, ...c, 0, o.k === 'c' ? 2 : o.k === 'w' ? 3 : 0, o.lamp ? 10 : o.m === 'G' ? 9 : o.m === 'V' ? 0 : 5].map(x => Math.round(x*1e4)/1e4); }); console.log(name, out[name].length);
}
fs.writeFileSync(path.join(here, 'material/rua.json'), JSON.stringify(out));
