"""Writes the Android home-screen widget layouts, drawables and provider files.

A widget cannot follow the app's own light or dark choice through resource
qualifiers (those follow the phone). So every design is written twice, once in
each palette, and the widget picks the right one when it is drawn.

Run from the project root:  python tool/gen_widgets.py
Output goes to android/app/src/main/res.
"""
import glob
import io
import os

RES = os.path.join('android', 'app', 'src', 'main', 'res')
NS = 'xmlns:android="http://schemas.android.com/apk/res/android"'

LIGHT = dict(
    key='l', bg='FFFFFFFF', stroke='FFE2E8F0', surface='FFF1F5F9',
    text='FF0F172A', muted='FF64748B', accent='FFEA580C', accent_soft='FFFFEDD5',
    income='FF059669', income_soft='FFD1FAE5', expense='FFDC2626',
    expense_soft='FFFEE2E2', hero_a='FFFB923C', hero_b='FFEA580C',
)
DARK = dict(
    key='d', bg='FF121826', stroke='FF263248', surface='FF1B2438',
    text='FFF8FAFC', muted='FF94A3B8', accent='FFF97316', accent_soft='FF431407',
    income='FF34D399', income_soft='FF064E3B', expense='FFFB7185',
    expense_soft='FF4C0519', hero_a='FFEA580C', hero_b='FF9A3412',
)
THEMES = [LIGHT, DARK]


# --------------------------------------------------------------- xml helpers

def c(hex_):
    return '#' + hex_


def size(v):
    if v == 'match':
        return 'match_parent'
    if v == 'wrap':
        return 'wrap_content'
    return f'{v}dp'


ATTRS = {
    'id': lambda v: ('android:id', f'@+id/{v}'),
    'w': lambda v: ('android:layout_width', size(v)),
    'h': lambda v: ('android:layout_height', size(v)),
    'weight': lambda v: ('android:layout_weight', str(v)),
    'gravity': lambda v: ('android:gravity', v),
    'orient': lambda v: ('android:orientation', v),
    'pad': lambda v: ('android:padding', f'{v}dp'),
    'padl': lambda v: ('android:paddingLeft', f'{v}dp'),
    'padr': lambda v: ('android:paddingRight', f'{v}dp'),
    'padt': lambda v: ('android:paddingTop', f'{v}dp'),
    'padb': lambda v: ('android:paddingBottom', f'{v}dp'),
    'mt': lambda v: ('android:layout_marginTop', f'{v}dp'),
    'mb': lambda v: ('android:layout_marginBottom', f'{v}dp'),
    'ml': lambda v: ('android:layout_marginLeft', f'{v}dp'),
    'mr': lambda v: ('android:layout_marginRight', f'{v}dp'),
    'bg': lambda v: ('android:background', v),
    'src': lambda v: ('android:src', v),
    'tint': lambda v: ('android:tint', v),
    'text': lambda v: ('android:text', v),
    'color': lambda v: ('android:textColor', v),
    'ts': lambda v: ('android:textSize', f'{v}sp'),
    'bold': lambda v: ('android:textStyle', 'bold'),
    'font': lambda v: ('android:fontFamily', v),
    'lines': lambda v: ('android:maxLines', str(v)),
    'ellipsize': lambda v: ('android:ellipsize', v),
    'gone': lambda v: ('android:visibility', 'gone'),
    'f12': lambda v: ('android:format12Hour', v),
    'f24': lambda v: ('android:format24Hour', v),
    'autosize': lambda v: None,
    'max': lambda v: ('android:max', str(v)),
    'progress': lambda v: ('android:progress', str(v)),
    'pdraw': lambda v: ('android:progressDrawable', v),
    'minh': lambda v: ('android:minHeight', f'{v}dp'),
    'maxh': lambda v: ('android:maxHeight', f'{v}dp'),
    'minw': lambda v: ('android:minWidth', f'{v}dp'),
    'maxw': lambda v: ('android:maxWidth', f'{v}dp'),
}


