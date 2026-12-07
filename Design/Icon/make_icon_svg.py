"""Generates the Scylla icon SVGs: main, dark, tinted and the in-app mark.

Concept: two of Scylla's serpent necks rise from the strait, framing a shield
silhouette (the code signature they guard); between their open jaws a lightning
bolt (JIT) strikes down into the sea.
"""
import math, sys

W = 1024
C = W / 2

NECK_L = "M 352 1010 C 180 870 136 624 194 474 C 229 384 268 262 330 246"
NECK_W = 78
HEAD_POS = (330, 246)      # end of the left neck
HEAD_ROT = 24              # degrees, positive = clockwise (snout tilted down)
EYE = (24, -21)            # eye in head-local coordinates
# Head in local coordinates: origin at the neck end, +x towards the snout.
HEAD = ("M -38 -24 C -32 -48 0 -56 26 -50 C 44 -46 52 -38 66 -33 "
        "C 90 -26 112 -18 124 -10 C 128 -7 127 -2 121 -1 L 56 4 L 108 26 "
        "C 112 29 109 34 103 35 C 66 42 22 46 -4 41 C -32 35 -44 6 -38 -24 Z")
HEAD_SCALE = 1.22
FANG = "M 100 -0.5 L 113 -1 L 107 15 Z"
LOWER_FANG = "M 84 16 L 96 21 L 88 5 Z"

BOLT = "M 486 352 L 566 352 L 528 544 L 606 544 L 470 884 L 502 624 L 424 624 Z"

SURFACE = "M -20 858 C 110 824 210 824 340 858 S 570 892 700 858 S 930 824 1060 858"

def mirror_path(path):
    res, expect_x = [], True
    for tok in path.replace(",", " ").split():
        if tok.isalpha():
            res.append(tok); expect_x = True; continue
        v = float(tok)
        res.append(f"{W - v:g}" if expect_x else f"{v:g}")
        expect_x = not expect_x
    return " ".join(res)

def _segments(path):
    nums = [float(t) for t in path.replace("M", " ").replace("C", " ").split()]
    pts = [(nums[i], nums[i + 1]) for i in range(0, len(nums), 2)]
    return [pts[i:i + 4] for i in range(0, len(pts) - 1, 3)]

def _bez(seg, t):
    (x0, y0), (x1, y1), (x2, y2), (x3, y3) = seg
    mt = 1 - t
    x = mt**3*x0 + 3*mt*mt*t*x1 + 3*mt*t*t*x2 + t**3*x3
    y = mt**3*y0 + 3*mt*mt*t*y1 + 3*mt*t*t*y2 + t**3*y3
    dx = 3*mt*mt*(x1-x0) + 6*mt*t*(x2-x1) + 3*t*t*(x3-x2)
    dy = 3*mt*mt*(y1-y0) + 6*mt*t*(y2-y1) + 3*t*t*(y3-y2)
    n = math.hypot(dx, dy)
    return (x, y), (dx / n, dy / n)

def _arc_samples(n=600):
    """Points, unit tangents and cumulative length along the left neck."""
    segs = _segments(NECK_L)
    pts = []
    for si, seg in enumerate(segs):
        for i in range(n):
            pts.append(_bez(seg, i / n))
    pts.append(_bez(segs[-1], 1.0))
    acc, out = 0.0, []
    for i, (pt, tan) in enumerate(pts):
        if i:
            acc += math.dist(pt, pts[i - 1][0])
        out.append((acc, pt, tan))
    return out

# Fins evenly spaced by arc length, from just above the sea up to the head;
# they grow slightly towards the head like a crest.
FIN_COUNT = 6
FIN_FROM, FIN_TO = 0.35, 0.90

def fins(side, p):
    samples = _arc_samples()
    total = samples[-1][0]
    out = []
    for k in range(FIN_COUNT):
        f = FIN_FROM + (FIN_TO - FIN_FROM) * k / (FIN_COUNT - 1)
        target = total * f
        _, (x, y), (tx, ty) = min(samples, key=lambda s: abs(s[0] - target))
        length = 34 + 22 * k / (FIN_COUNT - 1)
        nx, ny = ty, -tx          # left-hand normal = outer side of the left neck
        half = NECK_W / 2 - 6
        base_a = (x + nx*half - tx*28, y + ny*half - ty*28)
        base_b = (x + nx*half + tx*28, y + ny*half + ty*28)
        tip = (x + nx*(half + length) - tx*24, y + ny*(half + length) - ty*24)
        pts = [base_a, tip, base_b]
        if side == "R":
            pts = [(W - px, py) for px, py in pts]
        d = "M " + " L ".join(f"{px:.1f} {py:.1f}" for px, py in pts) + " Z"
        out.append(f'<path d="{d}" fill="{p["fin"]}" stroke="{p["fin"]}" stroke-width="8" stroke-linejoin="round"/>')
    return "\n".join(out)

def palette(variant):
    if variant == "tinted":
        return dict(neck_a="#F2F2F2", neck_b="#8C8C8C", head="#F2F2F2", eye="#000000",
                    bolt_a="#FFFFFF", bolt_b="#EDEDED", wave="#8C8C8C", fang="#000000", tooth="#FFFFFF", fin="#BDBDBD")
    return dict(neck_a="#86F8D8", neck_b="#0F8F92", head="#86F8D8", eye="#05232B",
                bolt_a="#FFFFFF", bolt_b="#CFFFEF", wave="#3FD6C0", fang="#05232B", tooth="#F4FFFB", fin="#1FB9AE")

