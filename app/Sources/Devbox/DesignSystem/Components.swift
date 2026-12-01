import AppKit
import SwiftUI

// The atoms the screens are built from: the keycap, the tag, the
// buttons, the micro label, hairlines, and a screen's sections and list
// cards. The icon (Icon, IconView) is in Icons/.

/// A keycap, in the monospace face. VoiceOver reads its text.
struct Kbd: View {
    @Environment(\.theme) private var t
    var text: String
    var highlighted = false
    var body: some View {
        Text(text)
            .font(.mono(TypeSize.sm))
            .foregroundStyle(highlighted ? t.accentText : t.textMuted)
            .padding(.horizontal, Space.s2)
            .frame(height: Metric.tagH)
            .background(t.sunken, in: RoundedRectangle(cornerRadius: Metric.radiusSM))
            .overlay(RoundedRectangle(cornerRadius: Metric.radiusSM).strokeBorder(highlighted ? t.accentLine : t.border, lineWidth: Line.hairline))
            .fixedSize()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text)
    }
}

/// A tag: neutral, accent, or a status tone (success, warning, danger,
/// info), each its words colour on its own tint, a pair the contract sets
/// in every flavor and accent. A status tone is never told by its colour
/// alone: its words (or an icon in it) say it. VoiceOver reads its text as
/// one element (an icon in it is decoration).
struct Tag<Content: View>: View {
    enum Tone { case neutral, accent, success, warning, danger, info }
    @Environment(\.theme) private var t
    var tone: Tone = .neutral
    @ViewBuilder var content: Content
    var body: some View {
        HStack(spacing: Space.s1) { content }
            .font(.ui(TypeSize.xs))
            .foregroundStyle(ink)
            .padding(.horizontal, Space.s2)
            .frame(height: Metric.tagH)
            .background(fill, in: RoundedRectangle(cornerRadius: Metric.radiusSM))
            .fixedSize()
            .accessibilityElement(children: .combine)
    }

    private var ink: Color {
        switch tone {
        case .neutral: t.textMuted
        case .accent: t.accentText
        case .success: t.successText
        case .warning: t.warningText
        case .danger: t.dangerText
        case .info: t.infoText
        }
    }

    private var fill: Color {
        switch tone {
        case .neutral: t.overlay
        case .accent: t.accentFill
        case .success: t.successFill
        case .warning: t.warningFill
        case .danger: t.dangerFill
        case .info: t.infoFill
        }
    }
}

/// The micro label: caps, tracked, quiet. VoiceOver reads the text as
/// written, not in capitals; `isHeader` where it heads a group.
struct MicroLabel: View {
    @Environment(\.theme) private var t
    var text: String
    var isHeader = false
    var body: some View {
        Text(text.uppercased())
            .font(.ui(TypeSize.xs, .medium))
            .tracking(TypeSize.xs * 0.14)
            .foregroundStyle(t.textFaint)
            .accessibilityLabel(text)
            .accessibilityAddTraits(isHeader ? .isHeader : [])
    }
}

/// A square icon button at a control rung. Disabled through the
/// environment (`.disabled(_:)`): dimmed to `Opacity.disabled`, no hover,
/// no press.
struct IconButton: View {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dialogInert) private var inert
    var icon: String
    var size: CGFloat = Control.xs
    var iconSize: CGFloat = Metric.iconXS
    /// What the button does, in words: its tooltip, and its name to
    /// VoiceOver (a drawn glyph has no name of its own).
    var help: String
    /// The icon's color at rest, else the muted text's (the accent's
    /// quiet one while `on`).
    var tint: Color?
    /// A toggle that is on: VoiceOver hears it selected.
    var on = false
    /// A destructive action: under the pointer and pressed, the danger
    /// tint with the icon in its words' colour.
    var danger = false
    var action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            IconView(name: icon, size: iconSize)
                .frame(width: size, height: size)
        }
        .buttonStyle(IconButtonStyle(rest: tint ?? (on ? t.accentQuiet : t.textMuted), danger: danger,
                                     hover: hover && isEnabled && !inert, theme: t))
        .focusRing(cornerRadius: Metric.radiusMD)
        .opacity(isEnabled ? 1 : Opacity.disabled)
        .onHover { hover = $0 }
        .help(help)
        .modifier(IconButtonLabel(help: help))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// An icon button's grounds and ink: the hover ground under the pointer,
