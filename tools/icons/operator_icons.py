"""Draws the operators' emblems (all original) and writes them into src/shared/OperatorIcons.lua as small JPEGs.
Run: python3 tools/icons/operator_icons.py   (needs Pillow, and node with Playwright's Chromium for the drawing)"""
import base64, io, json, os, re, subprocess, sys, tempfile
from PIL import Image
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
SIZE = 160
W, K = '#f6f6f3', '#0d1016'
def o(d, w=7, fill=W): return f'<path d="{d}" fill="{fill}" stroke="{K}" stroke-width="{w}" stroke-linejoin="round" paint-order="stroke"/>'
def k(d): return f'<path d="{d}" fill="{K}"/>'
def line(d, w=6, c=W, back=5): return (f'<path d="{d}" fill="none" stroke="{K}" stroke-width="{w+back*2}" stroke-linejoin="round" stroke-linecap="round"/>' if back else '') + f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'
def dot(x, y, r, c=K, s=0): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{c}"' + (f' stroke="{K}" stroke-width="{s}" paint-order="stroke"' if s else '') + '/>'
def sq(c, extra=''): return f'<rect x="26" y="26" width="140" height="140" fill="{c}"/>{extra}'
def frame(c, gone=''): # gone = a piece broken out of it
    return f'<path d="M8 8H184V184H8Z" fill="#9b9d9e"/><path d="M28 28H164V164H28Z" fill="{c}"/>' + (f'<path d="{gone}" fill="#1b222d"/>' if gone else '')