def el(tag, children=(), **kw):
    attrs = []
    if tag != 'include' and kw.pop('root', False):
        attrs.append(('xmlns:android', 'http://schemas.android.com/apk/res/android'))
    auto = kw.pop('autosize', None)
    style = kw.pop('style', None)
    for key, value in kw.items():
        pair = ATTRS[key](value)
        if pair:
            attrs.append(pair)
    if tag in ('TextView', 'TextClock'):
        attrs.append(('android:includeFontPadding', 'false'))
    if auto:
        lo, hi = auto
        attrs += [
            ('android:autoSizeMinTextSize', f'{lo}sp'),
            ('android:autoSizeMaxTextSize', f'{hi}sp'),
            ('android:autoSizeTextType', 'uniform'),
        ]
        attrs.append(('android:maxLines', '1')) if not any(
            a[0] == 'android:maxLines' for a in attrs) else None
    if style:
        attrs.append(('style', style))
    return (tag, attrs, list(children))


def render(node, depth=0):
    tag, attrs, children = node
    pad = '    ' * depth
    inner = ('\n' + pad + '    ').join(f'{k}="{v}"' for k, v in attrs)
    head = f'{pad}<{tag}' + (f'\n{pad}    {inner}' if inner else '')
    if not children:
        return head + ' />'
    body = '\n\n'.join(render(ch, depth + 1) for ch in children)
    return f'{head}>\n\n{body}\n{pad}</{tag}>'


def lin(orient, *children, **kw):
    kw.setdefault('w', 'match')
    kw.setdefault('h', 'wrap')
    return el('LinearLayout', children, orient=orient, **kw)


def tv(id_, text, ts, color, **kw):
    kw.setdefault('w', 'wrap')
    kw.setdefault('h', 'wrap')
    return el('TextView', id=id_, text=text, ts=ts, color=color, **kw) if id_ \
        else el('TextView', text=text, ts=ts, color=color, **kw)


def spacer():
    return el('FrameLayout', w='match', h=0, weight=1)


def hspacer():
    return el('FrameLayout', w=0, h='wrap', weight=1)


# --------------------------------------------------------------- shared parts

def D(name, t):
    return f'@drawable/finzo_w_{name}_{t["key"]}'


def clock(t, ts, ampm_bottom, color=None, light=True):
    color = color or c(t['text'])
    return lin(
        'horizontal',
        el('TextClock', id='w_clock', w='wrap', h='wrap',
           font='sans-serif-light' if light else 'sans-serif-medium',
           f12='h:mm', f24='HH:mm', color=color, ts=ts),
        el('TextClock', id='w_ampm', w='wrap', h='wrap', mb=ampm_bottom, ml=3,
           font='sans-serif-medium', f12='a', f24='', color=c(t['muted']), ts=11),
        w='wrap', gravity='bottom',
    )


def date(t, fmt, ts=12, color=None, mt=2):
    return el('TextClock', id='w_date', w='wrap', h='wrap', mt=mt,
              f12=fmt, f24=fmt, color=color or c(t['muted']), ts=ts)


def bar(drawable, id_='w_bar', mt=0, h=6, **extra):
    kw = dict(w='match', h=h, mt=mt)
    kw.update(extra)
    return el('ProgressBar', id=id_, style='?android:attr/progressBarStyleHorizontal',
              max=100, progress=23, minh=h, maxh=h, pdraw=drawable, **kw)


def progress_block(drawable, text_color, gravity, mt):
    return lin(
        'vertical',
        bar(drawable),
        tv('w_pct', '23% of income spent', 10, text_color, w='match', mt=3,
           gravity=gravity, lines=1),
        id='w_progress_block', mt=mt,
    )


def count_tile(t, tile_id, count_id, icon, circle, sample, caption, first):
    kw = {} if first else {'ml': 6}
    tint = c(t['accent']) if circle == 'accent' else c(t['income'])
    return lin(
        'horizontal',
        el('ImageView', w=24, h=24, bg=D('circle_' + circle, t), pad=5,
           src=f'@drawable/{icon}', tint=tint),
        lin('vertical',
            tv(count_id, sample, 15, c(t['text']), w='match', font='sans-serif-medium',
               bold=True, lines=1),
            tv(None, caption, 10, c(t['muted']), w='match', lines=1, ellipsize='end'),
            w=0, weight=1, ml=7),
        id=tile_id, w=0, weight=1, bg=D('tile', t), gravity='center_vertical', pad=6, **kw,
    )