/// the press ground while pressed (the danger tint for both on a danger
/// one), the icon in the text's colour on either (danger's words').
private struct IconButtonStyle: ButtonStyle {
    var rest: Color
    var danger: Bool
    var hover: Bool
    var theme: Theme

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let shape = RoundedRectangle(cornerRadius: Metric.radiusMD)
        let ground: Color = pressed ? (danger ? theme.dangerFill : theme.press)
            : hover ? (danger ? theme.dangerFill : theme.hover) : .clear
        let ink = pressed || hover ? (danger ? theme.dangerText : theme.text) : rest
        configuration.label
            .foregroundStyle(ink)
            .background(ground, in: shape)
            .contentShape(shape)
    }
}

/// An icon button's name for VoiceOver: its help without a shortcut in
/// parentheses at its end ("Close (Esc)" is "Close").
private struct IconButtonLabel: ViewModifier {
    var help: String

    func body(content: Content) -> some View {
        let label = help.range(of: #" \([^()]*\)$"#, options: .regularExpression).map { String(help[..<$0.lowerBound]) } ?? help
        if label.isEmpty { content } else { content.accessibilityLabel(label) }
    }
}

/// A text button on the control ladder: `size` picks the rung, `kind`
/// how it stands out, `danger` an action that costs something (outlined
/// in the danger's colour, its words in danger's). One line of title,
/// cut at its end if the width given is too small; `fill` takes the
/// width given, the title centred. Disabled through the environment
/// (`.disabled(_:)`): dimmed to `Opacity.disabled`, no hover, no press.
/// While `busy` a small Spinner, in the icon's ink, takes the icon's
/// square and the title stays, so a button that waits on an answer keeps
/// its width; it cannot be pressed then, and VoiceOver hears "busy" as its
/// value. `key` makes it its container's default (Return; it then reads
/// as primary) or cancel (Esc) button.
///
/// At most one primary button (a default one included) on a screen, a
/// dialog or a card: the action most people came to do. Every other one
/// is plain or outline.
struct TextButton: View {
    /// A rung of `Control`, with its side padding and type size. Medium is
    /// the default; small only for a dense place: inside a list or table
    /// row, a toolbar, a header strip.
    enum Size {
        case xs, sm, md, lg

        var height: CGFloat {
            switch self {
            case .xs: Control.xs
            case .sm: Control.sm
            case .md: Control.md
            case .lg: Control.lg
            }
        }

        var padding: CGFloat {
            switch self {
            case .xs: Space.s2
            case .sm: Space.s3
            case .md: Space.s4
            case .lg: Space.s5
            }
        }

        var typeSize: CGFloat {
            switch self {
            case .xs, .sm: TypeSize.sm
            case .md, .lg: TypeSize.md
            }
        }
    }

    /// No edge at rest; a strong neutral outline; or the accent's outline
    /// and words, for the one action most people came to do.
    enum Kind { case plain, outline, primary }

    /// The key that presses it: Return for the default action, Esc for
    /// the cancel one (inside a dialog Esc is the dialog's own).
    enum Key { case defaultAction, cancelAction }

    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dialogInert) private var inert
    var title: String
    var icon: String?
    var size: Size = .md
    var kind: Kind = .plain
    var danger = false
    var busy = false
    var fill = false
    var key: Key?
    var action: () -> Void
    @State private var hover = false

