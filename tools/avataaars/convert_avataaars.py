"""Convert @dicebear/avataaars component templates into a compact JSON node
tree for StudyVerse's native renderer (StudyVerse/Avataaars/).

Usage: python3 -I convert_avataaars.py <package/lib> <out.json>
See README.md in this folder for the full steps."""
import json, re, sys, os
import xml.etree.ElementTree as ET

lib, out = sys.argv[1], sys.argv[2]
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
L, R, Y = 72, 192, 135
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
# StudyVerse face (own art), simple flat style: small dark oval eyes with a
# tiny highlight, short dark brows, a small soft nose, a small closed smile
# (a little top teeth for "bright"), soft cheeks; female ("f") and male ("m")
# versions. Drawn in head coordinates and wrapped in a group that cancels the
# slot offset in the base (eyes 76,90 / eyebrows 76,82 / mouth 78,134 /
# nose 104,122). Colors: $brow (hair color, darker), $lip, $skin.
# The face is mirrored around x = 132.
# ---------------------------------------------------------------------------
INK = "#2A1F22"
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


# --- eyes (left eye center EX, EY; outer corner on the left) ---
EX, EY, RX, RY = 107.0, 116.0, 5.0, 6.6
def oval(cx, cy, rx, ry):
    return f"M{f2(cx - rx)} {f2(cy)}a{rx} {ry} 0 1 0 {f2(2 * rx)} 0a{rx} {ry} 0 1 0 {f2(-2 * rx)} 0Z"
def dot_eye(cx=EX, cy=EY):
    return [P(oval(cx, cy, RX, RY), INK), C(cx + 1.6, cy - 2.2, 1.45, "#FFFFFF"), C(cx - 1.5, cy + 2.4, 0.6, "#FFFFFF", 0.55)]
def lashes(g, cx=EX, cy=EY):
    if g != "f": return []
    x, y = cx - RX + 0.4, cy - 1.4
    return [P(f"M{f2(x + 0.4)} {f2(y - 0.4)}l-4.4-1.6 4 2.8Z", INK),
            P(f"M{f2(x + 1.4)} {f2(y - 2.8)}l-3.6-3 2.6 3.8Z", INK),
            P(f"M{f2(x + 3.0)} {f2(y - 4.2)}l-2-3.6 0.8 3.9Z", INK, 0.9)]
def arc_eye(cx=EX, cy=EY, up=True, g="f"):
    """Closed eye as a short curved line: up = smiling (n), else relaxed (u)."""
    w, h, t = 6.2, (3.4 if up else 2.8), 2.1
    if up:
        d = (f"M{f2(cx - w)} {f2(cy + 1)}Q{f2(cx)} {f2(cy + 1 - 2 * h)} {f2(cx + w)} {f2(cy + 1)}"
             f"Q{f2(cx)} {f2(cy + 1 - 2 * h + 2 * t)} {f2(cx - w)} {f2(cy + 1)}Z")
    else:
        d = (f"M{f2(cx - w)} {f2(cy - 0.5)}Q{f2(cx)} {f2(cy - 0.5 + 2 * h)} {f2(cx + w)} {f2(cy - 0.5)}"
             f"Q{f2(cx)} {f2(cy - 0.5 + 2 * h - 2 * t)} {f2(cx - w)} {f2(cy - 0.5)}Z")
    n = [P(d, INK)]
    if g == "f":
        y = cy + 1 if up else cy - 0.5
        n.append(P(f"M{f2(cx - w + 0.4)} {f2(y - 0.2)}l-3.4-1.6 3.2 2.6Z", INK))
    return n
def smiling_eye(g, cx=EX, cy=EY):
    """Open eye with the lower part pushed up by the cheek."""
    return dot_eye(cx, cy) + lashes(g, cx, cy) + [
        P(f"M{f2(cx - 6)} {f2(cy + 7)}V{f2(cy + 3.4)}Q{f2(cx)} {f2(cy + 0.2)} {f2(cx + 6)} {f2(cy + 3.4)}V{f2(cy + 7)}Z", "$skin")]
