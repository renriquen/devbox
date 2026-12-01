import SwiftUI

/// A vertical scroll area whose bar never moves its content. It keeps a
/// gutter `Metric.scrollbarWidth` wide at its trailing edge, whether the
/// content overflows or not, and the content lays out in the rest, so its
/// width never changes and the bar never covers it. The thumb is its own,
/// drawn in that gutter while the content is taller than the area: in the
/// strong border at rest, quiet, as there it only shows where the view is;
/// in fieldLine, a mark at 3 to 1 on every plain ground, while the pointer
/// is over the gutter or the thumb is dragged. Put it on a plain ground
/// (bg, surface, raised, sunken). The scrolling itself is a SwiftUI ScrollView's
/// (wheel, trackpad, keys, VoiceOver, rubber-banding), its own bar never
/// shown: a system bar takes its width from the content, one layout pass
/// after the content, and shifts it sideways. The ScrollView spans the
/// whole area, gutter included, so the wheel over the gutter scrolls it
/// too: its content is inset by the gutter's width, the thumb is drawn
/// over that empty strip and takes no events, and the gutter's presses,
/// drags and hover are read on the ScrollView itself (ScrollBar).
///
/// Vertical only for now; a horizontal one comes with the first thing that
/// needs it.
///
/// With `followsEnd` it keeps to its end as its content grows (a log): it
/// starts there, and when the content gets taller while it is at its end,
/// it goes to the new end; scrolled up, it stays where it is.
///
/// With `reveal`, the view in its content of that id (`.id(_:)` with a
/// ScrollID) is scrolled into view each time `reveal` changes to it (a
/// list's selection moved by the keys: SelectList).
struct ScrollArea<Content: View>: View {
    var followsEnd = false
    var reveal: ScrollID?
    @ViewBuilder var content: Content
    @State private var position = ScrollPosition()
    /// The scroll geometry, read only by the scroll bar, so a scroll
    /// redraws the bar and not the content.
    @State private var model = ScrollModel()

    var body: some View {
        ScrollView(.vertical) {
            content.padding(.trailing, Metric.scrollbarWidth)
        }
        .scrollIndicators(.never)
        .scrollPosition($position)
        .defaultScrollAnchor(followsEnd ? .bottom : nil, for: .initialOffset)
        .onScrollGeometryChange(for: ScrollReading.self) { ScrollReading($0) } action: { [model] old, new in
            model.reading = new
            // At the end before it grew (within half a point): to the new end.
            if followsEnd, new.content > old.content, old.offset >= old.maxOffset - 0.5 {
                position.scrollTo(edge: .bottom)
            }
        }
        .onChange(of: reveal) { _, id in
            if let id { position.scrollTo(id: id) }
        }
        .modifier(ScrollBar(model: model, position: $position))
    }
}

/// A view's id inside a ScrollArea, for `reveal`: any value that tells
/// the views apart (a list's row value). Only compared and hashed, so it
/// can be handed to the scroll position from any value.
nonisolated struct ScrollID: Hashable, @unchecked Sendable {
    let value: AnyHashable
    init(_ value: some Hashable) { self.value = AnyHashable(value) }
}

/// The offset and the two heights the gutter draws from, the content's
/// insets counted in: the offset runs from 0 at the top to `maxOffset`.
nonisolated private struct ScrollReading: Equatable {
    var offset: CGFloat = 0
    var insetTop: CGFloat = 0
    var content: CGFloat = 0
    var viewport: CGFloat = 0

    init() {}

    init(_ g: ScrollGeometry) {
        insetTop = g.contentInsets.top
        offset = g.contentOffset.y + g.contentInsets.top
        content = g.contentSize.height + g.contentInsets.top + g.contentInsets.bottom
        viewport = g.containerSize.height
    }

    var maxOffset: CGFloat { max(0, content - viewport) }
}

@Observable
private final class ScrollModel {
    var reading = ScrollReading()
}

