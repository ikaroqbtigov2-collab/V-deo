"""Web-Man's shirt without the shop's mark under the torso (its creator allows that in the game, 29/12). That face is one flat
blue, so the mark is painted over with the blue of the same face; nothing else in the picture changes. Works at any size of the
585 x 559 template: give it the creator's own file and the result is as sharp as that.
  python3 tools/web_shirt.py <shirt.png> <out.png> [size of the upload: 585]"""
import sys
import numpy as np
from PIL import Image

src, out = sys.argv[1:3]
im = Image.open(src).convert('RGBA'); a = np.array(im); k = im.width / 585
x0, y0, x1, y1 = (round(v * k) for v in (231, 204, 361, 270)); rim = max(2, round(4 * k))
face = a[y0 + rim:y1 - rim, x0 + rim:x1 - rim]
blue = np.median(face.reshape(-1, 4), 0).astype(np.uint8); mark = np.abs(face.astype(int) - blue).max(-1) > 0
ys, xs = np.where(mark)
assert ys.min() > 0 and xs.min() > 0 and ys.max() < mark.shape[0] - 1 and xs.max() < mark.shape[1] - 1, 'the mark touches the edge of the face'
face[:] = blue
im = Image.fromarray(a)
if len(sys.argv) > 3 and im.width != 585:
    im = im.resize((585, 559), Image.LANCZOS)
im.save(out, optimize=True)
print(f'{im.size}, blue {blue[:3].tolist()}, {mark.sum()} pixels painted')
