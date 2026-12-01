import SwiftUI

// The form atoms that choose rather than hold text: the switch, the
// stepper, the segmented choice and the pop-up menu; then the log box,
// the empty state and the text link. The fields are in Forms.swift.

// MARK: choosing

/// Binds a Bool to macOS's own switch control at its mini size, tinted
/// with the accent when on. Disabled through the environment: dimmed to
/// `Opacity.disabled`. Under an open dialog it looks as it did and takes
/// no press, no key and no focus. VoiceOver hears a switch and its state,
/// named by its Field or FormRow, else by `label`.
///
/// For a setting that takes effect the moment it is flipped. A choice sent
/// with a form's button, or a tick on several items of a list, is a
/// Checkbox.
struct ToggleSwitch: View {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dialogInert) private var inert
    @Environment(\.fieldName) private var fieldName
    @Binding var isOn: Bool
    var label = ""

    /// The ring's corners: the mini switch is 16 points tall, its ends
    /// round at half of it.
    static let ringRadius: CGFloat = 8

    var body: some View {
        Toggle(isOn: inert ? .constant(isOn) : $isOn) { Text(fieldName?.label ?? label) }
            .toggleStyle(.switch)
            .controlSize(.mini)
            .labelsHidden()
            .tint(t.accent)
            // The dialog makes this control inert by disabling it
            // (focusRing, below), and the system draws a disabled switch
            // lighter. So the switch keeps the enabled state it has here,
            // and is made inert by its own means: a binding it cannot
            // change, no presses, no focus.
            .environment(\.isEnabled, isEnabled)
            .allowsHitTesting(!inert)
            .modifier(NoFocusWhile(inert: inert))
            .accessibilityHint(fieldName?.help ?? "")
            .focusRing(cornerRadius: Self.ringRadius)
            .opacity(isEnabled ? 1 : Opacity.disabled)
    }
}

/// Takes the view out of keyboard focus while `inert` (the native controls:
/// ToggleSwitch, Checkbox, RadioGroup).
struct NoFocusWhile: ViewModifier {
    var inert: Bool

    func body(content: Content) -> some View {
        if inert { content.focusable(false) } else { content }
    }
}

/// Edits an Int within `range` by `step` per press: a Less button, the
/// number in the monospace face, a More button, together on a field's box
/// `Control.sm` tall. The number's slot is as wide as the wider of the
/// two bounds written out, so the control never changes width. Reaching a
/// bound disables (and dims) the button that would pass it. VoiceOver
/// hears the buttons as "Less" and "More" and the number as one element,
/// named by its Field or FormRow, which it can also adjust; each change
/// is announced.
struct NumberStepper: View {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @Binding var value: Int
    var range: ClosedRange<Int>
    var step = 1
    /// How a value is written ("12", "12 px").
    var format: (Int) -> String = { "\($0)" }

    var body: some View {
        HStack(spacing: Space.s0) {
            IconButton(icon: "minus", size: Control.xs, iconSize: Metric.iconXS, help: "Less", action: down)
                .disabled(value <= range.lowerBound)
            ZStack {
                Text(format(range.lowerBound)).hidden()
                Text(format(range.upperBound)).hidden()
                Text(format(value))
            }
            .font(.mono(TypeSize.sm))
            .foregroundStyle(t.text)
            .lineLimit(1)
            .padding(.horizontal, Space.s3)
            .opacity(isEnabled ? 1 : Opacity.disabled)
            .accessibilityElement(children: .ignore)
            .fieldAccessibility(fallback: "Value")
            .accessibilityValue(format(value))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: up()
                case .decrement: down()
                @unknown default: break
                }
            }
            IconButton(icon: "plus", size: Control.xs, iconSize: Metric.iconXS, help: "More", action: up)
                .disabled(value >= range.upperBound)
        }
        .padding(Space.s0)
        // The box dims by itself: the buttons dim on their own rule.
        .background { FieldBox().opacity(isEnabled ? 1 : Opacity.disabled) }
        .frame(height: Control.sm)
        .fixedSize()
    }

    private func down() { set(max(range.lowerBound, value - step)) }
    private func up() { set(min(range.upperBound, value + step)) }

    private func set(_ new: Int) {
        guard isEnabled, new != value else { return }
        value = new
        AccessibilityNotification.Announcement(format(new)).post()
    }
}