/// The thumb's place in the gutter: its top, its length, and how far its
/// top can travel.
private struct ThumbSpan {
    var y: CGFloat
    var length: CGFloat
    var travel: CGFloat

    /// None while the content fits. The track is the gutter less
    /// `Metric.scrollbarThumbInset` at each end, so the thumb never touches
    /// the area's top or bottom. The length is the viewport's share of the
    /// track (track times viewport over the content's height), at least
    /// `Metric.scrollbarMinThumb`; the top follows the offset, held inside
    /// the track while the content rubber-bands past either end.
    init?(_ r: ScrollReading) {
        guard r.maxOffset > 0.5, r.viewport > 0 else { return nil }
        let inset = Metric.scrollbarThumbInset
        let track = max(0, r.viewport - 2 * inset)
        length = min(track, max(Metric.scrollbarMinThumb, track * r.viewport / r.content))
        travel = track - length
        y = inset + travel * min(1, max(0, r.offset / r.maxOffset))
    }
}

/// The scroll bar, on the ScrollView: the thumb drawn in the gutter's
/// strip, and the gutter's presses, drags and hover. The thumb takes no
/// events, so the wheel over the strip reaches the ScrollView under it;
/// the presses are read on the ScrollView, alongside its content's own,
/// and only those that start in the strip act. A drag on the thumb
/// scrolls in proportion, the grab point staying under the pointer; a
/// press above or below it (the track's end insets included) scrolls a
/// viewport's height that way. Decoration to VoiceOver, which scrolls the
/// ScrollView itself.
private struct ScrollBar: ViewModifier {
    @Environment(\.theme) private var t
    var model: ScrollModel
    @Binding var position: ScrollPosition
    /// The area's width: the gutter is its trailing `Metric.scrollbarWidth`.
    @State private var width: CGFloat = 0
    @State private var hover = false
    /// The press in progress: a drag of the thumb from the offset it
    /// started at, or a page. Gesture state, so a cancelled press cannot
    /// leave it set.
    @GestureState private var press: Press?

    private enum Press: Equatable {
        case thumb(from: CGFloat)
        case page
    }

    func body(content: Content) -> some View {
        let span = ThumbSpan(model.reading)
        let dragging = if case .thumb = press { true } else { false }
        content
            .overlay(alignment: .topTrailing) {
                if let span {
                    Capsule()
                        .fill(hover || dragging ? t.fieldLine : t.borderStrong)
                        .frame(width: Metric.scrollbarWidth - 2 * Metric.scrollbarThumbInset, height: span.length)
                        .padding(.trailing, Metric.scrollbarThumbInset)
                        .offset(y: span.y)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .onContinuousHover { phase in
                if case .active(let p) = phase { hover = inGutter(p.x) } else { hover = false }
            }
            .simultaneousGesture(DragGesture(minimumDistance: 0).updating($press) { value, press, _ in
                // The model, not this body's copy: the latest geometry.
                let r = model.reading
                guard let span = ThumbSpan(r) else { return }
                if press == nil {
                    guard inGutter(value.startLocation.x) else { return }
                    let y = value.startLocation.y
                    if y < span.y {
                        press = .page
                        scroll(to: r.offset - r.viewport, r)
                    } else if y > span.y + span.length {
                        press = .page
                        scroll(to: r.offset + r.viewport, r)
                    } else {
                        press = .thumb(from: r.offset)
                    }
                }
                if case .thumb(let from) = press, span.travel > 0 {
                    scroll(to: from + value.translation.height * r.maxOffset / span.travel, r)
                }
            })
    }

    private func inGutter(_ x: CGFloat) -> Bool {
        x >= width - Metric.scrollbarWidth && x <= width
    }

    private func scroll(to offset: CGFloat, _ r: ScrollReading) {
        position.scrollTo(y: min(r.maxOffset, max(0, offset)) - r.insetTop)
    }
}
