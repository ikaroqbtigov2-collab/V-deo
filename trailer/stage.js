// Everything that is on set for both takes: the city whole and in ruins, the light, the cast.
import * as T from 'three'; import { Film, blocks, sky, U, S, V, smooth, clamp, lerp } from './world.js'; import { Actor, loadClips } from './actors.js';
const buf = async f => new Float32Array(await (await fetch(f)).arrayBuffer()), json = async f => (await fetch(f)).json();
export const scene = new T.Scene(), cam = new T.PerspectiveCamera(50, 16/9, .3, 4000), prev = cam.clone(), q = new URLSearchParams(location.search), only = q.get('only');
export const cast = { charlie:new Actor('charlie', 'Ima_Charlie'), be:new Actor('be', 'Mystic_Be', { k:.55 }), fulgor:new Actor('fulgor', 'Fulgor'), calvo:new Actor('calvo', 'Calvo'), preso:new Actor('preso', 'Prisioneiro'), masc:new Actor('masc', 'Mascarado'), inv:new Actor('inv', 'Invasor') };
export const set = { fires:[], json, buf };
export async function build(W, takes = '12') {
  const H = Math.round(W*9/16); set.film = new Film(W, H, document.getElementById('c')); scene.add(sky); await loadClips();
  const sun = set.sun = new T.DirectionalLight(0xffffff, 3); sun.castShadow = true; sun.shadow.mapSize.set(4096, 4096); sun.shadow.bias = -.00006; sun.shadow.normalBias = .07; sun.shadow.camera.near = 1; set.hemi = new T.HemisphereLight(0xffffff, 0x888888, 1); scene.add(sun, sun.target, set.hemi);
  if (takes.includes('1')) { set.city = blocks(await buf('/data/city.bin'), 180); scene.add(set.city); } if (takes.includes('2')) { set.ruin = blocks(await buf('/data/ruin.bin'), 180); scene.add(set.ruin); }
  set.fires = await json('/data/fires.json'); for (const a of Object.values(cast)) { await a.load(); a.root.visible = false; scene.add(a.root); }
}
const LOOK = {
  day:{ el:30, az:183.2, sun:[1.9, 1.32, .8], zen:[.09, .18, .35], hor:[.56, .56, .57], glow:[0, 0, 0], fog:[.0008, .004, 0, .9], cloud:[.4, .32, 1, .5], light:[1, .86, .68], power:3.8, up:[.6, .72, .95], down:[.44, .38, .32], fill:1.25, ruin:0 },
  dusk:{ el:9.5, az:152, sun:[1.5, .6, .24], zen:[.045, .05, .072], hor:[.4, .2, .125], glow:[.5, .16, .04], fog:[.0017, .004, 0, .94], cloud:[.3, .4, 1, .55], light:[1, .52, .27], power:2.3, up:[.5, .43, .47], down:[.3, .17, .11], fill:1.05, ruin:1 }
};
export function light(name, at, half, o = {}) {
  const L = { ...LOOK[name], ...o }, el = L.el*Math.PI/180, az = L.az*Math.PI/180, d = U.uSun.value.set(Math.cos(el)*Math.sin(az), Math.sin(el), Math.cos(el)*Math.cos(az)), sun = set.sun, c = sun.shadow.camera;
  // the shadow map moves in whole steps of its own grid, or its edges crawl
  const m = new T.Matrix4().lookAt(d, V(0, 0, 0), V(0, 1, 0)), inv = m.clone().invert(), step = 2*half/4096, p = at.clone().applyMatrix4(inv); p.x = Math.round(p.x/step)*step; p.y = Math.round(p.y/step)*step; p.applyMatrix4(m);
  sun.position.copy(d).multiplyScalar(520).add(p); sun.target.position.copy(p); c.left = c.bottom = -half; c.right = c.top = half; c.far = 1100; c.updateProjectionMatrix(); sun.color.setRGB(...L.light); sun.intensity = L.power; set.hemi.color.setRGB(...L.up); set.hemi.groundColor.setRGB(...L.down); set.hemi.intensity = L.fill;
  U.uSunC.value.setRGB(...L.sun); U.uZen.value.setRGB(...L.zen); U.uHor.value.setRGB(...L.hor); U.uGlow.value.setRGB(...L.glow); U.uFog.value.set(...L.fog); U.uCloud.value.set(...L.cloud); U.uRuin.value = L.ruin; if (set.city) set.city.visible = !L.ruin; if (set.ruin) set.ruin.visible = !!L.ruin;
}
export function aim(c, p, l, fov, roll = 0) { c.position.copy(p); c.fov = fov; c.updateProjectionMatrix(); c.up.set(0, 1, 0); c.lookAt(l); if (roll) c.rotateZ(roll); c.updateMatrixWorld(true); }
export { U, S, V, smooth, clamp, lerp };
