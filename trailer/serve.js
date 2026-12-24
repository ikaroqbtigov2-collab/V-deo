// Serves the page and its data, and opens it in a headless browser.
const { chromium } = require('playwright'), http = require('http'), fs = require('fs'), path = require('path');
const S = process.env.TRAILER_WORK || '/tmp/claude-0/s/920044276642/scratchpad', ROOT = { three:`${S}/exp/tj/node_modules/three`, data:path.resolve(__dirname, "data"), rigs:path.resolve(__dirname, '../models/rigs'), mock:path.resolve(__dirname, '../ui/mockups') };
const TYPE = { '.js':'text/javascript', '.html':'text/html', '.json':'application/json' };
exports.open = async (query = '', log = true) => {
  const srv = http.createServer((q, r) => { const u = decodeURIComponent(q.url.split('?')[0]), [, a, ...rest] = u.split('/'), f = ROOT[a] ? path.join(ROOT[a], ...rest) : path.join(__dirname, u); if (!fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); return r.end(); } r.writeHead(200, { 'content-type':TYPE[path.extname(f)] || 'application/octet-stream' }); fs.createReadStream(f).pipe(r); });
  await new Promise(k => srv.listen(0, '127.0.0.1', k));
  const b = await chromium.launch(), p = await b.newPage(); if (log) { p.on('console', m => console.log('page:', m.text().slice(0, 1800))); p.on('pageerror', e => console.log('error:', e.message)); }
  await p.goto(`http://127.0.0.1:${srv.address().port}/index.html?${query}`); await p.waitForFunction('window.ok || window.failed', null, { timeout:110000 });
  const bad = await p.evaluate('window.failed'); if (bad) { console.log(bad); await b.close(); srv.close(); process.exit(1); }
  return { page:p, frame:async (t, f, q) => { const d = await p.evaluate(([t, q]) => shot(t, q), [t, q]); fs.writeFileSync(f, Buffer.from(d.split(',')[1], 'base64')); }, close:async () => { await b.close(); srv.close(); } };
};