/// Picks one of a few options laid side by side on a sunken track,
/// `Control.sm` tall. The picked option sits on a raised segment with a
/// strong edge and its title is set in the medium weight, so the choice
/// is told by more than colour. Titles stay on one line, cut at their
/// end. With `fill` the options split the width they are offered evenly;
/// without, the control is as wide as its titles. The control is one Tab
/// stop (`oneTabStop`), its focus ring around the whole of it; Left and
/// Right move the choice. Each option is a button VoiceOver hears as
/// selected when picked, inside a group named by its Field or FormRow.
///
/// For 2 to 4 short options that switch a view or a mode at once. In a
/// form, 2 to 5 options are a RadioGroup; 6 or more, or too little room,
/// a SelectMenu; options that each need an explanation, ChoiceTiles.
/// Disabled through the environment: dimmed to `Opacity.disabled`, no
/// press, no keys.
struct Segmented<Value: Hashable>: View {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var isEnabled
    var options: [(value: Value, title: String)]
    @Binding var selection: Value
    var fill = false

    var body: some View {
        let row = HStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { i in
                let option = options[i]
                Segment(title: option.title, chosen: option.value == selection, fill: fill) {
                    selection = option.value
                }
            }
        }
        .padding(Space.s0)
        .frame(height: Control.sm)
        .background(t.sunken, in: RoundedRectangle(cornerRadius: Metric.radiusLG))
        .overlay(RoundedRectangle(cornerRadius: Metric.radiusLG).strokeBorder(t.border, lineWidth: Line.hairline))
        .oneTabStop(options.map(\.value), selection: selection, arrows: .horizontal,
                    cornerRadius: Metric.radiusLG) { selection = $0 }
        .opacity(isEnabled ? 1 : Opacity.disabled)
        .accessibilityElement(children: .contain)
        .fieldAccessibility()
        if fill { row } else { row.fixedSize() }
    }
}

