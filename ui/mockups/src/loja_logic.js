const DATA = __DATA__;
const TAG = {Rookie:'Voo',Dash:'Velocidade',Skylark:'Vento',Hook:'Cabos',Bastion:'Defesa',Volt:'Elétrico',Medic:'Suporte',Titan:'Força',Tyrant:'Completo',Butcher:'Força bruta',Comet:'Velocidade',Eclipse:'Sombra',Ember:'Fogo',Warden:'Controle',Howl:'Som',Mirror:'Ilusão'};
const KIND = {
  dash:['AVANÇO','Te joga para frente num instante. Serve para entrar e sair da briga.'],
  projectile:['PROJÉTIL','Atira de longe. Acerta quem tenta fugir.'],
  area:['ÁREA','Atinge todo mundo em volta de uma vez.'],
  pull:['PUXÃO','Traz o alvo para perto de você.'],
  shield:['DEFESA','Bloqueia ou reduz o dano que você recebe.'],
  status:['EFEITO','Muda a luta: cura, prende ou fortalece.']
};
const RAR = {Common:['COMUM',600,'#9A9CA2'],Rare:['RARA',1500,'#8FB0D8'],Legendary:['LENDÁRIA',4000,'#C4B07C']};
const BR = (n) => String(n).replace(/\B(?=(\d{3})+(?!\d))/g,'.');
function shade(hex, f) {
  const n = parseInt(hex.slice(1),16); const c=[n>>16,(n>>8)&255,n&255].map(x=>Math.max(0,Math.min(255,Math.round(x*f))));
  return '#'+c.map(x=>x.toString(16).padStart(2,'0')).join('');
}
function cuboid(out, x,y,z,w,h,d,col,decal) {
  const base='position:absolute;left:50%;top:50%;box-sizing:border-box;border:1px solid rgba(0,0,0,0.28);';
  const f=(W,H,rot,t,c)=>out.push({style: base+'width:'+W+'px;height:'+H+'px;margin-left:'+(-W/2)+'px;margin-top:'+(-H/2)+'px;background:'+c+';transform:translate3d('+x+'px,'+y+'px,'+z+'px) '+rot+' translateZ('+t+'px)'});
  f(w,h,'',d/2,shade(col,1));
  f(w,h,'rotateY(180deg)',d/2,shade(col,0.62));
  f(d,h,'rotateY(90deg)',w/2,shade(col,0.8));
  f(d,h,'rotateY(-90deg)',w/2,shade(col,0.8));
  f(w,d,'rotateX(90deg)',h/2,shade(col,1.12));
  f(w,d,'rotateX(-90deg)',h/2,shade(col,0.5));
  if (decal) out.push({style:'position:absolute;left:50%;top:50%;width:'+decal.w+'px;height:'+decal.h+'px;margin-left:'+(-decal.w/2)+'px;margin-top:'+(-decal.h/2)+'px;background:'+decal.c+';transform:translate3d('+(x+(decal.dx||0))+'px,'+(y+decal.dy)+'px,'+z+'px) translateZ('+(d/2+0.6)+'px)'});
}
const KITS = {
  Rookie:['cape','belt'], RookieNightShift:['cap','plate','belt'], RookieComicStar:['cape','mask','gloves','boots'],
  Dash:['mohawk','boots'], DashTrackStar:['cap','boots','belt'], DashNeonCourier:['backpack','helmet','gloves'],
  Skylark:['wings','mask'], SkylarkSunrise:['wings','hood'], SkylarkStormFront:['cape','hood','pads'],
  Hook:['gloves','belt','backpack'], HookDockWorker:['helmet','gloves','boots','plate'], HookCableCar:['tallhat','backpack','belt'],
  Bastion:['bulk','pads','plate','helmet'], BastionFirefighter:['bulk','helmet','boots','shield'], BastionMonument:['bulk','crown','pads','plate'],
  Volt:['antenna','gloves','boots'], VoltSubstation:['helmet','plate','backpack'], VoltBlueArc:['mohawk','pads','flames'],
  Medic:['cap','belt','backpack'], MedicNightRound:['mask','plate','belt'], MedicFieldUnit:['helmet','backpack','pads','belt'],
  Titan:['bulk','pads','gloves','boots'], TitanConstruction:['bulk','helmet','plate','gloves','boots'], TitanBronzeGiant:['bulk','pads','plate','mask'],
  Tyrant:['crown','cape'], TyrantCrimsonCrown:['crown','cape','pads'], TyrantObsidian:['horns','pads','plate','gloves'],
  Butcher:['bulk','gloves','belt'], ButcherScrapyard:['bulk','plate','helmet','boots'], ButcherWreckingBall:['bulk','helmet','gloves','ball'],
  Comet:['mohawk','boots'], CometRedline:['helmet','boots','belt'], CometSolarFlare:['flames','mohawk','cape'],
  Eclipse:['hood','cape'], EclipseNewMoon:['hood','pads','belt'], EclipseBloodMoon:['horns','cape','mask'],
  Ember:['flames','gloves'], EmberCharcoal:['plate','flames','boots'], EmberBlueFlame:['flames','mohawk','pads'],
  Warden:['helmet','belt','gloves'], WardenRustIron:['mask','ball','belt'], WardenHighSecurity:['helmet','plate','pads','shield'],
  Howl:['speakers','antenna'], HowlStaticNoise:['tvhead','speakers'], HowlSubwoofer:['speakers','backpack','pads'],
  Mirror:['mask','panels'], MirrorGlassHouse:['panels','tallhat','pads'], MirrorInverted:['mask','cape','panels']
};
function rigFaces(pal, kit, sc) {
  const [p,s,a]=pal; const out=[]; const k=(n)=>kit.indexOf(n)>=0; const bulk=k('bulk');
  const C=(x,y,z,w,h,d,col,dec)=>cuboid(out,x*sc,y*sc,z*sc,w*sc,h*sc,d*sc,col,dec?{w:dec.w*sc,h:dec.h*sc,dy:dec.dy*sc,c:dec.c}:null);
  const tw=bulk?84:68, ax=bulk?59:51, aw=bulk?38:34;
  C(-ax,-20,0,aw,68,34,p); C(ax,-20,0,aw,68,34,p);
  C(-17,48,0,34,68,34,s); C(17,48,0,34,68,34,s);
  C(0,-20,0,tw,68,34,p,k('plate')||k('panels')||k('speakers')?null:{w:tw-14,h:10,dy:-14,c:a});
  if (!k('tvhead')) C(0,-74,0,40,40,40,s,k('mask')||k('hood')?null:{w:30,h:8,dy:-2,c:a});
  const dk=(c)=>shade(c,0.7);
  if (k('tvhead')) { C(0,-78,0,52,44,40,'#3A3C42',{w:40,h:30,dy:0,c:a}); C(10,-108,0,3,18,3,'#888'); C(-10,-108,0,3,18,3,'#888'); }
  if (k('helmet')) C(0,-84,0,46,26,46,dk(s));
  if (k('cap')) { C(0,-96,0,44,8,44,p); C(0,-92,26,40,4,14,p); }
  if (k('hood')) C(0,-78,-4,48,48,42,dk(p));
  if (k('mask')) C(0,-74,21,40,20,3,a);
  if (k('tallhat')) C(0,-112,0,32,34,32,dk(p));
  if (k('mohawk')) C(0,-102,-2,8,16,40,a);
  if (k('antenna')) C(10,-110,0,4,30,4,a);
  if (k('crown')) { C(0,-96,0,44,6,44,a); C(-14,-104,0,7,12,7,a); C(0,-106,0,7,16,7,a); C(14,-104,0,7,12,7,a); }
  if (k('horns')) { C(-16,-104,0,8,22,8,a); C(16,-104,0,8,22,8,a); }
  if (k('cape')) C(0,4,-21,tw+4,116,4,dk(s));
  if (k('wings')) { C(-ax-24,-30,-22,58,52,4,shade(s,0.9)); C(ax+24,-30,-22,58,52,4,shade(s,0.9)); }
  if (k('backpack')) C(0,-18,-27,tw-16,56,18,dk(s));
  if (k('pads')) { C(-ax,-58,0,aw+10,14,42,a); C(ax,-58,0,aw+10,14,42,a); }
  if (k('plate')) C(0,-24,20,tw-10,48,6,a);
  if (k('panels')) { C(0,-20,19,tw-8,60,2,'#C9D0D9'); C(-ax,-30,19,aw-6,40,2,'#AEB6C0'); C(ax,-30,19,aw-6,40,2,'#AEB6C0'); }
  if (k('speakers')) { C(-16,-26,19,26,26,4,'#1E1F24',{w:14,h:14,dy:0,c:a}); C(16,-26,19,26,26,4,'#1E1F24',{w:14,h:14,dy:0,c:a}); }
  if (k('gloves')) { C(-ax,8,0,aw+6,20,40,a); C(ax,8,0,aw+6,20,40,a); }
  if (k('boots')) { C(-17,74,2,38,20,40,dk(s)); C(17,74,2,38,20,40,dk(s)); }
  if (k('belt')) C(0,10,0,tw+4,8,38,a);
  if (k('shield')) C(-ax-24,-12,0,8,84,60,a);
  if (k('ball')) { C(-ax,40,0,6,30,6,'#777'); C(-ax,66,0,32,32,32,'#4A4C52'); }
  if (k('flames')) { C(-ax,-68,0,20,20,20,a); C(ax,-68,0,20,20,20,a); C(0,-100,0,16,16,16,a); }
  return out;
}
const MINI='position:absolute;left:50%;top:58%;width:0;height:0;transform-style:preserve-3d;transform:rotateX(-10deg) rotateY(-28deg)';
const CH = {}; DATA.chars.forEach(c=>CH[c.id]=c);
class Component extends DCLogic {
  v(k,d){ const s=this.state||{}; const p=this.props||{}; if (s[k]!==undefined) return s[k]; if (p[k]!==undefined && p[k]!==null && p[k]!=='') return p[k]; return d; }
  renderVals() {
    const mode=this.v('mode','loja'), tab=this.v('tab','herois'), view=this.v('view','resumo');
    const credits=this.v('credits',1250), angle=this.v('angle',-28);
    const ownC=this.v('ownC',['Rookie','Dash']), ownS=this.v('ownS',['RookieNightShift','DashTrackStar','ButcherScrapyard']);
    const eqHero=this.v('eqHero','Dash'), eqSkin=this.v('eqSkin',{Dash:'DashTrackStar',Butcher:'ButcherScrapyard'});
    const team = tab==='herois'?'Hero':'Variant';
    const inv = mode==='inv';
    const has=(id)=>CH[id].team==='Variant'||ownC.indexOf(id)>=0;
    let list=DATA.chars.filter(c=>c.team===team && (!inv || has(c.id)));
    let sel=this.v('sel', (team==='Hero'&&!inv)?'Skylark':list[0].id); if (!list.find(c=>c.id===sel)) sel=list[0].id;
    const C=CH[sel]; const isHero=C.team==='Hero';
    const skinsOf=(id)=>[{id:'Default',owner:id,nm:'Padrão',theme:'O modelo original',rar:null,pal:CH[id].pal,kit:KITS[id]}].concat(DATA.skins.filter(k=>k.owner===id).map(k=>Object.assign({kit:KITS[k.id]||KITS[id]},k)));
    const ownsSkin=(k)=>k.id==='Default'||ownS.indexOf(k.id)>=0;
    const eqOf=(id)=>eqSkin[id]||'Default';
    let skinId=this.v('skin', inv?eqOf(sel):'Default');
    let skinList=skinsOf(sel).filter(k=>!inv||ownsSkin(k));
    if (!skinList.find(k=>k.id===skinId)) skinId='Default';
    const SK=skinList.find(k=>k.id===skinId)||skinList[0];
    const shownSkin = view==='skins' ? SK : (inv ? (skinsOf(sel).find(k=>k.id===eqOf(sel))||skinsOf(sel)[0]) : skinsOf(sel)[0]);
    const set=(o)=>this.setState(o);
    const coin=true;
    // cards
    const cards=list.map(c=>{
      const selected=c.id===sel; const owned=has(c.id); let st='', stCol='#9A9CA2', price=false;
      const nOwn=skinsOf(c.id).filter(ownsSkin).length;
      if (c.team==='Variant') { st = inv ? nOwn+(nOwn===1?' SKIN':' SKINS') : 'SÓ SKINS'; }
      else if (inv) { st = c.id===eqHero?'EQUIPADO':nOwn+(nOwn===1?' SKIN':' SKINS'); if (c.id===eqHero) stCol='#C4B07C'; }
      else if (owned) { st = c.id===eqHero?'EQUIPADO':'COMPRADO'; if (c.id===eqHero) stCol='#C4B07C'; }
      else { price=true; st=BR(c.price); stCol='#ECEAE4'; }
      const cs = inv ? (skinsOf(c.id).find(k=>k.id===eqOf(c.id))||skinsOf(c.id)[0]) : skinsOf(c.id)[0];
      return { nm:c.nm.toUpperCase(), tag:TAG[c.id], st, price, noprice:!price,
        stStyle:'font-family:Oswald,sans-serif;font-size:14px;letter-spacing:0.5px;color:'+stCol,
        box:'all:unset;cursor:pointer;height:176px;box-sizing:border-box;background:'+(selected?'#22252C':'#1B1D23')+';border:'+(selected?'2px solid #C4B07C':'1px solid rgba(255,255,255,0.12)')+';border-radius:3px;padding:10px;display:flex;flex-direction:column;justify-content:space-between',
        mini: rigFaces(cs.pal, cs.kit, 0.32), miniStyle: MINI,
        pick:()=>set({sel:c.id, view:'resumo', skin:undefined}) };
    });
    // moves
    const moves=C.moves.map((m,i)=>({ num:String(i+1), key:m.k, nm:m.n, kind:KIND[m.kind][0], why: i===3 ? 'Golpe final. A barra enche enquanto você luta; '+KIND[m.kind][1].charAt(0).toLowerCase()+KIND[m.kind][1].slice(1) : KIND[m.kind][1],
      slot: 'width:64px;height:64px;flex-shrink:0;box-sizing:border-box;border-radius:3px;background:rgba(15,17,22,0.85);border:'+(i===3?'2px solid #C4B07C':'1px solid rgba(255,255,255,0.16)')+';position:relative',
      numStyle:'position:absolute;left:6px;top:2px;font-family:Oswald,sans-serif;font-size:22px;color:'+(i===3?'#C4B07C':'#ECEAE4') }));
    // skin cards
    const skinCards=skinList.map(k=>{
      const owned=ownsSkin(k), equipped=eqOf(sel)===k.id, selected=k.id===SK.id; const r=k.rar?RAR[k.rar]:null;
      let st, stCol='#9A9CA2', price=false;
      if (inv) { st = equipped?'EQUIPADO':'EQUIPAR'; stCol = equipped?'#C4B07C':'#ECEAE4'; }
      else if (owned) st = equipped?'EQUIPADO':'JÁ É SEU';
      else { price=true; st=BR(r[1]); stCol='#ECEAE4'; }
      return { nm:k.nm, theme:k.theme, rar: r?r[0]:'PADRÃO', st, price, noprice:!price,
        rarStyle:'font-size:11px;letter-spacing:1.5px;font-weight:700;color:'+(r?r[2]:'#9A9CA2'),
        stStyle:'font-family:Oswald,sans-serif;font-size:15px;color:'+stCol,
        box:'all:unset;cursor:pointer;box-sizing:border-box;height:236px;background:'+(selected?'#22252C':'#1B1D23')+';border:'+(selected?'2px solid #C4B07C':'1px solid rgba(255,255,255,0.12)')+';border-radius:3px;padding:12px;display:flex;flex-direction:column;gap:8px',
        mini: rigFaces(k.pal, k.kit, 0.36), miniStyle: MINI,
        pick:()=>set({skin:k.id}) };
    });
    // main action
    let act={label:'',sub:'',subCol:'#9A9CA2',on:null,style:'off'};
    const buy=(kind,id,price,title,what)=>()=>set({confirm:{kind,id,price,title,what}});
    if (view==='skins') {
      const owned=ownsSkin(SK), equipped=eqOf(sel)===SK.id;
      if (inv) act = equipped ? {label:'EQUIPADO',sub:SK.nm+' está em uso',style:'off'} : {label:'EQUIPAR SKIN',sub:SK.nm,style:'go',on:()=>{const e=Object.assign({},eqSkin); e[sel]=SK.id; set({eqSkin:e});}};
      else if (owned) act={label:'JÁ É SEU',sub:'Equipe pelo inventário',style:'alt',on:()=>set({mode:'inv',view:'skins'})};
      else if (isHero && !has(sel)) act={label:'COMPRE O HERÓI ANTES',sub:'Skin '+RAR[SK.rar][0].toLowerCase()+' · '+BR(RAR[SK.rar][1])+' créditos',style:'off'};
      else { const pr=RAR[SK.rar][1]; act = credits>=pr ? {label:'COMPRAR SKIN · '+BR(pr),sub:'Você fica com '+BR(credits-pr),style:'go',on:buy('skin',SK.id,pr,SK.nm,'Skin '+RAR[SK.rar][0].toLowerCase()+' para '+C.nm)} : {label:'COMPRAR SKIN · '+BR(pr),sub:'Faltam '+BR(pr-credits)+' créditos',subCol:'#D88A8C',style:'off'}; }
    } else if (!isHero) {
      act={label:'SORTEADA NA PARTIDA',sub: inv?'A skin equipada vale quando ela cair com você':'Variantes não se compram. Compre skins para ela',style:'off'};
    } else if (inv) {
      act = eqHero===sel ? {label:'EQUIPADO',sub:'Você entra na partida com '+C.nm,style:'off'} : {label:'EQUIPAR',sub:'Usar '+C.nm+' na próxima partida',style:'go',on:()=>set({eqHero:sel})};
    } else if (has(sel)) {
      act={label:'JÁ É SEU',sub:'Equipe pelo inventário',style:'alt',on:()=>set({mode:'inv',view:'resumo'})};
    } else {
      act = credits>=C.price ? {label:'COMPRAR · '+BR(C.price),sub:'Você fica com '+BR(credits-C.price),style:'go',on:buy('hero',sel,C.price,C.nm,'Herói · '+TAG[sel])} : {label:'COMPRAR · '+BR(C.price),sub:'Faltam '+BR(C.price-credits)+' créditos',subCol:'#D88A8C',style:'off'};
    }
    const actStyle = 'all:unset;cursor:'+(act.on?'pointer':'default')+';height:56px;box-sizing:border-box;border-radius:3px;display:flex;flex-direction:column;align-items:center;justify-content:center;'+
      (act.style==='go'?'background:#C4B07C;color:#15161A;':act.style==='alt'?'background:#2A2C32;border:1px solid rgba(196,176,124,0.6);':'background:#24262C;border:1px solid rgba(255,255,255,0.1);color:#B8BAC0;');
    const actSub = 'font-size:11px;font-weight:600;color:'+(act.style==='go'?'rgba(21,22,26,0.75)':act.subCol||'#9A9CA2');
    let cf=this.v('confirm',null);
    if (typeof cf==='string') { const k=DATA.skins.find(x=>x.id===cf); cf = k ? {kind:'skin',id:k.id,price:RAR[k.rar][1],title:k.nm,what:'Skin '+RAR[k.rar][0].toLowerCase()+' para '+CH[k.owner].nm} : null; }
    const doBuy=()=>{ if(!cf) return; const o={credits:credits-cf.price, confirm:null, toast:'Comprado: '+cf.title};
      if (cf.kind==='hero') o.ownC=ownC.concat([cf.id]); else o.ownS=ownS.concat([cf.id]); set(o); };
    const tabBtn=(on)=>'all:unset;cursor:pointer;padding:0 14px;display:flex;align-items:center;font-family:Oswald,sans-serif;font-size:15px;letter-spacing:1px;border-bottom:2px solid '+(on?'#C4B07C':'transparent')+';color:'+(on?'#ECEAE4':'#9A9CA2');
    const subBtn=(on)=>'all:unset;cursor:pointer;flex:1;height:44px;box-sizing:border-box;border-radius:3px;display:flex;align-items:center;justify-content:center;gap:8px;font-family:Oswald,sans-serif;font-size:15px;letter-spacing:1px;background:'+(on?'#2A2C32':'#1F2127')+';border:1px solid '+(on?'#C4B07C':'rgba(255,255,255,0.16)');
    const ownedHeroes = DATA.chars.filter(c=>c.team==='Hero'&&has(c.id)).length;
    let notice='';
    if (team==='Variant') notice = inv ? 'A variante é sorteada no começo da partida. Equipe aqui a skin de cada uma.' : 'Variantes não estão à venda: cada partida sorteia uma. Aqui você compra skins para elas.';
    else if (inv) notice = 'Só heróis que você já tem: '+ownedHeroes+' de 8.';
    const ownedSkinCount=skinList.filter(ownsSkin).length, allSkinCount=skinsOf(sel).length;
    let drag=null;
    return {
      title: inv?'INVENTÁRIO':'LOJA', otherLabel: inv?'LOJA':'INVENTÁRIO',
      toOther:()=>set({mode: inv?'loja':'inv', view:'resumo', skin:undefined}),
      tabH: tabBtn(tab==='herois'), tabV: tabBtn(tab==='variantes'),
      goH:()=>set({tab:'herois',view:'resumo',sel:undefined,skin:undefined}), goV:()=>set({tab:'variantes',view:'resumo',sel:undefined,skin:undefined}),
      credits: BR(credits), cards, notice, hasNotice: !!notice,
      isResumo: view==='resumo', isDet: view==='detalhes', isSkins: view==='skins',
      back:()=>set({view:'resumo',skin:undefined}),
      openDet:()=>set({view: view==='detalhes'?'resumo':'detalhes'}), openSkins:()=>set({view: view==='skins'?'resumo':'skins', skin:undefined}),
      detBtn: subBtn(view==='detalhes'), skinBtn: subBtn(view==='skins'),
      nm: C.nm.toUpperCase(), desc: C.desc, hp: String(C.hp), teamLine: (isHero?'HERÓI · ':'VARIANTE · ')+TAG[sel].toUpperCase(),
      teamStyle:'font-size:11px;letter-spacing:1.5px;font-weight:700;color:'+(isHero?'#8FB0D8':'#D88A8C'),
      skinLine: 'Modelo: '+SK.nm, hasSkinLine: view==='skins' && SK.id!=='Default',
      moves, skinCards, skinCount: inv ? ownedSkinCount+' no inventário' : ownedSkinCount+' de '+allSkinCount+' seus',
      noSkins: inv && skinList.length===1,
      faces: rigFaces(shownSkin.pal, shownSkin.kit, 1), rigStyle:'position:absolute;left:50%;top:54%;width:0;height:0;transform-style:preserve-3d;transition:transform 0.35s ease;transform:rotateX(-10deg) rotateY('+angle+'deg)',
      rotL:()=>set({angle:angle-45}), rotR:()=>set({angle:angle+45}),
      act, actStyle, actSub, actClick: act.on,
      showConfirm: !!cf, cfTitle: cf?'Comprar '+cf.title+'?':'', cfWhat: cf?cf.what:'', cfPrice: cf?BR(cf.price):'', cfLeft: cf?'Você fica com '+BR(credits-cf.price)+' créditos':'',
      cancel:()=>set({confirm:null}), doBuy,
      toast: this.v('toast',''), hasToast: !!this.v('toast',''), closeToast:()=>set({toast:''}),
      goShop:()=>set({mode:'loja'})
    };
  }
}
