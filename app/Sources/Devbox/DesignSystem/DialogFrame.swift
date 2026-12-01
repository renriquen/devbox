import AppKit
import SwiftUI

/// The dialog card: header with icon, title and note, a body, and an
/// optional action row, on the surface with the big shadow. Its look
/// only; `dialog(isPresented:card:)` presents it and gives it a dialog's
/// behaviour. The title is one line, cut at its end, and VoiceOver hears
/// it as a header. An optional `accessory` sits at the header's trailing
/// end (the design system dialog's theme pickers), the header keeping its
/// height.
struct DialogFrame<Content: View, Actions: View, Accessory: View>: View {
    @Environment(\.theme) private var t
    var icon: String
    var title: String
    var note: String?
    var width: CGFloat = 460
    var height: CGFloat?
    var headerHeight: CGFloat = 44
    @ViewBuilder var content: Content
    @ViewBuilder var actions: Actions
    @ViewBuilder var accessory: Accessory

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Space.s3) {
                IconView(name: icon, size: Metric.iconSM).foregroundStyle(t.accentQuiet)
                Text(title).font(.ui(TypeSize.lg)).foregroundStyle(t.text)
                    .lineLimit(1).truncationMode(.tail)
                    .accessibilityAddTraits(.isHeader)
                if let note { Text(note).font(.ui(TypeSize.sm)).foregroundStyle(t.textFaint).lineLimit(1) }
                Spacer(minLength: 0)
                accessory
            }
            .padding(.horizontal, Space.s6)
            .frame(height: headerHeight)
            Hairline()
            content
            if Actions.self != EmptyView.self {
                Hairline()
                HStack(spacing: Space.s3) { actions }
                    .padding(.vertical, Space.s5)
                    .padding(.horizontal, Space.s6)
            }
        }
        .frame(width: width, height: height)
        .background(t.surface, in: RoundedRectangle(cornerRadius: Metric.radiusXL))
        .overlay(RoundedRectangle(cornerRadius: Metric.radiusXL).strokeBorder(t.borderStrong, lineWidth: Line.hairline))
        .clipShape(RoundedRectangle(cornerRadius: Metric.radiusXL))
        // The whole card takes presses, so none falls through to a scrim.
        .contentShape(RoundedRectangle(cornerRadius: Metric.radiusXL))
        .elevation(.dialog)
    }
}

extension DialogFrame where Accessory == EmptyView {
    /// A card with nothing at its header's trailing end.
    init(icon: String, title: String, note: String? = nil, width: CGFloat = 460, height: CGFloat? = nil,
         headerHeight: CGFloat = 44, @ViewBuilder content: () -> Content, @ViewBuilder actions: () -> Actions) {
        self.init(icon: icon, title: title, note: note, width: width, height: height, headerHeight: headerHeight,
                  content: content, actions: actions, accessory: { EmptyView() })
    }
}

