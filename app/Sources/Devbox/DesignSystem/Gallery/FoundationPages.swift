import SwiftUI

// The viewer's Foundations pages but metrics: palette, semantic roles,
// legibility, type and icons.

struct PalettePage: View {
    @Environment(\.theme) private var t

    var body: some View {
        GalleryPageBody(page: .palette) {
            GalleryExample(title: "\(t.flavorChoice.title) palette",
                           detail: "The picked flavor's 26 colours: the accents first, then the neutrals from the text to the window's ground. Pick another flavor to see its own.",
                           code: "Palette.latte, .frappe, .macchiato, .mocha\nt.palette.<name>, RGB.hex") {
                GallerySwatchGrid {
                    ForEach(GalleryTables.palette, id: \.name) { entry in
                        let rgb = t.palette[keyPath: entry.path]
                        GallerySwatch(color: rgb.color, name: entry.name, detail: rgb.hex)
                    }
                }
            }
        }
    }
}

struct RolesPage: View {
    @Environment(\.theme) private var t

    /// Each group's rules, as Theme.Roles' own list and the contract state
    /// them.
    private static let usage: [String: [GalleryUsage]] = [
        "Grounds": [.do("Lay the window on bg, cards and dialogs on surface, what stands above its ground (a popover, a floating notice, a button's plate, a choice tile) on raised, and what is set into it (fields, log boxes, code, keycaps, a segmented control's track) on sunken."),
                    .do("Tell a field from its ground by its line: sunken equals bg.")],
        "Lines": [.do("Outline an input with fieldLine at rest and focusLine while focused; the border lines are decoration, with no bar.")],
        "Text": [.do("Keep textFaint on the plain grounds: bg, surface, raised, sunken."),
                 .dont("Put words in textDim: it is for decoration only.")],
        "Neutral interaction": [.do("On the hover ground, set words in text or textSoft; the quieter text roles are not set there.")],
        "Accent": [.dont("Put accent words on accentFillStrong: only body text is set on it.")],
        "Status": [.do("Pair a status colour with a word or an icon: four accents share the status hues.")],
        "Overlays and shadows": [.dont("Give a view a shadow of its own: take one with .elevation(_:).")],
    ]

    var body: some View {
        GalleryPageBody(page: .roles) {
            ForEach(GalleryTables.roles, id: \.group) { group in
                GalleryExample(title: group.group, detail: group.detail, usage: Self.usage[group.group] ?? [],
                               code: group.roles.map { "t.\($0.name)" }.joined(separator: ", ")) {
                    GallerySwatchGrid {
                        ForEach(group.roles, id: \.name) { role in
                            GallerySwatch(color: t[keyPath: role.path], name: role.name)
                        }
                    }
                }
            }
        }
    }
}

struct LegibilityPage: View {
    @Environment(\.theme) private var t

    var body: some View {
        GalleryPageBody(page: .legibility) {
            GalleryExample(title: "The contract",
                           detail: "Every role with a bar, drawn on each of its grounds with the contrast measured now (\(t.flavorChoice.title), \(t.accentChoice.title)). A pair under its bar says fails, with an icon.",
                           usage: [.do("Draw a role only on the grounds its line lists: only those are measured.")],
                           code: "Theme.contract, Theme.Legibility, Theme.Bar\nRGB.contrast(_:), RGB.legible(on:atLeast:toward:)") {
                VStack(alignment: .leading, spacing: Space.s5) {
                    ForEach(Theme.contract, id: \.role) { rule in
                        GalleryLegibilityRow(rule: rule)
                    }
                }
            }
        }
    }
}

struct TypePage: View {
    @Environment(\.theme) private var t