    var body: some View {
        let style = TextButtonStyle(kind: key == .defaultAction ? .primary : kind, danger: danger,
                                    hover: hover && isEnabled && !busy && !inert, theme: t)
        Button(action: action) {
            HStack(spacing: Space.s2) {
                if busy {
                    // A busy button is never pressed or under the pointer:
                    // the icon's ink at rest.
                    Spinner(size: .sm, tint: style.iconInk(false))
                        .accessibilityHidden(true)
                } else if let icon {
                    IconView(name: icon, size: Metric.iconSM).foregroundStyle(.secondary) // lint: TextButtonStyle's second ink, not a colour
                }
                Text(title).lineLimit(1).truncationMode(.tail)
            }
            .font(.ui(size.typeSize))
            .padding(.horizontal, size.padding)
            .frame(maxWidth: fill ? .infinity : nil)
            .frame(height: size.height)
        }
        .buttonStyle(style)
        .disabled(busy)
        .modifier(ButtonKey(key: key))
        .focusRing(cornerRadius: Metric.radiusMD)
        .opacity(isEnabled ? 1 : Opacity.disabled)
        .onHover { hover = $0 }
        .modifier(BusyValue(busy: busy))
    }
}

/// A text button's grounds, line and ink, by kind, under the pointer and
/// pressed. Plain and outline: the hover ground, then the press ground,
/// the words in the text's colour on both. Primary: the accent's tint,
/// then its strong tint, where accent words may not sit, so the words
/// (and icon) are the text's colour while pressed. Danger: its words in
/// danger's colour throughout, on the danger tint under the pointer and
/// pressed, the icon joining them there.
private struct TextButtonStyle: ButtonStyle {
    var kind: TextButton.Kind
    var danger: Bool
    var hover: Bool
    var theme: Theme

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let shape = RoundedRectangle(cornerRadius: Metric.radiusMD)
        configuration.label
            .foregroundStyle(ink(pressed), iconInk(pressed))
            .background(ground(pressed), in: shape)
            .overlay(shape.strokeBorder(line, lineWidth: Line.hairline))
            .contentShape(shape)
    }

    private func ground(_ pressed: Bool) -> Color {
        if danger { return pressed || hover ? theme.dangerFill : .clear }
        switch kind {
        case .primary: return pressed ? theme.accentFillStrong : hover ? theme.accentFill : .clear
        case .plain, .outline: return pressed ? theme.press : hover ? theme.hover : .clear
        }
    }

    private func ink(_ pressed: Bool) -> Color {
        if danger { return theme.dangerText }
        switch kind {
        case .primary: return pressed ? theme.text : theme.accentText
        case .plain, .outline: return pressed || hover ? theme.text : theme.textSoft
        }
    }

    func iconInk(_ pressed: Bool) -> Color {
        if danger { return pressed || hover ? theme.dangerText : theme.textMuted }
        switch kind {
        case .primary: return pressed ? theme.text : theme.accentQuiet
        case .plain, .outline: return pressed || hover ? theme.text : theme.textMuted
        }
    }

    private var line: Color {
        if danger { return theme.danger }
        switch kind {
        case .primary: return theme.accentLine
        case .outline: return theme.borderStrong
        case .plain: return .clear
        }
    }
}

/// A text button's key: Return or Esc, through SwiftUI's default and
/// cancel actions. Inside a dialog's card Esc closes the dialog, so a
/// cancel button there takes no key of its own (two buttons on one key
/// would leave which one fires to chance).
private struct ButtonKey: ViewModifier {
    @Environment(\.dialogHandlesCancel) private var dialogHandlesCancel
    var key: TextButton.Key?

    func body(content: Content) -> some View {
        switch key {
        case .defaultAction: content.keyboardShortcut(.defaultAction)
        case .cancelAction where !dialogHandlesCancel: content.keyboardShortcut(.cancelAction)
        default: content
        }
    }
}

