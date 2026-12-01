import SwiftUI

// A dialog's behaviour, as one modifier applied near the window's root:
// the scrim, the card over it, what is under it made inert, Esc, and
// keyboard focus in and out. DialogFrame is the card's look.

extension View {
    /// Presents `card` (a DialogFrame) over this view while `isPresented`,
    /// centred on a scrim, inside the window. Apply it once, near the
    /// window's root. While it shows:
    ///
    /// - this view is inert: its controls cannot be pressed or take
    ///   keyboard focus, and it is hidden from VoiceOver; it looks as it
    ///   did, under the scrim (its controls are disabled below the point
    ///   where they read their look, so none dims a second time);
    /// - a press on the scrim closes the dialog, a press in the card does
    ///   not;
    /// - Esc closes it, whatever in the card has focus, a text field
    ///   included; a cancel button inside (`TextButton(key: .cancelAction)`)
    ///   leaves Esc to the dialog;
    /// - Return presses the card's default button, if it has one
    ///   (`TextButton(key: .defaultAction)`);
    /// - keyboard focus moves into the card, to the control marked
    ///   `dialogInitialFocus()`, else the first one that can take it (the
    ///   highest, then the leading); Tab stays inside, as no control under
    ///   the card can take focus; and when it closes, focus goes back to
    ///   the control that had it before;
    /// - VoiceOver treats the card as modal.
    ///
    /// A dialog may be presented from inside another's card (a confirm
    /// over a dialog's content): while it shows, the outer dialog leaves
    /// Esc and its scrim to it, so Esc closes the inner one only, and the
    /// controls of the outer card under it are its content (inert, and
    /// given focus back when it closes). A popover open from inside the
    /// card (`popoverCard`) is the same: Esc and a press outside close the
    /// popover only.
    ///
    /// It is the top layer (`Layer.dialog`): apply a floating notice's
    /// presenter inside it (closer to the content), so the notice is under
    /// the scrim and inert with the rest.
    ///
    /// Controls take part through `focusRing(cornerRadius:)` (and
    /// SearchField): a focusable view built otherwise stays in the Tab
    /// order under the dialog and takes no part in focus in and out.
    func dialog<Card: View>(isPresented: Binding<Bool>, @ViewBuilder card: @escaping () -> Card) -> some View {
        modifier(DialogPresenter(isPresented: isPresented, card: card))
    }

    /// Marks the control a dialog's keyboard focus starts on when it
    /// opens. Mark one per card; a SearchField with `focusOnAppear` counts
    /// as marked.
    func dialogInitialFocus() -> some View {
        environment(\.dialogInitialFocus, true)
            .preference(key: DialogFocusMarked.self, value: true)
    }
}

/// What draws over what in a window, bottom first: the content, a
/// floating notice over it, a dialog (its scrim and card) over both. The
/// one place the order is set: each presenter takes its layer's `z` as
/// its zIndex. A zIndex orders siblings only, so the presenters' nesting
/// must follow the same order (a floating notice's presenter inside a
/// dialog's). A popover is above all of them: it is the system's own
/// window.
enum Layer: Double {
    case content = 0
    case floatingNotice = 1
    case dialog = 2

    var z: Double { rawValue }
}

private struct DialogPresenter<Card: View>: ViewModifier {
    @Environment(\.theme) private var t
    @Binding var isPresented: Bool
    var card: () -> Card
    @State private var focus = DialogFocus()
    /// Whether a control in the card is marked to take focus first.
    @State private var marked = false
    /// Whether a dialog presented from inside the card shows now.
    @State private var nestedOpen = false

