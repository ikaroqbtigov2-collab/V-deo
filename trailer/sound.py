# The sound of the trailer: recorded effects placed on the beats of the film, and a small score played by sampled instruments.
# python3 sound.py <folder with the extracted sound packs> <out.wav>
import sys, os, struct, subprocess, tempfile, numpy as np
from scipy.signal import fftconvolve, butter, sosfilt
D, OUT = sys.argv[1], sys.argv[2]; SR, END, CUT = 44100, 60.96, 25.4167; N = int(END*SR); rng = np.random.default_rng(7)
RE, STK = D + '/x_redeclipse/usr/share/games/redeclipse/data/sounds/', None
for r, d, f in os.walk(D + '/x_supertuxkart'):
    if r.endswith('data/sfx'): STK = r + '/'
# film time -> seconds, the same slow motion as scene1.js
RATE = [(0, 1), (12.18, 1), (12.32, .5), (13.05, .55), (13.35, 1), (22.2, 1), (22.55, .5), (99, .5)]; W = [0.]
for i in range(9000): W.append(W[-1] + np.interp(W[-1], *zip(*RATE))/240)
real = lambda s: float(np.searchsorted(W, s))/240
cache = {}
def load(n, rate=1.):
    k = (n, rate)
    if k not in cache:
        f = (STK + n[4:] if n.startswith('stk/') else RE + n) + '.ogg'; assert os.path.exists(f), f
        a = np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-i', f, '-ac', '1', '-ar', str(int(SR/rate)), '-f', 'f32le', '-'], capture_output=True, check=True).stdout, 'f4').astype(float); cache[k] = a/max(1e-6, np.abs(a).max())
    return cache[k]
def filt(a, kind, f): return sosfilt(butter(2, f, kind, fs=SR, output='sos'), a, axis=0)
fx, wet = np.zeros((N, 2)), np.zeros((N, 2))
def put(a, t, g=1., pan=0., rev=.25, fin=0., fout=0.):
    a = a.copy(); 
    if fin: k = int(fin*SR); a[:k] *= np.linspace(0, 1, k)[:len(a)]
    if fout: k = min(len(a), int(fout*SR)); a[-k:] *= np.linspace(1, 0, k)
    i = int(t*SR); a = a[:max(0, N - i)]; s = np.stack([a*np.sqrt((1 - pan)/2), a*np.sqrt((1 + pan)/2)], 1)*g*1.41; fx[i:i + len(a)] += s; wet[i:i + len(a)] += s*rev
