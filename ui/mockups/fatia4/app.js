{
const $ = (q, el = document) => el.querySelector(q), $$ = (q, el = document) => [...el.querySelectorAll(q)];
const dev = $('#dev'), screen = $('#screen'), room = $('#room');
const SCENES = { entrada:'Entrada', sorteio:'Sorteio', fim:'Fim de partida', loja:'Loja', dicas:'Dicas' };
const DEVS = { pc:'PC', land:'Celular deitado', port:'Celular em pé' }, SIZE = { pc:[1280,720], land:[844,390], port:[390,844] };
const fmt = n => String(Math.round(n)).replace(/\B(?=(\d{3})+$)/g, '.');
let scene = 'entrada', device = innerWidth < 620 ? 'port' : 'pc', run = 0, stops = [];
// timers and frame loops die with the scene
const after = (s, f) => { const id = setTimeout(f, s*1000); stops.push(() => clearTimeout(id)); };
const loop = f => { let on = true, t0 = performance.now(); const go = now => { if (on && f((now - t0)/1000) !== false) requestAnimationFrame(go); }; requestAnimationFrame(go); stops.push(() => on = false); };
const show = (el, s) => after(s, () => el.classList.add('in'));
const ease = x => 1 - (1 - Math.min(1, x))**3;
const roll = (el, from, to, s = .5) => loop(t => { el.textContent = fmt(from + (to - from)*ease(t/s)); return t < s; });
const fig = (id, frame = 0) => `<div class="fig" style="background-image:url(fig/${id}.webp);background-position:${frame/11*100}% 0"></div>`;
const moves = (w, tag = 'div') => w.moves.map((m, i) => `<${tag} class="mv${i === 3 ? ' sp' : ''}" data-m="${i}"><kbd>${m[0]}</kbd><span>${m[1]}</span></${tag}>`).join('');

const PLAY = {
entrada() {
  screen.innerHTML = `<video class="bg" src="entrada.mp4" poster="entrada.jpg" muted playsinline preload="auto"></video>
    <div class="who">${[['Tyrant','Você'],['Butcher','dudu77']].map(([id, p]) => `<div class="plate"><i></i><b>${WHO[id].name}</b><span class="mut">${WHO[id].line}</span><span class="${p === 'Você' ? 'you' : ''}">${p}</span></div>`).join('')}</div>
    <div class="dark"></div><button class="b skip plate">Pular</button>`;
  const v = $('video'), dark = $('.dark'), plates = $$('.who>div'); let done = false;
  v.play().catch(() => {});
  loop(() => { const t = v.currentTime; plates.forEach((p, i) => p.classList.toggle('in', t > 1.5 + i*.12 && !done)); dark.style.opacity = done ? 1 : Math.max(0, (t - 2.95)/.25); });
  v.onended = () => after(1.4, () => { if (!done) { v.currentTime = 0; v.play().catch(() => {}); } });
  $('.skip').onclick = () => { v.pause(); done = true; };
},
sorteio() {
  const ids = ['Tyrant','Butcher','Comet','Ember'], win = 'Ember', list = Array.from({ length:19 }, (_, i) => ids[i % 4]), stop = 15; list[stop] = win;
  const w = device === 'land' ? 130 : 220, W = WHO[win];
  screen.innerHTML = `<img class="bg" src="lobby.jpg" alt="Salão da estação"><div class="rhead"><span class="plate">Você é uma variante</span></div>
    <div class="reel"><ul>${list.map((id, i) => `<li class="${i === stop ? 'win' : ''}">${fig(id)}<b>${WHO[id].name}</b></li>`).join('')}</ul></div><div class="gate"></div>
    <div class="rinfo plate"><h2>${W.name}</h2><p class="mut">${W.line}, <span class="num">${fmt(W.life)}</span> de vida</p><ul>${moves(W, 'li')}</ul></div>`;
  const ul = $('.reel ul'), SECS = 3.4, still = matchMedia('(prefers-reduced-motion:reduce)').matches;
  loop(t => {
    const u = still ? 1 : Math.min(1, t/SECS), at = 1.5 + (stop - 1.5)*(1 - (1 - u)**3.2);
    ul.style.transform = `translateX(${-(at + .5)*w}px)`;
    if (u < 1) return; $('.reel').classList.add('done'); $('.gate').classList.add('done'); $('.rinfo').classList.add('in'); return false;
  });
},
fim() {
  const won = run % 2 === 0;
  const pay = won ? [['Participar',50],['Vencer',150],['2 eliminações',120],['1 assistência',30],['2 civis salvos',20]] : [['Participar',50],['1 eliminação',60],['2 assistências',60],['1 civil salvo',10]];
  const total = pay.reduce((a, p) => a + p[1], 0);
  const best = won ? [['Mais eliminações','Você','2, com Fulgor'],['Mais civis salvos','Você','2 no telhado'],['Mais estrago','dudu77','4 prédios no chão']] : [['Mais eliminações','Nina','5, com Invasor'],['Mais civis salvos','caio_zn','3 no telhado'],['Mais estrago','Nina','6 prédios no chão']];
  const rows = won ? [['','Você','Fulgor',total],['','caio_zn','Ímã',290],['v','dudu77','Prisioneiro',230],['v','Nina','Calvo',170]] : [['v','Nina','Invasor',470],['v','dudu77','Mascarado',380],['','caio_zn','Ímã',200],['','Você','Fulgor',total]];
  screen.innerHTML = `<div class="res"><img class="bg side" src="${won ? 'win' : 'lose'}.jpg" alt="">
    <div class="rt plate ${won ? '' : 'v'}"><i></i><h1>${won ? 'Heróis venceram' : 'Variantes venceram'}</h1><p>${won ? 'As duas variantes caíram.' : 'Os heróis ficaram sem vidas.'}</p></div>
    <div class="hl">${best.map(b => `<div class="plate"><span>${b[0]}</span><b>${b[1]}</b><em>${b[2]}</em></div>`).join('')}</div>
    <div class="pay plate"><h2>Você ganhou</h2><p class="big num">0</p><ul>${pay.map(p => `<li><span>${p[0]}</span><b>+${p[1]}</b></li>`).join('')}</ul>
      <div class="tb">${rows.map(r => `<div class="${r[1] === 'Você' ? 'me' : ''}"><i class="sq ${r[0]}"></i><b>${r[1]}</b><span class="mut">${r[2]}</span><span class="num">+${r[3]}</span></div>`).join('')}</div>
      <button class="b" id="back">Voltar ao lobby (<span id="left">12</span>)</button></div></div>`;
  show($('.rt'), .15); $$('.hl div').forEach((d, i) => show(d, .6 + i*.14));
  let sum = 0; pay.forEach((p, i) => after(1.1 + i*.38, () => { $$('.pay li')[i].classList.add('in'); roll($('.big'), sum, sum + p[1], .3); sum += p[1]; }));
  const end = 1.2 + pay.length*.38; $$('.tb div').forEach((d, i) => show(d, end + i*.08));
  let n = 12; const tick = () => { $('#left').textContent = --n; if (n > 0) after(1, tick); }; after(1, tick);
  $('#back').onclick = () => again();
},
loja: shop,
dicas: tips,
};

/* ------------------------------------------------------------------ shop */
const S = { tab:'h', sel:'Flare', cash:2350, hero:'Flare', worn:{}, own:new Set(['s1']), of:'', mine:false, up:true };
function shop() {
  const land = device === 'land', port = device === 'port';
  screen.innerHTML = `<div class="shop"><div class="sh"><h1>Loja</h1><div class="tabs">${[['h','Heróis',''],['v','Variantes','v'],['s','Skins','c'],['e','Emotes','c']].map(t => `<button data-t="${t[0]}"><i class="sq ${t[2]}"></i>${t[1]}</button>`).join('')}<u></u></div>
      <div class="cash"><span class="num">${fmt(S.cash)}</span><small>créditos</small></div><button class="b x" aria-label="Fechar">X</button></div>
    <div class="left"><div class="set"><div class="cam"><img src="shop.jpg" alt=""><div class="shadow"></div>${fig('Flare')}</div><div class="dark"></div><div class="zoom"><button class="b" data-z="-1" aria-label="Afastar">−</button><button class="b" data-z="1" aria-label="Aproximar">+</button></div></div>
      <div class="info"><div class="nm"><h2></h2><span class="chip"></span><span class="life">vida<b class="num"></b></span></div><div class="moves"></div><p class="say"></p><button class="b act wide"></button><div class="duo"><button class="b" id="more">Golpes</button><button class="b act"></button></div></div></div>
    <div class="right"><div class="filters"></div><div class="grid"></div></div></div>
    <div class="sheet"></div><div class="ask"><div class="plate"></div></div><div class="toast"></div>`;
  const set = $('.set'), cam = $('.cam'), figure = $('.cam .fig'), dark = $('.set .dark'), toast = $('.toast'), ask = $('.ask'), sheet = $('.sheet');
  let yaw = 11.4, zoom = 1, vel = 0; const pts = new Map(); let pinch = 0;
  const box = set.getBoundingClientRect(), k = room._k || 1, ow = box.width/k, oh = box.height/k;
  const base = Math.max(ow/1200, oh/1100)*(port ? 1.5 : land ? 1.4 : 1.32);
  const place = () => { cam.style.width = 1200*base + 'px'; cam.style.transform = `translate(-50%,-58%) scale(${zoom})`; };
  const draw = () => { const f = ((Math.round(yaw) % 12) + 12) % 12; figure.style.backgroundPosition = `${f/11*100}% 0`; };
  const setZoom = z => { zoom = Math.min(2.1, Math.max(1, z)); place(); };
  set.onpointerdown = e => { if (e.target.closest('.zoom')) return; set.setPointerCapture(e.pointerId); pts.set(e.pointerId, [e.clientX, e.clientY]); pinch = 0; };
  set.onpointermove = e => { const p = pts.get(e.pointerId); if (!p) return; if (pts.size === 1) { yaw += (e.clientX - p[0])/k/26; draw(); } pts.set(e.pointerId, [e.clientX, e.clientY]);
    if (pts.size === 2) { const [a, b] = [...pts.values()], d = Math.hypot(a[0] - b[0], a[1] - b[1]); if (pinch) setZoom(zoom*d/pinch); pinch = d; } };
  set.onpointerup = set.onpointercancel = e => { pts.delete(e.pointerId); pinch = 0; };
  set.onwheel = e => { e.preventDefault(); setZoom(zoom*(e.deltaY < 0 ? 1.12 : 1/1.12)); };
  $$('.zoom .b').forEach(b => b.onclick = () => setZoom(zoom*(b.dataset.z > 0 ? 1.25 : .8)));
  place(); draw();

  let tm; const say = text => { toast.textContent = text; toast.classList.add('in'); clearTimeout(tm); tm = setTimeout(() => toast.classList.remove('in'), 2000); };
  const skin = () => SKINS.find(s => s.id === S.sel), whoId = () => skin()?.of ?? (WHO[S.sel] ? S.sel : 'Flare');
  const items = () => {
    if (S.tab === 'h' || S.tab === 'v') return Object.keys(WHO).filter(i => WHO[i].team === S.tab).map(i => ({ id:i, who:i, name:WHO[i].name, sub:WHO[i].line, state:S.tab === 'v' ? ['', 'Vem no sorteio'] : S.hero === i ? ['eq','Equipado'] : ['','Seu'] }));
    if (S.tab === 'e') return [{ id:'emote', who:'Flare', name:'Mão no queixo', sub:'Dança', state:['eq','Na roleta'] }];
    return SKINS.filter(s => (!S.of || s.of === S.of) && (!S.mine || S.own.has(s.id))).sort((a, b) => (a.price - b.price)*(S.up ? 1 : -1))
      .map(s => ({ id:s.id, who:s.of, name:s.name, sub:`${WHO[s.of].name}, ${s.rare.toLowerCase()}`, sil:true, state:S.worn[s.of] === s.id ? ['eq','Equipada'] : S.own.has(s.id) ? ['','Sua'] : s.price > S.cash ? ['lack',`Faltam ${fmt(s.price - S.cash)}`] : ['num', fmt(s.price)] }));
  };
  const list = () => {
    const L = items();
    $('.filters').innerHTML = S.tab === 's' ? `<div class="line faces"><button class="b ${S.of ? '' : 'on'}" data-of="">Todos</button>${Object.keys(WHO).map(i => `<button class="b f ${S.of === i ? 'on' : ''}" data-of="${i}"><i>${fig(i)}</i>${land || port ? '' : WHO[i].name}</button>`).join('')}</div>
      <button class="b ${S.mine ? 'on' : ''}" id="mine">${port ? 'Minhas' : 'Só as minhas'}</button><button class="b srt" id="ord">${port || land ? 'Preço' : 'Menor preço'} ${S.up ? '↑' : '↓'}</button>` : '';
    if (!land && !port && S.tab === 's') $('#ord').textContent = S.up ? 'Mais baratas' : 'Mais caras';
    $('.filters').style.display = S.tab === 's' ? '' : 'none';
    $('.grid').className = 'grid' + (L.length && L.length <= 2 && S.tab !== 's' ? ' two' : S.tab === 'v' ? ' four' : '');
    $('.grid').innerHTML = L.length ? L.map(i => `<button class="card ${i.id === S.sel ? 'sel' : ''} ${i.sil ? 'sil' : ''}" data-id="${i.id}"><div class="pic">${fig(i.who, 11)}</div><b>${i.name}</b><span class="t">${i.sub}</span><span class="s ${i.state[0]}">${i.state[1]}</span></button>`).join('') : '<p class="none">Você ainda não tem skins deste personagem.</p>';
    $$('.card').forEach(c => c.onclick = () => pick(c.dataset.id));
    $$('[data-of]').forEach(b => b.onclick = () => { S.of = b.dataset.of; list(); });
    if ($('#mine')) { $('#mine').onclick = () => { S.mine = !S.mine; list(); }; $('#ord').onclick = () => { S.up = !S.up; list(); }; }
  };
  const info = () => {
    const w = WHO[whoId()], s = skin(), emote = S.sel === 'emote';
    $('.nm h2').textContent = emote ? 'Mão no queixo' : s ? s.name : w.name; $('.nm .chip').textContent = emote ? 'Emote' : s ? `Skin de ${w.name}` : w.team === 'h' ? 'Herói' : 'Variante'; $('.nm .chip').className = 'chip ' + (w.team === 'v' ? 'v' : '');
    $('.nm .life').style.display = emote ? 'none' : ''; $('.nm .num').textContent = fmt(w.life);
    $('.moves').innerHTML = emote ? '' : moves(w, 'button'); $('.say').textContent = emote ? 'Dança de @tigerterritory.' : w.line + '. Toque em um golpe para saber o que ele faz.';
    $$('.moves .mv').forEach(b => b.onclick = () => $('.say').textContent = w.moves[b.dataset.m][2]);
    sheet.innerHTML = w.moves.map((m, i) => `<div class="mv${i === 3 ? ' sp' : ''}"><kbd>${m[0]}</kbd><span><b>${m[1]}</b><small>${m[2]}</small></span></div>`).join('') + '<button class="b" id="shut">Fechar</button>'; $('#shut').onclick = () => sheet.classList.remove('in');
    let a;
    if (emote) a = ['','Tirar da roleta'];
    else if (s) a = S.worn[s.of] === s.id ? ['','Usar o visual padrão','','off'] : S.own.has(s.id) ? ['go','Equipar','','wear'] : s.price > S.cash ? ['off',`Faltam ${fmt(s.price - S.cash)} créditos`] : ['go',`Comprar por ${fmt(s.price)}`,'','buy'];
    else a = w.team === 'v' ? ['off','Vem no sorteio','As skins dela você pode comprar'] : S.hero === S.sel ? ['off','Equipado'] : ['go','Equipar','Vale a partir da próxima partida','hero'];
    $$('.act').forEach(b => { b.className = 'b act ' + (a[0] === 'go' ? 'go ' : '') + (b.classList.contains('wide') ? 'wide' : ''); b.disabled = a[0] === 'off'; b.innerHTML = a[1] + (a[2] ? `<small>${a[2]}</small>` : ''); b.onclick = () => act(a[3]); });
  };
  const act = what => {
    const s = skin();
    if (what === 'hero') { S.hero = S.sel; say(`${WHO[S.sel].name} equipado.`); }
    if (what === 'wear') { S.worn[s.of] = s.id; say(`${s.name} equipada.`); }
    if (what === 'off') { delete S.worn[s.of]; say('Visual padrão equipado.'); }
    if (what === 'buy') {
      $('.ask>div').innerHTML = `<p class="mut">Skin de ${WHO[s.of].name}, ${s.rare.toLowerCase()}</p><h2>${s.name}</h2><dl><dt>Preço</dt><dd class="num">${fmt(s.price)}</dd><dt>Você tem</dt><dd>${fmt(S.cash)}</dd><dt>Sobra</dt><dd>${fmt(S.cash - s.price)}</dd></dl><div class="two"><button class="b" id="no">Cancelar</button><button class="b go" id="yes">Comprar</button></div>`;
      ask.classList.add('in'); $('#no').onclick = () => ask.classList.remove('in');
      $('#yes').onclick = () => { ask.classList.remove('in'); if (S.own.has(s.id)) return; S.own.add(s.id); roll($('.cash .num'), S.cash, S.cash -= s.price); say(`${s.name} comprada.`); list(); info(); };
      return;
    }
    list(); info();
  };
  const pick = id => {
    if (id === S.sel) return; const old = whoId() + !!skin(); S.sel = id; list(); info();
    if (whoId() + !!skin() === old) return;
    dark.classList.add('on'); after(.11, () => { figure.style.backgroundImage = `url(fig/${whoId()}.webp)`; figure.parentNode.classList.toggle('sil', !!skin()); dark.classList.remove('on');
      loop(t => { yaw = 9.4 + 2*ease(t/.45); draw(); return t < .45; }); });
  };
  const tabs = $$('.tabs button'), mark = () => { const b = tabs.find(b => b.dataset.t === S.tab); tabs.forEach(x => x.classList.toggle('on', x === b)); $('.tabs u').style.cssText = `left:${b.offsetLeft}px;width:${b.offsetWidth}px`; };
  tabs.forEach(b => b.onclick = () => { S.tab = b.dataset.t; mark(); const L = items(); pick(L[0]?.id ?? S.sel); list(); });
  $('#more').onclick = () => sheet.classList.toggle('in'); $('.sh .x').onclick = () => say('No jogo, volta para a estação.');
  figure.style.backgroundImage = `url(fig/${whoId()}.webp)`; figure.parentNode.classList.toggle('sil', !!skin()); mark(); list(); info();
}

/* ------------------------------------------------------------------ first-match tips */
function tips() {
  const touch = device !== 'pc', W = SIZE[device][0], H = SIZE[device][1], port = device === 'port', w = WHO.Flare;
  const pad = [['Pular',10,12,76],['Golpe',94,10,92,1],['Esquivar',196,12,60],['Bloquear',18,98,60],['',206,84,56,0,'Q'],['',150,124,56,0,'E'],['',90,148,56,0,'R'],['',26,168,56,0,'G']];
  screen.innerHTML = `<img class="bg" src="street.jpg" alt="Avenida"><div class="top plate"><b>2</b><div><p>Heróis</p><small>de 2</small></div><div style="text-align:center"><p class="num">9:41</p><small>Partida</small></div><div class="r"><p>Variantes</p><small>de 2</small></div><b class="v">2</b></div>
    ${touch ? `<div class="pad"><div class="stick"></div>${pad.map(p => `<div class="p ${p[4] ? 'a' : ''}" style="right:${p[1]}px;bottom:${p[2]}px;width:${p[3]}px;height:${p[3]}px">${p[5] ? `<kbd>${p[5]}</kbd>` : ''}${p[0]}</div>`).join('')}
      <div class="p" style="${port ? 'right:12px;top:72px' : 'right:150px;top:8px'};width:120px;height:44px">Entrar no carro</div></div>`
    : `<div class="lifebar"><i></i></div><div class="keys">${w.moves.map(m => `<div class="plate"><kbd>${m[0]}</kbd>${m[1]}</div>`).join('')}</div>`}
    <div class="ring"></div><div class="tip plate"></div>`;
  const near = (x, y, ww, h, tx, ty) => ({ ring:[x, y, ww, h], at:[tx, ty] }), tw = device === 'land' ? 270 : 330, cx = (W - tw)/2;
  const T = touch ? [
    ['Andar e olhar','O dedo esquerdo anda. O direito, em qualquer lugar vazio, vira a câmera.', near(port ? 10 : 18, port ? H - 122 : H - 154, port ? 108 : 136, port ? 108 : 136, port ? 30 : 168, port ? H - 460 : H - 150)],
    ['Bater','Toque em Golpe várias vezes para emendar os socos. Q, E e R são os seus golpes.', near(W - 192, H - 108, 104, 104, port ? 30 : cx - 40, port ? H - 460 : H - 200)],
    ['Especial','O G enche quando você acerta alguém. Use quando ele ficar todo dourado.', near(W - 88, H - 230, 68, 68, port ? 30 : cx - 40, port ? H - 460 : H - 290)],
    ['Carros','Chegue perto de um carro da rua. O botão de entrar aparece aqui em cima.', port ? near(W - 138, 66, 132, 56, 30, 140) : near(W - 276, 2, 132, 56, W - 560, 74)],
  ] : [
    ['Andar e olhar','W, A, S e D andam. O mouse vira a câmera. Shift trava a mira.', near(0, 0, 0, 0, cx, 420)],
    ['Bater','Clique várias vezes para emendar os socos. Q, E e R são os seus golpes.', near(320, 612, 482, 92, 396, 420)],
    ['Especial','O G enche quando você acerta alguém. Use quando ele ficar todo dourado.', near(794, 612, 166, 92, 712, 420)],
    ['Carros','Chegue perto de um carro da rua e aperte T para entrar e dirigir.', near(0, 0, 0, 0, cx, 420)],
  ];
  let i = 0; const ring = $('.ring'), tip = $('.tip');
  const step = () => {
    if (i >= T.length) { ring.style.opacity = 0; tip.innerHTML = '<h2>Pronto</h2><p>As dicas não aparecem de novo. Dá para rever em Ajustes.</p><div><button class="b" id="re">Rever</button></div>'; $('#re').onclick = () => { i = 0; step(); }; return; }
    const [h, p, w] = T[i], r = w.ring; ring.style.cssText = `left:${r[0]}px;top:${r[1]}px;width:${r[2]}px;height:${r[3]}px;opacity:${r[2] ? 1 : 0}`; tip.style.left = w.at[0] + 'px'; tip.style.top = w.at[1] + 'px';
    tip.innerHTML = `<h2>${h}<span>${i + 1} de ${T.length}</span></h2><p>${p}</p><div><button class="b" id="skip">Pular dicas</button><button class="b go" id="next">${i === T.length - 1 ? 'Jogar' : 'Entendi'}</button></div>`;
    $('#next').onclick = () => { i++; step(); }; $('#skip').onclick = () => { i = T.length; step(); };
  }; step();
}

/* ------------------------------------------------------------------ frame */
function fit() { const [w, h] = SIZE[device], r = room.getBoundingClientRect(), k = Math.min((r.width - 16)/w, (r.height - 16)/h, 1.5); room._k = k; dev.style.transform = `scale(${k}) translate(-50%,-50%)`; }
function again() { stops.forEach(f => f()); stops = []; dev.className = device; fit(); PLAY[scene]();
  $('#note').textContent = NOTES[scene]; $('#again').textContent = scene === 'fim' ? (run % 2 ? 'Ver a vitória' : 'Ver a derrota') : 'Ver de novo'; $('#again').style.visibility = scene === 'loja' ? 'hidden' : '';
  $$('#scenes .b').forEach(b => b.classList.toggle('on', b.dataset.k === scene)); $$('#devices .b').forEach(b => b.classList.toggle('on', b.dataset.k === device)); }
for (const [id, o] of [['scenes', SCENES], ['devices', DEVS]]) $('#' + id).innerHTML = Object.entries(o).map(([k, v]) => `<button class="b" data-k="${k}">${v}</button>`).join('');
$('#again').className = 'b';
$$('#scenes .b').forEach(b => b.onclick = () => { scene = b.dataset.k; run = 0; again(); });
$$('#devices .b').forEach(b => b.onclick = () => { device = b.dataset.k; run = 0; again(); });
$('#again').onclick = () => { run++; again(); };
new ResizeObserver(fit).observe(room);
const h = location.hash.slice(1).split('-'); if (SCENES[h[0]]) scene = h[0]; if (DEVS[h[1]]) device = h[1];
again();
}
