import SwiftUI

/// The status bar, across the bottom of the window: at the right end the
/// design system's button and, after it, the status dot.
struct StatusBarView: View {
    @Environment(AppState.self) private var state
    @Environment(\.theme) private var t

    var body: some View {
        HStack(spacing: Space.s4) {
            Spacer(minLength: 0)
            IconButton(icon: "brush", help: "Design system") { state.designSystemOpen = true }
            // A placeholder: nothing is connected yet.
            Circle()
                .fill(t.success)
                .frame(width: 7, height: 7) // lint: the placeholder dot, kept as it is until a real status replaces it
                .help("Status: a placeholder")
                // Its colour says nothing to VoiceOver: words do.
                .accessibilityElement()
                .accessibilityLabel("Status: a placeholder, nothing is connected yet")
        }
        .padding(.leading, Space.s4)
        .padding(.trailing, Space.s3)
        .frame(height: Metric.statusH - Line.hairline)
        .background(t.surface)
        .overlay(alignment: .top) { Hairline().offset(y: -Line.hairline) }
        .padding(.top, Line.hairline)
    }
}
