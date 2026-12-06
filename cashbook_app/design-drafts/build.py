"""Design drafts only: widgets and notifications. Nothing here is used by the
app. Run: python build.py   (makes widgets-notifications.html)

All names and amounts are made-up samples."""
import base64
from pathlib import Path

HERE = Path(__file__).parent
APP = HERE.parent

# Small line icons (24 x 24), drawn here so the page needs nothing else.
ICONS = {
    'plus': 'M12 5v14M5 12h14', 'minus': 'M5 12h14',
    'search': 'M11 4a7 7 0 1 1 0 14 7 7 0 0 1 0-14zM16 16l4 4',
    'swap': 'M4 8h14l-3-3M20 16H6l3 3',
    'calendar': 'M4 6h16v14H4zM4 10h16M8 3v5M16 3v5',
    'cash': 'M3 6h18v12H3zM12 9a3 3 0 1 1 0 6 3 3 0 0 1 0-6zM6 9v.1M18 15v.1',
    'cloud': 'M7 18a4 4 0 0 1-.5-8A6 6 0 0 1 18 11a3.500 3.500 0 0 1-.5 7zM12 15V10l-2.5 2.5M12 10l2.5 2.5',
    'bin': 'M5 7h14M9 7V4h6v3M7 7l1 13h8l1-13',
    'repeat': 'M5 11V9a3 3 0 0 1 3-3h11l-3-3M19 13v2a3 3 0 0 1-3 3H5l3 3',
    'file': 'M6 3h8l4 4v14H6zM14 3v4h4M9 13h6M9 17h6',
    'bell': 'M6 17v-6a6 6 0 0 1 12 0v6l2 2H4zM10 21h4',
    'wallet': 'M4 6h14v3h2v10H4zM15 14h.1',
    'update': 'M12 4v11M7.5 10.500 12 15l4.500-4.500M5 20h14',
    'warn': 'M12 4 2.500 20h19zM12 10v4M12 17v.1',
    'check': 'M5 13l4 4L19 7',
    'tag': 'M4 4h8l8 8-8 8-8-8zM8.500 8.500v.1',
    'list': 'M9 7h11M9 12h11M9 17h11M4 7h.1M4 12h.1M4 17h.1',
    'lock': 'M6 11h12v9H6zM9 11V8a3 3 0 0 1 6 0v3',
}


def icon(name, size=20):
    return (f'<svg class="ic" width="{size}" height="{size}" viewBox="0 0 24 24" aria-hidden="true">'
            f'<path d="{ICONS[name]}"/></svg>')


def money(text, kind=''):
    """An amount that the "Show amounts" switch hides. kind: in, out or ''."""
    sign = {'in': '+', 'out': '−'}.get(kind, '')
    return (f'<span class="money {kind}"><span class="real">{sign}{text}</span>'
            f'<span class="hide" aria-label="Amount hidden">{sign}₹ ••••</span></span>')


def btn(label, name, kind='', wide=False):
    return f'<span class="btn {kind}{" grow" if wide else ""}">{icon(name, 18)}<b>{label}</b></span>'


def count(text):
    """A count of notes: hidden with the amounts, or it gives the total away."""
    return f'<span class="money"><span class="real">{text}</span><span class="hide">••</span></span>'


def head(title, name='wallet', right=''):
    return f'<div class="wh">{icon(name, 16)}<b>{title}</b><em>{right}</em></div>'


def widget(code, label, size, body, bare=False):
    return (f'<figure class="s{size.replace("×", "x")}"><div class="widget{" bare" if bare else ""}">{body}</div>'
            f'<figcaption><b>{code}</b> {label} <small>{size}</small></figcaption></figure>')


def line(left, right, sub=''):
    small = f'<small>{sub}</small>' if sub else ''
    return f'<div class="ln"><span>{left}{small}</span>{right}</div>'


