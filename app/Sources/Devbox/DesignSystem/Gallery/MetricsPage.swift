import SwiftUI

/// The viewer's metrics page: every size token, drawn at its size.
struct MetricsPage: View {
    @Environment(\.theme) private var t

    var body: some View {
        GalleryPageBody(page: .metrics) {
            GalleryExample(title: "Spacing",
                           detail: "Every padding, gap and spacer is one of these steps, so views side by side keep one rhythm.",
                           code: "Space.s0 ... Space.s9") {
                VStack(alignment: .leading, spacing: Space.s3) {
                    ForEach(GalleryTables.space, id: \.name) { m in GalleryMeasure(name: m.name, value: m.value) }
                }
            }
            GalleryExample(title: "Control heights",
                           detail: "Every control (a button, a field, a picker row) is one of these tall, so controls in one row line up.",
                           code: "Control.xs, .sm, .md, .lg") {
                HStack(alignment: .bottom, spacing: Space.s6) {
                    ForEach(GalleryTables.controls, id: \.name) { m in
                        VStack(alignment: .leading, spacing: Space.s2) {
                            RoundedRectangle(cornerRadius: Metric.radiusMD).fill(t.sunken)
                                .overlay(RoundedRectangle(cornerRadius: Metric.radiusMD).strokeBorder(t.fieldLine, lineWidth: Line.hairline))
                                .frame(width: 96, height: m.value)
                            GalleryVariant("\(m.name) \(GalleryTables.number(m.value))")
                        }
                    }
                }
            }
            GalleryExample(title: "Strokes",
                           detail: "A border or rule, and the ring that marks the picked or focused one of a set.",
                           code: "Line.hairline, Line.ring") {
                HStack(alignment: .bottom, spacing: Space.s6) {
                    ForEach(GalleryTables.lines, id: \.name) { m in
                        VStack(alignment: .leading, spacing: Space.s2) {
                            Rectangle().fill(t.text).frame(width: 120, height: m.value)
                            GalleryVariant("\(m.name) \(GalleryTables.number(m.value))")
                        }
                    }
                }
            }
            GalleryExample(title: "Radii",
                           detail: "The corner sizes, from a tag's to a dialog's.",
                           code: "Metric.radiusXS, .radiusSM, .radiusMD, .radiusLG, .radiusXL") {
                HStack(alignment: .top, spacing: Space.s6) {
                    ForEach(GalleryTables.radii, id: \.name) { m in
                        VStack(alignment: .leading, spacing: Space.s2) {
                            RoundedRectangle(cornerRadius: m.value)
                                .fill(t.accentFill)
                                .overlay(RoundedRectangle(cornerRadius: m.value).strokeBorder(t.accentLine, lineWidth: Line.hairline))
                                .frame(width: 64, height: 40)
                            GalleryVariant("\(m.name) \(GalleryTables.number(m.value))")
                        }
                    }
                }
            }
            GalleryExample(title: "Disabled opacity",
                           detail: "A control that cannot be used now is drawn whole at this opacity, beside it at full. Two primary buttons here only to set the two states side by side; a screen has one.",
                           code: "Opacity.disabled") {
                HStack(spacing: Space.s3) {
                    TextButton(title: "Full", kind: .primary) {}
                    TextButton(title: "Disabled", kind: .primary) {}.disabled(true)
                    GalleryVariant("disabled \(Opacity.disabled)")
                }
            }
            GalleryExample(title: "Elevation",
                           detail: "How far a card or a dialog lifts off what is under it: the shadow's blur, its drop and its role.",
                           usage: [.dont("Give a view a shadow of its own: take one of these with .elevation(_:).")],
                           code: ".elevation(.card), .elevation(.dialog)") {
                HStack(spacing: Space.s8) {
                    ForEach(GalleryTables.elevations, id: \.name) { e in
                        VStack(alignment: .leading, spacing: Space.s2) {
                            RoundedRectangle(cornerRadius: Metric.radiusLG).fill(t.raised)
                                .frame(width: 120, height: 56)
                                .elevation(e.value)
                            GalleryVariant("\(e.name): blur \(GalleryTables.number(e.value.radius)), y \(GalleryTables.number(e.value.y)), \(e.role)")
                        }
                    }
                }
                .padding(.bottom, Space.s8)
            }
            GalleryExample(title: "Motion",
                           detail: "Durations for what moves, eased out, drawn at a point a millisecond. Under Reduce Motion there is no animation, and a spinner stands still.",
                           usage: [.do("Animate through Motion.animation(_:reduced:), passing ReducedMotion's value in: the viewer's Reduce Motion or the app's lessMotion."),
                                   .dont("Bounce: what moves is short and eased out.")],
                           code: "Motion.fast, Motion.medium, Motion.turn\n@ReducedMotion private var reduceMotion\nMotion.animation(_:reduced:)") {
                VStack(alignment: .leading, spacing: Space.s3) {
                    ForEach(GalleryTables.motions, id: \.name) { m in
                        GalleryMeasure(name: "\(m.name), s", value: m.value * 1000, room: 160)
                    }
                    GalleryVariant("turn, s \(GalleryTables.number(Motion.turn * 1000)): a spinner's one turn, at an even pace; not drawn")
                }
            }
            GalleryExample(title: "Bar and small heights",
                           detail: "A chrome bar's and the status bar's heights, a tag's, and a meter's track.",
                           code: "Metric.chromeH, .statusH, .tagH, .meterH") {
                VStack(alignment: .leading, spacing: Space.s4) {
                    ForEach(GalleryTables.bars, id: \.name) { m in
                        HStack(spacing: Space.s5) {
                            Rectangle().fill(t.raised)
                                .overlay(Rectangle().strokeBorder(t.border, lineWidth: Line.hairline))
                                .frame(width: 200, height: m.value)
                            GalleryVariant("\(m.name) \(GalleryTables.number(m.value))")
                        }
                    }
                }
            }
            GalleryExample(title: "Section spacing",
                           detail: "A screen of sections: the gaps inside and between them, a list card's rows, a table's heads and its column gap. The content column stops at \(GalleryTables.number(SectionMetric.column)) points.",
                           code: "SectionMetric.column, .inner, .between, .subBetween, .rowHeight, .rowInset, .headHeight, .columnGap") {
                VStack(alignment: .leading, spacing: Space.s3) {
                    ForEach(GalleryTables.sectionMetrics, id: \.name) { m in GalleryMeasure(name: m.name, value: m.value) }
                }
            }
            GalleryExample(title: "List beside detail",
                           detail: "A two-line row's height and the gutter between the list and its detail. The list is \(GalleryTables.number(ListMetric.width)) points wide.",
                           code: "ListMetric.width, .row, .gutter") {
                VStack(alignment: .leading, spacing: Space.s3) {
                    ForEach(GalleryTables.listMetrics, id: \.name) { m in GalleryMeasure(name: m.name, value: m.value) }
                }
            }
            GalleryExample(title: "Overlay widths",
                           detail: "A popover card's width unless it asks for another, and a floating notice's widest.",
                           code: "Metric.popoverW, Metric.noticeW") {
                VStack(alignment: .leading, spacing: Space.s3) {
                    ForEach(GalleryTables.overlayWidths, id: \.name) { m in
                        VStack(alignment: .leading, spacing: Space.s1) {
                            Rectangle().fill(t.accentLine).frame(width: m.value, height: 6)
                            GalleryVariant("\(m.name) \(GalleryTables.number(m.value))")
                        }
                    }
                }
            }
            GalleryExample(title: "Scroll bar",
                           detail: "A scroll area's gutter, the thumb's inset in it, and the thumb's shortest length.",
                           code: "Metric.scrollbarWidth, .scrollbarThumbInset, .scrollbarMinThumb") {
                VStack(alignment: .leading, spacing: Space.s3) {
                    ForEach(GalleryTables.scrollbar, id: \.name) { m in GalleryMeasure(name: m.name, value: m.value) }
                }
            }
        }
    }
}
