import AppKit
import SwiftUI

/// A value a person copies out (a generated public key, an address): the
/// value in the monospace face on the shared field look, selectable but not
/// editable, and a Copy button beside it. On one line by default, cut in
/// its middle when it is too long, `Control.md` tall; with `multiline` it
/// wraps and shows whole, the box growing. Pressing Copy puts the value on
/// the general pasteboard as plain text (the app never copies on its own,
/// only on that press), and the button shows a check and "Copied" for
/// `CopyableValue.copiedFor` seconds, then returns; the button keeps one
/// width through both. VoiceOver hears the value named by `label`, and
/// "Copied" when it is copied.
struct CopyableValue: View {
    /// How long the button says "Copied" before it returns.
    static let copiedFor = 1.5

    @Environment(\.theme) private var t
    @ReducedMotion private var reduceMotion
    var value: String
    /// What the value is, in words ("Public key"): its name to VoiceOver.
    var label: String
    var multiline = false
    @State private var copied = false
    /// Counts presses, so an earlier press's return does not cut a later
    /// one's "Copied" short.
    @State private var presses = 0

    init(_ value: String, label: String, multiline: Bool = false) {
        self.value = value
        self.label = label
        self.multiline = multiline
    }

    var body: some View {
        HStack(alignment: multiline ? .top : .center, spacing: Space.s3) {
            valueBox
            // The wider title's room, kept whichever shows, the button over it.
            buttonRoom("Copied")
                .hidden()
                .accessibilityHidden(true)
                .overlay {
                    TextButton(title: copied ? "Copied" : "Copy", icon: copied ? "check" : "copy",
                               kind: .outline, fill: true, action: copy)
                        .help("Copy to the clipboard")
                }
                .fixedSize()
        }
    }

    private var valueBox: some View {
        Group {
            if multiline {
                Text(value)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, Space.s3)
                    .frame(maxWidth: .infinity, minHeight: Control.md, alignment: .leading)
                    .padding(.horizontal, Space.s4)
                    .background { FieldBox() }
            } else {
                Text(value)
                    .lineLimit(1).truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Space.s4)
                    .fieldLook(height: Control.md)
            }
        }
        .font(.mono(TypeSize.sm))
        .foregroundStyle(t.text)
        .textSelection(.enabled)
        .help(multiline ? "" : value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }

    /// A TextButton's label laid out as TextButton lays it at its default
    /// size, icon included: the room the button keeps.
    private func buttonRoom(_ title: String) -> some View {
        HStack(spacing: Space.s2) {
            IconView(name: "check", size: Metric.iconSM)
            Text(title).lineLimit(1)
        }
        .font(.ui(TextButton.Size.md.typeSize))
        .padding(.horizontal, TextButton.Size.md.padding)
        .frame(height: TextButton.Size.md.height)
    }

    /// Puts `text` on the general pasteboard as plain text and tells
    /// VoiceOver "Copied": every copy a person asks for goes through here
    /// (this atom's Copy, the design system viewer's code strips).
    static func copy(_ text: String) {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(text, forType: .string)
        AccessibilityNotification.Announcement("Copied").post()
    }

    private func copy() {
        Self.copy(value)
        presses += 1
        let press = presses
        withAnimation(Motion.animation(Motion.fast, reduced: reduceMotion)) { copied = true }
        Task {
            try? await Task.sleep(for: .seconds(Self.copiedFor))
            guard press == presses else { return }
            withAnimation(Motion.animation(Motion.fast, reduced: reduceMotion)) { copied = false }
        }
    }
}
