// The same props as they are in the game today (CityKit and VehicleKit), block by block. Same axes as rua.js / veiculos.js.
import { kit, P, turn } from './bloco.js';
const METAL = 0x26282c, GLASS = 0x2c363e, TYRE = 0x232328, WHITE = 0xcecbc6, WOOD = 0x5c4432;
function vehicle(X, Y, Z, cx, cy, cz, cabZ, lift, bus) {
  const K = kit(), { at, both } = K, y = lift, c = P(1), cc = y + Y/2 + cy/2;
  at(X, Y, Z, 0, y, 0, c); at(cx, cy, cz, 0, cc, cabZ, c); at(cx - .6, cy*.6, .3, 0, cc + .2, cabZ - cz/2 - .1, GLASS); at(cx - .6, cy*.6, .3, 0, cc + .2, cabZ + cz/2 + .1, GLASS);
  both(s => { at(.3, cy*.55, cz - 1.6, s*(cx/2 + .1), cc + .2, cabZ, GLASS); for (const z of [-1, 1]) K.cyl('x', bus ? 3.6 : 2.8, 1.4, s*(X/2 - .4), y - Y/2 + .05, z*(Z/2 - (bus ? 5 : 3)), TYRE);
    K.lamp(1.4, .8, .3, s*(X/2 - 1.2), y + .3, -Z/2 - .1, 0xfff5c8, 'neon'); K.lamp(1.4, .8, .3, s*(X/2 - 1.2), y + .3, Z/2 + .1, 0xe62828, 'neon'); });
  at(X + .2, .7, .6, 0, y - Y/2 + .5, -Z/2 - .2, WHITE);
  if (bus) { at(X + .1, .8, Z - 2, 0, y + Y/2 - .3, 0, WHITE); at(cx - 2, 1, .3, 0, cc + cy/2 - .7, -cz/2 - .15, 0x141419); } else both(s => at(.3, 1.6, 5, s*(X/2 + .25), cc, cabZ + 2, WHITE));
  return K;
}
export const van = () => vehicle(7.6, 3.4, 16, 7.2, 3.6, 11, 2, 3.05);
export const truck = van;
export const bus = () => vehicle(8.6, 4, 32, 8.2, 4.4, 31, 0, 3.75, true);
const make = f => () => { const K = kit(); f(K); return K; };
export const lamp = make(({ at, lamp }) => { at(1.4, 1.6, 1.4, 0, .8, 0, METAL); at(.6, 15, .6, 0, 8, 0, METAL); at(.4, .4, 6.6, 0, 15.2, -1.7, METAL); at(1.6, .6, 2.6, 0, 15, -3.4, METAL); lamp(1.2, .3, 2, 0, 14.6, -3.4, 0xecdeba, 'night'); });
export const traffic = make(({ at, lamp }) => { at(1.4, 1.4, 1.4, 0, .7, 0, METAL); at(.7, 16, .7, 0, 8, 0, METAL); at(.5, .5, 10, 0, 15.4, -5, METAL); at(1.4, 3.6, 1.4, 0, 14, -9, 0x1e2022); lamp(1.5, 1, 1.5, 0, 14, -9, 0x3cc86e, 'neon'); at(1.4, 3.6, 1.4, 0, 10, 0, 0x1e2022); lamp(1.5, 1, 1.5, 0, 10, 0, 0xc8322c, 'neon'); });
export const busStop = make(({ at, both, text }) => { at(10, .5, 4, 0, 8, .2, METAL); at(10, 6.5, .3, 0, 4, 1.7, 0x465660, { m:'G' }); both(s => at(.5, 8, .5, s*4.7, 4, 1.6, METAL)); at(7, .4, 1.4, 0, 1.8, 1, WOOD); at(3, 1.6, .3, -4.7, 9.4, 1.6, 0x1e344e); text(2.6, .8, -4.7, 9.4, 1.44, 0, 'ÔNIBUS', '#e6e4dc'); });
export const newsstand = make(({ at, text }) => { at(7, 5, 3.4, 0, 2.5, 0, 0x283e32); at(8, .6, 4.2, 0, 5.3, 0, 0x282c2e); at(6, 1.2, .3, 0, 6.2, -1.6, 0x1c1e20); text(4, .8, 0, 6.2, -1.76, 0, 'BANCA', '#dcc482'); });
export const bench = make(({ at, both }) => { at(6, .4, 2, 0, 1.6, 0, WOOD); at(6, 1.6, .3, 0, 2.8, .9, WOOD); both(s => at(.4, 2.2, 2, s*2.6, .9, 0, METAL)); });
export const bin = make(({ at }) => { at(1.8, 3, 1.8, 0, 1.5, 0, 0x24322a); at(2, .4, 2, 0, 3.2, 0, METAL); });
export const hydrant = make(({ at }) => { at(1.2, 2.4, 1.2, 0, 1.2, 0, 0x802420); at(1.5, .5, 1.5, 0, 2.6, 0, 0x601e1c); });
export const sign = make(({ at, both, text }) => { at(.4, 11, .4, 0, 5.5, 0, METAL); at(7, 1.4, .3, 0, 10.8, 0, 0x1e4632); both(s => text(6, .8, 0, 10.8, s*.16, s < 0 ? 0 : Math.PI, 'R. DA PAZ', '#eceae2')); });
export const container = make(({ at }) => { at(8, 8.6, 20, 0, 4.3, 0, P(1)); });
export const tree = make(({ at }) => { at(1.2, 7, 1.2, 0, 3.5, 0, 0x48382c); at(8, 4, 8, 0, 8.4, 0, 0x42603a); at(6, 3, 6, 0, 11.6, 0, 0x3d5835, { q:turn('y', Math.PI/4) }); at(3, 2, 3, 0, 14, 0, 0x395332); });
