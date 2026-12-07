"""Scylla app icon generator.

Two sea-dragon heads of Scylla rise from the strait and frame a lightning bolt (JIT).
The dragons follow the reference sea serpent: horned draconic head, open jaws with
fangs and a forked tongue, teal scaled body with a segmented cream belly and
spiky cream-tipped dorsal fins.

Usage: python3 make_icon_svg.py main dark tinted   -> main.svg dark.svg tinted.svg
"""
import math
import sys

W = 1024

# Centre line of the left neck (sea -> head). The right dragon mirrors it around x = 512.
NECK = [((366, 1010), (204, 878), (168, 640), (222, 488)),
        ((222, 488), (258, 386), (290, 286), (338, 254))]
HEAD_POS = (338, 254)
HEAD_ROT = 31          # degrees, clockwise: snout tilted towards the bolt
HEAD_SCALE = 0.93
WIDTH_SEA, WIDTH_HEAD = 104, 70

SURFACE = "M -20 858 C 110 824 210 824 340 858 S 570 892 700 858 S 930 824 1060 858"
ABOVE_SEA = ("M -20 -20 L 1060 -20 L 1060 864 C 930 830 830 830 700 864 "
             "S 470 898 340 864 S 110 830 -20 864 Z")
BOLT = "M 486 352 L 566 352 L 528 544 L 606 544 L 470 884 L 502 624 L 424 624 Z"

PALETTE = dict(
    body_dark="#1C6B6E", body_mid="#2F9A93", body_light="#78D3B6",
    belly="#E8EEDA", belly_line="#AFC2AE", scale="#17585C", purple="#7D6FB0",
    fin_base="#3FA79A", fin_tip="#F1F5E8", horn_base="#9EBFB3", horn_tip="#F4F6EC",
    mouth="#4A1730", tongue="#E0679C", tooth="#FFFFFF", eye="#F6E27A", pupil="#10201F",
    wave="#3FD6C0",
)

# ---------------------------------------------------------------- geometry helpers
def bez(seg, t):
    (x0, y0), (x1, y1), (x2, y2), (x3, y3) = seg
    m = 1 - t
    x = m**3*x0 + 3*m*m*t*x1 + 3*m*t*t*x2 + t**3*x3
    y = m**3*y0 + 3*m*m*t*y1 + 3*m*t*t*y2 + t**3*y3
    dx = 3*m*m*(x1-x0) + 6*m*t*(x2-x1) + 3*t*t*(x3-x2)
    dy = 3*m*m*(y1-y0) + 6*m*t*(y2-y1) + 3*t*t*(y3-y2)
    n = math.hypot(dx, dy)
    return (x, y), (dx/n, dy/n)

def samples(n=160):
    """(fraction of length, point, tangent) along the neck, sea -> head."""
    raw = [bez(seg, i/n) for seg in NECK for i in range(n)] + [bez(NECK[-1], 1.0)]
    acc, out = 0.0, []
    for i, (p, t) in enumerate(raw):
        if i:
            acc += math.dist(p, raw[i-1][0])
        out.append([acc, p, t])
    for s in out:
        s[0] /= acc
    return out

def width(f):
    return WIDTH_SEA + (WIDTH_HEAD - WIDTH_SEA) * (f ** 1.2)

def at(f, S):
    return min(S, key=lambda s: abs(s[0] - f))

def outer(p, t, d):   # outer side of the left neck = left-hand normal
    return (p[0] + t[1]*d, p[1] - t[0]*d)

def inner(p, t, d):
    return (p[0] - t[1]*d, p[1] + t[0]*d)

def poly(points, close=True):
    d = "M " + " L ".join(f"{x:.1f} {y:.1f}" for x, y in points)
    return d + (" Z" if close else "")

def mirror_pts(points):
    return [(W - x, y) for x, y in points]