/// "Busy" as a busy button's value to VoiceOver; nothing otherwise.
private struct BusyValue: ViewModifier {
    var busy: Bool

    func body(content: Content) -> some View {
        if busy { content.accessibilityValue("Busy") } else { content }
    }
}

extension View {
    /// Acts on the press, not the release: a row switches at once. Not a
    /// tap gesture beside a double-tap one, which SwiftUI holds for the
    /// double-click interval (about 350 ms) before every single click.
    /// `action` gets the click count, so a double click can do more than a
    /// single one. A Button inside keeps its own presses ahead of this.
    ///
    /// Pointer only: no key reaches it and VoiceOver offers no action, so
    /// it is for a surface that is not a control (a dialog's scrim).
    /// Anything a person operates is a Button (TextButton, IconButton, an
    /// OptionRow with an action), which the keyboard and VoiceOver reach.
    func onPress(_ action: @escaping (_ clicks: Int) -> Void) -> some View {
        modifier(PressModifier(action: action))
    }
}

private struct PressModifier: ViewModifier {
    var action: (Int) -> Void
    /// A press in progress: the drag's changes after the first are the
    /// same press, not new clicks. Gesture state, so a cancelled press
    /// cannot leave it set.
    @GestureState private var pressing = false

    func body(content: Content) -> some View {
        content.gesture(DragGesture(minimumDistance: 0).updating($pressing) { _, pressing, _ in
            guard !pressing else { return }
            pressing = true
            action(NSApp.currentEvent?.clickCount ?? 1)
        })
    }
}

/// A hairline in the border colour.
struct Hairline: View {
    @Environment(\.theme) private var t
    var vertical = false
    var color: Color?
    var body: some View {
        Rectangle().fill(color ?? t.border)
            .frame(width: vertical ? Line.hairline : nil, height: vertical ? nil : Line.hairline)
    }
}

/// Rows with a hairline between two, none after the last, the hairline
/// `inset` from the leading edge (a list card's rows: ListCard). Each row
/// of `content`, a ForEach's included, is one row.
struct HairlineRows<Content: View>: View {
    var inset: CGFloat = 0
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group(subviews: content) { rows in
                ForEach(rows) { row in
                    if row.id != rows.first?.id { Hairline().padding(.leading, inset) }
                    row
                }
            }
        }
    }
}

// MARK: a screen's sections

/// The spacing of a screen of sections (ScreenSection, SectionStack,
/// ListCard).
enum SectionMetric {
    /// The content column's widest: lines and cards stop there on a wide
    /// window, left-aligned.
    static let column: CGFloat = 760
    /// Inside a section: title to description, description to card, card
    /// to the line under it.
    static let inner: CGFloat = Space.s3
    /// Between two sections at a screen's top.
    static let between: CGFloat = 32
    /// Between two sections inside a section, and from that section's
    /// description to its first.
    static let subBetween: CGFloat = Space.s7
    /// A list card's row, every row the same.
    static let rowHeight: CGFloat = 36
    static let rowInset: CGFloat = Space.s5
    /// Between two columns of a table, its names' and its rows' alike: wide
    /// enough that a trailing column's words and the next one's leading
    /// words do not read as one.
    static let columnGap: CGFloat = Space.s6
    /// A table's column names, over its rows.
    static let headHeight: CGFloat = 30
}

extension EnvironmentValues {
    /// How deep a section sits: 0 at a screen's top, 1 inside a section,
    /// whose own sections are drawn one step down (ScreenSection).
    @Entry var sectionDepth = 0
}

