"""Generate the index example and interval-width chart with Python 3 stdlib."""
import csv
from math import log10
from collections import Counter
from html import escape
from itertools import product
from pathlib import Path

BOARD = ((2, 4, 0, 0), (8, 2, 4, 0), (2, 4, 2, 0), (4, 0, 0, 0))


def slide(line):
    stack = [x for x in line if x]
    result = []
    while stack:
        v = stack.pop(0)
        if stack and v == stack[0]:
            v += stack.pop(0)
        result.append(v)
    return tuple(result + [0] * (4 - len(result)))


def code(row):
    return sum(max(0, v.bit_length()-1) << (4*i) for i, v in enumerate(row))


def index(board):
    m = sum(map(sum, board)) // 2
    # Rows with greater mass cannot precede a used half. Lexicographic
    # order on the two encoded rows agrees with the C++ dictionary order.
    vals = [0] + [1 << k for k in range(1, (2*m).bit_length())]
    rows = set(slide(r) for r in product(vals, repeat=4) if sum(r) <= 2*m)
    halves = sorted(((sum(a)+sum(b))//2, code(a), code(b))
                    for a, b in product(rows, repeat=2) if sum(a)+sum(b) <= 2*m)
    ids = {(a, b): i for i, (_, a, b) in enumerate(halves)}
    a, b, c, d = map(code, board)
    i, j = sorted([ids[a, b], ids[d, c]], reverse=True)
    counts = Counter()
    size = 0
    for k, (w, _, _) in enumerate(halves):
        counts[w] += 1
        if k == i:
            offset = size - sum(counts[t] for t in range(m-w))
        size += counts[m-w]
    assert 0 <= offset+j < size
    return m, i, j, offset, size


m, i, j, bias, size = index(BOARD)
ink, light, ivory = '#0b263d', '#46627a', '#fffaf1'
blue, teal, orange = '#a9daef', '#24b2af', '#ff9b44'
svg = ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1320 640" width="1320" height="640">',
       '<title>Indexing a 2048 afterstate and reading two later layers</title>']


def rect(x, y, w, h, fill, r=12):
    svg.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{fill}"/>')


def text(x, y, s, px=22, color=ink, weight=500, align='start', mono=False):
    face = 'DejaVu Sans Mono,Menlo,monospace' if mono else 'Helvetica,Arial,sans-serif'
    svg.append(f'<text x="{x}" y="{y}" font-family="{face}" font-size="{px}" '
               f'fill="{color}" font-weight="{weight}" text-anchor="{align}">{escape(str(s))}</text>')


def arrow(x, y, end, color):
    svg.append(f'<path d="M{x} {y} H{end-6}" stroke="{color}" stroke-width="3" fill="none"/>')
    svg.append(f'<path d="M{end} {y} l-12 -7 v14 Z" fill="{color}"/>')


rect(0, 0, 1320, 640, ivory, 20)
text(42, 59, 'From a slide to a table lookup', 37, ink, 700)
text(1275, 56, 'AFTERSTATE   /   4 × 4', 20, light, 600, 'end', True)
rect(42, 89, 1235, 2, '#d3dcd9', 0)
for x, name in [(42, '01   Aligned board'), (420, '02   Half-board IDs'), (855, '03   Layer index')]:
    text(x, 132, name, 25, ink, 700)
for r, row in enumerate(BOARD):
    y = 153 + 59*r
    for c, val in enumerate(row):
        x = 42 + c*59
        rect(x, y, 53, 53, {0: '#e6ebe7', 2: orange, 4: blue, 8: teal}[val], 8)
        if val:
            text(x+26.5, y+36, val, 28, ink, 700, 'middle')
    text(291, y+34, 'ABCD'[r], 22, light, 600, mono=True)
arrow(328, 270, 392, light)
for y, pair, key, fill in [(153, (0, 1), i, '#ffe4c9'), (276, (3, 2), j, '#d8eff8')]:
    rect(420, y, 337, 107, fill)
    x, z = pair
    text(440, y+38, f'{"ABCD"[x]} + {"ABCD"[z]}', 25, ink, 700, mono=True)
    text(732, y+38, f'ID {key}', 23, ink, 600, 'end', True)
    text(440, y+80, f'0x{code(BOARD[x]):04X}   0x{code(BOARD[z]):04X}', 23, light, 500, mono=True)
