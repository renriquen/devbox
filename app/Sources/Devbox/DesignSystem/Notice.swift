import AppKit
import SwiftUI

/// An inline banner for a result or a warning, as wide as it is given: the
/// tone's icon, a one-line title (cut at its end) and an optional message
/// under it that wraps, then any actions and an optional dismiss button at
/// the trailing end. Rounded with `Metric.radiusLG`, no outline.
///
/// Each tone has its own icon, so the tone is never told by colour alone,
/// and its own fill; the icon and title are in the tone's words colour,
/// which the contract allows on that fill, and the message in the body
/// text. The actions are TextButtons, each set on the raised ground: their
/// words at rest (the soft text, the accent's or danger's) are contracted
/// on the plain grounds, not on a tone's fill. The dismiss button's icon is
/// in the tone's words colour. A focus ring here lies on the fill, so it is
/// drawn in the body text (`focusOnTint`).
///
/// VoiceOver hears the icon, title and message as one element that starts
/// with the tone in a word ("Warning: ..."), then each action and the
/// dismiss button.
///
/// Notice is inline, in the flow, tinted; a FloatingNotice is over the
/// content, lifted by its shadow, for what needs an answer or can be undone.
/// Both take their tone (NoticeTone) from one list.
struct Notice<Actions: View>: View {
    typealias Tone = NoticeTone

    @Environment(\.theme) private var t
    var tone: Tone
    var title: String
    var message: String?
    /// Shows a dismiss button that calls it.
    var onDismiss: (() -> Void)?
    @ViewBuilder var actions: Actions

    var body: some View {
        let halfCap = NSFont.systemFont(ofSize: TypeSize.md).capHeight / 2
        HStack(spacing: Space.s3) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
                IconView(name: tone.icon, size: Metric.iconMD)
                    .foregroundStyle(words)
                    // The icon's middle on the middle of the title's capitals.
                    .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + halfCap }
                VStack(alignment: .leading, spacing: Space.s0) {
                    Text(title)
                        .font(.ui(TypeSize.md, .medium))
                        .foregroundStyle(words)
                        .lineLimit(1).truncationMode(.tail)
                    if let message, !message.isEmpty {
                        Text(message)
                            .font(.ui(TypeSize.sm))
                            .foregroundStyle(t.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
            if Actions.self != EmptyView.self {
                HStack(spacing: Space.s2) {
                    Group(subviews: actions) { buttons in
                        ForEach(buttons) { button in
                            button.background(t.raised, in: RoundedRectangle(cornerRadius: Metric.radiusMD))
                        }
                    }
                }
            }
            if let onDismiss {
                IconButton(icon: "x", help: "Dismiss", tint: words, action: onDismiss)
            }
        }
        .environment(\.focusOnTint, true)
        .padding(.horizontal, Space.s5)
        .padding(.vertical, Space.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(fill, in: RoundedRectangle(cornerRadius: Metric.radiusLG))
        .accessibilityElement(children: .contain)
    }

    private var spoken: String { tone.spoken(title: title, message: message) }
    private var words: Color { tone.words(t) }
    private var fill: Color { tone.fill(t) }
}

extension Notice where Actions == EmptyView {
    init(tone: Tone, title: String, message: String? = nil, onDismiss: (() -> Void)? = nil) {
        self.init(tone: tone, title: title, message: message, onDismiss: onDismiss) { EmptyView() }
    }
}

/// A notice's tone (Notice, FloatingNotice): its icon, its word, and its
/// colours, each a role the contract sets where the notice draws it.
enum NoticeTone {
    case info, success, warning, danger

    var icon: String {
        switch self {
        case .info: "info"
        case .success: "success"
        case .warning: "warning"
        case .danger: "danger"
        }
    }

    /// The tone as VoiceOver says it first.
    var word: String {
        switch self {
        case .info: "Info"
        case .success: "Success"
        case .warning: "Warning"
        case .danger: "Error"
        }
    }

    /// What VoiceOver hears for a notice: "Warning: title. message".
    func spoken(title: String, message: String?) -> String {
        if let message, !message.isEmpty { return "\(word): \(title). \(message)" }
        return "\(word): \(title)"
    }

    /// Its words' colour: plain grounds and its own fill.
    func words(_ t: Theme) -> Color {
        switch self {
        case .info: t.infoText
        case .success: t.successText
        case .warning: t.warningText
        case .danger: t.dangerText
        }
    }

    /// Its tint, under an inline Notice.
    func fill(_ t: Theme) -> Color {
        switch self {
        case .info: t.infoFill
        case .success: t.successFill
        case .warning: t.warningFill
        case .danger: t.dangerFill
        }
    }

    /// Its icon's colour as a mark: bg, surface and raised.
    func mark(_ t: Theme) -> Color {
        switch self {
        case .info: t.info
        case .success: t.success
        case .warning: t.warning
        case .danger: t.danger
        }
    }
}
