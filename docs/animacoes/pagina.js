// The page of an emote: the stage, the buttons and the reference video in step with the dance. Look in pagina.css.
import * as THREE from './three.module.min.js';

// dance: { poseAt, PARTS, LENGTH, FPS, VIDEO_FPS, PARTS_OF_DANCE }. beat: seconds of the clicks ({ every, first, until, bar }).
// videos: the takes he may open beside it, told apart by their length in seconds; `at` is the second of the video where
// the dance starts, `rate` how fast the video runs against it, `end` where the video stops being useful.
// scenery (optional): scene builder of the emote ({ hide, frame }, see edit_cena.js). It adds the view "emote", where the
// emote's own camera drives the picture.
export function page({ dance, beat, videos, scenery }) {
	const { poseAt, PARTS, LENGTH, FPS, VIDEO_FPS, PARTS_OF_DANCE } = dance;
	const $ = id => document.getElementById(id), clamp = (x, a, z) => Math.min(z, Math.max(a, x));
	const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;

	const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
	renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
	renderer.shadowMap.enabled = true;
	renderer.shadowMap.type = THREE.PCFSoftShadowMap;
	$('stage').append(renderer.domElement);
	const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(32, 1, .1, 200);
	scene.background = new THREE.Color(0xaab3b4);
	scene.fog = new THREE.Fog(0xaab3b4, 45, 110);
	scene.add(new THREE.HemisphereLight(0xf4f6f4, 0x767b78, 1.5));
	const sun = new THREE.DirectionalLight(0xfff4e2, 2.3);
	sun.position.set(5, 13, -9);
	sun.castShadow = true;
	sun.shadow.mapSize.set(2048, 2048);
	sun.shadow.radius = 5;
	Object.assign(sun.shadow.camera, { left: -7, right: 7, top: 8, bottom: -7, near: 1, far: 34 });
	scene.add(sun);
	const flat = (w, d, color, y) => {
		const m = new THREE.Mesh(new THREE.BoxGeometry(w, .2, d), new THREE.MeshStandardMaterial({ color, roughness: .95 }));
		m.position.y = y - .1;
		m.receiveShadow = true;
		scene.add(m);
		return m;
	};
	const ground = [flat(160, 160, 0x9aa2a1, -.14)];
	// a low platform of wide slabs, like the station floor
	for (let i = -2; i <= 2; i++) for (let j = -2; j <= 2; j++) {
		const s = flat(2.94, 2.94, (i + j) % 2 ? 0x868e8b : 0x8d9592, 0);
		s.position.x = i * 3;
		s.position.z = j * 3;
		ground.push(s);
	}
	ground.push(flat(15.3, 15.3, 0x4d5653, -.03));

	const rig = {}, cine = scenery?.({ scene, rig });
	cine?.hide(...ground);
	const shows = new THREE.PerspectiveCamera(), box = { x: 0, y: 0, w: 1, h: 1 }; // the emote's camera and its part of the window
	const st = { f: 0, play: !reduce, speed: 1, view: cine ? 'emote' : 'frente', beat: false, video: false };
	const VIEWS = {
		frente: { yaw: Math.PI, pitch: .1 }, tres: { yaw: Math.PI - .72, pitch: .2 }, lado: { yaw: Math.PI / 2, pitch: .1 },
		costas: { yaw: 0, pitch: .3 }, volta: { yaw: Math.PI, pitch: .2 },
	};
	const orb = { yaw: Math.PI, pitch: .1, dist: 12.4, at: new THREE.Vector3(0, 2.75, 0) };
	let goal = null, fit = 12.4;
	function mark(sel, on) {
		for (const e of document.querySelectorAll(sel)) {
			const yes = on(e);
			e.classList.toggle('on', yes);
			e.setAttribute('aria-pressed', yes);
		}
	}
	function view(name, jump) {
		st.view = name;
		document.body.classList.toggle('cine', name === 'emote');
		goal = { ...VIEWS[name === 'emote' ? 'frente' : name] };
		goal.dist = fit;
		goal.yaw += Math.round((orb.yaw - goal.yaw) / (2 * Math.PI)) * 2 * Math.PI;
		if (jump || reduce) Object.assign(orb, goal), (goal = null);
		mark('[data-view]', e => e.dataset.view === name);
	}
	function speed(v) {
		st.speed = v;
		if (st.video) $('video').playbackRate = v * take.rate;
		mark('[data-speed]', e => +e.dataset.speed === v);
	}
	let take = null;
	function follow() { // the video follows the dance, never the other way round
		if (!st.video) return;
		const now = st.f / FPS, last = (take.end - take.at) / take.rate, run = st.play && now >= -take.at / take.rate && now < last - .05;
		const v = $('video'), t = clamp(take.at + now * take.rate, 0, take.end - .02);
		if (Math.abs(v.currentTime - t) > (run ? .12 : .02) && !v.seeking) v.currentTime = t;
		if (run && v.paused) v.play().catch(() => {});
		if (!run && !v.paused) v.pause();
	}
	function play(on) {
		st.play = on;
		$('play').textContent = on ? 'Pausar' : 'Tocar';
	}
	function go(f) {
		st.f = clamp(f, 0, LENGTH);
		nextBeat = null;
	}
	$('parts').innerHTML = PARTS_OF_DANCE.map((p, i) => `<button data-part="${i}">${p.name}</button>`).join('');
	$('parts').onclick = e => {
		const b = e.target.closest('button');
		if (b) go(PARTS_OF_DANCE[b.dataset.part].n * FPS / VIDEO_FPS);
	};
	$('views').onclick = e => e.target.dataset.view && view(e.target.dataset.view);
	for (const b of document.querySelectorAll('[data-speed]')) b.onclick = () => speed(+b.dataset.speed);
	$('play').onclick = () => play(!st.play);
	$('scrub').max = LENGTH;
	$('scrub').oninput = () => { go(+$('scrub').value); play(false); };
	addEventListener('keydown', e => {
		if (e.target !== document.body) return;
		if (e.code === 'Space') e.preventDefault(), play(!st.play);
		if (e.code === 'ArrowRight' || e.code === 'ArrowLeft') play(false), go(st.f + (e.code === 'ArrowRight' ? 1 : -1));
	});

	// the beat: a dry click on every beat of the music
	let audio = null, nextBeat = null;
	$('beat').onclick = () => {
		st.beat = !st.beat;
		audio ??= new AudioContext();
		audio.resume();
		nextBeat = null;
		mark('#beat', () => st.beat);
	};
	function click(strong) {
		const o = audio.createOscillator(), g = audio.createGain(), t = audio.currentTime;
		o.type = 'triangle';
		o.frequency.setValueAtTime(strong ? 1300 : 900, t);
		g.gain.setValueAtTime(strong ? .22 : .12, t);
		g.gain.exponentialRampToValueAtTime(.001, t + .06);
		o.connect(g).connect(audio.destination);
		o.start(t);
		o.stop(t + .07);
	}
	function beats() {
		const k = Math.floor((st.f / FPS - beat.first) / beat.every);
		if (nextBeat !== null && k > nextBeat && st.play && st.beat && st.f / FPS < beat.until) click(k % beat.bar === 0);
		nextBeat = k;
	}

	let url = null;
	$('file').onchange = () => {
		const file = $('file').files[0];
		if (!file) return;
		if (url) URL.revokeObjectURL(url);
		url = URL.createObjectURL(file);
		$('video').src = url;
		$('video').onloadeddata = () => {
			st.video = true;
			$('ref').hidden = false;
			$('pickText').textContent = 'Trocar o vídeo';
			take = videos.find(q => Math.abs(q.length - $('video').duration) < 1) ?? videos[0];
			$('video').playbackRate = st.speed * take.rate;
			go(0);
			play(true);
			size();
		};
		$('video').onerror = () => ($('pickText').textContent = 'Esse vídeo não abriu');
	};

	const pts = new Map(), cv = renderer.domElement;
	const gap = () => { const [a, z] = [...pts.values()]; return Math.hypot(a[0] - z[0], a[1] - z[1]); };
	cv.addEventListener('pointerdown', e => { pts.set(e.pointerId, [e.clientX, e.clientY]); if (st.view === 'emote') return; goal = null; if (st.view === 'volta') st.view = ''; cv.setPointerCapture(e.pointerId); });
	cv.addEventListener('pointermove', e => {
		const p = pts.get(e.pointerId);
		if (!p) return;
		const before = pts.size === 2 ? gap() : 0;
		pts.set(e.pointerId, [e.clientX, e.clientY]);
		if (pts.size === 2) return void (orb.dist = clamp(orb.dist * before / Math.max(gap(), 1), 5, 60));
		orb.yaw -= (e.clientX - p[0]) * .007;
		orb.pitch = clamp(orb.pitch + (e.clientY - p[1]) * .006, -.05, 1.45);
	});
	for (const n of ['pointerup', 'pointercancel']) cv.addEventListener(n, e => pts.delete(e.pointerId));
	cv.addEventListener('wheel', e => { e.preventDefault(); if (st.view === 'emote') return; goal = null; orb.dist = clamp(orb.dist * (1 + Math.sign(e.deltaY) * .09), 5, 60); }, { passive: false });

	let shown = -1;
	const time = s => s.toFixed(1).replace('.', ',');
	function pose() {
		const p = poseAt(st.f);
		for (const n of PARTS) rig[n].matrix.copy(p[n]);
		const n = st.f / FPS * VIDEO_FPS;
		let i = PARTS_OF_DANCE.length - 1;
		while (i > 0 && PARTS_OF_DANCE[i].n > n + .01) i--;
		if (i !== shown) {
			shown = i;
			$('now').textContent = PARTS_OF_DANCE[i].name;
			$('note').textContent = PARTS_OF_DANCE[i].note;
			mark('[data-part]', e => +e.dataset.part === i);
			const row = $('parts'), b = row.children[i];
			row.scrollTo({ left: b.offsetLeft - row.offsetLeft - row.clientWidth / 2 + b.offsetWidth / 2, behavior: reduce ? 'auto' : 'smooth' });
		}
		$('scrub').value = st.f;
		$('clock').textContent = `${time(st.f / FPS)} / ${time(LENGTH / FPS)} s`;
	}
	function step(dt) {
		if (st.play) {
			st.f += dt * FPS * st.speed;
			if (st.f >= LENGTH) go(0);
		}
		beats();
		pose();
		cine?.frame(st.f, st.view === 'emote' ? shows : null, box.w / box.h);
		follow();
		if (st.view === 'volta' && !goal && !reduce) orb.yaw += dt * .45;
		if (goal) {
			const k = 1 - Math.exp(-dt * 5);
			for (const q of ['yaw', 'pitch', 'dist']) orb[q] += (goal[q] - orb[q]) * k;
			if (Math.abs(goal.dist - orb.dist) + Math.abs(goal.yaw - orb.yaw) < .01) goal = null;
		}
		const c = Math.cos(orb.pitch);
		camera.position.set(orb.at.x + Math.sin(orb.yaw) * c * orb.dist, Math.max(.25, orb.at.y + Math.sin(orb.pitch) * orb.dist), orb.at.z + Math.cos(orb.yaw) * c * orb.dist);
		camera.lookAt(orb.at);
	}
	function size() {
		const w = innerWidth, h = innerHeight;
		renderer.setSize(w, h);
		camera.aspect = w / h;
		// stand the dancer in the part of the screen that the panels leave free
		const video = st.video ? $('ref').getBoundingClientRect() : null, narrow = w <= 760;
		const right = video && !narrow ? video.left : w, bottom = $('bar').getBoundingClientRect().top;
		const top = narrow ? (video ?? $('top').getBoundingClientRect()).bottom : 0;
		const tall = 2 * Math.tan((camera.fov * Math.PI) / 360);
		fit = Math.max((6.9 * h) / ((bottom - top) * tall), ((narrow ? 6.6 : 8) * h) / (right * tall));
		box.h = Math.min(bottom - top, h);
		box.w = Math.min(right, box.h * 2.2);
		box.h = Math.min(box.h, box.w / (narrow ? 1.25 : 1.3));
		box.x = (right - box.w) / 2;
		box.y = h - (top + bottom) / 2 - box.h / 2;
		camera.setViewOffset(w, h, (w - right) / 2, h / 2 - (top + bottom) / 2, w, h);
		camera.updateProjectionMatrix();
		view(st.view || 'frente', true);
	}

	function draw() {
		const on = st.view === 'emote';
		if (on) {
			renderer.setScissorTest(false);
			renderer.setClearColor(0x111514);
			const sky = scene.background;
			renderer.setViewport(0, 0, innerWidth, innerHeight);
			renderer.clear();
			renderer.setViewport(box.x, box.y, box.w, box.h);
			renderer.setScissor(box.x, box.y, box.w, box.h);
			renderer.setScissorTest(true);
			scene.background = null;
			renderer.render(scene, shows);
			scene.background = sky;
		} else {
			renderer.setScissorTest(false);
			renderer.setViewport(0, 0, innerWidth, innerHeight);
			renderer.render(scene, camera);
		}
	}

	async function start() {
		const geo = await fetch('rig.json').then(r => r.json());
		const tex = await new THREE.TextureLoader().loadAsync('boneco.png');
		tex.flipY = false;
		tex.colorSpace = THREE.SRGBColorSpace;
		tex.anisotropy = 8;
		const skin = new THREE.MeshStandardMaterial({ map: tex, roughness: .75, alphaTest: .1 });
		const NAMES = { Torso: 'Torso', Head: 'Head', RightArm: 'Right Arm', LeftArm: 'Left Arm', RightLeg: 'Right Leg', LeftLeg: 'Left Leg' };
		for (const n of PARTS) {
			const d = geo[NAMES[n]], g = new THREE.BufferGeometry();
			g.setAttribute('position', new THREE.Float32BufferAttribute(d.p, 3));
			g.setAttribute('uv', new THREE.Float32BufferAttribute(d.uv, 2));
			g.setIndex(d.i);
			g.computeVertexNormals();
			const m = rig[n] = new THREE.Mesh(g, skin);
			m.matrixAutoUpdate = false;
			m.castShadow = m.receiveShadow = true;
			m.frustumCulled = false;
			scene.add(m);
		}
		addEventListener('resize', size);
		size();
		speed(1);
		play(st.play);
		const hot = window.claude?.hot, back = d => {
			if (!d || typeof d.f !== 'number') return;
			go(d.f);
			if (VIEWS[d.view] || (cine && d.view === 'emote')) view(d.view, true);
			if (d.speed) speed(d.speed);
			play(!!d.play);
		};
		hot?.snapshot?.(() => ({ f: st.f, view: st.view, speed: st.speed, play: st.play }));
		if (hot?.ready) hot.ready(back);
		else back(hot?.data);
		window.__palco = { box, st, go, play, view, step, orb, camera, size, draw: () => { step(0); draw(); } };
		let last = performance.now();
		(function frame(t) {
			if (!window.__hold) {
				step(Math.min(.05, Math.max(0, t - last) / 1000));
				draw();
			}
			last = t;
			requestAnimationFrame(frame);
		})(last);
		$('load').remove();
	}
	start().catch(e => ($('load').textContent = 'Não consegui abrir o boneco: ' + e.message));
}
