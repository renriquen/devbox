import SwiftUI

// The viewer's pages for the theme pickers, the buttons, and tags and
// labels.

struct ThemePickersPage: View {
    @Binding var flavor: Flavor
    @Binding var accent: Accent

    var body: some View {
        GalleryPageBody(page: .themePickers) {
            GalleryExample(title: "Flavor chips",
                           detail: "A chip a flavor: a swatch of its ground with the accent at its middle, and its name. The picked one has the accent's tint and line and its name in the medium weight. Live: it changes the whole window.",
                           code: "FlavorChip(flavor:accent:on:action:)") {
                HStack(spacing: Space.s2) {
                    ForEach(Flavor.allCases) { f in
                        FlavorChip(flavor: f, accent: accent, on: flavor == f) { flavor = f }
                    }
                }
            }
            GalleryExample(title: "Accent dots",
                           detail: "The 14 accents in the flavor's own hues, a ring around the picked one. Live, as the chips.",
                           code: "AccentDots(flavor:selection:)") {
                AccentDots(flavor: flavor, selection: $accent)
            }
        }
    }
}

struct ButtonsPage: View {
    @Environment(\.theme) private var t
    @State private var tinted = true
    @State private var defaultPresses = 0
    @State private var links = 0
    @State private var presses = 0
    @State private var lastClicks = 0

    var body: some View {
        GalleryPageBody(page: .buttons) {
            GalleryExample(title: "Icon button",
                           detail: "A square button with a drawn glyph; its help is its tooltip and its name to VoiceOver. Plain, a toggle that is on (press it), danger, disabled, and larger.",
                           code: "IconButton(icon:size:iconSize:help:tint:on:danger:action:)") {
                HStack(spacing: Space.s3) {
                    IconButton(icon: "gear", help: "Plain") {}
                    IconButton(icon: "lock", help: "On while toggled (press)", on: tinted) { tinted.toggle() }
                    IconButton(icon: "trash", help: "Danger under the pointer", danger: true) {}
                    IconButton(icon: "gear", help: "Disabled") {}.disabled(true)
                    IconButton(icon: "sidebar", size: 28, iconSize: Metric.iconMD, help: "Larger") {}
                }
            }
            GalleryExample(title: "Text button sizes",
                           detail: "Each size is a rung of the control ladder, so buttons and fields in one row line up.",
                           usage: [.do("Leave a button at medium, the default."),
                                   .dont("Go small outside a dense place: a list or table row, a toolbar, a header strip.")],
                           code: "TextButton(title:size: .xs, .sm, .md, .lg, action:)") {
                HStack(alignment: .center, spacing: Space.s3) {
                    TextButton(title: "xs", size: .xs, kind: .outline) {}
                    TextButton(title: "sm", size: .sm, kind: .outline) {}
                    TextButton(title: "md", kind: .outline) {}
                    TextButton(title: "lg", size: .lg, kind: .outline) {}
                }
            }
            GalleryExample(title: "Text button kinds",
                           detail: "Plain has no edge at rest, outline a strong neutral one, primary the accent's. Danger is for an action that costs something. Fill takes the width given, its title centred.",
                           usage: [.do("Make primary the one action most people came to do; every other button is plain or outline."),
                                   .dont("Put two primary buttons on one screen, dialog or card.")],
                           code: "TextButton(title:icon:kind: .plain, .outline, .primary, danger:fill:action:)") {
                VStack(alignment: .leading, spacing: Space.s3) {
                    HStack(spacing: Space.s3) {
                        TextButton(title: "Plain") {}
                        TextButton(title: "Outline", kind: .outline) {}
                        TextButton(title: "Primary", icon: "check", kind: .primary) {}
                        TextButton(title: "Danger", icon: "trash", danger: true) {}
                        TextButton(title: "With icon", icon: "copy") {}
                    }
                    TextButton(title: "Fill", kind: .outline, fill: true) {}
                        .frame(maxWidth: 360)
                }
            }
            GalleryExample(title: "Disabled and busy",
                           detail: "Disabled dims the button and takes no press. Busy puts a spinner, in the icon's ink, in the icon's place and keeps the width; it takes no press and says Busy to VoiceOver.",
                           code: "TextButton(...).disabled(true)\nTextButton(title:icon:busy: true, action:)") {
                HStack(spacing: Space.s3) {
                    TextButton(title: "Disabled", kind: .outline) {}.disabled(true)
                    TextButton(title: "Busy", icon: "retry", kind: .outline, busy: true) {}
                }
            }
            GalleryExample(title: "Return and Esc",
                           detail: "The default action answers Return and reads as primary; the cancel action answers Esc. Inside a dialog, as here, Esc is the dialog's.",
                           code: "TextButton(title:key: .defaultAction, action:)\nTextButton(title:key: .cancelAction, action:)") {
                HStack(spacing: Space.s3) {
                    TextButton(title: "Cancel", key: .cancelAction) {}
                    TextButton(title: defaultPresses == 0 ? "Default" : "Default, pressed \(defaultPresses)",
                               key: .defaultAction) { defaultPresses += 1 }
                }
            }
            GalleryExample(title: "Text link",
                           detail: "Accent words that act as a link, with an icon or without, underlined under the pointer. VoiceOver hears a link.",
                           code: "TextLink(title:icon:action:)") {
                HStack(spacing: Space.s6) {
                    TextLink(title: links == 0 ? "Show details" : "Shown \(links) times", icon: "forward") { links += 1 }
                    TextLink(title: "Learn more") {}
                }
            }
            GalleryExample(title: "Press surface",
                           detail: "Acts on the press, with the click count. Pointer only: for a surface that is not a control, such as a scrim. Anything a person operates is a button.",
                           usage: [.dont("Use it on a control: no key reaches it and VoiceOver offers no action.")],
                           code: ".onPress { clicks in ... }") {
                Text(presses == 0 ? "Press here" : "Pressed \(presses) times, last with \(lastClicks) clicks")
                    .font(.ui(TypeSize.sm)).foregroundStyle(t.textSoft)
                    .padding(.horizontal, Space.s5)
                    .frame(height: Control.md)
                    .background(t.sunken, in: RoundedRectangle(cornerRadius: Metric.radiusMD))
                    .overlay(RoundedRectangle(cornerRadius: Metric.radiusMD).strokeBorder(t.border, lineWidth: Line.hairline))
                    .onPress { clicks in presses += 1; lastClicks = clicks }
            }
        }
    }
}

