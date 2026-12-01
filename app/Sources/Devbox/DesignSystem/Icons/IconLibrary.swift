import Foundation
import SwiftUI

/// The icon words' glyphs, read once each from the vendored set (Tabler
/// Icons, outline: `Resources/Icons`, whose `icons.json` names the glyph
/// for each word), and their shapes kept by size, since a row draws one
/// per frame. A word that draws nothing (not in the manifest, its file
/// missing or unreadable) is logged once; `IconView` draws the missing
/// mark in its place.
final class IconLibrary {
    static let shared = IconLibrary()

    /// The word drawn in place of a word with no glyph. Its file is read
    /// by name, so it still draws when the manifest does not.
    static let missingWord = "bug"
    private static let missingFile = "bug"

    private var glyphs: [String: IconGlyph?] = [:]
    private var shapes: [String: CGPath] = [:]
    private lazy var missing: IconGlyph? = Self.loadFile(Self.missingFile, word: Self.missingWord, filled: false)

    /// The glyph name for each word (`+fill` for the solid variant), from
    /// the manifest.
    var table: [String: String] { IconResources.manifest?.glyphs ?? [:] }

    /// What draws `word`: nil for a word with no glyph, or one whose file
    /// is missing or does not read.
    func glyph(_ word: String) -> IconGlyph? {
        if let found = glyphs[word] { return found }
        let glyph = load(word)
        glyphs[word] = glyph
        return glyph
    }

    /// The glyph as one shape to fill in a box of `side` at the origin, y
    /// down, its strokes `lineWidth` wide.
    func shape(_ word: String, side: CGFloat, lineWidth: CGFloat) -> CGPath? {
        let key = "\(word)|\(side)|\(lineWidth)"
        if let found = shapes[key] { return found }
        guard let glyph = glyph(word) else { return nil }
        let shape = glyph.shape(origin: .zero, side: side, lineWidth: lineWidth)
        shapes[key] = shape
        return shape
    }

    /// The missing mark at that size: the set's bug glyph, or a crossed
    /// square drawn in code when even that does not load (the resources
    /// not found).
    func missingShape(side: CGFloat, lineWidth: CGFloat) -> CGPath {
        // Not a word: a word's key never starts with a space.
        let key = " missing|\(side)|\(lineWidth)"
        if let found = shapes[key] { return found }
        let shape = missing?.shape(origin: .zero, side: side, lineWidth: lineWidth)
            ?? Self.crossedSquare(side: side, lineWidth: lineWidth)
        shapes[key] = shape
        return shape
    }

    private func load(_ word: String) -> IconGlyph? {
        // No folder: said once by IconResources, not again for each word.
        guard IconResources.folder != nil else { return nil }
        guard let name = table[word] else {
            NSLog("devbox: icons: no glyph for the word %@ in icons.json; drawing the missing mark", word)
            return nil
        }
        let filled = name.hasSuffix("+fill")
        return Self.loadFile(filled ? String(name.dropLast(5)) : name, word: word, filled: filled)
    }

    private static func loadFile(_ file: String, word: String, filled: Bool) -> IconGlyph? {
        guard let folder = IconResources.folder else { return nil }
        let url = folder.appending(path: IconResources.setFolder).appending(path: file + ".svg")
        guard let data = try? Data(contentsOf: url) else {
            NSLog("devbox: icons: no %@.svg for %@ in %@", file, word, IconResources.setFolder)
            return nil
        }
        do {
            let glyph = try IconSVG.parse(data)
            return filled ? glyph.filledIn() : glyph
        } catch {
            NSLog("devbox: icons: %@/%@.svg does not read: %@", IconResources.setFolder, file, "\(error)")
            return nil
        }
    }

    /// A square with both diagonals, on the set's own extent (3 to 21 of
    /// the 24 grid), outlined at `lineWidth`.
    private static func crossedSquare(side: CGFloat, lineWidth: CGFloat) -> CGPath {
        let inset = side * 3 / IconGlyph.grid
        let box = CGRect(x: inset, y: inset, width: side - 2 * inset, height: side - 2 * inset)
        let p = CGMutablePath()
        p.addRect(box)
        p.move(to: CGPoint(x: box.minX, y: box.minY))
        p.addLine(to: CGPoint(x: box.maxX, y: box.maxY))
        p.move(to: CGPoint(x: box.maxX, y: box.minY))
        p.addLine(to: CGPoint(x: box.minX, y: box.maxY))
        return p.copy(strokingWithWidth: lineWidth, lineCap: .round, lineJoin: .round, miterLimit: 10)
    }
}

