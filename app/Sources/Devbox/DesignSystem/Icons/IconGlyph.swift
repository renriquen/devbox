import CoreGraphics
import Foundation

/// One vendored icon as outlines on its 24 grid, y down: the parts the SVG
/// strokes and the parts it fills. The SVG's own stroke width is not kept;
/// the stroke is drawn at the width the caller asks for.
nonisolated struct IconGlyph: @unchecked Sendable {
    let stroke: CGPath
    /// The filled parts, without self-intersections, so they read the same
    /// under either fill rule.
    let fill: CGPath
    static let grid: CGFloat = 24

    /// The glyph in a box of `side` points at `origin`, as one shape to
    /// fill: the strokes outlined at `lineWidth` with round caps and joins,
    /// joined to the filled parts. `flipped` puts the grid's top at the
    /// box's top in a y-up context.
    func shape(origin: CGPoint, side: CGFloat, lineWidth: CGFloat, flipped: Bool = false) -> CGPath {
        let k = side / Self.grid
        var t = flipped
            ? CGAffineTransform(a: k, b: 0, c: 0, d: -k, tx: origin.x, ty: origin.y + side)
            : CGAffineTransform(a: k, b: 0, c: 0, d: k, tx: origin.x, ty: origin.y)
        let outline = stroke.isEmpty ? CGMutablePath()
            : (stroke.copy(using: &t) ?? stroke).copy(strokingWithWidth: lineWidth, lineCap: .round, lineJoin: .round,
                                                      miterLimit: 10)
        guard !fill.isEmpty else { return outline }
        let filled = fill.copy(using: &t) ?? fill
        return outline.isEmpty ? filled : outline.union(filled)
    }

    /// The glyph with the inside of its stroked outlines filled too: the
    /// solid variant an outline set does not draw (a play or stop button
    /// that is filled).
    func filledIn() -> IconGlyph {
        IconGlyph(stroke: stroke, fill: fill.union(stroke.normalized(using: .winding)))
    }
}

nonisolated enum IconGlyphError: Error, Equatable {
    case notXML(String)
    case notAnIcon(String)
    case element(String)
    case attribute(String)
    case pathData(String)
}