def soft_eye(g, cx=EX, cy=EY):
    """Relaxed upper lid."""
    return dot_eye(cx, cy) + lashes(g, cx, cy) + [
        P(f"M{f2(cx - 6)} {f2(cy - 7)}V{f2(cy - 2.6)}Q{f2(cx)} {f2(cy - 4)} {f2(cx + 6)} {f2(cy - 1.8)}V{f2(cy - 7)}Z", "$skin"),
        P(f"M{f2(cx - 5.4)} {f2(cy - 2.8)}Q{f2(cx)} {f2(cy - 4.2)} {f2(cx + 5.4)} {f2(cy - 2)}"
          f"Q{f2(cx)} {f2(cy - 3)} {f2(cx - 5.4)} {f2(cy - 1.8)}Z", INK, 0.9)]
def eyes_variant(name, g):
    if name == "open":   return both(*dot_eye(), *lashes(g))
    if name == "happy":  return both(*smiling_eye(g))
    if name == "soft":   return both(*soft_eye(g))
    if name == "closed": return both(*arc_eye(up=False, g=g))
    if name == "side":   # both eyes glance the same way (to the viewer's right)
        left = dot_eye(EX + 1.2) + lashes(g)
        right = mirrored(lashes(g)) + dot_eye(264 - EX + 1.2)
        return left + right
    if name == "wink":   # left closed (smiling), right open
        return arc_eye(up=True, g=g) + mirrored(dot_eye() + lashes(g))
    raise ValueError(name)

# --- eyebrows (left brow: outer end on the left, inner end near x 114) ---
def brow_path(g, lift=0.0, arch=0.0, knit=0.0):
    ox, ix = 96.4, 117.4
    oy, iy = 104.4 - lift, 103.2 - lift + knit
    py = 100.0 - lift - arch
    t = 3.1 if g == "f" else 4.2
    mx = (ox + ix) / 2 - 1
    return (f"M{f2(ox)} {f2(oy)}Q{f2(mx)} {f2(py - 1)} {f2(ix)} {f2(iy)}"
            f"L{f2(ix - 0.3)} {f2(iy + t)}Q{f2(mx)} {f2(py - 1 + t * 1.15)} {f2(ox + 0.7)} {f2(oy + t * 0.55)}Z")
BROWS = {
    "natural":  dict(),
    "straight": dict(arch=-1.6),
    "raised":   dict(lift=1.8, arch=0.6),
    "soft":     dict(lift=-0.4, arch=-0.8),
    "focused":  dict(lift=-0.8, arch=-1.6, knit=0.9),
}
def brows_variant(name, g):
    if name == "curious":   # left natural, right raised
        return [P(brow_path(g), "$brow"), P(mirror(brow_path(g, lift=2.0, arch=0.8)), "$brow")]
    return both(P(brow_path(g, **BROWS[name]), "$brow"))

# --- nose, cheeks, ear detail ---
def nose(g):
    n = [{"t": "g", "tx": 0, "ty": 3.4, "c": [
            P("M127.2 130.2C128.6 135.2 135.4 135.2 136.8 130.2C135.2 133 128.8 133 127.2 130.2Z", "#000", 0.22),
            P("M133.8 122.6C134.6 125.6 135.8 128 136.2 130.2C135.6 130.6 135 130.4 134.9 130C134.6 127.8 133.6 125.6 133 122.6Z", "#000", 0.08)]}]
    cheek = 0.13 if g == "f" else 0.06
    n += both(P("M91.6 137a8.6 5 0 1 0 17.2 0a8.6 5 0 1 0-17.2 0Z", "#F0806E", cheek))
    return n

