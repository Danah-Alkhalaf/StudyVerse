"""Convert @dicebear/avataaars component templates into a compact JSON node
tree for StudyVerse's native renderer (StudyVerse/Avataaars/).

Usage: python3 -I convert_avataaars.py <package/lib> <avatars.svg> <out.json>
See README.md in this folder for the full steps."""
import json, re, sys, os
import xml.etree.ElementTree as ET

lib, vz_svg, out = sys.argv[1], sys.argv[2], sys.argv[3]
COMP = os.path.join(lib, "components")

WANT = {
    "base": None, "top": None, "clothing": None, "facialHair": None,
    "accessories": None,
    "clothingGraphic": ["bear", "pizza", "diamond", "deer", "hola", "skullOutline"],
    # Face parts (eyes, eyebrows, mouth, nose) are StudyVerse art, see below.
}

color_re = re.compile(r"\$\{escape\.xml\(`\$\{colors\.(\w+)\}`\)\}")
slot_re = re.compile(r"\$\{\(_\w+ = \(_\w+ = components\.(\w+)\) === null.*?: ''\}")
entry_re = re.compile(r"^    '?(\w+)'?: \(components, colors\) => (?:\{[^`]*?return )?`(.*?)`;?(?: \})?,$", re.M)

gradients = {}
fills = set()

def num(v):
    return round(float(v), 3)

def convert(el, part):
    tag = el.tag.split('}')[-1]
    a = el.attrib
    if tag == "defs":
        for g in el:
            if g.tag.split('}')[-1] == "linearGradient":
                gid = g.attrib["id"]
                assert g.attrib.get("gradientUnits") == "userSpaceOnUse", gid
                stops = []
                for s in g:
                    stops.append([num(s.attrib.get("offset", 0)), s.attrib.get("stop-color", "#000"),
                                  num(s.attrib.get("stop-opacity", 1))])
                gradients[gid] = {k: num(g.attrib.get(k, 0)) for k in ("x1", "y1", "x2", "y2")} | {"stops": stops}
        return None
    if tag == "slot":
        return {"t": "slot", "name": a["name"]}
    n = {"t": tag}
    if "transform" in a:
        m = re.fullmatch(r"translate\(([-\d.]+)(?:[ ,]([-\d.]+))?\)", a["transform"])
        assert m, a["transform"]
        n["tx"] = num(m.group(1)); n["ty"] = num(m.group(2) or 0)
    if "fill" in a:
        n["fill"] = a["fill"]; fills.add(a["fill"])
    if "fill-opacity" in a: n["fo"] = num(a["fill-opacity"])
    if "opacity" in a: n["op"] = num(a["opacity"])
    if a.get("fill-rule") == "evenodd": n["eo"] = True
    for k in ("d",): 
        if k in a: n[k] = a[k]
    for k in ("x", "y", "width", "height", "rx", "cx", "cy", "r"):
        if k in a: n[k] = num(a[k])
    assert "mask" not in a and "stroke" not in a, (part, a)
    if tag not in ("g", "path", "rect", "circle", "svg"):
        raise ValueError(f"unsupported {tag} in {part}")
    kids = [c for c in (convert(c, part) for c in el) if c]
    if kids: n["c"] = kids
    return n

parts = {}
for comp, names in WANT.items():
    text = open(os.path.join(COMP, comp + ".js")).read()
    text = color_re.sub(lambda m: "$" + m.group(1), text)
    text = slot_re.sub(lambda m: f'<slot name="{m.group(1)}"/>', text)
    found = dict(entry_re.findall(text))
    keep = names or list(found)
    parts[comp] = {}
    for name in keep:
        body = found[name]
        root = ET.fromstring(f'<svg xmlns="http://www.w3.org/2000/svg">{body}</svg>')
        parts[comp][name] = convert(root, f"{comp}.{name}").get("c", [])

