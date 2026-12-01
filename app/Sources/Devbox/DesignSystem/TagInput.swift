import AppKit
import SwiftUI

/// Edits a list of short words (tags) bound to it: a box on the shared
/// field look holding the tags entered so far as chips (Tag's neutral
/// look), each with a small remove button (its focus ring in the body
/// text, `focusOnTint`, as it lies on the chip), then a text field. The chips
/// wrap onto further lines and the box grows; it is never less than
/// `Control.md` tall. Return or a comma adds what was typed as a tag,
/// trimmed; an empty entry or one already there adds nothing and clears
/// the field. Backspace in the empty field removes the last tag. Return
/// adds a tag ahead of a default button in the window (which it would
/// otherwise press), while there is something typed; with nothing typed
/// it goes on to that button.
///
/// `validate` may refuse an entry: it returns why (nil accepts it). A
/// refused entry stays in the field, unadded, and the reason is put in
/// `error`, for the caller to hand to the enclosing Field, whose error line
/// shows it (and whose error makes this box's outline danger's); the next
/// edit clears it. This atom draws no error of its own.
///
/// The placeholder shows in the faint text while there are no tags and
/// nothing is typed. A press on the box's free room puts the keys in the
/// field. Disabled through the environment: dimmed to `Opacity.disabled`,
/// its tags and words shown as they are, no field and no remove buttons;
/// under an open dialog the same, undimmed. VoiceOver names the field by
/// its Field or FormRow, else by its placeholder; it hears each tag, and
/// each remove button as "Remove <tag>".
struct TagInput: View {
    /// The narrowest the field is beside the last chip; with less room
    /// left on the line it starts a new one.
    static let fieldMinWidth: CGFloat = 80

    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dialogInert) private var inert
    @Environment(\.fieldInvalid) private var fieldInvalid
    @Binding var tags: [String]
    var placeholder: String
    var validate: ((String) -> String?)?
    @Binding var error: String?
    @State private var text = ""
    /// The field's text as this atom last set it, so that change is not
    /// taken for the person's edit (which clears the error).
    @State private var ownEdit: String?
    @State private var returnKey = ReturnKeyTap()
    @State private var window: NSWindow?
    @FocusState private var focused: Bool

    init(tags: Binding<[String]>, placeholder: String = "", validate: ((String) -> String?)? = nil,
         error: Binding<String?> = .constant(nil)) {
        _tags = tags
        self.placeholder = placeholder
        self.validate = validate
        _error = error
    }

    var body: some View {
        let live = isEnabled && !inert
        TagFlow(spacing: Space.s1, lineSpacing: Space.s1, lastMinWidth: Self.fieldMinWidth) {
            ForEach(tags, id: \.self) { tag in
                chip(tag, live: live)
            }
            field(live: live)
        }
        .padding(.horizontal, Space.s3)
        .padding(.vertical, Space.s2)
        .frame(maxWidth: .infinity, minHeight: Control.md, alignment: .leading)
        .background { FieldBox(focused: focused, invalid: fieldInvalid) }
        .contentShape(Rectangle())
        .onTapGesture { if live { focused = true } }
        .opacity(isEnabled ? 1 : Opacity.disabled)
        .background(WindowSpy { window = $0 })
        .accessibilityElement(children: .contain)
        .onChange(of: focused) { _, _ in syncReturnKey(live: live) }
        .onChange(of: live) { _, now in syncReturnKey(live: now) }
        .onDisappear { returnKey.stop() }
    }

    /// The Return tap only while the field holds the keys and takes input
    /// (not disabled, not under an open dialog).
    private func syncReturnKey(live: Bool) {
        if live && focused {
            returnKey.start(in: window) { submitFromKey() }
        } else {
            returnKey.stop()
        }
    }

    private func chip(_ tag: String, live: Bool) -> some View {
        Tag {
            Text(tag).lineLimit(1)
            // The remove button's room, so the chip's words stay one element.
            Color.clear.frame(width: Metric.iconSM, height: Metric.iconSM)
        }
        .overlay(alignment: .trailing) {
            Group {
                if live {
                    IconButton(icon: "x", size: Metric.iconSM, iconSize: Metric.iconXS, help: "Remove \(tag)") {
                        tags.removeAll { $0 == tag }
                    }
                    // Its ring lies half on the chip, half on the field.
                    .environment(\.focusOnTint, true)
                } else {
                    // A disabled button would dim a second time: its mark only.
                    IconView(name: "x", size: Metric.iconXS)
                        .frame(width: Metric.iconSM, height: Metric.iconSM)
                        .foregroundStyle(t.textMuted)
                }
            }
            .padding(.trailing, Space.s2)
        }
    }

    @ViewBuilder private func field(live: Bool) -> some View {
        let font = Font.ui(TypeSize.md)
        Group {
            if live {
                TextField("", text: $text)
                    .textFieldStyle(.plain)
                    .autocorrectionDisabled()
                    .focused($focused)
                    .onSubmit { submit(text) }
                    .onKeyPress(phases: .down) { press in
                        // Backspace: SwiftUI's .delete is U+0008, the key
                        // sends U+007F.
                        guard press.key == .delete || press.characters == "\u{7f}",
                              text.isEmpty, !tags.isEmpty else { return .ignored }
                        tags.removeLast()
                        return .handled
                    }
                    .onChange(of: text) { _, now in typed(now) }
            } else {
                Text(text).lineLimit(1).truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityValue(text)
            }
        }
        .font(font)
        .foregroundStyle(t.text)
        .fieldPlaceholder(placeholder, shown: tags.isEmpty && text.isEmpty, font: font)
        .fieldAccessibility(fallback: placeholder)
        .dialogFocusable($focused, canTakeFocus: isEnabled)
    }

    /// The field's text changed: a comma adds what is before it; any other
    /// edit by the person clears a refusal.
    private func typed(_ now: String) {
        if now == ownEdit { ownEdit = nil; return }
        guard now.contains(",") else {
            error = nil
            return
        }
        var parts = now.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
        let rest = parts.removeLast()
        var left = rest
        for part in parts where !add(part) {
            // Refused: it stays in the field, the rest dropped.
            left = part.trimmingCharacters(in: .whitespaces)
            break
        }
        setText(left)
    }

    /// Return in the field, by either route.
    private func submit(_ entry: String) {
        if add(entry) { setText("") }
    }

    /// Return ahead of the window's key equivalents: taken only while
    /// something is typed.
    private func submitFromKey() -> Bool {
        guard focused, !text.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        submit(text)
        return true
    }

    /// Adds `entry` as a tag, trimmed. True when the field may be cleared:
    /// it was added, or was empty or already there; false when `validate`
    /// refused it (its reason is then in `error`).
    private func add(_ entry: String) -> Bool {
        let tag = entry.trimmingCharacters(in: .whitespacesAndNewlines)
        if tag.isEmpty || tags.contains(tag) { return true }
        if let reason = validate?(tag) {
            error = reason
            return false
        }
        error = nil
        tags.append(tag)
        return true
    }

    private func setText(_ new: String) {
        guard new != text else { return }
        ownEdit = new
        text = new
    }
}