# --- mouth (small, closed; "bright" shows a little top teeth) + male jaw ---
MY = 151.4
def mouth_shapes(g, w, c, cl=None, cr=None, teeth=False):
    cl = c if cl is None else cl
    cr = c if cr is None else cr
    lx, rx = 132 - w, 132 + w
    ly, ry = MY - cl * 0.5, MY - cr * 0.5
    if teeth:
        d = (f"M{f2(lx)} {f2(ly)}C{f2(132 - w * 0.4)} {f2(MY + 0.8)} {f2(132 + w * 0.4)} {f2(MY + 0.8)} {f2(rx)} {f2(ry)}"
             f"C{f2(132 + w * 0.7)} {f2(MY + 9.4)} {f2(132 - w * 0.7)} {f2(MY + 9.4)} {f2(lx)} {f2(ly)}Z")
        tooth = (f"M{f2(lx + 1.4)} {f2(ly + 0.6)}C{f2(132 - w * 0.4)} {f2(MY + 1.4)} {f2(132 + w * 0.4)} {f2(MY + 1.4)} {f2(rx - 1.4)} {f2(ry + 0.6)}"
                 f"L{f2(rx - 2.6)} {f2(ry + 2.6)}C{f2(132 + w * 0.4)} {f2(MY + 4.2)} {f2(132 - w * 0.4)} {f2(MY + 4.2)} {f2(lx + 2.6)} {f2(ly + 2.6)}Z")
        n = [P(d, "#7A3436"), P(tooth, "#FFFFFF")]
        if g == "f":
            n.append(P(f"M{f2(132 - w * 0.55)} {f2(MY + 7.2)}C{f2(132 - w * 0.2)} {f2(MY + 9.6)} {f2(132 + w * 0.2)} {f2(MY + 9.6)} {f2(132 + w * 0.55)} {f2(MY + 7.2)}"
                       f"C{f2(132 + w * 0.2)} {f2(MY + 10.8)} {f2(132 - w * 0.2)} {f2(MY + 10.8)} {f2(132 - w * 0.55)} {f2(MY + 7.2)}Z", "$lip", 0.9))
        return n
    my = MY + (cl + cr) * 0.45
    t = 2.1 if g == "f" else 1.9
    line = (f"M{f2(lx)} {f2(ly)}C{f2(132 - w * 0.45)} {f2(my)} {f2(132 + w * 0.45)} {f2(my)} {f2(rx)} {f2(ry)}"
            f"C{f2(132 + w * 0.45)} {f2(my + t)} {f2(132 - w * 0.45)} {f2(my + t)} {f2(lx)} {f2(ly)}Z")
    if g == "m":
        return [P(line, "#4A2C2C", 0.85)]
    lower = (f"M{f2(lx + 1.2)} {f2(ly + 0.6)}C{f2(132 - w * 0.45)} {f2(my + 5.2)} {f2(132 + w * 0.45)} {f2(my + 5.2)} {f2(rx - 1.2)} {f2(ry + 0.6)}"
             f"C{f2(132 + w * 0.45)} {f2(my + 1)} {f2(132 - w * 0.45)} {f2(my + 1)} {f2(lx + 1.2)} {f2(ly + 0.6)}Z")
    return [P(lower, "$lip", 0.85), P(line, "#8A3E44", 0.9)]
MOUTHS = {
    "smile":   dict(w=8.4, c=3.6),
    "soft":    dict(w=7.2, c=2.4),
    "neutral": dict(w=7.0, c=0.4),
    "bright":  dict(w=9.4, c=3.0, teeth=True),
    "smirk":   dict(w=8.0, c=2.8, cl=0.8, cr=4.4),
}