# StudyVerse earrings (own art, drawn in base coordinates, after the hair).
def ring(cx, cy, ro, ri):
    return (f"M{cx-ro} {cy}a{ro} {ro} 0 1 0 {2*ro} 0a{ro} {ro} 0 1 0 {-2*ro} 0Z"
            f"M{cx-ri} {cy}a{ri} {ri} 0 1 0 {2*ri} 0a{ri} {ri} 0 1 0 {-2*ri} 0Z")
def gem(cx, cy):
    return f"M{cx} {cy-6}l5 7-5 7-5-7Z"
L, R, Y = 78, 186, 146
parts["earrings"] = {
    "studs":  [{"t": "circle", "cx": x, "cy": Y, "r": 3.6, "fill": "#E6B84C"} for x in (L, R)],
    "pearls": sum([[{"t": "circle", "cx": x, "cy": Y + 1, "r": 4.8, "fill": "#F7F3EA"},
                    {"t": "circle", "cx": x - 1.5, "cy": Y - 0.5, "r": 1.5, "fill": "#FFFFFF"}] for x in (L, R)], []),
    "hoops":  [{"t": "path", "eo": True, "fill": "#E6B84C", "d": ring(x, Y + 5, 7.5, 5.5)} for x in (L, R)],
    "gems":   sum([[{"t": "circle", "cx": x, "cy": Y - 3, "r": 2, "fill": "#E6B84C"},
                    {"t": "path", "fill": "#FF488E", "d": gem(x, Y + 5)},
                    {"t": "path", "fill": "#FFFFFF", "fo": 0.5, "d": f"M{x} {Y-1}l2 3-2 1Z"}] for x in (L, R)], []),
}


# StudyVerse jackets (own art in the flat Avataaars style), drawn over the
# clothing in clothing coordinates (torso: x 32..232, neck ~99..166, y 27..110).
SHADE = lambda d, o=0.15: {"t": "path", "d": d, "fill": "#000", "fo": o}
LIGHT = lambda d, o=0.25: {"t": "path", "d": d, "fill": "#fff", "fo": o}
def mirror(d):
    """Mirror simple absolute path data around x = 132 (M/L/C/H/V/Z + a with flipped sweep)."""
    toks = re.findall(r"[A-Za-z]|-?\d*\.?\d+", d)
    out, cmd, i, nums = [], None, 0, []
    res = []
    while i < len(toks):
        t = toks[i]
        if re.fullmatch(r"[A-Za-z]", t):
            cmd = t; res.append(t); i += 1; continue
        if cmd in "MLCQ":
            res += [str(round(264 - float(toks[i]), 2)), toks[i + 1]]; i += 2
        elif cmd in "lcs":
            res += [str(-float(toks[i])), toks[i + 1]]; i += 2
        elif cmd == "S":
            res += [str(round(264 - float(toks[i]), 2)), toks[i + 1]]; i += 2
        elif cmd == "H":
            res.append(str(round(264 - float(t), 2))); i += 1
        elif cmd == "h":
            res.append(str(-float(t))); i += 1
        elif cmd in "Vv":
            res.append(t); i += 1
        elif cmd == "a":
            rx, ry, rot, la, sw, dx, dy = toks[i:i + 7]
            res += [rx, ry, rot, la, str(1 - int(sw)), str(-float(dx)), dy]; i += 7
        else:
            raise ValueError(cmd)
    return " ".join(res)
def pair(*nodes):
    out = []
    for n in nodes:
        out.append(n)
        m = dict(n); m["d"] = mirror(n["d"]); out.append(m)
    return out
def panel(d): return {"t": "path", "d": d, "fill": "$jacket"}
OPEN = "M99 27C100 45 104 60 110 74L116 110H32v-9a72 72 0 0 1 67-74Z"
VNECK = "M99 27L120 110H32v-9a72 72 0 0 1 67-74Z"
def circ(cx, cy, r, fill, fo=None):
    n = {"t": "circle", "cx": cx, "cy": cy, "r": r, "fill": fill}
    if fo is not None: n["fo"] = fo
    return n
