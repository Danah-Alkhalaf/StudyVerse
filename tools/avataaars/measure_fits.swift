//
//  measure_fits.swift
//  StudyVerse tools
//
//  Adds "fits" to avataaars-parts.json: for every hair / headwear part (and
//  "none" = bald), the circle (cx, cy, r in the 280 x 280 art space) that
//  holds the whole head, that part and the top of the shoulders, plus 6%
//  padding. AvataaarsCanvas crops to that circle, so every avatar is centered
//  with even padding.
//
//  Not built on its own: run_measure.sh puts SVGPathParser from
//  StudyVerse/Avataaars/AvataaarsRenderer.swift in front of this file, so the
//  shapes are measured with exactly the parser the app uses.
//

/// Collects outline points of every shape (sampled along the real path).
/// x maps as a * x + b (groups may translate and scale horizontally), y as y + dy.
func pts(_ v: Any, _ a: Double, _ b: Double, _ dy: Double, _ out: inout [CGPoint]) {
    if let list = v as? [Any] { list.forEach { pts($0, a, b, dy, &out) }; return }
    guard let n = v as? [String: Any] else { return }
    let b2 = b + a * ((n["tx"] as? Double) ?? 0), dy2 = dy + ((n["ty"] as? Double) ?? 0)
    let a2 = a * ((n["sx"] as? Double) ?? 1)
    if let d = n["d"] as? String {
        let p = SVGPathParser.path(from: d)
        // sample the real outline (flatten by trimming)
        for i in 0...200 { let t = Double(i) / 200
            if let q = p.trimmedPath(from: 0, to: max(t, 0.0001)).currentPoint { out.append(CGPoint(x: a2 * q.x + b2, y: q.y + dy2)) } }
    }
    if let cx = n["cx"] as? Double, let cy = n["cy"] as? Double, let r = n["r"] as? Double {
        out += [CGPoint(x: a2 * (cx - r) + b2, y: cy + dy2), CGPoint(x: a2 * (cx + r) + b2, y: cy + dy2),
                CGPoint(x: a2 * cx + b2, y: cy - r + dy2)]
    }
    if let c = n["c"] { pts(c, a2, b2, dy2, &out) }
}
/// The transform (a, b, dy) in front of a slot in the base.
func slotTransform(_ v: Any, _ name: String, _ a: Double, _ b: Double, _ dy: Double) -> (Double, Double, Double)? {
    if let list = v as? [Any] {
        for x in list { if let t = slotTransform(x, name, a, b, dy) { return t } }
        return nil
    }
    guard let n = v as? [String: Any] else { return nil }
    if n["t"] as? String == "slot" { return n["name"] as? String == name ? (a, b, dy) : nil }
    let b2 = b + a * ((n["tx"] as? Double) ?? 0), dy2 = dy + ((n["ty"] as? Double) ?? 0)
    let a2 = a * ((n["sx"] as? Double) ?? 1)
    return n["c"].flatMap { slotTransform($0, name, a2, b2, dy2) }
}
let j = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))) as! [String: Any]
let parts = j["parts"] as! [String: [String: Any]]
let base = parts["base"]!["default"]!
// Final coordinates: the renderer shifts the base by +8. Below y 190 is neck/body.
var head: [CGPoint] = []; pts(base, 1, 8, 0, &head)
let (ha, hb, hdy) = slotTransform(base, "head", 1, 8, 0)!
pts(parts["head"]!["f"]!, ha, hb, hdy, &head)
head = head.filter { $0.y < 190 }
let (ta, tb, tdy) = slotTransform(base, "top", 1, 8, 0)!
var tops: [String: [CGPoint]] = [:]
for (k, v) in parts["top"]! { var p: [CGPoint] = []; pts(v, ta, tb, tdy, &p); tops[k] = p.filter { $0.y < 190 } }
func fit(_ sets: [[CGPoint]], cx: Double) -> (Double, Double) {
    var best = (1e9, 0.0)
    for cy in stride(from: 90.0, through: 170.0, by: 0.5) {
        let r = sets.flatMap { $0 }.map { hypot($0.x - cx, $0.y - cy) }.max()!
        if r < best.0 { best = (r, cy) }
    }
    return best
}
// Shoulder line that must show: neck base + top of both shoulders.
let shoulders = [CGPoint(x: 140, y: 262), CGPoint(x: 72, y: 242), CGPoint(x: 208, y: 242)]
var fits: [String: [Double]] = [:]
var keys = Array(tops.keys); keys.append("none")
for k in keys.sorted() {
    let f = fit([head, tops[k] ?? [], shoulders], cx: 140)
    let r = f.0 * 1.06                                   // even padding
    fits[k] = [140, f.1, (r * 10).rounded() / 10]
    print(k, "cy", f.1, "R", fits[k]![2])
}
var json = j
json["fits"] = fits
let out = try! JSONSerialization.data(withJSONObject: json, options: [.sortedKeys])
try! out.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
print("written", out.count)
