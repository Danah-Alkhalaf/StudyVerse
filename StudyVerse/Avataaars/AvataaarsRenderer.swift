//
//  AvataaarsRenderer.swift
//  StudyVerse
//
//  Branch: Avatar-Customization
//  Owner: Maira Zaman
//
//  Draws an Avataaars avatar natively with SwiftUI Canvas, fully offline.
//
//  Art: "Avataaars" by Pablo Stanley (https://avataaars.com/), free for
//  personal and commercial use. The part shapes in avataaars-parts.json were
//  converted from the @dicebear/avataaars 9.4.2 templates
//  (code MIT License, Copyright (c) 2024 Florian Körner, https://www.dicebear.com).
//  Avatar art: Vecteezy.com. The head, ears, skin shading, eyes, eyebrows,
//  nose, mouths, the "vz…" hair styles and the "vz…" outfits come from Vecteezy's "Set of diverse people avatars,
//  colorful cartoon portraits" (free license, commercial use with
//  attribution to Vecteezy.com; https://www.vecteezy.com). The credit is
//  shown under the preview in Edit Avatar.
//  The earrings, the jackets and the newer "vz…" hair styles (side braid,
//  ponytail, half-up, bob + headband, curly + clips, low bun, buzz cut, fade,
//  man bun, slicked back, wavy medium, curly top) are StudyVerse additions
//  drawn in the same style.
//  Hair, hijab, turban, hats, glasses and beards are re-fitted to each head
//  by groups marked "only" ("f" / "m") with a scale + move.
//  "fits" in the JSON holds, per hair/headwear part and head, the circle the
//  avatar is cropped to (measured from the shapes when the file was generated).
//
//  How it works: avataaars-parts.json holds every part as a small tree of
//  shapes (path / rect / circle / group) in a 280 x 280 space. Colors that
//  change are placeholders ("$hair", "$skin", "$clothes", "$hat", ...) filled
//  in at draw time, so recoloring needs no extra files. "slot" nodes in the
//  base mark where the chosen parts go (top, clothing, eyes, ...).
//

import SwiftUI

// MARK: - What to draw

/// Plain description of one avatar: part names from the JSON + hex colors.
struct AvataaarsSpec: Equatable {
    var top: String?               // hair, hijab, turban or hat (nil = bald)
    var clothing: String
    var clothingGraphic: String?
    var accessories: String?       // glasses
    var facialHair: String?
    var earrings: String?
    var jacket: String?
    var head = "f"                 // "f" / "m" (picks the female / male fit)
    var headShape = "f"            // head part: "f", "m", "f-covered", "m-covered" (no ears),
                                   // "<f|m>-<vz hair>" (that portrait's own head)
    var eyes = "open-f"            // StudyVerse face parts: "<id>-f" / "<id>-m"
    var eyebrows = "natural-f"
    var mouth = "smile-f"
    var nose = "default-f"

    var skin: String               // "#RRGGBB"
    var hair: String
    var hairShade = "#2C1B18"
    var hat: String
    var clothes: String
    var clothesShade = "#3C4F5C"
    var clothesDark = "#262E33"
    var jacketColor = "#262E33"
    var brow = "#3B2A24"
    var shade = "#EE5333"          // ears / nose / neck shading
    var mouthColor = "#EF4229"
    var accessoriesColor = "#262E33"

    func part(for slot: String) -> String? {
        switch slot {
        case "head":            return headShape
        case "body":            return clothing.hasPrefix("vz") ? "vz" : "default"
        case "outfitBack":      return clothing          // Vecteezy outfits (behind the head)
        case "vzBack", "vzFront": return top             // Vecteezy hair
        case "hairBack":        return top     // fill behind the face for long hair
        case "top":             return top
        case "clothing":        return clothing
        case "clothingGraphic": return clothingGraphic
        case "accessories":     return accessories
        case "facialHair":      return facialHair
        case "jacket":          return jacket
        case "eyes":            return eyes
        case "eyebrows":        return eyebrows
        case "mouth":           return mouth
        case "nose":            return nose
        default:                return nil
        }
    }

