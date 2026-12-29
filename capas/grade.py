"""The camera's side of a cover: haze by depth, bloom, tone and colour. grade(exr) -> picture 0..1"""
import numpy as np, OpenEXR, os, json
from scipy.ndimage import gaussian_filter, zoom
def read(path):
    f = OpenEXR.File(path); out = {}
    for p in f.parts:
        for n, c in p.channels.items(): out[n] = np.asarray(c.pixels, 'f4')
    rgb = next(v for n, v in out.items() if n.endswith('Combined') or n in ('RGB', 'RGBA')) if any(n.endswith('Combined') or n in ('RGB', 'RGBA') for n in out) else np.stack([next(v for n, v in out.items() if n.endswith('Combined.' + c)) for c in 'RGB'], -1)
    z = next((v for n, v in out.items() if n.endswith('Depth.Z') or n.endswith('.Z') or n.endswith('Depth.V') or n.endswith('Depth')), None)
    return np.nan_to_num(rgb[..., :3]), None if z is None else (z[..., 0] if z.ndim == 3 else z)
def blur(x, s):                                         # wide blurs on a small copy
    k = max(1, int(s/4)); y = x[::k, ::k] if k == 1 else np.stack([gaussian_filter(x[..., c], k/2)[::k, ::k] for c in range(3)], -1); y = np.stack([gaussian_filter(y[..., c], s/k) for c in range(3)], -1)
    if k > 1: y = np.stack([zoom(y[..., c], (x.shape[0]/y.shape[0], x.shape[1]/y.shape[1]), order=1)[:x.shape[0], :x.shape[1]] for c in range(3)], -1)
    return y
def filmic(x):                                          # ACES as fitted by Hill: bright colours roll off instead of clipping
    a = np.array([[.59719, .35458, .04823], [.076, .90834, .01566], [.0284, .13383, .83777]]); b = np.array([[1.60475, -.53108, -.07367], [-.10208, 1.10813, -.00605], [-.00327, -.07276, 1.07602]])
    x = x @ a.T; x = (x*(x + .0245786) - .000090537)/(x*(.983729*x + .4329510) + .238081); return np.clip(x @ b.T, 0, 1)
def grade(path, exposure=1, haze=(.7, .75, .85), dist=600, power=1.2, start=20, most=.85, bloom=.12, over=1.0, sat=1.08, contrast=1.06, shadows=(0, 0, 0), lights=(1, 1, 1), vignette=.25, warm=None, before=None, sharpen=.35, flares=(), sky=None, grain=0):
    x, z = read(path); h, w = x.shape[:2]; x = x*exposure
    if os.path.exists(path[:-4] + '_z.exr'): z = read(path[:-4] + '_z.exr')[1]
    if before: x = before(x, z)
    if sky and z is not None: k = gaussian_filter((z > 1e6).astype('f4'), .7)[..., None]; x = x*(1 - k) + x*np.array(sky)*k
    if z is not None:
        hz = np.array(haze, 'f4')*np.ones((h, w, 1), 'f4')
        if warm: yy, xx = np.mgrid[:h, :w]; g = np.exp(-(((xx/w - warm[0])*w/h)**2 + (yy/h - warm[1])**2)/warm[2]**2)[..., None]; hz = hz*(1 - g) + np.array(warm[3], 'f4')*g
        a = np.where(z > 1e6, 0, most*(1 - np.exp(-(np.maximum(z - start, 0)/dist)**power))); a = gaussian_filter(a, .7)[..., None]; x = x*(1 - a) + hz*a
    b = np.minimum(np.maximum(x - over, 0), 12); s = h/1080; x = x + bloom*(blur(b, 6*s)*.9 + blur(b, 28*s)*.8 + blur(b, 110*s)*.9)
    for name, size, color, rays in flares:                  # light in the lens, where the scene says it is
        u, v = json.load(open(path[:-4] + '.json'))[name]; yy, xx = np.mgrid[:h, :w]; dx, dy = (xx - u*w)/h, (yy - (1 - v)*h)/h; r = np.hypot(dx, dy)/size + 1e-4; g = 1.1*np.exp(-(r*5)**2) + .30*np.exp(-(r*1.9)**2) + .10*np.exp(-r*1.6)
        a = np.arctan2(dy, dx); q = np.random.default_rng(7)
        for k in range(rays): t = q.uniform(-np.pi, np.pi); d = np.angle(np.exp(1j*(a - t))); g = g + q.uniform(.2, .8)*np.exp(-(d*r/q.uniform(.010, .026))**2)*np.exp(-r*q.uniform(1.6, 4))*np.clip(r*6, 0, 1)
        if name == 'sun' and z is not None: g = g*(.12 + .88*np.clip((z - 34)/90, 0, 1))      # it stays behind whoever stands in front
        x = x + g[..., None]*np.array(color)
    if vignette: yy, xx = np.mgrid[-1:1:h*1j, -1:1:w*1j]; x = x*(1 - vignette*np.clip((xx**2*.8 + yy**2)*.62, 0, 1)**1.3)[..., None]
    y = filmic(x)**(1/2.2); l = (y @ [.2126, .7152, .0722])[..., None]; y = l + (y - l)*sat; y = (y - .5)*contrast + .5; l = np.clip(l, 0, 1); y = y + np.array(shadows)*(1 - l)**2*1.0; y = y*(1 + (np.array(lights) - 1)*l)
    if sharpen: y = y + sharpen*(y - np.stack([gaussian_filter(y[..., c], 1.1*max(s, .5)) for c in range(3)], -1))
    if grain: g = gaussian_filter(np.random.default_rng(5).normal(size=(h, w)), .55*max(s, .6)); y = y + (g/g.std()*grain*(.35 + 1.3*np.clip(l[..., 0], 0, 1)*(1 - np.clip(l[..., 0], 0, 1))*2))[..., None]    # film grain, strongest in the middle tones
    return np.clip(y, 0, 1)
def save(y, path):
    from PIL import Image; rng = np.random.default_rng(1); Image.fromarray((np.clip(y + (rng.random(y.shape) - .5)/255, 0, 1)*255 + .5).astype('u1')).save(path)