def totals(inn='₹86,400', out='₹61,820', bal='₹24,580'):
    return ('<div class="tri">'
            f'<div><small>Income</small>{money(inn, "in")}</div>'
            f'<div><small>Expense</small>{money(out, "out")}</div>'
            f'<div><small>Balance</small>{money(bal)}</div></div>')


def month_grid():
    # December 2026 starts on a Tuesday; the Calendar's weeks start on Sunday.
    dots = {1: 'io', 3: 'o', 5: 'i', 8: 'io', 9: 'o', 12: 'i', 15: 'o', 18: 'io', 21: 'i'}
    cells = [f'<i class="dow">{d}</i>' for d in ('S', 'M', 'T', 'W', 'T', 'F', 'S')]
    cells += ['<i></i>'] * 2
    for day in range(1, 32):
        marks = ''.join(f'<u class="{"mi" if m == "i" else "mo"}">{"+" if m == "i" else "−"}</u>'
                        for m in dots.get(day, ''))
        cells.append(f'<i class="{"today" if day == 1 else ""}">{day}<span>{marks}</span></i>')
    return f'<div class="grid7">{"".join(cells)}</div>'


def week_strip():
    # The app's week runs Saturday to Friday.
    days = [('Sat', 28, 'i'), ('Sun', 29, ''), ('Mon', 30, 'io'), ('Tue', 1, 'io'),
            ('Wed', 2, ''), ('Thu', 3, 'o'), ('Fri', 4, '')]
    out = ''
    for name, num, marks in days:
        m = ''.join(f'<u class="{"mi" if c == "i" else "mo"}">{"+" if c == "i" else "−"}</u>' for c in marks)
        out += f'<i class="{"today" if num == 1 else ""}"><small>{name}</small>{num}<span>{m}</span></i>'
    return f'<div class="grid7 week">{out}</div>'


ADD = f'<div class="row2">{btn("Income", "plus", "green", True)}{btn("Expense", "minus", "red", True)}</div>'

