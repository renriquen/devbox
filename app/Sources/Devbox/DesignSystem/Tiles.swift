import SwiftUI

// A choice made from a few large options, each shown with room to say what
// it is (a machine's size in a wizard's step): the tile (ChoiceTile) and a
// group of them that picks one (TileGroup).

/// One option of a few, as a card: an optional icon, its title in the
/// medium weight, an optional value at the title line's trailing end (words
/// in the soft text, or a Tag), and under them a detail in the muted text
/// that keeps the room of two lines, so tiles side by side are one height;
/// its choice mark in the top trailing corner. On the raised ground with a
/// border, `Metric.radiusLG` round.
///
/// Where RadioGroup lists short options one a line, a tile gives an option
/// a card's room; a group of tiles (TileGroup) picks one as a radio group
/// does. For options that each need an explanation (a wizard's step);
/// short ones are a RadioGroup, Segmented or a SelectMenu. Picked: its border is the accent's line, `Line.ring` wide, and its
/// mark is a check in a circle in the accent's icon colour, so it is told
/// by more than colour (a hollow circle in the faint text when not).
/// Under the pointer its border is the accent's line at a hairline;
/// pressed, its ground is the window's. Disabled through the environment:
/// dimmed to `Opacity.disabled`, no hover, no press. It fills the room it
/// is given (a TileGroup's cell; alone, fix its size). Alone it is a button
/// with the focus ring; inside a TileGroup the group is the Tab stop.
/// VoiceOver hears a button with its title, value and detail, selected
/// when picked. For the plain grounds (bg, surface).
struct ChoiceTile: View {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dialogInert) private var inert
    var icon: String?
    var title: String
    var detail: String?
    /// Words at the title line's trailing end ("8 GB").
    var value: String?
    /// A Tag at the title line's trailing end ("Recommended").
    var tag: String?
    var tagTone: Tag<Text>.Tone = .neutral
    var selected: Bool
    var action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Space.s1) {
                // One height, a Tag's, whatever it holds, everything on its
                // middle: titles, values and marks line up across tiles, a
                // Tag or none.
                HStack(alignment: .center, spacing: Space.s3) {
                    if let icon {
                        IconView(name: icon, size: Metric.iconMD).foregroundStyle(t.accentQuiet)
                    }
                    Text(title).font(.ui(TypeSize.md, .medium)).foregroundStyle(t.text)
                        .lineLimit(1).truncationMode(.tail)
                    Spacer(minLength: Space.s3)
                    if let value {
                        Text(value).font(.ui(TypeSize.sm)).foregroundStyle(t.textSoft).lineLimit(1)
                    }
                    if let tag {
                        Tag(tone: tagTone) { Text(tag) }
                    }
                    IconView(name: selected ? "success" : "circle", size: Metric.iconMD)
                        .foregroundStyle(selected ? t.accentQuiet : t.textFaint)
                        .accessibilityHidden(true)
                }
                .frame(height: Metric.tagH)
                if let detail {
                    Text(detail).font(.ui(TypeSize.sm)).foregroundStyle(t.textMuted)
                        .lineLimit(2, reservesSpace: true)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, icon == nil ? 0 : Metric.iconMD + Space.s3)
                }
            }
            .padding(Space.s5)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .contentShape(RoundedRectangle(cornerRadius: Metric.radiusLG))
        }
        .buttonStyle(TileStyle(selected: selected, hover: hover && isEnabled && !inert, theme: t))
        .choiceFocus(cornerRadius: Metric.radiusLG)
        .opacity(isEnabled ? 1 : Opacity.disabled)
        .onHover { hover = $0 }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A tile's ground and border: the raised ground and the border at rest,
/// the accent's line at a hairline under the pointer, the window's ground
/// while pressed, the accent's line `Line.ring` wide when picked.
private struct TileStyle: ButtonStyle {
    var selected: Bool
    var hover: Bool
    var theme: Theme

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Metric.radiusLG)
        let line = selected || hover ? theme.accentLine : theme.border
        configuration.label
            .background(configuration.isPressed ? theme.bg : theme.raised, in: shape)
            .overlay(shape.strokeBorder(line, lineWidth: selected ? Line.ring : Line.hairline))
    }
}

/// Picks one of a few options shown as ChoiceTiles, `columns` to a row
/// (all in one row by default), `Space.s4` apart, every tile in a row one
/// height and every column one width. A press on a tile picks it. An
/// option may be `disabled`: dimmed, taking no press, passed over by the
/// keys.
///
/// It behaves as RadioGroup: one Tab stop (`oneTabStop`), its focus ring
/// around the tiles, the arrow keys moving the pick (Left and Up back,
/// Right and Down on, in reading order). VoiceOver hears it as
/// RadioGroup's own control: a radio group named `label`, each option by
/// its title, value, tag and detail, the picked one selected. Disabled
/// through the environment: every tile so, no keys. For the plain grounds
/// (bg, surface).
struct TileGroup<Value: Hashable>: View {
    /// One tile.
    struct Option: Identifiable {
        var value: Value
        var title: String
        var detail: String?
        var icon: String?
        var note: String?
        var tag: String?
        var tagTone: Tag<Text>.Tone = .neutral
        var disabled = false
        var id: Value { value }

        /// What VoiceOver hears for it.
        var spoken: String {
            [title, note, tag, detail].compactMap { $0 }.joined(separator: ", ")
        }
    }

    @Environment(\.dialogInert) private var inert
    var options: [Option]
    @Binding var selection: Value
    /// Tiles to a row; nil puts all in one row.
    var columns: Int?
    /// The group's name to VoiceOver.
    var label = ""

    var body: some View {
        let perRow = max(1, columns ?? options.count)
        let rows = stride(from: 0, to: options.count, by: perRow).map { Array(options[$0..<min($0 + perRow, options.count)]) }
        Grid(horizontalSpacing: Space.s4, verticalSpacing: Space.s4) {
            ForEach(rows.indices, id: \.self) { r in
                GridRow {
                    ForEach(rows[r]) { o in
                        ChoiceTile(icon: o.icon, title: o.title, detail: o.detail, value: o.note, tag: o.tag,
                                   tagTone: o.tagTone, selected: o.value == selection) { selection = o.value }
                            .disabled(o.disabled)
                    }
                }
            }
        }
        // Its own height, not the room given: each row as tall as its
        // tallest tile, every tile of the row stretched to it.
        .fixedSize(horizontal: false, vertical: true)
        .oneTabStop(options.filter { !$0.disabled }.map(\.value), selection: selection, arrows: .both,
                    cornerRadius: Metric.radiusLG) { selection = $0 }
        .accessibilityRepresentation {
            // RadioGroup's control, which VoiceOver knows as a radio group.
            Picker(selection: inert ? .constant(selection) : $selection) {
                ForEach(options) { o in
                    Text(o.spoken).tag(o.value).disabled(o.disabled)
                }
            } label: {
                Text(label)
            }
            .pickerStyle(.radioGroup)
        }
    }
}
