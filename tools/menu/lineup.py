# Paints the match loading screen's sky and smoke (both made here from noise, no photos) and packs them as text for Lineup.
#   python3 tools/menu/lineup.py [folder for looking at them]
import base64, io, os, sys
import numpy as np
from PIL import Image, ImageFilter
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../src/shared/LineupPicture.lua')
rng = np.random.default_rng(31)

def noise(w, h, cells, wrap=True): # smooth value noise that joins up with itself at the edges
    cx, cy = cells
    g = rng.random((cy, cx))
    x, y = np.arange(w) * cx / w, np.arange(h) * cy / h
    xi, yi = x.astype(int), y.astype(int)
    fx, fy = x - xi, y - yi
    fx, fy = fx * fx * (3 - 2 * fx), (fy * fy * (3 - 2 * fy))[:, None]
    a, b = g[yi % cy][:, xi % cx], g[yi % cy][:, (xi + 1) % cx]
    c, d = g[(yi + 1) % cy][:, xi % cx], g[(yi + 1) % cy][:, (xi + 1) % cx]
    return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy
def cloud(w, h, cells, octaves=6):
    t = sum(noise(w, h, (cells[0] << i, cells[1] << i)) * 0.55 ** i for i in range(octaves))
    return (t - t.min()) / (t.max() - t.min())
def warp(f, dx, dy, amount): # curls it
    h, w = f.shape
    yy, xx = np.mgrid[0:h, 0:w]
    return f[(yy + (dy - .5) * amount).astype(int) % h, (xx + (dx - .5) * amount).astype(int) % w]
def smoke(w, h, cells):
    f = cloud(w, h, cells)
    return warp(f, cloud(w, h, cells, 4), cloud(w, h, cells, 4), w * .28)

W, H = 960, 540
s = smoke(W, H, (3, 2)); fine = smoke(W, H, (5, 3))
yy, xx = np.mgrid[0:H, 0:W]; u, v = xx / W, yy / H
thick = np.clip((s * .72 + fine * .28 - .20) * 1.75, 0, 1) ** 1.15
side = np.clip(.27 + .95 * np.exp(-((u - .82) ** 2 / .10 + (v - .52) ** 2 / .16)) + .26 * np.exp(-((u - .30) ** 2 / .05 + (v - .50) ** 2 / .06)), 0, 1.1) # lit from the right
dark, lit = np.array([20, 25, 37.]), np.array([164, 190, 210.])
pic = dark + (lit - dark) * (thick * side)[..., None] + np.array([12, 17, 27.]) * (1 - v)[..., None]
for x, y, r, k in ((.895, .275, .024, .95), (.985, .39, .026, .55), (.06, .30, .014, .16)): # lamps in the haze
    d = np.hypot((u - x) * W / H, v - y)
    pic += (np.clip((r - d) / .006, 0, 1) * 105 * k + np.exp(-(d / .13) ** 2) * 70 * k)[..., None] * np.array([.86, .98, 1.08])
floor = np.clip((v - .905) / .01, 0, 1)[..., None] # wet concrete that gives a little of the sky back
back = np.flipud(pic)[..., :] * .20 + np.array([17, 17, 21.]) + (cloud(W, H, (40, 6), 3)[..., None] - .5) * 9
pic = pic * (1 - floor) + back * floor
pic *= (1 - .42 * np.clip(np.hypot((u - .55) * 1.25, v - .5) - .35, 0, 1))[..., None]
sky = Image.fromarray(np.clip(pic, 0, 255).astype('uint8'))
SW, SH = 512, 256
puff = np.clip((smoke(SW, SH, (3, 2)) - .34) * 1.5, 0, 1) ** 1.5
edge = np.clip(np.minimum(np.mgrid[0:SH, 0:SW][0], SH - 1 - np.mgrid[0:SH, 0:SW][0]) / 70, 0, 1); puff *= edge * edge * (3 - 2 * edge) # soft top and bottom; left and right join up
puffs = Image.fromarray((puff * 255).astype('uint8')).convert('RGB')
def jpeg(im, q):
    b = io.BytesIO(); im.save(b, 'JPEG', quality=q, subsampling=2); return base64.b64encode(b.getvalue()).decode()
a, b = jpeg(sky, 90), jpeg(puffs, 82)
open(OUT, 'w', newline='\n').write("-- Made by tools/menu/lineup.py: the match loading screen's sky, and smoke whose brightness is how thick it is (don't edit by hand).\n"
    + 'return {\n\tSky = "%s",\n\tSmoke = "%s",\n}\n' % (a, b))
print(len(a), len(b))
if len(sys.argv) > 1: sky.save(sys.argv[1] + '/sky.png'); puffs.save(sys.argv[1] + '/smoke.png')