# (feature, status, note, widgets)
WIDGETS = [
    ('Add an entry', 'new', 'One tap opens a new entry, after your PIN.', [
        widget('W1', 'Two buttons', '2×1', ADD, bare=True),
        widget('W2', 'Add bar', '4×1', '<div class="row2">' + btn('Income', 'plus', 'green', True)
               + btn('Expense', 'minus', 'red', True) + btn('Search', 'search', 'blue') + '</div>', bare=True),
        widget('W3', 'One round button', '1×1',
               f'<div class="round">{icon("plus", 30)}<b>Entry</b></div>', bare=True),
    ]),
    ('Balance and totals', 'new', 'The month, for the account you used last.', [
        widget('W4', 'Balance', '2×2', head('Shop cash') + '<div class="big"><small>December balance</small>'
               + money('₹24,580') + '</div>'),
        widget('W5', 'Month totals and buttons', '4×2', head('Shop cash', right='December') + totals() + ADD),
    ]),
    ('Today', 'new', 'What has been written today.', [
        widget('W6', 'Today in and out', '2×2', head('Today', 'list')
               + line('Income', money('₹4,200', 'in')) + line('Expense', money('₹1,150', 'out'))
               + '<small class="foot">5 entries</small>'),
        widget('W7', 'Latest entries', '4×3', head('Today', 'list', '5 entries')
               + line('Sales', money('₹3,500', 'in'), '6:40 PM') + line('Tea and snacks', money('₹150', 'out'), '4:05 PM')
               + line('Electricity', money('₹1,000', 'out'), '11:20 AM') + ADD),
    ]),
    ('Accounts', 'new', 'Tap an account to open it.', [
        widget('W8', 'One account', '2×2', head('Home') + '<div class="big"><small>Account balance</small>'
               + money('₹12,300') + '</div>' + btn('Add entry', 'plus', 'blue')),
        widget('W9', 'All accounts', '4×2', head('Accounts') + line('Shop cash', money('₹24,580'))
               + line('Home', money('₹12,300')) + line('Savings', money('₹90,000'))),
    ]),
    ('Account Summary', 'new', 'No grand total, the same as in the app.', [
        widget('W10', 'This month per account', '4×2', head('Account Summary', 'list', 'December')
               + line('Shop cash', f'<span class="pair">{money("₹86,400", "in")}{money("₹61,820", "out")}</span>')
               + line('Home', f'<span class="pair">{money("₹20,000", "in")}{money("₹7,700", "out")}</span>')),
        widget('W11', 'Shortcut', '2×1', btn('Summary', 'list', 'blue', True), bare=True),
    ]),
    ('Calendar', 'new', '+ means money came in that day, − means money went out. No amounts in the small boxes.', [
        widget('W12', 'Month', '4×4', head('December 2026', 'calendar', 'Shop cash') + month_grid()),
        widget('W13', 'This week (Sat to Fri)', '4×1', week_strip()),
        widget('W14', 'Today’s date', '2×2', head('Tuesday', 'calendar') + '<div class="date">1<small>December</small></div>'
               + line('Today’s balance', money('₹3,050'))),
    ]),
    ('Transfer', 'new', 'A widget can’t move money by itself: it opens the Transfer screen already filled in.', [
        widget('W15', 'Transfer button', '2×1', btn('Transfer', 'swap', 'blue', True), bare=True),
        widget('W16', 'Your usual transfer', '4×1', '<div class="flow"><b>Shop cash</b>' + icon('swap', 22)
               + '<b>Home</b>' + btn('Transfer', 'swap', 'blue') + '</div>'),
    ]),
    ('Cash Calculator', 'new', 'Widgets can’t have typing boxes, so counting happens in the app.', [
        widget('W17', 'Count button', '2×1', btn('Count cash', 'cash', 'blue', True), bare=True),
        widget('W18', 'Last count', '4×2', head('Cash Calculator', 'cash', 'Counted 8:10 PM')
               + line(f'<b>₹500 notes × {count("12")}</b>', money('₹6,000'))
               + line(f'<b>₹200 notes × {count("5")}</b>', money('₹1,000'))
               + line('<b>Grand total</b>', money('₹7,480'))),
    ]),
    ('Search and Transaction names', 'new', 'Tap a name to start an entry with it filled in.', [
        widget('W19', 'Search bar', '4×1', f'<div class="searchbar">{icon("search")}<span>Search entries</span></div>'),
        widget('W20', 'Quick names', '4×2', head('Quick entry', 'tag') + '<div class="chips">'
               + ''.join(f'<span class="chip {k}">{"+" if k == "in" else "−"} {n}</span>' for n, k in
                         [('Sales', 'in'), ('Rent received', 'in'), ('Tea', 'out'), ('Electricity', 'out'),
                          ('Groceries', 'out'), ('Medical', 'out')]) + '</div>'),
    ]),
    ('Backup', 'new', 'Shows at a glance whether your cash book is safe.', [
        widget('W21', 'Backup status', '2×2', head('Backup', 'cloud') + f'<div class="state ok">{icon("check", 30)}'
               '<b>Backed up</b><small>Today, 2:01 AM</small></div>'),
        widget('W22', 'Back up now', '4×1', f'<div class="flow warnrow">{icon("warn", 22)}<span><b>No backup for 3 days</b>'
               '<small>Last: 28 Nov</small></span>' + btn('Back up', 'cloud', 'blue') + '</div>'),
    ]),
    ('Deleted Transactions', 'new', 'Restoring and deleting stay inside the app, so a stray tap can’t do either.', [
        widget('W23', 'Bin count', '2×1', btn('Bin · 3', 'bin', 'plain', True), bare=True),
        widget('W24', 'Erased soon', '4×2', head('Deleted Transactions', 'bin')
               + line('Tea and snacks', money('₹150', 'out'), 'Erased in 2 days')
               + line('Sales', money('₹900', 'in'), 'Erased in 6 days')),
    ]),
    ('Repeat entries', 'needs', 'The feature itself is planned (step 6.6) but not built yet.', [
        widget('W25', 'Next one', '2×2', head('Next repeat', 'repeat') + '<div class="big"><small>Shop rent · 5 Dec</small>'
               + money('₹8,000', 'out') + '</div>'),
        widget('W26', 'Coming up', '4×2', head('Repeat entries', 'repeat')
               + line('Shop rent', money('₹8,000', 'out'), '5 Dec · monthly')
               + line('Rent received', money('₹6,500', 'in'), '7 Dec · monthly')
               + line('Milk', money('₹60', 'out'), 'Tomorrow · daily')),
    ]),
    ('PDF, Excel and Import', 'new', 'The file is made inside the app, after your PIN.', [
        widget('W27', 'This month’s PDF', '2×1', btn('Month PDF', 'file', 'blue', True), bare=True),
        widget('W28', 'Files bar', '4×1', '<div class="row2">' + btn('PDF', 'file', 'blue', True)
               + btn('Excel', 'file', 'blue', True) + btn('Import', 'update', 'plain', True) + '</div>', bare=True),
    ]),
]

