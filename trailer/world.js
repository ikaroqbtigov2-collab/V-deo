// The trailer's picture: blocks, sky, light, smoke and fire, and the camera's own effects. Every frame is a function of time.
import * as T from 'three';
export const V = (x, y, z) => new T.Vector3(x, y, z);
export const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), lerp = (a, b, w) => a + (b - a)*w;
export const smooth = (a, b, x) => { x = clamp((x - a)/(b - a)); return x*x*(3 - 2*x); };
export const hash = n => { const s = Math.sin(n*127.1 + 311.7)*43758.5453; return s - Math.floor(s); };

// noise, one tiling picture: r soft, g fine, b cells, a other soft -----------------------------------------------------
function noiseTexture() {
  const n = 256, d = new Uint8Array(n*n*4), lat = (s, p) => { const g = new Float32Array(p*p); for (let i = 0; i < p*p; i++) g[i] = hash(i*1.37 + s*91.7); return (x, y) => { const X = Math.floor(x), Y = Math.floor(y); let u = x - X, v = y - Y; u = u*u*(3 - 2*u); v = v*v*(3 - 2*v); const at = (a, b) => g[((b % p + p) % p)*p + (a % p + p) % p]; return lerp(lerp(at(X, Y), at(X + 1, Y), u), lerp(at(X, Y + 1), at(X + 1, Y + 1), u), v); }; };
  const fbm = (s, p, oct) => { const L = []; for (let o = 0; o < oct; o++) L.push(lat(s + o*7, p << o)); return (u, v) => { let a = .5, r = 0, w = 0; L.forEach((f, o) => { r += a*f(u*(p << o), v*(p << o)); w += a; a *= .52; }); return r/w; }; };
  const A = fbm(1, 4, 6), B = fbm(3, 16, 4), C = fbm(9, 4, 5), pts = []; for (let i = 0; i < 90; i++) pts.push([hash(i*3.1), hash(i*7.7)]);
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
    const u = x/n, v = y/n, i = (y*n + x)*4; let m = 9; for (const p of pts) { let a = Math.abs(u - p[0]), b = Math.abs(v - p[1]); a = Math.min(a, 1 - a); b = Math.min(b, 1 - b); m = Math.min(m, a*a + b*b); }
    d[i] = 255*clamp((A(u, v) - .22)/.56); d[i + 1] = 255*clamp((B(u, v) - .2)/.6); d[i + 2] = 255*clamp(Math.sqrt(m)*8); d[i + 3] = 255*clamp((C(u, v) - .22)/.56);
  }
  const t = new T.DataTexture(d, n, n); t.wrapS = t.wrapT = T.RepeatWrapping; t.magFilter = T.LinearFilter; t.minFilter = T.LinearMipmapLinearFilter; t.generateMipmaps = true; t.needsUpdate = true; return t;
}
export const NOISE = noiseTexture();