    func color(for placeholder: String) -> String? {
        switch placeholder {
        case "$skin":        return skin
        case "$hair":        return hair
        case "$hairShade":   return hairShade
        case "$facialHair":  return hair
        case "$hat":         return hat
        case "$clothes":     return clothes
        case "$clothesShade": return clothesShade
        case "$clothesDark": return clothesDark
        case "$jacket":      return jacketColor
        case "$brow":        return brow
        case "$shade":       return shade
        case "$mouth":       return mouthColor
        case "$accessories": return accessoriesColor
        default:             return nil
        }
    }
}

// MARK: - View

struct AvataaarsCanvas: View {
    let spec: AvataaarsSpec

    var body: some View {
        let crop = AvataaarsLibrary.shared?.crop(for: spec.top, head: spec.head) ?? AvataaarsLibrary.fallbackCrop
        Canvas { context, size in
            guard let library = AvataaarsLibrary.shared else { return }
            let scale = min(size.width, size.height) / crop.width
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -crop.minX, y: -crop.minY)
            library.draw(spec: spec, in: &context)
        }
    }
}

// MARK: - Library (loaded once from the bundle)

@MainActor
final class AvataaarsLibrary {
    static let shared: AvataaarsLibrary? = AvataaarsLibrary()

    private let parts: [String: [String: [ShapeNode]]]
    private let gradients: [String: GradientDef]
    private let fits: [String: [Double]]

    static let fallbackCrop = CGRect(x: 0, y: 4, width: 280, height: 280)

    /// Square around the circle that fits this hair / headwear (see "fits").
    func crop(for top: String?, head: String) -> CGRect {
        let key = top ?? "none"
        guard let fit = fits["\(key)-\(head)"] ?? fits["none-\(head)"], fit.count == 3 else { return Self.fallbackCrop }
        let (cx, cy, r) = (fit[0], fit[1], fit[2])
        return CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r)
    }

    private init?() {
        guard let url = Bundle.main.url(forResource: "avataaars-parts", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(PartsFile.self, from: data) else {
            assertionFailure("avataaars-parts.json missing from the app bundle")
            return nil
        }
        parts = file.parts.mapValues { $0.mapValues { $0.map(ShapeNode.init) } }
        gradients = file.gradients
        fits = file.fits ?? [:]
    }

    func hasPart(_ component: String, _ name: String) -> Bool {
        parts[component]?[name] != nil
    }

    func draw(spec: AvataaarsSpec, in context: inout GraphicsContext) {
        guard let base = parts["base"]?["default"] else { return }
        context.translateBy(x: 8, y: 0)              // same offset DiceBear uses
        var style = InheritedStyle()
        draw(base, spec: spec, style: &style, in: context)
        if let earrings = spec.earrings, let nodes = parts["earrings"]?[earrings] {
            draw(nodes, spec: spec, style: &style, in: context)
        }
    }

    // MARK: Drawing

    private struct InheritedStyle {
        var fill = "none"            // the root <svg> has fill="none"
        var fillOpacity: Double = 1
        var evenOdd = false
    }

    private func draw(_ nodes: [ShapeNode], spec: AvataaarsSpec,
                      style: inout InheritedStyle, in context: GraphicsContext) {
        for node in nodes {
            var ctx = context
            var nodeStyle = style
            if let fill = node.fill { nodeStyle.fill = fill }
            if let fo = node.fillOpacity { nodeStyle.fillOpacity = fo }
            if let eo = node.evenOdd { nodeStyle.evenOdd = eo }
            if node.offset != .zero { ctx.translateBy(x: node.offset.width, y: node.offset.height) }
            if let only = node.only, only != spec.head { continue }   // female / male only
            if node.scaleX != nil || node.scaleY != nil { ctx.scaleBy(x: node.scaleX ?? 1, y: node.scaleY ?? 1) }
            if let opacity = node.opacity { ctx.opacity *= opacity }

            switch node.kind {
            case .slot(let name):
                if let part = spec.part(for: name), let component = parts[name]?[part] {
                    draw(component, spec: spec, style: &nodeStyle, in: ctx)
                }
            case .group(let children):
                draw(children, spec: spec, style: &nodeStyle, in: ctx)
            case .shape(let path):
                fill(path, style: nodeStyle, spec: spec, in: ctx)
            }
        }
    }

    private func fill(_ path: Path, style: InheritedStyle, spec: AvataaarsSpec, in context: GraphicsContext) {
        let fillStyle = FillStyle(eoFill: style.evenOdd)
        let value = style.fill
        if value == "none" { return }

        if value.hasPrefix("url(#"), let gradient = gradients[String(value.dropFirst(5).dropLast())] {
            var ctx = context
            ctx.opacity *= style.fillOpacity
            ctx.fill(path, with: gradient.shading, style: fillStyle)
            return
        }
        let hex = value.hasPrefix("$") ? (spec.color(for: value) ?? "#000000") : value
        context.fill(path, with: .color(Color(hex: Self.expand(hex)).opacity(style.fillOpacity)), style: fillStyle)
    }

    /// "#fff" -> "#ffffff"
    private static func expand(_ hex: String) -> String {
        let raw = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard raw.count == 3 else { return raw }
        return raw.map { "\($0)\($0)" }.joined()
    }

    fileprivate static func color(_ hex: String, opacity: Double) -> Color {
        Color(hex: expand(hex), opacity: opacity)
    }
}

