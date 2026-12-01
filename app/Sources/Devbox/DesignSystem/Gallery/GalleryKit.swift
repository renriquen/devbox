import SwiftUI

// The design system viewer's own pieces (not design system atoms; only the
// viewer uses them): a page's head, the example card, and the three looks
// of its text. Every font and colour of the viewer's own words is set here
// and nowhere else, so code, prose and a piece of the design system never
// look alike:
//
// - a title: the UI face at TypeSize.md, medium, in the body text;
// - prose (an explanation, a usage line, a page's summary): the UI face at
//   TypeSize.sm in the soft text, held to a readable width;
// - code: the monospace face at TypeSize.sm in the soft text, always on a
//   ground a step apart from what is around it (the example's code strip,
//   a page's file names);
// - and inside a stage, a label that names a variant (".ok", "bg"): the UI
//   face at TypeSize.xs in the muted text.

/// The viewer's sizes.
enum GalleryMetric {
    /// The index's width beside the page.
    static let index: CGFloat = 190
    /// The card's least width that holds the index beside a page and the
    /// pickers in the header; narrower, the index is a menu and the
    /// pickers a popover.
    static let wideCard: CGFloat = 960
    /// Prose's widest line.
    static let prose: CGFloat = 560
    /// Between two examples on a page.
    static let between: CGFloat = SectionMetric.between
}

/// A ground a stage may sit on: one of the plain grounds, where every role
/// the viewer draws its words in is contracted.
enum GalleryGround {
    case surface, bg, raised

    func color(_ t: Theme) -> Color {
        switch self {
        case .surface: t.surface
        case .bg: t.bg
        case .raised: t.raised
        }
    }

    /// The code strip's ground: a well (sunken) under a surface or raised
    /// stage; under a bg stage, which sunken equals, the surface, so it
    /// stays a step apart.
    func strip(_ t: Theme) -> Color {
        switch self {
        case .surface, .raised: t.sunken
        case .bg: t.surface
        }
    }
}

/// Prose: an explanation, a page's summary.
struct GalleryProse: View {
    @Environment(\.theme) private var t
    var text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.ui(TypeSize.sm)).foregroundStyle(t.textSoft)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: GalleryMetric.prose, alignment: .leading)
    }
}

/// Code, on a ground a step apart (`ground`).
struct GalleryCode: View {
    @Environment(\.theme) private var t
    var text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.mono(TypeSize.sm)).foregroundStyle(t.textSoft)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A label inside a stage that names a variant or a value.
struct GalleryVariant: View {
    @Environment(\.theme) private var t
    var text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.ui(TypeSize.xs)).foregroundStyle(t.textMuted)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A short rule for using a piece: do this, or do not.
struct GalleryUsage {
    var isDo: Bool
    var text: String

    static func `do`(_ text: String) -> GalleryUsage { GalleryUsage(isDo: true, text: text) }
    static func dont(_ text: String) -> GalleryUsage { GalleryUsage(isDo: false, text: text) }
}

/// A page's head: its title, larger, a sentence or two on what it covers,
/// and its source files in the code look.
struct GalleryPageHeader: View {
    @Environment(\.theme) private var t
    var page: GalleryPage

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            Text(page.title)
                .font(.ui(TypeSize.xxl, .semibold)).foregroundStyle(t.text)
                .accessibilityAddTraits(.isHeader)
            GalleryProse(page.summary)
            GalleryCode(page.files.joined(separator: "  "))
                .padding(.horizontal, Space.s3)
                .padding(.vertical, Space.s1)
                .background(t.sunken, in: RoundedRectangle(cornerRadius: Metric.radiusSM))
        }
    }
}

/// One example: its title, its explanation and any usage lines outside,
/// then the piece alone in a framed stage, and its code in a strip at the
/// stage's foot with a button that copies it. Only what is in the stage is
/// the design system.
struct GalleryExample<Stage: View>: View {
    @Environment(\.theme) private var t
    var title: String
    var detail: String?
    var usage: [GalleryUsage] = []
    var code: String?
    var ground: GalleryGround = .surface
    @ViewBuilder var stage: Stage