jacket_parts = {
    "blazer": pair(panel(OPEN),
                   SHADE("M99 27C100 45 104 60 110 74L94 58 84 36Z", 0.18),
                   SHADE("M84 36L94 58 90 47Z", 0.12),
                   LIGHT("M60 92h20v3H60Z", 0.3)),
    "denim": pair(panel(OPEN),
                  SHADE("M99 27L84 33 92 52 103 47Z", 0.22),
                  SHADE("M56 60h24v18H56Z", 0.12), SHADE("M56 58h24v6H56Z", 0.2),
                  LIGHT("M68 80h1.5v30H68Z", 0.35), LIGHT("M32 99h84v1.5H32Z", 0.3)),
    "bomber": pair(panel(OPEN),
                   SHADE("M99 27C100 36 103 44 108 50L101 55C95 46 92 37 91 29Z", 0.3),
                   SHADE("M32 103h84v7H32Z", 0.25),
                   LIGHT("M110 74l6 36h-3l-6-35Z", 0.5),
                   SHADE("M62 66l14-4 1 2-14 4Z", 0.3)),
    "openHoodie": pair(panel(OPEN),
                       LIGHT("M112 50h2v26h-2Z", 0.9),
                       SHADE("M66 84h30v18H66Z", 0.1)) + [
                       {"t": "path", "fill": "$jacket", "d": "M86 25C84 46 104 60 132 60s48-14 46-35c-10 13-28 21-46 21S96 38 86 25Z"},
                       SHADE("M86 25C84 46 104 60 132 60s48-14 46-35c-10 13-28 21-46 21S96 38 86 25Z", 0.12)],
    "cardigan": pair(panel(VNECK),
                     LIGHT("M99 27L120 110h-5L95 30Z", 0.3),
                     SHADE("M32 103h88v7H32Z", 0.15)) + [
                     circ(111, 76, 2.2, "#fff", 0.75), circ(115, 92, 2.2, "#fff", 0.75)],
    "leather": pair(panel(OPEN),
                    SHADE("M99 27C100 45 104 60 110 74L88 56 80 33Z", 0.32),
                    LIGHT("M58 52c10-10 22-16 32-19l-1 5c-11 3-21 9-30 16Z", 0.15)) + [
                    {"t": "path", "d": "M107 60l2.5-.6 6.5 50.6h-2.6Z", "fill": "#C9CED6"}],
}
parts["jacket"] = jacket_parts

# Insert the jacket slot right after the clothing group in the base.
base = parts["base"]["default"]
for i, n in enumerate(base):
    if n.get("t") == "g" and any(c.get("name") == "clothing" for c in n.get("c", [])):
        base.insert(i + 1, {"t": "g", "tx": 0, "ty": 170, "c": [{"t": "slot", "name": "jacket"}]})
        break
else:
    raise SystemExit("clothing slot not found")


# ---------------------------------------------------------------------------
# Face + head: Vecteezy art.
# Avatar art: Vecteezy.com ("Set of diverse people avatars, colorful cartoon
# portraits", free license, commercial use with attribution to Vecteezy.com).
# Taken from the front-facing portraits only (top row 1-4, bottom row 1 and 3):
# head with ears, inner-ear shading, neck shadow (female: portrait 2, male:
# portrait 3), and eyes, eyebrows, nose and mouth of each portrait. Colors are
# replaced by placeholders so they follow our skin tones and hair colors:
# $skin, $shade (ear / nose / neck shading), $mouth, $brow.
# Only the shapes listed here go into the parts file; the SVG stays outside
# the repo.
# ---------------------------------------------------------------------------
INK = "#14110F"
def P(d, fill, fo=None):
    n = {"t": "path", "d": d, "fill": fill}
    if fo is not None: n["fo"] = fo
    return n
def C(cx, cy, r, fill, fo=None):
    n = {"t": "circle", "cx": round(cx, 2), "cy": round(cy, 2), "r": r, "fill": fill}
    if fo is not None: n["fo"] = fo
    return n
def mirrored(nodes):
    out = []
    for n in nodes:
        m = dict(n)
        if "d" in m: m["d"] = mirror(m["d"])
        if "cx" in m: m["cx"] = round(264 - m["cx"], 2)
        out.append(m)
    return out
