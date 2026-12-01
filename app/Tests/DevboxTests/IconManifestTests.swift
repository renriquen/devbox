import Foundation
import Testing
@testable import Devbox

// The icon manifest, read the way the app reads it: through IconResources
// and IconLibrary. Under swift test the app's own places for its resource
// bundle (beside the main bundle) are the test runner's, so the test points
// the app's own DEBUG override (PACKAGE_RESOURCE_BUNDLE_PATH) at the bundle
// SwiftPM builds beside this test bundle, before anything reads it, and
// fails rather than skips when it is not there.
//
// Scope: every word the manifest names draws a glyph. A word the code uses
// but the manifest leaves out is not caught here; it still shows only as
// the missing mark (the bug glyph) at run time.

/// A class of this test module, to find the test bundle on disk.
private final class Here {}

/// The folder SwiftPM builds the app's resource bundle into: the one this
/// test bundle sits in. The app's override names that folder, and the
/// lookup appends the bundle's name.
private func buildFolder() -> URL {
    Bundle(for: Here.self).bundleURL.deletingLastPathComponent()
}

/// The manifest's text and folder, through the app's own lookup.
private func appIcons() throws -> (folder: URL, manifest: IconManifest) {
    let build = buildFolder()
    setenv("PACKAGE_RESOURCE_BUNDLE_PATH", build.path, 1)
    let folder = try #require(IconResources.folder,
                              "the app's lookup found no Icons folder in \(IconResources.bundleName).bundle beside the tests")
    let manifest = try #require(IconResources.manifest, "Icons/icons.json did not decode")
    return (folder, manifest)
}

@Test func manifestLoadsWithWords() throws {
    let (folder, manifest) = try appIcons()
    #expect(folder.lastPathComponent == "Icons")
    #expect(!manifest.glyphs.isEmpty, "the manifest names no words")
    #expect(manifest.glyphs[IconLibrary.missingWord] != nil, "the missing mark's word \(IconLibrary.missingWord) is not in the manifest")
}

@Test func everyWordDrawsAGlyph() throws {
    let (folder, manifest) = try appIcons()
    var failures: [String] = []
    for (word, name) in manifest.glyphs.sorted(by: { $0.key < $1.key }) {
        let file = name.hasSuffix("+fill") ? String(name.dropLast(5)) : name
        let url = folder.appending(path: IconResources.setFolder).appending(path: file + ".svg")
        guard let data = try? Data(contentsOf: url) else {
            failures.append("\(word): no \(IconResources.setFolder)/\(file).svg")
            continue
        }
        do { _ = try IconSVG.parse(data) } catch {
            failures.append("\(word): \(file).svg does not parse: \(error)")
            continue
        }
        // And through the library the views draw with, +fill included.
        if IconLibrary.shared.glyph(word) == nil { failures.append("\(word): IconLibrary gives no glyph for \(name)") }
    }
    #expect(failures.isEmpty, "\(failures.count) words draw no glyph:\n\(failures.joined(separator: "\n"))")
    #expect(manifest.glyphs.values.contains { $0.hasSuffix("+fill") }, "no +fill glyph to check")
}

@Test func noWordIsListedTwice() throws {
    // Decoding keeps one of two equal keys without a word, so the keys are
    // read from the manifest's text.
    let (folder, _) = try appIcons()
    let text = try String(contentsOf: folder.appending(path: "icons.json"), encoding: .utf8)
    let start = try #require(text.range(of: "\"glyphs\""), "no glyphs object in icons.json")
    let body = text[start.upperBound...]
    let open = try #require(body.firstIndex(of: "{"))
    let close = try #require(body[open...].firstIndex(of: "}"))
    let key = try Regex(#""([^"]+)"\s*:"#)
    let keys = body[open...close].matches(of: key).compactMap { $0.output[1].substring.map(String.init) }
    #expect(!keys.isEmpty, "read no keys from the glyphs object")
    let twice = Dictionary(grouping: keys, by: { $0 }).filter { $0.value.count > 1 }.keys.sorted()
    #expect(twice.isEmpty, "listed more than once: \(twice)")
}
