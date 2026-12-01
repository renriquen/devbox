import SwiftUI

// The theme's pickers: a flavor as a chip, and the 14 accents as a row of
// dots. Each takes plain values and acts through its closure or binding,
// so it applies as it is picked wherever it is placed.

/// A flavor to pick: its swatch and its name, the accent's tint and line
/// on the one picked.
struct FlavorChip: View {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dialogInert) private var inert
    var flavor: Flavor
    var accent: Accent
    var on: Bool
    var action: () -> Void
    @State private var hovering = false

    var body: some View {
        let hover = hovering && !inert
        Button(action: action) {
            HStack(spacing: Space.s2) {
                FlavorSwatch(flavor: flavor, accent: accent)
                Text(flavor.title)
                    .font(.ui(TypeSize.sm, on ? .medium : .regular))
                    .foregroundStyle(on ? t.text : t.textSoft)
            }
            .padding(.leading, Space.s2)
            .padding(.trailing, Space.s4)
            .frame(height: Control.sm)
            .background(on ? t.accentFill : hover ? t.hoverSoft : t.sunken, in: RoundedRectangle(cornerRadius: Metric.radiusMD))
            .overlay(RoundedRectangle(cornerRadius: Metric.radiusMD)
                .strokeBorder(on ? t.accentLine : hover ? t.borderStrong : t.border, lineWidth: Line.hairline))
            .contentShape(Rectangle())
        }
        .buttonStyle(BareButtonStyle())
        .focusRing(cornerRadius: Metric.radiusMD)
        .opacity(isEnabled ? 1 : Opacity.disabled)
        .onHover { hovering = $0 }
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A button drawn by its label alone: unlike the plain style, it does not
/// fade its label when disabled, so a picker or form control dims by its
/// own rule (at the atom, `Opacity.disabled`) and not under an open
/// dialog.
struct BareButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label }
}

/// A flavor in small: a disc of its ground, ringed by its border's color,
/// with the accent in its own version at the middle.
private struct FlavorSwatch: View {
    var flavor: Flavor
    var accent: Accent

    /// The disc's side, and the accent's dot at its middle.
    static let side: CGFloat = 14
    static let dot: CGFloat = 6

    var body: some View {
        let p = flavor.palette
        Circle()
            .fill(p.base.color)
            .overlay(Circle().strokeBorder(p.surface1.color, lineWidth: Line.hairline))
            .overlay(Circle().fill(accent.rgb(in: flavor).color).frame(width: Self.dot, height: Self.dot))
            .frame(width: Self.side, height: Self.side)
    }
}

/// The 14 accents as dots in `flavor`'s hues, one row, a ring around the
/// one picked. A dot's button is the dot with its ring's room around it,
/// so the focus ring sits outside the picked ring; it lays out at the
/// dot's own size, the room over the gaps.
struct AccentDots: View {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var isEnabled
    var flavor: Flavor
    @Binding var selection: Accent

    /// A dot's side.
    static let dot: CGFloat = 16

    var body: some View {
        let ringRoom: CGFloat = 3
        HStack(spacing: Space.s3) {
            ForEach(Accent.allCases) { a in
                Button { selection = a } label: {
                    Circle().fill(a.rgb(in: flavor).color)
                        .frame(width: Self.dot, height: Self.dot)
                        .overlay(Circle().strokeBorder(selection == a ? t.text : .clear, lineWidth: Line.ring).padding(-ringRoom))
                        .padding(ringRoom)
                        .contentShape(Circle())
                }
                .buttonStyle(BareButtonStyle())
                .focusRing(cornerRadius: Self.dot / 2 + ringRoom)
                .padding(-ringRoom)
                .help(a.title)
                .accessibilityLabel(a.title)
                .accessibilityAddTraits(selection == a ? .isSelected : [])
            }
        }
        // The first and last dots' rings' room.
        .padding(.horizontal, ringRoom)
        .opacity(isEnabled ? 1 : Opacity.disabled)
    }
}
