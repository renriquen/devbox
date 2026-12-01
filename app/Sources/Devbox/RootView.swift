import SwiftUI

/// The window's content: a greeting on the themed ground, the status bar
/// across the bottom, and the design system dialog over both while open
/// (DesignSystemDialog). The state is made here, and its
/// theme is put in the environment for everything inside.
struct RootView: View {
    @State private var state = AppState()

    /// The window's least size.
    static let minWidth: CGFloat = 640
    static let minHeight: CGFloat = 420

    var body: some View {
        VStack(spacing: 0) {
            Text("Hello, world")
                .font(.ui(TypeSize.xl))
                .foregroundStyle(state.theme.text)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            StatusBarView()
        }
        .dialog(isPresented: $state.designSystemOpen) { DesignSystemDialog() }
        .frame(minWidth: Self.minWidth, minHeight: Self.minHeight)
        .background(state.theme.bg)
        // The caret, text selection and the system's own controls in the
        // theme's accent (made to pass), not the system's.
        .tint(state.theme.focusLine)
        .environment(\.theme, state.theme)
        .environment(state)
        .background(WindowReader { state.window = $0 })
    }
}
