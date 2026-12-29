"""Colour and files of the second version. python fechar_v2.py <work dir> <1|2> [where]: n<k>.exr (whole) and k<k>.exr (the lower part without the title);
t<k>.exr (only the lower part, with another title) is laid over n<k>.exr"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grade, numpy as np
work, n = sys.argv[1], sys.argv[2]; here = sys.argv[3] if len(sys.argv) > 3 else os.path.dirname(os.path.abspath(__file__))
SAME = dict(sharpen=0, grain=.006, sat=.98, over=1.5)
LOOK = {'1': dict(haze=(.55, .66, .80), dist=1100, exposure=1.4, power=1.2, start=60, sky=(.82, .98, 1.28), bloom=.03, contrast=1.03, vignette=.1, **SAME),
        '2': dict(haze=(.62, .40, .28), dist=300, exposure=1.5, start=24, most=.8, sky=(1.0, .70, .48), bloom=.05, contrast=1.04, vignette=.12, warm=(.5, .60, .30, (1.0, .60, .34)), **SAME)}
name, top = {'1': ('capa1_choque_v2', .56), '2': ('capa2_por_do_sol_v2', .34)}[n]
def lower(y, file):  # the lower part of `file` over the picture
    c = grade.grade(file, **LOOK[n]); h = len(y); m = np.clip((np.arange(h)/h - (1 - top) - .03)/.03, 0, 1)[:, None, None]; return y*(1 - m) + c*m
y = grade.grade(f'{work}/n{n}.exr', **LOOK[n])
if os.path.exists(f'{work}/t{n}.exr'): y = lower(y, f'{work}/t{n}.exr')
grade.save(y, f'{here}/{name}.png')
if os.path.exists(f'{work}/k{n}.exr'): grade.save(lower(y, f'{work}/k{n}.exr'), f'{here}/{name}_sem_titulo.png')