def serpent(side, p):
    neck = NECK_L if side == "L" else mirror_path(NECK_L)
    x, y = HEAD_POS
    if side == "L":
        transform = f"translate({x} {y}) rotate({HEAD_ROT}) scale({HEAD_SCALE})"
    else:
        transform = f"translate({W - x} {y}) scale(-1 1) rotate({HEAD_ROT}) scale({HEAD_SCALE})"
    return f'''
      {fins(side, p)}
      <path d="{neck}" fill="none" stroke="url(#neck)" stroke-width="{NECK_W}" stroke-linecap="round"/>
      <g transform="{transform}">
        <path d="{HEAD}" fill="{p['head']}"/>
        <path d="{FANG}" fill="{p['tooth']}"/>
        <path d="{LOWER_FANG}" fill="{p['tooth']}"/>
        <circle cx="{EYE[0]}" cy="{EYE[1]}" r="10" fill="{p['eye']}"/>
      </g>'''

def sea(p, variant):
    out = []
    # Opaque water body hides the neck bases so they emerge from the sea.
    surface = SURFACE
    if variant == "main":
        out.append(f'<path d="{surface} L 1060 1060 L -20 1060 Z" fill="url(#water)"/>')
    elif variant == "tinted":
        out.append(f'<path d="{surface} L 1060 1060 L -20 1060 Z" fill="#000"/>')
    for i, dy in enumerate((0, 56, 108)):
        y = 858 + dy
        d = f"M -20 {y} C 110 {y-34} 210 {y-34} 340 {y} S 570 {y+34} 700 {y} S 930 {y-34} 1060 {y}"
        out.append(f'<path d="{d}" fill="none" stroke="{p["wave"]}" stroke-width="{16 - i*4}" '
                   f'stroke-linecap="round" opacity="{(0.75, 0.42, 0.22)[i]}"/>')
    return "\n".join(out)

def svg(variant):
    p = palette(variant)
    transparent = variant in ("dark", "mark")
    parts = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{W}" viewBox="0 0 {W} {W}"'
             + (' data-transparent="1"' if transparent else '') + '>']
    parts.append(f'''<defs>
      <clipPath id="aboveSea">
        <path d="M -20 -20 L 1060 -20 L 1060 864 C 930 830 830 830 700 864 S 470 898 340 864 S 110 830 -20 864 Z"/>
      </clipPath>
      <linearGradient id="bg" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stop-color="#11414B"/>
        <stop offset="0.6" stop-color="#071A20"/>
        <stop offset="1" stop-color="#03090B"/>
      </linearGradient>
      <linearGradient id="water" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stop-color="#062027"/>
        <stop offset="1" stop-color="#020607"/>
      </linearGradient>
      <radialGradient id="glow" cx="0.5" cy="0.52" r="0.40">
        <stop offset="0" stop-color="#5BF0CF" stop-opacity="0.30"/>
        <stop offset="1" stop-color="#5BF0CF" stop-opacity="0"/>
      </radialGradient>
      <radialGradient id="impact" cx="0.5" cy="0.5" r="0.5">
        <stop offset="0" stop-color="#CFFFEF" stop-opacity="0.85"/>
        <stop offset="0.45" stop-color="#5BF0CF" stop-opacity="0.35"/>
        <stop offset="1" stop-color="#5BF0CF" stop-opacity="0"/>
      </radialGradient>
      <linearGradient id="neck" x1="0" y1="1" x2="0" y2="0">
        <stop offset="0" stop-color="{p['neck_b']}"/>
        <stop offset="1" stop-color="{p['neck_a']}"/>
      </linearGradient>
      <linearGradient id="bolt" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stop-color="{p['bolt_a']}"/>
        <stop offset="1" stop-color="{p['bolt_b']}"/>
      </linearGradient>
      <filter id="boltGlow" x="-60%" y="-30%" width="220%" height="160%">
        <feGaussianBlur stdDeviation="16" result="b"/>
        <feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge>
      </filter>
      <filter id="shadow" x="-20%" y="-20%" width="140%" height="140%">
        <feDropShadow dx="0" dy="10" stdDeviation="14" flood-color="#000" flood-opacity="0.5"/>
      </filter>
    </defs>''')
    if variant == "main":
        parts.append(f'<rect width="{W}" height="{W}" fill="url(#bg)"/>')
        parts.append(f'<rect width="{W}" height="{W}" fill="url(#glow)"/>')
    elif variant == "tinted":
        parts.append(f'<rect width="{W}" height="{W}" fill="#000"/>')
    shadow = '' if variant == "tinted" else ' filter="url(#shadow)"'
    parts.append(f'<g clip-path="url(#aboveSea)"><g{shadow}>{serpent("L", p)}{serpent("R", p)}</g></g>')
    if variant != "mark":
        parts.append(sea(p, variant))
    if variant in ("main", "dark"):
        parts.append('<ellipse cx="472" cy="880" rx="120" ry="26" fill="url(#impact)"/>')
    glow = '' if variant == "tinted" else ' filter="url(#boltGlow)"'
    parts.append(f'<path d="{BOLT}" fill="url(#bolt)"{glow} stroke="url(#bolt)" stroke-width="6" stroke-linejoin="round"/>')
    parts.append("</svg>")
    return "\n".join(parts)

for v in sys.argv[1:]:
    open(f"{v}.svg", "w").write(svg(v))