// MARK: - File format

private struct PartsFile: Decodable {
    let parts: [String: [String: [RawNode]]]
    let gradients: [String: GradientDef]
    let fits: [String: [Double]]?
}

nonisolated private struct RawNode: Decodable {
    let t: String
    var name: String?
    var d: String?
    var fill: String?
    var fo: Double?
    var op: Double?
    var eo: Bool?
    var tx: Double?
    var ty: Double?
    var sx: Double?                // scale (after tx / ty)
    var sy: Double?
    var only: String?              // drawn only for this head ("f" / "m")
    var x: Double?, y: Double?, width: Double?, height: Double?, rx: Double?
    var cx: Double?, cy: Double?, r: Double?
    var c: [RawNode]?
}

private struct GradientDef: Decodable {
    let x1: Double, y1: Double, x2: Double, y2: Double
    let stops: [[Stop]]

    enum Stop: Decodable {
        case number(Double), text(String)
        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let d = try? c.decode(Double.self) { self = .number(d) } else { self = .text(try c.decode(String.self)) }
        }
        var number: Double { if case .number(let d) = self { return d }; return 0 }
        var text: String { if case .text(let s) = self { return s }; return "#000" }
    }

    @MainActor
    var shading: GraphicsContext.Shading {
        let gradient = Gradient(stops: stops.map { stop in
            Gradient.Stop(color: AvataaarsLibrary.color(stop[1].text, opacity: stop[2].number),
                          location: stop[0].number)
        })
        return .linearGradient(gradient, startPoint: CGPoint(x: x1, y: y1), endPoint: CGPoint(x: x2, y: y2))
    }
}

/// A parsed node with its Path built once at load time.
nonisolated private struct ShapeNode {
    enum Kind {
        case group([ShapeNode])
        case shape(Path)
        case slot(String)
    }

    let kind: Kind
    let fill: String?
    let fillOpacity: Double?
    let opacity: Double?
    let evenOdd: Bool?
    let offset: CGSize
    let scaleX: Double?
    let scaleY: Double?
    let only: String?

    init(_ raw: RawNode) {
        fill = raw.fill
        fillOpacity = raw.fo
        opacity = raw.op
        evenOdd = raw.eo
        offset = CGSize(width: raw.tx ?? 0, height: raw.ty ?? 0)
        scaleX = raw.sx
        scaleY = raw.sy
        only = raw.only

        switch raw.t {
        case "slot":
            kind = .slot(raw.name ?? "")
        case "path":
            kind = .shape(SVGPathParser.path(from: raw.d ?? ""))
        case "rect":
            let rect = CGRect(x: raw.x ?? 0, y: raw.y ?? 0, width: raw.width ?? 0, height: raw.height ?? 0)
            kind = .shape(Path(roundedRect: rect, cornerRadius: raw.rx ?? 0))
        case "circle":
            let r = raw.r ?? 0
            kind = .shape(Path(ellipseIn: CGRect(x: (raw.cx ?? 0) - r, y: (raw.cy ?? 0) - r, width: 2 * r, height: 2 * r)))
        default: // "g"
            kind = .group((raw.c ?? []).map(ShapeNode.init))
        }
    }
}

