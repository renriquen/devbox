import AppKit
import SwiftUI

// What shows over the content without taking the window: a notice that
// floats over a region (FloatingNotice, `floatingNotice`) and a popover
// in the system's own window with our look (PopoverCard, `popoverCard`).
// The dialog (Dialog.swift) is the one that takes the window; Layer sets
// the order.

// MARK: floating notice

/// A notice over a region's content, for something that needs an answer
/// or can be undone: the tone's icon in its mark colour, a one-line title
/// (cut at its end) in the body text's medium weight, an optional message
/// under it that wraps in the muted text, then the actions (TextButtons:
/// Allow and Block, or Undo) and an optional dismiss button at the
/// trailing end. On the raised ground, a plain one, so the buttons sit on
/// it as they do anywhere (no plate under them), with the outline as its
/// edge, `Metric.radiusXL` round, lifted by `Elevation.card`.
///
/// Where Notice is inline, in the flow and tinted, this is over the
/// content, lifted by its shadow; both take their tone from NoticeTone,
/// whose icon says it, so it is not told by colour alone. Present it with
/// `floatingNotice(isPresented:edge:content:)`.
///
/// VoiceOver hears the icon, title and message as one element that starts
/// with the tone in a word, then each action and the dismiss button; the
/// title is announced when it appears.
struct FloatingNotice<Actions: View>: View {
    @Environment(\.theme) private var t
    var tone: NoticeTone
    var title: String
    var message: String?
    /// Shows a dismiss button that calls it.
    var onDismiss: (() -> Void)?
    @ViewBuilder var actions: Actions

    var body: some View {
        let halfCap = NSFont.systemFont(ofSize: TypeSize.md).capHeight / 2
        HStack(spacing: Space.s4) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
                IconView(name: tone.icon, size: Metric.iconMD)
                    .foregroundStyle(tone.mark(t))
                    // The icon's middle on the middle of the title's capitals.
                    .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + halfCap }
                VStack(alignment: .leading, spacing: Space.s0) {
                    Text(title)
                        .font(.ui(TypeSize.md, .medium)).foregroundStyle(t.text)
                        .lineLimit(1).truncationMode(.tail)
                    if let message, !message.isEmpty {
                        Text(message)
                            .font(.ui(TypeSize.sm)).foregroundStyle(t.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(tone.spoken(title: title, message: message))
            if Actions.self != EmptyView.self {
                HStack(spacing: Space.s2) { actions }
            }
            if let onDismiss {
                IconButton(icon: "x", help: "Dismiss", action: onDismiss)
            }
        }
        .padding(.leading, Space.s5)
        .padding(.trailing, onDismiss == nil ? Space.s5 : Space.s3)
        .padding(.vertical, Space.s4)
        .background(t.raised, in: RoundedRectangle(cornerRadius: Metric.radiusXL))
        .overlay(RoundedRectangle(cornerRadius: Metric.radiusXL).strokeBorder(t.outline, lineWidth: Line.hairline))
        .elevation(.card)
        .accessibilityElement(children: .contain)
        .onAppear { AccessibilityNotification.Announcement(title).post() }
    }
}

extension FloatingNotice where Actions == EmptyView {
    init(tone: NoticeTone, title: String, message: String? = nil, onDismiss: (() -> Void)? = nil) {
        self.init(tone: tone, title: title, message: message, onDismiss: onDismiss) { EmptyView() }
    }
}

extension View {
    /// Shows `notice` (a FloatingNotice) over this view while
    /// `isPresented`, at its top or bottom `edge`, centred, `Space.s6` in
    /// from the edge and at most `Metric.noticeW` wide. It comes and goes
    /// at `Motion.medium`, sliding from its edge, and at once under Reduce
    /// Motion. Only the notice takes presses: a press beside it reaches the
    /// view under it. It is not modal: no scrim, and Esc does nothing to
    /// it. Under an open dialog it is inert with the rest of the view
    /// (apply it inside the dialog's presenter: Layer). The notice's own
    /// buttons close it by setting `isPresented`.
    func floatingNotice<Notice: View>(isPresented: Binding<Bool>, edge: VerticalEdge = .bottom,
                                      @ViewBuilder notice: @escaping () -> Notice) -> some View {
        modifier(FloatingNoticePresenter(isPresented: isPresented, edge: edge, notice: notice))
    }
}

private struct FloatingNoticePresenter<Notice: View>: ViewModifier {
    @ReducedMotion private var reduceMotion
    @Environment(\.dialogInert) private var inert
    @Binding var isPresented: Bool
    var edge: VerticalEdge
    var notice: () -> Notice