def both(*nodes):
    return list(nodes) + mirrored(nodes)
def group(dx, dy, nodes):
    return [{"t": "g", "tx": -dx, "ty": -dy, "c": nodes}]
def f2(v): return f"{v:.2f}".rstrip("0").rstrip(".")



K = 0.427                              # source units -> art units (no distortion)
CHIN_Y = 186.0                         # chin line in the art (above the collar)

def vz_load(path):
    svg = open(path, encoding="utf-8").read()
    body = svg[svg.index("</defs>"):]
    return [re.search(r' d="([^"]*)"', a).group(1) for a in re.findall(r"<path ([^>]*)/>", body)]
VZ = vz_load(vz_svg)
if len(VZ) != 218:
    raise SystemExit(f"unexpected avatars.svg: {len(VZ)} shapes (expected 218)")

def vz_points(d, n=12):
    """Outline points of an absolute M/L/C/Z path (cubics sampled)."""
    toks = re.findall(r"[MLCZ]|-?\d+\.?\d*", d)
    pts, cur, cmd, i = [], None, None, 0
    while i < len(toks):
        if toks[i] in "MLCZ":
            cmd = toks[i]; i += 1
            if cmd == "Z": continue
        if cmd in "ML":
            cur = (float(toks[i]), float(toks[i + 1])); pts.append(cur); i += 2
        elif cmd == "C":
            c = [cur] + [(float(toks[i + k]), float(toks[i + k + 1])) for k in (0, 2, 4)]; i += 6
            for s_ in range(1, n + 1):
                u = s_ / n; w = ((1 - u) ** 3, 3 * u * (1 - u) ** 2, 3 * u * u * (1 - u), u ** 3)
                pts.append((sum(w[k] * c[k][0] for k in range(4)), sum(w[k] * c[k][1] for k in range(4))))
            cur = c[3]
        else:
            i += 1
    return pts
def vz_box(i):
    p = vz_points(VZ[i]); xs = [a for a, _ in p]; ys = [b for _, b in p]
    return min(xs), min(ys), max(xs), max(ys)
def vz_center(i):
    x0, y0, x1, y1 = vz_box(i); return (x0 + x1) / 2, (y0 + y1) / 2
def vz_xform(d, fx, fy):
    toks = re.findall(r"[MLCZ]|-?\d+\.?\d*", d); out, i = [], 0
    while i < len(toks):
        if toks[i] in "MLCZ": out.append(toks[i]); i += 1; continue
        out.append(f"{f2(fx(float(toks[i])))} {f2(fy(float(toks[i + 1])))}"); i += 2
    return " ".join(out).replace(" M ", " M").rstrip()
def vz_symmetric(i, axis):
    """Left half of a shape mirrored around `axis` (source x), as points."""
    pts = vz_points(VZ[i], 16)
    n = len(pts)
    left = [p[0] <= axis for p in pts]
    start = next(k for k in range(n) if left[k] and not left[k - 1])
    run, k = [], start
    while left[k % n] and len(run) < n:
        run.append(pts[k % n]); k += 1
    def cross(a, b):
        t = (axis - a[0]) / (b[0] - a[0]); return (axis, a[1] + t * (b[1] - a[1]))
    run = [cross(pts[start - 1], pts[start])] + run + [cross(pts[(k - 1) % n], pts[k % n])]
    return run + [(2 * axis - x, y) for x, y in reversed(run)]
def poly(pts, fx, fy):
    return "M" + "L".join(f"{f2(fx(x))} {f2(fy(y))}" for x, y in pts) + "Z"

