"""Logo drafts only: nothing here is used by the app. Run: python build.py
Each mark is a few named parts on a 256 canvas, so the pictures and the
animations come from the same shapes."""
from pathlib import Path

HERE = Path(__file__).parent

CONCEPTS = {
    'a': dict(
        name='Standing A',
        tile='#1257B8',
        # An open book stood on its edges is an A; the ribbon is its crossbar.
        parts=[
            ('left', 'M124 40V122L52 216V134Z', '#FFFFFF'),
            ('right', 'M132 40L204 134V216L132 122Z', '#FFFFFF'),
            ('ribbon', 'M99 168H157L177 194H79Z', '#FFC533'),
        ],
    ),
    'b': dict(
        name='Bahi',
        tile='#A8232B',
        # The shop's own bahi-khata: a long ledger tied with its cord.
        parts=[
            ('book', 'M64 36H192A12 12 0 0 1 204 48V57L110 128L204 199V208'
                     'A12 12 0 0 1 192 220H64A12 12 0 0 1 52 208V48'
                     'A12 12 0 0 1 64 36ZM76 36V220H88V36Z', '#FFF3DC'),
            ('flap', 'M204 73V183L131 128Z', '#F2B01E'),
            ('knot', 'M136 106A22 22 0 1 1 135.9 106Z', '#F2B01E'),
            ('eye', 'M136 119A9 9 0 1 1 135.9 119Z', '#A8232B'),
        ],
    ),
    'c': dict(
        name='Ribbon Rupee',
        tile='#0F3D6E',
        # A rupee sign whose leg is the book's ribbon, forked tail and all.
        parts=[
            ('bar1', 'M68 36H196V60H68Z', '#FFFFFF'),
            ('bar2', 'M68 80H196V104H68Z', '#FFFFFF'),
            ('bowl', 'M68 36H108C142 36 164 58 164 92S142 148 108 148H68V124'
                     'H108C128 124 140 112 140 92S128 60 108 60H68Z', '#FFFFFF'),
            ('leg', 'M68 148H108L176 216L151 214L146 238L68 160Z', '#FFC533'),
        ],
    ),
}


def paths(parts, mono=None, css=False):
    out = []
    for part, d, colour in parts:
        fill = mono or colour
        # In one colour the eye of the knot is a hole.
        if mono and part == 'eye':
            fill = '#FFFFFF'
        cls = f' class="part {part}"' if css else ''
        if part == 'knot':
            gap = mono and '#FFFFFF' or '#A8232B'
            cls += f' stroke="{gap}" stroke-width="12" paint-order="stroke"'
        out.append(f'<path{cls} fill="{fill}" fill-rule="evenodd" d="{d}"/>')
    return ''.join(out)


def svg(body, title):
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" '
            f'width="256" height="256"><title>{title}</title>{body}</svg>\n')


for key, c in CONCEPTS.items():
    (HERE / f'{key}-black.svg').write_text(
        svg(paths(c['parts'], mono='#000000'), c['name']), encoding='utf-8')
    # The app icon: the mark inside Android's safe middle part.
    tile = (f'<rect width="256" height="256" rx="58" fill="{c["tile"]}"/>'
            '<g transform="translate(128 128) scale(.74) translate(-128 -132)">'
            f'{paths(c["parts"])}</g>')
    (HERE / f'{key}-icon.svg').write_text(svg(tile, c['name']), encoding='utf-8')


# The animations: three ways of moving for each mark, about 1.8 s like the
# present intro. "Open" and "Drop" move the parts; "Draw" traces them.
# part: (move from, pivot x, pivot y, start ms, length ms)
OPEN = {
    'a': {'left': ('scaleX(0)', 128, 128, 150, 650), 'right': ('scaleX(0)', 128, 128, 150, 650),
          'ribbon': ('scaleX(0)', 128, 181, 750, 400)},
    'b': {'book': ('translateY(34px) scale(.9)', 128, 128, 0, 550), 'flap': ('scaleX(0)', 204, 128, 500, 500),
          'knot': ('scale(0)', 136, 128, 950, 350), 'eye': ('scale(0)', 136, 128, 1050, 300)},
    'c': {'bar1': ('scaleX(0)', 68, 48, 100, 400), 'bar2': ('scaleX(0)', 68, 92, 300, 400),
          'bowl': ('scale(0)', 68, 48, 500, 450), 'leg': ('scale(0)', 68, 148, 900, 450)},
}
DROP = {
    'a': {'left': ('translate(-90px,-120px) rotate(-30deg)', 88, 128, 0, 700),
          'right': ('translate(90px,-120px) rotate(30deg)', 168, 128, 180, 700),
          'ribbon': ('translateY(90px)', 128, 181, 700, 500)},
    'b': {'book': ('translateY(-230px) rotate(-8deg)', 128, 220, 0, 650), 'flap': ('translateX(80px)', 204, 128, 560, 450),
          'knot': ('translateY(-150px)', 136, 128, 850, 450), 'eye': ('translateY(-150px)', 136, 128, 850, 450)},
    'c': {'bar1': ('translateX(-200px)', 128, 48, 0, 500), 'bar2': ('translateX(200px)', 128, 92, 200, 500),
          'bowl': ('translateY(-190px)', 110, 92, 400, 550), 'leg': ('translateY(-90px) scaleY(.2)', 68, 148, 850, 550)},
}
MOTIONS = [('open', '1 · Opens up'), ('drop', '2 · Drops into place'), ('draw', '3 · Drawn by hand')]


