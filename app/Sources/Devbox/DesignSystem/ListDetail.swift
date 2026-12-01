import SwiftUI

// A list beside the detail of its chosen row: the list (SelectList), its
// rows (two-line OptionRows), and the layout that puts them side by side
// (ListDetail).

/// The spacing of a list beside its detail.
enum ListMetric {
    /// The list's width.
    static let width: CGFloat = 240
    /// A two-line row's height (OptionRow with a detail), every row the
    /// same.
    static let row: CGFloat = 52
    /// Between the list and the detail, as between two sections at a
    /// screen's top.
    static let gutter: CGFloat = SectionMetric.between
}

/// Picks one of a list of things to show beside it (ListDetail): a column
/// of two-line OptionRows, each a title and a line under it (an optional
/// status mark, then the detail), with an optional leading icon and a
/// trailing note. A press on a row picks it; the picked row is on the
/// accent's tint with its title in the medium weight, so it is told by
/// more than colour. A row may be `disabled`: dimmed, taking no press,
/// passed over by the keys. The list scrolls (ScrollArea) when it is
/// longer than the room it is given, and keeps the picked row in view.
///
/// The whole list is one Tab stop (`oneTabStop`), its focus ring around
/// it; Up and Down move the pick. Disabled through the environment: dimmed
/// to `Opacity.disabled`, no press, no keys. VoiceOver hears a group named
/// `label`, each row a button with its title and line, selected when
/// picked. Nothing picked (`selection` nil) is allowed: the first key
/// picks the first row.
struct SelectList<Value: Hashable>: View {
    /// One row.
    struct Item: Identifiable {
        var value: Value
        var title: String
        var detail: String?
        var icon: String?
        var status: StatusMark.Kind?
        /// Small words at the row's trailing end.
        var note: String?
        var disabled = false
        var id: Value { value }
    }

    var items: [Item]
    @Binding var selection: Value?
    /// The list's name to VoiceOver.
    var label: String

    var body: some View {
        ScrollArea(reveal: selection.map { ScrollID($0) }) {
            VStack(spacing: Space.s0) {
                ForEach(items) { item in
                    OptionRow(icon: item.icon, label: item.title, note: item.note, detail: item.detail ?? "",
                              status: item.status, selected: item.value == selection) {
                        selection = item.value
                    }
                    .disabled(item.disabled)
                    .id(ScrollID(item.value))
                }
            }
            .padding(.vertical, Space.s0)
        }
        .oneTabStop(items.filter { !$0.disabled }.map(\.value), selection: selection, arrows: .vertical,
                    cornerRadius: Metric.radiusMD) { selection = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

/// A list at the leading side, `ListMetric.width` wide, and the detail of
/// its picked row filling the rest, `ListMetric.gutter` past a hairline at
/// the list's edge; each takes the whole height it is given and scrolls on
/// its own (the list is a SelectList; the detail scrolls if it needs to).
/// With nothing picked the detail's place shows `empty` (an EmptyState
/// that says what to pick).
struct ListDetail<Value: Hashable, List: View, Detail: View, Empty: View>: View {
    var selection: Value?
    @ViewBuilder var list: List
    @ViewBuilder var detail: (Value) -> Detail
    @ViewBuilder var empty: Empty

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            list
                .frame(width: ListMetric.width)
                .frame(maxHeight: .infinity, alignment: .top)
            Hairline(vertical: true)
            Group {
                if let selection { detail(selection) } else { empty }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.leading, ListMetric.gutter)
        }
    }
}