ICONS = {
    # a helmet and goggles over strips of orange tape
    'Recruit': '<g fill="#f08a24"><path d="M20 52 62 46 60 66 24 70Z M18 82 62 78 62 98 26 102Z M22 114 64 112 62 132 16 136Z M130 46 174 54 170 72 130 66Z M130 78 168 84 176 102 130 98Z M130 112 170 116 166 138 130 132Z"/></g>'
        + o('M96 14C58 14 44 42 44 78L50 126C56 152 78 170 96 178C114 170 136 152 142 126L148 78C148 42 134 14 96 14Z', 8, K)
        + f'<path d="M96 20C64 20 51 44 51 72L141 72C141 44 128 20 96 20Z" fill="{K}" stroke="{W}" stroke-width="5"/>'
        + f'<path d="M88 22H104V56H88Z" fill="{W}"/><path d="M60 50C62 38 70 31 78 29" fill="none" stroke="{W}" stroke-width="6" stroke-linecap="round"/>'
        + f'<path d="M52 82H140L136 110C122 118 108 114 96 102C84 114 70 118 56 110Z" fill="{W}"/><path d="M62 88 82 88 70 106 64 104Z" fill="{K}" opacity=".22"/>'
        + f'<path d="M70 132H122M76 145H116" stroke="{W}" stroke-width="5" stroke-linecap="round"/><path d="M56 120 66 150M136 120 126 150" stroke="{W}" stroke-width="4"/>',
    # a skull breathing through one canister, its own smoke rolling up behind
    'Fume': sq('#9d818c', f'<path d="M26 26H92L70 62 26 84Z" fill="{K}"/>')
        + o('M104 70C92 50 108 28 126 34C132 14 166 16 166 40C186 46 184 74 168 78C176 94 160 108 146 100C132 108 108 96 104 70Z', 6, '#cdb9c2')
        + '<path d="M124 52C132 42 146 46 146 58M150 78C160 78 166 70 162 62" fill="none" stroke="#8d717c" stroke-width="6" stroke-linecap="round"/>'
        + o('M84 40C54 40 36 60 38 88C39 102 46 110 54 114L58 132H110L114 114C122 110 129 102 130 88C132 60 114 40 84 40Z', 8)
        + k('M50 86C52 74 66 72 76 82C78 96 70 104 58 102C51 100 49 94 50 86Z M118 86C116 74 102 72 92 82C90 96 98 104 110 102C117 100 119 94 118 86Z M84 98 91 114H77Z')
        + f'<path d="M58 58 72 66 66 48" fill="none" stroke="{K}" stroke-width="4"/>'
        + o('M62 126H106L112 146C104 160 64 160 56 146Z', 6, '#cfd2d2') + dot(84, 146, 19, W, 6) + dot(84, 146, 11) + f'<path d="M76 146H92M84 138V154" stroke="{W}" stroke-width="3"/>',
    # a sealed mask with its speaker crossed out, and the signal cut off on both sides
    'Static': sq('#8b7a96') + f'<path d="M26 166V122L58 166Z M166 26V70L134 26Z" fill="{K}"/>'
        + line('M34 70C24 86 24 108 34 124M158 70C168 86 168 108 158 124', 7) + line('M20 58C6 82 6 112 20 136M172 58C186 82 186 112 172 136', 6)
        + o('M96 28C66 28 52 50 52 82C52 104 58 118 66 126L74 156H118L126 126C134 118 140 104 140 82C140 50 126 28 96 28Z', 8)
        + dot(76, 82, 18) + dot(116, 82, 18) + f'<path d="M68 76 78 70M108 76 118 70" stroke="{W}" stroke-width="5" stroke-linecap="round"/>'
        + dot(96, 128, 22, W, 7) + f'<path d="M84 118H108M82 128H110M84 138H108" stroke="{K}" stroke-width="5" stroke-linecap="round"/>' + line('M80 146 112 110', 6, '#e2483d', 3)
        + f'<path d="M90 34H102V56H90Z" fill="{K}"/>',
    # a winged staff with one snake, and a heartbeat running through it
    'Relay': sq('#3672a8', f'<circle cx="96" cy="100" r="56" fill="none" stroke="#1d4b78" stroke-width="9"/>')
        + line('M14 112H52L60 96 70 128 78 112M114 112 122 92 132 124 138 112H178', 6)
        + o('M90 50C70 26 42 24 12 32C22 40 32 44 42 45C34 48 34 50 30 51C40 60 50 62 58 61C54 65 54 66 52 68C64 76 82 72 90 64Z')
        + o('M102 50C122 26 150 24 180 32C170 40 160 44 150 45C158 48 158 50 162 51C152 60 142 62 134 61C138 65 138 66 140 68C128 76 110 72 102 64Z')
        + o('M91 40H101V176L96 186 91 176Z', 7) + dot(96, 30, 12, W, 7)
        + line('M112 78C124 92 74 96 80 112C86 124 116 124 108 140C104 150 90 150 86 160', 9) + o('M112 68 126 76 118 88 104 82Z', 5) + dot(116, 77, 2.6),
    # a bolt clamped in a jump lead, striking off a live edge
    'Dynamo': sq('#f3b91f') + f'<path d="M26 166V128L42 144 48 118 62 146 72 130 82 154 96 140 104 166Z" fill="{K}"/>'
        + o('M122 10 70 88H98L62 172 146 74H114L160 10Z', 8)
        + f'<path d="M42 58H64" stroke="{K}" stroke-width="7" stroke-linecap="round"/>'
        + line('M146 74 166 88M150 104 172 112M58 100 34 92', 5, W, 4),
    # The attackers: a grey frame round a flat colour, one white shape with a heavy black edge that breaks out of it.
    # a squat tracked drone with one crosshair eye, sending from a bent aerial
    'Titch': frame('#2f6f93')
        + line('M118 58 134 26', 6, W, 5) + dot(134, 24, 6, W, 8)
        + line('M148 10C158 16 160 28 154 38M160 -2C176 8 180 30 168 48', 7, W, 5)
        + o('M10 88H46V160H10Z M146 88H182V160H146Z', 12)
        + k('M10 104H46V111H10Z M10 121H46V128H10Z M10 138H46V145H10Z M146 104H182V111H146Z M146 121H182V128H146Z M146 138H182V145H146Z')
        + o('M58 58H134L152 88 144 142 122 156H70L48 142 40 88Z', 12)
        + dot(96, 104, 32) + dot(96, 104, 23, W) + dot(96, 104, 15) + f'<path d="M96 68V90M96 118V140M60 104H82M110 104H132" stroke="{K}" stroke-width="7"/>'
        + dot(96, 104, 6, '#e2483d'),
    # a riot shield with the flash going off at its top corner
    'Flare': frame('#f3b233')
        + o('M46 40C66 44 92 44 112 38L128 48V122C128 146 108 162 87 176C66 162 46 146 46 122Z', 13)
        + k('M58 58H116V80H58Z') + f'<path d="M64 64H84L78 74H64Z" fill="{W}"/>'
        + k('M60 96H114V103H60Z') + f'<path d="M62 122 87 146 112 122" fill="none" stroke="{K}" stroke-width="7"/>'
        + o('M136 6 142 34 168 16 158 44 190 50 162 64 182 90 150 80 140 110 128 80 100 88 118 62 92 42 124 40Z', 12),
    # a flame coming through the hole it has cut in a riveted plate
    'Kiln': frame('#c8452a')
        + k('M10 112H56L64 126 52 138 62 150 54 182H10Z M182 112H136L128 126 140 138 130 150 138 182H182Z')
        + ''.join(dot(x, y, 5, W) for x in (24, 168) for y in (126, 168)) + f'<path d="M36 126V168M156 126V168" stroke="{W}" stroke-width="4"/>'
        + o('M104 2C108 36 146 54 146 104C146 140 124 162 96 182C68 162 46 140 46 104C46 82 58 68 62 48C70 56 76 64 78 76C90 58 90 30 104 2Z', 13)
        + k('M98 76C102 98 122 106 122 130C122 146 110 156 96 164C82 156 70 146 70 130C70 114 80 108 82 94C88 98 92 104 93 110C98 100 99 88 98 76Z')
        + f'<path d="M97 122C100 132 108 136 107 144C106 150 100 153 96 156C91 153 85 149 86 142C87 134 95 131 97 122Z" fill="{W}"/>',
    # a falcon in a dive, its body a launcher round
    'Kestrel': frame('#d3622c', 'M182 104 160 126 172 138 150 150 144 172 122 162 110 184H184V104Z')
        + o('M96 76C76 46 46 22 6 8C10 26 20 38 34 46C26 48 22 48 16 48C24 64 38 72 54 74C48 78 44 80 38 80C48 94 66 98 82 92Z', 12)
        + o('M80 92C98 76 122 52 120 8C136 20 144 34 146 50C150 44 152 40 154 34C164 52 160 70 150 84C156 82 160 80 164 76C162 94 146 108 122 112Z', 12)
        + o('M70 70 98 70 146 116C160 130 170 152 178 180C150 172 128 162 114 148L68 100Z', 12)
        + k('M84 100 104 80 111 87 91 107Z M97 113 117 93 121 97 101 117Z') + k('M124 118 142 124 134 134Z M152 152 178 180 144 164Z'),
    # a sledge coming straight down, and the rock splitting under it
    'Crag': frame('#7d5f6c')
        + k('M10 182V138L34 128 58 140 78 134 96 148 114 134 136 142 160 126 182 140V182Z')
        + f'<path d="M96 148 88 162 102 170 94 184M58 140 50 160 60 182M136 142 146 162 134 182" fill="none" stroke="{W}" stroke-width="6" stroke-linejoin="round"/>'
        + o('M84 -4H108V72H84Z', 12) + k('M84 14H108V21H84Z M84 30H108V37H84Z')
        + o('M42 66 54 58H138L150 66V110L138 120 54 120 42 110Z', 13) + k('M62 58H69V120H62Z M123 58H130V120H123Z') + k('M80 74H112V81H80Z')
        + o('M22 116 8 88 38 104Z M170 116 184 88 154 104Z M34 74 16 52 36 58Z M158 74 176 52 156 58Z', 8),
    # 31 December's second eight. Attackers on the grey frame, defenders on a plain square, like the others.
    # a horseshoe magnet with a snapped bolt of current between its feet
    'Ferrous': frame('#5b7f3a')
        + o('M40 168V92C40 54 64 30 96 30C128 30 152 54 152 92V168H118V94C118 76 110 66 96 66C82 66 74 76 74 94V168Z', 13)
        + k('M40 134H74V146H40Z M118 134H152V146H118Z') + o('M102 84 78 126H94L84 164 116 116H100Z', 9, '#ffd84a'),
    # three hills of fog with a lantern standing in them
    'Morrow': frame('#4d6f8f')
        + o('M84 22H108V34H118L126 100H66L74 34H84Z', 12) + f'<path d="M84 46H108L114 90H78Z" fill="#ffb648"/>'
        + o('M4 134C24 108 52 112 62 126C76 104 112 104 126 126C140 112 172 110 188 134V152H4Z', 12) + o('M20 162H172V178H20Z', 10),
    # a tern's head and beak struck like a tuning fork, rings coming off it
    'Tern': frame('#1f8f86')
        + line('M150 40C168 60 168 92 150 112M170 24C198 56 198 96 170 128', 8, W, 5)
        + o('M30 60C44 30 90 26 108 54L142 74 108 86C104 112 84 126 62 126L46 176 30 150C20 122 18 88 30 60Z', 13)
        + k('M28 62C46 34 88 34 104 56L70 66Z') + dot(78, 76, 6),
    # a pick through a split block
    'Quarry': frame('#b5762e')
        + o('M14 92H88L78 116 92 134 80 182H14Z M178 92H108L98 116 112 134 100 182H178Z', 11)
        + k('M28 112H58V120H28Z M126 146H160V154H126Z')
        + o('M20 54C62 6 130 6 172 54C136 40 116 36 108 38V104H84V38C76 36 56 40 20 54Z', 12),
    # a small bird on an open ear trumpet
    'Wren': sq('#b08a3e')
        + o('M24 170 88 108 150 170Z', 11) + k('M58 164 88 134 116 164Z')
        + o('M52 86C52 56 76 38 102 42C108 30 126 28 136 38L156 46 138 56C138 84 118 106 88 106L40 118 60 98C54 96 52 92 52 86Z', 13) + dot(122, 48, 5) + k('M70 82C82 92 100 90 110 76C102 72 86 72 70 82Z'),
    # a bell caught in bramble
    'Bracken': sq('#5d7f47')
        + line('M10 150C50 170 60 120 96 142C132 164 146 118 184 138', 9, W, 6)
        + o('M96 26C104 26 108 32 108 40C130 48 136 70 138 100L150 118H42L54 100C56 70 62 48 84 40C84 32 88 26 96 26Z', 13) + dot(96, 128, 11, W, 10)
        + k('M70 88H122V96H70Z') + o('M30 158 24 132 44 148Z M158 134 170 112 176 138Z', 7),
    # an eye with a burst for a pupil
    'Cobalt': sq('#3b5cb2')
        + o('M8 98C40 50 152 50 184 98C152 146 40 146 8 98Z', 13) + dot(96, 98, 36)
        + f'<path d="M96 58 104 84 128 72 116 96 138 104 112 110 118 136 96 120 74 136 80 110 54 104 76 96 64 72 88 84Z" fill="#9fc0ff"/>',
    # two plates, the front one dented
    'Holt': sq('#8d4a3c')
        + o('M70 22H150L166 40V120L118 150 70 120Z', 11, '#b9bdbf') + o('M34 46H122L138 64V146L86 180 34 146Z', 13)
        + k('M50 66H118V74H50Z') + f'<path d="M66 104 84 118 78 134 98 146" fill="none" stroke="{K}" stroke-width="8"/>' + dot(48, 142, 5) + dot(122, 142, 5),
}
def main():
    tmp = tempfile.mkdtemp()
    html = {}
    for name, art in ICONS.items():
        html[name] = f'<svg xmlns="http://www.w3.org/2000/svg" width="{SIZE}" height="{SIZE}" viewBox="0 0 192 192"><rect width="192" height="192" fill="#1b222d"/>{art}</svg>'
    json.dump(html, open(tmp + '/i.json', 'w'))
    js = f"""const {{chromium}}=require('playwright');const fs=require('fs');(async()=>{{const b=await chromium.launch();const p=await b.newPage({{viewport:{{width:{SIZE},height:{SIZE}}}}});
const d=JSON.parse(fs.readFileSync('{tmp}/i.json'));for(const k in d){{await p.setContent('<body style="margin:0">'+d[k]);await p.screenshot({{path:'{tmp}/'+k+'.png'}})}}await b.close()}})()"""
    open(tmp + '/r.js', 'w').write(js); subprocess.run(['node', tmp + '/r.js'], check=True)
    out = []
    sheet = Image.new('RGB', (SIZE * 5, SIZE * 4))
    for i, name in enumerate(ICONS):
        im = Image.open(f'{tmp}/{name}.png').convert('RGB'); sheet.paste(im, (SIZE * (i % 5), SIZE * (i // 5)))
        f = io.BytesIO(); im.save(f, 'JPEG', quality=88, subsampling=0, optimize=False, progressive=False)
        out.append(f'\t{name} = "{base64.b64encode(f.getvalue()).decode()}",')
    path = ROOT + '/src/shared/OperatorIcons.lua'
    text = open(path, encoding='utf-8').read()
    text = re.sub(r'(-- PICTURES\n).*?(-- END)', lambda m: m.group(1) + 'local ART = {\n' + '\n'.join(out) + '\n}\n' + m.group(2), text, flags=re.S)
    open(path, 'w', encoding='utf-8').write(text)
    if len(sys.argv) > 1: sheet.resize((SIZE * 10, SIZE * 8)).save(sys.argv[1])
if __name__ == '__main__': main()
