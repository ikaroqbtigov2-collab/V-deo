"""Cover 1, day: the fight over the roof with the city's old sign. python capa1_v2.py <out> <width> <samples> [clean | title]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
a_ = sys.argv[sys.argv.index(__file__) + 1:] if __file__ in sys.argv else sys.argv[1:]; out, W, spp, no_title = a_[0], int(a_[1]), int(a_[2]), 'clean' in a_; HDRI = os.environ['HDRI']
s = start(W, W*9//16, spp, f'{HDRI}/kloofendal_48d_partly_cloudy_puresky.hdr', power=.95, turn=0); s.cycles.volume_bounces = 1
F = Frame((420, 240, -160), (165, 118, 108), 50, roll=-7, focus=None); L = dict(level=0); A = lambda **k: {a.replace('up_', 'raise'): v for a, v in k.items()}
blocks(data('city'), city_materials(sky=.35)); sun(F.way(.74, -.52, -.42), 5.2, (1, .90, .76), .6)      # one sun, high on the left; everything else is sky
d = s.camera.data; d.dof.use_dof = True; d.dof.focus_distance = 13.0; d.dof.aperture_fstop = .55*(50/50)
# the two in the middle: his fist gets there first
unb = F.actor('Unbreakable', -.40, .17, 12.8, dict(T=A(lean=32, twist=44, tilt=-6), H=A(nod=-18, turn=-26), LA=A(up_=-62, spread=20, forward=-.3), RA=A(up_=138, swing=-4, forward=.85), RL=A(up_=-48, spread=6), LL=A(up_=56, spread=4, up=.6, forward=.35)), yaw=-138, roll=8, **L)
pri = F.actor('Prisioneiro', .50, .30, 13.0, dict(T=A(lean=-16, twist=-10, tilt=10), H=A(nod=0, turn=-30, tilt=14), RA=A(up_=20, spread=20), LA=A(up_=60, spread=60), LL=A(up_=40, spread=12), RL=A(up_=70, spread=6, up=.5)), yaw=-150, roll=14, **L)
e = pri.at('H', .95, .35, -.2) - unb.at('RA', 0, -2.0, 0); shift(unb, e*.6); shift(pri, e*-.4); hit = unb.at('RA', 0, -2.0, 0)
wm = F.actor('Web_Man', -1.29, .50, 10.3, dict(T=A(lean=14, twist=30, tilt=16), H=A(nod=-10, turn=-34), LA=A(up_=168, spread=6, up=.4), RA=A(up_=64, spread=26, forward=.45), RL=A(up_=92, spread=16, up=.6, forward=.4), LL=A(up_=-24, spread=10)), yaw=-140, roll=-20, **L)
cal = F.actor('Calvo', 1.38, -.24, 9.8, dict(T=A(lean=26, twist=-52, tilt=6), H=A(nod=-14, turn=36), RA=A(up_=158, spread=56, forward=-.25, up=.2), LA=A(up_=84, swing=6, forward=.3), RL=A(up_=-44, spread=6), LL=A(up_=58, spread=4, up=.55, forward=.25)), yaw=134, roll=10, **L)
# the roof, the sign, and Fulgor on the roof
P = facing(F.at(-.06, -.79, 14.8), F.way(-.10, 0, 1)); W_ = lambda x, y, z: P @ Vector((x, y, z)); yaw0 = math.degrees(math.atan2(P.col[2].x, P.col[2].z))   # an actor of yaw 180 + yaw0 looks at the reader
grey, pale, tar, iron, rust = (.46, .45, .43), (.60, .58, .54), (.34, .335, .325), (.13, .135, .14), (.24, .15, .10); wood = (.36, .27, .2); q = random.Random(5)
R = [box(-24, 24, -3, -1.2, -11, 7, tar), box(-24, 24, -3, -.35, -11.8, -11, pale), box(-24.2, 24.2, -.35, -.15, -12, -10.8, grey), box(-9.8, -5.6, -1.2, .35, -4.4, -.9, (.52, .53, .53), 5), box(-10, -5.4, .35, .5, -4.6, -.7, (.40, .41, .41), 5), box(6.9, 9.6, -1.2, .5, -9, -6.4, (.5, .5, .49), 5)]
R += [box(-9.6 + i*.36, -9.42 + i*.36, -1.0, .2, -.9, -.84, iron, 5) for i in range(11)] + [box(-24 + i*2.4, -23.94 + i*2.4, -1.2, -1.185, -11, 7, (.27, .265, .26)) for i in range(20)] + [rod_row((4, -.9, -10.4), (22, -.9, -10.4), .3, rust), rod_row((-3, -.95, -9.8), (-22, -.95, -9.8), .22, iron)]
blocks(R, city_materials(), 'roof', P)
TOP, LOW = 1.28 + 1.55, .0; w1 = 4.9; T = []
for y in (.35, 1.3, 2.5, 3.8): T.append(rod_row((-w1, y, -.34), (w1, y, -.34), .11, iron))
for x in (-4.5, -2.25, 0, 2.25, 4.5): T += [rod_row((x, -1.2, -.5), (x, 4.25, -.5), .15, iron), rod_row((x, -1.2, -3.0), (x, TOP + .5, -.6), .11, rust), rod_row((x, .9, -.6), (x, .2, -1.9), .07, iron)]
blocks(T, city_materials(), 'frame', P)['title'] = 1
cream, red_, blue_, side = enamel('cream', (.80, .73, .58)), enamel('redE', (.46, .035, .032)), enamel('blueE', (.05, .17, .42)), enamel('side', (.05, .05, .052), 1)
low = letters('UNBOUND', 2.2, red_, side, P @ mv(0, 0, 0), .34, loose=.5, seed=3); letters('HEROES', 2.66, cream, side, P @ mv(0, 2.08, 0), .38, loose=.4, seed=2)
o, mid, wide = low[-1]; o.matrix_world = C @ P @ mv(mid - wide*.36, 1.44, .06) @ rz(11) @ mv(wide*.42, -1.5, 0)      # the D hangs by one bolt
ful = Actor('Fulgor', W_(-7.2, .5, -2.2), dict(T=A(lean=6, twist=-34), H=A(nod=-6, turn=30), RA=A(up_=-24, spread=16), LA=A(up_=30, spread=12), RL=A(root=1, ground=1, up_=-22, spread=10), LL=A(root=1, ground=1, up_=24, spread=8)), yaw=yaw0 - 112)
mas = F.actor('Mascarado', .82, -.28, 19, dict(T=A(lean=-20, twist=16, tilt=-8), H=A(nod=8, turn=-10), RA=A(up_=74, spread=48), LA=A(up_=58, spread=62), RL=A(up_=48, spread=10), LL=A(up_=70, spread=10, up=.4)), yaw=138, roll=-18, **L)
ima = F.actor('Ima', -.47, .74, 23, dict(T=A(lean=4, twist=-26), H=A(nod=4, turn=18), RA=A(up_=128, spread=10, forward=.4), LA=A(up_=12, spread=26, forward=-.1), RL=A(up_=-14, spread=4), LL=A(up_=20, spread=4, up=.4)), yaw=-146, **L); cape(ima, 'Item Torso', blow=(-1.2, 1.5), wave=.3, lift=.5)
inv = F.actor('Invasor', 1.06, .60, 18.5, dict(T=A(lean=38, twist=-32, tilt=8), H=A(nod=-26, turn=18), LA=A(up_=54, spread=30, forward=.4), RA=A(up_=-56, spread=24), RL=A(up_=54, up=.55, forward=.3, spread=4), LL=A(up_=-46, spread=6)), yaw=150, roll=-16, **L)
for a in (unb, pri, wm, cal, ful, mas, ima, inv): soften(a)
paint = city_materials()
for u, v, d_, c, y, p, r in [(.40, .80, 40, '6e2320', -70, 24, 16), (1.40, .94, 36, 'a8802c', -110, 20, 14)]: blocks(car(c, False), paint, 'car', F.m @ spot((u*d_*F.half, v*d_*F.half, -d_), y, p, r))
# what the blow throws: mostly down and to the right, where he sent it
stone = [(.42, .42, .41), (.33, .34, .35), (.5, .48, .44), (.28, .29, .31)]; go = F.way(.8, -.1, -.6)
blocks(rubble(hit + go*4, 46, 7, (.05, .8), 11, stone, .6, out=go*1.5), paint, 'bits')
dust(hit + go*2.2 + F.way(0, .5, 0), (3.4, 2.6, 3.0), (.80, .77, .72), 1.6, 2, 1.7)
hot = glow_mat('hot', (1, .50, .16), 9); red, redh = glow_mat('red', (1, .10, .05), 13), halo_mat('redh', (1, .03, .02), 2.2, .7)
face = ful.at('H', 0, .62, -.62); end = mas.at('T', .1, .3, -.5); beam(face, end, .085, red, redh); sparks(end, 16, 2.0, [hot], 4, .018, out=F.way(.8, .5, .3), start=.1); lamp(end + F.way(-.5, .2, .9)*1.1, 60, (1, .2, .09), .3); dust(end + F.way(.7, .5, -.3)*1.3, (1.5, 1.2, 1.3), (.2, .19, .19), 1.1, 5, 1.8)
w_, n, b = material('web', Roughness=.6); b.inputs['Base Color'].default_value = (.82, .84, .86, 1); hand = wm.at('LA', 0, -1.95, -.3); top = F.at(-.62, 1.7, 13); web(hand, top, w_, .035); web(hand, hand - (top - hand)*.06, w_, .03, 3)
if no_title or 'title' in a_: clean(.56, no_title)
render(out)
