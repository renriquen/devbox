import AppKit
import SwiftUI

// The form atoms that hold text: one look for every one-line field, the
// text input and the secret field, the labelled field with its error line,
// and the row of a list card that holds a control. The switch, stepper,
// segmented choice and pop-up menu are in FormControls.swift.

// MARK: the field look

/// A one-line field's box: the sunken ground, its outline in the field
/// line at `Line.hairline` at rest, the focus line at `Line.ring` while
/// focused, drawn inside, so focusing grows nothing. An invalid field's
/// outline is danger's (a mark), focused or not; its error is said in
/// words by `Field`, never by the colour alone. `fieldLook` puts it
/// behind a field; a control that dims parts of itself on its own (the
/// stepper) draws it directly.
struct FieldBox: View {
    @Environment(\.theme) private var t
    var focused = false
    var invalid = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Metric.radiusMD)
        shape.fill(t.sunken)
            .overlay(shape.strokeBorder(invalid ? t.danger : focused ? t.focusLine : t.fieldLine,
                                        lineWidth: focused ? Line.ring : Line.hairline))
    }
}

extension View {
    /// The look every one-line field shares (TextInput, SecretField,
    /// SelectMenu, SearchField): `height` tall, a rung of `Control`, on a
    /// FieldBox. The field pads its own content and dims itself when
    /// disabled: this reads nothing from the environment, so it can sit
    /// under the dialog's own disabling without dimming a second time.
    func fieldLook(height: CGFloat, focused: Bool = false, invalid: Bool = false) -> some View {
        frame(height: height)
            .background { FieldBox(focused: focused, invalid: invalid) }
    }
}

/// What a field atom is called: the label it sits under (Field) or beside
/// (FormRow), and the line that helps with it (a hint, a note or an
/// error). The atoms read it for VoiceOver, so a field is announced by its
/// label rather than its placeholder.
struct FieldName: Equatable {
    var label: String
    var help: String?
}

extension EnvironmentValues {
    /// The label and help of the field or row the control below sits in;
    /// nil outside any.
    @Entry var fieldName: FieldName? = nil
    /// The control below sits in a field with an error: its outline is
    /// danger's.
    @Entry var fieldInvalid = false
}

/// A control's name and help to VoiceOver: its field's label, else
/// `fallback` (a placeholder, a title), and its field's help as the hint.
private struct FieldAccessibility: ViewModifier {
    @Environment(\.fieldName) private var name
    var fallback: String

    func body(content: Content) -> some View {
        let label = name?.label ?? fallback
        let help = name?.help ?? ""
        content
            .modifier(OptionalLabel(label: label))
            .accessibilityHint(help)
    }
}

/// An accessibility label, left off when it is empty, so a control with
/// no name keeps whatever its own content says.
private struct OptionalLabel: ViewModifier {
    var label: String

    func body(content: Content) -> some View {
        if label.isEmpty { content } else { content.accessibilityLabel(label) }
    }
}

extension View {
    /// Names this control to VoiceOver by its field (`fieldName`), else
    /// by `fallback`, with the field's help as its hint.
    func fieldAccessibility(fallback: String = "") -> some View {
        modifier(FieldAccessibility(fallback: fallback))
    }
}

// MARK: text fields

/// Edits a String bound to it on a single line, in the UI face or, with
/// `mono`, the monospace one; the placeholder shows in the faint text
/// while it is empty. A rung of the control ladder tall (`size`, a
/// `TextButton.Size`, `.md` by default, as SecretField's; `.sm` only in a
/// dense place: a list or table row, a toolbar, a header strip), so fields
/// and buttons placed in one row line up; as wide as it is given. Return
/// calls `onSubmit`. Invalid (`invalid`,
/// or inside a Field with an error): the danger outline. Disabled through
/// the environment: dimmed to `Opacity.disabled`, its words shown as they
/// are, not editable and taking no focus; under an open dialog the same
/// words, undimmed. VoiceOver names it by its Field or FormRow, else by
/// its placeholder.
struct TextInput: View {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dialogInert) private var inert
    @Environment(\.fieldInvalid) private var fieldInvalid
    var placeholder = ""
    @Binding var text: String
    var mono = false
    var size: TextButton.Size = .md
    var invalid = false
    var onSubmit: () -> Void = {}
    @FocusState private var focused: Bool

    var body: some View {
        let font: Font = mono ? .mono(TypeSize.sm) : .ui(TypeSize.md)
        Group {
            if isEnabled && !inert {
                TextField("", text: $text)
                    .textFieldStyle(.plain)
                    .autocorrectionDisabled()
                    .focused($focused)
                    .onSubmit(onSubmit)
            } else {
                // A disabled field would grey its words, and under a
                // dialog dim a second time: its words as they are, in a
                // view that takes no focus.
                Text(text).lineLimit(1).truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityValue(text)
            }
        }
        .font(font)
        .foregroundStyle(t.text)
        .fieldPlaceholder(placeholder, shown: text.isEmpty, font: font)
        .fieldAccessibility(fallback: placeholder)
        .padding(.horizontal, size.padding)
        .fieldLook(height: size.height, focused: focused, invalid: invalid || fieldInvalid)
        .opacity(isEnabled ? 1 : Opacity.disabled)
        .dialogFocusable($focused, canTakeFocus: isEnabled)
    }
}