/// Reads the plain icon SVGs the vendored set ships: a root `svg` on a
/// 24 by 24 viewBox holding `g`, `path`, `circle`, `ellipse`, `rect`,
/// `line`, `polyline` and `polygon`, painted by `fill` and `stroke` (each
/// `none` or a colour) under `fill-rule` and placed by `transform`, all
/// inherited down the tree. Anything else (a script, a style, an image, a
/// reference) is refused rather than skipped, so a glyph never draws other
/// than its file says. scripts/icon-sets checks the same before a file is
/// vendored.
nonisolated enum IconSVG {
    static func parse(_ data: Data) throws -> IconGlyph {
        let reader = Reader()
        let parser = XMLParser(data: data)
        parser.shouldResolveExternalEntities = false
        parser.shouldProcessNamespaces = false
        parser.delegate = reader
        let ok = parser.parse()
        if let error = reader.error { throw error }
        guard ok else { throw IconGlyphError.notXML(parser.parserError?.localizedDescription ?? "unreadable") }
        guard reader.sawRoot else { throw IconGlyphError.notAnIcon("no svg element") }
        let fill = reader.fill.normalized(using: .winding).union(reader.evenOdd.normalized(using: .evenOdd))
        return IconGlyph(stroke: reader.stroke, fill: fill)
    }

    static let shapes: Set<String> = ["path", "circle", "ellipse", "rect", "line", "polyline", "polygon"]
    static let allowed: Set<String> = [
        "xmlns", "width", "height", "viewBox", "class", "fill", "stroke", "stroke-width", "stroke-linecap",
        "stroke-linejoin", "fill-rule", "clip-rule", "transform",
        "d", "cx", "cy", "r", "rx", "ry", "x", "y", "x1", "y1", "x2", "y2", "points",
    ]

    private struct Paint {
        var fill = true, stroke = false, evenOdd = false
        var transform = CGAffineTransform.identity
    }

    private final class Reader: NSObject, XMLParserDelegate {
        let stroke = CGMutablePath()
        let fill = CGMutablePath()
        let evenOdd = CGMutablePath()
        var error: IconGlyphError?
        var sawRoot = false
        private var paints: [Paint] = []

        func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?,
                    attributes: [String: String] = [:]) {
            do {
                try start(name, attributes)
            } catch let e as IconGlyphError {
                error = e
                parser.abortParsing()
            } catch {
                self.error = .element(name)
                parser.abortParsing()
            }
        }

        func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
            if !paints.isEmpty { paints.removeLast() }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            guard error == nil, !string.allSatisfy(\.isWhitespace) else { return }
            error = .element("text")
            parser.abortParsing()
        }

        private func start(_ name: String, _ a: [String: String]) throws {
            for key in a.keys where !IconSVG.allowed.contains(key) { throw IconGlyphError.attribute(key) }
            if paints.isEmpty {
                guard name == "svg", !sawRoot else { throw IconGlyphError.notAnIcon("the root is \(name)") }
                let box = (a["viewBox"] ?? "").split(whereSeparator: { $0 == " " || $0 == "," }).compactMap { Double($0) }
                guard box == [0, 0, 24, 24] else { throw IconGlyphError.notAnIcon("viewBox \(a["viewBox"] ?? "missing")") }
                sawRoot = true
            } else if name != "g", !IconSVG.shapes.contains(name) {
                throw IconGlyphError.element(name)
            }
            var paint = paints.last ?? Paint()
            if let f = a["fill"] { paint.fill = f != "none" }
            if let s = a["stroke"] { paint.stroke = s != "none" }
            if let rule = a["fill-rule"] { paint.evenOdd = rule == "evenodd" }
            if let t = a["transform"] { paint.transform = try IconSVG.transform(t).concatenating(paint.transform) }
            paints.append(paint)
            guard IconSVG.shapes.contains(name), paint.fill || paint.stroke else { return }
            let path = try IconSVG.outline(name, a)
            if paint.stroke { stroke.addPath(path, transform: paint.transform) }
            if paint.fill, name != "line" { (paint.evenOdd ? evenOdd : fill).addPath(path, transform: paint.transform) }
        }
    }

    static func number(_ a: [String: String], _ key: String, default value: CGFloat? = nil) throws -> CGFloat {
        if let text = a[key] {
            guard let v = Double(text.trimmingCharacters(in: .whitespaces)), v.isFinite else {
                throw IconGlyphError.attribute("\(key)=\(text)")
            }
            return CGFloat(v)
        }
        if let value { return value }
        throw IconGlyphError.attribute("\(key) missing")
    }

    /// A `transform` list: `matrix`, `translate`, `scale` and `rotate`,
    /// applied right to left as SVG composes them.
    static func transform(_ text: String) throws -> CGAffineTransform {
        var out = CGAffineTransform.identity
        var rest = Substring(text)
        while let open = rest.firstIndex(of: "("), let close = rest.firstIndex(of: ")") {
            let name = rest[..<open].trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: ",")))
            let v = try PathData.numbers(String(rest[rest.index(after: open)..<close]))
            let t: CGAffineTransform
            switch (name, v.count) {
            case ("matrix", 6): t = CGAffineTransform(a: v[0], b: v[1], c: v[2], d: v[3], tx: v[4], ty: v[5])
            case ("translate", 1): t = CGAffineTransform(translationX: v[0], y: 0)
            case ("translate", 2): t = CGAffineTransform(translationX: v[0], y: v[1])
            case ("scale", 1): t = CGAffineTransform(scaleX: v[0], y: v[0])
            case ("scale", 2): t = CGAffineTransform(scaleX: v[0], y: v[1])
            case ("rotate", 1): t = CGAffineTransform(rotationAngle: v[0] * .pi / 180)
            case ("rotate", 3):
                t = CGAffineTransform(translationX: -v[1], y: -v[2])
                    .concatenating(CGAffineTransform(rotationAngle: v[0] * .pi / 180))
                    .concatenating(CGAffineTransform(translationX: v[1], y: v[2]))
            default: throw IconGlyphError.attribute("transform=\(text)")
            }
            out = t.concatenating(out)
            rest = rest[rest.index(after: close)...]
        }
        guard rest.allSatisfy({ $0.isWhitespace || $0 == "," }) else { throw IconGlyphError.attribute("transform=\(text)") }
        return out
    }

    static func outline(_ name: String, _ a: [String: String]) throws -> CGPath {
        let p = CGMutablePath()
        switch name {
        case "path":
            return try PathData.parse(a["d"] ?? "")
        case "circle":
            let r = try number(a, "r")
            p.addEllipse(in: CGRect(x: try number(a, "cx", default: 0) - r, y: try number(a, "cy", default: 0) - r,
                                    width: 2 * r, height: 2 * r))
        case "ellipse":
            let rx = try number(a, "rx"), ry = try number(a, "ry")
            p.addEllipse(in: CGRect(x: try number(a, "cx", default: 0) - rx, y: try number(a, "cy", default: 0) - ry,
                                    width: 2 * rx, height: 2 * ry))
        case "rect":
            let rect = CGRect(x: try number(a, "x", default: 0), y: try number(a, "y", default: 0),
                              width: try number(a, "width"), height: try number(a, "height"))
            var rx = a["rx"] != nil ? try number(a, "rx") : nil
            var ry = a["ry"] != nil ? try number(a, "ry") : nil
            rx = rx ?? ry
            ry = ry ?? rx
            let cw = min(rx ?? 0, rect.width / 2), ch = min(ry ?? 0, rect.height / 2)
            if cw > 0, ch > 0 {
                p.addRoundedRect(in: rect, cornerWidth: cw, cornerHeight: ch)
            } else {
                p.addRect(rect)
            }
        case "line":
            p.move(to: CGPoint(x: try number(a, "x1", default: 0), y: try number(a, "y1", default: 0)))
            p.addLine(to: CGPoint(x: try number(a, "x2", default: 0), y: try number(a, "y2", default: 0)))
        case "polyline", "polygon":
            let values = try PathData.numbers(a["points"] ?? "")
            guard values.count >= 4, values.count % 2 == 0 else { throw IconGlyphError.attribute("points") }
            p.move(to: CGPoint(x: values[0], y: values[1]))
            for i in stride(from: 2, to: values.count, by: 2) { p.addLine(to: CGPoint(x: values[i], y: values[i + 1])) }
            if name == "polygon" { p.closeSubpath() }
        default:
            throw IconGlyphError.element(name)
        }
        return p
    }
}

