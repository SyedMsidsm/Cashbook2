"""Preview only: his name first, then logo B drawn as in animation B3, on the
app's own blue. The user's pick: N2's gold line with N1's letters.
Run: python name_intro.py"""
import base64

from build import CONCEPTS, HERE, tile_art

BLUE, RED = '#2196F3', CONCEPTS['b']['tile']
GOLD = '#FFC107'


def name_html():
    """The letters arrive one by one while the gold line is written under them."""
    letters = "Abul Hassan's"
    second_s = letters.index('ss') + 1
    out = ''.join(
        f'<i class="{"second-s" if i == second_s else ""}" style="--i:{i}">'
        f'{"&nbsp;" if ch == " " else ch}</i>' for i, ch in enumerate(letters))
    return f'<span class="word">{out}<b class="rule"></b></span>'


# The logo is B3, started after the name: every trace waits this much longer.
START = 1250


def logo():
    art = tile_art('b', 'draw').replace(RED, BLUE)
    for i in range(len(CONCEPTS['b']['parts'])):
        art = art.replace(f'style="--d:{i * 220}ms"', f'style="--d:{START + i * 220}ms"')
    return art


font = base64.b64encode((HERE.parent / 'assets' / 'fonts' / 'PlusJakartaSans.ttf').read_bytes()).decode()
icon = (HERE / 'b-icon.svg').read_text(encoding='utf-8').replace(RED, BLUE)
(HERE / 'b-blue-icon.svg').write_text(icon, encoding='utf-8')
icon64 = base64.b64encode(icon.encode()).decode()
tiles = (f'<figure><button class="screen" aria-label="Replay the opening">{logo()}'
         f'<span class="who">{name_html()}</span><span class="app">Cash Book</span></button>'
         '<figcaption>The opening</figcaption></figure>'
         f'<figure class="icons"><img src="data:image/svg+xml;base64,{icon64}" alt="App icon, large">'
         f'<img class="small" src="data:image/svg+xml;base64,{icon64}" alt="App icon, home screen size">'
         '<figcaption>The app icon, large and at home-screen size</figcaption></figure>')

css = '''
@font-face{font-family:J;src:url(data:font/ttf;base64,FONT);font-weight:200 800}
body{margin:0;padding:16px;background:#eee;color:#1b1e1d;font-family:J,sans-serif}
h1{margin:0;font-size:20px}p{margin:6px 0 12px;font-size:14px}
.bar{display:flex;gap:8px;flex-wrap:wrap;margin-bottom:14px}
.bar button{font:700 14px J,sans-serif;padding:11px 16px;border:0;border-radius:8px;background:#1b1e1d;color:#fff;cursor:pointer}
.row{display:flex;flex-wrap:wrap;gap:20px;align-items:flex-start}figure{width:min(320px,100%)}
.icons img{display:block;width:200px;margin-bottom:14px}.icons img.small{width:56px}
figure{margin:0;max-width:340px}figcaption{font-size:13px;font-weight:700;margin-top:6px}
.screen{container-type:inline-size;position:relative;display:block;width:100%;aspect-ratio:9/16;border:0;padding:0;
 border-radius:18px;overflow:hidden;background:TILE;color:#fff;font-family:J,sans-serif;cursor:pointer}
.screen svg{position:absolute;left:18%;top:22%;width:64%}
.who,.app{position:absolute;left:0;width:100%;text-align:center;white-space:nowrap}
.who{top:64%;font-size:9cqw;font-weight:700;animation:settle .55s cubic-bezier(.6,0,.2,1) 1.2s both}
@keyframes settle{from{transform:translateY(-27cqw) scale(1.3)}to{transform:none}}
.app{top:72%;font-size:13.5cqw;font-weight:800;opacity:0;animation:rise .45s ease 2.5s forwards}
@keyframes rise{from{opacity:0;transform:translateY(3cqw)}to{opacity:1;transform:none}}
.word{position:relative;display:inline-block}.who i{font-style:normal;display:inline-block}
.who i{animation:letter .42s cubic-bezier(.2,1.5,.4,1) calc(var(--i)*55ms + .1s) both}
@keyframes letter{from{opacity:0;transform:translateY(7cqw) scale(.6)}to{opacity:1;transform:none}}
.rule{position:absolute;left:0;right:0;bottom:-1.2cqw;height:1.1cqw;border-radius:1cqw;background:GOLD;
 transform-origin:left;animation:rule .95s cubic-bezier(.45,0,.35,1) .2s both}
@keyframes rule{from{transform:scaleX(0)}to{transform:scaleX(1)}}
.trace{fill:none;stroke-width:3;stroke-linejoin:round;stroke-dasharray:1 1;
 animation:trace .6s ease-in-out var(--d) both,gone .3s ease 2.6s forwards}
@keyframes trace{from{stroke-dashoffset:1;opacity:0}5%{opacity:1}to{stroke-dashoffset:0;opacity:1}}
@keyframes gone{to{opacity:0}}
.filled{opacity:0;animation:fill .45s ease 2.35s forwards}@keyframes fill{to{opacity:1}}
body.hasan .second-s{display:none}
'''.replace('FONT', font).replace('TILE', BLUE).replace('GOLD', GOLD)
css += '@media(prefers-reduced-motion:reduce){*{animation-duration:1ms!important;animation-delay:0ms!important}}'

script = '''
function replay(el){const c=el.cloneNode(true);c.onclick=()=>replay(c);el.replaceWith(c)}
const all=()=>document.querySelectorAll('.screen').forEach(replay);
document.querySelectorAll('.screen').forEach(s=>s.onclick=()=>replay(s));
document.querySelector('#all').onclick=all;
document.querySelector('#spell').onclick=e=>{const h=document.body.classList.toggle('hasan');
 e.target.textContent=h?'Spelling: Hasan (tap for Hassan)':'Spelling: Hassan (tap for Hasan)';all()};
const t=new URLSearchParams(location.search).get('t');
if(t!==null)document.getAnimations().forEach(a=>{a.pause();a.currentTime=+t});
'''

(HERE / 'name-intro.html').write_text(
    '<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">'
    f'<title>Name First Intro</title><style>{css}</style><h1>Your pick: his name, then the Bahi, in blue</h1>'
    '<p>About 3 seconds. Tap the opening to play it again. Nothing here is in the app yet.</p>'
    '<div class="bar"><button id="all">Play again</button>'
    '<button id="spell">Spelling: Hassan (tap for Hasan)</button></div>'
    f'<div class="row">{tiles}</div><script>{script}</script>', encoding='utf-8')