/// One word of a Segmented.
private struct Segment: View {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dialogInert) private var inert
    var title: String
    var chosen: Bool
    var fill: Bool
    var action: () -> Void
    @State private var hover = false

    /// The narrowest a word's segment is, so short words still make a
    /// target.
    static let minWidth: CGFloat = 52

    var body: some View {
        let radius = Metric.radiusLG - Space.s0
        Button(action: action) {
            Text(title)
                .lineLimit(1).truncationMode(.tail)
                .font(.ui(TypeSize.sm, chosen ? .medium : .regular))
                .foregroundStyle(chosen ? t.text : hover && isEnabled && !inert ? t.textSoft : t.textMuted)
                .padding(.horizontal, fill ? Space.s2 : Space.s4)
                .frame(minWidth: fill ? 0 : Self.minWidth, maxWidth: fill ? .infinity : nil)
                .frame(maxHeight: .infinity)
                .background {
                    if chosen {
                        RoundedRectangle(cornerRadius: radius).fill(t.raised)
                            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(t.borderStrong, lineWidth: Line.hairline))
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(BareButtonStyle())
        .choiceFocus(cornerRadius: radius)
        .onHover { hover = $0 }
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// Picks one of a fixed list through the system's pop-up menu (its picked
/// item checked), shown at rest as a field: the picked title and the
/// select mark on a field's box, `Control.sm` tall and a fixed `width`, so
/// a longer title is cut at its end rather than widening it. Invalid (`invalid`, or inside a
/// Field with an error): the danger outline. Keyboard focus shows through
/// `focusRing`. Disabled through the environment: dimmed to
/// `Opacity.disabled`. VoiceOver hears its Field's or FormRow's label and
/// the chosen title as its value.
///
/// For 6 or more options, or where there is little room. Fewer in a form
/// are a RadioGroup; a view or mode switched at once, Segmented.
struct SelectMenu<Value: Hashable>: View {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.fieldInvalid) private var fieldInvalid
    var choices: [(value: Value, title: String)]
    @Binding var selection: Value
    /// The field's width, the same whatever is chosen.
    var width: CGFloat = 160
    var invalid = false

    var body: some View {
        let title = choices.first { $0.value == selection }?.title ?? ""
        Menu {
            Picker(selection: $selection) {
                ForEach(choices.indices, id: \.self) { i in
                    Text(choices[i].title).tag(choices[i].value)
                }
            } label: { EmptyView() }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            HStack(spacing: Space.s2) {
                Text(title).font(.ui(TypeSize.md)).foregroundStyle(t.text)
                    .lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 0)
                IconView(name: "select", size: Metric.iconXS).foregroundStyle(t.textMuted)
            }
            .padding(.horizontal, Space.s4)
            .frame(width: width)
            .fieldLook(height: Control.sm, invalid: invalid || fieldInvalid)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        // A label drawn by itself, which does not fade when disabled, so
        // it dims by this atom's rule and not under an open dialog.
        .buttonStyle(BareButtonStyle())
        .menuIndicator(.hidden)
        .fixedSize()
        .fieldAccessibility()
        .accessibilityValue(title)
        .focusRing(cornerRadius: Metric.radiusMD)
        .opacity(isEnabled ? 1 : Opacity.disabled)
    }
}

// MARK: showing

/// Shows streamed output, such as a command's, in the monospace face on
/// the sunken ground: a box `height` tall that scrolls (ScrollArea with
/// `followsEnd`), so new lines come into view at its foot while the
/// reader is there, and a reader who scrolled up is left where they are.
/// The text can be selected.
struct LogBox: View {
    @Environment(\.theme) private var t
    var lines: [String]
    var height: CGFloat = 200

    var body: some View {
        ScrollArea(followsEnd: true) {
            Text(lines.joined(separator: "\n"))
                .font(.mono(TypeSize.sm))
                .foregroundStyle(t.textSoft)
                .lineSpacing(TypeSize.sm * 0.3)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Space.s4)
        }
        .frame(height: height)
        .background(t.sunken, in: RoundedRectangle(cornerRadius: Metric.radiusMD))
        .clipShape(RoundedRectangle(cornerRadius: Metric.radiusMD))
        .overlay(RoundedRectangle(cornerRadius: Metric.radiusMD).strokeBorder(t.border, lineWidth: Line.hairline))
    }
}

/// Nothing to show yet: an icon, a title and a note on what would be
/// here, centred in the room it is given. The title is one line, cut at
/// its end; the note wraps. VoiceOver reads them as one element.
struct EmptyState: View {
    @Environment(\.theme) private var t
    var icon: String
    var title: String
    var note: String

    /// The note's widest line.
    static let noteWidth: CGFloat = 300

    var body: some View {
        VStack(spacing: Space.s4) {
            IconView(name: icon, size: Metric.iconXL).foregroundStyle(t.textDim)
            Text(title).font(.ui(TypeSize.lg)).foregroundStyle(t.textSoft)
                .lineLimit(1).truncationMode(.tail)
            Text(note).font(.ui(TypeSize.md)).foregroundStyle(t.textFaint)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: Self.noteWidth)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, Space.s8)
        .padding(.horizontal, Space.s6)
        .accessibilityElement(children: .combine)
    }
}

/// Words that act as a link: accent words (an optional icon before them
/// in the accent's icon colour), underlined under the pointer. One line,
/// cut at its end. VoiceOver hears a link. Disabled through the
/// environment: dimmed to `Opacity.disabled`.
struct TextLink: View {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dialogInert) private var inert
    var title: String
    var icon: String?
    var action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s2) {
                if let icon { IconView(name: icon, size: Metric.iconSM).foregroundStyle(t.accentQuiet) }
                Text(title)
                    .underline(hover && isEnabled && !inert)
                    .lineLimit(1).truncationMode(.tail)
            }
            .font(.ui(TypeSize.md))
            .foregroundStyle(t.accentText)
            .contentShape(Rectangle())
        }
        .buttonStyle(BareButtonStyle())
        .focusRing(cornerRadius: Metric.radiusSM)
        .opacity(isEnabled ? 1 : Opacity.disabled)
        .onHover { hover = $0 }
        .accessibilityRemoveTraits(.isButton)
        .accessibilityAddTraits(.isLink)
    }
}