    func body(content: Content) -> some View {
        content
            // This dialog's content, even inside another dialog's card.
            .environment(\.inDialogCard, false)
            .environment(\.dialogInert, isPresented)
            .accessibilityHidden(isPresented)
            .allowsHitTesting(!isPresented)
            .overlay {
                if isPresented {
                    ZStack {
                        t.scrim
                            .ignoresSafeArea()
                            .contentShape(Rectangle())
                            .onPress { _ in if !nestedOpen { close() } }
                            .accessibilityHidden(true)
                        cardLayer
                        // Esc as the window's cancel key equivalent, which
                        // AppKit offers before the focused view's keys, so
                        // it works with focus anywhere in the card, or
                        // none. Not drawn, not a Tab stop, not seen by
                        // VoiceOver. Off while a dialog inside the card
                        // shows: two buttons on one key would leave which
                        // one fires to chance.
                        Button("", action: close)
                            .keyboardShortcut(.cancelAction)
                            .disabled(nestedOpen)
                            .frame(width: 0, height: 0)
                            .opacity(0)
                            .focusable(false)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                    .zIndex(Layer.dialog.z)
                }
            }
            .environment(\.dialogFocus, focus)
            .onChange(of: isPresented) { _, open in
                guard !open, let target = focus.contentFocus else { return }
                // Once the content is live again: a disabled control
                // cannot take focus.
                Task { focus.ask(target) }
            }
            .preference(key: DialogOpen.self, value: isPresented)
    }

    private var cardLayer: some View {
        let marked = $marked
        let nested = $nestedOpen
        return card()
            .environment(\.inDialogCard, true)
            .environment(\.dialogHandlesCancel, true)
            .onPreferenceChange(DialogFocusMarked.self) { marked.wrappedValue = $0 }
            .onPreferenceChange(DialogOpen.self) { nested.wrappedValue = $0 }
            .onAppear {
                // A marked control asks for focus itself; else the first
                // control that can take it, by its place in the card
                // (SwiftUI's resetFocus(in:) did not move focus into a
                // card that had just appeared).
                Task {
                    // After the card's first layout, when its controls
                    // have said where they are.
                    await Task.yield()
                    guard !marked.wrappedValue, let first = focus.firstInCard else { return }
                    focus.ask(first)
                }
            }
            // Esc a second way: a key that reaches the focused view (a
            // text field in the card) without passing the key
            // equivalents first.
            .onKeyPress(.escape) {
                if nestedOpen { return .ignored }
                close()
                return .handled
            }
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
    }

    private func close() { isPresented = false }
}

/// Where keyboard focus was before a dialog opened, and a request for a
/// control to take it: kept by the dialog modifier, read by its controls.
@Observable
final class DialogFocus {
    /// A control asked to take focus: its id, and a count, so the same
    /// control can be asked twice.
    struct Request: Equatable {
        var id: UUID
        var serial: Int
    }

    /// The control under the dialog (not in its card) that last took
    /// focus, nil once it lost focus while no dialog was open.
    var contentFocus: UUID?
    private(set) var request: Request?
    private var serial = 0
    /// The card's controls that can take focus now, by where they are.
    @ObservationIgnored var inCard: [UUID: CGRect] = [:]

    /// The card's first control that can take focus, in reading order:
    /// the highest, then the leading one.
    var firstInCard: UUID? {
        inCard.min { a, b in
            a.value.minY != b.value.minY ? a.value.minY < b.value.minY : a.value.minX < b.value.minX
        }?.key
    }

    func ask(_ id: UUID) {
        serial += 1
        request = Request(id: id, serial: serial)
    }
}

extension EnvironmentValues {
    /// Under an open dialog: controls take no presses and no focus.
    @Entry var dialogInert = false
    /// The nearest dialog's focus memory; nil outside any dialog modifier.
    @Entry var dialogFocus: DialogFocus? = nil
    /// Inside a dialog's card.
    @Entry var inDialogCard = false
    /// The control below takes focus when its dialog opens.
    @Entry var dialogInitialFocus = false
    /// Esc belongs to the dialog here, not to a cancel button.
    @Entry var dialogHandlesCancel = false
}

/// Whether a control in a card is marked to take focus first.
struct DialogFocusMarked: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// Whether a dialog below shows now: read by the dialog whose card holds
/// it, which then leaves Esc and its scrim to it.
struct DialogOpen: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

extension View {
    /// A control's part in a dialog, given its focus state: disabled
    /// while under an open dialog (applied here, below where the control
    /// reads `isEnabled` for its look, so it does not dim), remembered as
    /// the content's focus when it takes it, given focus back when the
    /// dialog closes, and given it when its dialog opens if marked
    /// (`dialogInitialFocus()`) and `canTakeFocus`.
    func dialogFocusable(_ focused: FocusState<Bool>.Binding, canTakeFocus: Bool) -> some View {
        modifier(DialogFocusable(focused: focused, canTakeFocus: canTakeFocus))
    }
}

private struct DialogFocusable: ViewModifier {
    @Environment(\.dialogInert) private var inert
    @Environment(\.dialogFocus) private var memory
    @Environment(\.inDialogCard) private var inCard
    @Environment(\.dialogInitialFocus) private var initial
    var focused: FocusState<Bool>.Binding
    var canTakeFocus: Bool
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .disabled(inert)
            .onChange(of: focused.wrappedValue) { _, now in
                guard let memory, !inCard else { return }
                if now {
                    memory.contentFocus = id
                } else if !inert, memory.contentFocus == id {
                    // Focus lost to a dialog opening is kept, to give back.
                    memory.contentFocus = nil
                }
            }
            .onChange(of: memory?.request) { _, request in
                if request?.id == id { focused.wrappedValue = true }
            }
            .onAppear {
                guard inCard, initial, canTakeFocus else { return }
                Task { focused.wrappedValue = true }
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                if inCard, canTakeFocus { memory?.inCard[id] = frame }
            }
            .onDisappear { memory?.inCard[id] = nil }
    }
}