/// A section of a screen: its title (with its action at the line's
/// trailing end), an optional line on what it is, then its content (a
/// ListCard, and any line under it), all `SectionMetric.inner` apart. A
/// section inside a section is one step down (its title smaller). The
/// action sits over the title's line without making it taller, so every
/// section's gaps are the same with an action or without.
struct ScreenSection<Actions: View, Content: View>: View {
    @Environment(\.theme) private var t
    @Environment(\.sectionDepth) private var depth
    var title: String
    var description: String?
    @ViewBuilder var actions: Actions
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: SectionMetric.inner) {
            Text(title)
                .font(.ui(depth == 0 ? TypeSize.md : TypeSize.sm, .medium))
                .foregroundStyle(t.text)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .trailing) {
                    HStack(spacing: Space.s1) { actions }
                }
            if let description {
                Text(description)
                    .font(.ui(TypeSize.sm)).foregroundStyle(t.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .environment(\.sectionDepth, depth + 1)
    }
}

extension ScreenSection where Actions == EmptyView {
    init(title: String, description: String? = nil, @ViewBuilder content: () -> Content) {
        self.init(title: title, description: description, actions: { EmptyView() }, content: content)
    }
}

/// Sections one after another, `SectionMetric.between` apart at a
/// screen's top; inside a section, `subBetween` apart and as far from that
/// section's description.
struct SectionStack<Content: View>: View {
    @Environment(\.sectionDepth) private var depth
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: depth == 0 ? SectionMetric.between : SectionMetric.subBetween) {
            content
        }
        .padding(.top, depth == 0 ? 0 : SectionMetric.subBetween - SectionMetric.inner)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A list as a card: the surface, its border and corners, its rows a
/// hairline apart (HairlineRows), each `SectionMetric.rowHeight` tall and
/// `rowInset` in (`cardRow`); an empty one says so in one muted line
/// (CardEmptyRow).
struct ListCard<Content: View>: View {
    @Environment(\.theme) private var t
    @ViewBuilder var content: Content

    var body: some View {
        HairlineRows { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(t.surface)
            .clipShape(RoundedRectangle(cornerRadius: Metric.radiusMD))
            .overlay(RoundedRectangle(cornerRadius: Metric.radiusMD).strokeBorder(t.border, lineWidth: Line.hairline))
    }
}

/// An empty list card's one line.
struct CardEmptyRow: View {
    @Environment(\.theme) private var t
    var text: String

    var body: some View {
        Text(text)
            .font(.ui(TypeSize.sm)).foregroundStyle(t.textFaint)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardRow()
    }
}

/// A table's column names, as a list card's first row,
/// `SectionMetric.columnGap` apart as a table row's cells are. Give each
/// name its column (`cardColumn`), as a row gives each cell, and the names
/// stand over their cells (CardTable does both).
struct CardHeads<Content: View>: View {
    @Environment(\.theme) private var t
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: SectionMetric.columnGap) { content }
            .font(.ui(TypeSize.sm))
            .foregroundStyle(t.textMuted)
            .padding(.horizontal, SectionMetric.rowInset)
            .frame(height: SectionMetric.headHeight)
    }
}

extension View {
    /// A list card's row: its inset and its height (at least: a row with a
    /// line under it grows).
    func cardRow() -> some View {
        padding(.horizontal, SectionMetric.rowInset)
            .frame(minHeight: SectionMetric.rowHeight)
    }

    /// A table cell's (or head's) place in its column: the column's width,
    /// its side, and tabular digits for a column of numbers.
    func cardColumn(_ column: CardColumn) -> some View {
        modifier(CardColumnFrame(column: column))
    }
}

// MARK: a table

/// One column of a table (CardTable, or CardHeads and rows built by hand
/// with `cardColumn`): its title, its width (fixed, or flexible from a
/// minimum, sharing what is left), and its side. A column of numbers is
/// trailing and in tabular digits, so its figures line up. An action
/// column (`action`) has no title and holds a row's small button; it is
/// the last.
struct CardColumn {
    enum Width {
        case fixed(CGFloat)
        case flexible(min: CGFloat)
    }

    var title: String
    var width: Width = .flexible(min: 80)
    var trailing = false
    var numbers = false
    var isAction = false