// light, shared by everything ------------------------------------------------------------------------------------------
export const FIRES = 20;
export const U = {
  uNoise:{ value:NOISE }, uTime:{ value:0 }, uSun:{ value:V(0, 1, 0) }, uSunC:{ value:new T.Color() }, uZen:{ value:new T.Color() }, uHor:{ value:new T.Color() }, uGlow:{ value:new T.Color() },
  uFog:{ value:new T.Vector4(.0006, .004, 0, 1) }, uRuin:{ value:0 }, uCloud:{ value:new T.Vector4(.5, .3, 0, 0) }, uEye:{ value:V(0, 0, 0) },
  uFireP:{ value:Array.from({ length:FIRES }, () => new T.Vector4(0, -999, 0, 1)) }, uFireC:{ value:Array.from({ length:FIRES }, () => new T.Vector3()) }
};
export const SKY = `
uniform sampler2D uNoise; uniform float uTime, uRuin; uniform vec3 uSun, uSunC, uZen, uHor, uGlow, uEye; uniform vec4 uFog, uCloud;
vec3 skyBase(vec3 d){ float h=max(d.y,0.); vec3 c=mix(uHor,uZen,pow(h,.55)); float s=max(dot(d,uSun),0.); c+=uSunC*(pow(s,6.)*.10+pow(s,60.)*.25); c+=uGlow*exp(-h*7.)*(.55+.45*texture2D(uNoise,vec2(atan(d.z,d.x)*.7,h*.6+.1)).r); return c; }
vec3 fogged(vec3 c, vec3 w){ vec3 v=w-uEye; float d=length(v); v/=d; float hf=exp(-max(min(w.y,uEye.y),0.)*uFog.y*.6-abs(w.y-uEye.y)*uFog.y*.25); float f=1.-exp(-pow(d*uFog.x,1.25)*mix(.35,1.,hf)); return mix(c,skyBase(normalize(vec3(v.x,max(v.y,.02)*.6+.03,v.z))),clamp(f,0.,uFog.w)); }`;
const LIGHT = `
uniform vec4 uFireP[${FIRES}]; uniform vec3 uFireC[${FIRES}];
vec3 fires(vec3 w, vec3 n){ vec3 r=vec3(0.); for(int i=0;i<${FIRES};i++){ vec3 l=uFireP[i].xyz-w; float d2=dot(l,l), R=uFireP[i].w; float a=R*R/(d2+R*R*.35); if(a<.004) continue; r+=uFireC[i]*a*max(dot(n,l)*inversesqrt(d2+.01)*.75+.25,0.); } return r; }`;
export function dress(m, o = {}) {                      // one look for blocks and for people
  m.onBeforeCompile = s => {
    Object.assign(s.uniforms, U, o.uniforms || {});
    s.vertexShader = s.vertexShader.replace('#include <common>', `#include <common>
varying vec3 vW, vL, vN0; varying vec3 vSz; varying vec3 vX; ${o.block ? 'attribute vec3 iSize; attribute vec3 iX; attribute vec3 iFull; attribute vec3 iOff;' : ''} uniform float uTime; ${o.vhead || ''}`)
      .replace('#include <begin_vertex>', `#include <begin_vertex>\n${o.block ? 'vL=position*iSize+iOff; vSz=iFull; vX=iX; vN0=normal;' : 'vL=position; vSz=vec3(1.); vX=vec3(0.); vN0=normal;'} ${o.vlocal || ''}`)
      .replace('#include <project_vertex>', `vec4 wp=vec4(transformed,1.);
#ifdef USE_INSTANCING
wp=instanceMatrix*wp;
#endif
wp=modelMatrix*wp; ${o.vworld || ''} vW=wp.xyz; vec4 mvPosition=viewMatrix*wp; gl_Position=projectionMatrix*mvPosition;`)
      .replace('#include <worldpos_vertex>', 'vec4 worldPosition=wp;');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', `#include <common>
varying vec3 vW, vL, vN0; varying vec3 vSz; varying vec3 vX; ${SKY}\n${LIGHT}\n${o.fhead || ''} float gRefl=0.; vec3 gEmit=vec3(0.);`)
      .replace('#include <color_fragment>', `#include <color_fragment>\n${o.block ? (o.moving ? BLOCK.replaceAll('vW.', 'vL.') : BLOCK) : ''}\n${o.frag || ''}`)
      .replace('#include <opaque_fragment>', `vec3 wn=inverseTransformDirection(normal,viewMatrix); vec3 vd=normalize(vW-uEye);
outgoingLight+=diffuseColor.rgb*fires(vW,wn); outgoingLight+=gEmit;
if(gRefl>0.){ vec3 r=reflect(vd,wn); float fr=gRefl*(.12+.88*pow(1.-max(dot(-vd,wn),0.),4.)); vec3 sk=skyBase(vec3(r.x,abs(r.y),r.z)); if(r.y<.06) sk*=.35; outgoingLight=mix(outgoingLight,sk,fr); outgoingLight+=uSunC*pow(max(dot(r,uSun),0.),220.)*gRefl*2.; }
${o.rim ? `outgoingLight+=diffuseColor.rgb*uSunC*pow(1.-max(dot(-vd,wn),0.),3.)*max(dot(vd,uSun)*.5+.5,0.)*${o.rim.toFixed(2)};` : ''}
outgoingLight=fogged(outgoingLight,vW);
#include <opaque_fragment>`).replace('#include <tonemapping_fragment>', '').replace('#include <colorspace_fragment>', '').replace('#include <fog_fragment>', '');
  };
  m.customProgramCacheKey = () => (o.key || '') + (o.block ? 'B' : 'A') + (o.rim || 0);
  return m;
}
// what a flat block shows up close: worn edges, joints, window grid, soot. vX = soot, material, seed
const BLOCK = `{
 vec3 an=abs(vN0); vec3 h=vSz*.5-abs(vL); float far=length(vW-uEye);
 vec2 q=an.x>.5?h.yz:an.y>.5?h.xz:h.xy; vec2 uvw=an.x>.5?vec2(vW.z,vW.y):an.y>.5?vW.xz:vec2(vW.x,vW.y); vec2 sz=an.x>.5?vSz.yz:an.y>.5?vSz.xz:vSz.xy;
 float e=min(q.x,q.y), mn=min(sz.x,sz.y); vec3 c=diffuseColor.rgb; float mt=vX.y, soot=vX.x;
 float g=texture2D(uNoise,uvw*.021+vX.z).r, g2=texture2D(uNoise,uvw*.13+vX.z*3.).g, lod=clamp(1.-far/420.,0.,1.);
 if(mt<.5||mt>3.5){ c*=.86+.26*g*lod+.14*(1.-lod); c*=1.-.16*lod*(g2-.4);
  float w=clamp(mn*.05,.02,.11); c*=1.+(mix(.10,.28,smoothstep(1.,4.,mn))*smoothstep(w*2.,w*.6,e))*clamp(1.-far/90.,0.,1.); 
  if(an.y<.5&&sz.x>9.){ vec2 j=abs(fract(uvw/vec2(6.,8.))-.5); c*=1.-.35*lod*smoothstep(.485,.497,max(j.x,j.y)); float st=texture2D(uNoise,vec2(uvw.x*.09,uvw.y*.006)).g; c*=1.-.22*lod*smoothstep(.45,.8,st);} }
 else if(mt<1.5){ vec2 cell=vec2(4.4,6.2); vec2 k=uvw/cell; vec2 id=floor(k), f=fract(k); float r=fract(sin(dot(id,vec2(12.98,78.2)))*43758.5);
  c*=.62+.5*r; c=mix(c,vec3(.32,.33,.33)*c.g*3.,.5*step(.72,r)*step(f.y,.35+.5*fract(r*17.))); float fr=min(min(f.x,1.-f.x)*cell.x,min(f.y,1.-f.y)*cell.y); float line=smoothstep(.22,.1,fr); c=mix(c,c*.28,line*lod); gRefl=(1.-line*lod)*(1.-soot*.85)*(.75+.5*r); }
 else if(mt<2.5){ c*=.8+.3*g; c*=1.-.35*(g2-.45)*lod; float cr=texture2D(uNoise,vW.xz*.011).b; c*=1.-.5*uRuin*smoothstep(.16,.02,cr)*lod; c=mix(c,vec3(.2,.19,.18)*(.6+.6*g2),uRuin*.55*smoothstep(.42,.75,texture2D(uNoise,vW.xz*.017).a)); }
 else if(mt<3.5){ gEmit=c*c*1.6; }
 if(mt>4.5){ gRefl=.8; c*=.6; }
 float s=soot*(.55+.75*texture2D(uNoise,uvw*.045+.3).a); c=mix(c,vec3(.018,.016,.015),clamp(s,0.,.93));
 diffuseColor.rgb=c; }`;