# Portraits: shape indices in avatars.svg (front-facing ones only).
PORTRAITS = {
    "p1": dict(eyes=(19, 20), brows=(21, 22), nose=23, mouth=14, teeth=True),
    "p2": dict(eyes=(45, 42), lashes=(44, 41), brows=(46, 43), nose=39, mouth=40),
    "p3": dict(eyes=(63, 65), brows=(62, 64), nose=60, mouth=61),
    "p4": dict(eyes=(94, 92), brows=(93, 91), nose=97, mouth=98),
    "p6": dict(eyes=(126, 128), brows=(127, 129), nose=133, mouth=134, teeth=True),
    "p8": dict(eyes=(163, 165), brows=(164, 166), nose=167, mouth=168, teeth=True),
}
for p in PORTRAITS.values():
    (lx, ly), (rx, ry) = vz_center(p["eyes"][0]), vz_center(p["eyes"][1])
    p["mid"], p["ey"], p["eye_l"], p["eye_r"] = (lx + rx) / 2, (ly + ry) / 2, (lx, ly), (rx, ry)
# Heads at the source's own proportions: female = top-row portrait 2, male =
# top-row portrait 3: (head shape, left inner-ear shading, neck shadow,
# mirror axis, portrait, forehead line y, forehead half width). The source
# head is cut at the hairline, so the skull above it is completed as a
# smooth cap of the source's forehead width, high enough that the eyes sit
# halfway down the head (as in the source portraits).
HEADS = {"f": dict(head=36, ear=38, neck=35, axis=1526.0, portrait="p2", yc=410.0, rx=105.5),
         "m": dict(head=57, ear=59, neck=56, axis=2405.0, portrait="p3", yc=330.0, rx=108.0)}
for h in HEADS.values():
    h["chin"] = vz_box(h["head"])[3]
    h["ey"] = PORTRAITS[h["portrait"]]["ey"]
    h["top"] = h["ey"] - (h["chin"] - h["ey"])          # eyes halfway down the head
    h["fy"] = (lambda hh: lambda y: CHIN_Y + (y - hh["chin"]) * K)(h)
    h["fx"] = (lambda hh: lambda x: 132 + (x - hh["axis"]) * K)(h)
EYE_Y = {g: h["fy"](h["ey"]) for g, h in HEADS.items()}

def fx_of(p): return lambda x: 132 + (x - p["mid"]) * K
def fy_of(p, g): return lambda y: EYE_Y[g] + (y - p["ey"]) * K
def vz_part(p, i, fill, g):
    return P(vz_xform(VZ[i], fx_of(p), fy_of(p, g)), fill)

# Closed eye: the thin smile line of portrait 3 (shape 61), eye-sized.
LINE = VZ[61]; LCX, LCY = vz_center(61)
def closed_eye(p, side, up, g):
    ex, ey = p["eye_" + side]; s_ = 0.34; flip = -1 if up else 1
    return P(vz_xform(LINE, lambda x: fx_of(p)(ex + (x - LCX) * s_),
                      lambda y: fy_of(p, g)(ey + 1 + (y - LCY) * s_ * flip)), INK)
def eyes_of(p, mode, g):
    nodes = []
    for side, i in zip(("l", "r"), p["eyes"]):
        if mode == "closed" or (mode == "wink" and side == "l"):
            nodes.append(closed_eye(p, side, mode == "wink", g))
        else:
            nodes.append(vz_part(p, i, INK, g))
    if mode == "open":
        nodes += [vz_part(p, i, INK, g) for i in p.get("lashes", ())]
    elif mode == "wink" and p.get("lashes"):
        nodes.append(vz_part(p, p["lashes"][1], INK, g))
    return nodes
def brows_of(p, g): return [vz_part(p, i, "$brow", g) for i in p["brows"]]
def mouth_of(p, g): return [vz_part(p, p["mouth"], "#FFFFFF" if p.get("teeth") else "$mouth", g)]

