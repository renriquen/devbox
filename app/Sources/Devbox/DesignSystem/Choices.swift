import SwiftUI

// The form atoms that pick on macOS's own controls: the checkbox and the
// radio group. Like ToggleSwitch (FormControls.swift), each keeps the
// enabled state it is given under an open dialog, so the system does not
// draw it lighter there, and is made inert by its own means.

/// Binds a Bool to macOS's own checkbox, its label beside it in the soft
/// text at `TypeSize.md`; a press on the box or the label flips it. The
/// box is tinted with the focus line, the accent made to pass. Disabled
/// through the environment: dimmed to `Opacity.disabled`. Under an open
/// dialog it looks as it did and takes no press, no key and no focus.
/// Keyboard focus shows through `focusRing`. VoiceOver hears a checkbox,
/// its label and its state, with its Field's or FormRow's help as the
/// hint.
///
/// For a choice sent with a form's button, or for ticking several items
/// of a list. A setting that takes effect the moment it is flipped is a
/// ToggleSwitch.
struct Checkbox: View {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dialogInert) private var inert
    @Environment(\.fieldName) private var fieldName
    @Binding var isOn: Bool
    var label: String

    var body: some View {
        Toggle(isOn: inert ? .constant(isOn) : $isOn) {
            Text(label)
                .font(.ui(TypeSize.md))
                .foregroundStyle(t.textSoft)
                .lineLimit(1).truncationMode(.tail)
        }
        .toggleStyle(.checkbox)
        .tint(t.focusLine)
        // As ToggleSwitch: the dialog disables this control below
        // (focusRing), which the system would draw lighter.
        .environment(\.isEnabled, isEnabled)
        .allowsHitTesting(!inert)
        .modifier(NoFocusWhile(inert: inert))
        .accessibilityHint(fieldName?.help ?? "")
        .focusRing(cornerRadius: Metric.radiusSM)
        .opacity(isEnabled ? 1 : Opacity.disabled)
    }
}

/// Picks one of a few options through macOS's own radio group, one option
/// a line, the picked one's button filled; a press on an option's button
/// picks it. Each option's title is in the soft text at `TypeSize.md`, and
/// an option may carry a one-line note under it in the faint text. The
/// buttons are tinted with the focus line. Disabled through the
/// environment: dimmed to `Opacity.disabled`. Under an open dialog it looks
/// as it did and takes no press, no key and no focus. Keyboard focus shows
/// through `focusRing` around the group; the arrow keys move the choice,
/// as the system's group does. VoiceOver hears a radio group named by its
/// Field or FormRow, else by `label`, each option by its title and note.
///
/// For 2 to 5 options in a form. 6 or more, or too little room, are a
/// SelectMenu; a view or mode switched at once, Segmented; options that
/// each need an explanation, ChoiceTiles.
struct RadioGroup<Value: Hashable>: View {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dialogInert) private var inert
    @Environment(\.fieldName) private var fieldName
    var options: [(value: Value, title: String, note: String?)]
    @Binding var selection: Value
    var label = ""

    var body: some View {
        Picker(selection: inert ? .constant(selection) : $selection) {
            ForEach(options.indices, id: \.self) { i in
                option(options[i])
                    // Last: the tag must sit on the option's outermost view.
                    .tag(options[i].value)
            }
        } label: {
            Text(fieldName?.label ?? label)
        }
        .pickerStyle(.radioGroup)
        .labelsHidden()
        .tint(t.focusLine)
        .environment(\.isEnabled, isEnabled)
        .allowsHitTesting(!inert)
        .modifier(NoFocusWhile(inert: inert))
        .accessibilityHint(fieldName?.help ?? "")
        .focusRing(cornerRadius: Metric.radiusSM)
        .opacity(isEnabled ? 1 : Opacity.disabled)
    }

    private func option(_ o: (value: Value, title: String, note: String?)) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(o.title)
                .font(.ui(TypeSize.md))
                .foregroundStyle(t.textSoft)
                .lineLimit(1).truncationMode(.tail)
            if let note = o.note, !note.isEmpty {
                Text(note)
                    .font(.ui(TypeSize.sm))
                    .foregroundStyle(t.textFaint)
                    .lineLimit(1).truncationMode(.tail)
            }
        }
    }
}

extension RadioGroup {
    /// Options with no notes.
    init(options: [(value: Value, title: String)], selection: Binding<Value>, label: String = "") {
        self.init(options: options.map { ($0.value, $0.title, nil) }, selection: selection, label: label)
    }
}
