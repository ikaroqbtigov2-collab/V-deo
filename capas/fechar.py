"""Colour, title and files. python fechar.py <work dir> <1|2>: <work>/c1.exr or c2.exr and the letters -> capas/capa*.png"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grade, numpy as np
from PIL import Image, ImageFilter
work, n = sys.argv[1], sys.argv[2]; here = sys.argv[3] if len(sys.argv) > 3 else os.path.dirname(os.path.abspath(__file__))
LOOK = {'1': dict(haze=(.5, .7, 1.0), dist=900, exposure=1.25, power=1.3, start=45, sky=(.62, .92, 1.45), flares=[('hit', .36, (1.0, .76, .5), 22), ('burn', .15, (1.5, .55, .28), 8)]),
        '2': dict(haze=(.62, .30, .16), dist=260, exposure=1.2, contrast=1.1, start=22, most=.9, warm=(.5, .62, .45, (1.5, .78, .38)), shadows=(0, .006, .02), flares=[('eyes', .12, (1.3, .16, .06), 0), ('sun', .9, (.5, .28, .12), 0)])}
y = grade.grade(f'{work}/c{n}.exr', **LOOK[n]); h, w = y.shape[:2]; name = {'1': 'capa1_choque', '2': 'capa2_por_do_sol'}[n]; grade.save(y, f'{here}/{name}_sem_titulo.png')
t = Image.open(f"{work}/t_{'stack' if n == '1' else 'line'}.png"); t = t.crop(t.getbbox()); k = int(w*(.315 if n == '1' else .62)); t = t.resize((k, int(t.height*k/t.width)), Image.LANCZOS); at = ((w - k)//2, h - t.height - int(h*.026))
dark = Image.new('L', (w, h)); dark.paste(t.split()[3], (at[0], at[1] + int(h*.006))); d = np.asarray(dark.filter(ImageFilter.GaussianBlur(h*.022)), 'f4')/255; y = y*(1 - .62*np.clip(d*1.25, 0, 1))[..., None]
im = Image.fromarray((np.clip(y, 0, 1)*255 + .5).astype('u1')); im.paste(t, at, t); im.save(f'{here}/{name}.png')
