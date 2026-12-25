# Packs the main menu's background picture as text (JPEGs in base64), which MainMenu unpacks when the game starts.
#   python3 tools/menu/background.py picture.png     (a 2560x1440 picture, rendered in Blender from the Umbra map)
# Two copies: a small quick one in src/shared/MenuPicture.lua, shown first, and the sharp one in six tiles in
# src/shared/Guns/MenuTiles. The tiles sit under Guns because Rojo already watches that whole folder.
# Studio refuses scripts over 200,000 characters and an editable image can be 1024 wide at most, hence the tiles.
import base64, io, os, sys
from PIL import Image
W, H, COLS, ROWS, LAP = 2560, 1440, 3, 2, 8  # LAP: pixels each tile shares with the next, so no seam shows
SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../src/shared')
im = Image.open(sys.argv[1]).convert('RGB')
if im.size != (W, H): im = im.resize((W, H), Image.LANCZOS)

def jpeg(pic, limit, best=95):
    for q in range(best, 40, -1):
        b = io.BytesIO(); pic.save(b, 'JPEG', quality=q, subsampling=2, optimize=True)
        if len(b.getvalue()) <= limit: return q, base64.b64encode(b.getvalue()).decode()
    raise SystemExit('too detailed to fit')

NOTE = "-- Made by tools/menu/background.py: the main menu background as text (don't edit by hand).\n"
q, text = jpeg(im.resize((960, 540), Image.LANCZOS), 60000)
open(os.path.join(SRC, 'MenuPicture.lua'), 'w', newline='\n').write(NOTE + 'return "%s"\n' % text)
print('quick', q, len(text))
os.makedirs(os.path.join(SRC, 'Guns/MenuTiles'), exist_ok=True)
xs, ys = [round(W * i / COLS / 8) * 8 for i in range(COLS + 1)], [round(H * i / ROWS / 8) * 8 for i in range(ROWS + 1)]
for r in range(ROWS):
    for c in range(COLS):
        x, y, x1, y1 = xs[c], ys[r], min(xs[c + 1] + LAP, W), min(ys[r + 1] + LAP, H)
        q, text = jpeg(im.crop((x, y, x1, y1)), 145000)
        open(os.path.join(SRC, 'Guns/MenuTiles/Tile%d.lua' % (r * COLS + c + 1)), 'w', newline='\n').write(
            NOTE + 'return {x = %d, y = %d, w = %d, h = %d, across = %d, down = %d, jpeg = "%s"}\n' % (x, y, x1 - x, y1 - y, W, H, text))
        print('tile', r * COLS + c + 1, 'quality', q, len(text))
