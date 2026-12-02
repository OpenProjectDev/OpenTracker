"""Writes lib/app/nav_glyphs.g.dart from the bottom bar's icon SVGs.

The tab icons are Flaticon SVGs (tool/nav_icons/, credited in ICONS.md,
licences in docs/licenses/flaticon/). The app draws them as Paths, as it
draws its other bar icons, so it needs no SVG package. Each icon becomes a
function returning its Path in a 1 x 1 box: the SVG's viewBox scaled by its
longer side and centered. Paths and rounded rects are read; every command of
SVG path data is converted to absolute coordinates (S's reflected control
point included; arcs stay arcs).

Run: python tool/gen_nav_icons.py
"""

import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCES = {
    # Dart name: (file, description for the comment)
    'homeGlyph': ('database-hidemaru.svg', 'Home: "Database" by HideMaru'),
    'pieChartGlyph': ('pie-chart.svg', 'Statistics: "Pie chart" by Magnific'),
    'journalGlyph': ('notebook.svg', 'Journal: "Notebook" by Us and Up'),
    'settingsGlyph': ('settings.svg', 'Settings: "Settings" by Graphics Plazza'),
}

TOKEN = re.compile(r'[MmLlHhVvCcSsQqTtAaZz]|-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?')
ARGS = {'M': 2, 'L': 2, 'H': 1, 'V': 1, 'C': 6, 'S': 4, 'Q': 4, 'T': 2, 'A': 7, 'Z': 0}


def fmt(v):
    s = f'{v:.5f}'.rstrip('0').rstrip('.')
    return '0' if s in ('-0', '') else s


def tokenize(d):
    # Arc flags written without separators ("a10 10 0 01 5 5") come out
    # as one token here; flag() splits them.
    return [m.group() for m in TOKEN.finditer(d)]


def path_ops(d, sx, ox, oy):
    """SVG path data -> list of Dart statements on `p`, absolute coords."""
    toks = tokenize(d)
    ops = []
    i = 0
    cmd = None
    cx = cy = 0.0  # current point
    sx0 = sy0 = 0.0  # subpath start
    last_c2 = None  # last cubic's second control point (for S)

    def P(x, y):
        return f'Offset({fmt(x * sx + ox)}, {fmt(y * sx + oy)})'

    def num():
        nonlocal i
        v = float(toks[i])
        i += 1
        return v

    def flag():
        # A flag is one digit; a token like "01" or "1.5" may hold more.
        nonlocal i
        t = toks[i]
        if t in ('0', '1'):
            i += 1
            return int(t)
        # Split the first digit off the token.
        toks[i] = t[1:]
        return int(t[0])

    while i < len(toks):
        t = toks[i]
        if re.match(r'[A-Za-z]', t):
            cmd = t
            i += 1
            if cmd in 'Zz':
                ops.append('p.close();')
                cx, cy = sx0, sy0
                last_c2 = None
                continue
        elif cmd is None:
            raise ValueError('path data starts without a command')
        rel = cmd.islower()
        c = cmd.upper()
        if c == 'M':
            x, y = num(), num()
            if rel:
                x, y = cx + x, cy + y
            ops.append(f'p.moveTo({P(x, y)[7:-1]});')
            cx, cy = sx0, sy0 = x, y
            last_c2 = None
            cmd = 'l' if rel else 'L'  # further pairs are lines
        elif c == 'L':
            x, y = num(), num()
            if rel:
                x, y = cx + x, cy + y
            ops.append(f'p.lineTo({P(x, y)[7:-1]});')
            cx, cy = x, y
            last_c2 = None
        elif c == 'H':
            x = num()
            if rel:
                x = cx + x
            ops.append(f'p.lineTo({P(x, cy)[7:-1]});')
            cx = x
            last_c2 = None
        elif c == 'V':
            y = num()
            if rel:
                y = cy + y
            ops.append(f'p.lineTo({P(cx, y)[7:-1]});')
            cy = y
            last_c2 = None
        elif c == 'C':
            x1, y1, x2, y2, x, y = (num() for _ in range(6))
            if rel:
                x1, y1, x2, y2, x, y = cx + x1, cy + y1, cx + x2, cy + y2, cx + x, cy + y
            a, b, e = P(x1, y1)[7:-1], P(x2, y2)[7:-1], P(x, y)[7:-1]
            ops.append(f'p.cubicTo({a}, {b}, {e});')
            last_c2 = (x2, y2)
            cx, cy = x, y
        elif c == 'S':
            x2, y2, x, y = (num() for _ in range(4))
            if rel:
                x2, y2, x, y = cx + x2, cy + y2, cx + x, cy + y
            x1, y1 = (2 * cx - last_c2[0], 2 * cy - last_c2[1]) if last_c2 else (cx, cy)
            a, b, e = P(x1, y1)[7:-1], P(x2, y2)[7:-1], P(x, y)[7:-1]
            ops.append(f'p.cubicTo({a}, {b}, {e});')
            last_c2 = (x2, y2)
            cx, cy = x, y
        elif c == 'A':
            rx, ry, rot = num(), num(), num()
            large, sweep = flag(), flag()
            x, y = num(), num()
            if rel:
                x, y = cx + x, cy + y
            ops.append(
                f'p.arcToPoint(Offset({fmt(x * sx + ox)}, {fmt(y * sx + oy)}), '
                f'radius: Radius.elliptical({fmt(rx * sx)}, {fmt(ry * sx)}), rotation: {fmt(rot)}, '
                f'largeArc: {str(bool(large)).lower()}, clockwise: {str(bool(sweep)).lower()});')
            cx, cy = x, y
            last_c2 = None
        else:
            raise ValueError(f'unsupported command {cmd}')
    return ops