/// The manifest, decoded: the glyph for each word. Its other fields are
/// for scripts/icon-sets; the set's folder is `IconResources.setFolder`.
struct IconManifest: Decodable {
    var glyphs: [String: String]
}

/// Where the vendored set ships: `Icons/` in the app target's resource
/// bundle, found without SwiftPM's generated accessor (which stops the
/// process when the bundle is missing), in the places a build puts it: the
/// app's `Contents/Resources` (bin/build copies it there), and beside the
/// binary (a bare `swift build` or `swift run`).
enum IconResources {
    /// The bundle SwiftPM makes for the Devbox package's Devbox target.
    nonisolated static let bundleName = "Devbox_Devbox"
    /// The set's folder in `Icons/`, as the manifest's `folder` names it;
    /// fixed here so the missing mark loads without the manifest.
    static let setFolder = "tabler"

    static let folder: URL? = {
        let found = candidates.lazy.compactMap { url -> URL? in
            guard let icons = Bundle(url: url)?.resourceURL?.appending(path: "Icons") else { return nil }
            return FileManager.default.fileExists(atPath: icons.appending(path: "icons.json").path) ? icons : nil
        }.first
        // The log names the bundle, never a path on disk.
        if found == nil {
            NSLog("devbox: icons: no Icons folder in %@.bundle beside the app; every icon draws a crossed square",
                  bundleName)
        }
        return found
    }()

    static let manifest: IconManifest? = folder.flatMap { folder in
        guard let data = try? Data(contentsOf: folder.appending(path: "icons.json")) else {
            NSLog("devbox: icons: Icons/icons.json does not open")
            return nil
        }
        do {
            return try JSONDecoder().decode(IconManifest.self, from: data)
        } catch {
            NSLog("devbox: icons: Icons/icons.json does not read: %@", "\(error)")
            return nil
        }
    }

    nonisolated static var candidates: [URL] {
        var overrides: [URL] = []
        #if DEBUG
        let env = ProcessInfo.processInfo.environment
        if let override = env["PACKAGE_RESOURCE_BUNDLE_PATH"] ?? env["PACKAGE_RESOURCE_BUNDLE_URL"] {
            overrides = [URL(fileURLWithPath: override)]
        }
        #endif
        let places = overrides + [
            Bundle.main.resourceURL,
            Bundle.main.bundleURL,
            Bundle.main.executableURL?.deletingLastPathComponent(),
        ]
        return places.compactMap { $0?.appending(path: bundleName + ".bundle") }
    }
}

/// A glyph's size and weight against SF Symbols', measured from SF's own
/// drawing at 140 pt: a regular stroke is 0.0759 of the point size (medium
/// 0.0918, semibold 0.105), and a 24 grid whose glyphs span 20 units, at
/// 1.2 times the point size, puts a folder, gear, page and magnifier where
/// SF's sit. Tabler's glyphs span 18 units at the median, so its grid
/// draws 1.1 times larger again. An `IconView` given a frame `size` draws
/// as SF drew a symbol fitted to that frame: at a point size of about 0.9
/// of the frame's side.
extension Icon {
    static let strokeRatio: CGFloat = 0.0759
    static let gridRatio: CGFloat = 1.2
    static let frameRatio: CGFloat = 0.9
    /// How much larger than a 20 unit glyph's grid Tabler's draws.
    static let scale: CGFloat = 1.1

    static func side(pointSize: CGFloat) -> CGFloat {
        pointSize * gridRatio * scale
    }

    static func lineWidth(pointSize: CGFloat, weight: CGFloat = 1) -> CGFloat {
        pointSize * strokeRatio * weight
    }

    /// A weight as a multiple of the regular stroke.
    static func strokeWeight(_ weight: Font.Weight) -> CGFloat {
        switch weight {
        case .ultraLight, .thin: 0.7
        case .light: 0.85
        case .medium: 1.21
        case .semibold: 1.38
        case .bold, .heavy, .black: 1.55
        default: 1
        }
    }
}