    func body(content: Content) -> some View {
        content.overlay(alignment: edge == .top ? .top : .bottom) {
            ZStack {
                if isPresented {
                    notice()
                        .frame(maxWidth: Metric.noticeW)
                        .padding(Space.s6)
                        .transition(.move(edge: edge == .top ? .top : .bottom).combined(with: .opacity))
                }
            }
            .zIndex(Layer.floatingNotice.z)
            // Inert by its own means too, as the native controls are.
            .allowsHitTesting(!inert)
            .animation(Motion.animation(Motion.medium, reduced: reduceMotion), value: isPresented)
        }
    }
}

// MARK: popover

/// A popover's card: its content in a column `Space.s5` apart, `Space.s6`
/// in, `width` wide (`Metric.popoverW` by default), on the raised ground,
/// which is also the popover's own background, its arrow included. Present
/// it with `popoverCard(isPresented:arrowEdge:width:content:)`, which
/// every popover in the app goes through.
struct PopoverCard<Content: View>: View {
    @Environment(\.theme) private var t
    var width: CGFloat = Metric.popoverW
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s5) { content }
            .padding(Space.s6)
            .frame(width: width, alignment: .leading)
            .background(t.raised)
            .presentationBackground(t.raised)
    }
}

extension View {
    /// Shows `content` in a PopoverCard, in macOS's own popover anchored to
    /// this view, its arrow on `arrowEdge`, while `isPresented`. It closes
    /// the system's way, on Esc and on a press outside it. The popover is a
    /// window of its own: the theme, the window's tint and the flavor's
    /// light or dark are given to it here, and it is no part of any dialog
    /// (its controls are live and take focus in it). Opened from inside a
    /// dialog's card, it holds the dialog's Esc and scrim while it shows,
    /// so they close the popover only. When this view goes inert under a
    /// dialog that opens, it closes.
    func popoverCard<Content: View>(isPresented: Binding<Bool>, arrowEdge: Edge = .bottom,
                                    width: CGFloat = Metric.popoverW,
                                    @ViewBuilder content: @escaping () -> Content) -> some View {
        modifier(PopoverPresenter(isPresented: isPresented, arrowEdge: arrowEdge, width: width, card: content))
    }
}

private struct PopoverPresenter<Card: View>: ViewModifier {
    @Environment(\.theme) private var t
    @Environment(\.dialogInert) private var inert
    @Binding var isPresented: Bool
    var arrowEdge: Edge
    var width: CGFloat
    var card: () -> Card

    func body(content: Content) -> some View {
        content
            .popover(isPresented: $isPresented, arrowEdge: arrowEdge) {
                PopoverCard(width: width) { card() }
                    .environment(\.theme, t)
                    // Its own window: none of the dialog's state reaches in.
                    .environment(\.dialogInert, false)
                    .environment(\.dialogFocus, nil)
                    .environment(\.inDialogCard, false)
                    .environment(\.dialogHandlesCancel, false)
                    .tint(t.focusLine)
                    .preferredColorScheme(t.flavorChoice.isLight ? .light : .dark)
            }
            .onChange(of: inert) { _, now in
                if now { isPresented = false }
            }
            // Read by a dialog whose card holds this view, as a dialog
            // inside it would be.
            .preference(key: DialogOpen.self, value: isPresented)
    }
}
