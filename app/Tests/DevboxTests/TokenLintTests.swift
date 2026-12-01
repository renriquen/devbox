import Foundation
import Testing

// The design system's rule that views take their colours from the theme's
// roles and their sizes from the token scales, read from the app's sources
// on disk. It fails on:
//
// - a raw colour outside Theme.swift (where the palette and roles are
//   made), in any file, the viewer's included: a colour constructor
//   (Color(red:/white:/hue:/.sRGB), NSColor(, RGB(0x), a hex string, a
//   named SwiftUI colour as a style (.white, .black, .primary, Color.red;
//   .clear is fine), and an opacity of a bare number on a theme colour or
//   a view (0 and 1 are fine: shown or hidden);
// - a size literal outside Theme.swift and the viewer's own files
//   (DesignSystem/Gallery/, whose sizes are samples): a bare number in
//   .padding(, .frame(, spacing:, cornerRadius:, lineWidth:, radius:,
//   duration:, size:/iconSize:, .offset(, or a font's size (.ui(, .mono(,
//   .system(size:). Zero is fine, and so is a number that multiplies or
//   divides (Space.s2 * 2, side / 2). A declaration (let or var x = 12)
//   names its number, and the name is what the rule asks for.
//
// To accept a literal that is truly one-off, end its line with a comment
// `// lint: <why>`, for example `// lint: the glyph's drawing coordinates`.
// A marker with no reason does not count.