# Presets: (eyes portrait, eye mode, brows portrait, mouth portrait) per gender.
PRESETS = {
    "friendly":   {"f": ("p2", "open", "p2", "p2"), "m": ("p3", "open", "p3", "p2")},
    "calm":       {"f": ("p4", "open", "p4", "p4"), "m": ("p1", "open", "p3", "p4")},
    "confident":  {"f": ("p8", "open", "p8", "p3"), "m": ("p1", "open", "p1", "p3")},
    "cheerful":   {"f": ("p8", "open", "p8", "p8"), "m": ("p1", "open", "p1", "p1")},
    "focused":    {"f": ("p2", "open", "p4", "p3"), "m": ("p3", "open", "p1", "p3")},
    "happy":      {"f": ("p6", "open", "p6", "p6"), "m": ("p3", "open", "p3", "p6")},
    "wink":       {"f": ("p2", "wink", "p2", "p4"), "m": ("p3", "wink", "p3", "p2")},
    "thoughtful": {"f": ("p4", "open", "p2", "p2"), "m": ("p3", "open", "p1", "p4")},
    "serious":    {"f": ("p4", "open", "p4", "p3"), "m": ("p3", "open", "p3", "p3")},
    "relaxed":    {"f": ("p4", "closed", "p4", "p4"), "m": ("p3", "closed", "p3", "p2")},
}
face = {"eyes": {}, "eyebrows": {}, "mouth": {}, "nose": {}}
for name, by_g in PRESETS.items():
    for g, (ep, mode, bp, mp) in by_g.items():
        face["eyes"][f"{name}-{g}"] = group(76, 90, eyes_of(PORTRAITS[ep], mode, g))
        face["eyebrows"][f"{name}-{g}"] = group(76, 82, brows_of(PORTRAITS[bp], g))
        face["mouth"][f"{name}-{g}"] = group(78, 134, mouth_of(PORTRAITS[mp], g))
NOSE = {"f": "p2", "m": "p3"}
for g, pn in NOSE.items():
    p = PORTRAITS[pn]
    face["nose"][f"default-{g}"] = group(104, 122, [vz_part(p, p["nose"], "$shade", g)])
parts.update(face)

def neck_rect(g):
    """Plain neck behind everything (outfits draw over its lower part)."""
    h = HEADS[g]; fx, fy, axis = h["fx"], h["fy"], h["axis"]
    nx0, ny0, nx1, _ = vz_box(h["neck"])
    half = (nx1 - nx0) / 2
    return P(f"M{f2(fx(axis - half))} {f2(fy(ny0) - 6)}H{f2(fx(axis + half))}V212H{f2(fx(axis - half))}Z", "$skin")

def head_part(g, covered=False):
    """covered: ears trimmed to the face edge (under a hijab / ear-flap hat)."""
    h = HEADS[g]; fx, fy, axis = h["fx"], h["fy"], h["axis"]
    rx, ry, yc = h["rx"] * K, (h["yc"] - h["top"]) * K, fy(h["yc"])
    cap = f"M{f2(132 - rx)} {f2(yc)}A{f2(rx)} {f2(ry)} 0 0 1 {f2(132 + rx)} {f2(yc)}V{f2(yc + 12)}H{f2(132 - rx)}Z"
    ear_l = P(vz_xform(VZ[h["ear"]], fx, fy), "$shade")
    ear_r = P(vz_xform(VZ[h["ear"]], lambda x: fx(2 * axis - x), fy), "$shade")
    return [P(poly(vz_symmetric(h["neck"], axis), fx, fy), "$shade"),
            P(cap, "$skin"),
            P(poly([(min(max(x, axis - h["rx"]), axis + h["rx"]) if covered else x, y)
                    for x, y in vz_symmetric(h["head"], axis)], fx, fy), "$skin")] + ([] if covered else [ear_l, ear_r])

# ---------------------------------------------------------------------------
# Re-fit the Avataaars hair, hijab, turban, hats, glasses and beards to each
# head: one scale + move per gender that maps the Avataaars head (skull top
# y 36, chin y 186, half width 56 around x 132) onto the Vecteezy head.
# ---------------------------------------------------------------------------
def fit_group(g, nodes):
    h = HEADS[g]
    top = h["fy"](h["top"])
    sx = h["rx"] * K / 56
    sy = (CHIN_Y - top) / (186 - 36)
    return {"t": "g", "only": g, "tx": round(132 * (1 - sx), 3), "ty": round(top - 36 * sy, 3),
            "sx": round(sx, 4), "sy": round(sy, 4), "c": nodes}