export const blockMat = dress(new T.MeshLambertMaterial(), { block:true });
export const movingMat = dress(new T.MeshLambertMaterial(), { block:true, moving:true, key:'moving' });

const cube = new T.BoxGeometry(1, 1, 1), cyl = new T.CylinderGeometry(.5, .5, 1, 14).rotateZ(Math.PI/2);
const wedge = (() => { const g = new T.BufferGeometry(), a = [-.5, -.5, -.5], b = [.5, -.5, -.5], c = [.5, -.5, .5], d = [-.5, -.5, .5], e = [-.5, .5, .5], f = [.5, .5, .5]; g.setAttribute('position', new T.Float32BufferAttribute([a, b, c, a, c, d, d, c, f, d, f, e, a, e, f, a, f, b, a, d, e, b, f, c].flat(), 3)); g.computeVertexNormals(); return g; })();
const lin = new T.Color();
// rows of 16: pos3 quat4 size3 rgb3 soot kind mat -> meshes, one per square of the map so what is out of view costs nothing
const LONG = 40;
function cut(rows) {
  const out = [], q = new T.Quaternion(), d = V(); for (let o = 0; o < rows.length; o += 16) { const s = [rows[o + 7], rows[o + 8], rows[o + 9]], k = rows[o + 14]; const n = k >= 2 ? [1, 1, 1] : s.map(v => Math.max(1, Math.ceil(v/LONG))); q.fromArray(rows, o + 3);
    for (let a = 0; a < n[0]; a++) for (let b = 0; b < n[1]; b++) for (let c = 0; c < n[2]; c++) { const f = [a, b, c].map((i, j) => ((i + .5)/n[j] - .5)*s[j]); d.set(...f).applyQuaternion(q); out.push(rows[o] + d.x, rows[o + 1] + d.y, rows[o + 2] + d.z, rows[o + 3], rows[o + 4], rows[o + 5], rows[o + 6], s[0]/n[0], s[1]/n[1], s[2]/n[2], rows[o + 10], rows[o + 11], rows[o + 12], rows[o + 13], k, rows[o + 15], ...s, ...f, o/16); } }
  return new Float32Array(out);
}
export function blocks(rows, cell = 1e9, opt = {}) {
  rows = cut(rows);
  const n = rows.length/23, bins = new Map(), root = new T.Group();
  for (let i = 0; i < n; i++) { const o = i*23, k = rows[o + 14], key = `${cell > 1e8 ? 0 : Math.floor(rows[o]/cell)}/${cell > 1e8 ? 0 : Math.floor(rows[o + 2]/cell)}/${k === 2 ? 2 : k === 3 ? 3 : 0}`; let b = bins.get(key); if (!b) bins.set(key, b = []); b.push(i); }
  const m = new T.Matrix4(), p = V(), q = new T.Quaternion(), s = V();
  for (const [key, list] of bins) {
    const kind = key.at(-1), g = (kind === '2' ? cyl : kind === '3' ? wedge : cube).clone(), I = new T.InstancedMesh(g, opt.mat || blockMat, list.length), size = new Float32Array(list.length*3), x = new Float32Array(list.length*3), col = new Float32Array(list.length*3), full = new Float32Array(list.length*3), off = new Float32Array(list.length*3);
    list.forEach((i, j) => { const o = i*23; p.fromArray(rows, o); q.fromArray(rows, o + 3); s.fromArray(rows, o + 7); I.setMatrixAt(j, m.compose(p, q, s)); size.set(s.toArray(), j*3); lin.setRGB(rows[o + 10], rows[o + 11], rows[o + 12], T.SRGBColorSpace); col.set([lin.r, lin.g, lin.b], j*3); x.set([rows[o + 13], rows[o + 15], hash(rows[o + 22] + .5)], j*3); full.set(rows.subarray(o + 16, o + 19), j*3); off.set(rows.subarray(o + 19, o + 22), j*3); });
    I.instanceColor = new T.InstancedBufferAttribute(col, 3); g.setAttribute('iSize', new T.InstancedBufferAttribute(size, 3)); g.setAttribute('iX', new T.InstancedBufferAttribute(x, 3)); g.setAttribute('iFull', new T.InstancedBufferAttribute(full, 3)); g.setAttribute('iOff', new T.InstancedBufferAttribute(off, 3));
    I.castShadow = I.receiveShadow = opt.shadow !== false; I.computeBoundingSphere(); root.add(I);
  }
  return root;
}

