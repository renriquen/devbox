import SwiftUI

extension View {
    /// Asks before a destructive action, on the dialog mechanism
    /// (`dialog(isPresented:card:)`, so apply it as that is applied: near
    /// the root of what the scrim should cover). While `isPresented`, a
    /// DialogFrame shows the warning icon, the question as its `title` and
    /// what the action costs as its body (`message`, wrapping, in the soft
    /// text), then Cancel and the action as a danger button titled
    /// `actionTitle`. The action is never the default: Return does not
    /// press it, and keyboard focus starts on Cancel. Esc, Cancel or a
    /// press on the scrim only closes; the action's button runs `action`
    /// once and closes.
    func confirm(isPresented: Binding<Bool>, title: String, message: String, actionTitle: String,
                 action: @escaping () -> Void) -> some View {
        dialog(isPresented: isPresented) {
            ConfirmCard(isPresented: isPresented, title: title, message: message, actionTitle: actionTitle,
                        action: action)
        }
    }
}

/// The confirm's card.
private struct ConfirmCard: View {
    @Environment(\.theme) private var t
    @Binding var isPresented: Bool
    var title: String
    var message: String
    var actionTitle: String
    var action: () -> Void

    var body: some View {
        DialogFrame(icon: "warning", title: title) {
            Text(message)
                .font(.ui(TypeSize.md))
                .foregroundStyle(t.textSoft)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Space.s6)
        } actions: {
            Spacer(minLength: 0)
            TextButton(title: "Cancel", key: .cancelAction) { isPresented = false }
                .dialogInitialFocus()
            TextButton(title: actionTitle, danger: true) {
                guard isPresented else { return }
                action()
                isPresented = false
            }
        }
    }
}
