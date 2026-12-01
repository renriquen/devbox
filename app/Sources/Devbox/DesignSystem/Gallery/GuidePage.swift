import SwiftUI

/// The viewer's guide: what to touch to add a token, a colour role, an
/// icon or an atom, as numbered steps. Every name here is a real one; keep
/// the steps true when the code they name changes.
struct AddingPage: View {
    private static let token: [GalleryStep] = [
        GalleryStep("The scales live in app/Sources/Devbox/DesignSystem/Theme.swift; a screen's spacing is SectionMetric (Components.swift) and a list's is ListMetric (ListDetail.swift).",
                    code: "Space, Control, Line, Opacity, Elevation, Motion, Metric, TypeSize"),
        GalleryStep("Use a step that exists when it means the same thing. A size with a meaning of its own, or one several atoms share, is a new token; a size one atom alone uses is a named static in that atom's file."),
        GalleryStep("Give it a doc comment that says what it is for, as its neighbours have."),
        GalleryStep("Show it in the viewer: its row in the matching table of GalleryTables (Gallery/GalleryPage.swift), on the Metrics and spacing page (Gallery/MetricsPage.swift).",
                    code: "static let space: [(name: String, value: CGFloat)]"),
    ]

    private static let role: [GalleryStep] = [
        GalleryStep("Add it to Theme.Roles in Theme.swift, with its line in the role list above it (what it is for, the grounds it may sit on), and its Color on Theme.",
                    code: "var track: RGB\nvar track: Color { roles.track.color }"),
        GalleryStep("Give it a value in Theme.init's Roles(...), from the flavor's palette p and the accent a; a tint is mixed in oklab, and f.isLight sets what differs on Latte.",
                    code: "track: f.isLight ? p.crust : p.crust.mix(0.7, RGB(0x000000)),"),
        GalleryStep("Add its line to Theme.contract: its purpose, the grounds it is drawn on, and its bar (.text 4.5 to 1, .mark 3 to 1, or .none). A ground there is never a role the contract moves.",
                    code: "Legibility(role:path:purpose:grounds:bar:)"),
        GalleryStep("Theme.init then moves the role toward the flavor's text by the least that reaches its bar on every one of its grounds.",
                    code: "RGB.legible(on:atLeast:toward:)"),
        GalleryStep("List it in the viewer's roles table, in its group.",
                    code: "GalleryTables.roles (Gallery/GalleryPage.swift)"),
        GalleryStep("Run swift test: the contrast test measures the new pairs (raise its count in ContrastContractTests.swift by the pairs added), and the roles test fails until the viewer lists the role."),
    ]

    private static let icon: [GalleryStep] = [
        GalleryStep("Name the word and the Tabler outline glyph that draws it in the manifest's glyphs; a glyph name ending +fill is drawn filled in.",
                    code: "app/Sources/Devbox/Resources/Icons/icons.json\n\"unknown\": \"help-circle\""),
        GalleryStep("Fetch it: the script writes exactly the glyphs the manifest names into Icons/tabler/, checks each is a plain icon SVG, and removes those it no longer names.",
                    code: "app/scripts/icon-sets"),
        GalleryStep("Check the folder against the manifest: this fetches and compares, writes nothing, and fails on any difference.",
                    code: "app/scripts/icon-sets -check"),
        GalleryStep("Draw it by its word. A word the manifest does not name draws the bug glyph in the danger colour, and is logged once.",
                    code: "IconView(name:size:)"),
        GalleryStep("Run swift test: every word must draw a glyph, and none may be listed twice (IconManifestTests.swift)."),
    ]

    private static let atom: [GalleryStep] = [
        GalleryStep("Write its doc comment first, in its neighbours' shape: its look, its states (under the pointer, pressed, picked, disabled), and what VoiceOver hears."),
        GalleryStep("Take colours from the theme's roles and sizes from the scales. The lint (TokenLintTests.swift) fails on a raw colour or size; a true one-off ends its line with a reason.",
                    code: "@Environment(\\.theme) private var t\n// lint: <why>"),
        GalleryStep("Lay it on the ground its kind takes: bg the window, surface a card or dialog, raised what stands above its ground, sunken what is set into it."),
        GalleryStep("Make medium its default size; small is for dense places only: a list or table row, a toolbar, a header strip."),
        GalleryStep("A control is a Button with the focus ring; a set of choices is one Tab stop, each choice taking choiceFocus. Where it puts controls on a tint, it sets focusOnTint, so their rings are drawn in the body text.",
                    code: ".focusRing(cornerRadius:)\n.oneTabStop(_:selection:arrows:cornerRadius:choose:), .choiceFocus(cornerRadius:)\n.environment(\\.focusOnTint, true)"),
        GalleryStep("It is disabled through the environment, dimmed to Opacity.disabled, and shows no hover under an open dialog.",
                    code: "@Environment(\\.isEnabled), @Environment(\\.dialogInert)"),
        GalleryStep("Whatever moves reads ReducedMotion and holds still under it.",
                    code: "@ReducedMotion private var reduceMotion"),
        GalleryStep("Never say a state by colour alone: a word, an icon or a shape says it too."),
        GalleryStep("Show it in the viewer: an example on its page in Gallery/, with a usage line only where a doc states the rule. A new page is a GalleryPage case (title, summary, files, group), routed in GalleryPageView.",
                    code: "GalleryExample(title:detail:usage:code:ground:) { stage }"),
        GalleryStep("Run the tests.", code: "cd app && swift test"),
    ]

    var body: some View {
        GalleryPageBody(page: .adding) {
            GallerySteps(title: "A token", steps: Self.token)
            GallerySteps(title: "A colour role", steps: Self.role)
            GallerySteps(title: "An icon", steps: Self.icon)
            GallerySteps(title: "An atom", steps: Self.atom)
        }
    }
}
