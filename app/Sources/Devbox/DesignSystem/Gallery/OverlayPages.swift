import SwiftUI

// The viewer's overlays and dialog pages.

struct OverlaysPage: View {
    @Environment(\.theme) private var t
    @State private var popover = false
    @State private var name = "build-01"
    @State private var saved = "build-01"
    @State private var undone = 0
    @State private var answer = "No answer yet."
    @State private var presses = 0
    /// Shown at first, so the page (and its picture) shows its look.
    @State private var shown: Shown? = .update

    enum Shown { case copied, update }

    var body: some View {
        GalleryPageBody(page: .overlays) {
            GalleryExample(title: "Popover",
                           detail: "macOS's own popover with the card's look, here holding a field and two buttons. Esc or a press outside closes it; inside this dialog, only the popover.",
                           usage: [.do("Present every popover through popoverCard: it gives the popover's window the theme and closes it when a dialog opens over its anchor.")],
                           code: "view.popoverCard(isPresented:arrowEdge:width:) { content }") {
                HStack(spacing: Space.s4) {
                    TextButton(title: "Rename", icon: "rename", kind: .outline) { popover = true }
                        .popoverCard(isPresented: $popover) {
                            Text("Rename the machine")
                                .font(.ui(TypeSize.md, .medium)).foregroundStyle(t.text)
                                .accessibilityAddTraits(.isHeader)
                            Field(label: "Name", hint: "Letters, digits and dashes.") {
                                TextInput(placeholder: "A name", text: $name, mono: true)
                            }
                            HStack(spacing: Space.s3) {
                                Spacer(minLength: 0)
                                TextButton(title: "Cancel") { name = saved; popover = false }
                                TextButton(title: "Save", kind: .primary) { saved = name; popover = false }
                            }
                        }
                    Text("Named \(saved).").font(.ui(TypeSize.sm)).foregroundStyle(t.textMuted)
                }
            }
            GalleryExample(title: "Floating notice",
                           detail: "A notice over a region, for something that needs an answer or can be undone: one with Undo, one asking with two actions, the one most people want as the primary. It is not modal: a press beside it reaches the region.",
                           usage: [.do("Apply floatingNotice inside a dialog's presenter, so an open dialog covers it and makes it inert.")],
                           code: "view.floatingNotice(isPresented:edge:) {\n    FloatingNotice(tone:title:message:onDismiss:) { actions }\n}") {
                region
            }
        }
    }

    private var region: some View {
        VStack(alignment: .leading, spacing: Space.s4) {
            HStack(spacing: Space.s3) {
                TextButton(title: "Copy the address", icon: "copy", kind: .outline) { shown = .copied }
                TextButton(title: "Check for updates", icon: "download", kind: .outline) { shown = .update }
                TextButton(title: presses == 0 ? "Press me" : "Pressed \(presses)", kind: .outline) { presses += 1 }
            }
            Text("\(answer) Undone \(undone) times.")
                .font(.ui(TypeSize.sm)).foregroundStyle(t.textMuted)
            Spacer(minLength: 0)
        }
        .padding(Space.s6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 220)
        .background(t.bg, in: RoundedRectangle(cornerRadius: Metric.radiusMD))
        .overlay(RoundedRectangle(cornerRadius: Metric.radiusMD).strokeBorder(t.border, lineWidth: Line.hairline))
        .floatingNotice(isPresented: Binding(get: { shown != nil }, set: { if !$0 { shown = nil } })) {
            switch shown {
            case .copied:
                FloatingNotice(tone: .success, title: "Copied the address.", onDismiss: { shown = nil }) {
                    TextButton(title: "Undo", size: .sm) { undone += 1; shown = nil }
                }
            case .update:
                FloatingNotice(tone: .info, title: "A new version is ready.",
                               message: "Restart now to use it, or later when you are done.") {
                    TextButton(title: "Later", size: .sm) { answer = "Later."; shown = nil }
                    TextButton(title: "Restart", size: .sm, kind: .primary) { answer = "Restarted."; shown = nil }
                }
            case nil:
                EmptyView()
            }
        }
    }
}

struct DialogPage: View {
    @Environment(\.theme) private var t
    @Binding var confirming: Bool
    var confirmed: Int

    var body: some View {
        GalleryPageBody(page: .dialog) {
            GalleryExample(title: "Dialog card",
                           detail: "The card's header with its icon, title and note, a body and an action row. Presented, a dialog makes the rest inert, closes on Esc, and starts focus on its marked control, as this viewer's Close.",
                           usage: [.do("Mark one control a card with .dialogInitialFocus()."),
                                   .dont("Give a cancel button inside a card its own Esc: Esc is the dialog's.")],
                           code: "DialogFrame(icon:title:note:width:height:) { body } actions: { buttons }\nview.dialog(isPresented:card:), .dialogInitialFocus()",
                           ground: .bg) {
                DialogFrame(icon: "info", title: "A dialog", note: "its note", width: 360) {
                    Text("The body.").font(.ui(TypeSize.sm)).foregroundStyle(t.textSoft)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(Space.s6)
                } actions: {
                    Spacer(minLength: 0)
                    TextButton(title: "Cancel") {}
                    TextButton(title: "OK", kind: .primary) {}
                }
                .padding(.bottom, Space.s9)
            }
            GalleryExample(title: "Confirm",
                           detail: "Asks before an action that cannot be undone, over the whole viewer. Return does not run it; focus starts on Cancel.",
                           code: "view.confirm(isPresented:title:message:actionTitle:action:)") {
                HStack(spacing: Space.s4) {
                    TextButton(title: "Delete the sample", icon: "trash", danger: true) { confirming = true }
                    Text(confirmed == 0 ? "Not deleted yet." : "Deleted \(confirmed) times.")
                        .font(.ui(TypeSize.sm)).foregroundStyle(t.textMuted)
                }
            }
        }
    }
}