// sky --------------------------------------------------------------------------------------------------------------------
export const sky = new T.Mesh(new T.SphereGeometry(1, 32, 20), new T.ShaderMaterial({ side:T.BackSide, depthWrite:false, uniforms:U, vertexShader:'varying vec3 vD; void main(){ vD=position; vec4 p=projectionMatrix*mat4(mat3(viewMatrix))*vec4(position*900.,1.); gl_Position=p.xyww; }',
  fragmentShader:`varying vec3 vD; ${SKY}
float cl(vec2 p){ float a=texture2D(uNoise,p*.11).r*.55+texture2D(uNoise,p*.29+.3).a*.29+texture2D(uNoise,p*.83).g*.16; return a; }
void main(){ vec3 d=normalize(vD); vec3 c=skyBase(d); float s=max(dot(d,uSun),0.); c+=uSunC*smoothstep(.9994,.9998,s)*6.*(1.-uRuin);
 if(d.y>.015){ vec2 p=d.xz/(d.y+.12)*uCloud.w+uTime*vec2(.004,.0025); float a=cl(p), b=cl(p+uSun.xz*.22); float m=smoothstep(uCloud.x,uCloud.x+uCloud.y,a); float lit=clamp(.55+(a-b)*3.2,0.,1.3);
  vec3 shade=mix(uHor*.42,uZen*.8,.35)*(1.-.45*smoothstep(.5,.95,a)), k=shade+uSunC*lit*(.24+.5*pow(s,5.)); k=mix(k,k*.35+uGlow*.55*exp(-d.y*3.),uRuin*.6); c=mix(c,k,m*smoothstep(.015,.16,d.y)*uCloud.z); }
 gl_FragColor=vec4(c,1.); }` }));
sky.frustumCulled = false; sky.renderOrder = -10;

