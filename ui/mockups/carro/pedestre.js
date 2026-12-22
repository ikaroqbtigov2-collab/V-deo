// The city's people: voxel figures on the R6 skeleton, and how they move. No scene, no DOM; needs three.js.
//
// Every box belongs to one of the six R6 blocks and is written in that block's own space (its centre, x to the
// person's right, y up, -z to the front), so each one maps to one Part welded to a limb in the game.
// Boxes marked far (last argument) are the ones that stay when the person is a long way off.
const PEDESTRE = (() => {
const V3 = (x, y, z) => new THREE.Vector3(x, y, z), D = Math.PI/180;
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), smooth = x => { x = clamp(x); return x*x*(3 - 2*x); };
const shade = (c, k) => { const f = s => Math.round(clamp(((c >> s) & 255)*k, 0, 255)); return f(16) << 16 | f(8) << 8 | f(0); };

const SKIN = [0xc99f82, 0xb98862, 0x9c6b49, 0x6e4a33, 0x4d3426];
const LEATHER = 0x2b211b, SOLE = 0x17181a, STEEL = 0x8d9194;

function build(o) {
  const list = [], skin = SKIN[o.skin], dark = shade(skin, .8), hair = o.hair;
  const B = (part, x, y, z, sx, sy, sz, c, far) => list.push({ part, x, y, z, sx, sy, sz, c, far:!!far });
  const both = (part, x, y, z, sx, sy, sz, c, far) => { B(part, x, y, z, sx, sy, sz, c, far); B(part, -x, y, z, sx, sy, sz, c, far); };
  const arms = (x, y, z, sx, sy, sz, c, far) => { B('Right Arm', x, y, z, sx, sy, sz, c, far); B('Left Arm', -x, y, z, sx, sy, sz, c, far); };
  const legs = (x, y, z, sx, sy, sz, c, far) => { B('Right Leg', x, y, z, sx, sy, sz, c, far); B('Left Leg', -x, y, z, sx, sy, sz, c, far); };

  // head: a cube with stepped corners, a jaw a little narrower, and a calm face
  B('Head', 0, .1, 0, 1.1, .84, .92, skin, true); B('Head', 0, .04, 0, .94, 1.0, 1.06, skin); B('Head', 0, -.4, -.03, .84, .26, .86, skin);
  both('Head', .575, .04, .06, .09, .26, .2, dark);
  B('Head', 0, .0, -.58, .15, .28, .12, shade(skin, .93)); B('Head', 0, -.27, -.535, .36, .055, .03, shade(skin, .6));
  both('Head', .245, .1, -.535, .22, .13, .02, shade(skin, .72)); both('Head', .235, .095, -.542, .12, .12, .03, 0x1d1815);
  both('Head', .25, .215, -.545, .27, .055, .05, shade(hair, .85));
  B('Torso', 0, 1.03, .02, .6, .16, .56, dark);

  // hair and what is worn on the head
  const h = hair, h2 = shade(hair, .82);
  if (o.cut === 'short' || o.cut === 'part') {
    B('Head', 0, .57, .04, 1.14, .2, 1.1, h, true); B('Head', 0, .7, .06, .92, .1, .86, h2); B('Head', 0, .22, .5, 1.12, .56, .16, h); both('Head', .57, .32, .2, .1, .34, .52, h2);
    if (o.cut === 'part') { B('Head', .14, .62, -.5, .84, .16, .16, h); B('Head', .3, .74, -.24, .5, .08, .5, h); } else B('Head', 0, .5, -.53, .98, .1, .1, h2);
  } else if (o.cut === 'long') {
    B('Head', 0, .57, .04, 1.2, .22, 1.14, h, true); B('Head', 0, -.06, .52, 1.18, 1.2, .24, h, true); both('Head', .59, .02, .22, .14, 1.02, .5, h); both('Head', .59, -.04, -.24, .12, 1.06, .42, h2);
    B('Head', -.2, .5, -.54, .72, .16, .12, h); B('Head', 0, -.78, .5, .98, .3, .2, h2);
  } else if (o.cut === 'bun') {
    B('Head', 0, .56, .04, 1.16, .2, 1.12, h, true); B('Head', 0, .18, .52, 1.14, .66, .16, h); both('Head', .58, .28, .16, .1, .42, .62, h2); B('Head', 0, .5, -.53, 1.0, .12, .12, h2); B('Head', 0, .44, .74, .5, .46, .36, h2); B('Head', 0, .44, .9, .32, .3, .12, h);
  } else if (o.cut === 'bald') {
    both('Head', .57, .1, .22, .1, .36, .5, h); B('Head', 0, .1, .54, 1.12, .38, .12, h); B('Head', 0, .58, .02, .84, .1, .84, shade(skin, 1.05), true);
  } else if (o.cut === 'afro') {
    B('Head', 0, .62, .06, 1.26, .42, 1.22, h, true); B('Head', 0, .9, .08, .96, .16, .92, h2); B('Head', 0, .22, .58, 1.2, .66, .22, h); both('Head', .63, .3, .16, .14, .5, .74, h2);
  }
  if (o.beard) { B('Head', 0, -.44, -.42, .72, .26, .18, h2); both('Head', .47, -.26, -.14, .1, .46, .56, h2); B('Head', 0, -.18, -.545, .42, .07, .05, h2); }
  if (o.glasses) { both('Head', .25, .1, -.575, .3, .2, .03, 0x2a2c2f); both('Head', .25, .1, -.592, .22, .13, .02, 0x5a666c); B('Head', 0, .13, -.58, .2, .04, .03, 0x2a2c2f); both('Head', .57, .13, -.26, .03, .05, .6, 0x2a2c2f); }
  if (o.hat === 'cap') { B('Head', 0, .56, .03, 1.2, .3, 1.16, o.hatC, true); B('Head', 0, .75, .05, .96, .1, .92, shade(o.hatC, .9)); B('Head', 0, .45, -.78, .9, .07, .46, shade(o.hatC, .75)); B('Head', 0, .24, .5, 1.12, .36, .12, h); }
  if (o.hat === 'helmet') { B('Head', 0, .6, .02, 1.26, .34, 1.26, o.hatC, true); B('Head', 0, .82, .02, 1.02, .14, 1.02, o.hatC); B('Head', 0, .86, .02, .26, .14, 1.1, shade(o.hatC, .88)); B('Head', 0, .46, -.7, 1.0, .06, .3, shade(o.hatC, .85)); B('Head', 0, .46, .02, 1.34, .06, 1.34, shade(o.hatC, .85)); both('Head', .57, -.05, .1, .04, .8, .07, 0x2a2b2d); }
  if (o.hat === 'beanie') { B('Head', 0, .58, .03, 1.2, .36, 1.16, o.hatC, true); B('Head', 0, .4, .03, 1.24, .14, 1.2, shade(o.hatC, .82)); B('Head', 0, .8, .05, .94, .1, .9, o.hatC); }

  // upper body
  const c = o.top, c2 = shade(c, .86), in_ = o.shirt ?? c;
  B('Torso', 0, .46, 0, 1.98, 1.04, .96, c, true); B('Torso', 0, -.42, 0, 1.86, .82, .9, c, true);
  both('Torso', .66, .99, .02, .62, .1, .8, c2);
  arms(0, .5, 0, .96, 1.0, .94, c, true); arms(0, -.18, 0, .88, .46, .86, c2);
  const hands = glove => { arms(0, -.76, 0, .7, .46, .74, glove ?? skin, true); arms(-.36, -.7, -.16, .14, .3, .24, glove ?? dark); };
  const cuff = (cc, y = -.46) => arms(0, y, 0, .92, .14, .9, cc);
  let coat = 0;
  if (o.kind === 'suit') {
    B('Torso', 0, .46, -.475, .56, 1.02, .04, in_); B('Torso', 0, .4, -.505, .16, .86, .03, o.tie); B('Torso', 0, .86, -.51, .22, .14, .04, shade(o.tie, .85));
    both('Torso', .36, .44, -.51, .22, 1.0, .06, c2); both('Torso', .2, .93, -.42, .26, .12, .2, in_); both('Torso', .03, -.42, -.46, .03, .8, .03, shade(c, .6));
    B('Torso', .06, -.18, -.475, .08, .08, .03, shade(c, .5)); both('Torso', .6, -.36, -.46, .44, .07, .05, c2); B('Torso', .62, .52, -.49, .3, .05, .04, in_); cuff(in_, -.48); hands();
  } else if (o.kind === 'blouse') {
    B('Torso', 0, .5, -.475, .5, .94, .04, in_); both('Torso', .32, .42, -.51, .2, 1.08, .06, c2); B('Torso', 0, -.18, -.47, .1, .1, .04, STEEL); both('Torso', .5, -.4, -.455, .4, .06, .05, c2);
    B('Torso', 0, .78, -.5, .3, .05, .03, 0x9a8450); cuff(c2, -.46); hands();
  } else if (o.kind === 'vest') {
    // work shirt under a muted safety vest with reflective bands
    both('Torso', .56, .44, 0, .8, 1.06, 1.04, o.vest, true); both('Torso', .5, -.4, 0, .9, .8, .98, o.vest, true); both('Torso', .5, .36, -.53, .16, 1.2, .03, 0xb4b7b0); B('Torso', 0, .02, .53, 1.9, .16, .03, 0xb4b7b0); both('Torso', .56, -.06, -.53, .8, .16, .03, 0xb4b7b0);
    both('Torso', .5, .4, .53, .16, 1.1, .03, 0xb4b7b0); B('Torso', .55, -.42, -.52, .5, .36, .06, shade(o.vest, .8)); both('Torso', .22, .95, -.36, .26, .12, .24, c2); hands(0x4b4338); cuff(c2, -.44);
  } else if (o.kind === 'hoodie') {
    B('Torso', 0, .92, .34, 1.2, .3, .46, c2); B('Torso', 0, .72, .56, .96, .5, .2, c2); both('Torso', .46, .98, -.12, .2, .16, .7, c2); both('Torso', .13, .62, -.5, .05, .44, .04, shade(c, 1.35)); B('Torso', 0, -.44, -.5, 1.14, .44, .1, c2); B('Torso', 0, -.8, 0, 1.9, .12, .94, shade(c, .75)); cuff(shade(c, .75), -.44); hands();
  } else if (o.kind === 'jacket') {
    B('Torso', 0, .5, -.475, .46, .96, .04, in_); both('Torso', .32, .38, -.505, .14, 1.1, .06, c2); both('Torso', .3, .93, -.24, .3, .2, .5, c2); B('Torso', 0, .94, .34, .9, .22, .22, c2); both('Torso', .02, -.4, -.47, .04, .8, .03, STEEL); both('Torso', .62, -.34, -.46, .3, .3, .05, c2); B('Torso', 0, -.8, 0, 1.92, .12, .95, c2); both('Torso', .6, .5, -.49, .34, .05, .04, c2); arms(0, .92, 0, 1.0, .14, .98, c2); cuff(c2, -.44); hands();
  } else if (o.kind === 'coat') {
    coat = 1; both('Torso', .3, .4, -.5, .26, 1.1, .08, c2); B('Torso', 0, .5, -.475, .4, .96, .04, in_); both('Torso', .36, .97, .0, .42, .18, .84, c2); both('Torso', .3, -.2, -.48, .08, .08, .04, shade(c, .5)); both('Torso', .3, -.55, -.48, .08, .08, .04, shade(c, .5)); B('Torso', 0, -.36, 0, 1.92, .16, .96, shade(c, .7)); B('Torso', .1, -.36, -.49, .22, .2, .04, STEEL); cuff(c2, -.42); hands();
    B('Torso', 0, -1.0, .43, 1.84, .5, .1, c, true); both('Torso', .9, -1.0, 0, .1, .5, .9, c); both('Torso', .56, -1.0, -.43, .74, .5, .1, c);
    legs(0, .56, .02, 1.04, .94, 1.02, c, true); legs(0, .1, .02, 1.06, .1, 1.04, c2);
  } else if (o.kind === 'scrubs') {
    both('Torso', .2, .86, -.48, .34, .16, .06, c2); B('Torso', 0, .74, -.49, .16, .16, .03, skin); B('Torso', .5, .3, -.49, .44, .42, .05, c2); B('Torso', .4, .52, -.52, .05, .22, .03, 0x23356b);
    B('Torso', -.5, .36, -.5, .28, .38, .04, 0xc9cbc6); B('Torso', -.5, .42, -.525, .16, .14, .02, 0x59636b); arms(0, .06, 0, 1.0, .12, .98, c2); arms(0, -.24, 0, .8, .62, .8, skin, true); hands();
  } else if (o.kind === 'polo') {
    both('Torso', .22, .94, -.3, .3, .14, .36, c2); B('Torso', 0, .74, -.49, .14, .42, .03, c2); B('Torso', 0, .7, -.505, .05, .05, .02, 0xb9b9b4); arms(0, .06, 0, 1.0, .1, .98, c2); arms(0, -.24, 0, .8, .62, .8, skin, true); hands();
  }
  if (o.scarf) { B('Torso', 0, 1.02, -.02, 1.06, .26, .98, o.scarf); B('Torso', .24, .54, -.56, .34, .82, .1, shade(o.scarf, .88)); }

  // waist and legs
  const p = o.pants, p2 = shade(p, .86);
  B('Torso', 0, -.93, 0, 1.88, .16, .92, coat ? c2 : (o.belt ?? LEATHER)); if (!coat) B('Torso', 0, -.93, -.475, .26, .15, .03, STEEL);
  legs(0, .5, 0, .96, 1.0, .94, p, true); legs(0, -.32, 0, .88, .7, .86, p, true); legs(0, -.02, -.45, .5, .1, .04, p2); legs(.47, .3, 0, .03, 1.1, .1, p2);
  if (o.kind === 'vest') legs(.42, .34, -.1, .16, .4, .5, p2);
  const s = o.shoes, boots = o.boots;
  legs(0, -.72, 0, .92, boots ? .34 : .12, .92, boots ? s : shade(p, .75)); legs(0, -.84, -.1, .92, .22, 1.16, s, true); legs(0, -.95, -.1, .96, .1, 1.22, o.sole ?? SOLE); legs(0, -.72, -.3, .5, .06, .36, shade(s, o.sole ? 1.3 : .7));

  // what they carry
  if (o.carry === 'case') { B('Right Arm', .02, -1.42, 0, .3, .82, 1.24, LEATHER, true); B('Right Arm', .02, -.98, 0, .16, .1, .46, 0x17120f); B('Right Arm', .02, -1.2, 0, .33, .06, 1.27, 0x1c1511); both('Right Arm', .14, -1.12, -.36, .06, .12, .12, 0x8f7a4c); }
  if (o.carry === 'bag') { B('Torso', -1.02, -.62, .1, .34, .82, 1.02, o.bagC, true); B('Torso', -1.02, -.24, .1, .37, .12, 1.05, shade(o.bagC, .75)); B('Torso', -.55, .5, -.5, .14, 1.2, .05, shade(o.bagC, .75)); B('Torso', -.55, .5, .5, .14, 1.2, .05, shade(o.bagC, .75)); B('Torso', -.55, 1.06, 0, .14, .07, 1.04, shade(o.bagC, .75)); }
  if (o.carry === 'pack') { B('Torso', 0, .14, .74, 1.3, 1.46, .52, o.bagC, true); B('Torso', 0, .92, .72, 1.1, .14, .4, shade(o.bagC, .85)); B('Torso', 0, -.16, 1.04, .98, .72, .16, shade(o.bagC, .85)); B('Torso', 0, .16, 1.09, .98, .05, .1, STEEL); both('Torso', .6, .4, -.5, .16, 1.14, .06, shade(o.bagC, .8)); both('Torso', .6, 1.04, .04, .16, .07, 1.04, shade(o.bagC, .8)); }
  if (o.carry === 'box') { B('Torso', 0, .2, 1.0, 1.7, 1.7, 1.0, o.bagC, true); B('Torso', 0, 1.08, 1.0, 1.76, .1, 1.06, shade(o.bagC, .8)); B('Torso', 0, .3, 1.52, 1.1, .5, .04, shade(o.bagC, 1.4)); both('Torso', .84, .2, 1.0, .06, 1.72, .12, 0xaeb1ab); both('Torso', .6, .4, -.5, .18, 1.14, .06, 0x1c1d1f); both('Torso', .6, 1.04, .04, .18, .07, 1.04, 0x1c1d1f); }
  if (o.phones) { both('Head', .64, .06, .06, .14, .36, .34, 0x26282b); B('Head', 0, .78, .06, 1.36, .08, .16, 0x26282b); both('Head', .65, .46, .06, .06, .6, .14, 0x26282b); }
  // people, not blocks: arms, legs and head slimmer than the R6 block they ride on (the joints stay where they are)
  for (const b of list) {
    const s = b.part.startsWith('Right') ? 1 : -1;
    if (b.part.endsWith('Arm')) { b.x = b.x*.78 - s*.12; b.sx *= .78; b.z *= .84; b.sz *= .84; }
    else if (b.part.endsWith('Leg')) { b.x = b.x*.88 - s*.03; b.sx *= .88; b.z *= .92; b.sz *= .92; }
    else if (b.part === 'Head') { b.x *= .9; b.y = b.y*.92 - .03; b.z *= .9; b.sx *= .9; b.sy *= .92; b.sz *= .9; }
    else { b.x *= .94; b.sx *= .94; b.z *= .9; b.sz *= .9; }
  }
  return list;
}

const LOOKS = [
  { name:'Executivo', skin:0, hair:0x2c221b, cut:'part', kind:'suit', top:0x34383f, shirt:0xbfc1c0, tie:0x4a2328, pants:0x30343b, shoes:0x1d1916, carry:'case' },
  { name:'Advogada', skin:2, hair:0x1d1613, cut:'bun', kind:'blouse', top:0x2b3546, shirt:0xb8b4aa, pants:0x24262c, shoes:0x191719, carry:'bag', bagC:0x54392a },
  { name:'Operário', skin:3, hair:0x17120f, cut:'none', hat:'helmet', hatC:0xb8a14a, beard:true, kind:'vest', top:0x3c4650, vest:0xa8612c, pants:0x2f3a48, shoes:0x5b4430, boots:true },
  { name:'Entregador', skin:1, hair:0x2a1f18, cut:'none', hat:'cap', hatC:0x2d3a33, kind:'jacket', top:0x3a4a40, shirt:0x55585a, pants:0x2b2d31, shoes:0x34363a, sole:0xa9aaa5, carry:'box', bagC:0x2c3a34 },
  { name:'Estudante', skin:4, hair:0x14100e, cut:'afro', kind:'hoodie', top:0x55585d, pants:0x35465e, shoes:0x9b9c98, sole:0xb8b8b2, carry:'pack', bagC:0x40312b, phones:true },
  { name:'Aposentado', skin:0, hair:0x9b9a96, cut:'bald', glasses:true, kind:'jacket', top:0x5c5344, shirt:0xa7a79f, pants:0x4b4840, shoes:0x3a2b21 },
  { name:'Enfermeira', skin:3, hair:0x1a1412, cut:'long', kind:'scrubs', top:0x3f625f, pants:0x3b5b58, shoes:0xa6a8a4, sole:0x8b8d8a, belt:0x35524f },
  { name:'Motociclista', skin:1, hair:0x3a2a1d, cut:'short', beard:true, kind:'jacket', top:0x26241f, shirt:0x7b7a74, pants:0x2f3d53, shoes:0x211b17, boots:true },
  { name:'Fotógrafa', skin:0, hair:0x54331f, cut:'long', kind:'coat', top:0x7a684c, shirt:0x33363b, scarf:0x5b2f2c, pants:0x2a2d33, shoes:0x2c2019, boots:true },
  { name:'Taxista', skin:2, hair:0x231a15, cut:'short', glasses:true, kind:'polo', top:0x6b6a62, pants:0x3a3c40, shoes:0x241d19 }
];

// How they move ---------------------------------------------------------------------------------------------
// Every pose returns the six block frames in the space of the ground under the person (-z = where they face).
// Legs go from the hip to a foot that stays where it was put while it carries the weight: no skating.
const HAND = 1.5;
function rig(body, hands, feet, look) {
  const out = {}, t = new THREE.Matrix4().makeRotationFromEuler(new THREE.Euler(-body.lean*D, body.yaw*D, -body.roll*D, 'YXZ')).setPosition(body.x || 0, body.y, body.z || 0);
  const q = new THREE.Quaternion().setFromRotationMatrix(t), at = (x, y, z) => V3(x, y, z).applyMatrix4(t); out.Torso = t;
  const limb = (name, anchor, end, base) => {
    const dir = end.clone().sub(anchor).normalize(), r = new THREE.Quaternion().setFromUnitVectors(V3(0, -1, 0).applyQuaternion(base), dir).multiply(base);
    out[name] = new THREE.Matrix4().compose(end.clone().addScaledVector(dir, -1), r, V3(1, 1, 1)); return r;
  };
  const pelvis = new THREE.Quaternion().setFromEuler(new THREE.Euler(-body.lean*.35*D, -body.yaw*.5*D, 0, 'YXZ'));
  for (const [s, k, arm, leg] of [[-1, 0, 'Left Arm', 'Left Leg'], [1, 1, 'Right Arm', 'Right Leg']]) {
    const a = hands[k];                                                    // [swing forward, out, bend: how far the fist comes up in front]
    const dir = V3(s*Math.sin(a[1]*D), -Math.cos(a[1]*D)*Math.cos(a[0]*D), -Math.cos(a[1]*D)*Math.sin(a[0]*D)), root = V3(s*1.5, .5 - (a[2] || 0)*.5, -(a[2] || 0)*.35);
    limb(arm, at(root.x, root.y, root.z), root.clone().addScaledVector(dir, HAND).applyMatrix4(t), q);
    const f = feet[k], hip = at(s*.5, -1, 0), foot = V3(f[0], f[1], f[2]); let r = limb(leg, hip, foot, pelvis);
    for (let i = 0; i < 2; i++) { const ex = V3(1, 0, 0).applyQuaternion(r), ez = V3(0, 0, 1).applyQuaternion(r); foot.y = f[1] + .5*(Math.abs(ex.y) + Math.abs(ez.y)); r = limb(leg, hip, foot, pelvis); }
  }
  const hq = q.clone().slerp(new THREE.Quaternion(), .75).multiply(new THREE.Quaternion().setFromEuler(new THREE.Euler((look?.[1] || 0)*D, (look?.[0] || 0)*D, 0, 'YXZ')));
  out.Head = new THREE.Matrix4().compose(at(0, 1, 0).add(V3(0, .5, 0).applyQuaternion(hq)), hq, V3(1, 1, 1));
  return out;
}
// one foot through a step: on the ground for `duty` of the cycle, then through the air
function foot(ph, duty, half, lift) {
  ph -= Math.floor(ph);
  if (ph < duty) return [0, half - 2*half*ph/duty];
  const s = (ph - duty)/(1 - duty), v = 2*half*(1 - duty)/duty;           // leaves and lands at the speed of the ground
  const z = (2*s*s*s - 3*s*s + 1)*-half + (s*s*s - 2*s*s + s)*-v + (-2*s*s*s + 3*s*s)*half + (s*s*s - s*s)*-v;
  return [lift*Math.sin(Math.PI*s)**2, z];
}
const WALK = { speed:5.2, cycle:.86, duty:.58 }, RUN = { speed:16, cycle:.52, duty:.34 };
function walk(t, o = {}) {
  const ph = t/WALK.cycle + (o.off || 0), half = WALK.speed*WALK.cycle*WALK.duty/2, w = 2*Math.PI*ph;
  const L = foot(ph, WALK.duty, half, .3), R = foot(ph + .5, WALK.duty, half, .3), sw = 20*Math.cos(w);
  return rig({ y:2.93 + .045*Math.cos(2*w - 1.9), lean:3, yaw:5*Math.cos(w), roll:1.6*Math.sin(w) }, [[4 - sw, 4, .12], o.phone ? [98, -16, .75] : [4 + sw*(o.still ? .35 : 1), 4, .12]], [[-.46, L[0], -L[1]], [.46, R[0], -R[1]]], o.phone ? [-4, -16] : [-2*Math.cos(w), 0]);
}
function run(t, o = {}) {
  const ph = t/RUN.cycle + (o.off || 0), half = RUN.speed*RUN.cycle*RUN.duty/2, w = 2*Math.PI*ph;
  const L = foot(ph, RUN.duty, half, 1.15), R = foot(ph + .5, RUN.duty, half, 1.15), sw = 46*Math.cos(w);
  return rig({ y:2.86 - .13*Math.cos(2*w - 2.3), lean:15, yaw:9*Math.cos(w), roll:2*Math.sin(w) }, [[38 - sw, 6, .75], [38 + sw, 6, .75]], [[-.4, L[0], -L[1]], [.4, R[0], -R[1]]], [-3*Math.cos(w), 6]);
}
function stand(t, o = {}) {
  const b = Math.sin(t*1.5 + (o.off || 0)*7), w = Math.sin(t*.37 + (o.off || 0)*11);
  return rig({ x:.06*w, y:2.985 + .012*b, lean:.6 + .5*b, yaw:3*w, roll:.9*w }, [[4 + 1.5*b, 5, .1], o.phone ? [100 + b, -16, .75] : [5 - 1.5*b, 5, .1]], [[-.52, 0, .08], [.55, 0, -.14]], o.phone ? [-5, -18 + b] : [16*Math.sin(t*.29 + (o.off || 0)*5)*smooth(Math.abs(w)*2), 1.5*b]);
}
// Thrown by a hit coming from the front: off the feet, over the back, down, a short slide, still. The people of the
// city do not get up again; they fade out and someone else walks in somewhere else.
const HIT = { up:15, back:24, gravity:62, seconds:3.4 };
function hit(t) {
  const air = 2*HIT.up/HIT.gravity + .23, a = clamp(t/air), down = t - air, s = Math.max(down, 0);
  const y = t < air ? 2.95 + HIT.up*t - HIT.gravity*t*t/2 : 0, slide = HIT.back*.55*.28*(1 - Math.exp(-s/.28)), z = HIT.back*Math.min(t, air) + slide;
  const turn = 92*(1 - (1 - a)**1.5), settle = smooth(s/.35), low = Math.max(y, .56);
  const drag = Math.sin(Math.PI*clamp(t/(air*1.25)));                    // arms and legs stay behind while the body leaves
  const m = new THREE.Matrix4().makeRotationX(turn*D).setPosition(0, low, z), out = {};
  const put = (name, px, py, pz, ax, az, oy) => { out[name] = m.clone().multiply(new THREE.Matrix4().makeTranslation(px, py, pz)).multiply(new THREE.Matrix4().makeRotationFromEuler(new THREE.Euler(ax*D, 0, az*D))).multiply(new THREE.Matrix4().makeTranslation(0, oy, 0)); };
  put('Torso', 0, 0, 0, 0, 0, 0); put('Head', 0, 1, 0, 24*drag, 9*settle, .5);
  put('Right Arm', 1.5, .5, 0, 84*drag, 12 + 56*settle, -.5); put('Left Arm', -1.5, .5, 0, 70*drag, -10 - 28*settle, -.5);
  put('Right Leg', .5, -1, 0, 46*drag, 3 + 11*settle, -1); put('Left Leg', -.5, -1, 0, 30*drag, -2 - 5*settle, -1);
  return { parts:out, alpha:1 - smooth((t - 2.5)/.8) };
}
return { SKIN, LOOKS, build, walk, run, stand, hit, WALK, RUN, HIT };
})();