/// SVG path data: M, L, H, V, C, S, Q, T, A and Z, absolute and relative,
/// with implicit repeats, as SVG 1.1's grammar has them.
nonisolated enum PathData {
    static func parse(_ d: String) throws -> CGPath {
        var s = Scanner(Array(d.utf8))
        let path = CGMutablePath()
        var current = CGPoint.zero, start = CGPoint.zero
        var lastControl: CGPoint?
        var lastQuad: CGPoint?
        var command: UInt8 = 0
        while true {
            s.skipSeparators()
            guard let c = s.peek else { break }
            if Self.isCommand(c) {
                command = c
                s.index += 1
            } else if command == 0 || command == UInt8(ascii: "Z") || command == UInt8(ascii: "z") {
                throw IconGlyphError.pathData("a number where a command belongs")
            }
            let relative = command >= UInt8(ascii: "a")
            let base = relative ? current : .zero
            func point() throws -> CGPoint {
                let x = try s.number(), y = try s.number()
                return CGPoint(x: base.x + x, y: base.y + y)
            }
            var control: CGPoint?
            var quad: CGPoint?
            switch command | 0x20 {
            case UInt8(ascii: "m"):
                current = try point()
                start = current
                path.move(to: current)
                command = relative ? UInt8(ascii: "l") : UInt8(ascii: "L")
            case UInt8(ascii: "l"):
                current = try point()
                path.addLine(to: current)
            case UInt8(ascii: "h"):
                current.x = (relative ? current.x : 0) + (try s.number())
                path.addLine(to: current)
            case UInt8(ascii: "v"):
                current.y = (relative ? current.y : 0) + (try s.number())
                path.addLine(to: current)
            case UInt8(ascii: "c"):
                let c1 = try point(), c2 = try point()
                current = try point()
                path.addCurve(to: current, control1: c1, control2: c2)
                control = c2
            case UInt8(ascii: "s"):
                let c1 = lastControl.map { CGPoint(x: 2 * current.x - $0.x, y: 2 * current.y - $0.y) } ?? current
                let c2 = try point()
                current = try point()
                path.addCurve(to: current, control1: c1, control2: c2)
                control = c2
            case UInt8(ascii: "q"):
                let c1 = try point()
                current = try point()
                path.addQuadCurve(to: current, control: c1)
                quad = c1
            case UInt8(ascii: "t"):
                let c1 = lastQuad.map { CGPoint(x: 2 * current.x - $0.x, y: 2 * current.y - $0.y) } ?? current
                current = try point()
                path.addQuadCurve(to: current, control: c1)
                quad = c1
            case UInt8(ascii: "a"):
                let rx = try s.number(), ry = try s.number(), angle = try s.number()
                let large = try s.flag(), sweep = try s.flag()
                let end = try point()
                Arc.add(to: path, from: current, to: end, rx: rx, ry: ry, degrees: angle, large: large, sweep: sweep)
                current = end
            case UInt8(ascii: "z"):
                path.closeSubpath()
                current = start
            default:
                throw IconGlyphError.pathData("command \(Character(UnicodeScalar(command)))")
            }
            lastControl = control
            lastQuad = quad
        }
        return path
    }

    /// A list of numbers, as `points` holds them.
    static func numbers(_ text: String) throws -> [CGFloat] {
        var s = Scanner(Array(text.utf8))
        var out: [CGFloat] = []
        while true {
            s.skipSeparators()
            guard s.peek != nil else { return out }
            out.append(try s.number())
        }
    }

    static func isCommand(_ c: UInt8) -> Bool {
        switch c | 0x20 {
        case UInt8(ascii: "m"), UInt8(ascii: "l"), UInt8(ascii: "h"), UInt8(ascii: "v"), UInt8(ascii: "c"),
             UInt8(ascii: "s"), UInt8(ascii: "q"), UInt8(ascii: "t"), UInt8(ascii: "a"), UInt8(ascii: "z"):
            true
        default: false
        }
    }

    struct Scanner {
        let bytes: [UInt8]
        var index = 0

        init(_ bytes: [UInt8]) { self.bytes = bytes }

        var peek: UInt8? { index < bytes.count ? bytes[index] : nil }

        mutating func skipSeparators() {
            while let c = peek, c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D || c == UInt8(ascii: ",") { index += 1 }
        }

        /// An arc flag: one digit, which may run straight into the next
        /// number (`a1 1 0 011 1`).
        mutating func flag() throws -> Bool {
            skipSeparators()
            guard let c = peek, c == UInt8(ascii: "0") || c == UInt8(ascii: "1") else {
                throw IconGlyphError.pathData("an arc flag")
            }
            index += 1
            return c == UInt8(ascii: "1")
        }

        /// A number: a sign, digits with at most one point, an exponent. A
        /// second point or a sign starts the next number (`1.5.5`, `2-2`).
        mutating func number() throws -> CGFloat {
            skipSeparators()
            let from = index
            if let c = peek, c == UInt8(ascii: "-") || c == UInt8(ascii: "+") { index += 1 }
            var digits = false, point = false
            while let c = peek {
                if c >= UInt8(ascii: "0"), c <= UInt8(ascii: "9") {
                    digits = true
                } else if c == UInt8(ascii: "."), !point {
                    point = true
                } else {
                    break
                }
                index += 1
            }
            if digits, let c = peek, c == UInt8(ascii: "e") || c == UInt8(ascii: "E") {
                let mark = index
                index += 1
                if let c = peek, c == UInt8(ascii: "-") || c == UInt8(ascii: "+") { index += 1 }
                var exponent = false
                while let c = peek, c >= UInt8(ascii: "0"), c <= UInt8(ascii: "9") {
                    exponent = true
                    index += 1
                }
                if !exponent { index = mark }
            }
            guard digits, let text = String(bytes: bytes[from..<index], encoding: .ascii), let v = Double(text), v.isFinite
            else { throw IconGlyphError.pathData("a number at \(from)") }
            return CGFloat(v)
        }
    }
}