def counts(t, id_='w_counts', gone=False, mt=0):
    kw = {'gone': True} if gone else {}
    return lin(
        'horizontal',
        count_tile(t, 'w_tile_payments', 'w_count_payments', 'ic_widget_payments',
                   'accent', '2', 'Payments', True),
        count_tile(t, 'w_tile_tasks', 'w_count_tasks', 'ic_widget_tasks',
                   'income', '3', 'Tasks', False),
        count_tile(t, 'w_tile_reminders', 'w_count_reminders', 'ic_widget_reminders',
                   'accent', '1', 'Reminders', False),
        id=id_, mt=mt, **kw,
    )


SAMPLES = [('Design App', '14 Dec', 'USD 12.00'), ('Language App', '17 Dec', 'USD 6.99'),
           ('AI Assistant', '20 Dec', 'USD 20.00'), ('Cloud Storage', '24 Dec', 'USD 2.99'),
           ('Music Plan', '28 Dec', 'USD 9.99')]


def payment_row(t, n, name, d, amount, visible):
    kw = {} if visible else {'gone': True}
    return lin(
        'horizontal',
        tv(f'w_up{n}_date', d, 11, c(t['accent']), w=52, bg=D('chip', t), gravity='center',
           lines=1, padt=3, padb=3, bold=True),
        tv(f'w_up{n}_name', name, 12, c(t['text']), w=0, weight=1, ml=8, lines=1,
           ellipsize='end'),
        tv(f'w_up{n}_amount', amount, 12, c(t['text']), ml=8, lines=1, bold=True,
           font='sans-serif-medium'),
        id=f'w_row{n}', mt=5, gravity='center_vertical', **kw,
    )


def coming(t, max_rows, shown, visible, title=True, mt=10):
    rows = [payment_row(t, i + 1, *SAMPLES[i], visible=i < shown) for i in range(max_rows)]
    head = [tv(None, 'COMING UP', 10, c(t['muted']), w='match', bold=True)] if title else []
    kw = {} if visible else {'gone': True}
    return lin(
        'vertical', *head, *rows,
        tv('w_empty', 'All clear. Nothing due in the next 30 days', 12, c(t['muted']),
           w='match', mt=6, gone=True),
        id='w_coming', mt=mt, **kw,
    )


def root(bg, pad, *children):
    return el('LinearLayout', children, root=True, id='widget_root', w='match', h='match',
              bg=bg, orient='vertical', pad=pad)


def bell(color):
    return el('ImageView', w=12, h=12, src='@drawable/ic_widget_bell', tint=color)


def badge(t, hero=False):
    """The attention count, a small pill with a bell."""
    fg = '#FFFFFFFF' if hero else c(t['accent'])
    bg = '@drawable/finzo_w_pill_light' if hero else D('chip', t)
    return lin('horizontal', bell(fg),
               tv('w_attention', '6', 11, fg, ml=3, bold=True),
               id='w_badge', w='wrap', bg=bg, gravity='center_vertical',
               padt=3, padb=3, padl=7, padr=8)


# --------------------------------------------------------------- the designs

def overview(t):
    left = lin('vertical', clock(t, 34, 5), date(t, 'EEE, d MMM'), w=0, weight=1)
    right = lin(
        'vertical',
        tv('w_label', 'Spent in December', 11, c(t['muted']), w='match', gravity='right',
           lines=1),
        tv('w_spent', '$ 750.00', 22, c(t['text']), w='match', gravity='right',
           font='sans-serif-medium', bold=True, autosize=(12, 22)),
        tv('w_income', 'Income $ 3,200.00', 11, c(t['income']), w='match', mt=2,
           gravity='right', lines=1, gone=True),
        progress_block(D('bar_accent', t), c(t['muted']), 'right', 5),
        w=0, weight=1, ml=12,
    )
    return root(D('bg', t), 14,
                lin('horizontal', left, right),
                spacer(), counts(t), coming(t, 2, 0, False))