// MARK: - SVG path data -> Path

/// Parses SVG path data (M L H V C S Q T A Z, absolute and relative).
nonisolated enum SVGPathParser {
    static func path(from data: String) -> Path {
        var scanner = Tokens(Array(data.utf8))
        var path = Path()
        var current = CGPoint.zero
        var start = CGPoint.zero
        var lastControl: CGPoint?          // for S / T
        var lastCommand: UInt8 = 0
        var command: UInt8 = 0

        while let next = scanner.nextCommand(previous: command) {
            command = next
            let relative = command >= 97   // lowercase
            let base = relative ? current : .zero
            func point() -> CGPoint {
                let x = scanner.number(), y = scanner.number()
                return CGPoint(x: base.x + x, y: base.y + y)
            }

            switch command | 0x20 {        // to lowercase
            case UInt8(ascii: "m"):
                current = point(); start = current
                path.move(to: current)
                command = relative ? UInt8(ascii: "l") : UInt8(ascii: "L")   // extra pairs are line-tos
                lastControl = nil
            case UInt8(ascii: "l"):
                current = point(); path.addLine(to: current); lastControl = nil
            case UInt8(ascii: "h"):
                current.x = (relative ? current.x : 0) + scanner.number(); path.addLine(to: current); lastControl = nil
            case UInt8(ascii: "v"):
                current.y = (relative ? current.y : 0) + scanner.number(); path.addLine(to: current); lastControl = nil
            case UInt8(ascii: "c"):
                let c1 = point(), c2 = point(), end = point()
                path.addCurve(to: end, control1: c1, control2: c2)
                lastControl = c2; current = end
            case UInt8(ascii: "s"):
                let wasCubic = [UInt8(ascii: "c"), UInt8(ascii: "s")].contains(lastCommand | 0x20)
                let c1 = wasCubic ? reflect(lastControl, around: current) : current
                let c2 = point(), end = point()
                path.addCurve(to: end, control1: c1, control2: c2)
                lastControl = c2; current = end
            case UInt8(ascii: "q"):
                let c = point(), end = point()
                path.addQuadCurve(to: end, control: c)
                lastControl = c; current = end
            case UInt8(ascii: "t"):
                let wasQuad = [UInt8(ascii: "q"), UInt8(ascii: "t")].contains(lastCommand | 0x20)
                let c = wasQuad ? reflect(lastControl, around: current) : current
                let end = point()
                path.addQuadCurve(to: end, control: c)
                lastControl = c; current = end
            case UInt8(ascii: "a"):
                let rx = scanner.number(), ry = scanner.number(), rotation = scanner.number()
                let largeArc = scanner.flag(), sweep = scanner.flag()
                let end = point()
                addArc(to: &path, from: current, to: end, rx: rx, ry: ry,
                       rotation: rotation, largeArc: largeArc, sweep: sweep)
                current = end; lastControl = nil
            case UInt8(ascii: "z"):
                path.closeSubpath(); current = start; lastControl = nil
            default:
                return path                // unknown command: stop safely
            }
            lastCommand = command
        }
        return path
    }

    private static func reflect(_ point: CGPoint?, around center: CGPoint) -> CGPoint {
        guard let point else { return center }
        return CGPoint(x: 2 * center.x - point.x, y: 2 * center.y - point.y)
    }

    /// SVG endpoint arc -> cubic Béziers (SVG spec, appendix F.6).
    private static func addArc(to path: inout Path, from p0: CGPoint, to p1: CGPoint,
                               rx: Double, ry: Double, rotation: Double, largeArc: Bool, sweep: Bool) {
        var rx = abs(rx), ry = abs(ry)
        if rx == 0 || ry == 0 || p0 == p1 { path.addLine(to: p1); return }
        let phi = rotation * .pi / 180
        let cosPhi = cos(phi), sinPhi = sin(phi)
        let dx = (p0.x - p1.x) / 2, dy = (p0.y - p1.y) / 2
        let x1p = cosPhi * dx + sinPhi * dy
        let y1p = -sinPhi * dx + cosPhi * dy

        let lambda = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
        if lambda > 1 { rx *= lambda.squareRoot(); ry *= lambda.squareRoot() }

        let num = rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p
        let den = rx * rx * y1p * y1p + ry * ry * x1p * x1p
        var coef = (max(0, num / den)).squareRoot()
        if largeArc == sweep { coef = -coef }
        let cxp = coef * rx * y1p / ry
        let cyp = -coef * ry * x1p / rx
        let cx = cosPhi * cxp - sinPhi * cyp + (p0.x + p1.x) / 2
        let cy = sinPhi * cxp + cosPhi * cyp + (p0.y + p1.y) / 2

        func angle(_ ux: Double, _ uy: Double, _ vx: Double, _ vy: Double) -> Double {
            atan2(ux * vy - uy * vx, ux * vx + uy * vy)
        }
        let theta1 = angle(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry)
        var delta = angle((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry)
        if !sweep && delta > 0 { delta -= 2 * .pi }
        if sweep && delta < 0 { delta += 2 * .pi }

        let segments = max(1, Int((abs(delta) / (.pi / 2)).rounded(.up)))
        let step = delta / Double(segments)
        let k = 4.0 / 3.0 * tan(step / 4)
        var t = theta1
        for _ in 0..<segments {
            let cos1 = cos(t), sin1 = sin(t), cos2 = cos(t + step), sin2 = sin(t + step)
            func map(_ x: Double, _ y: Double) -> CGPoint {
                CGPoint(x: cx + rx * x * cosPhi - ry * y * sinPhi,
                        y: cy + rx * x * sinPhi + ry * y * cosPhi)
            }
            path.addCurve(to: map(cos2, sin2),
                          control1: map(cos1 - k * sin1, sin1 + k * cos1),
                          control2: map(cos2 + k * sin2, sin2 - k * cos2))
            t += step
        }
    }

    /// Reads commands, numbers and arc flags from compact path data
    /// ("M1-2.5.5", "a1 1 0 011 1", "1e-3", ...).
    private struct Tokens {
        let bytes: [UInt8]
        var i = 0
        init(_ bytes: [UInt8]) { self.bytes = bytes }

        private static let commands = Set("MmLlHhVvCcSsQqTtAaZz".utf8)

        private mutating func skipSeparators() {
            while i < bytes.count, bytes[i] == 32 || bytes[i] == 44 || bytes[i] == 10 || bytes[i] == 9 || bytes[i] == 13 { i += 1 }
        }

        /// Next command letter, or the previous one repeated when numbers follow.
        mutating func nextCommand(previous: UInt8) -> UInt8? {
            skipSeparators()
            guard i < bytes.count else { return nil }
            if Self.commands.contains(bytes[i]) { defer { i += 1 }; return bytes[i] }
            return previous == 0 || (previous | 0x20) == UInt8(ascii: "z") ? nil : previous
        }

        mutating func flag() -> Bool {
            skipSeparators()
            guard i < bytes.count else { return false }
            defer { i += 1 }
            return bytes[i] == UInt8(ascii: "1")
        }

        mutating func number() -> Double {
            skipSeparators()
            let start = i
            if i < bytes.count, bytes[i] == 43 || bytes[i] == 45 { i += 1 }      // + -
            var seenDot = false, seenExp = false
            while i < bytes.count {
                let b = bytes[i]
                if b >= 48 && b <= 57 { i += 1 }
                else if b == 46 && !seenDot && !seenExp { seenDot = true; i += 1 }
                else if (b == 101 || b == 69) && !seenExp {                       // e E
                    seenExp = true; i += 1
                    if i < bytes.count, bytes[i] == 43 || bytes[i] == 45 { i += 1 }
                } else { break }
            }
            return Double(String(decoding: bytes[start..<i], as: UTF8.self)) ?? 0
        }
    }
}
