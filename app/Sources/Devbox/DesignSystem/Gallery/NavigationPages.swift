import SwiftUI

// The viewer's pages for a screen's head and tabs, a list beside its
// detail, and choice tiles.

struct TabsPage: View {
    @Environment(\.theme) private var t
    @State private var tab = "overview"

    private static let tabs: [TabBar<String>.Tab] = [
        .init(value: "overview", title: "Overview"),
        .init(value: "services", title: "Services", count: 4),
        .init(value: "logs", title: "Logs", icon: "terminal"),
        .init(value: "access", title: "Access", disabled: true),
    ]

    var body: some View {
        GalleryPageBody(page: .tabs) {
            GalleryExample(title: "Screen header with tabs",
                           detail: "The title with its state, an address under it, the actions at the end, then the tabs: one with an icon, one with a count, one disabled. The open tab has the accent's bar and the medium weight; the bar is one Tab stop and Left and Right move the tab.",
                           usage: [.do("Keep one primary action at most in a screen's header.")],
                           code: "ScreenHeader(title:subtitle:status:) { actions } tabs: {\n    TabBar(tabs: [TabBar.Tab(value:title:icon:count:disabled:)], selection:label:)\n}",
                           ground: .bg) {
                VStack(alignment: .leading, spacing: 0) {
                    ScreenHeader(title: "build-01", subtitle: "build-01.example",
                                 status: StatusLabel(kind: .ok, title: "Running", size: .md)) {
                        TextButton(title: "Restart", icon: "retry", kind: .outline) {}
                        TextButton(title: "Open", kind: .primary) {}
                    } tabs: {
                        TabBar(tabs: Self.tabs, selection: $tab, label: "Machine")
                    }
                    Text("The \(Self.tabs.first { $0.value == tab }?.title ?? "") tab's content.")
                        .font(.ui(TypeSize.sm)).foregroundStyle(t.textMuted)
                        .padding(.top, Space.s7)
                }
            }
        }
    }
}

struct ListDetailPage: View {
    @Environment(\.theme) private var t
    @State private var chosen: String? = "web"

    private static let items: [SelectList<String>.Item] = [
        .init(value: "web", title: "web", detail: "Running", icon: "server", status: .ok),
        .init(value: "api", title: "api", detail: "Starting", icon: "server", status: .working),
        .init(value: "scratch", title: "scratch", detail: "No answer", icon: "cloud", status: .unknown, disabled: true),
        .init(value: "docs", title: "docs", detail: "Stopped", icon: "folder", status: .idle),
        .init(value: "cache", title: "cache", detail: "Waiting for you", icon: "database", status: .attention),
        .init(value: "jobs", title: "jobs", detail: "Failed to start", icon: "cpu", status: .failed, note: "2 m"),
        .init(value: "mail", title: "mail", detail: "Running", icon: "server", status: .ok),
    ]

    var body: some View {
        GalleryPageBody(page: .listDetail) {
            GalleryExample(title: "List beside detail",
                           detail: "Two-line rows, each with a status mark; one is disabled. The list is one Tab stop, Up and Down move the pick. With nothing picked, the detail's place shows its empty state.",
                           usage: [.do("Make the empty detail an EmptyState that says what to pick.")],
                           code: "ListDetail(selection:) { SelectList(items: [SelectList.Item], selection:label:) }\n    detail: { value in ... } empty: { EmptyState(...) }") {
                VStack(alignment: .leading, spacing: Space.s4) {
                    ListDetail(selection: chosen) {
                        SelectList(items: Self.items, selection: $chosen, label: "Services")
                    } detail: { value in
                        detail(value)
                    } empty: {
                        EmptyState(icon: "server", title: "Nothing chosen", note: "Pick a service at the left to see it here.")
                    }
                    .frame(height: 280)
                    TextButton(title: "Clear the pick", size: .sm, kind: .outline) { chosen = nil }
                        .disabled(chosen == nil)
                }
            }
        }
    }

    private func detail(_ value: String) -> some View {
        let item = Self.items.first { $0.value == value }
        return VStack(alignment: .leading, spacing: Space.s5) {
            VStack(alignment: .leading, spacing: Space.s1) {
                Text(item?.title ?? value)
                    .font(.ui(TypeSize.lg, .medium)).foregroundStyle(t.text)
                    .accessibilityAddTraits(.isHeader)
                if let item, let status = item.status {
                    StatusLabel(kind: status, title: item.detail ?? "")
                }
            }
            ListCard {
                FormRow(label: "Port", note: "Where it listens.") {
                    Text("8000").font(.mono(TypeSize.sm)).foregroundStyle(t.textSoft)
                }
                FormRow(label: "Memory") {
                    Text("512 MB").font(.mono(TypeSize.sm)).foregroundStyle(t.textSoft)
                }
            }
        }
    }
}

struct TilesPage: View {
    @State private var size = "medium"

    private static let sizes: [TileGroup<String>.Option] = [
        .init(value: "small", title: "Small", detail: "2 CPUs, for one project at a time.", icon: "cpu", note: "4 GB"),
        .init(value: "medium", title: "Medium", detail: "4 CPUs, for a few projects and their builds.", icon: "cpu",
              tag: "Suggested", tagTone: .accent),
        .init(value: "large", title: "Large", detail: "8 CPUs, for heavy builds and many services side by side.",
              icon: "cpu", note: "16 GB"),
        .init(value: "huge", title: "Huge", detail: "Not on this plan.", icon: "cpu", note: "64 GB", disabled: true),
    ]

    var body: some View {
        GalleryPageBody(page: .tiles) {
            GalleryExample(title: "Tile group",
                           detail: "Each tile has an icon, a title, a value or a tag, and a detail; one is disabled. The picked one has the accent's line and a check. The group is one Tab stop, the arrows move the pick, and VoiceOver hears a radio group.",
                           usage: [.do("Use tiles when each option needs an explanation, as in a wizard's step; short options are a radio group, a segmented choice or a select menu."),
                                   .do("Set tiles on bg or surface."),
                                   .do("Fix a tile's size when it stands alone: it fills the room it is given.")],
                           code: "TileGroup(options: [TileGroup.Option(value:title:detail:icon:note:tag:tagTone:disabled:)],\n          selection:columns:label:)") {
                TileGroup(options: Self.sizes, selection: $size, columns: 2, label: "Size")
                    .frame(maxWidth: 560)
            }
        }
    }
}