def payments(t):
    head = lin(
        'horizontal',
        lin('vertical',
            tv(None, 'Coming up', 14, c(t['text']), bold=True, font='sans-serif-medium'),
            tv('w_sub', '2 due this week', 11, c(t['muted']), mt=1, lines=1),
            w=0, weight=1),
        lin('vertical',
            el('TextClock', id='w_clock', w='wrap', h='wrap', font='sans-serif-light',
               f12='h:mm a', f24='HH:mm', color=c(t['text']), ts=20),
            date(t, 'EEE, d MMM', 11, mt=1),
            w='wrap', gravity='right'),
        gravity='center_vertical',
    )
    return root(D('bg', t), 14, head, coming(t, 5, 3, True, title=False, mt=6))


def cashflow(t):
    head = lin(
        'horizontal',
        lin('vertical',
            tv('w_label', 'Balance · December', 11, c(t['muted']), w='match', lines=1),
            tv('w_balance', '$ 2,450.00', 22, c(t['text']), w='match', mt=1,
               font='sans-serif-medium', bold=True, autosize=(12, 22)),
            w=0, weight=1),
        lin('vertical',
            el('TextClock', id='w_clock', w='wrap', h='wrap', font='sans-serif-light',
               f12='h:mm a', f24='HH:mm', color=c(t['text']), ts=18),
            date(t, 'EEE, d MMM', 11, mt=1),
            w='wrap', gravity='right', ml=10),
    )

    def flow(caption, bar_id, amount_id, amount, drawable, color):
        return lin(
            'horizontal',
            tv(None, caption, 11, c(t['muted']), w=46, lines=1),
            bar(drawable, bar_id, h=8, w=0, weight=1),
            tv(amount_id, amount, 11, color, w=82, ml=8, gravity='right', bold=True,
               autosize=(8, 11)),
            mt=7, gravity='center_vertical',
        )

    flows = lin(
        'vertical',
        flow('Income', 'w_bar_income', 'w_income_amt', '$ 3,200.00',
             D('bar_income', t), c(t['income'])),
        flow('Spent', 'w_bar_spent', 'w_spent_amt', '$ 750.00',
             D('bar_expense', t), c(t['expense'])),
    )
    return root(D('bg', t), 14, head, spacer(), flows, spacer(),
                counts(t, gone=True, mt=4))


def clock_design(t):
    top = lin(
        'horizontal',
        lin('vertical', clock(t, 48, 6), date(t, 'EEEE, d MMMM', 13, mt=3),
            w=0, weight=1),
        badge(t),
    )
    tile = lin(
        'horizontal',
        lin('vertical',
            tv('w_label', 'Spent in December', 10, c(t['muted']), w='match', lines=1),
            tv('w_spent', '$ 750.00', 18, c(t['text']), w='match', mt=1,
               font='sans-serif-medium', bold=True, autosize=(12, 18)),
            w=0, weight=1),
        tv('w_pct', '23% of income spent', 11, c(t['muted']), w=0, weight=1, ml=8,
           gravity='right', lines=1),
        id='w_tile', bg=D('tile', t), gravity='center_vertical', padl=12, padr=12,
        padt=8, padb=8, mt=8,
    )
    return root(D('bg', t), 14, top, spacer(), tile, counts(t, gone=True, mt=8))


def balance(t):
    white, soft, softer = '#FFFFFFFF', '#CCFFFFFF', '#E6FFFFFF'
    top = lin(
        'horizontal',
        el('TextClock', id='w_clock', w='wrap', h='wrap', font='sans-serif-medium',
           f12='h:mm', f24='HH:mm', color=white, ts=20),
        hspacer(), badge(t, hero=True), gravity='center_vertical',
    )
    return root(D('hero', t), 14, top,
                date(t, 'EEE, d MMM', 11, soft),
                spacer(),
                tv('w_label', 'Balance · December', 11, soft, w='match', lines=1),
                tv('w_balance', '$ 2,450.00', 24, white, w='match', font='sans-serif-medium',
                   bold=True, autosize=(12, 24)),
                tv('w_spent', 'Spent $ 750.00', 11, softer, w='match', mt=2, lines=1),
                progress_block('@drawable/finzo_w_bar_light', soft, 'left', 8))