/// Return seen before the window's key equivalents (a default button
/// would take it first): a local key monitor, kept only while a TagInput's
/// field holds the keys, acting only on that field's window, with no
/// modifier held and no marked text (an input method's composition) in
/// the field; `handle` says whether it took the key.
@MainActor
private final class ReturnKeyTap {
    private var monitor: Any?

    func start(in window: NSWindow?, handle: @escaping @MainActor () -> Bool) {
        stop()
        guard let window else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak window] event in
            // Return, or the keypad's Enter, with no modifier.
            let isReturn = (event.keyCode == 36 || event.keyCode == 76)
                && event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty
            guard isReturn, let window, event.window === window else { return event }
            let taken = MainActor.assumeIsolated {
                guard let editor = window.firstResponder as? NSTextView, !editor.hasMarkedText() else { return false }
                return handle()
            }
            return taken ? nil : event
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}

/// Reports the window the view is in, and again when it moves to another.
private struct WindowSpy: NSViewRepresentable {
    var found: (NSWindow?) -> Void

    func makeNSView(context: Context) -> SpyView {
        let view = SpyView()
        view.found = found
        return view
    }

    func updateNSView(_ view: SpyView, context: Context) { view.found = found }

    final class SpyView: NSView {
        var found: ((NSWindow?) -> Void)?
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            let window = self.window
            DispatchQueue.main.async { [found] in found?(window) }
        }
    }
}

/// The tag box's lines: its subviews left to right at their own sizes,
/// `spacing` apart, onto a new line `lineSpacing` below when one would
/// pass the width, each line's views centred on it. The last (the field)
/// takes the rest of its line, or the whole of a new one when less than
/// `lastMinWidth` is left.
private struct TagFlow: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat
    var lastMinWidth: CGFloat

    private struct Place {
        var index: Int
        var x: CGFloat
        var y: CGFloat
        var size: CGSize
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let (places, size) = arrange(width: proposal.width, subviews)
        _ = places
        return size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (places, _) = arrange(width: bounds.width, subviews)
        for p in places {
            subviews[p.index].place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), anchor: .topLeading,
                                    proposal: ProposedViewSize(p.size))
        }
    }

    private func arrange(width proposed: CGFloat?, _ subviews: Subviews) -> ([Place], CGSize) {
        let width = proposed ?? .infinity
        var lines: [[Place]] = [[]]
        var x: CGFloat = 0
        var widest: CGFloat = 0
        for i in subviews.indices {
            let last = i == subviews.count - 1
            var size: CGSize
            if last {
                let room = width - x
                if x > 0, room < lastMinWidth {
                    lines.append([])
                    x = 0
                }
                let w = width.isFinite ? max(lastMinWidth, width - x) : lastMinWidth
                size = subviews[i].sizeThatFits(ProposedViewSize(width: w, height: nil))
                size.width = w
            } else {
                size = subviews[i].sizeThatFits(.unspecified)
                if x > 0, x + size.width > width {
                    lines.append([])
                    x = 0
                }
            }
            lines[lines.count - 1].append(Place(index: i, x: x, y: 0, size: size))
            x += size.width + spacing
            widest = max(widest, x - spacing)
        }
        var places: [Place] = []
        var y: CGFloat = 0
        for line in lines where !line.isEmpty {
            let height = line.map(\.size.height).max() ?? 0
            for var p in line {
                p.y = y + (height - p.size.height) / 2
                places.append(p)
            }
            y += height + lineSpacing
        }
        let height = max(0, y - lineSpacing)
        return (places, CGSize(width: proposed ?? widest, height: height))
    }
}