def rect_ops(attrs, sx, ox, oy):
    x = float(attrs.get('x', 0)) * sx + ox
    y = float(attrs.get('y', 0)) * sx + oy
    w = float(attrs['width']) * sx
    h = float(attrs['height']) * sx
    rx = float(attrs.get('rx', attrs.get('ry', 0))) * sx
    return [f'p.addRRect(RRect.fromLTRBR({fmt(x)}, {fmt(y)}, {fmt(x + w)}, {fmt(y + h)}, Radius.circular({fmt(rx)})));']


def glyph(file):
    s = (ROOT / 'tool' / 'nav_icons' / file).read_text(encoding='latin-1')
    vb = [float(v) for v in re.search(r'viewBox="([^"]+)"', s).group(1).replace(',', ' ').split()]
    minx, miny, w, h = vb
    side = max(w, h)
    sx = 1 / side
    ox = (side - w) / 2 / side - minx * sx
    oy = (side - h) / 2 / side - miny * sx
    ops = []
    for m in re.finditer(r'<(path|rect)\b([^>]*)>', s):
        attrs = dict(re.findall(r'([\w-]+)="([^"]*)"', m.group(2)))
        if m.group(1) == 'path':
            ops += path_ops(attrs['d'], sx, ox, oy)
        else:
            ops += rect_ops(attrs, sx, ox, oy)
    return ops


def main():
    lines = [
        '// GENERATED by tool/gen_nav_icons.py from tool/nav_icons/*.svg. Do not edit.',
        '// The bottom bar\'s tab icons as Paths in a 1 x 1 box (credits in ICONS.md).',
        '',
        "import 'dart:ui';",
        '',
    ]
    for name, (file, about) in SOURCES.items():
        lines.append(f'/// {about}.')
        lines.append(f'Path {name}() {{')
        lines.append('  final p = Path();')
        # A hole drawn as a shape on top of another needs the even-odd rule.
        if 'fill-rule="evenodd"' in (ROOT / 'tool' / 'nav_icons' / file).read_text(encoding='latin-1'):
            lines.append('  p.fillType = PathFillType.evenOdd;')
        lines += ['  ' + op for op in glyph(file)]
        lines.append('  return p;')
        lines.append('}')
        lines.append('')
    out = ROOT / 'lib' / 'app' / 'nav_glyphs.g.dart'
    out.write_text('\n'.join(lines), encoding='utf-8', newline='\n')
    print(f'wrote {out}')


if __name__ == '__main__':
    main()
