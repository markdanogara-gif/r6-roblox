# Packs the main menu's background picture into src/shared/MenuPicture.lua as text (a small JPEG in base64),
# which MainMenu decodes when the game starts. Run: python3 tools/menu/background.py picture.jpg
# The picture was rendered from the Umbra Observatory map; Studio refuses scripts over 200,000 characters.
import base64, io, os, sys
from PIL import Image
W, H = 1280, 720
im = Image.open(sys.argv[1]).convert('RGB').resize((W, H), Image.LANCZOS)
for q in range(92, 50, -2):
    b = io.BytesIO(); im.save(b, 'JPEG', quality=q, subsampling=2, optimize=True)
    if len(b.getvalue()) < 140000: break
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../src/shared/MenuPicture.lua')
open(out, 'w', newline='\n').write('-- Made by tools/menu/background.py: the main menu background as text (don\'t edit by hand).\nreturn "%s"\n' % base64.b64encode(b.getvalue()).decode())
print('quality', q, 'bytes', len(b.getvalue()), 'file', os.path.getsize(out))