    var body: some View {
        GalleryPageBody(page: .type) {
            GalleryExample(title: "Type scale",
                           detail: "Every size, in the UI face and in the monospace face.",
                           code: "TypeSize.xs, .sm, .md, .lg, .xl, .xxl\nFont.ui(_:_:), Font.mono(_:_:)") {
                VStack(alignment: .leading, spacing: Space.s5) {
                    ForEach(GalleryTables.typeSizes, id: \.name) { step in
                        VStack(alignment: .leading, spacing: Space.s1) {
                            GalleryVariant("\(step.name) \(GalleryTables.number(step.size))")
                            HStack(alignment: .firstTextBaseline, spacing: Space.s6) {
                                Text("The quick brown fox").font(.ui(step.size)).foregroundStyle(t.text)
                                Text("let x = 0x2a").font(.mono(step.size)).foregroundStyle(t.textSoft)
                            }
                        }
                    }
                }
            }
            GalleryExample(title: "Line box",
                           detail: "Body text's line is 1.55 times its size; SF's own leading is shorter. The outline shows the box.",
                           code: ".line(TypeSize.md)") {
                Text("One line").font(.ui(TypeSize.md)).foregroundStyle(t.text)
                    .line(TypeSize.md)
                    .border(t.accentLine)
            }
        }
    }
}

struct IconsPage: View {
    @Environment(\.theme) private var t

    var body: some View {
        GalleryPageBody(page: .icons) {
            GalleryExample(title: "Icon words",
                           detail: "Every word the app draws an icon for, and under it the glyph that draws it. A glyph marked +fill is filled in.",
                           usage: [.do("Add a word to icons.json, then run scripts/icon-sets to fetch its glyph.")],
                           code: "Icon.words, Icon.glyphName(_:)\nIconView(name:size:)") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Space.s5, alignment: .leading)],
                          alignment: .leading, spacing: Space.s5) {
                    ForEach(GalleryTables.icons, id: \.self) { word in
                        HStack(spacing: Space.s3) {
                            IconView(name: word, size: Metric.iconLG).foregroundStyle(t.text)
                            VStack(alignment: .leading, spacing: Space.s0) {
                                GalleryVariant(word)
                                GalleryVariant(Icon.glyphName(word) ?? "").lineLimit(1).truncationMode(.middle)
                            }
                        }
                    }
                }
            }
            GalleryExample(title: "Icon sizes",
                           detail: "An icon fitted to each icon size, its square outlined.",
                           code: "IconView(name:size: Metric.iconXS, .iconSM, .iconMD, .iconLG, .iconXL)") {
                HStack(alignment: .bottom, spacing: Space.s7) {
                    ForEach(GalleryTables.iconSizes, id: \.name) { m in
                        VStack(alignment: .leading, spacing: Space.s2) {
                            IconView(name: "gear", size: m.value)
                                .foregroundStyle(t.text)
                                .overlay(Rectangle().strokeBorder(t.borderStrong, lineWidth: Line.hairline))
                            GalleryVariant("\(m.name) \(GalleryTables.number(m.value))")
                        }
                    }
                }
            }
            GalleryExample(title: "Stroke weights",
                           detail: "Sized as type is, an icon takes a weight, its stroke a multiple of the regular one's.",
                           code: "IconView(name:pointSize:weight:)\nIcon.strokeWeight(_:)") {
                HStack(alignment: .bottom, spacing: Space.s7) {
                    ForEach(GalleryTables.iconWeights, id: \.name) { w in
                        VStack(alignment: .leading, spacing: Space.s2) {
                            IconView(name: "folder", pointSize: Metric.iconLG, weight: w.weight)
                                .foregroundStyle(t.text)
                            GalleryVariant("\(w.name) \(GalleryTables.number(Icon.strokeWeight(w.weight)))")
                        }
                    }
                }
            }
            GalleryExample(title: "Missing glyph",
                           detail: "A word the manifest does not name draws this mark in the danger colour, and is logged once.",
                           code: "IconView(name: \"\(GalleryTables.missingWord)\", size:)") {
                HStack(spacing: Space.s7) {
                    IconView(name: GalleryTables.missingWord, size: Metric.iconLG).foregroundStyle(t.text)
                    IconView(name: GalleryTables.missingWord, size: Metric.iconSM).foregroundStyle(t.text)
                }
            }
        }
    }
}
