// docs/animacoes/webman_clips.js (his page, after the pass that stands him upright) -> game/ReplicatedStorage/Shared/Combat/WebManClips.luau
// node tools/webman_clips.mjs [list]
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { pack } from './clip_pack.mjs';

const root = path.join(path.dirname(new URL(import.meta.url).pathname), '..');
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'clips-'));
fs.writeFileSync(path.join(dir, 'package.json'), '{"type":"module"}');
for (const f of ['briga_clips.js', 'passo.js', 'golpe.js', 'fluxo.js', 'webman_m1.js', 'prumo.js', 'colorado.js', 'webman_clips.js', 'three.module.min.js']) fs.copyFileSync(path.join(root, 'docs/animacoes', f), path.join(dir, f));
const { CLIPS } = await import(pathToFileURL(path.join(dir, 'webman_clips.js')).href);
const own = Object.entries(CLIPS).filter(([id]) => id.startsWith('web_'));
if (process.argv[2] === 'list') { for (const [id, c] of own) console.log(id, c.len, 'hit', c.hit ?? '-', 'hold', c.hold ?? '-', c.loop ? 'loop' : '', c.keys.length); process.exit(); }

pack(Object.fromEntries(own), { root, name: 'WebManClips', tool: 'webman_clips.mjs', from: 'docs/animacoes/webman_clips.js', about: 'Web-Man: how he stands, his combos, the web, and his four abilities on the street and in the air.' });