def ring(t):
    ring_view = el(
        'FrameLayout',
        [el('ProgressBar', id='w_ring', w=76, h=76,
            style='?android:attr/progressBarStyleHorizontal', max=100, progress=23,
            pdraw=D('ring', t), minh=76, maxh=76, minw=76, maxw=76),
         tv('w_pct_num', '23%', 16, c(t['text']), w=76, h=76, gravity='center', bold=True,
            font='sans-serif-medium', lines=1)],
        w=76, h=76,
    )
    head = lin(
        'horizontal',
        date(t, 'EEE, d MMM', 11, mt=0),
        hspacer(),
        badge(t),
        id='w_head', gravity='center_vertical',
    )
    body = el(
        'LinearLayout',
        [spacer(),
         lin('vertical', ring_view, gravity='center_horizontal', w='match'),
         tv('w_spent', '$ 750.00', 15, c(t['text']), w='match', mt=6, gravity='center',
            font='sans-serif-medium', bold=True, autosize=(10, 15)),
         tv('w_label', 'Spent in December', 10, c(t['muted']), w='match', mt=1,
            gravity='center', lines=1),
         spacer()],
        w='match', h=0, weight=1, orient='vertical')
    return root(D('bg', t), 12, head, body)


def next_payment(t):
    block = lin(
        'vertical',
        tv('w_next_date', '14 Dec', 34, c(t['accent']), w='match', mt=8, bold=True,
           font='sans-serif-medium', autosize=(14, 36)),
        tv('w_next_name', 'Design App', 14, c(t['text']), w='match', mt=2, lines=2,
           ellipsize='end', font='sans-serif-medium'),
        spacer(),
        lin('horizontal',
            tv('w_next_amount', 'USD 12.00', 14, c(t['text']), w=0, weight=1, bold=True,
               font='sans-serif-medium', autosize=(10, 14)),
            tv('w_next_more', '+2 more', 10, c(t['muted']), ml=6, lines=1),
            bg=D('tile', t), gravity='center_vertical', padl=10, padr=10, padt=7, padb=7),
        id='w_next_block', h=0, weight=1,
    )
    empty = tv('w_empty', 'All clear. Nothing due in the next 30 days', 12, c(t['muted']),
               w='match', h=0, weight=1, gravity='center_vertical', gone=True)
    return root(D('bg', t), 14,
                tv(None, 'NEXT PAYMENT', 10, c(t['muted']), w='match', bold=True),
                block, empty)


def today(t):
    def line(count_id, icon, circle, caption, sample):
        tint = c(t['accent']) if circle == 'accent' else c(t['income'])
        return lin(
            'horizontal',
            el('ImageView', w=22, h=22, bg=D('circle_' + circle, t), pad=5,
               src=f'@drawable/{icon}', tint=tint),
            tv(None, caption, 12, c(t['text']), w=0, weight=1, ml=8, lines=1),
            tv(count_id, sample, 15, c(t['text']), bold=True, font='sans-serif-medium',
               lines=1),
            mt=5, gravity='center_vertical',
        )
    head = lin(
        'horizontal',
        date(t, 'EEE, d MMM', 11, mt=0),
        hspacer(),
        badge(t),
        id='w_head', gravity='center_vertical',
    )
    big = lin('vertical',
              tv('w_big', '9', 40, c(t['accent']), w='match', bold=True,
                 font='sans-serif-medium', gravity='center', lines=1),
              tv('w_big_cap', 'waiting for you', 11, c(t['muted']), w='match', mt=1,
                 gravity='center', lines=1),
              id='w_big_block', gravity='center')
    return root(D('bg', t), 12,
                head, spacer(), big, spacer(),
                line('w_count_payments', 'ic_widget_payments', 'accent', 'Payments due', '2'),
                line('w_count_tasks', 'ic_widget_tasks', 'income', 'Tasks today', '3'),
                line('w_count_reminders', 'ic_widget_reminders', 'accent', 'Reminders', '1'))


