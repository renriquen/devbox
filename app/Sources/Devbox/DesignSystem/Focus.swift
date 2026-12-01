import AppKit
import SwiftUI

// Keyboard focus, drawn by the design system: one ring for every control
// a person operates, the same everywhere but for its ink on a tint.

extension EnvironmentValues {
    /// The controls here sit on a tint (a Notice's fill, a row's hover,
    /// press or selected ground, a tag): their focus ring is drawn in the
    /// body text, which reads on every tint, where the focusLine would not.
    @Entry var focusOnTint = false
}

extension View {
    /// Shows keyboard focus on this control: a ring `Line.ring` wide in
    /// the theme's focusLine (the body text where `focusOnTint` is set),
    /// `Space.s0` outside the control's shape (a rounded rectangle of
    /// `cornerRadius`; the ring's corners follow it),
    /// shown only while the control holds keyboard focus. A pointer press
    /// never gives a button focus, so a click draws no ring. The ring is an
    /// overlay, outside layout, so focusing moves nothing; the system's own
    /// focus effect is turned off here, so there is never a second one.
    /// Apply it to the Button itself (or the one focusable view a control
    /// is built on). It is also how the control takes part in a dialog
    /// (`dialog(isPresented:card:)`): inert behind one, given focus back
    /// after it.
    func focusRing(cornerRadius: CGFloat) -> some View {
        modifier(FocusRing(cornerRadius: cornerRadius))
    }
}

private struct FocusRing: ViewModifier {
    @Environment(\.theme) private var t
    @Environment(\.focusOnTint) private var onTint
    var cornerRadius: CGFloat
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        let outset = Space.s0 + Line.ring
        content
            .focusEffectDisabled()
            .focused($focused)
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius + outset)
                    .strokeBorder(onTint ? t.text : t.focusLine, lineWidth: Line.ring)
                    .padding(-outset)
                    .opacity(focused ? 1 : 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            // A button takes keyboard focus only while keyboard navigation
            // is on (System Settings, Keyboard); asking one to take it
            // otherwise lets SwiftUI hand focus to some other view.
            .dialogFocusable($focused, canTakeFocus: NSApplication.shared.isFullKeyboardAccessEnabled)
    }
}

// MARK: one Tab stop for a set of choices

/// Which arrow keys move a set's choice: Left and Right, Up and Down, or
/// all four (a grid, read in order: Left and Up go back, Right and Down on).
enum ChoiceArrows {
    case horizontal, vertical, both

    var keys: Set<KeyEquivalent> {
        switch self {
        case .horizontal: [.leftArrow, .rightArrow]
        case .vertical: [.upArrow, .downArrow]
        case .both: [.leftArrow, .rightArrow, .upArrow, .downArrow]
        }
    }
}

extension EnvironmentValues {
    /// Inside a set that is one Tab stop (`oneTabStop`): a choice is not
    /// a Tab stop of its own and draws no ring (`choiceFocus`).
    @Entry var inOneTabStop = false
}

extension View {
    /// Makes a set of choices (a TabBar's tabs, a SelectList's rows, a
    /// TileGroup's tiles) one Tab stop: the set takes keyboard focus as a
    /// whole, its ring (`focusRing`) around the whole of it, and `arrows`
    /// move the choice to the one before or after it in `values` (the
    /// choices that can be picked now, in order), stopping at either end;
    /// `choose` is called with it. The choices inside are not Tab stops of
    /// their own (`choiceFocus`). As a button, the set takes focus only with
    /// Keyboard navigation on, and never from a pointer press. Disabled
    /// through the environment, or under an open dialog: no focus, no keys;
    /// the choices inside keep the look they had (the dialog disables the
    /// set below where they read it).
    func oneTabStop<Value: Hashable>(_ values: [Value], selection: Value?, arrows: ChoiceArrows,
                                     cornerRadius: CGFloat, choose: @escaping (Value) -> Void) -> some View {
        modifier(OneTabStop(values: values, selection: selection, arrows: arrows, cornerRadius: cornerRadius, choose: choose))
    }

    /// The focus of a control that stands alone or is one choice of a set
    /// that is one Tab stop: alone, `focusRing(cornerRadius:)`; inside a
    /// `oneTabStop` set, no Tab stop and no ring of its own (the set's).
    func choiceFocus(cornerRadius: CGFloat) -> some View {
        modifier(ChoiceFocus(cornerRadius: cornerRadius))
    }
}

private struct OneTabStop<Value: Hashable>: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dialogInert) private var inert
    var values: [Value]
    var selection: Value?
    var arrows: ChoiceArrows
    var cornerRadius: CGFloat
    var choose: (Value) -> Void

    func body(content: Content) -> some View {
        content
            .environment(\.inOneTabStop, true)
            // The enabled state read here: the dialog disables the set
            // below (focusRing), which would dim every choice a second time.
            .environment(\.isEnabled, isEnabled)
            // So inert by its own means, as the native controls are.
            .allowsHitTesting(!inert)
            .focusable(isEnabled && !inert && !values.isEmpty, interactions: .activate)
            .onKeyPress(keys: arrows.keys) { press in
                guard isEnabled, !inert else { return .ignored }
                let back = press.key == .leftArrow || press.key == .upArrow
                guard let next = step(back: back) else { return .ignored }
                if next != selection { choose(next) }
                return .handled
            }
            .focusRing(cornerRadius: cornerRadius)
    }

    /// The choice before or after the current one; the first (or last)
    /// when none is current or the current one cannot be picked now.
    private func step(back: Bool) -> Value? {
        guard !values.isEmpty else { return nil }
        guard let selection, let i = values.firstIndex(of: selection) else {
            return back ? values.last : values.first
        }
        return values[back ? max(0, i - 1) : min(values.count - 1, i + 1)]
    }
}

private struct ChoiceFocus: ViewModifier {
    @Environment(\.inOneTabStop) private var inSet
    var cornerRadius: CGFloat

    func body(content: Content) -> some View {
        if inSet {
            content.focusable(false)
        } else {
            content.focusRing(cornerRadius: cornerRadius)
        }
    }
}
