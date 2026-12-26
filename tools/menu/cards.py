# Packs the pictures on the main menu's gamemode cards as text (JPEGs in base64) into src/shared/Guns/MenuCards.lua.
#   python3 tools/menu/cards.py      (reads card-bomb.jpg, card-testing.jpg and card-custom.jpg, next to this file)
# Studio refuses scripts over 200,000 characters, so all three together stay under that; at most 1024 pixels wide each.
import base64, io, os
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__))
out = ["-- Made by tools/menu/cards.py: the pictures on the main menu's gamemode cards as text (don't edit by hand).", 'return {']
for key, name in (('Bomb', 'card-bomb.jpg'), ('Testing', 'card-testing.jpg'), ('Custom', 'card-custom.jpg')):
    im = Image.open(os.path.join(HERE, name)).convert('RGB')
    if im.width > 1024: im = im.resize((1024, round(im.height * 1024 / im.width)), Image.LANCZOS)
    for q in range(95, 40, -1):
        b = io.BytesIO(); im.save(b, 'JPEG', quality=q, subsampling=2, optimize=True)
        text = base64.b64encode(b.getvalue()).decode()
        if len(text) <= 62000: break
    print(key, im.size, 'quality', q, len(text))
    out.append('\t%s = "%s",' % (key, text))
open(os.path.join(HERE, '../../src/shared/Guns/MenuCards.lua'), 'w', newline='\n').write('\n'.join(out + ['}', '']))