def loop(n, t0, t1, g, rate=1., pan=0., fin=1., fout=1., rev=.1, lo=None, x=.5):
    a = load(n, rate); L = int((t1 - t0)*SR); k = min(int(x*SR), len(a)//3); w = np.ones(len(a)); w[:k] = np.sin(np.linspace(0, np.pi/2, k)); w[-k:] = np.cos(np.linspace(0, np.pi/2, k)); o = np.zeros(L + len(a)); i = 0
    while i < L: o[i:i + len(a)] += a*w; i += len(a) - k
    o = o[:L]; put(filt(o, 'low', lo) if lo else o, t0, g, pan, rev, fin, fout)
def low(t, g, f0=62, f1=30, d=1.3):                            # the weight under a real blast
    x = np.arange(int(d*SR))/SR; put(np.sin(2*np.pi*np.cumsum(f1 + (f0 - f1)*np.exp(-x*7))/SR)*np.exp(-x*3.6)*np.minimum(1, x*200), t, g, 0, .05)
def blast(t, g, pan=0., big=0.):
    put(load('weapons/explode', .85 - .2*big), t, g, pan, .4); put(load('weapons/rifle/explode2', .72), t + .01, g*.7, -pan, .5)
    if big: put(load('stk/explosion', .6), t, g*.9, 0, .6); low(t, g*.8)
def thud(t, g, pan=0.): put(load('weapons/thud2' if os.path.exists(RE + 'weapons/thud2.ogg') else 'sfx/damage', .8), t, g, pan, .3); put(load('stk/crash2', .62), t, g*.5, pan, .3)
def debris(t, g, n, span, pan=0.):
    for i in range(n): put(load(['sfx/debris', 'sfx/debris2', 'sfx/debris3'][i % 3], .5 + rng.random()*.7), t + rng.random()**1.6*span, g*(.3 + .7*rng.random()), float(np.clip(pan + rng.uniform(-.6, .6), -.9, .9)), .35)
def whoosh(t, d, g, pan=0., peak=.8):                           # wind recording, opened and shut as something passes
    a = load('ambience/wind'); i = int(rng.uniform(2, 18)*SR); a = a[i:i + int(d*SR)]; x = np.linspace(0, 1, len(a)); e = np.where(x < peak, (x/peak)**3, ((1 - x)/(1 - peak))**1.5); put(filt(a, 'high', 350)*e*3, t, g, pan, .2)

# take 1 -----------------------------------------------------------------------------------------------------------------------------------
loop('ambience/distant_cars', 0, 12.6, .20, fin=1.2, fout=.7, lo=2600); loop('ambience/wind', 2, 12.4, .22, fin=5, fout=.3, lo=2200); loop('ambience/wind', 4.6, 12.2, .20, 1.25, fin=3.4, fout=.3)
for d, p in ((10.75, 0), (11.05, .5), (11.1, -.5)): whoosh(real(d), 1.5, .8 if p == 0 else .4, p, .92)
L = real(12.2); blast(L, .95, 0, 1); debris(L + .15, .5, 46, 3.0); put(load('stk/crash', .7), L + .1, .6, -.5, .4); put(load('stk/crash3', .7), L + .55, .45, .5, .4); put(load('stk/metal_clang', .7), L + .7, .22, .3, .5); put(load('stk/break', .8)[:int(3*SR)], L + .1, .30, .4, .4, 0, 1)
loop('ambience/lavarumble1', L, L + 5, .34, fin=.05, fout=4, lo=300)
B, C, Z = real(13.95), real(14.95), real(15.75); put(load('stk/tractor_beam', 1.5)[:int((Z - B + .2)*SR)], B - .05, .34, -.2, .3, .03, .25); loop('ambience/electro', B, Z, .32, .8, -.1, .03, .15, .2, x=.2); loop('sfx/burnfire', B, Z, .4, 1.2, .1, .05, .2); put(load('weapons/rifle/explode', 1.3), B - .02, .3, -.3)
blast(C, .8, .4, .6); put(load('stk/break', .92), C, .75, .4, .5); put(load('stk/break', 1.2), C + .35, .4, .1, .5, 0, 1); debris(C + .2, .42, 40, 2.8, .3)
H = real(15.2); put(load('stk/tractor_beam', .62), H, .30, -.3, .4, .5, 1); loop('ambience/hum', H, real(18.3), .20, .55, 0, .8, .5, .2, x=.4); 
for i in range(6): put(load('stk/metal_clang', .55 + .08*i)[:int(1.6*SR)], H + .15 + i*.27, .15, -.6 + i*.25, .5, 0, .8)
for i, g in enumerate((17.15, 17.37, 17.57, 17.45)): whoosh(real(g) - .12, .6, .5, -.2 + .2*i, .8); put(load('stk/crash' + ['', '2', '3', ''][i], .75), real(g + .42), .55, .15*i - .2, .4); (blast(real(g + .42), .55, .2*i - .3) if i != 1 else thud(real(g + .42), .8))
S = real(18.05); whoosh(S - .75, .85, .8, 0, .9); blast(S, 1., -.1, 1); put(load('stk/crash', .5), S, .7, -.2, .5); put(load('stk/break', .7), S + .05, .4, -.2, .5); debris(S + .3, .35, 24, 2.2, -.2); loop('ambience/fire', S + .3, CUT, .34, .9, -.25, 1, .04)
whoosh(real(18.3), .75, .6, .3, .5)
for t, g in ((18.87, .8), (19.32, .75), (19.72, .85), (20.14, 1.)): thud(real(t), g, .1); low(real(t), g*.35, 90, 45, .5)
whoosh(real(20.14), .4, .5, .1, .9); blast(real(20.35), .7, .25, .4); debris(real(20.4), .4, 22, 1.8, .2)
whoosh(real(21.55), CUT - real(21.55), 1.15, 0, .985); loop('ambience/lavarumble2', real(21.6), CUT, .4, fin=2, fout=.03, lo=260)
# take 2 -----------------------------------------------------------------------------------------------------------------------------------
put(load('weapons/rifle/explode', .5), CUT, .42, 0, .8, 0, 1.5); low(CUT, .6, 48, 26, 2.2)
A = CUT + 22.3
loop('ambience/fire', CUT, END, .13, .85, -.5, 2.5, 3); loop('ambience/fire', CUT + 1.3, END, .12, 1.1, .5, 2.5, 3); loop('sfx/burnfire', CUT + 3, END, .05, .7, 0, 3, 3, x=.6); loop('ambience/wastewind', CUT, END, .11, .8, 0, 3, 3.2, lo=1500)
loop('ambience/fire', A, END, .30, .7, -.3, 7, 3.2); loop('ambience/fire', A + .7, END, .28, .93, .35, 7, 3.2); loop('ambience/lavarumble1', A, END, .26, .9, 0, 8, 3.2, lo=260); loop('ambience/wind', A, END, .15, .8, 0, 7, 3.2, lo=1800)
for t, g, p in ((3.1, .10, -.6), (9.7, .08, .6), (24.6, .2, .5), (28.3, .26, -.5), (31.2, .22, .3)): put(filt(load('weapons/rifle/explode2', .5), 'low', 500), CUT + t, g*1.8, p, 1.); debris(CUT + t + .4, g*.35, 7, 1.6, p)

# the score: events (beat time in s, note, length, velocity), one MIDI file per instrument --------------------------------------------------
def midi(prog, ev, f, drum=False):
    ch = 9 if drum else 0; e = [(0, bytes([0xC0 | ch, prog])), (0, bytes([0xB0 | ch, 91, 0])), (0, bytes([0xB0 | ch, 93, 0]))]
    for t, n, d, v in ev: e += [(int(t*1000), bytes([0x90 | ch, n, int(v)])), (int((t + d)*1000), bytes([0x80 | ch, n, 0]))]
    e.sort(key=lambda x: (x[0], x[1][0] & 0x10)); b, last = b'\0\xff\x51\x03' + (1000000).to_bytes(3, 'big'), 0
    for t, m in e:
        d = t - last; last = t; q = [d & 127]; d >>= 7
        while d: q.append(d & 127 | 128); d >>= 7
        b += bytes(q[::-1]) + m
    b += b'\0\xff\x2f\0'; open(f, 'wb').write(b'MThd' + struct.pack('>IHHH', 6, 0, 1, 1000) + b'MTrk' + struct.pack('>I', len(b)) + b)
def play(prog, ev, drum=False):
    with tempfile.TemporaryDirectory() as d:
        midi(prog, ev, d + '/a.mid', drum); subprocess.run(['fluidsynth', '-ni', '-q', '-R', '0', '-C', '0', '-g', '1', '-r', str(SR), '-F', d + '/a.wav', '/usr/share/sounds/sf2/FluidR3_GM.sf2', d + '/a.mid'], check=True, capture_output=True)
        a = np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-i', d + '/a.wav', '-f', 'f32le', '-ac', '2', '-ar', str(SR), '-'], capture_output=True, check=True).stdout, 'f4').reshape(-1, 2).astype(float)
    o = np.zeros((N, 2)); n = min(N, len(a)); o[:n] = a[:n]; return o/max(1e-6, np.abs(o).max())
def env(*p): x, y = zip(*p); return np.interp(np.arange(N)/SR, x, y)[:, None]
mus = np.zeros((N, 2)); D2, A2, D3, F3, A3, Bb2, C3, G2 = 38, 45, 50, 53, 57, 46, 48, 43
# street and sky: basses and cellos hold, one low piano note, the line climbs with the camera
mus += .30*play(43, [(.6, 26, 11.2, 62), (.6, 38, 11.2, 50)])*env((0, 0), (4, .7), (7, .8), (11.4, 1), (12.1, 0), (END, 0))
mus += .30*play(48, [(3.6, A2, 3.6, 46), (3.6, D3, 7.8, 46), (7.0, Bb2, 2.4, 54), (7.0, F3, 4.4, 52), (9.2, G2, 2.3, 60), (9.2, 58, 2.3, 58), (10.2, 62, 1.6, 66)])*env((0, 0), (3.6, 0), (6.5, .5), (11.6, 1), (12.1, 0), (END, 0))
mus += .16*play(0, [(2.4, 26, 4, 70), (2.4, 38, 4, 58), (6.4, 26, 4, 78), (6.4, 38, 4, 62), (9.4, 22, 3, 84), (9.4, 34, 3, 70)])
# the fight: short strings in threes over low drums, dropping out under the slow motion
T0, T1, b = real(13.9), real(22.1), .1875; ost, dr, br = [], [], []; root = [38, 38, 34, 36, 38, 38, 34, 33]
for i in range(int((T1 - T0)/b)):
    k, bar = i % 8, i//8; r = root[bar % 8]; ost.append((T0 + i*b, r + [12, 12, 19, 12, 24, 12, 19, 15 if r in (38, 36) else 16][k], .16, 74 + 26*(k in (0, 3, 6)) + min(20, bar*4)))
    if k in (0, 3, 6): dr.append((T0 + i*b, 41 if k else 36, .4, 104 if k == 0 else 84)); br += [(T0 + i*b, r, b*2.6, 92)] if k == 0 else []
mus += .34*play(48, ost)*env((0, 1), (T1 - .6, 1), (T1 + .1, 0), (END, 0)) + .20*play(43, [(t, n, d*1.6, v) for t, n, d, v in br]) + .30*play(116, [(t, n, d, v) for t, n, d, v in dr]) + .22*play(57, [(t, n + 12, .9, v) for t, n, d, v in br])
mus += .30*play(48, [(T1 - .1, 38, 3, 90), (T1 - .1, 45, 3, 86), (T1 - .1, 57, 3, 84), (T1 - .1, 58, 3, 84), (T1 - .1, 62, 3, 88)])*env((0, 0), (T1 - .1, .1), (CUT - .05, 1), (CUT, 0), (END, 0))
# the farewell: a piano alone, strings come in when the hand touches, everything opens as the camera leaves
q = lambda t: CUT + t; pn = []
for t, lo, ch, me in ((2.2, 38, (53, 57), ((0, 69), (1.6, 65), (2.4, 64))), (6.0, 34, (53, 58), ((0, 65), (1.6, 62), (2.5, 60))), (9.6, 41, (53, 57), ((0, 60), (1.3, 65), (2.3, 69))), (13.0, 36, (52, 55), ((0, 67), (1.4, 64)))):
    pn += [(q(t), lo, 3.6, 46), (q(t) + .02, lo + 12, 3.6, 36)] + [(q(t + .5 + .45*i), n, 3, 34) for i, n in enumerate(ch)] + [(q(t + a), n, 2.6, 54 - 2*i) for i, (a, n) in enumerate(me)]
pn += [(q(16.7), 62, 4, 44), (q(16.7), 38, 5, 34)]                 # he is gone: one note, then nothing
for i, (lo, ch, me) in enumerate(((38, (50, 57, 62), 69), (34, (50, 58, 62), 70), (41, (48, 57, 65), 72), (36, (48, 55, 64), 67), (38, (50, 57, 65), 74), (34, (50, 58, 65), 77))):
    t = 20.4 + i*2.35; pn += [(q(t), lo, 2.6, 58 + 3*i), (q(t), lo + 12, 2.6, 48 + 3*i)] + [(q(t + .294*j), ch[(0, 1, 2, 1, 2, 1, 2, 1)[j]], 1.2, 42 + 3*i) for j in range(1, 8)] + [(q(t), me, 2.3, 62 + 4*i)]
pn += [(q(34.5), 38, 3, 50), (q(34.5), 62, 3, 46)]
mus += .40*play(0, pn)
st = [(q(8.4), 41, 4.4, 44), (q(8.4), 57, 4.4, 44), (q(8.4), 60, 4.4, 42), (q(12.8), 36, 3.8, 44), (q(12.8), 55, 3.8, 44), (q(12.8), 64, 3.8, 42)]
for i, ch in enumerate(((38, 57, 65, 69), (34, 58, 65, 70), (41, 57, 65, 72), (36, 55, 64, 67), (38, 57, 65, 74), (34, 58, 65, 77))): st += [(q(20.4 + i*2.35), n, 2.5, 52 + 7*i) for n in ch]
st += [(q(34.5), n, 2.4, 60) for n in (38, 50, 57, 62)]
mus += .34*play(48, st)*env((0, 0), (q(8.3), 0), (q(11), .5), (q(14.5), .45), (q(16.4), 0), (q(20.4), .15), (q(25), .6), (q(32), 1), (END - 2.4, .9), (END - .1, 0)) + .24*play(42, [(q(20.4 + i*2.35), n, 2.3, 60 + 6*i) for i, n in enumerate((50, 53, 57, 55, 62, 65))])*env((0, 0), (q(20.3), 0), (q(23), .6), (q(33), 1), (END - .1, 0))
A = q(22.3); mus *= env((0, 1.25), (12, 1.25), (13.5, 1.3), (CUT, 1.1), (q(1), 2.7), (q(18.5), 2.7), (q(24), 1.9), (END, 1.5)); amb = env((0, 1), (q(1.2), 1), (q(3), .5), (q(20), .5), (q(30), .95), (END, .95))
# room, balance, loudness --------------------------------------------------------------------------------------------------------------------
x = np.arange(int(2.6*SR))/SR; ir = rng.standard_normal((len(x), 2))*np.exp(-x*2.7)[:, None]; ir = filt(filt(ir, 'low', 4200), 'high', 180); ir /= np.sqrt((ir**2).sum(0))
rev = lambda a: np.stack([fftconvolve(a[:, c], ir[:, c])[:N] for c in (0, 1)], 1)
fxm = filt(fx + rev(wet)*.8, 'high', 26); duck = np.convolve(np.abs(fxm).max(1)[::64], np.hanning(300)/150, 'same'); duck = np.interp(np.arange(N), np.arange(len(duck))*64, duck)[:, None]
fxm *= amb; mix = fxm*.62 + (mus + rev(mus)*.38)*(1/(1 + .55*np.minimum(1.5, duck)))*.85; mix *= env((0, 0), (.6, 1), (END - 2.0, 1), (END - .05, 0)); g = env((0, 1), (CUT - .02, 1), (CUT + .4, 1.25), (END, 1.25)); mix = np.tanh(mix*g*.95)/np.tanh(1.)*.8
o = (np.clip(mix, -.98, .98)*32767).astype('<i2'); import wave
w = wave.open(OUT, 'wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(o.tobytes()); w.close()
lev = lambda a, b: 20*np.log10(np.sqrt((mix[int(a*SR):int(b*SR)]**2).mean()) + 1e-9)
print('peak %.2f' % np.abs(mix).max(), 'levels', [(round(a, 1), round(lev(a, a + 3))) for a in np.arange(0, 58, 3)])
