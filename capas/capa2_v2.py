"""Cover 2, end of the afternoon: the five heroes in the broken avenue, the four variants over them. python capa2_v2.py <out> <width> <samples> [clean]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
a_ = sys.argv[sys.argv.index(__file__) + 1:] if __file__ in sys.argv else sys.argv[1:]; out, W, spp, no_title = a_[0], int(a_[1]), int(a_[2]), 'clean' in a_; HDRI = os.environ['HDRI']
s = start(W, W*9//16, spp, f'{HDRI}/belfast_sunset_puresky.hdr', power=1.5, turn=0); s.cycles.volume_bounces = 1
F = Frame((125, 2.6, 58.7), (125, 9.7, 118), 47); A = lambda **k: {a.replace('up_', 'raise'): v for a, v in k.items()}; d = s.camera.data; d.dof.use_dof = True; d.dof.focus_distance = 16; d.dof.aperture_fstop = .9
R = data('ruin'); size = R[:, 7:10].max(1); foot_ = R[:, 1] - size/2; near = (np.abs(R[:, 0] - 125) < 9.5) & (R[:, 2] > 58) & (R[:, 2] < 92) & (foot_ > .2) & (size < 14); lumps = (np.abs(R[:, 0] - 125) < 25) & (R[:, 2] > 58) & (R[:, 2] < 107) & (R[:, 1] > .7) & (R[:, 1] < 13) & (size > 3) & (size < 14)
blocks(R[~near & ~lumps], city_materials(night=.02, ruin=True)); sun((.20, -.19, -.94), 9, (1, .56, .32), 1.0)
foot = lambda **k: A(root=1, ground=1, **k); G0 = .4
def stand(file, x, z, pose, yaw, y=G0, **k): return Actor(file, (125 + x, y, 60 + z), pose, yaw=yaw, **k)   # x: + is the left of the picture
# heroes: each one waits in his own way
unb = stand('Unbreakable', .3, 14.6, dict(T=A(lean=5, twist=-24), H=A(nod=-9, turn=22), RA=A(up_=-10, spread=11, forward=-.05), LA=A(up_=20, spread=9, forward=.1), RL=foot(up_=-18, spread=10), LL=foot(up_=14, spread=9)), -6)
wm = stand('Web_Man', 8.4, 15.2, dict(T=A(lean=44, up=-1.15, twist=16, tilt=-4), H=A(nod=-40, turn=-14, tilt=-8), RA=A(up_=24, spread=8, up=-.25, forward=.15), LA=A(up_=78, spread=30, up=-.1), RL=A(root=1, up_=74, spread=30, up=.6, forward=.3), LL=A(root=1, up_=-8, spread=30, up=.6)), 14, y=3.3)
ful = stand('Fulgor', 4.0, 17.2, dict(T=A(lean=2, twist=26), H=A(nod=-6, turn=-20), RA=A(up_=162, swing=30, spread=20, up=-.35, forward=.1), LA=A(up_=-6, spread=9), RL=foot(up_=10, spread=8), LL=foot(up_=-14, spread=10)), 6)
col = stand('El_Colorado', -7.0, 13.6, dict(T=A(lean=-3, twist=18, tilt=5), H=A(nod=-12, turn=-14, tilt=-6), RA=A(up_=118, spread=34, swing=0, up=.05), LA=A(up_=10, spread=12), RL=foot(up_=4, spread=8), LL=foot(up_=-6, spread=16)), -8)
ima = stand('Ima', -3.9, 19.6, dict(T=A(lean=-3, twist=-22), H=A(nod=-2, turn=14), RA=A(up_=-8, spread=12), LA=A(up_=104, spread=36, forward=.3), RL=A(up_=-8, spread=4), LL=A(up_=14, spread=4, up=.35)), 6, y=2.5)
cape(ima, 'Item Torso', blow=(1.6, .7), wave=.3, lift=.35)
hd = col.at('RA', 0, -1.7, 0); ax = Vector((-.30, .86, .42)).normalized(); hammer(hd - ax*.5, ax, Vector((.7, .6, .1)), 1.35)
# variants: one waits, the others are already coming down
cal = Actor('Calvo', (125.4, 14.2, 90), dict(T=A(lean=-4, twist=8), H=A(nod=-26, turn=-6), RA=A(up_=-16, spread=9), LA=A(up_=-14, spread=9), RL=A(up_=-6, spread=3), LL=A(up_=6, spread=3, up=.15)), yaw=-4)
pri = Actor('Prisioneiro', (132.4, 11.6, 84), dict(T=A(lean=34, twist=-22, tilt=8), H=A(nod=-46, turn=14), RA=A(up_=-46, spread=40), LA=A(up_=70, spread=30, forward=.3), RL=A(up_=58, spread=10, up=.5, forward=.3), LL=A(up_=-24, spread=10)), yaw=16)
mas = Actor('Mascarado', (117.2, 12.4, 86), dict(T=A(lean=12, twist=20, tilt=-6), H=A(nod=-30, turn=-16), RA=A(up_=30, spread=20, forward=.1), LA=A(up_=-34, spread=22), RL=A(up_=-26, spread=5), LL=A(up_=48, spread=4, up=.55, forward=.3)), yaw=-14)
inv = Actor('Invasor', (140.6, 16.4, 95), dict(T=A(lean=8, twist=-14), H=A(nod=-28, turn=6), RA=A(up_=88, spread=6, forward=.3), LA=A(up_=-8, spread=16), RL=A(up_=-14, spread=5), LL=A(up_=26, spread=5, up=.4)), yaw=20)
for a in (unb, wm, ful, col, ima, cal, pri, mas, inv): soften(a)
paint = city_materials(ruin=True); plain = city_materials(); stone = [(.32, .30, .29), (.26, .25, .25), (.38, .35, .31), (.2, .2, .21)]; q = random.Random(4)
# the street that was here: a bus on its side under Web-Man's feet, a van, the lamp and the light it knocked over
bus = street('bus', '6f7d74'); van = street('van', 'b9b2a2'); blocks(bus, plain, 'bus', spot((144, 1.0, 104), 32, -3, 8)); blocks(van, plain, 'van', spot((110.5, .5, 86), -152, 0, -3))
blocks(car('3d4a55', False), plain, 'car', spot((134.6, 2.5, 82.5), 172, -3, 176)); blocks(car('6b2a24', False), plain, 'car', spot((125 - 17.5, 11.5, 101), 60, 12, 26))
blocks(street('lamp'), plain, 'lamp', spot((113.2, .6, 78), 30, 0, 62)); blocks(street('hydrant'), plain, 'hydrant', spot((114.4, .45, 72.5), 40, 8, 78)); blocks(street('traffic'), plain, 'traffic', spot((139, .5, 104), 180, 0, -14)); blocks(street('newsstand'), plain, 'news', spot((108.5, .4, 73.5), 60, 0, -6))
def scatter(n, x0, x1, z0, z1, big, seed):                              # rubble lies in heaps, not everywhere
    q = random.Random(seed); out_ = []
    for _ in range(n):
        k = .06 + big*q.random()**4; x, z = q.gauss((x0 + x1)/2, (x1 - x0)/4), q.gauss((z0 + z1)/2, (z1 - z0)/4); Q = Quaternion((1, q.gauss(0, .12), q.gauss(0, 2), q.gauss(0, .12))).normalized(); out_.append([125 + x, .4 + k*.3, 60 + z, Q.x, Q.y, Q.z, Q.w, k*q.uniform(.7, 1.6), k*q.uniform(.35, .8), k*q.uniform(.6, 1.2), *q.choice(stone), 0, 0, 0])
    return out_
blocks(scatter(170, 5, 15, 10, 22, 1.5, 1) + scatter(150, -16, -8, 14, 28, 1.7, 2) + scatter(60, -4, 4, 24, 34, 1.2, 3) + scatter(40, -9, 9, 8, 20, .25, 5), plain, 'heaps')
fl = rubble(ima.at('LA', 0, -3.2, 0), 16, 1.9, (.1, .7), 8, [(.3, .31, .34), (.22, .22, .25), (.42, .2, .15)], .4); fl[:, 15] = 5; blocks(fl, plain, 'metal')
em = glow_mat('em', (1, .36, .08), 9)
for i in range(26): p = Vector((125 + q.gauss(-13, 4), 1 + 9*q.random()**1.5, 60 + q.uniform(24, 40))); r = .012 + .02*q.random(); rod(p, p + Vector((.06, .16*q.random(), 0)), r, em, r*.4, 5)
# smoke that leans with the wind, from two places only
dust((104, 16, 132), (13, 20, 12), (.13, .115, .105), .9, 1, 1.5); dust((147, 10, 128), (9, 13, 9), (.15, .13, .12), .9, 4, 1.6); dust((125, 1.6, 100), (22, 2.6, 14), (.52, .43, .36), .035, 7, 2.2)
for x, z, e in ((-15, 40, 2600), (18, 56, 2600)): lamp((125 + x, 2.5, 60 + z), e, (1, .40, .13), 1.5)
# the title: the letters stand on the road
cream, red_, side = enamel('cream', (.80, .73, .58)), enamel('redE', (.62, .05, .04)), enamel('side', (.055, .05, .05), 1); H_ = 1.12; P = facing((125.95, G0 + .02, 68.2), (0, 0, -1))
letters('HERÓIS', H_, cream, side, P @ mv(-.62, 0, 0), .34, 'RIGHT', loose=.9, seed=2); letters('VS', H_*.62, cream, side, P @ mv(0, 0, .1), .26, loose=1.2, seed=4); letters('VARIANTES', H_, red_, side, P @ mv(.62, 0, 0), .34, 'LEFT', loose=.9, seed=3)
# one large cold light for the sky behind the reader; the sun does the edges
p = Vector((125, 5, 76)); lamp((134, 15, 50), 4200, (.80, .86, 1), 7, to=p); v = Vector((125, 14, 87)); lamp((130, 12, 70), 1000, (.80, .84, 1), 6, to=v)
if no_title: clean(.34)
render(out)