struct TagsPage: View {
    var body: some View {
        GalleryPageBody(page: .tags) {
            GalleryExample(title: "Keycap",
                           detail: "A key in the monospace face; highlighted when its row is the picked one.",
                           code: "Kbd(text:highlighted:)") {
                HStack(spacing: Space.s2) {
                    Kbd(text: "⌘")
                    Kbd(text: "K")
                    Kbd(text: "⌘", highlighted: true)
                    Kbd(text: "K", highlighted: true)
                }
            }
            GalleryExample(title: "Tag",
                           detail: "A short word on a tone's own tint: neutral, accent, or a status tone.",
                           usage: [.do("Say a status tone in the tag's words, or with an icon in it."),
                                   .dont("Tell a status by the tag's tint alone.")],
                           code: "Tag(tone: .neutral, .accent, .success, .warning, .danger, .info) { Text(...) }") {
                HStack(spacing: Space.s2) {
                    Tag(tone: .neutral) { Text("neutral") }
                    Tag(tone: .accent) { Text("accent") }
                    Tag(tone: .success) { IconView(name: "check", size: Metric.iconXS); Text("success") }
                    Tag(tone: .warning) { IconView(name: "warning", size: Metric.iconXS); Text("warning") }
                    Tag(tone: .danger) { IconView(name: "x", size: Metric.iconXS); Text("danger") }
                    Tag(tone: .info) { IconView(name: "info", size: Metric.iconXS); Text("info") }
                }
            }
            GalleryExample(title: "Micro label",
                           detail: "Small tracked capitals over a group. VoiceOver reads the words as written, not in capitals.",
                           code: "MicroLabel(text:isHeader:)") {
                MicroLabel(text: "A micro label")
            }
        }
    }
}