parts["head"] = {g: head_part(g) for g in ("f", "m")}   # see also the Vecteezy hair heads below
parts["head"].update({f"{g}-covered": head_part(g, covered=True) for g in ("f", "m")})

# ---------------------------------------------------------------------------
# Hair and outfits: Vecteezy art (front-facing portraits; the spiky hair is
# from top-row portrait 5). Each portrait is mapped onto our female / male
# head by its own head: same center, chin, width and height. Hair is split
# like in the source into the part behind the head and the part in front;
# with Vecteezy hair the head is that portrait's own head (cut at its
# hairline, made symmetric), so the hair sits exactly as in the source.
# Outfits are drawn behind the head with the portrait's own neck.
# Colors: $hair / $hairShade, $clothes / $clothesShade / $clothesDark; the
# white tops, collars and the tie keep their colors.
# ---------------------------------------------------------------------------
VZ_PORTRAIT = {  # head shape, neck shape, bottom edge of the portrait
    "p1": (11, 9, 802), "p2": (36, 34, 802), "p3": (57, 55, 802), "p4": (87, 85, 802),
    "p5": (109, None, 802), "p6": (123, 121, 1633), "p8": (162, 159, 1633)}
VZ_TWEAK = {"p5": (4133.0, 1.08)}   # 3/4 view: center between face and head, a bit wider
def vz_map(pn, g):
    """Source -> art for portrait pn on head g (shapes cut at the portrait's
    bottom edge are extended downwards, past the crop circle)."""
    hi, _, bottom = VZ_PORTRAIT[pn]
    x0, y0, x1, y1 = vz_box(hi)
    gx0, gy0, gx1, gy1 = vz_box(HEADS[g]["head"])
    sx, sy = (gx1 - gx0) / (x1 - x0), (gy1 - gy0) / (y1 - y0)
    ax, wide = VZ_TWEAK.get(pn, ((x0 + x1) / 2, 1.0))
    fx = lambda x: 132 + (x - ax) * K * sx * wide
    fy = lambda y: CHIN_Y + (y - y1 + (60 if y >= bottom - 1 else 0)) * K * sy
    return fx, fy, ax
def vz_shapes(pn, g, items):
    fx, fy, _ = vz_map(pn, g)
    return [P(vz_xform(VZ[i], fx, fy), fill) for i, fill in items]
def per_head(fn):
    return [{"t": "g", "only": g, "c": fn(g)} for g in ("f", "m")]

H, HS = "$hair", "$hairShade"
VZ_HAIR = {   # id: (portrait, behind the head, in front, own head?)
    "vzCurly":     ("p1", [], [(15, H), (16, HS), (17, HS), (18, HS)], False),
    "vzBob":       ("p2", [(25, H), (26, HS), (27, HS)], [], True),
    "vzSideSwept": ("p3", [], [(66, H)] + [(i, HS) for i in range(67, 73)], True),
    "vzLongWavy":  ("p4", [(75, H), (76, HS)], [(88, HS), (89, HS), (90, HS)], True),
    "vzSpiky":     ("p5", [], [(110, H), (111, HS)], False),
    "vzBun":       ("p6", [], [(131, H), (132, H)], True),
}
C_, CS, CD = "$clothes", "$clothesShade", "$clothesDark"
VZ_OUTFIT = {  # id: (portrait, shapes behind the neck)
    "vzHoodie":     ("p1", [(1, C_), (2, CD), (3, CS), (4, CS), (5, "#FFFFFF"), (7, "#FFFFFF")]),
    "vzBlazer":     ("p2", [(28, C_), (29, CS), (30, CS), (31, CD), (32, "#FAFDFD"), (33, "#DCE5EB")]),
    "vzSuit":       ("p3", [(48, C_), (49, "#FEFFFF"), (50, "#BFC6D1"), (51, "#BFC6D1"), (52, "#181D27"),
                            (53, CS), (54, CS)]),
    "vzTurtleneck": ("p4", [(77, C_)] + [(i, CS) for i in range(78, 85)]),
    "vzTop":        ("p8", [(158, C_)]),
}
parts["vzBack"], parts["vzFront"], parts["outfitBack"] = {}, {}, {}
for hid, (pn, back, front, own_head) in VZ_HAIR.items():
    if back: parts["vzBack"][hid] = per_head(lambda g: vz_shapes(pn, g, back))
    if front: parts["vzFront"][hid] = per_head(lambda g: vz_shapes(pn, g, front))
    for g in ("f", "m"):
        h = HEADS[g]
        nodes = head_part(g)
        if own_head:      # the portrait's head instead of ours + skull cap
            fx, fy, ax = vz_map(pn, g)
            nodes = [nodes[0], P(poly(vz_symmetric(VZ_PORTRAIT[pn][0], ax), fx, fy), "$skin")] + nodes[3:]
        else:             # our head without the skull cap
            nodes = [nodes[0]] + nodes[2:]
        parts["head"][f"{g}-{hid}"] = nodes