    /// A column of numbers: trailing, tabular digits.
    static func numbers(_ title: String, width: CGFloat) -> CardColumn {
        CardColumn(title: title, width: .fixed(width), trailing: true, numbers: true)
    }

    /// The last column, untitled, for a row's small action (an IconButton).
    static var action: CardColumn {
        CardColumn(title: "", width: .fixed(Control.xs), trailing: true, isAction: true)
    }

    var alignment: Alignment { trailing ? .trailing : .leading }
}

private struct CardColumnFrame: ViewModifier {
    var column: CardColumn

    func body(content: Content) -> some View {
        let framed = Group {
            switch column.width {
            case .fixed(let w): content.frame(width: w, alignment: column.alignment)
            case .flexible(let min): content.frame(minWidth: min, maxWidth: .infinity, alignment: column.alignment)
            }
        }
        if column.numbers { framed.monospacedDigit() } else { framed }
    }
}

/// A table cell's words: one line, cut at the end, or in the middle for a
/// path or a command (`middle`), in the monospace face with `mono`; the
/// whole text is its tooltip.
struct CardCell: View {
    var text: String
    var middle = false
    var mono = false

    init(_ text: String, middle: Bool = false, mono: Bool = false) {
        self.text = text
        self.middle = middle
        self.mono = mono
    }

    var body: some View {
        Text(text)
            .font(mono ? .mono(TypeSize.sm) : .ui(TypeSize.sm))
            .lineLimit(1).truncationMode(middle ? .middle : .tail)
            .help(text)
    }
}

/// A table as a list card (ListCard): the column names (CardHeads), then a
/// row (`cardRow`) for each of `rows`, its cells laid on the same columns
/// as the names, so every edge lines up down the table. `cells` gives a
/// row's cells, one view a column in order (CardCell, a compact Meter, an
/// IconButton for an action column). An empty table says `empty` under
/// the names (CardEmptyRow). Cells are in the soft text at `TypeSize.sm`.
/// No sorting, no selection.
///
/// VoiceOver hears each row as one element that gives each column's title
/// before its value ("PID 4120, CPU 12%"), then the row's action on its
/// own; the names over the columns are not read apart.
struct CardTable<Row: Identifiable, Cells: View>: View {
    var columns: [CardColumn]
    var rows: [Row]
    var empty: String
    @ViewBuilder var cells: (Row) -> Cells

    var body: some View {
        ListCard {
            CardHeads {
                ForEach(columns.indices, id: \.self) { i in
                    Text(columns[i].title).lineLimit(1).truncationMode(.tail).cardColumn(columns[i])
                }
            }
            .accessibilityHidden(true)
            if rows.isEmpty {
                CardEmptyRow(text: empty)
            }
            ForEach(rows) { row in
                CardTableRow(columns: columns) { cells(row) }
            }
        }
    }
}

/// One row of a CardTable: its cells on the columns, the data ones one
/// element to VoiceOver, the action apart.
private struct CardTableRow<Cells: View>: View {
    @Environment(\.theme) private var t
    var columns: [CardColumn]
    @ViewBuilder var cells: Cells

    var body: some View {
        Group(subviews: cells) { subviews in
            let n = min(subviews.count, columns.count)
            let data = (0..<n).filter { !columns[$0].isAction }
            let actions = (0..<n).filter { columns[$0].isAction }
            HStack(spacing: SectionMetric.columnGap) {
                HStack(spacing: SectionMetric.columnGap) {
                    ForEach(data, id: \.self) { i in
                        subviews[i]
                            .cardColumn(columns[i])
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel { label in
                                Text(columns[i].title)
                                label
                            }
                    }
                }
                .accessibilityElement(children: .combine)
                ForEach(actions, id: \.self) { i in
                    subviews[i].cardColumn(columns[i])
                }
            }
        }
        .font(.ui(TypeSize.sm))
        .foregroundStyle(t.textSoft)
        .cardRow()
    }
}
