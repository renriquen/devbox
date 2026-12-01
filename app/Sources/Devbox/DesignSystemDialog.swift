import SwiftUI

/// The design system dialog's card, sized to the window less a margin: the
/// viewer inside (DesignSystemGallery), the flavor and accent pickers at
/// the header's trailing end, and a Close at its foot, where keyboard
/// focus starts. On a card narrower than `GalleryMetric.wideCard` the
/// viewer is compact: its index a menu, the pickers behind its Theme
/// button. The page shown is AppState's, so the viewer reopens on it.
/// RootView presents it with `dialog(isPresented:card:)`, which owns the
/// scrim, Esc, focus and the rest of a dialog's behaviour.
struct DesignSystemDialog: View {
    @Environment(AppState.self) private var state

    /// The card's largest size, and its least margin to the window's edge.
    /// At its widest the page column beside the index keeps about the 820
    /// points the examples are laid out for.
    static let cardWidth: CGFloat = 1100
    static let cardHeight: CGFloat = 760
    static let margin: CGFloat = 24

    var body: some View {
        @Bindable var state = state
        GeometryReader { geo in
            let width = max(0, min(Self.cardWidth, geo.size.width - 2 * Self.margin))
            let compact = width < GalleryMetric.wideCard
            DialogFrame(icon: "brush", title: "Design system", width: width,
                        height: max(0, min(Self.cardHeight, geo.size.height - 2 * Self.margin))) {
                DesignSystemGallery(flavor: $state.flavor, accent: $state.accent, page: $state.designSystemPage,
                                    compact: compact)
            } actions: {
                Spacer(minLength: 0)
                TextButton(title: "Close", key: .cancelAction) { state.designSystemOpen = false }
                    .dialogInitialFocus()
            } accessory: {
                if !compact {
                    GalleryThemePickers(flavor: $state.flavor, accent: $state.accent)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}
