//
//  measure_fits.swift
//  StudyVerse tools
//
//  Adds "fits" to avataaars-parts.json: for every hair / headwear part (and
//  "none" = bald) and each head ("-f" / "-m"), the circle (cx, cy, r in the
//  280 x 280 art space) the avatar is cropped to. Framed like the Vecteezy
//  portraits: the circle reaches the bottom of the art (chest), with space
//  above the hair; wide hair still fits.
//
//  Not built on its own: run_measure.sh puts SVGPathParser from
//  StudyVerse/Avataaars/AvataaarsRenderer.swift in front of this file, so the
//  shapes are measured with exactly the parser the app uses.
//

/// Collects outline points of every shape (sampled along the real path).
/// Points map as x -> ax * x + bx, y -> ay * y + by (groups may move and
/// scale); groups marked "only" for the other head ("f" / "m") are skipped.
struct Map { var ax = 1.0, bx = 0.0, ay = 1.0, by = 0.0
    func apply(_ p: CGPoint) -> CGPoint { CGPoint(x: ax * p.x + bx, y: ay * p.y + by) }
    func entering(_ n: [String: Any]) -> Map {
        var m = self
        m.bx += ax * ((n["tx"] as? Double) ?? 0); m.by += ay * ((n["ty"] as? Double) ?? 0)
        m.ax *= (n["sx"] as? Double) ?? 1; m.ay *= (n["sy"] as? Double) ?? 1
        return m
    }
}
func pts(_ v: Any, _ m: Map, _ g: String, _ out: inout [CGPoint]) {
    if let list = v as? [Any] { list.forEach { pts($0, m, g, &out) }; return }
    guard let n = v as? [String: Any] else { return }
    if let only = n["only"] as? String, only != g { return }
    let m2 = m.entering(n)
    if let d = n["d"] as? String {
        let p = SVGPathParser.path(from: d)
        for i in 0...200 { let t = Double(i) / 200
            if let q = p.trimmedPath(from: 0, to: max(t, 0.0001)).currentPoint { out.append(m2.apply(q)) } }
    }
    if let cx = n["cx"] as? Double, let cy = n["cy"] as? Double, let r = n["r"] as? Double {
        out += [CGPoint(x: cx - r, y: cy), CGPoint(x: cx + r, y: cy), CGPoint(x: cx, y: cy - r)].map(m2.apply)
    }
    if let c = n["c"] { pts(c, m2, g, &out) }
}
/// The map in front of a slot in the base, for head g.
func slotMap(_ v: Any, _ name: String, _ m: Map, _ g: String) -> Map? {
    if let list = v as? [Any] {
        for x in list { if let t = slotMap(x, name, m, g) { return t } }
        return nil
    }
    guard let n = v as? [String: Any] else { return nil }
    if let only = n["only"] as? String, only != g { return nil }
    if n["t"] as? String == "slot" { return n["name"] as? String == name ? m : nil }
    let m2 = m.entering(n)
    return n["c"].flatMap { slotMap($0, name, m2, g) }
}
let j = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))) as! [String: Any]
let parts = j["parts"] as! [String: [String: Any]]
let base = parts["base"]!["default"]!
let start = Map(bx: 8)          // the renderer shifts the base by +8
let bottom = 280.0              // bottom edge of the art (chest)
var fits: [String: [Double]] = [:]
for g in ["f", "m"] {
    let headMap = slotMap(base, "head", start, g)!
    let topMap = slotMap(base, "top", start, g)!
    // Vecteezy hair: drawn unscaled, behind and in front of the head.
    let vzMaps = ["vzBack", "vzFront"].map { ($0, slotMap(base, $0, start, g)!) }
    var keys = Set(parts["top"]!.keys).union(parts["vzBack"]!.keys).union(parts["vzFront"]!.keys)
    keys.insert("none")
    for k in keys.sorted() {
        // Head (below y 190 is neck/body); Vecteezy hair has its own head.
        var head: [CGPoint] = []
        pts(parts["head"]!["\(g)-\(k)"] ?? parts["head"]![g]!, headMap, g, &head)
        head = head.filter { $0.y < 190 }
        var top: [CGPoint] = []
        if let v = parts["top"]![k] { pts(v, topMap, g, &top) }
        for (slot, m) in vzMaps { if let v = parts[slot]![k] { pts(v, m, g, &top) } }
        // Framed like the source portraits: the circle reaches the bottom of
        // the art (chest), the head sits in the upper part with some space
        // above it, and wide hair still fits.
        let all = head + top.filter { $0.y < 190 }
        let topY = all.map(\.y).min()! - 28
        var r = (bottom - topY) / 2
        let halfWidth = all.map { abs($0.x - 140) }.max()! * 1.06
        r = max(r, halfWidth)
        fits["\(k)-\(g)"] = [140, ((bottom - r) * 10).rounded() / 10, (r * 10).rounded() / 10]
    }
}
print("fits", fits.count, "e.g. none-f", fits["none-f"]!, "none-m", fits["none-m"]!)
var json = j
json["fits"] = fits
let out = try! JSONSerialization.data(withJSONObject: json, options: [.sortedKeys])
try! out.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
print("written", out.count)