# ---------------------------------------------------------------- body
def body_paths(side):
    S = samples()
    out_edge = [outer(p, t, width(f)/2) for f, p, t in S]
    in_edge = [inner(p, t, width(f)/2) for f, p, t in S]
    belly_edge = [inner(p, t, width(f)/2 - width(f)*0.42) for f, p, t in S]
    m = (lambda pts: pts) if side == "L" else mirror_pts
    parts = []
    parts.append(f'<path d="{poly(m(out_edge + in_edge[::-1]))}" fill="url(#body{side})"/>')
    parts.append(f'<path d="{poly(m(belly_edge + in_edge[::-1]))}" fill="{PALETTE["belly"]}"/>')
    # belly segments: short slightly curved plates across the cream band
    f = 0.03
    while f < 0.97:
        _, p, t = at(f, S)
        w = width(f)
        a = inner(p, t, w/2 - w*0.42)
        b = inner(p, t, w/2 - 2)
        mid = (a[0]+b[0])/2 + t[0]*5, (a[1]+b[1])/2 + t[1]*5
        (ax, ay), (bx, by), (cx, cy) = m([a, mid, b])
        parts.append(f'<path d="M {ax:.1f} {ay:.1f} Q {bx:.1f} {by:.1f} {cx:.1f} {cy:.1f}" '
                     f'fill="none" stroke="{PALETTE["belly_line"]}" stroke-width="3.2" stroke-linecap="round"/>')
        f += 0.043
    # back scales: rows of small arcs on the teal part
    row = 0
    f = 0.06
    while f < 0.95:
        _, p, t = at(f, S)
        w = width(f)
        for k, off in enumerate((0.30, 0.08, -0.12)):
            if (row + k) % 2:
                continue
            c = outer(p, t, w*off)
            r = w*0.075
            a = (c[0] - t[0]*r + t[1]*r*0.2, c[1] - t[1]*r - t[0]*r*0.2)
            b = (c[0] + t[0]*r + t[1]*r*0.2, c[1] + t[1]*r - t[0]*r*0.2)
            ctrl = outer(c, t, r*1.3)
            (ax, ay), (qx, qy), (bx, by) = m([a, ctrl, b])
            parts.append(f'<path d="M {ax:.1f} {ay:.1f} Q {qx:.1f} {qy:.1f} {bx:.1f} {by:.1f}" fill="none" '
                         f'stroke="{PALETTE["scale"]}" stroke-width="3" stroke-linecap="round" opacity="0.55"/>')
        row += 1
        f += 0.034
    # violet sheen along the back, as in the reference painting
    sheen = [outer(p, t, width(fr)*0.18) for fr, p, t in S if 0.2 < fr < 0.9]
    parts.append(f'<path d="{poly(m(sheen), close=False)}" fill="none" stroke="{PALETTE["purple"]}" '
                 f'stroke-width="9" stroke-linecap="round" opacity="0.28"/>')
    return "\n".join(parts)

def fins(side):
    """Spiky dorsal frill on the outer side, swept back towards the sea."""
    S = samples()
    m = (lambda pts: pts) if side == "L" else mirror_pts
    parts = []
    count = 11
    for k in range(count):
        f = 0.22 + (0.95 - 0.22) * k / (count - 1)
        _, p, t = at(f, S)
        w = width(f)
        length = (40 if k % 2 else 58) + 16 * k / (count - 1)
        half_base = 15
        root = outer(p, t, w/2 - 8)
        a = (root[0] - t[0]*half_base, root[1] - t[1]*half_base)
        b = (root[0] + t[0]*half_base, root[1] + t[1]*half_base)
        tip0 = outer(p, t, w/2 - 8 + length)
        tip = (tip0[0] - t[0]*length*0.55, tip0[1] - t[1]*length*0.55)   # swept back
        ctrl = outer((root[0] + t[0]*6, root[1] + t[1]*6), t, length*0.55)
        (ax, ay), (tx, ty), (bx, by), (cx, cy) = m([a, tip, b, ctrl])
        parts.append(f'<path d="M {ax:.1f} {ay:.1f} L {tx:.1f} {ty:.1f} Q {cx:.1f} {cy:.1f} {bx:.1f} {by:.1f} Z" '
                     f'fill="url(#fin)" stroke="{PALETTE["fin_base"]}" stroke-width="2" stroke-linejoin="round"/>')
    return "\n".join(parts)