/// Takes a secret (a password, a token) on a single line through the
/// system's secure field, masked as it is typed. Monospace, a rung of the
/// control ladder tall (`size`, `.md` by default, so it stacks with a
/// TextInput at the same height; `.sm` only in a dense place, as
/// TextInput), as wide as it is given; otherwise as
/// TextInput (placeholder, Return, invalid, disabled, under a dialog).
/// VoiceOver hears its name, never its text.
struct SecretField: View {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dialogInert) private var inert
    @Environment(\.fieldInvalid) private var fieldInvalid
    var placeholder = ""
    @Binding var text: String
    var size: TextButton.Size = .md
    var invalid = false
    var onSubmit: () -> Void = {}
    @FocusState private var focused: Bool

    var body: some View {
        let font = Font.mono(TypeSize.sm)
        Group {
            if isEnabled && !inert {
                SecureField("", text: $text)
                    .textFieldStyle(.plain)
                    .focused($focused)
                    .onSubmit(onSubmit)
            } else {
                // As TextInput: the dots as they were, taking no focus.
                Text(String(repeating: "\u{2022}", count: text.count)).lineLimit(1).truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .font(font)
        .foregroundStyle(t.text)
        .fieldPlaceholder(placeholder, shown: text.isEmpty, font: font)
        .fieldAccessibility(fallback: placeholder)
        .padding(.horizontal, size.padding)
        .fieldLook(height: size.height, focused: focused, invalid: invalid || fieldInvalid)
        .opacity(isEnabled ? 1 : Opacity.disabled)
        .dialogFocusable($focused, canTakeFocus: isEnabled)
    }
}

// MARK: a labelled field

/// Labels a control for a form: a micro label above it and, below it, a
/// message line whose room is kept whether or not it says anything, so a
/// form does not move when an error comes or goes. The
/// line holds the error (an ErrorNote) when there is one, else the hint
/// in the faint text, else nothing; one line, cut at its end. With an
/// error the control inside is invalid (its outline danger's). The
/// control is named to VoiceOver by the label, with the error or hint as
/// its hint, so the label above it is not read a second time.
struct Field<Content: View>: View {
    @Environment(\.theme) private var t
    var label: String
    var hint: String?
    var error: String?
    @ViewBuilder var control: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            MicroLabel(text: label)
                .lineLimit(1).truncationMode(.tail)
                .accessibilityHidden(true)
            control
                .environment(\.fieldName, FieldName(label: label, help: error ?? hint))
                .environment(\.fieldInvalid, error != nil)
            message
                .lineLimit(1).truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .line(TypeSize.sm)
        }
    }

    @ViewBuilder private var message: some View {
        if let error {
            ErrorNote(text: error).help(error)
        } else if let hint {
            Text(hint).font(.ui(TypeSize.sm)).foregroundStyle(t.textFaint).help(hint)
        } else {
            Text("").font(.ui(TypeSize.sm)).accessibilityHidden(true)
        }
    }
}

/// An error message: the warning icon then the message, both in
/// `dangerText`, so the icon and the words carry it and not the colour
/// alone. It wraps where it has room for more lines (a Field holds it to
/// one). VoiceOver hears "Error:" before the words.
struct ErrorNote: View {
    @Environment(\.theme) private var t
    var text: String

    var body: some View {
        let halfCap = NSFont.systemFont(ofSize: TypeSize.sm).capHeight / 2
        HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
            IconView(name: "warning", size: Metric.iconSM)
                // The icon's middle on the middle of the words' capitals.
                .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + halfCap }
            Text(text)
        }
        .font(.ui(TypeSize.sm))
        .foregroundStyle(t.dangerText)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Error: \(text)")
    }
}

// MARK: a row of a list card

/// The ListCard row for a settings or wizard page: a label, with an
/// optional note under it, against the leading edge, and the control it
/// sets against the trailing one. At least `SectionMetric.rowHeight`
/// tall and `SectionMetric.rowInset` in (`cardRow`); a note makes it
/// taller. The label is one line, cut at its end; the note wraps. The control is
/// named to VoiceOver by the label, with the note as its hint; the label
/// and note are read as well, as one element, for a control that names
/// itself otherwise.
struct FormRow<Content: View>: View {
    @Environment(\.theme) private var t
    var label: String
    var note: String?
    @ViewBuilder var control: Content

    var body: some View {
        HStack(spacing: Space.s5) {
            VStack(alignment: .leading, spacing: Space.s0) {
                Text(label).font(.ui(TypeSize.sm)).foregroundStyle(t.text)
                    .lineLimit(1).truncationMode(.tail)
                if let note {
                    Text(note).font(.ui(TypeSize.xs)).foregroundStyle(t.textFaint)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, Space.s2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            control
                .environment(\.fieldName, FieldName(label: label, help: note))
        }
        .cardRow()
    }
}
