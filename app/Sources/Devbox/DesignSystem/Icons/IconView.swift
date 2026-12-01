import SwiftUI

/// The app's icon words. Views name an icon by its word; which glyph
/// draws it is the manifest's business (`Resources/Icons/icons.json`,
/// Tabler Icons, outline), so a change of glyph never reaches a view.
enum Icon {
    /// Every word the manifest names, sorted.
    static var words: [String] { IconLibrary.shared.table.keys.sorted() }

    /// The Tabler glyph that draws `word` (`+fill` for its solid variant),
    /// nil for a word with none.
    static func glyphName(_ word: String) -> String? { IconLibrary.shared.table[word] }
}

/// An icon word in the vendored set (`IconLibrary`), tinted by the
/// foreground style. Given a `size`, the glyph fits a square frame of that
/// side; given a `pointSize` and a weight, it is sized as type is, as SF
/// draws a symbol set in a font. A word with no glyph draws the missing
/// mark instead, in the theme's danger colour whatever the foreground
/// style: the bug glyph, or a crossed square when the resources are not
/// found. Decoration to VoiceOver: the control or text it sits in says
/// what it means.
struct IconView: View {
    @Environment(\.theme) private var t
    var name: String
    var size: CGFloat
    var weight: Font.Weight?

    init(name: String, size: CGFloat = Metric.iconSM) {
        self.name = name
        self.size = size
    }

    init(name: String, pointSize: CGFloat, weight: Font.Weight = .regular) {
        self.name = name
        self.size = pointSize
        self.weight = weight
    }

    var body: some View {
        Group {
            if let weight {
                glyph(pointSize: size, weight: Icon.strokeWeight(weight))
            } else {
                glyph(pointSize: size * Icon.frameRatio, weight: 1)
                    .frame(width: size, height: size)
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private func glyph(pointSize: CGFloat, weight: CGFloat) -> some View {
        let side = Icon.side(pointSize: pointSize)
        let lineWidth = Icon.lineWidth(pointSize: pointSize, weight: weight)
        if let shape = IconLibrary.shared.shape(name, side: side, lineWidth: lineWidth) {
            Path(shape).frame(width: side, height: side)
        } else {
            Path(IconLibrary.shared.missingShape(side: side, lineWidth: lineWidth))
                .fill(t.danger)
                .frame(width: side, height: side)
        }
    }
}