# ---------------------------------------------------------------- head (local: +x = snout)
HEAD_SVG = '''
  <!-- horns, swept back -->
  <path d="M 18 -50 C -10 -78 -48 -100 -92 -112 C -56 -86 -30 -62 -6 -40 Z" fill="url(#horn)"/>
  <path d="M -4 -38 C -34 -54 -66 -62 -104 -62 C -70 -48 -44 -34 -22 -20 Z" fill="url(#horn)"/>
  <!-- cheek frill -->
  <path d="M -6 22 C -36 34 -62 52 -84 80 C -54 66 -30 56 -2 48 Z" fill="url(#fin)"/>
  <path d="M 14 38 C -8 58 -24 80 -36 108 C -12 88 6 70 30 54 Z" fill="url(#fin)"/>
  <!-- mouth interior -->
  <path d="M 62 6 L 176 -8 L 160 76 Z" fill="{mouth}"/>
  <!-- lower jaw, hinged and opened wide -->
  <g transform="rotate(11 56 8)">
  <!-- lower jaw -->
  <path d="M 60 6 C 96 22 132 38 166 48 C 172 50 172 58 164 60 C 122 64 70 62 30 54 C 6 48 -10 36 -12 20 Z" fill="url(#headLow)"/>
  <!-- lower fangs -->
  <path d="M 150 46 L 160 47 L 156 30 Z" fill="{tooth}"/>
  <path d="M 126 37 L 136 40 L 129 24 Z" fill="{tooth}"/>
  <path d="M 102 28 L 111 31 L 104 17 Z" fill="{tooth}"/>
  </g>
  <!-- tongue, forked, flicking out of the open jaws towards the bolt -->
  <path d="M 84 22 C 118 24 148 27 174 32 L 198 20 L 186 36 L 202 50 L 174 41 C 148 38 118 34 84 30 Z" fill="{tongue}"/>
  <!-- skull / upper jaw -->
  <path d="M -34 -6 C -34 -36 -8 -54 22 -58 C 46 -62 64 -56 78 -50 C 100 -42 132 -34 170 -26
           C 180 -24 186 -18 182 -10 C 180 -6 176 -4 170 -4 L 64 8 C 30 14 -4 16 -20 14 C -32 12 -34 4 -34 -6 Z"
        fill="url(#headUp)"/>
  <!-- upper fangs -->
  <path d="M 158 -6 L 170 -7 L 163 14 Z" fill="{tooth}"/>
  <path d="M 136 -3 L 146 -4 L 141 12 Z" fill="{tooth}"/>
  <path d="M 112 0 L 121 -1 L 117 12 Z" fill="{tooth}"/>
  <path d="M 90 3 L 98 2 L 95 13 Z" fill="{tooth}"/>
  <!-- brow ridge and scales -->
  <path d="M 30 -50 C 50 -60 70 -56 84 -46" fill="none" stroke="{scale}" stroke-width="5" stroke-linecap="round"/>
  <path d="M 96 -36 C 110 -32 124 -28 138 -26" fill="none" stroke="{scale}" stroke-width="3" stroke-linecap="round" opacity="0.6"/>
  <path d="M 0 -30 C 8 -22 10 -12 6 0" fill="none" stroke="{scale}" stroke-width="3" stroke-linecap="round" opacity="0.5"/>
  <!-- eye -->
  <ellipse cx="58" cy="-34" rx="13" ry="8" transform="rotate(-12 58 -34)" fill="{eye}"/>
  <ellipse cx="59" cy="-34" rx="3" ry="7" fill="{pupil}"/>
  <!-- nostril -->
  <ellipse cx="166" cy="-20" rx="5" ry="2.6" transform="rotate(-14 166 -20)" fill="{pupil}"/>
'''

def head(side):
    x, y = HEAD_POS
    if side == "L":
        transform = f"translate({x} {y}) rotate({HEAD_ROT}) scale({HEAD_SCALE})"
    else:
        transform = f"translate({W - x} {y}) scale(-1 1) rotate({HEAD_ROT}) scale({HEAD_SCALE})"
    return f'<g transform="{transform}">' + HEAD_SVG.format(**PALETTE) + "</g>"