def dashboard(t):
    top = lin(
        'horizontal',
        lin('vertical', clock(t, 32, 4), date(t, 'EEEE, d MMMM'), w=0, weight=1),
        el('ImageView', w=26, h=26, src='@mipmap/ic_launcher'),
        gravity='center_vertical',
    )
    tile = lin(
        'vertical',
        lin('horizontal',
            lin('vertical',
                tv('w_label', 'Balance · December', 11, c(t['muted']), w='match', lines=1),
                tv('w_balance', '$ 2,450.00', 22, c(t['text']), w='match', mt=2,
                   font='sans-serif-medium', bold=True, autosize=(12, 22)),
                w=0, weight=1),
            lin('vertical',
                tv('w_income', 'Income $ 3,200.00', 11, c(t['income']), w='match',
                   gravity='right', lines=1),
                tv('w_spent', 'Spent $ 750.00', 11, c(t['expense']), w='match', mt=4,
                   gravity='right', lines=1),
                w=0, weight=1, ml=8, gravity='right'),
            gravity='center_vertical'),
        progress_block(D('bar_accent', t), c(t['muted']), 'left', 9),
        bg=D('tile', t), pad=12,
    )
    return root(D('bg', t), 14, top, spacer(), tile, spacer(), counts(t),
                coming(t, 5, 3, True))


# id, builder, label, description, min w/h, resize min w/h, cells w/h
DESIGNS = [
    ('overview', overview, 'Finzo overview',
     'Clock, this month\'s spending and what needs you today.', (250, 110), (180, 110), (4, 2)),
    ('payments', payments, 'Finzo coming up',
     'Your next subscription and trial payments, with the clock.', (250, 110), (180, 110), (4, 2)),
    ('cashflow', cashflow, 'Finzo money flow',
     'Balance with income and spending side by side.', (250, 110), (180, 110), (4, 2)),
    ('clock', clock_design, 'Finzo clock',
     'A large clock with this month\'s spending underneath.', (250, 110), (180, 110), (4, 2)),
    ('balance', balance, 'Finzo balance',
     'A compact card with your balance and a count of what is waiting.', (110, 110), (110, 110), (2, 2)),
    ('ring', ring, 'Finzo spending ring',
     'A ring showing how much of this month\'s income is spent.', (110, 110), (110, 110), (2, 2)),
    ('next', next_payment, 'Finzo next payment',
     'The next payment that is due, with its date and amount.', (110, 110), (110, 110), (2, 2)),
    ('today', today, 'Finzo today',
     'Payments, tasks and reminders waiting for you.', (110, 110), (110, 110), (2, 2)),
    ('dashboard', dashboard, 'Finzo dashboard',
     'Balance, income, spending, counts and your next payments.', (250, 200), (250, 200), (4, 3)),
]


# ------------------------------------------------------------------ drawables

def shape(kind, body, extra=''):
    return (f'<?xml version="1.0" encoding="utf-8"?>\n<shape {NS}\n'
            f'    android:shape="{kind}"{extra}>\n{body}</shape>\n')


def solid(color):
    return f'    <solid android:color="{c(color)}" />\n'


def corners(r):
    return f'    <corners android:radius="{r}dp" />\n'


def layer_bar(track, fill, radius=3):
    return (
        f'<?xml version="1.0" encoding="utf-8"?>\n<layer-list {NS}>\n'
        '    <item android:id="@android:id/background">\n'
        '        <shape android:shape="rectangle">\n'
        f'            <solid android:color="{track}" />\n'
        f'            <corners android:radius="{radius}dp" />\n'
        '        </shape>\n    </item>\n'
        '    <item android:id="@android:id/progress">\n        <clip>\n'
        '            <shape android:shape="rectangle">\n'
        f'                <solid android:color="{fill}" />\n'
        f'                <corners android:radius="{radius}dp" />\n'
        '            </shape>\n        </clip>\n    </item>\n</layer-list>\n')


