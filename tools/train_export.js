// Exports the voxel train of ui/mockups/trem/index.html to builders/train/train.json
// (every box with its group, local CFrame, size, colour and kind; signs; lights; door leaves; wheels).
// Usage: THREE_JS=<path to three r128 three.min.js> node tools/train_export.js builders/train/train.json
// Needs Playwright with Chromium. Then run tools/train_build.py to build the train in the place.
const { chromium } = require('playwright');
const fs = require('fs');
(async () => {
  const b = await chromium.launch({ args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'] });
  const p = await b.newPage({ viewport:{ width:800, height:500 } });
  const errs = []; p.on('pageerror', e => errs.push(e.message));
  await p.route('**/three.min.js', r => r.fulfill({ body: fs.readFileSync(process.env.THREE_JS), contentType:'application/javascript' }));
  await p.goto('file://' + require('path').resolve(__dirname, '../ui/mockups/trem/index.html'));
  await p.waitForFunction(() => window.__train, null, { timeout: 20000 });
  const data = await p.evaluate(() => {
    const { train, doorLeaves, wheels, roofGroups, headLights, tailLights, warnLights } = window.__train;
    const T3 = THREE;
    const r3 = v => Math.round(v * 1000) / 1000;
    const toRGB = c => { const s = c.clone().convertLinearToSRGB(); return [s.r, s.g, s.b].map(v => Math.max(0, Math.min(255, Math.round(v * 255)))); };
    const out = [];
    for (const car of train.children.filter(c => c.isGroup && c.children.length > 5)) {
      car.updateMatrixWorld(true);
      const inv = new T3.Matrix4().copy(car.matrixWorld).invert();
      const rec = { name: car.name || '', pivot: [car.position.x, car.position.y, car.position.z, car.rotation.y], parts: [], signs: [], lights: [], leaves: [], wheels: [] };
      // which group a mesh belongs to
      const leafOf = new Map(), wheelOf = new Map();
      doorLeaves.forEach(d => { if (d.g.parent === car) { leafOf.set(d.g, rec.leaves.length); rec.leaves.push({ dir: d.dir, base: [d.g.position.x, d.g.position.y, d.g.position.z] }); } });
      wheels.forEach(w => { if (w.g.parent === car) { wheelOf.set(w.g, rec.wheels.length); rec.wheels.push({ base: [w.g.position.x, w.g.position.y, w.g.position.z] }); } });
      const roofSet = new Set(roofGroups);
      const lampKind = m => headLights.includes(m) ? 'Head' : tailLights.includes(m) ? 'Tail' : warnLights.includes(m) ? 'Warn' : 'Lamp';
      const M = new T3.Matrix4(), P = new T3.Vector3(), Q = new T3.Quaternion(), Sc = new T3.Vector3(), C = new T3.Color();
      const groupOf = obj => { let o = obj.parent; while (o && o !== car) { if (leafOf.has(o)) return ['L', leafOf.get(o), o]; if (wheelOf.has(o)) return ['W', wheelOf.get(o), o]; if (roofSet.has(o)) return ['R', 0, null]; o = o.parent; } return ['B', 0, null]; };
      const push = (obj, matWorld, color, kind, extra) => {
        const [g, gi, gobj] = groupOf(obj);
        // leaves and wheels: coordinates local to their own group; the rest local to the car
        const base = gobj ? new T3.Matrix4().copy(gobj.matrixWorld).invert() : inv;
        M.multiplyMatrices(base, matWorld); M.decompose(P, Q, Sc);
        rec.parts.push(Object.assign({ g, gi, k: kind, p: [r3(P.x), r3(P.y), r3(P.z)], q: [r3(Q.x), r3(Q.y), r3(Q.z), r3(Q.w)], s: [r3(Math.abs(Sc.x)), r3(Math.abs(Sc.y)), r3(Math.abs(Sc.z))], c: color }, extra || {}));
      };
      car.traverse(obj => {
        if (obj.isInstancedMesh) {
          const metal = obj.material.metalness > .2;
          for (let i = 0; i < obj.count; i++) {
            obj.getMatrixAt(i, M); const mw = new T3.Matrix4().multiplyMatrices(obj.matrixWorld, M);
            obj.getColorAt(i, C);
            push(obj, mw, toRGB(C), metal ? 'metal' : 'plastic');
          }
        } else if (obj.isMesh && obj.geometry.type === 'PlaneGeometry') {
          const mw = new T3.Matrix4().multiplyMatrices(inv, obj.matrixWorld); mw.decompose(P, Q, Sc);
          const w = obj.geometry.parameters.width, h = obj.geometry.parameters.height;
          const [g] = groupOf(obj);
          rec.signs.push({ g, p: [r3(P.x), r3(P.y), r3(P.z)], q: [r3(Q.x), r3(Q.y), r3(Q.z), r3(Q.w)], w, h, sign: obj.userData.sign });
        } else if (obj.isMesh) {
          const m = obj.material;
          if (m.transparent) push(obj, obj.matrixWorld, toRGB(m.color), 'glass', { t: 1 - m.opacity });
          else if (m.emissiveIntensity !== undefined && m.emissive && (m.emissive.r + m.emissive.g + m.emissive.b) > 0) push(obj, obj.matrixWorld, toRGB(m.color), 'neon', { lamp: lampKind(obj) });
          else push(obj, obj.matrixWorld, m.map ? [108, 112, 114] : toRGB(m.color), 'plastic', m.map ? { floor: true } : {});
        } else if (obj.isPointLight) {
          const v = obj.getWorldPosition(new T3.Vector3()).applyMatrix4(inv);
          rec.lights.push({ p: [r3(v.x), r3(v.y), r3(v.z)], range: obj.distance });
        }
      });
      out.push(rec);
    }
    return out;
  });
  fs.writeFileSync(process.argv[2], JSON.stringify(data));
  console.log(JSON.stringify(errs), data.map(c => [c.pivot, c.parts.length, c.signs.length, c.lights.length, c.leaves.length, c.wheels.length]));
  await b.close();
})();
