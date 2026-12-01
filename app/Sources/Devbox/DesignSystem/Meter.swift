import AppKit
import SwiftUI

/// How much of something is used (a disk, memory, a quota): a quantity
/// that sits still, where ProgressBar is work under way, drawn by macOS.
/// A capsule track `Metric.meterH` tall on the track ground, ringed by the
/// outline so its length shows on any ground, the used part over it from
/// the leading end in the accent's icon colour; at or past `warnAt` in
/// warning's mark colour, and the warning icon says it too, so it is not
/// told by colour alone. `value` runs from 0 to 1, held there.
///
/// Over the track, an optional `label` at the left in the soft text and
/// the caller's words for the value at the right ("6.1 of 8 GB", else the
/// percentage) in the muted text's tabular digits, the warning icon before
/// them. `compact` leaves that line out, for a table cell or a row: the
/// track then fills the width given less a slot for the warning icon at
/// its end, kept empty below the warning point so meters in a column
/// line up. The used part's colours are contracted on the track.
///
/// VoiceOver hears one element: the label ("Used" without one, nothing for
/// a compact one, which its table column names), and as
/// its value the words (else the percentage), then "high" at or past
/// `warnAt`.
struct Meter: View {
    @Environment(\.theme) private var t
    var value: Double
    var label: String?
    /// The value in words: "6.1 of 8 GB".
    var valueText: String?
    /// Where it turns to warning: 0.9 by default, nil for never.
    var warnAt: Double? = 0.9
    var compact = false

    var body: some View {
        let shown = min(1, max(0, value))
        let high = warnAt.map { shown >= $0 } ?? false
        Group {
            if compact {
                HStack(spacing: Space.s2) {
                    track(shown, high: high)
                    warningMark.opacity(high ? 1 : 0)
                }
            } else {
                VStack(alignment: .leading, spacing: Space.s1) {
                    HStack(spacing: Space.s2) {
                        if let label {
                            Text(label).foregroundStyle(t.textSoft).lineLimit(1).truncationMode(.tail)
                        }
                        Spacer(minLength: Space.s3)
                        if high { warningMark }
                        Text(words(shown)).foregroundStyle(t.textMuted).monospacedDigit().lineLimit(1)
                    }
                    .font(.ui(TypeSize.sm))
                    track(shown, high: high)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        // A compact one is named by where it sits (a table's column).
        .accessibilityLabel(label ?? (compact ? "" : "Used"))
        .accessibilityValue(high ? "\(words(shown)), high" : words(shown))
    }

    private func words(_ shown: Double) -> String {
        valueText ?? "\(Int((shown * 100).rounded()))%"
    }

    private var warningMark: some View {
        IconView(name: "warning", size: Metric.iconXS).foregroundStyle(t.warning)
    }

    private func track(_ shown: Double, high: Bool) -> some View {
        Capsule().fill(t.track)
            // Under the used part, which is measured on the track alone.
            .overlay(Capsule().strokeBorder(t.outline, lineWidth: Line.hairline))
            .overlay(alignment: .leading) {
                GeometryReader { g in
                    Capsule().fill(high ? t.warning : t.accentQuiet)
                        // A sliver still shows a little of a capsule.
                        .frame(width: shown > 0 ? max(Metric.meterH, g.size.width * shown) : 0)
                }
            }
            .frame(height: Metric.meterH)
    }
}