def ring_drawable(track, fill):
    ring = ('android:innerRadiusRatio="2.6" android:thicknessRatio="9"')
    return (
        f'<?xml version="1.0" encoding="utf-8"?>\n<layer-list {NS}>\n'
        '    <item android:id="@android:id/background">\n'
        f'        <shape android:shape="ring" {ring} android:useLevel="false">\n'
        f'            <solid android:color="{track}" />\n'
        '        </shape>\n    </item>\n'
        '    <item android:id="@android:id/progress">\n'
        '        <rotate android:fromDegrees="270" android:toDegrees="270"\n'
        '            android:pivotX="50%" android:pivotY="50%">\n'
        f'            <shape android:shape="ring" {ring} android:useLevel="true">\n'
        f'                <solid android:color="{fill}" />\n'
        '            </shape>\n        </rotate>\n    </item>\n</layer-list>\n')


def vector(path):
    return (
        f'<?xml version="1.0" encoding="utf-8"?>\n<vector {NS}\n'
        '    android:width="24dp"\n    android:height="24dp"\n'
        '    android:viewportWidth="24"\n    android:viewportHeight="24">\n'
        '    <path\n        android:fillColor="#FFFFFFFF"\n'
        f'        android:pathData="{path}" />\n</vector>\n')


ICONS = {
    'ic_widget_payments': 'M12,6v3l4,-4 -4,-4v3c-4.42,0 -8,3.58 -8,8 0,1.57 0.46,3.03 1.24,4.26L6.7,14.8c-0.45,-0.83 -0.7,-1.79 -0.7,-2.8 0,-3.31 2.69,-6 6,-6zM18.76,7.74L17.3,9.2c0.44,0.84 0.7,1.79 0.7,2.8 0,3.31 -2.69,6 -6,6v-3l-4,4 4,4v-3c4.42,0 8,-3.58 8,-8 0,-1.57 -0.46,-3.03 -1.24,-4.26z',
    'ic_widget_tasks': 'M12,2C6.48,2 2,6.48 2,12s4.48,10 10,10 10,-4.48 10,-10S17.52,2 12,2zM10,17l-5,-5 1.41,-1.41L10,14.17l7.59,-7.59L19,8l-9,9z',
    'ic_widget_reminders': 'M12,22c1.1,0 2,-0.9 2,-2h-4c0,1.1 0.89,2 2,2zM18,16v-5c0,-3.07 -1.64,-5.64 -4.5,-6.32V4c0,-0.83 -0.67,-1.5 -1.5,-1.5s-1.5,0.67 -1.5,1.5v0.68C7.63,5.36 6,7.92 6,11v5l-2,2v1h16v-1l-2,-2z',
    'ic_widget_bell': 'M12,22c1.1,0 2,-0.9 2,-2h-4c0,1.1 0.89,2 2,2zM18,16v-5c0,-3.07 -1.64,-5.64 -4.5,-6.32V4c0,-0.83 -0.67,-1.5 -1.5,-1.5s-1.5,0.67 -1.5,1.5v0.68C7.63,5.36 6,7.92 6,11v5l-2,2v1h16v-1l-2,-2z',
}


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with io.open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write(text)