private let ruleBreaks = [
    ("a raw colour constructor", try! Regex(#"\b(Color\(\s*(red|white|hue|\.sRGB|nsColor)\b|NSColor\(|UIColor\(|RGB\(0x)"#)),
    ("a named SwiftUI colour as a style", try! Regex(
        #"(\bColor\.(?!clear\b)[a-z]+\b|\b(foregroundStyle|foregroundColor|fill|background|stroke|strokeBorder|tint|border)\(\s*\.(white|black|gray|grey|red|green|blue|yellow|orange|pink|purple|cyan|mint|teal|indigo|brown|primary|secondary|tertiary|quaternary|accentColor)\b|color:\s*\.(white|black|gray|red|green|blue|primary|secondary)\b)"#)),
    ("an opacity of a bare number on a theme colour", try! Regex(#"\b(t|theme)\.[A-Za-z]+\.opacity\(\s*\d"#)),
    ("an opacity of a bare number", try! Regex(#"\.opacity\(\s*(0?\.\d+|[1-9]\d*\.\d+|0\.\d+)\s*\)"#)),
]

/// Where a size is given: the text from here to the end of its argument
/// is checked for bare numbers.
private let sizePlaces = try! Regex(
    #"(\.padding\(|\.frame\(|\.offset\(|\.(ui|mono)\(|\.system\(size:|\b(spacing|cornerRadius|lineWidth|radius|duration|size|iconSize):)"#)

/// A string that is only a hex colour: "#rrggbb" or "#rrggbbaa".
private let hexColour = try! Regex(##""#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?""##)

/// A number standing alone (not part of a name such as s2 or iconXS): the
/// second capture.
private let number = try! Regex(#"(^|[^\w.])(\d+(\.\d+)?)(?![\w.])"#)
private let declaration = try! Regex(#"^\s*((static|private|fileprivate|nonisolated|lazy|public|internal)\s+)*(let|var)\s+\w+(\s*:\s*[\w.?<>\[\]]+)?\s*="#)

struct Finding: CustomStringConvertible {
    var file: String, line: Int, text: String, rule: String
    var description: String { "\(file):\(line): \(rule): \(text.trimmingCharacters(in: .whitespaces))" }
}

/// The app's Swift sources, found from this file's place in the package.
private func sources() throws -> (root: URL, files: [URL]) {
    let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Sources/Devbox")
    let walker = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)
    let files = (walker?.allObjects as? [URL] ?? []).filter { $0.pathExtension == "swift" }
    return (root, files.sorted { $0.path < $1.path })
}

/// The line's code: what comes before a `//` that is not in a string.
private func code(_ line: String) -> String {
    var inString = false, previous: Character = " "
    var out = ""
    for c in line {
        if c == "\"" && previous != "\\" { inString.toggle() }
        if !inString && c == "/" && previous == "/" { out.removeLast(); return out }
        out.append(c)
        previous = c
    }
    return out
}

/// The code with each string's contents taken out (its quotes kept).
private func withoutStrings(_ code: String) -> String {
    code.replacing(try! Regex(#""(\\.|[^"\\])*""#), with: "\"\"")
}

/// The text a size is given in, from just after its place: after an
/// opening bracket (.padding(.trailing, 9)), all of the call up to its
/// closing bracket; after a label (spacing: 8), up to the comma or bracket
/// that ends the argument.
private func argument(_ s: Substring, wholeCall: Bool) -> Substring {
    var depth = 0
    for i in s.indices {
        switch s[i] {
        case "(", "[": depth += 1
        case ")", "]":
            if depth == 0 { return s[..<i] }
            depth -= 1
        case "," where depth == 0 && !wholeCall: return s[..<i]
        default: break
        }
    }
    return s
}

/// Bare numbers in a size's argument that are neither zero nor a factor.
private func bareSizes(_ arg: Substring) -> [String] {
    arg.matches(of: number).compactMap { m in
        guard let range = m.output[2].range else { return nil }
        let text = String(arg[range])
        if Double(text) == 0 { return nil }
        let before = arg[..<range.lowerBound].trimmingCharacters(in: .whitespaces)
        let after = arg[range.upperBound...].trimmingCharacters(in: .whitespaces)
        if before.hasSuffix("*") || before.hasSuffix("/") || after.hasPrefix("*") || after.hasPrefix("/") { return nil }
        return text
    }
}

private func lint() throws -> (files: Int, findings: [Finding]) {
    let (root, files) = try sources()
    var findings: [Finding] = []
    for file in files {
        let name = String(file.path.dropFirst(root.path.count + 1))
        let isTheme = name == "DesignSystem/Theme.swift"
        let isViewer = name.hasPrefix("DesignSystem/Gallery/")
        let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n")
        for (i, line) in lines.enumerated() {
            if let marker = line.range(of: "// lint:"),
               !line[marker.upperBound...].trimmingCharacters(in: .whitespaces).isEmpty { continue }
            let raw = code(line)
            if raw.trimmingCharacters(in: .whitespaces).isEmpty { continue }
            if !isTheme {
                if raw.contains(hexColour) {
                    findings.append(Finding(file: name, line: i + 1, text: line, rule: "a hex string as a colour"))
                }
                let bare = withoutStrings(raw)
                // One colour finding a line: the first rule it breaks.
                if let (rule, _) = ruleBreaks.first(where: { bare.contains($0.1) }) {
                    findings.append(Finding(file: name, line: i + 1, text: line, rule: rule))
                }
                if !isViewer, !bare.contains(declaration) {
                    for place in bare.matches(of: sizePlaces) {
                        let call = bare[place.range].hasSuffix("(")
                        let found = bareSizes(argument(bare[place.range.upperBound...], wholeCall: call))
                        if !found.isEmpty {
                            findings.append(Finding(file: name, line: i + 1, text: line,
                                                    rule: "a bare size \(found.joined(separator: ", ")) where a token belongs"))
                        }
                    }
                }
            }
        }
    }
    return (files.count, findings)
}

@Test func viewsTakeColoursAndSizesFromTokens() throws {
    let (count, findings) = try lint()
    #expect(count > 0, "found no Swift source under Sources/Devbox")
    #expect(findings.isEmpty, """
        \(findings.count) raw colours or sizes (take a role or a token; for a true one-off, end the line \
        with `// lint: <why>`):
        \(findings.map(\.description).joined(separator: "\n"))
        """)
}