/// A picker's search box, on the look every one-line field shares
/// (`fieldLook`), `Control.md` tall. It takes the keys when it appears
/// only with `focusOnAppear` (a picker opened to be typed in): otherwise
/// the window decides what has them. With `clearable`, a clear button sits
/// at its trailing end while it holds text. Disabled through the
/// environment: dimmed to `Opacity.disabled`, its words shown as they
/// are, with no clear button.
struct SearchField: View {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dialogInert) private var inert
    var icon = "search"
    var placeholder: String
    @Binding var text: String
    var trailing: String?
    var clearable = false
    var focusOnAppear = false
    @FocusState private var focused: Bool

    /// The trailing words' widest; past it they are cut at their start.
    static let trailingWidth: CGFloat = 280

    var body: some View {
        let clears = clearable && isEnabled && !text.isEmpty
        HStack(spacing: Space.s3) {
            IconView(name: icon, size: Metric.iconSM).foregroundStyle(t.textFaint)
            Group {
                if isEnabled && !inert {
                    TextField("", text: $text)
                        .textFieldStyle(.plain)
                        .focused($focused)
                } else {
                    // Under an open dialog, or disabled: its words as they
                    // were, in a view that takes no focus. A disabled
                    // field would grey them, dimming the field a second
                    // time.
                    Text(text).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .font(.ui(TypeSize.md))
            .foregroundStyle(t.text)
            .fieldPlaceholder(placeholder, shown: text.isEmpty, font: .ui(TypeSize.md))
            .fieldAccessibility(fallback: placeholder)
            if let trailing {
                Text(trailing).font(.mono(TypeSize.xs)).foregroundStyle(t.textFaint).lineLimit(1).truncationMode(.head)
                    .frame(maxWidth: Self.trailingWidth, alignment: .trailing)
            }
            if clears {
                IconButton(icon: "clear", iconSize: Metric.iconSM, help: "Clear", tint: t.textFaint) { text = "" }
                    // This field's own enabled state: under a dialog the
                    // field disables what it holds (dialogFocusable, below),
                    // which would dim the button; it goes inert by itself.
                    .environment(\.isEnabled, isEnabled)
            }
        }
        .padding(.leading, Space.s4)
        // The clear button's own square stands for the trailing room.
        .padding(.trailing, clears ? Space.s1 : Space.s4)
        .fieldLook(height: Control.md, focused: focused)
        .opacity(isEnabled ? 1 : Opacity.disabled)
        .onAppear { if focusOnAppear { focused = true } }
        .dialogFocusable($focused, canTakeFocus: isEnabled)
        .preference(key: DialogFocusMarked.self, value: focusOnAppear)
    }
}

/// A field's placeholder, drawn in the theme's faint text over an empty
/// field. A TextField's own prompt can come up in the system's placeholder
/// colour, dark on a dark theme, whatever style it is given.
private struct FieldPlaceholder: ViewModifier {
    @Environment(\.theme) private var t
    var text: String
    var shown: Bool
    var font: Font

    func body(content: Content) -> some View {
        content.overlay(alignment: .leading) {
            if shown {
                Text(text)
                    .font(font)
                    .foregroundStyle(t.textFaint)
                    .lineLimit(1)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}

extension View {
    /// `text` over this field while `shown` (its text is empty), in `font`.
    func fieldPlaceholder(_ text: String, shown: Bool, font: Font) -> some View {
        modifier(FieldPlaceholder(text: text, shown: shown, font: font))
    }
}

/// A row of a picker list. The accessory sits at the row's end (a
/// row's own button). `keys` are keycaps' texts as shown, each one cap.
///
/// With a `detail` it is a two-line row, `ListMetric.row` tall (a
/// SelectList's): the label at `TypeSize.md`, the detail under it in the
/// muted text, cut at its end, after the mark of a `status` when given
/// (StatusMark, so the state is told by its shape as well as the words).
/// The icon sits level with the label. The mark keeps its own colour on
/// the row's rest ground; under the pointer, pressed or selected it takes
/// the row's ink (the words' on the hover and press grounds, the accent's
/// icon colour on the accent's tint), where its own is not set.
///
/// With an `action` the row is a button (a press, or Space and Return
/// with keyboard focus): the hover ground under the pointer, the press
/// ground while pressed, the focus ring (in the body text, as is its
/// accessory's, while a row with an accessory is tinted: `focusOnTint`);
/// VoiceOver reads its label, detail, note and keys as one button, and
/// hears it selected. A selected
/// row is told by more than its tint: its label is in the medium weight.
/// Without one it only shows. Moving between rows with the arrow keys is a
/// list's job (SelectList), not a row's: inside one the row is no Tab stop
/// of its own (`choiceFocus`).
struct OptionRow<Accessory: View>: View {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dialogInert) private var inert
    var icon: String?
    var label: String
    var note: String?
    /// A second line under the label: a two-line row.
    var detail: String?
    /// The state of what a two-line row stands for, as a mark before its
    /// detail.
    var status: StatusMark.Kind?
    var keys: [String]?
    var mono = false
    /// Extra room before the icon: a row under the one above it.
    var indent: CGFloat = 0
    var selected: Bool
    var action: (() -> Void)?
    @ViewBuilder var accessory: Accessory
    @State private var hover = false
    @State private var pressed = false

    private var hasAccessory: Bool { Accessory.self != EmptyView.self }
    private var twoLine: Bool { detail != nil }

    var body: some View {
        HStack(spacing: Space.s2) {
            if let action {
                Button(action: action) { main }
                    .buttonStyle(RowPressStyle(pressed: $pressed))
                    .choiceFocus(cornerRadius: Metric.radiusMD)
                    .accessibilityAddTraits(selected ? .isSelected : [])
            } else {
                main
            }
            accessory
        }
        .padding(.trailing, hasAccessory ? Space.s3 : 0)
        .frame(height: twoLine ? ListMetric.row : Control.sm)
        // With an accessory, its ring and the row's own beside it lie on
        // the row's ground once it is tinted; without one, the row's ring
        // lies outside it.
        .environment(\.focusOnTint, hasAccessory && (pressed || selected || hovered))
        .background(ground, in: RoundedRectangle(cornerRadius: Metric.radiusMD))
        .contentShape(Rectangle())
        .opacity(isEnabled ? 1 : Opacity.disabled)
        .onHover { hover = $0 }
    }

    /// Under the pointer, for a row that acts and can now.
    private var hovered: Bool { hover && action != nil && isEnabled && !inert }

    /// The row less its accessory: the button's label when it has an
    /// action, so the focus ring is the row's edge.
    private var main: some View {
        let labelSize = twoLine ? TypeSize.md : TypeSize.sm
        let halfCap = NSFont.systemFont(ofSize: labelSize).capHeight / 2
        return HStack(alignment: twoLine ? .firstTextBaseline : .center, spacing: Space.s2) {
            if let icon {
                IconView(name: icon, size: Metric.iconSM).foregroundStyle(iconInk)
                    // The icon's middle on the middle of the label's capitals.
                    .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + halfCap }
            }
            if let detail {
                VStack(alignment: .leading, spacing: Space.s0) {
                    Text(label).font(mono ? .mono(labelSize, weight) : .ui(labelSize, weight))
                        .lineLimit(1).truncationMode(.tail)
                    secondLine(detail)
                }
            } else {
                Text(label).font(mono ? .mono(TypeSize.sm, weight) : .ui(TypeSize.sm, weight)).lineLimit(1)
            }
            Spacer(minLength: Space.s3)
            if let note, !note.isEmpty {
                Text(note).font(.ui(TypeSize.xs)).foregroundStyle(noteInk).lineLimit(1)
            }
            if let keys, !keys.isEmpty {
                HStack(spacing: Space.s1) { ForEach(keys, id: \.self) { Kbd(text: $0, highlighted: selected) } }
                    .padding(.leading, Space.s3)
            }
        }
        .foregroundStyle(ink)
        .padding(.leading, indent + Space.s3)
        .padding(.trailing, hasAccessory ? 0 : Space.s3)
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
    }

    /// A two-line row's second line: the status mark, if any, then the
    /// detail, in the inks the row's ground allows.
    private func secondLine(_ detail: String) -> some View {
        let halfCap = NSFont.systemFont(ofSize: TypeSize.sm).capHeight / 2
        return HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
            if let status {
                StatusMark(kind: status, size: Metric.iconXS, ink: markInk)
                    .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + halfCap }
            }
            Text(detail).font(.ui(TypeSize.sm)).foregroundStyle(detailInk)
                .lineLimit(1).truncationMode(.tail)
        }
    }

    /// The detail's ink on the row's ground: the words' on the press
    /// ground, the soft text on the hover ground, else the muted text (on
    /// the accent's tint too).
    private var detailInk: Color {
        pressed ? t.text : !selected && hovered ? t.textSoft : t.textMuted
    }

    /// The status mark's ink where its own is not set on the ground: as
    /// the detail's on the press and hover grounds, the accent's icon
    /// colour on its tint; nil (its own) on the rest ground.
    private var markInk: Color? {
        pressed ? t.text : selected ? t.accentQuiet : hovered ? t.textSoft : nil
    }

    private var weight: Font.Weight { selected ? .medium : .regular }

    /// Pressed: the press ground; selected: the accent's tint; under the
    /// pointer: the hover ground.
    private var ground: Color {
        pressed ? t.press : selected ? t.accentFill : hovered ? t.hover : .clear
    }

    private var ink: Color {
        pressed || hovered ? t.text : selected ? t.accentText : t.textSoft
    }

    private var iconInk: Color {
        pressed || hovered ? t.text : selected ? t.accentQuiet : t.textFaint
    }

    private var noteInk: Color {
        pressed || hovered ? t.text : selected ? t.accentText : t.textFaint
    }
}

/// An operable row's press, handed up to the row, which draws the ground
/// under the accessory too.
private struct RowPressStyle: ButtonStyle {
    @Binding var pressed: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { _, now in pressed = now }
    }
}

extension OptionRow where Accessory == EmptyView {
    init(icon: String? = nil, label: String, note: String? = nil, detail: String? = nil, status: StatusMark.Kind? = nil,
         keys: [String]? = nil, mono: Bool = false, indent: CGFloat = 0, selected: Bool, action: (() -> Void)? = nil) {
        self.init(icon: icon, label: label, note: note, detail: detail, status: status, keys: keys, mono: mono,
                  indent: indent, selected: selected, action: action) { EmptyView() }
    }
}

/// A picker list's section caption; VoiceOver hears it as the header of
/// the rows under it.
struct Caption: View {
    var text: String
    var body: some View {
        MicroLabel(text: text, isHeader: true)
            .padding(.horizontal, Space.s3)
            .padding(.top, Space.s2)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