/// An elliptical arc as cubic curves, by SVG 1.1's endpoint to centre
/// conversion (Implementation Notes, F.6.5 and F.6.6).
nonisolated enum Arc {
    static func add(to path: CGMutablePath, from p0: CGPoint, to p1: CGPoint, rx: CGFloat, ry: CGFloat,
                    degrees: CGFloat, large: Bool, sweep: Bool) {
        guard p0 != p1 else { return }
        var rx = abs(rx), ry = abs(ry)
        guard rx > 0, ry > 0 else {
            path.addLine(to: p1)
            return
        }
        let phi = degrees * .pi / 180
        let cosPhi = cos(phi), sinPhi = sin(phi)
        let dx = (p0.x - p1.x) / 2, dy = (p0.y - p1.y) / 2
        let x1 = cosPhi * dx + sinPhi * dy
        let y1 = -sinPhi * dx + cosPhi * dy
        let lambda = (x1 * x1) / (rx * rx) + (y1 * y1) / (ry * ry)
        if lambda > 1 {
            rx *= lambda.squareRoot()
            ry *= lambda.squareRoot()
        }
        let num = rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1
        let den = rx * rx * y1 * y1 + ry * ry * x1 * x1
        var root = den == 0 ? 0 : (max(0, num) / den).squareRoot()
        if large == sweep { root = -root }
        let cx1 = root * rx * y1 / ry
        let cy1 = -root * ry * x1 / rx
        let cx = cosPhi * cx1 - sinPhi * cy1 + (p0.x + p1.x) / 2
        let cy = sinPhi * cx1 + cosPhi * cy1 + (p0.y + p1.y) / 2
        func angle(_ ux: CGFloat, _ uy: CGFloat, _ vx: CGFloat, _ vy: CGFloat) -> CGFloat {
            atan2(ux * vy - uy * vx, ux * vx + uy * vy)
        }
        let ux = (x1 - cx1) / rx, uy = (y1 - cy1) / ry
        let vx = (-x1 - cx1) / rx, vy = (-y1 - cy1) / ry
        let theta = angle(1, 0, ux, uy)
        var delta = angle(ux, uy, vx, vy)
        if !sweep, delta > 0 { delta -= 2 * .pi }
        if sweep, delta < 0 { delta += 2 * .pi }
        let segments = max(1, Int((abs(delta) / (.pi / 2)).rounded(.up)))
        let step = delta / CGFloat(segments)
        let k = 4 / 3 * tan(step / 4)
        func onEllipse(_ t: CGFloat) -> (CGPoint, CGPoint) {
            let ct = cos(t), st = sin(t)
            let point = CGPoint(x: cx + rx * ct * cosPhi - ry * st * sinPhi, y: cy + rx * ct * sinPhi + ry * st * cosPhi)
            let tangent = CGPoint(x: -rx * st * cosPhi - ry * ct * sinPhi, y: -rx * st * sinPhi + ry * ct * cosPhi)
            return (point, tangent)
        }
        var t = theta
        var (from, d0) = onEllipse(t)
        for i in 0..<segments {
            let next = t + step
            var (to, d1) = onEllipse(next)
            if i == segments - 1 { to = p1 }
            path.addCurve(to: to, control1: CGPoint(x: from.x + k * d0.x, y: from.y + k * d0.y),
                          control2: CGPoint(x: to.x - k * d1.x, y: to.y - k * d1.y))
            t = next
            (from, d0) = (to, d1)
        }
    }
}
