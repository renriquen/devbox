import SwiftUI

/// Where a person is in a flow of a few named steps: a row of numbered
/// circles `Control.xs` across, each with its name beside it, joined by
/// hairlines that take the width left over. Each step is in one of three
/// states, told by its mark and its words, never by colour alone:
///
/// - done (before `current`): a check in the success mark colour, in a ring
///   of it, the name in the soft text;
/// - current: its number in the accent's words on the accent's tint, in a
///   ring of the accent's outline, the name in the body text's medium weight;
/// - coming (after `current`): its number in the faint text in a ring of
///   the border, the name in the muted text.
///
/// For the plain grounds (bg, surface, raised), where the contract lets
/// the success mark and the faint text sit. Shows only: not pressable.
/// `current` is an index into `steps`; past the last, every step is done.
/// A name is one line, cut at its end when the row is short of room.
/// VoiceOver hears each step as one element: "Step 2 of 3, Name, current"
/// (or "done", or "not started").
struct StepIndicator: View {
    @Environment(\.theme) private var t
    var steps: [String]
    var current: Int

    var body: some View {
        HStack(spacing: Space.s3) {
            ForEach(steps.indices, id: \.self) { i in
                if i > 0 {
                    Hairline().frame(minWidth: Space.s6)
                }
                step(i)
                    .layoutPriority(1)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private enum Phase { case done, current, coming }

    private func phase(_ i: Int) -> Phase {
        i < current ? .done : i == current ? .current : .coming
    }

    private func step(_ i: Int) -> some View {
        let phase = phase(i)
        return HStack(spacing: Space.s2) {
            mark(i, phase)
            Text(steps[i])
                .font(.ui(TypeSize.sm, phase == .current ? .medium : .regular))
                .foregroundStyle(phase == .current ? t.text : phase == .done ? t.textSoft : t.textMuted)
                .lineLimit(1).truncationMode(.tail)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(i + 1) of \(steps.count), \(steps[i]), \(word(phase))")
    }

    @ViewBuilder private func mark(_ i: Int, _ phase: Phase) -> some View {
        let circle = Circle()
        Group {
            switch phase {
            case .done:
                IconView(name: "check", size: Metric.iconXS)
                    .foregroundStyle(t.success)
                    .frame(width: Control.xs, height: Control.xs)
                    .overlay(circle.strokeBorder(t.success, lineWidth: Line.hairline))
            case .current:
                number(i).foregroundStyle(t.accentText)
                    .background(t.accentFill, in: circle)
                    .overlay(circle.strokeBorder(t.accentLine, lineWidth: Line.hairline))
            case .coming:
                number(i).foregroundStyle(t.textFaint)
                    .overlay(circle.strokeBorder(t.border, lineWidth: Line.hairline))
            }
        }
    }

    private func number(_ i: Int) -> some View {
        Text("\(i + 1)")
            .font(.ui(TypeSize.sm, .medium))
            .monospacedDigit()
            .frame(width: Control.xs, height: Control.xs)
    }

    private func word(_ phase: Phase) -> String {
        switch phase {
        case .done: "done"
        case .current: "current"
        case .coming: "not started"
        }
    }
}
