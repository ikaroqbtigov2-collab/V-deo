"""Cover 2, sunset: the five heroes in the broken city, the four variants waiting above. python capa2.py <out> <width> <samples>"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
out, W, spp = sys.argv[-3], int(sys.argv[-2]), int(sys.argv[-1]); HDRI = os.environ['HDRI']
s = start(W, W*9//16, spp, f'{HDRI}/belfast_sunset_puresky.hdr', power=1.5, turn=0)
F = Frame((125, 2.6, 58.7), (125, 9.7, 118), 47); A = lambda **k: {a.replace('up_', 'raise'): v for a, v in k.items()}
R = data('ruin'); near = (np.abs(R[:, 0] - 125) < 9.5) & (R[:, 2] > 58) & (R[:, 2] < 92) & (R[:, 1] - R[:, 7:10].max(1)/2 > .2) & (R[:, 7:10].max(1) < 14); blocks(R[~near], city_materials(night=.03, ruin=True)); sun((.16, -.17, -.95), 7, (1, .50, .24), 1.5)
foot = lambda **k: A(root=1, ground=1, **k); G0 = .4
def stand(file, x, z, pose, yaw, y=G0, **k): return Actor(file, (125 + x, y, 60 + z), pose, yaw=yaw, **k)   # x: + is the left of the picture
# heroes, on the road, looking past the lens (yaw 0 looks at it)
unb = stand('Unbreakable', 0, 15.5, dict(T=A(lean=-2, twist=-10), H=A(nod=-6, turn=10), RA=A(up_=8, spread=16, swing=0), LA=A(up_=4, spread=17), RL=foot(up_=6, spread=9), LL=foot(up_=-8, spread=9)), 0)
wm = stand('Web_Man', 8.2, 14.2, dict(T=A(lean=34, up=-1.0, twist=10), H=A(nod=-30, turn=-6), RA=A(up_=52, spread=20, up=-.1), LA=A(up_=34, spread=-4, forward=.2, up=-.35), RL=A(root=1, up_=62, spread=22, up=.55, forward=.25), LL=A(root=1, up_=-22, spread=20, up=.35)), 12, y=1.9)
ful = stand('Fulgor', 5.0, 19.4, dict(T=A(lean=4, twist=16), H=A(nod=-4, turn=-8), RA=A(up_=-14, spread=22), LA=A(up_=-10, spread=24), RL=foot(up_=10, spread=8), LL=foot(up_=-12, spread=8)), 20)
col = stand('El_Colorado', -7.6, 14.2, dict(T=A(lean=4, twist=-14), H=A(nod=-6, turn=8), RA=A(up_=138, spread=12, swing=24, up=.1), LA=A(up_=6, spread=18), RL=foot(up_=10, spread=9), LL=foot(up_=-10, spread=9)), -14)
ima = stand('Ima', -4.7, 18.2, dict(T=A(lean=-4, twist=-8), H=A(nod=-4), RA=A(up_=58, spread=48, forward=.2), LA=A(up_=30, spread=52, forward=.1), RL=A(up_=-10, spread=5), LL=A(up_=16, spread=6, up=.35)), -6, y=2.7)
cape(ima, 'Item Torso', blow=(1.6, .7), wave=.3, lift=.35)
hd = col.at('RA', .5, -1.65, -.15); hammer(hd - Vector((0, .2, 0)) + Vector((-.1, -.5, -.1)), Vector((-.35, .82, .5)), Vector((.95, .2, .1)), 1.45)
# variants, in the sky at the end of the street
cr = dict(T=A(lean=-2), H=A(nod=-22), RA=A(up_=74, swing=52, spread=0, forward=.35, up=-.15), LA=A(up_=66, swing=52, forward=.45, up=-.3), RL=A(up_=-4, spread=4), LL=A(up_=14, spread=4, up=.3, forward=.15))
hang = dict(T=A(lean=2), H=A(nod=-24), RA=A(up_=-8, spread=24), LA=A(up_=-4, spread=26), RL=A(up_=-8, spread=6), LL=A(up_=22, spread=6, up=.4, forward=.2))
cal = Actor('Calvo', (125.0, 14.0, 88), cr, yaw=0); pri = Actor('Prisioneiro', (133.4, 11.2, 86), hang, yaw=8); mas = Actor('Mascarado', (116.2, 12.2, 86), hang, yaw=-8); inv = Actor('Invasor', (141.6, 14.6, 92), hang, yaw=14)
for a in (unb, wm, ful, col, ima, cal, pri, mas, inv): soften(a)
paint = city_materials(ruin=True); stone = [(.32, .30, .29), (.26, .25, .25), (.38, .35, .31), (.2, .2, .21)]
blocks([[125 + 8.2, 1.05, 74.6, 0, .13, 0, .99, 4.6, 2.2, 3.8, .3, .29, .28, .1, 0, 0], [125 + 11.4, .75, 72.2, .1, .4, .05, .9, 2, 1.3, 1.7, .34, .32, .3, .1, 0, 0], [125 - 8.4, .8, 70.4, .12, .3, .2, .92, 2.1, 1.4, 2.6, .3, .29, .28, .1, 0, 0], [125 - 10.5, .7, 72, .3, .1, .1, .94, 1.4, 1.2, 1.5, .27, .26, .26, .1, 0, 0]], paint, 'step')
q = random.Random(4); g = [[125 + q.uniform(-15, 15), .45 + .0, 60 + q.uniform(5, 26), 0, q.random(), 0, 1, *(lambda k: (k, k*.7, k*.8))(.08 + .5*q.random()**3), *q.choice(stone), 0, 0, 0] for _ in range(260)]
for r_ in g: n_ = math.hypot(r_[4], 1); r_[4] /= n_; r_[6] /= n_
blocks(g, paint, 'grit')
fl = rubble(ima.at('T'), 34, 5.5, (.1, .7), 8, [(.3, .31, .34), (.22, .22, .25), (.42, .2, .15)], 3.2); fl[:, 15] = 5; blocks(fl, paint, 'metal')
for x, z, y, c, yaw, pitch, roll in ((-20.5, 40, 11, '6b1f1a', 60, 12, 26), (19.5, 40, 9, '2f4252', 20, -20, 24)): blocks(car(c, False), paint, 'car', spot((125 + x, y, 60 + z), yaw, pitch, roll))
# eyes, embers, smoke
red = glow_mat('red', (1, .16, .06), 26); p = ima.at('T'); [lamp(p + Vector(o), e, c, .7, to=p) for o, e, c in (((-3, 4, 4), 420, (.6, .35, 1)), ((3, 3, 4), 300, (.6, .35, 1)), ((-1, 1, -5), 60, (.9, .9, 1)))]
eyes(ful, red, y=.62, z=-.60, x=.2, r=.085); lamp(ful.at('H', 0, .6, -1.3), 34, (1, .15, .06), .2)
em = glow_mat('em', (1, .42, .1), 16)
for i in range(150): p = Vector((125 + q.uniform(-22, 22), .5 + 22*q.random(), 60 + q.uniform(5, 50))); r = .012 + .03*q.random(); rod(p, p + Vector((q.uniform(-.1, .1), .1 + .25*q.random(), 0)), r, em, r*.4, 5)
smoke = card_mat('smoke', 'smoke', (.55, .42, .36), .75); fire = card_mat('fire', 'fire', (1, .62, .3), 1, 7, 0)
for x, z, k in ((19, 44, 6), (-21, 60, 8), (26, 86, 11), (-15, 100, 9)):
    for i in range(5): card((125 + x + q.uniform(-1, 1)*k*.3, .8 + k*.32 + q.random()*k*.25, 60 + z - i*.1), k*(.6 + .5*q.random()), fire, q.uniform(-.3, .3), .9)
    for i in range(9): card((125 + x - i*k*.12, 1 + k*(.9 + i*.55), 60 + z + 1), k*(1 + i*.17), smoke, q.random()*6.28, .62 - i*.045)
    lamp((125 + x, 4, 60 + z - 3), 1800*k/6, (1, .42, .14), 2)
# the front: a cold sky light and a little warmth from the road, the sun does the edges
p = Vector((125, 5, 76)); lamp((133, 13, 52), 2300, (.62, .76, 1), 6, to=p); lamp((113, 6, 56), 700, (1, .72, .5), 4, to=p)
v = Vector((123, 15, 87)); lamp((124, 10, 72), 1100, (.72, .74, .95), 5, to=v)
render(out, eyes=ful.at('H', 0, .62, -.7), sun=(125, 13, 400))
