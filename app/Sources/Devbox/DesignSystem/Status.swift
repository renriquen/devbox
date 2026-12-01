import AppKit
import SwiftUI

// A state shown as a mark and a word: the mark alone (StatusMark), which
// TaskList and a two-line OptionRow also draw, and the mark with its word
// (StatusLabel).

/// A state's mark, in a square `size` points across. Each kind has its own
/// shape, so the state is never told by colour alone, and its own colour:
///
/// - idle (stopped, off, pending): a hollow circle in the faint text;
/// - working: a Spinner (the design system's turning arc, still under
///   Reduce Motion), in the accent's icon colour;
/// - ok (running, on, healthy): a filled circle in the success colour;
/// - done (finished): a check in the success colour;
/// - attention (waiting on a person): the warning mark in warning's;
/// - failed: an x in danger's;
/// - unknown (no word yet, out of reach): a circled question mark in the
///   faint text.
///
/// These are mark roles the contract sets on the bg, surface and raised
/// grounds. On another ground (a row under the pointer, pressed or
/// selected) give `ink`, a role the contract sets on that ground, which
/// the Spinner takes too; the shape still says the state. Decoration to
/// VoiceOver: the words beside it say the state.
struct StatusMark: View {
    enum Kind {
        case idle, working, ok, done, attention, failed, unknown
    }

    @Environment(\.theme) private var t
    var kind: Kind
    var size: CGFloat = Metric.iconSM
    /// The mark's colour in place of its kind's, for a ground its own is
    /// not set on.
    var ink: Color?

    var body: some View {
        Group {
            switch kind {
            case .working:
                Spinner(size: .sm, tint: ink)
            default:
                IconView(name: icon, size: size).foregroundStyle(ink ?? kindInk)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var icon: String {
        switch kind {
        case .idle: "circle"
        case .ok: "dot"
        case .done: "check"
        case .attention: "warning"
        case .failed: "x"
        case .unknown: "unknown"
        case .working: ""
        }
    }

    private var kindInk: Color {
        switch kind {
        case .idle, .unknown: t.textFaint
        case .working: t.accentQuiet
        case .ok, .done: t.success
        case .attention: t.warning
        case .failed: t.danger
        }
    }
}

/// A state as its mark (StatusMark) and the caller's word for it (`title`:
/// "Running", "Stopped", "Out of space"), never the mark alone: the word in
/// the soft text, one line, cut at its end. Two sizes: `.sm` for a row
/// (the mark `Metric.iconXS`, the word `TypeSize.sm`) and `.md` for a
/// header (`Metric.iconSM`, `TypeSize.md`). For the bg, surface and raised
/// grounds, where the contract sets the marks and the word's colour.
/// VoiceOver hears one element, the word: say the state in it.
struct StatusLabel: View {
    enum Size {
        case sm, md

        var mark: CGFloat {
            switch self {
            case .sm: Metric.iconXS
            case .md: Metric.iconSM
            }
        }

        var type: CGFloat {
            switch self {
            case .sm: TypeSize.sm
            case .md: TypeSize.md
            }
        }
    }

    @Environment(\.theme) private var t
    var kind: StatusMark.Kind
    var title: String
    var size: Size = .sm

    var body: some View {
        let halfCap = NSFont.systemFont(ofSize: size.type).capHeight / 2
        HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
            StatusMark(kind: kind, size: size.mark)
                // The mark's middle on the middle of the word's capitals.
                .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + halfCap }
            Text(title)
                .font(.ui(size.type))
                .foregroundStyle(t.textSoft)
                .lineLimit(1).truncationMode(.tail)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
    }
}