def main():
    # Clear what an earlier run, or the first version of the widgets, left.
    for pattern in ['layout/finzo_widget*.xml', 'layout/finzo_w_*.xml',
                    'drawable/finzo_widget_*.xml', 'drawable/finzo_w_*.xml',
                    'drawable/ic_widget_*.xml', 'xml/finzo_*widget_info.xml',
                    'xml/finzo_w_*.xml', 'values/widget_colors.xml',
                    'values-night/widget_colors.xml']:
        for path in glob.glob(os.path.join(RES, pattern)):
            os.remove(path)

    for t in THEMES:
        k = t['key']
        d = os.path.join(RES, 'drawable')
        write(f'{d}/finzo_w_bg_{k}.xml', shape('rectangle', solid(t['bg']) +
              f'    <stroke android:width="1dp" android:color="{c(t["stroke"])}" />\n' +
              corners(24)))
        write(f'{d}/finzo_w_tile_{k}.xml', shape('rectangle', solid(t['surface']) + corners(14)))
        write(f'{d}/finzo_w_chip_{k}.xml', shape('rectangle', solid(t['accent_soft']) + corners(8)))
        write(f'{d}/finzo_w_circle_accent_{k}.xml', shape('oval', solid(t['accent_soft'])))
        write(f'{d}/finzo_w_circle_income_{k}.xml', shape('oval', solid(t['income_soft'])))
        write(f'{d}/finzo_w_hero_{k}.xml', shape('rectangle',
              f'    <gradient android:angle="315" android:startColor="{c(t["hero_a"])}"\n'
              f'        android:endColor="{c(t["hero_b"])}" />\n' + corners(24)))
        write(f'{d}/finzo_w_bar_accent_{k}.xml', layer_bar(c(t['stroke']), c(t['accent'])))
        write(f'{d}/finzo_w_bar_income_{k}.xml', layer_bar(c(t['stroke']), c(t['income']), 4))
        write(f'{d}/finzo_w_bar_expense_{k}.xml', layer_bar(c(t['stroke']), c(t['expense']), 4))
        write(f'{d}/finzo_w_ring_{k}.xml', ring_drawable(c(t['stroke']), c(t['accent'])))

    d = os.path.join(RES, 'drawable')
    write(f'{d}/finzo_w_pill_light.xml', shape('rectangle', '    <solid android:color="#33FFFFFF" />\n' + corners(12)))
    write(f'{d}/finzo_w_bar_light.xml', layer_bar('#40FFFFFF', '#FFFFFFFF'))
    for name, path in ICONS.items():
        write(f'{d}/{name}.xml', vector(path))

    strings = ['<?xml version="1.0" encoding="utf-8"?>', '<resources>']
    for id_, build, label, desc, (mw, mh), (rw, rh), (cw, ch) in DESIGNS:
        for t in THEMES:
            text = ('<?xml version="1.0" encoding="utf-8"?>\n'
                    f'<!-- {label}. Written by tool/gen_widgets.py: edit that, not this. The text\n'
                    '     here is only a sample for the widget picker; the app replaces it. -->\n'
                    + render(build(t)) + '\n')
            write(f'{RES}/layout/finzo_w_{id_}_{t["key"]}.xml', text)
        write(f'{RES}/xml/finzo_w_{id_}_info.xml',
              '<?xml version="1.0" encoding="utf-8"?>\n'
              '<!-- The clock draws itself; the app redraws the rest when its records change. -->\n'
              f'<appwidget-provider {NS}\n'
              f'    android:description="@string/widget_{id_}_description"\n'
              f'    android:initialLayout="@layout/finzo_w_{id_}_l"\n'
              f'    android:minHeight="{mh}dp"\n'
              f'    android:minResizeHeight="{rh}dp"\n'
              f'    android:minResizeWidth="{rw}dp"\n'
              f'    android:minWidth="{mw}dp"\n'
              f'    android:previewLayout="@layout/finzo_w_{id_}_l"\n'
              '    android:resizeMode="horizontal|vertical"\n'
              f'    android:targetCellHeight="{ch}"\n'
              f'    android:targetCellWidth="{cw}"\n'
              '    android:updatePeriodMillis="0"\n'
              '    android:widgetCategory="home_screen" />\n')
        strings.append(f'    <string name="widget_{id_}_label">{label}</string>')
        strings.append(f'    <string name="widget_{id_}_description">{desc.replace(chr(39), chr(92) + chr(39))}</string>')
    strings.append('</resources>')
    write(f'{RES}/values/widget_strings.xml', '\n'.join(strings) + '\n')
    print('ok', len(DESIGNS), 'designs')


if __name__ == '__main__':
    main()