// smoke, fire, dust, sparks: camera-facing pictures, drawn small and laid over the frame -----------------------------------
const MAX = 5200, spriteGeo = new T.InstancedBufferGeometry(); spriteGeo.index = new T.BufferAttribute(new Uint16Array([0, 1, 2, 0, 2, 3]), 1); spriteGeo.setAttribute('position', new T.BufferAttribute(new Float32Array([-1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0]), 3));
const aP = new T.InstancedBufferAttribute(new Float32Array(MAX*4), 4), aC = new T.InstancedBufferAttribute(new Float32Array(MAX*4), 4), aK = new T.InstancedBufferAttribute(new Float32Array(MAX*4), 4), aD = new T.InstancedBufferAttribute(new Float32Array(MAX*4), 4);
for (const [k, a] of [['aP', aP], ['aC', aC], ['aK', aK], ['aD', aD]]) { a.setUsage(T.DynamicDrawUsage); spriteGeo.setAttribute(k, a); }
export const depthU = { tDepth:{ value:null }, uNF:{ value:new T.Vector2(.3, 4000) }, uRes:{ value:new T.Vector2(1, 1) } };
// aP pos size, aC colour alpha, aK kind(0 smoke 1 flame 2 glow 3 streak) seed age turn, aD stretch direction + length
const spriteMat = new T.ShaderMaterial({ side:T.DoubleSide, transparent:true, depthTest:false, depthWrite:false, blending:T.CustomBlending, blendSrc:T.OneFactor, blendDst:T.OneMinusSrcAlphaFactor, uniforms:{ ...U, ...depthU },
  vertexShader:`attribute vec4 aP,aC,aK,aD; varying vec2 vU; varying vec4 vC,vK; varying float vZ; varying vec3 vW;
void main(){ vU=position.xy; vC=aC; vK=aK; vec3 R=vec3(viewMatrix[0][0],viewMatrix[1][0],viewMatrix[2][0]), Y=vec3(viewMatrix[0][1],viewMatrix[1][1],viewMatrix[2][1]); vec3 w;
 if(aK.x>2.5){ vec3 d=normalize(aD.xyz); vec3 s=normalize(cross(d,aP.xyz-cameraPosition)); w=aP.xyz+d*position.y*aD.w+s*position.x*aP.w; }
 else if(aK.x>.5&&aK.x<1.5){ vec3 F=normalize(vec3(R.x,0.,R.z)); w=aP.xyz+F*position.x*aP.w*.62+vec3(aD.x,1.,aD.z)*(position.y+.8)*aP.w; }
 else { float c=cos(aK.w),s=sin(aK.w); vec2 q=mat2(c,s,-s,c)*position.xy; w=aP.xyz+(R*q.x+Y*q.y)*aP.w; }
 vW=w; vec4 v=viewMatrix*vec4(w,1.); vZ=-v.z; gl_Position=projectionMatrix*v; }`,
  fragmentShader:`varying vec2 vU; varying vec4 vC,vK; varying float vZ; varying vec3 vW; uniform sampler2D tDepth; uniform vec2 uNF,uRes; ${SKY}\n${LIGHT}
void main(){ float z=texture2D(tDepth,gl_FragCoord.xy/uRes).x; z=uNF.x*uNF.y/(uNF.y-z*(uNF.y-uNF.x)); float r=length(vU);
 float soft; vec4 o=vec4(0.); if(vZ<.4) discard;
 if(vK.x<.5){ if(r>1.) discard; soft=clamp((z-vZ)/(vC.a>0.?2.5:1.)+.0,0.,1.)*clamp((vZ-1.)/10.,0.,1.); if(soft<=0.) discard;
  vec2 p=vU*.17+vK.y*vec2(7.3,3.1); float n=texture2D(uNoise,p+uTime*.006).r, m=texture2D(uNoise,p*2.7-uTime*.01).a; float rough=1.+.55*step(.01,vK.z); float d=(1.-r*r)*1.15+((n-.5)*1.5+(m-.5)*.75)*rough-.12-.16*step(.01,vK.z); float a=smoothstep(.0,.62,d)*abs(vC.a)*soft; if(a<.003) discard;
  vec3 up=vec3(viewMatrix[0][1],viewMatrix[1][1],viewMatrix[2][1]), rt=vec3(viewMatrix[0][0],viewMatrix[1][0],viewMatrix[2][0]), bk=vec3(viewMatrix[0][2],viewMatrix[1][2],viewMatrix[2][2]); vec3 N=normalize(rt*(vU.x+(n-.5)*1.6)+up*(vU.y+(m-.5)*1.6)+bk*.7);
  vec3 L=mix(uHor,uZen,.4+.4*N.y)*.62+uSunC*max(dot(N,uSun)*.6+.35,0.)*.38+fires(vW,N)*.5; vec3 k=fogged(vC.rgb*L,vW); float he=vK.z*smoothstep(.1,.9,d+(m-.5)*.8); if(he>.01) k+=mix(vec3(.9,.12,.01),vec3(3.2,1.35,.32),smoothstep(.25,.9,he))*he*1.6; o=vec4(k*a,a); }
 else if(vK.x<1.5){ soft=clamp((z-vZ)/2.+.3,0.,1.)*clamp((vZ-10.)/30.,0.,1.)*smoothstep(0.,.16,(vU.y+1.)*.5+(1.-abs(vU.x))*.05); vec2 u=vec2(vU.x,(vU.y+1.)*.5); float t=uTime*(.75+.5*vK.y); float n=texture2D(uNoise,vec2(u.x*.21+vK.y*5.,u.y*.3-t*.42)).r, m=texture2D(uNoise,vec2(u.x*.5+vK.y*9.,u.y*.62-t*.8)).a; float w=(n-.5)*.9*u.y; float body=1.-abs(u.x+w)/(.2+.62*pow(1.-u.y,.75)*smoothstep(0.,.12,u.y+.05)); float d=body*1.1+(m-.5)*1.5*(.3+u.y)-u.y*.75; float a=smoothstep(.0,.35,d)*vC.a*soft; if(a<.004) discard;
  float h=smoothstep(.05,.95,d); vec3 c=mix(vec3(.75,.09,.008),vec3(2.2,.62,.06),h); c=mix(c,vec3(3.4,1.9,.6),smoothstep(.65,1.15,d)); o=vec4(c*vC.rgb*a,a*.55); }
 else if(vK.x<2.5){ if(r>1.) discard; soft=clamp((z-vZ)/(vK.z>0.?vK.z:.6)+.25,0.,1.); float a=pow(1.-r,2.2)*vC.a*soft; o=vec4(vC.rgb*a,0.); }
 else { soft=step(vZ,z+.2); float a=pow(1.-abs(vU.x),1.5)*(1.-abs(vU.y)*abs(vU.y))*vC.a*soft; o=vec4(vC.rgb*a,a*vK.z); }
 gl_FragColor=o; }` });
