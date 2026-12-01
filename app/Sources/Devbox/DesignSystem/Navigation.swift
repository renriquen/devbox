import SwiftUI

// Moving between the parts of a screen: its header (ScreenHeader) and the
// row of tabs under it (TabBar).

/// A row of tabs over a hairline that runs the width it is given, each tab
/// its title (an optional icon before it, an optional count after it in a
/// Tag), `Space.s8` apart. The open tab is told by more than colour: a bar
/// `Line.ring` thick in the accent's line sits on the hairline under it,
/// and its title is in the body text's medium weight (every title keeps
/// the medium weight's width, so a change of tab moves nothing). Under the
/// pointer a tab's title is in the soft text over a bar in the strong
/// border; pressed, in the body text. A tab may be `disabled`: dimmed,
/// taking no press, passed over by the keys. Disabled through the
/// environment: every tab so.
///
/// The row is one Tab stop (`oneTabStop`), its focus ring around the tabs;
/// Left and Right open the tab before or after. VoiceOver hears a tab bar
/// named `label`, each tab a button by its title (and count), selected
/// when open. For the plain grounds (bg, surface, raised).
struct TabBar<Value: Hashable>: View {
    /// One tab.
    struct Tab: Identifiable {
        var value: Value
        var title: String
        var icon: String?
        /// How many things it holds, shown after its title.
        var count: Int?
        var disabled = false
        var id: Value { value }
    }

    var tabs: [Tab]
    @Binding var selection: Value
    /// The bar's name to VoiceOver.
    var label = ""

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: Space.s8) {
                ForEach(tabs) { tab in
                    TabButton(tab: tab, selected: tab.value == selection) { selection = tab.value }
                        .disabled(tab.disabled)
                }
            }
            .oneTabStop(tabs.filter { !$0.disabled }.map(\.value), selection: selection, arrows: .horizontal,
                        cornerRadius: Metric.radiusMD) { selection = $0 }
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isTabBar)
            .accessibilityLabel(label)
            Spacer(minLength: 0)
        }
        .background(alignment: .bottom) { Hairline() }
    }
}

/// One tab of a TabBar: its look by state (TabStyle), its hover, and its
/// part in the bar's one Tab stop.
private struct TabButton<Value: Hashable>: View {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dialogInert) private var inert
    var tab: TabBar<Value>.Tab
    var selected: Bool
    var action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s2) {
                if let icon = tab.icon { IconView(name: icon, size: Metric.iconSM) }
                ZStack {
                    // The medium weight's width, kept whatever the weight.
                    Text(tab.title).font(.ui(TypeSize.md, .medium)).hidden().accessibilityHidden(true)
                    Text(tab.title).font(.ui(TypeSize.md, selected ? .medium : .regular))
                }
                .lineLimit(1)
                if let count = tab.count {
                    Tag(tone: selected ? .accent : .neutral) { Text("\(count)").monospacedDigit() }
                }
            }
        }
        .buttonStyle(TabStyle(selected: selected, hover: hover && isEnabled && !inert, theme: t))
        .choiceFocus(cornerRadius: Metric.radiusMD)
        .opacity(isEnabled ? 1 : Opacity.disabled)
        .onHover { hover = $0 }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A tab's words and the bar under them: the muted text and no bar at
/// rest; the soft text over the strong border's bar under the pointer; the
/// body text while pressed; the body text over the accent's line when open.
private struct TabStyle: ButtonStyle {
    var selected: Bool
    var hover: Bool
    var theme: Theme

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let ink = selected || pressed ? theme.text : hover ? theme.textSoft : theme.textMuted
        let bar = selected ? theme.accentLine : pressed || hover ? theme.borderStrong : Color.clear
        VStack(spacing: Space.s3) {
            configuration.label
                .foregroundStyle(ink)
                .frame(minHeight: Metric.tagH)
            Rectangle().fill(bar).frame(height: Line.ring)
        }
        .fixedSize()
        .contentShape(Rectangle())
    }
}

/// The head of a screen: its title (`TypeSize.xl`, semibold, one line cut
/// in its middle), an optional StatusLabel beside it, an optional line
/// under it in the monospace face (an address, a path) in the muted text,
/// and the screen's actions at the trailing end (one primary at most);
/// then, `Space.s6` under, its tabs (a TabBar) when it has any. Under it
/// goes the screen's content: a ScrollArea of sections held to
/// `SectionMetric.column`, leading. VoiceOver hears the title as a
/// header.
struct ScreenHeader<Actions: View, Tabs: View>: View {
    @Environment(\.theme) private var t
    var title: String
    var subtitle: String?
    var status: StatusLabel?
    @ViewBuilder var actions: Actions
    @ViewBuilder var tabs: Tabs

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Space.s6) {
                VStack(alignment: .leading, spacing: Space.s0) {
                    HStack(alignment: .firstTextBaseline, spacing: Space.s4) {
                        Text(title)
                            .font(.ui(TypeSize.xl, .semibold)).foregroundStyle(t.text)
                            .lineLimit(1).truncationMode(.middle)
                            .accessibilityAddTraits(.isHeader)
                        if let status { status.layoutPriority(-1) }
                    }
                    if let subtitle {
                        Text(subtitle)
                            .font(.mono(TypeSize.sm)).foregroundStyle(t.textMuted)
                            .lineLimit(1).truncationMode(.middle)
                    }
                }
                Spacer(minLength: Space.s3)
                HStack(spacing: Space.s3) { actions }
            }
            .frame(minHeight: Control.md)
            if Tabs.self != EmptyView.self {
                tabs.padding(.top, Space.s6)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension ScreenHeader where Tabs == EmptyView {
    init(title: String, subtitle: String? = nil, status: StatusLabel? = nil, @ViewBuilder actions: () -> Actions) {
        self.init(title: title, subtitle: subtitle, status: status, actions: actions, tabs: { EmptyView() })
    }
}
