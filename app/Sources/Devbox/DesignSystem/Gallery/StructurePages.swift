import SwiftUI

// The viewer's pages for what lists and screens are built from, the
// scroll area, and keyboard focus.

struct ListsPage: View {
    @Environment(\.theme) private var t
    @State private var rowSelection = "Selected"

    var body: some View {
        GalleryPageBody(page: .lists) {
            GalleryExample(title: "Hairlines",
                           detail: "A rule in the border colour, across or down, or in another colour.",
                           code: "Hairline(), Hairline(vertical: true), Hairline(color:)") {
                HStack(spacing: Space.s6) {
                    Hairline().frame(width: 120)
                    Hairline(vertical: true).frame(height: 24)
                    Hairline(color: t.accentLine).frame(width: 120)
                }
            }
            GalleryExample(title: "Hairline rows",
                           detail: "Rows with a hairline between two and none after the last, inset from the leading edge.",
                           code: "HairlineRows(inset:) { rows }") {
                HairlineRows(inset: Space.s5) {
                    ForEach(["First row", "Second row", "Third row"], id: \.self) { row in
                        Text(row).font(.ui(TypeSize.sm)).foregroundStyle(t.textSoft)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, Space.s5)
                            .frame(height: Control.md)
                    }
                }
                .frame(width: 280)
                .background(t.raised, in: RoundedRectangle(cornerRadius: Metric.radiusLG))
            }
            GalleryExample(title: "Sections and list cards",
                           detail: "A screen's section: its title with an action at the end, a line on what it is, then a list card with column names and rows. A section inside it is a step smaller.",
                           code: "SectionStack { ScreenSection(title:description:) { actions } content: {\n    ListCard { CardHeads { ... }; row.cardRow() }\n} }\nCardEmptyRow(text:)") {
                SectionStack {
                    ScreenSection(title: "A section", description: "A line on what the section is.") {
                        TextButton(title: "Add", icon: "plus") {}
                    } content: {
                        ListCard {
                            CardHeads {
                                Text("Name").frame(maxWidth: .infinity, alignment: .leading)
                                Text("State")
                            }
                            HStack {
                                Text("First").foregroundStyle(t.text)
                                Spacer()
                                Tag(tone: .accent) { Text("on") }
                            }
                            .font(.ui(TypeSize.sm))
                            .cardRow()
                            HStack {
                                Text("Second").foregroundStyle(t.text)
                                Spacer()
                                Tag { Text("off") }
                            }
                            .font(.ui(TypeSize.sm))
                            .cardRow()
                        }
                        SectionStack {
                            ScreenSection(title: "A section inside it", description: "One step down: a smaller title.") {
                                ListCard { CardEmptyRow(text: "Nothing here yet.") }
                            }
                        }
                    }
                }
            }
            GalleryExample(title: "Picker rows",
                           detail: "A picker list's rows under a caption; press one to pick it. With a note, keys, the monospace face, an indent and an accessory, and the last only shows.",
                           code: "Caption(text:)\nOptionRow(icon:label:note:keys:mono:indent:selected:action:) { accessory }") {
                VStack(spacing: Space.s0) {
                    Caption(text: "A caption")
                    OptionRow(icon: "folder", label: "Plain", selected: rowSelection == "Plain") { rowSelection = "Plain" }
                    OptionRow(icon: "folder", label: "Selected", note: "a note", keys: ["⌘", "1"],
                              selected: rowSelection == "Selected") { rowSelection = "Selected" }
                    OptionRow(icon: "terminal", label: "With a note and keys", note: "a note", keys: ["⌘", "2"],
                              selected: rowSelection == "Keys") { rowSelection = "Keys" }
                    OptionRow(icon: "git-branch", label: "~/projects/app", mono: true,
                              selected: rowSelection == "Mono") { rowSelection = "Mono" }
                    OptionRow(icon: "server", label: "Indented", indent: Space.s6,
                              selected: rowSelection == "Indented") { rowSelection = "Indented" }
                    OptionRow(icon: "cloud", label: "With an accessory", selected: rowSelection == "Accessory",
                              action: { rowSelection = "Accessory" }) {
                        IconButton(icon: "x", size: 18, help: "Remove") {}
                    }
                    OptionRow(icon: "info", label: "Display only, no action", selected: false)
                }
                .padding(Space.s2)
                .frame(maxWidth: 420)
                .background(t.raised, in: RoundedRectangle(cornerRadius: Metric.radiusLG))
            }
            GalleryExample(title: "Empty state",
                           detail: "What would be here, while nothing is yet: an icon, a title and a note, centred in its room.",
                           code: "EmptyState(icon:title:note:)") {
                EmptyState(icon: "search", title: "No results", note: "Nothing matches the search. Try fewer words.")
                    .frame(maxWidth: 360)
                    .frame(height: 200)
            }
        }
    }
}

struct ScrollPage: View {
    @Environment(\.theme) private var t

    var body: some View {
        GalleryPageBody(page: .scroll) {
            GalleryExample(title: "Scroll area",
                           detail: "A gutter is kept at the trailing edge whether the content overflows or not, so the content never moves; the thumb shows only when it does. Taller than its box, then fitting.",
                           usage: [.dont("Use it to scroll sideways: it is vertical only for now.")],
                           code: "ScrollArea(followsEnd:reveal:) { content }") {
                HStack(alignment: .top, spacing: Space.s6) {
                    sample(rows: 12)
                    sample(rows: 3)
                }
            }
        }
    }

    /// A small box of `rows` rows in a ScrollArea.
    private func sample(rows: Int) -> some View {
        ScrollArea {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(1...rows, id: \.self) { i in
                    Text("Row \(i)").font(.ui(TypeSize.sm)).foregroundStyle(t.textSoft)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Space.s4)
                        .frame(height: 24)
                }
            }
            .padding(.vertical, Space.s1)
        }
        .frame(width: 200, height: 120)
        .background(t.sunken, in: RoundedRectangle(cornerRadius: Metric.radiusMD))
        .clipShape(RoundedRectangle(cornerRadius: Metric.radiusMD))
        .overlay(RoundedRectangle(cornerRadius: Metric.radiusMD).strokeBorder(t.border, lineWidth: Line.hairline))
    }
}

struct FocusPage: View {
    @State private var size = "Medium"

    var body: some View {
        GalleryPageBody(page: .focus) {
            GalleryExample(title: "Focus ring",
                           detail: "Press Tab to move keyboard focus between these buttons. A button takes it only with Keyboard navigation on in System Settings, Keyboard; a pointer press draws no ring. The ring sits just outside the control's shape, in the focus colour, or in the body text where it lies on a tint.",
                           usage: [.do("Apply it to the Button itself, or the one focusable view a control is built on: that is also how the control takes part in a dialog.")],
                           code: ".focusRing(cornerRadius:)") {
                HStack(spacing: Space.s3) {
                    TextButton(title: "First", kind: .outline) {}
                    TextButton(title: "Second", kind: .outline) {}
                    IconButton(icon: "gear", help: "Third") {}
                }
            }
            GalleryExample(title: "One Tab stop",
                           detail: "A set of choices takes focus as a whole, its ring around all of it, and the arrow keys move the choice. Its choices are no Tab stops of their own.",
                           usage: [.do("Give each choice choiceFocus, not focusRing, so the set stays one Tab stop.")],
                           code: ".oneTabStop(_:selection:arrows:cornerRadius:choose:)\n.choiceFocus(cornerRadius:)") {
                Segmented(options: FormsPage.sizes, selection: $size)
            }
        }
    }
}