const spriteMesh = new T.Mesh(spriteGeo, spriteMat); spriteMesh.frustumCulled = false; export const spriteScene = new T.Scene(); spriteScene.add(spriteMesh);
let list = [];
export const S = {                                      // everything here lives one frame
  clear() { list = []; },
  add(k, x, y, z, size, r, g, b, a, seed = 0, age = 0, turn = 0, d) { if (a > .003 || a < -.003) list.push([x, y, z, size, r, g, b, a, k, seed, age, turn, d ? d[0] : 0, d ? d[1] : 0, d ? d[2] : 0, d ? d[3] : 0]); },
  smoke(x, y, z, s, c, a, seed) { this.add(0, x, y, z, s, c[0], c[1], c[2], a, hash(seed), 0, seed*2.4 + (hash(seed + 3) - .5)*U.uTime.value*.25); },
  fire(x, y, z, s, heat, a, seed, c = [.10, .085, .08]) { this.add(0, x, y, z, s, c[0], c[1], c[2], a, hash(seed), heat, seed*2.4 + (hash(seed + 3) - .5)*U.uTime.value*.5); },
  flame(x, y, z, s, a, seed, wind = .1) { this.add(1, x, y, z, s, 1, 1, 1, a, hash(seed), 0, 0, [wind, 1, wind*.4, 0]); },
  glow(x, y, z, s, c, a, soft = 0) { this.add(2, x, y, z, s, c[0], c[1], c[2], a, 0, soft); },
  streak(p, q, w, c, a, solid = 0) { const d = q.clone().sub(p), l = d.length()/2; if (l < 1e-4) return; const m = p.clone().add(q).multiplyScalar(.5); this.add(3, m.x, m.y, m.z, w, c[0], c[1], c[2], a, 0, solid, 0, [d.x/l/2, d.y/l/2, d.z/l/2, l]); }
};
function flush(cam) {
  const f = new T.Vector3(); cam.getWorldDirection(f); const e = cam.position; for (const s of list) s.z = (s[0] - e.x)*f.x + (s[1] - e.y)*f.y + (s[2] - e.z)*f.z;
  const L = list.filter(s => s.z > -s[3]).sort((a, b) => b.z - a.z).slice(-MAX); L.forEach((s, i) => { aP.array.set(s.slice(0, 4), i*4); aC.array.set(s.slice(4, 8), i*4); aK.array.set(s.slice(8, 12), i*4); aD.array.set(s.slice(12, 16), i*4); });
  for (const a of [aP, aC, aK, aD]) a.needsUpdate = true; spriteGeo.instanceCount = L.length; return L.length;
}