    var body: some View {
        let r = Metric.radiusLG
        VStack(alignment: .leading, spacing: Space.s3) {
            VStack(alignment: .leading, spacing: Space.s1) {
                Text(title)
                    .font(.ui(TypeSize.md, .medium)).foregroundStyle(t.text)
                    .accessibilityAddTraits(.isHeader)
                if let detail { GalleryProse(detail) }
                if !usage.isEmpty {
                    VStack(alignment: .leading, spacing: Space.s1) {
                        ForEach(usage.indices, id: \.self) { i in UsageLine(usage: usage[i]) }
                    }
                    .padding(.top, Space.s1)
                }
            }
            VStack(alignment: .leading, spacing: 0) {
                stage
                    .padding(Space.s6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(ground.color(t), in: UnevenRoundedRectangle(
                        topLeadingRadius: r, bottomLeadingRadius: code == nil ? r : 0,
                        bottomTrailingRadius: code == nil ? r : 0, topTrailingRadius: r))
                if let code {
                    Hairline()
                    CodeStrip(code: code)
                        .background(ground.strip(t), in: UnevenRoundedRectangle(
                            topLeadingRadius: 0, bottomLeadingRadius: r, bottomTrailingRadius: r, topTrailingRadius: 0))
                }
            }
            .overlay(RoundedRectangle(cornerRadius: r).strokeBorder(t.border, lineWidth: Line.hairline))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A usage line: a check or an x in the success or danger mark colour,
/// "Do" or "Don't" in the medium weight, then the rule, as prose.
private struct UsageLine: View {
    @Environment(\.theme) private var t
    var usage: GalleryUsage

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
            IconView(name: usage.isDo ? "check" : "x", size: Metric.iconXS)
                .foregroundStyle(usage.isDo ? t.success : t.danger)
            Text("\(Text(usage.isDo ? "Do:" : "Don't:").fontWeight(.medium)) \(usage.text)")
                .font(.ui(TypeSize.sm))
                .foregroundStyle(t.textSoft)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: GalleryMetric.prose, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The code at an example's foot and a button that copies it, saying it
/// copied for `CopyableValue.copiedFor` seconds.
private struct CodeStrip: View {
    @ReducedMotion private var reduceMotion
    var code: String
    @State private var copied = false
    @State private var presses = 0

    var body: some View {
        HStack(alignment: .top, spacing: Space.s3) {
            GalleryCode(code)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, Space.s1)
            IconButton(icon: copied ? "check" : "copy", help: copied ? "Copied" : "Copy the code") {
                CopyableValue.copy(code)
                presses += 1
                let press = presses
                withAnimation(Motion.animation(Motion.fast, reduced: reduceMotion)) { copied = true }
                Task {
                    try? await Task.sleep(for: .seconds(CopyableValue.copiedFor))
                    guard press == presses else { return }
                    withAnimation(Motion.animation(Motion.fast, reduced: reduceMotion)) { copied = false }
                }
            }
        }
        .padding(.leading, Space.s6)
        .padding(.trailing, Space.s3)
        .padding(.vertical, Space.s2)
    }
}

/// A page's examples one under another.
struct GalleryPageBody<Content: View>: View {
    var page: GalleryPage
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: GalleryMetric.between) {
            GalleryPageHeader(page: page)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One step of a guide: what to do, and the code it names.
struct GalleryStep {
    var text: String
    var code: String?

    init(_ text: String, code: String? = nil) {
        self.text = text
        self.code = code
    }
}

/// A guide's numbered steps under a head (the Guide pages): the head in
/// the title look, each step its number and words in the prose look, and
/// the code it names under them in the code look, on the bg as a page's
/// file names are.
struct GallerySteps: View {
    @Environment(\.theme) private var t
    var title: String
    var steps: [GalleryStep]

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            Text(title)
                .font(.ui(TypeSize.md, .medium)).foregroundStyle(t.text)
                .accessibilityAddTraits(.isHeader)
            ForEach(steps.indices, id: \.self) { i in
                HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                    Text("\(i + 1).")
                        .font(.ui(TypeSize.sm)).foregroundStyle(t.textSoft).monospacedDigit()
                        .frame(width: Space.s6, alignment: .trailing)
                    VStack(alignment: .leading, spacing: Space.s1) {
                        GalleryProse(steps[i].text)
                        if let code = steps[i].code {
                            GalleryCode(code)
                                .padding(.horizontal, Space.s3)
                                .padding(.vertical, Space.s1)
                                .background(t.sunken, in: RoundedRectangle(cornerRadius: Metric.radiusSM))
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: swatches and the legibility rows

/// Colours in a grid that wraps to the width given.
struct GallerySwatchGrid<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Space.s5, alignment: .leading)],
                  alignment: .leading, spacing: Space.s5) {
            content
        }
    }
}

/// A colour: its chip (over the raised ground, so a translucent one shows
/// as it would on a card), its name and, for a palette colour, its hex.
/// The chip's edge is the outline role, which all but vanishes on a bright
/// chip and still parts a dark one from the ground.
struct GallerySwatch: View {
    @Environment(\.theme) private var t
    var color: Color
    var name: String
    var detail: String?

    var body: some View {
        HStack(spacing: Space.s3) {
            RoundedRectangle(cornerRadius: Metric.radiusMD)
                .fill(t.raised)
                .overlay(RoundedRectangle(cornerRadius: Metric.radiusMD).fill(color))
                .overlay(RoundedRectangle(cornerRadius: Metric.radiusMD).strokeBorder(t.outline, lineWidth: Line.hairline))
                .frame(width: 32, height: 24)
            VStack(alignment: .leading, spacing: Space.s0) {
                GalleryVariant(name)
                if let detail { GalleryVariant(detail) }
            }
        }
    }
}

/// One role of the legibility contract: its name, what it is for and its
/// bar, then a sample on each of its grounds.
struct GalleryLegibilityRow: View {
    @Environment(\.theme) private var t
    var rule: Theme.Legibility

    var body: some View {
        HStack(alignment: .top, spacing: Space.s5) {
            VStack(alignment: .leading, spacing: Space.s0) {
                GalleryVariant("t.\(rule.role)")
                GalleryVariant(rule.purpose)
                GalleryVariant(barText)
            }
            .frame(width: 170, alignment: .leading)
            if let bar = rule.bar.ratio {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: Space.s2, alignment: .leading)],
                          alignment: .leading, spacing: Space.s2) {
                    ForEach(rule.grounds, id: \.name) { g in
                        LegibilitySample(ink: t.roles[keyPath: rule.path], ground: t.roles[keyPath: g.path],
                                         groundName: g.name, bar: bar, words: rule.bar == .text)
                    }
                }
            }
        }
    }

    private var barText: String {
        switch rule.bar {
        case .text: "words, 4.5 to 1"
        case .mark: "a line or mark, 3 to 1"
        case .none: "no bar"
        }
    }
}

/// A role on one ground: "Aa" for words, a dot and an outline for a mark,
/// then the measured ratio and the ground's name. A pair under its bar
/// says so in a word and an icon, not by colour alone.
private struct LegibilitySample: View {
    @Environment(\.theme) private var t
    var ink: RGB
    var ground: RGB
    var groundName: String
    var bar: Double
    var words: Bool

    var body: some View {
        let ratio = ink.contrast(ground)
        let passes = ratio >= bar
        VStack(alignment: .leading, spacing: Space.s0) {
            Group {
                if words {
                    Text("Aa").font(.ui(TypeSize.sm, .medium))
                } else {
                    HStack(spacing: Space.s1) {
                        Circle().frame(width: 7, height: 7)
                        RoundedRectangle(cornerRadius: Metric.radiusSM).strokeBorder(lineWidth: Line.hairline)
                            .frame(width: 16, height: 10)
                    }
                }
            }
            .foregroundStyle(ink.color)
            .frame(maxWidth: .infinity)
            .frame(height: Control.xs)
            .background(ground.color, in: RoundedRectangle(cornerRadius: Metric.radiusSM))
            .overlay(RoundedRectangle(cornerRadius: Metric.radiusSM).strokeBorder(t.outline, lineWidth: Line.hairline))
            if passes {
                GalleryVariant(String(format: "%.2f", ratio))
            } else {
                HStack(spacing: Space.s0) {
                    IconView(name: "warning", size: Metric.iconXS)
                    Text("fails \(String(format: "%.2f", ratio))").font(.ui(TypeSize.xs))
                }
                .foregroundStyle(t.dangerText)
            }
            GalleryVariant(groundName).lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A token drawn as a bar of its length beside its name and value.
struct GalleryMeasure: View {
    @Environment(\.theme) private var t
    var name: String
    var value: CGFloat
    /// The room the bars are drawn in, so the names line up.
    var room: CGFloat = 60

    var body: some View {
        HStack(spacing: Space.s5) {
            Rectangle().fill(t.accentLine).frame(width: value, height: 6)
                .frame(width: room, alignment: .leading)
            GalleryVariant("\(name) \(GalleryTables.number(value))")
        }
    }
}