# ---------------------------------------------------------------- document
def svg(variant):
    transparent = variant == "dark"
    plain_bg = variant == "tinted"
    P = PALETTE
    head_parts = []
    head_parts.append(f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{W}" viewBox="0 0 {W} {W}"'
                      + (' data-transparent="1"' if transparent else '') + '>')
    defs = f'''<defs>
  <clipPath id="aboveSea"><path d="{ABOVE_SEA}"/></clipPath>
  <linearGradient id="bg" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#11414B"/><stop offset="0.6" stop-color="#071A20"/><stop offset="1" stop-color="#03090B"/>
  </linearGradient>
  <linearGradient id="water" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#062027"/><stop offset="1" stop-color="#020607"/>
  </linearGradient>
  <radialGradient id="glow" cx="0.5" cy="0.52" r="0.40">
    <stop offset="0" stop-color="#5BF0CF" stop-opacity="0.30"/><stop offset="1" stop-color="#5BF0CF" stop-opacity="0"/>
  </radialGradient>
  <radialGradient id="impact" cx="0.5" cy="0.5" r="0.5">
    <stop offset="0" stop-color="#CFFFEF" stop-opacity="0.85"/><stop offset="0.45" stop-color="#5BF0CF" stop-opacity="0.35"/>
    <stop offset="1" stop-color="#5BF0CF" stop-opacity="0"/>
  </radialGradient>
  <linearGradient id="bodyL" x1="0" y1="0" x2="1" y2="0">
    <stop offset="0" stop-color="{P['body_dark']}"/><stop offset="0.55" stop-color="{P['body_mid']}"/><stop offset="1" stop-color="{P['body_light']}"/>
  </linearGradient>
  <linearGradient id="bodyR" x1="1" y1="0" x2="0" y2="0">
    <stop offset="0" stop-color="{P['body_dark']}"/><stop offset="0.55" stop-color="{P['body_mid']}"/><stop offset="1" stop-color="{P['body_light']}"/>
  </linearGradient>
  <linearGradient id="fin" x1="0" y1="1" x2="0" y2="0">
    <stop offset="0" stop-color="{P['fin_base']}"/><stop offset="1" stop-color="{P['fin_tip']}"/>
  </linearGradient>
  <linearGradient id="horn" x1="1" y1="1" x2="0" y2="0">
    <stop offset="0" stop-color="{P['horn_base']}"/><stop offset="1" stop-color="{P['horn_tip']}"/>
  </linearGradient>
  <linearGradient id="headUp" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="{P['body_mid']}"/><stop offset="1" stop-color="{P['body_light']}"/>
  </linearGradient>
  <linearGradient id="headLow" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="{P['belly']}"/><stop offset="1" stop-color="{P['belly_line']}"/>
  </linearGradient>
  <linearGradient id="bolt" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#CFFFEF"/>
  </linearGradient>
  <filter id="boltGlow" x="-60%" y="-30%" width="220%" height="160%">
    <feGaussianBlur stdDeviation="16" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge>
  </filter>
  <filter id="shadow" x="-20%" y="-20%" width="140%" height="140%">
    <feDropShadow dx="0" dy="10" stdDeviation="14" flood-color="#000" flood-opacity="0.5"/>
  </filter>
</defs>'''
    parts = head_parts + [defs]
    if variant == "main":
        parts += [f'<rect width="{W}" height="{W}" fill="url(#bg)"/>', f'<rect width="{W}" height="{W}" fill="url(#glow)"/>']
    elif plain_bg:
        parts.append(f'<rect width="{W}" height="{W}" fill="#000"/>')
    dragons = []
    for side in ("L", "R"):
        dragons += [fins(side), body_paths(side), head(side)]
    shadow = "" if plain_bg else ' filter="url(#shadow)"'
    parts.append(f'<g clip-path="url(#aboveSea)"><g{shadow}>' + "\n".join(dragons) + "</g></g>")
    # sea
    fill = "url(#water)" if variant == "main" else "#000"
    if variant != "dark":
        parts.append(f'<path d="{SURFACE} L 1060 1060 L -20 1060 Z" fill="{fill}"/>')
    for i, dy in enumerate((0, 56, 108)):
        y = 858 + dy
        d = f"M -20 {y} C 110 {y-34} 210 {y-34} 340 {y} S 570 {y+34} 700 {y} S 930 {y-34} 1060 {y}"
        parts.append(f'<path d="{d}" fill="none" stroke="{P["wave"]}" stroke-width="{16 - i*4}" '
                     f'stroke-linecap="round" opacity="{(0.75, 0.42, 0.22)[i]}"/>')
    if not plain_bg:
        parts.append('<ellipse cx="472" cy="880" rx="120" ry="26" fill="url(#impact)"/>')
    glow = "" if plain_bg else ' filter="url(#boltGlow)"'
    parts.append(f'<path d="{BOLT}" fill="url(#bolt)"{glow} stroke="url(#bolt)" stroke-width="6" stroke-linejoin="round"/>')
    parts.append("</svg>")
    return "\n".join(parts)

if __name__ == "__main__":
    for v in sys.argv[1:] or ["main", "dark", "tinted"]:
        with open(f"{v}.svg", "w") as fh:
            fh.write(svg(v))