// the camera's picture -----------------------------------------------------------------------------------------------------
const quad = new T.Mesh(new T.PlaneGeometry(2, 2)), qs = new T.Scene(), qc = new T.OrthographicCamera(-1, 1, 1, -1, 0, 1); qs.add(quad);
const pass = (frag, uniforms) => new T.ShaderMaterial({ depthTest:false, depthWrite:false, uniforms, vertexShader:'varying vec2 u; void main(){ u=uv; gl_Position=vec4(position.xy,0.,1.); }', fragmentShader:'varying vec2 u;\n' + frag });
export class Film {
  constructor(w, h, canvas) {
    this.w = w; this.h = h; const r = this.r = new T.WebGLRenderer({ canvas, antialias:false, preserveDrawingBuffer:true }); r.setSize(w, h, false); r.shadowMap.enabled = true; r.shadowMap.type = T.PCFShadowMap; r.toneMapping = T.NoToneMapping; r.outputColorSpace = T.LinearSRGBColorSpace; r.autoClear = false;
    const rt = (W, H, o = {}) => new T.WebGLRenderTarget(W, H, { type:T.HalfFloatType, minFilter:T.LinearFilter, magFilter:T.LinearFilter, depthBuffer:false, ...o });
    this.main = rt(w, h, { depthBuffer:true, samples:4, depthTexture:new T.DepthTexture(w, h, T.UnsignedIntType) }); this.fx = rt(w >> 1, h >> 1); this.comp = rt(w, h); this.lens = rt(w, h); this.b1 = rt(w >> 2, h >> 2); this.b2 = rt(w >> 2, h >> 2); this.b3 = rt(w >> 4, h >> 4); this.b4 = rt(w >> 4, h >> 4); this.ao = rt(w >> 1, h >> 1); this.ao2 = rt(w >> 1, h >> 1);
    depthU.tDepth.value = this.main.depthTexture; depthU.uRes.value.set(w >> 1, h >> 1);
    const D = { tDepth:depthU.tDepth, uNF:depthU.uNF }, t = () => ({ value:null }), Z = 'uniform sampler2D tDepth; uniform vec2 uNF; float lin(vec2 p){ float z=texture2D(tDepth,p).x; return uNF.x*uNF.y/(uNF.y-z*(uNF.y-uNF.x)); }\n';
    this.pAo = pass(Z + `uniform vec2 uK; uniform float uF; vec3 P(vec2 p){ float z=lin(p); return vec3((p*2.-1.)*uK*z,-z); }
void main(){ vec3 c=P(u); if(-c.z>900.){ gl_FragColor=vec4(1.); return; } vec3 n=normalize(cross(dFdx(c),dFdy(c))); float R=clamp(-c.z*.05,.5,7.), a=0., g=fract(52.98*fract(dot(gl_FragCoord.xy,vec2(.0671,.00584))))*6.28; vec2 s=R/(-c.z*uK*2.);
 for(int i=0;i<9;i++){ float k=(float(i)+.5)/9., t=g+float(i)*2.4; vec3 v=P(u+vec2(cos(t),sin(t))*s*sqrt(k))-c; float d=length(v); a+=max(dot(v,n)/d-.12,0.)*smoothstep(R*1.6,0.,d); } gl_FragColor=vec4(clamp(1.-a/9.*2.6,0.,1.)); }`, { ...D, uK:{ value:new T.Vector2() }, uF:{ value:0 } });
    this.pBl = pass(Z + `uniform sampler2D a; uniform vec2 d; void main(){ float z=lin(u),s=0.,w=0.; for(int i=-3;i<=3;i++){ vec2 p=u+d*float(i); float k=exp(-abs(lin(p)-z)/(z*.02+.1)); s+=texture2D(a,p).r*k; w+=k; } gl_FragColor=vec4(s/w); }`, { ...D, a:t(), d:{ value:new T.Vector2() } });
    this.pComp = pass(`uniform sampler2D a,b,o; void main(){ vec4 f=texture2D(b,u); vec3 c=texture2D(a,u).rgb; float k=texture2D(o,u).r; float l=dot(c,vec3(.3,.6,.1)); c*=mix(k,1.,clamp(l*.35,0.,.7)); gl_FragColor=vec4(c*(1.-f.a)+f.rgb,1.); }`, { a:t(), b:t(), o:t() });
    this.pLens = pass(Z + `uniform sampler2D a; uniform mat4 uInv,uPrev; uniform float uMb,uFoc,uAp; uniform vec2 px; uniform vec3 uDir;
float coc(float z){ return clamp(uAp*max(abs(z-uFoc)/z-.22,0.),0.,1.); }
void main(){ float zd=texture2D(tDepth,u).x; vec4 q=uInv*vec4(vec3(u,zd)*2.-1.,1.); vec4 p=uPrev*q; vec2 v=(u-(p.xy/p.w*.5+.5))*uMb; float l=length(v); v*=min(1.,.09/max(l,1e-5)); vec3 c=texture2D(a,u).rgb; float g=fract(52.98*fract(dot(gl_FragCoord.xy,vec2(.0671,.00584))));
 if(l>.0012){ float w=1.; for(int i=0;i<10;i++){ c+=texture2D(a,u-v*((float(i)+g)/10.-.5)).rgb; w+=1.; } c/=w; }
 if(uAp>0.){ float z=lin(u), r=coc(z); vec3 s=c; float w=1.; for(int i=0;i<26;i++){ float t=float(i)*2.39996+g*6.28, k=sqrt((float(i)+.5)/26.); vec2 o=vec2(cos(t),sin(t))*k*px*15.; float zs=lin(u+o), cs=coc(zs); float h=(zs<z?cs:min(cs,r)); float m=smoothstep(k-.25,k,h); s+=texture2D(a,u+o).rgb*m; w+=m; } c=s/w; }
 gl_FragColor=vec4(c,1.); }`, { ...D, a:t(), uInv:{ value:new T.Matrix4() }, uPrev:{ value:new T.Matrix4() }, uMb:{ value:1 }, uFoc:{ value:10 }, uAp:{ value:0 }, px:{ value:new T.Vector2(1/w, 1/h) }, uDir:{ value:V() } });
    this.pDown = pass(`uniform sampler2D a; uniform vec2 d; uniform float k; void main(){ vec3 c=vec3(0.); for(int y=0;y<2;y++)for(int x=0;x<2;x++) c+=min(texture2D(a,u+(vec2(x,y)-.5)*d).rgb,vec3(9.)); c*=.25; float l=max(c.r,max(c.g,c.b)); gl_FragColor=vec4(c*max(l-k,0.)/max(l,1e-4),1.); }`, { a:t(), d:{ value:new T.Vector2() }, k:{ value:1 } });
    this.pBlur = pass(`uniform sampler2D a; uniform vec2 d; void main(){ vec3 c=vec3(0.); float w=0.; for(int i=-6;i<=6;i++){ float k=exp(-float(i*i)/14.); c+=texture2D(a,u+d*float(i)).rgb*k; w+=k; } gl_FragColor=vec4(c/w,1.); }`, { a:t(), d:{ value:new T.Vector2() } });
    this.pEnd = pass(`uniform sampler2D a,b,c; uniform float uT,uExp,uSat,uFlash,uFade,uVig,uCa; uniform vec3 uTint,uLift;
vec3 aces(vec3 x){ return clamp((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0.,1.); }
void main(){ vec2 k=(u-.5); vec2 ca=k*dot(k,k)*uCa; vec3 s=vec3(texture2D(a,u+ca).r,texture2D(a,u).g,texture2D(a,u-ca).b); s+=texture2D(b,u).rgb*.38+texture2D(c,u).rgb*.34; s=mix(s,vec3(1.6,1.52,1.42)*1.6,uFlash); s*=uExp*uTint*uFade*uFade; s*=1.-uVig*smoothstep(.12,.85,dot(k*vec2(1.,.8),k*vec2(1.,.8))*2.2);
 s=aces(s); float l=dot(s,vec3(.2126,.7152,.0722)); s=mix(vec3(l),s,uSat); s=pow(s,vec3(1./2.2)); s=s+uLift*(1.-s)*(1.-s); float g=fract(sin(dot(gl_FragCoord.xy+fract(uT*7.13)*311.,vec2(12.9898,78.233)))*43758.5453)-.5; s+=g*.022*(1.-l*.6); gl_FragColor=vec4(s*smoothstep(0.,.25,uFade),1.); }`, { a:t(), b:t(), c:t(), uT:{ value:0 }, uExp:{ value:1 }, uSat:{ value:.9 }, uFlash:{ value:0 }, uFade:{ value:1 }, uVig:{ value:.5 }, uCa:{ value:.012 }, uTint:{ value:V(1, 1, 1) }, uLift:{ value:V(0, 0, 0) } });
  }
  run(m, target) { quad.material = m; this.r.setRenderTarget(target); this.r.render(qs, qc); }
  render(scene, cam, prevCam, o) {
    const r = this.r, w = this.w, h = this.h; U.uEye.value.copy(cam.position); depthU.uNF.value.set(cam.near, cam.far);
    r.setRenderTarget(this.main); r.clear(); r.render(scene, cam);
    const k = Math.tan(cam.fov*Math.PI/360); this.pAo.uniforms.uK.value.set(k*cam.aspect, k); this.run(this.pAo, this.ao);
    const B = this.pBl.uniforms; B.a.value = this.ao.texture; B.d.value.set(2/w, 0); this.run(this.pBl, this.ao2); B.a.value = this.ao2.texture; B.d.value.set(0, 2/h); this.run(this.pBl, this.ao);
    const n = flush(cam); r.setRenderTarget(this.fx); r.setClearColor(0, 0); r.clear(); if (n) r.render(spriteScene, cam);
    const C = this.pComp.uniforms; C.a.value = this.main.texture; C.b.value = this.fx.texture; C.o.value = this.ao.texture; this.run(this.pComp, this.comp);
    const L = this.pLens.uniforms; L.a.value = this.comp.texture; L.uInv.value.multiplyMatrices(cam.matrixWorld, cam.projectionMatrixInverse); prevCam.updateMatrixWorld(); L.uPrev.value.multiplyMatrices(prevCam.projectionMatrix, prevCam.matrixWorldInverse); L.uMb.value = o.blur ?? 1; L.uFoc.value = o.focus ?? 10; L.uAp.value = o.aperture ?? 0; this.run(this.pLens, this.lens);
    const D = this.pDown.uniforms, G = this.pBlur.uniforms; D.a.value = this.lens.texture; D.d.value.set(2/w, 2/h); D.k.value = o.bloom ?? 1.1; this.run(this.pDown, this.b1);
    G.a.value = this.b1.texture; G.d.value.set(4/w, 0); this.run(this.pBlur, this.b2); G.a.value = this.b2.texture; G.d.value.set(0, 4/h); this.run(this.pBlur, this.b1);
    D.a.value = this.b1.texture; D.d.value.set(8/w, 8/h); D.k.value = 0; this.run(this.pDown, this.b3); G.a.value = this.b3.texture; G.d.value.set(16/w, 0); this.run(this.pBlur, this.b4); G.a.value = this.b4.texture; G.d.value.set(0, 16/h); this.run(this.pBlur, this.b3);
    const E = this.pEnd.uniforms; E.a.value = this.lens.texture; E.b.value = this.b1.texture; E.c.value = this.b3.texture; E.uT.value = U.uTime.value; E.uExp.value = o.exposure ?? 1; E.uSat.value = o.sat ?? .9; E.uFlash.value = o.flash ?? 0; E.uFade.value = o.fade ?? 1; E.uVig.value = o.vignette ?? .5; if (o.tint) E.uTint.value.fromArray(o.tint); if (o.lift) E.uLift.value.fromArray(o.lift); this.run(this.pEnd, null);
    return n;
  }
}