STATUS = {'app': 'In the app now', 'plan': 'Planned, not built', 'new': 'New idea',
          'needs': 'Needs Repeat entries'}

# (code, feature, status, suggested on, icon, title, text, buttons, why)
NOTICES = [
    ('N1', 'Backup', 'app', True, 'warn', 'The cash book was not backed up',
     'No internet. It will try again.', ['Open'], 'Only when the night backup fails.'),
    ('N2', 'Backup', 'new', True, 'cloud', 'No backup for 3 days',
     'Connect to the internet, then back up.', ['Back up now', 'Later'], 'At most once every 3 days.'),
    ('N3', 'Backup', 'new', False, 'check', 'Backed up', 'Your cash book is safe in Google Drive.',
     [], 'Silent. Off, because every night would be too much.'),
    ('N4', 'Daily reminder', 'plan', True, 'bell', 'Did you write today’s entries?', 'It takes a minute.',
     ['+ Income', '− Expense'], 'At your time (9:00 PM). Skipped if today has an entry. The reminder itself starts off.'),
    ('N5', 'Repeat entries', 'needs', True, 'repeat', 'Repeat entry added', 'Shop rent was added to Shop cash.',
     ['Open entry', 'Edit'], 'So an entry never appears without you knowing.'),
    ('N6', 'Repeat entries', 'needs', False, 'repeat', 'Due tomorrow', 'Shop rent repeats on 5 Dec.',
     ['See it', 'Pause'], 'For people who want warning first.'),
    ('N7', 'App updates', 'new', True, 'update', 'A new version is ready', 'Open Cash Book to install it.',
     ['Open'], 'Today the offer appears only when the app starts. A notification needs a background check, '
     'and that has to be tried before I can promise it.'),
    ('N8', 'Deleted Transactions', 'new', False, 'bin', '2 entries will be erased in 3 days',
     'Open the bin to keep them.', ['Open bin'], 'Once per group, never every day.'),
    ('N9', 'PDF and Excel', 'new', False, 'file', 'Your PDF is ready', 'Shop cash, December 2026.',
     ['Open', 'Share'], 'Only useful if he leaves the app while it is being made.'),
    ('N10', 'Import', 'new', False, 'check', 'Import finished', '128 entries added, 4 duplicates skipped.',
     ['Check them'], 'Only useful for a very large file.'),
    ('N11', 'Month summary and Calendar', 'new', False, 'calendar', 'November is over',
     'Your month summary is ready.', ['See summary', 'Make PDF'], 'On the 1st, once a month.'),
    ('N12', 'Cash Calculator', 'new', False, 'cash', 'Count your cash', 'Check it against the cash book.',
     ['Count now'], 'An evening reminder at a chosen time.'),
    ('N13', 'Balance and Accounts', 'new', False, 'warn', 'Shop cash went below zero',
     'Check the latest entries.', ['Open account'], 'Once, when it first drops below zero.'),
]


