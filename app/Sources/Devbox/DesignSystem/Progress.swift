import SwiftUI

// Work under way: macOS's own bar for work whose length is known or not,
// and the design system's own spinner for a wait in a small place.

/// Work under way as macOS's own linear progress bar, tinted with the
/// accent's icon colour, as wide as it is given; how much of something is
/// used, a quantity that sits still, is a Meter. `value` runs from 0 to 1
/// (held there); nil is work of unknown length, which the system shows
/// moving. Over the bar, an optional `label` at the left in the soft text
/// and, while the value is known, the percentage at the right in the muted
/// text's tabular digits, so the number does not jitter as it climbs.
/// VoiceOver hears the bar named by the label ("Progress" without one),
/// with the system's percentage as its value.
struct ProgressBar: View {
    @Environment(\.theme) private var t
    var value: Double?
    var label: String?

    var body: some View {
        let shown = value.map { min(1, max(0, $0)) }
        VStack(alignment: .leading, spacing: Space.s1) {
            if label != nil || shown != nil {
                HStack(spacing: Space.s3) {
                    if let label {
                        Text(label).foregroundStyle(t.textSoft)
                            .lineLimit(1).truncationMode(.tail)
                    }
                    Spacer(minLength: 0)
                    if let shown {
                        Text("\(Int((shown * 100).rounded()))%").foregroundStyle(t.textMuted)
                            .monospacedDigit()
                    }
                }
                .font(.ui(TypeSize.sm))
                .accessibilityHidden(true)
            }
            Group {
                if let shown {
                    ProgressView(value: shown)
                } else {
                    ProgressView().progressViewStyle(.linear)
                }
            }
            .tint(t.accentQuiet)
            .labelsHidden()
            .accessibilityLabel(label ?? "Progress")
        }
    }
}

/// A wait, drawn by the design system: an open arc, three quarters of a
/// circle with round ends, turning at an even pace once every
/// `Motion.turn`. It fills a square of an icon's size and is drawn as an
/// outline icon's circle is in that square (its size, its stroke), so it
/// can stand in for one and sits level with the marks beside it (a busy
/// TextButton's, a running TaskList step's). Its ink is the accent's icon
/// colour, a mark the contract holds on bg, surface and raised; `tint`
/// replaces it on a ground that colour is not held on (a row under the
/// pointer: StatusMark's `ink`; a busy button: its icon's ink). Under
/// Reduce Motion (`ReducedMotion`) the arc stands still, its gap still
/// telling it from the idle mark's whole circle. VoiceOver hears "In
/// progress"; where the words beside it say what waits, hide it
/// (`accessibilityHidden`).
struct Spinner: View {
    /// The square it fills.
    enum Size {
        /// An icon's square beside small words: `Metric.iconSM`.
        case sm
        /// A larger icon's square: `Metric.iconLG`.
        case md

        var side: CGFloat {
            switch self {
            case .sm: Metric.iconSM
            case .md: Metric.iconLG
            }
        }
    }

    /// How much of the circle the arc draws: the rest is its gap.
    static let sweep = 0.75
    /// An outline icon's circle on its grid: 18 units across of 24.
    static let circleShare = 0.75

    @Environment(\.theme) private var t
    @ReducedMotion private var still
    var size: Size = .sm
    var tint: Color?
    @State private var turning = false

    var body: some View {
        let turns = turning && !still
        // As IconView draws a glyph in a frame of this side.
        let point = size.side * Icon.frameRatio
        let circle = Icon.side(pointSize: point) * Self.circleShare
        Circle()
            .trim(from: 0, to: Self.sweep)
            .stroke(tint ?? t.accentQuiet,
                    style: StrokeStyle(lineWidth: Icon.lineWidth(pointSize: point), lineCap: .round))
            .frame(width: circle, height: circle)
            // Repeats on the render server: no timer, no layout pass. The
            // animation holds the turn alone, so a move of the spinner
            // itself (a button going busy, a step gaining its detail) is
            // never caught in the repeat.
            .animation(turns ? .linear(duration: Motion.turn).repeatForever(autoreverses: false) : nil) { arc in
                arc.rotationEffect(.degrees(turns ? 360 : 0))
            }
            .frame(width: size.side, height: size.side)
            .onAppear { turning = true }
            .onDisappear { turning = false }
            .accessibilityElement()
            .accessibilityLabel("In progress")
    }
}