def tile_art(key, motion):
    c = CONCEPTS[key]
    if motion == 'draw':
        lines, fills = [], []
        for i, (part, d, colour) in enumerate(c['parts']):
            line = c['tile'] if part == 'eye' else colour
            lines.append(f'<path class="trace" pathLength="1" stroke="{line}" d="{d}" style="--d:{i * 220}ms"/>')
        body = (f'<g class="filled">{paths(c["parts"])}</g>' + ''.join(lines))
    else:
        moves = OPEN if motion == 'open' else DROP
        body = paths(c['parts'], css=True)
        for part, (start, x, y, delay, length) in moves[key].items():
            body = body.replace(
                f'class="part {part}"',
                f'class="part {part}" style="--from:{start};transform-origin:{x}px {y}px;--d:{delay}ms;--l:{length}ms"')
    return f'<svg viewBox="0 0 256 256" aria-hidden="true">{body}</svg>'


def animations():
    import base64
    font = base64.b64encode(next((HERE.parent / 'assets' / 'fonts').glob('*Jakarta*.ttf')).read_bytes()).decode()
    rows = []
    for key, c in CONCEPTS.items():
        tiles = ''.join(
            f'<figure><button class="screen {motion}" style="background:{c["tile"]}" '
            f'aria-label="Replay {c["name"]}, {label}">{tile_art(key, motion)}'
            '<span class="n1">Abul Hasan\'s</span><span class="n2">Cash Book</span></button>'
            f'<figcaption>{key.upper()}{label}</figcaption></figure>'
            for motion, label in MOTIONS)
        rows.append(f'<section><h2><img src="data:image/svg+xml;base64,'
                    f'{base64.b64encode((HERE / (key + "-icon.svg")).read_bytes()).decode()}" alt="">'
                    f'{key.upper()} · {c["name"]}</h2><div class="row">{tiles}</div></section>')
    css = '''
@font-face{font-family:J;src:url(data:font/ttf;base64,FONT)}
body{margin:0;padding:16px;background:#eee;color:#1b1e1d;font-family:J,sans-serif}
h1{margin:0;font-size:20px}p{margin:6px 0 12px}
h2{display:flex;align-items:center;gap:10px;font-size:17px;margin:18px 0 8px}h2 img{width:52px;height:52px}
.all{font:700 15px J,sans-serif;padding:11px 18px;border:0;border-radius:8px;background:#1b1e1d;color:#fff}
.row{display:grid;grid-template-columns:repeat(3,1fr);gap:10px}figure{margin:0}
figcaption{font-size:13px;font-weight:700;margin-top:5px}
.screen{display:flex;flex-direction:column;align-items:center;justify-content:center;width:100%;aspect-ratio:3/4;
 border:0;border-radius:14px;overflow:hidden;color:#fff;cursor:pointer;padding:0;font-family:J,sans-serif}
.screen svg{width:68%;overflow:visible}
.n1,.n2{opacity:0;animation:rise .4s ease forwards}.n1{font-size:clamp(10px,2.1vw,17px);font-weight:600;animation-delay:1.2s}
.n2{font-size:clamp(15px,3.4vw,28px);font-weight:800;animation-delay:1.35s}
@keyframes rise{from{opacity:0;transform:translateY(8px)}to{opacity:1;transform:none}}
.open .part{animation:move var(--l) cubic-bezier(.2,.8,.2,1) var(--d) both}
.drop .part{animation:move var(--l) cubic-bezier(.3,1.35,.5,1) var(--d) both}
@keyframes move{0%{transform:var(--from);opacity:0}12%{opacity:1}100%{transform:none;opacity:1}}
.trace{fill:none;stroke-width:3;stroke-linejoin:round;stroke-dasharray:1 1;
 animation:trace .6s ease-in-out var(--d) both,gone .3s ease 1.35s forwards}
@keyframes trace{from{stroke-dashoffset:1;opacity:0}5%{opacity:1}to{stroke-dashoffset:0;opacity:1}}
@keyframes gone{to{opacity:0}}
.filled{opacity:0;animation:fill .45s ease 1.1s forwards}@keyframes fill{to{opacity:1}}
'''.replace('FONT', font)
    script = '''
function replay(el){el.replaceWith(copy(el))}
function copy(el){const c=el.cloneNode(true);c.onclick=()=>replay(c);return c}
document.querySelectorAll('.screen').forEach(s=>s.onclick=()=>replay(s));
document.querySelector('.all').onclick=()=>document.querySelectorAll('.screen').forEach(replay);
const t=new URLSearchParams(location.search).get('t');
if(t!==null)document.getAnimations().forEach(a=>{a.pause();a.currentTime=+t});
'''
    (HERE / 'logo-animations.html').write_text(
        '<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">'
        f'<title>Cash Book Logos</title><style>{css}</style><h1>Cash Book: new logo drafts</h1>'
        '<p>Tap any picture to play it again. Nothing here is in the app yet.</p>'
        f'<button class="all">Play all again</button>{"".join(rows)}<script>{script}</script>', encoding='utf-8')


animations()