arrow(775, 270, 830, light)
text(855, 190, f'm = {2*m} / 2 = {m}', 26, ink, 600, mono=True)
text(855, 238, f'offset[{i}] + {j}', 25, light, mono=True)
text(855, 283, f'= {bias} + {j}', 25, light, mono=True)
rect(855, 311, 422, 72, ink)
text(875, 358, f'slot {bias+j:,}  /  {size:,}', 26, ivory, 700, mono=True)
rect(42, 416, 1235, 184, ink, 16)
text(69, 460, 'Three rolling layers', 27, ivory, 700)
text(69, 506, 'Read two future layers.', 21, blue)
text(69, 545, 'Write the current one.', 21, blue)
for t, (label, fill) in enumerate([('WRITE', orange), ('READ  ·  +2', blue), ('READ  ·  +4', teal)]):
    x = 420 + 284*t
    rect(x, 444, 259, 128, fill)
    text(x+22, 478, label, 20, ink, 700)
    text(x+22, 518, f'm = {m+t}', 27, ink, 700, mono=True)
    text(x+22, 551, f'ring[{(m+t)%3}]', 21, ink, 500, mono=True)
svg.append('</svg>')
Path(__file__).with_name('layers.svg').write_text('\n'.join(svg)+'\n', encoding='utf-8')
print(f'm={m} i={i} j={j} offset={bias} slot={bias+j} size={size}')

# The curve uses the integer fractions, never the rounded README endpoints.
with (Path(__file__).resolve().parents[1]/'results'/'bounds.csv').open() as f:
    series = [(2*int(r['H']), (int(r['upper_numerator']) - int(r['lower_numerator']))
               / int(r['denominator'])) for r in csv.DictReader(f)]

svg = ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1320 530" width="1320" height="530">',
       '<title>Width of the score interval versus tile sum cutoff, logarithmic vertical scale</title>']
rect(0, 0, 1320, 530, ivory, 20)
text(42, 60, 'How the bounds converge', 37, ink, 700)
text(1275, 56, 'SCORE GAP   /   LOG SCALE', 20, light, 600, 'end', True)


def sx(cut):
    return round(182 + 985*(cut-series[0][0])/(series[-1][0]-series[0][0]), 2)


def sy(score):
    return round(112 + 32*(7-log10(score)), 2)


for power in (6, 4, 2, 0, -2):
    y = sy(10**power)
    text(150, y+7, f'{10**power:,}', 21, light, 500, 'end', True)
    if power == -2:
        svg.append(f'<path d="M172 {y} H1260" stroke="#c95513" stroke-dasharray="8 7" stroke-width="2"/>')
        text(190, y-10, 'Target   < 0.01', 21, '#ad470c', 700)
    else:
        rect(172, y-1, 1088, 2, '#d3dcd9', 0)
points = ' '.join(f'{sx(cut)},{sy(w)}' for cut, w in series)
svg.append(f'<polyline points="{points}" stroke="#067677" stroke-width="5" fill="none" stroke-linejoin="round"/>')
for idx, (cut, w) in enumerate(series):
    x, y = sx(cut), sy(w)
    last = idx == len(series)-1
    label = f'{w/1e6:.2f}M' if w >= 1e6 else f'{w/1e3:.1f}k' if w >= 1e4 else f'{w:,.4g}'
    if last:
        label = f'{w:.6f}'
    text(x if not last else x-23, y-19 if not last else y+8,
         label, 22, ink, 700, 'middle' if not last else 'end', True)
    text(x, 468, cut, 21, ink, 600, 'middle', True)
    svg.append(f'<circle cx="{x}" cy="{y}" r="{12 if last else 8}" fill="{orange if last else ivory}" '
               f'stroke="{ink if last else "#067677"}" stroke-width="4"/>')
text(665, 506, 'Tile sum cutoff   (2H)', 21, light, 600, 'middle')
svg.append('</svg>')
Path(__file__).with_name('gap.svg').write_text('\n'.join(svg)+'\n', encoding='utf-8')