face = {"eyes": {}, "eyebrows": {}, "mouth": {}, "nose": {}}
for g in ("f", "m"):
    for name in ("open", "happy", "soft", "side", "wink", "closed"):
        face["eyes"][f"{name}-{g}"] = group(76, 90, eyes_variant(name, g))
    for name in ("natural", "straight", "raised", "soft", "focused", "curious"):
        face["eyebrows"][f"{name}-{g}"] = group(76, 82, brows_variant(name, g))
    for name, kw in MOUTHS.items():
        face["mouth"][f"{name}-{g}"] = group(78, 134, mouth_shapes(g, **kw))
    face["nose"][f"default-{g}"] = group(104, 122, nose(g))
parts.update(face)

# ---------------------------------------------------------------------------
# StudyVerse head + body: a narrower oval face (female: softer, slightly
# pointed chin; male: slightly squarer chin), smaller ears and a thinner neck.
# The head is drawn wide (same top curve as Avataaars, so every hair style,
# hijab, turban, hat, glasses and beard still lines up) and the whole head
# layer is narrowed with one horizontal scale around x = 132.
# ---------------------------------------------------------------------------
HEAD_SCALE = 0.82
HEAD_TX = round(132 * (1 - HEAD_SCALE), 2)
def narrow(nodes):
    return {"t": "g", "tx": HEAD_TX, "sx": HEAD_SCALE, "c": nodes}

EAR = "M78 105C71 102.4 66.4 108 67 117.6C67.6 127.2 71.4 134.4 78.6 133Z"
EAR_LINE = "M75.2 111.4C71.4 112.6 70.6 121.4 73.8 126.6C73 121.4 73.2 115.8 75.8 112.6Z"
# The sides follow the Avataaars face down to the ear lobes, so long hair,
# the hijab and hats frame the face without gaps; only the chin changes.
SKULL = "M132 36a56 56 0 0 0-56 56V132"
JAW = {
    "f": "C77.4 155 93 175.4 113.6 187.2Q132 196.6 150.4 187.2C171 175.4 186.6 155 188 132",
    "m": "C77.6 157 85 173 103.6 184.6Q132 199.6 160.4 184.6C179 173 186.4 157 188 132",
}
def head_part(g):
    return (both(P(EAR, "$skin")) + both(P(EAR_LINE, "#000", 0.12))
            + [P(SKULL + JAW[g] + "V92a56 56 0 0 0-56-56Z", "$skin")])
parts["head"] = {g: head_part(g) for g in ("f", "m")}

BODY = "M115 150V199h-11a72 72 0 0 0-72 72v9h200v-9a72 72 0 0 0-72-72h-11V150Z"
NECK_SHADE = "M115 176H149V196.6C141 201.2 123 201.2 115 196.6Z"
def slot_group(name):
    for n in base:
        if n.get("t") == "g" and any(c.get("name") == name for c in n.get("c", [])):
            return n
    raise SystemExit(f"{name} slot not found")
face_slots = [slot_group(n) for n in ("mouth", "nose", "eyes", "eyebrows", "top", "facialHair", "accessories")]
base[:] = [P(BODY, "$skin"), P(NECK_SHADE, "#000", 0.1),
           narrow([{"t": "slot", "name": "head"}]),
           slot_group("clothing"), slot_group("jacket"),
           narrow(face_slots)]
parts["earrings"] = {k: [narrow(v)] for k, v in parts["earrings"].items()}

meta = {
    "source": "Avataaars by Pablo Stanley (https://avataaars.com/), free for personal and commercial use.",
    "via": "@dicebear/avataaars 9.4.2 component templates (code MIT, Copyright (c) 2024 Florian Koerner).",
    "earrings": "StudyVerse additions.",
    "jacket": "StudyVerse additions.",
    "face": "StudyVerse additions (head shape, eyes, eyebrows, nose, mouth).",
}
json.dump({"meta": meta, "parts": parts, "gradients": gradients}, open(out, "w"), separators=(",", ":"))
print("fills:", sorted(f for f in fills if not f.startswith("#")))
print("gradients:", list(gradients))
print({k: len(v) for k, v in parts.items()})
print("bytes:", os.path.getsize(out))
