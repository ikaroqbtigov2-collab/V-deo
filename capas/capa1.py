"""Cover 1, day: the fight in the air between the towers. python capa1.py <out> <width> <samples>"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
out, W, spp = sys.argv[-3], int(sys.argv[-2]), int(sys.argv[-1]); HDRI = os.environ['HDRI']
s = start(W, W*9//16, spp, f'{HDRI}/kloofendal_48d_partly_cloudy_puresky.hdr', power=1.1, turn=0)
F = Frame((420, 240, -160), (165, 118, 108), 50, roll=-7); L = dict(level=0)
blocks(data('city'), city_materials(sky=.65)); sun(F.way(.62, -.6, -.5), 3.6, (1, .92, .78), 1.2)
A = lambda **k: {a.replace('up_', 'raise'): v for a, v in k.items()}          # raise is a word of Python
# the two that meet in the middle: fist against fist
unb = F.actor('Unbreakable', -.47, .07, 14.6, dict(T=A(lean=30, twist=40, tilt=0), H=A(nod=-16, turn=-8), LA=A(up_=-46, spread=36, forward=-.2), RA=A(up_=122, swing=-4, forward=.6), RL=A(up_=-40, spread=8), LL=A(up_=40, spread=6, up=.55, forward=.3)), yaw=-134, roll=8, **L)
pri = F.actor('Prisioneiro', .52, .20, 14.6, dict(T=A(lean=30, twist=-40), H=A(nod=-16, turn=6), RA=A(up_=-46, spread=40, forward=-.2), LA=A(up_=122, swing=-4, forward=.6), LL=A(up_=-40, spread=8), RL=A(up_=44, spread=8, up=.55, forward=.3)), yaw=136, roll=-6, **L)
d = pri.at('LA', -.5, -1.9, 0) - unb.at('RA', .5, -1.9, 0); shift(unb, d*.5); shift(pri, d*-.5); hit = (unb.at('RA', .5, -1.75, 0) + pri.at('LA', -.5, -1.75, 0))/2; print('fists', (unb.at('RA', .5, -1.5, 0) - pri.at('LA', -.5, -1.5, 0)).length)
# Web-Man, nearest, swinging in from the left; Calvo, nearest on the other side, winding up
wm = F.actor('Web_Man', -1.25, .30, 9.4, dict(T=A(lean=8, twist=22, tilt=8), H=A(nod=-4, turn=-30), LA=A(up_=170, spread=8, up=.35), RA=A(up_=52, spread=40, forward=.3), RL=A(up_=80, spread=14, up=.55, forward=.35), LL=A(up_=8, spread=14)), yaw=-146, roll=-12, **L)
cal = F.actor('Calvo', 1.30, -.30, 9.6, dict(T=A(lean=20, twist=-40), H=A(nod=-8, turn=26), RA=A(up_=150, spread=44, forward=-.1, up=.2), LA=A(up_=98, swing=-8, forward=.5), RL=A(up_=-30, spread=8), LL=A(up_=44, spread=6, up=.5, forward=.2)), yaw=140, roll=4, **L)
# Fulgor burns Mascarado, under them
ful = F.actor('Fulgor', -1.22, -.68, 17, dict(T=A(lean=14, twist=-6), H=A(nod=2, turn=4), RA=A(up_=-26, spread=30), LA=A(up_=-24, spread=30), RL=A(up_=-22, spread=6), LL=A(up_=30, spread=6, up=.45)), yaw=-116, **L)
mas = F.actor('Mascarado', .72, -.50, 19, dict(T=A(lean=-22, twist=16), H=A(nod=10), RA=A(up_=80, spread=50), LA=A(up_=70, spread=55), RL=A(up_=46, spread=12), LL=A(up_=66, spread=10, up=.4)), yaw=132, roll=-14, **L)
# the Magnet throws cars at the Invader, who goes through them
ima = F.actor('Ima', -.36, .64, 17, dict(T=A(lean=8, twist=-16), H=A(nod=-2, turn=10), RA=A(up_=96, spread=20, forward=.4), LA=A(up_=64, spread=58, forward=.1), RL=A(up_=-14, spread=6), LL=A(up_=24, spread=6, up=.4)), yaw=-138, **L)
inv = F.actor('Invasor', 1.02, .56, 18, dict(T=A(lean=34, twist=-30), H=A(nod=-20, turn=14), LA=A(up_=52, spread=34, forward=.4), RA=A(up_=-40, spread=36), RL=A(up_=40, up=.5, forward=.3, spread=6), LL=A(up_=-36, spread=8)), yaw=148, roll=-10, **L)
p = ima.at('T'); lamp(p + F.way(-.6, .9, -.7)*5, 420, (.72, .55, 1), .8, to=p); lamp(p + F.way(.3, .2, 1)*5, 60, (1, .95, .9), 2, to=p)
cape(ima, 'Item Torso', blow=(-1.2, 1.5), wave=.3, lift=.5)
for a in (unb, pri, wm, cal, ful, mas, ima, inv): soften(a)
paint = city_materials()
for u, v, d, c, y, p, r in [(.40, .82, 40, 'a32c22', -70, 24, 16), (1.36, .92, 36, 'd8a62c', -110, 20, 14)]: blocks(car(c, False), paint, 'car', F.m @ spot((u*d*F.half, v*d*F.half, -d), y, p, r))
# light and matter
hot, warm_, white = glow_mat('hot', (1, .50, .14), 14), glow_mat('warm', (1, .72, .38), 12), glow_mat('white', (1, .92, .8), 22)
red, redh = glow_mat('red', (1, .22, .12), 18), halo_mat('redh', (1, .04, .02), 7, 1)
face = ful.at('H', 0, .62, -.62); end = mas.at('T', 0, .3, -.6); beam(face, end, .15, red, redh); sparks(end, 46, 4, [hot, warm_], 4, .03, start=.3); lamp(end + F.way(0, 0, 1)*2, 260, (1, .25, .12), .6); lamp(face + F.way(.3, .1, .7)*1.4, 60, (1, .3, .15), .3)
sparks(hit, 80, 7.5, [hot, warm_, white], 9, .026, start=.6); lamp(hit + F.way(0, 0, 1)*1.6, 620, (1, .8, .55), .8)
stone = [(.42, .42, .41), (.33, .34, .35), (.5, .48, .44), (.28, .29, .31)]; bk = hit - F.way(0, 0, 1)*7
blocks(rubble(bk, 120, 15, (.08, 1.15), 11, stone, 2), paint, 'bits'); blocks(rubble(F.at(.3, -.55, 8.5), 9, 4.5, (.1, .42), 5, stone, 1.5), paint, 'near')
gl = rubble(bk, 190, 15, (.08, .62), 21, [(.5, .68, .78), (.38, .55, .66)], 1.6); gl[:, 9] = .03; gm, n, b = material('shard', Roughness=.05, Metallic=.0); b.inputs['Base Color'].default_value = (.55, .78, .9, 1); b.inputs['Alpha'].default_value = .55; b.inputs['Coat Weight'].default_value = 1; blocks(gl, [gm]*6, 'glass')
hand = wm.at('LA', -.5, -1.75, 0); w_, n, b = material('web', Roughness=.6); b.inputs['Base Color'].default_value = (.9, .92, .95, 1); top = F.at(-.80, 1.7, 12); web(hand, top, w_, .04); web(wm.at('LA', -.5, -2.05, 0), hand - (top - hand)*.10, w_, .03, 3)
smoke = card_mat('smoke', 'smoke', (.86, .85, .84), .8); q = random.Random(2)
for i in range(15): a = q.uniform(-.5, 3.64); r = 1 + 3.4*q.random(); card(hit + F.way(math.cos(a), math.sin(a)*.8, 0)*r - F.way(0, 0, 1)*(6 + i*.35), 4 + 4*q.random(), smoke, q.random()*6.28, .6)
# rims: cold from behind on the heroes' side, warm on the variants'; a soft light from the lens on the nearest
for a, c, side in ((wm, (.6, .8, 1), -1), (unb, (.6, .8, 1), -1), (cal, (1, .55, .28), 1), (pri, (1, .55, .28), 1)): p = a.at('T'); lamp(p + F.way(side*.8, .6, -.8)*6, 420, c, 1.0, to=p)
for a in (wm, cal, unb, pri): p = a.at('H'); lamp(p + F.way(0, .1, 1)*5.5, 45, (1, .95, .9), 2, to=p)
render(out, hit=hit, burn=end)