def notice(code, feature, status, on, name, title, text, buttons, why):
    actions = ''.join(f'<span>{b}</span>' for b in buttons)
    return (f'<article><div class="meta"><b>{code}</b> {feature} <em class="tag {status}">{STATUS[status]}</em>'
            f'<em class="tag {"on" if on else "off"}">{"I’d turn it on" if on else "I’d leave it off"}</em></div>'
            f'<div class="note"><div class="nh"><span class="dot">{icon(name, 14)}</span>Cash Book · now</div>'
            f'<strong>{title}</strong><p>{text}</p>'
            + (f'<div class="acts">{actions}</div>' if actions else '') + f'</div><p class="why">{why}</p></article>')


def build():
    font = base64.b64encode((APP / 'assets' / 'fonts' / 'PlusJakartaSans.ttf').read_bytes()).decode()
    sections = ''.join(
        f'<section><h3>{feature} <em class="tag {status}">{STATUS[status]}</em></h3><p class="why">{note}</p>'
        f'<div class="wall">{"".join(items)}</div></section>' for feature, status, note, items in WIDGETS)
    notices = ''.join(notice(*n) for n in NOTICES)
    css = (HERE / 'style.css').read_text(encoding='utf-8').replace('FONT', font)
    script = '''
for(const [id,cls] of [['amounts','show'],['dark','dark']]){
 const b=document.getElementById(id);
 b.onclick=()=>{const on=document.body.classList.toggle(cls);b.setAttribute('aria-pressed',on);
  b.textContent=b.dataset[on?'on':'off']}}
const q=new URLSearchParams(location.search);
if(q.has('show'))document.getElementById('amounts').click();
if(q.has('dark'))document.getElementById('dark').click();
'''
    lock = ('<div class="note locked"><div class="nh"><span class="dot">' + icon('lock', 14)
            + '</span>Cash Book · now</div><strong>Cash Book</strong><p>Unlock to see this</p></div>')
    (HERE / 'widgets-notifications.html').write_text(
        '<!doctype html><html lang="en"><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width,initial-scale=1"><title>Widgets and Notifications</title>'
        f'<style>{css}</style><body><header><h1>Cash Book: widgets and notifications</h1>'
        '<p>Drawings to choose from. <b>Nothing here is in the app yet</b> (except notification N1). '
        'Names and amounts are made up. A real phone may draw them a little differently.</p>'
        '<div class="bar"><button id="amounts" aria-pressed="false" data-off="Amounts: hidden" '
        'data-on="Amounts: shown">Amounts: hidden</button><button id="dark" aria-pressed="false" '
        'data-off="Light" data-on="Dark">Light</button><a href="#widgets">Widgets (28)</a>'
        '<a href="#notes">Notifications (13)</a></div>'
        '<p class="safe">' + icon('lock', 16) + ' <span>Anyone holding the phone can see the home screen without the PIN, '
        'so I suggest amounts stay hidden unless he turns them on in Settings. Every tap opens the app behind the PIN.'
        '</span></p></header>'
        f'<main><h2 id="widgets">Widgets</h2>{sections}'
        '<p class="why">No widget for Settings, the PIN lock or About: they have nothing to show on a home screen. '
        'App updates get a notification only.</p>'
        '<h2 id="notes">Notifications</h2><p class="why">No notification shows an amount. On the lock screen, '
        'every one looks like this:</p>' + lock + f'<div class="notes">{notices}</div>'
        '<p class="why">No notification for Transfer, Search or Transaction names: they happen only while you are '
        'using the app, so there is nothing to tell you later.</p></main>'
        f'<script>{script}</script></body></html>', encoding='utf-8')
    print('widgets', sum(len(w[3]) for w in WIDGETS), 'notifications', len(NOTICES))


build()
