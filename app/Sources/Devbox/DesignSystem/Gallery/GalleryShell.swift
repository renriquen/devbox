import SwiftUI

/// The design system viewer, the design system dialog's content: an index
/// of pages at the left under its groups (Foundations, Components, Guide) and
/// the picked page at the right, each scrolling on its own. Every token and
/// atom is drawn with the atoms themselves, an example a time: its title
/// and explanation outside, the piece alone in a framed stage, its code
/// under it.
///
/// `compact` (a card narrower than `GalleryMetric.wideCard`): the index is
/// a menu over the page, beside a Theme button whose popover holds the
/// flavor and accent pickers; wide, the dialog's header holds the pickers
/// (`GalleryThemePickers`). A page starts at its top when it is picked;
/// its examples' live state starts afresh then too. The dialog page's
/// confirm is presented here, over the whole card.
struct DesignSystemGallery: View {
    @Environment(\.theme) private var t
    @Binding var flavor: Flavor
    @Binding var accent: Accent
    private var pageBinding: Binding<GalleryPage>?
    var compact: Bool
    /// The page when no binding keeps it.
    @State private var localPage = GalleryPage.first
    @State private var confirming = false
    @State private var confirmed = 0
    @State private var themeOpen = false

    init(flavor: Binding<Flavor>, accent: Binding<Accent>, page: Binding<GalleryPage>? = nil, compact: Bool = false) {
        _flavor = flavor
        _accent = accent
        pageBinding = page
        self.compact = compact
    }

    private var page: Binding<GalleryPage> { pageBinding ?? $localPage }

    var body: some View {
        Group {
            if compact {
                VStack(spacing: 0) {
                    compactBar
                    Hairline()
                    content
                }
            } else {
                HStack(spacing: 0) {
                    GalleryIndex(page: page)
                        .frame(width: GalleryMetric.index)
                        .frame(maxHeight: .infinity, alignment: .top)
                    Hairline(vertical: true)
                    content
                }
            }
        }
        .confirm(isPresented: $confirming, title: "Delete the sample?",
                 message: "This removes the sample and its settings. It cannot be undone.",
                 actionTitle: "Delete") { confirmed += 1 }
    }

    /// The picked page, from its top.
    private var content: some View {
        ScrollArea {
            GalleryPageView(page: page.wrappedValue, flavor: $flavor, accent: $accent,
                            confirming: $confirming, confirmed: confirmed)
                .padding(Space.s7)
        }
        .id(page.wrappedValue)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// The index as a menu, and the pickers behind a button.
    private var compactBar: some View {
        HStack(spacing: Space.s4) {
            SelectMenu(choices: GalleryPage.allCases.map { ($0, $0.title) }, selection: page, width: 220)
                .accessibilityLabel("Page")
            Spacer(minLength: 0)
            TextButton(title: "Theme", icon: "palette", size: .sm, kind: .outline) { themeOpen = true }
                .popoverCard(isPresented: $themeOpen, width: 420) {
                    GalleryThemePickers(flavor: $flavor, accent: $accent, stacked: true)
                }
        }
        .padding(.horizontal, Space.s6)
        .padding(.vertical, Space.s3)
    }
}

/// The pages by group: a caption a group, a one-line row a page, the
/// picked one on the accent's tint in the medium weight. One Tab stop, Up
/// and Down move the pick; it scrolls when the window is short, keeping the
/// picked row in view.
struct GalleryIndex: View {
    @Binding var page: GalleryPage

    var body: some View {
        ScrollArea(reveal: ScrollID(page)) {
            VStack(alignment: .leading, spacing: Space.s0) {
                ForEach(GalleryPage.Group.allCases) { group in
                    Caption(text: group.rawValue)
                        .padding(.top, group == .foundations ? 0 : Space.s4)
                    ForEach(GalleryPage.pages(in: group)) { p in
                        OptionRow(label: p.title, selected: p == page) { page = p }
                            .id(ScrollID(p))
                    }
                }
            }
            .padding(.leading, Space.s3)
            .padding(.vertical, Space.s4)
        }
        .oneTabStop(GalleryPage.allCases, selection: page, arrows: .vertical,
                    cornerRadius: Metric.radiusMD) { page = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Design system pages")
    }
}

/// The flavor chips and the accent dots, side by side (the dialog's
/// header) or `stacked` (the compact viewer's popover). They act on the
/// whole window.
struct GalleryThemePickers: View {
    @Binding var flavor: Flavor
    @Binding var accent: Accent
    var stacked = false

    var body: some View {
        let chips = HStack(spacing: Space.s2) {
            ForEach(Flavor.allCases) { f in
                FlavorChip(flavor: f, accent: accent, on: flavor == f) { flavor = f }
            }
        }
        if stacked {
            VStack(alignment: .leading, spacing: Space.s5) {
                chips
                AccentDots(flavor: flavor, selection: $accent)
            }
        } else {
            HStack(spacing: Space.s6) {
                chips
                AccentDots(flavor: flavor, selection: $accent)
            }
        }
    }
}

/// One page's head and examples.
struct GalleryPageView: View {
    var page: GalleryPage
    @Binding var flavor: Flavor
    @Binding var accent: Accent
    @Binding var confirming: Bool
    var confirmed: Int

    var body: some View {
        switch page {
        case .palette: PalettePage()
        case .roles: RolesPage()
        case .legibility: LegibilityPage()
        case .type: TypePage()
        case .metrics: MetricsPage()
        case .icons: IconsPage()
        case .themePickers: ThemePickersPage(flavor: $flavor, accent: $accent)
        case .buttons: ButtonsPage()
        case .tags: TagsPage()
        case .forms: FormsPage()
        case .feedback: FeedbackPage()
        case .status: StatusPage()
        case .tabs: TabsPage()
        case .lists: ListsPage()
        case .listDetail: ListDetailPage()
        case .tiles: TilesPage()
        case .meters: MetersPage()
        case .tables: TablesPage()
        case .overlays: OverlaysPage()
        case .dialog: DialogPage(confirming: $confirming, confirmed: confirmed)
        case .scroll: ScrollPage()
        case .adding: AddingPage()
        case .focus: FocusPage()
        }
    }
}