for oid, (pn, shapes) in VZ_OUTFIT.items():
    neck = VZ_PORTRAIT[pn][1]
    parts["outfitBack"][oid] = per_head(lambda g: vz_shapes(pn, g, shapes + [(neck, "$skin")]))
    parts["clothing"][oid] = []

BODY = "M115 150V199h-11a72 72 0 0 0-72 72v9h200v-9a72 72 0 0 0-72-72h-11V150Z"
def slot_group(name):
    for n in base:
        if n.get("t") == "g" and any(c.get("name") == name for c in n.get("c", [])):
            return n
    raise SystemExit(f"{name} slot not found")
face_slots = [slot_group(n) for n in ("mouth", "nose", "eyes", "eyebrows")]
hair_slots = [slot_group(n) for n in ("top", "facialHair", "accessories")]
# Hair styles that frame the face get a fill behind the head in the shape of
# the old (wider) Avataaars jaw, so there is no gap between hair and face.
FRAMING = ["straight01", "longButNotTooLong", "straight02", "straightAndStrand", "curvy", "bob",
           "bigHair", "miaWallace", "fro", "froBand", "curly", "dreads", "frida", "hijab"]
# (also covers the old ear openings, x 64..76 / 188..200).
BEHIND = "M64 84V140L77 146C81 164 93 177 108 184V196H156V184C171 177 183 164 187 146L200 140V84Z"
parts["hairBack"] = {t: [P(BEHIND, "$hat" if t == "hijab" else "$hair")]
                     for t in FRAMING if t in parts["top"]}
parts["body"] = {"default": [P(BODY, "$skin")], "vz": []}
base[:] = ([{"t": "slot", "name": "body"}]
           + [fit_group(g, [{"t": "slot", "name": "hairBack"}]) for g in ("f", "m")]
           + [{"t": "slot", "name": "vzBack"}]
           + per_head(lambda g: [neck_rect(g)])
           + [{"t": "slot", "name": "outfitBack"}]
           + [{"t": "slot", "name": "head"}, slot_group("clothing"), slot_group("jacket")]
           + [{"t": "slot", "name": "vzFront"}]
           + face_slots
           + [fit_group(g, hair_slots) for g in ("f", "m")])

meta = {
    "source": "Avataaars by Pablo Stanley (https://avataaars.com/), free for personal and commercial use.",
    "via": "@dicebear/avataaars 9.4.2 component templates (code MIT, Copyright (c) 2024 Florian Koerner).",
    "earrings": "StudyVerse additions.",
    "jacket": "StudyVerse additions.",
    "face": "Head, ears, neck shading, eyes, eyebrows, nose, mouth, the vz* hair styles and the vz* outfits: Vecteezy.com (Set of diverse people avatars, colorful cartoon portraits; free license with attribution).",
}
json.dump({"meta": meta, "parts": parts, "gradients": gradients}, open(out, "w"), separators=(",", ":"))
print("fills:", sorted(f for f in fills if not f.startswith("#")))
print("gradients:", list(gradients))
print({k: len(v) for k, v in parts.items()})
print("bytes:", os.path.getsize(out))
