import SwiftUI

/// A page of the design system viewer, in the index's order, under its
/// groups. The raw value is what AppState keeps, so the viewer reopens on
/// the page it showed.
enum GalleryPage: String, CaseIterable, Identifiable {
    // Foundations.
    case palette, roles, legibility, type, metrics, icons
    // Components.
    case themePickers, buttons, tags, forms, feedback, status, tabs, lists, listDetail, tiles
    case meters, tables, overlays, dialog, scroll, focus
    // Guide.
    case adding

    var id: String { rawValue }

    /// The page a viewer opens on the first time, or when the kept one is
    /// unknown.
    static let first: GalleryPage = .palette

    enum Group: String, CaseIterable, Identifiable {
        case foundations = "Foundations"
        case components = "Components"
        case guide = "Guide"
        var id: String { rawValue }
    }

    var group: Group {
        switch self {
        case .palette, .roles, .legibility, .type, .metrics, .icons: .foundations
        case .adding: .guide
        default: .components
        }
    }

    static func pages(in group: Group) -> [GalleryPage] { allCases.filter { $0.group == group } }

    var title: String {
        switch self {
        case .palette: "Palette"
        case .roles: "Semantic roles"
        case .legibility: "Legibility"
        case .type: "Type"
        case .metrics: "Metrics and spacing"
        case .icons: "Icons"
        case .themePickers: "Theme pickers"
        case .buttons: "Buttons"
        case .tags: "Tags and labels"
        case .forms: "Forms"
        case .feedback: "Feedback"
        case .status: "Status"
        case .tabs: "Tabs and headers"
        case .lists: "Lists and cards"
        case .listDetail: "List and detail"
        case .tiles: "Choice tiles"
        case .meters: "Meters"
        case .tables: "Tables"
        case .overlays: "Overlays"
        case .dialog: "Dialog"
        case .scroll: "Scroll area"
        case .focus: "Focus"
        case .adding: "Adding to the system"
        }
    }

    /// One or two sentences on what the page covers.
    var summary: String {
        switch self {
        case .palette:
            "The raw colours of the four Catppuccin flavors, by their palette names. Views never use them directly: they read the semantic roles made from them."
        case .roles:
            "The colours views read, made from a flavor and an accent. Each has one job, so a change of either re-tints everything."
        case .legibility:
            "Each role measured on every ground it may sit on, for the flavor and accent now picked. Words need 4.5 to 1; a line, an icon or a mark 3 to 1 (WCAG 2.2, 1.4.3 and 1.4.11)."
        case .type:
            "Six steps of size in SF Pro for words and SF Mono for code, and the line box body text sits in."
        case .metrics:
            "The steps every size is chosen from: spacing, control heights, strokes, radii, opacity, elevation and motion."
        case .icons:
            "One icon set, Tabler's outline glyphs, each drawn for a word the app uses. The manifest maps words to glyphs."
        case .themePickers:
            "How a person picks the flavor and the accent. The same pickers sit in this viewer's header and act on the whole window."
        case .buttons:
            "What a person presses: icon buttons, text buttons on the control ladder, links, and a pointer-only press surface."
        case .tags:
            "Small pieces of text with one job each: keycaps, tags and micro labels."
        case .forms:
            "Controls that hold text or choose, labelled by a field over them or a row beside them."
        case .feedback:
            "How the app says what is happening: steps, progress, notices, values to copy, task lists and logs."
        case .status:
            "A state shown as a mark and a word, never by colour alone."
        case .tabs:
            "The head of a screen: its title, its state, its actions, and the tabs under it."
        case .lists:
            "What a screen's lists are built from: hairlines, sections and list cards, picker rows and the empty state."
        case .listDetail:
            "A list at the side and the detail of its picked row beside it."
        case .tiles:
            "A choice among a few large options, such as a machine's size in a wizard."
        case .meters:
            "How much of something is used: a quantity that sits still, unlike work under way."
        case .tables:
            "A list card laid out on columns, its heads and rows sharing every edge."
        case .overlays:
            "What shows over the content without taking the window: popovers and floating notices."
        case .dialog:
            "A card over a scrim that holds the window until it closes. This viewer is one."
        case .scroll:
            "Vertical scrolling whose bar never moves the content."
        case .focus:
            "Keyboard focus as one ring, the same on every control, and sets of choices that are one Tab stop."
        case .adding:
            "What to touch to add a token, a colour role, an icon or an atom, in the order to touch it. Paths are from the repository's root."
        }
    }

    /// Its source files, by name.
    var files: [String] {
        switch self {
        case .palette, .roles, .legibility, .type: ["Theme.swift"]
        case .metrics: ["Theme.swift", "Components.swift", "ListDetail.swift"]
        case .icons: ["Icons/", "Resources/Icons/icons.json"]
        case .themePickers: ["Pickers.swift"]
        case .buttons: ["Components.swift", "FormControls.swift"]
        case .tags: ["Components.swift"]
        case .forms: ["Forms.swift", "FormControls.swift", "Choices.swift", "TagInput.swift", "DialogFrame.swift"]
        case .feedback: ["StepIndicator.swift", "Progress.swift", "Notice.swift", "CopyableValue.swift", "TaskList.swift", "FormControls.swift"]
        case .status: ["Status.swift", "TaskList.swift"]
        case .tabs: ["Navigation.swift"]
        case .lists: ["Components.swift", "DialogFrame.swift", "FormControls.swift"]
        case .listDetail: ["ListDetail.swift", "DialogFrame.swift"]
        case .tiles: ["Tiles.swift"]
        case .meters: ["Meter.swift"]
        case .tables: ["Components.swift"]
        case .overlays: ["Overlays.swift", "Notice.swift", "Dialog.swift"]
        case .dialog: ["DialogFrame.swift", "Dialog.swift", "Confirm.swift"]
        case .scroll: ["ScrollArea.swift"]
        case .focus: ["Focus.swift"]
        case .adding: ["app/Sources/Devbox/DesignSystem/", "app/Tests/DevboxTests/"]
        }
    }
}

/// The tokens by name, in the order their types declare them.
enum GalleryTables {
    /// A token's value as written: no trailing zeros.
    static func number(_ v: CGFloat) -> String {
        v == v.rounded() ? String(Int(v)) : String(format: "%g", Double(v))
    }

    static let palette: [(name: String, path: KeyPath<Palette, RGB>)] = [
        ("rosewater", \.rosewater), ("flamingo", \.flamingo), ("pink", \.pink), ("mauve", \.mauve),
        ("red", \.red), ("maroon", \.maroon), ("peach", \.peach), ("yellow", \.yellow),
        ("green", \.green), ("teal", \.teal), ("sky", \.sky), ("sapphire", \.sapphire),
        ("blue", \.blue), ("lavender", \.lavender), ("text", \.text), ("subtext1", \.subtext1),
        ("subtext0", \.subtext0), ("overlay2", \.overlay2), ("overlay1", \.overlay1), ("overlay0", \.overlay0),
        ("surface2", \.surface2), ("surface1", \.surface1), ("surface0", \.surface0), ("base", \.base),
        ("mantle", \.mantle), ("crust", \.crust),
    ]

    static let roles: [(group: String, detail: String, roles: [(name: String, path: KeyPath<Theme, Color>)])] = [
        ("Grounds", "What things sit on: the window, a bar, card or dialog, what stands above its ground, what is set into it, a tag, a meter's track.",
         [("bg", \.bg), ("surface", \.surface), ("raised", \.raised), ("sunken", \.sunken), ("overlay", \.overlay),
          ("track", \.track)]),
        ("Lines", "Edges and dividers. A field's line and the focus line stand out from their grounds; the border lines are decoration.",
         [("border", \.border), ("borderStrong", \.borderStrong), ("borderFaint", \.borderFaint),
          ("fieldLine", \.fieldLine), ("focusLine", \.focusLine), ("outline", \.outline)]),
        ("Text", "Words, strongest first. The dim one is for decoration and never holds words.",
         [("text", \.text), ("textSoft", \.textSoft), ("textMuted", \.textMuted), ("textFaint", \.textFaint), ("textDim", \.textDim)]),
        ("Neutral interaction", "The grounds under the pointer and while pressed.",
         [("hover", \.hover), ("hoverSoft", \.hoverSoft), ("press", \.press)]),
        ("Accent", "The picked accent and its tints, each moved just far enough to be read where it is drawn.",
         [("accent", \.accent), ("accentFill", \.accentFill), ("accentFillStrong", \.accentFillStrong),
          ("accentLine", \.accentLine), ("accentText", \.accentText), ("accentQuiet", \.accentQuiet)]),
        ("Status", "Danger, warning, success and info as marks, tints and words. Never the only cue: a word or an icon says it too.",
         [("danger", \.danger), ("warning", \.warning), ("success", \.success), ("info", \.info),
          ("dangerFill", \.dangerFill), ("warningFill", \.warningFill), ("successFill", \.successFill),
          ("infoFill", \.infoFill), ("warningLine", \.warningLine),
          ("dangerText", \.dangerText), ("warningText", \.warningText), ("successText", \.successText),
          ("infoText", \.infoText)]),
        ("Overlays and shadows", "The scrim under a dialog, a card's and a dialog's shadows, and the accent's faint light.",
         [("scrim", \.scrim), ("shadow2", \.shadow2), ("shadow3", \.shadow3), ("glow", \.glow)]),
    ]

    static let typeSizes: [(name: String, size: CGFloat)] = [
        ("xs", TypeSize.xs), ("sm", TypeSize.sm), ("md", TypeSize.md),
        ("lg", TypeSize.lg), ("xl", TypeSize.xl), ("xxl", TypeSize.xxl),
    ]

    static let radii: [(name: String, value: CGFloat)] = [
        ("radiusXS", Metric.radiusXS), ("radiusSM", Metric.radiusSM), ("radiusMD", Metric.radiusMD),
        ("radiusLG", Metric.radiusLG), ("radiusXL", Metric.radiusXL),
    ]

    static let iconSizes: [(name: String, value: CGFloat)] = [
        ("iconXS", Metric.iconXS), ("iconSM", Metric.iconSM), ("iconMD", Metric.iconMD),
        ("iconLG", Metric.iconLG), ("iconXL", Metric.iconXL),
    ]

    static let bars: [(name: String, value: CGFloat)] = [
        ("chromeH", Metric.chromeH), ("statusH", Metric.statusH), ("tagH", Metric.tagH), ("meterH", Metric.meterH),
    ]

    static let overlayWidths: [(name: String, value: CGFloat)] = [
        ("popoverW", Metric.popoverW), ("noticeW", Metric.noticeW),
    ]

    static let sectionMetrics: [(name: String, value: CGFloat)] = [
        ("inner", SectionMetric.inner), ("between", SectionMetric.between), ("subBetween", SectionMetric.subBetween),
        ("rowHeight", SectionMetric.rowHeight), ("rowInset", SectionMetric.rowInset), ("headHeight", SectionMetric.headHeight),
        ("columnGap", SectionMetric.columnGap),
    ]

    static let statusGrounds: [(name: String, path: KeyPath<Theme, Color>)] = [
        ("bg", \.bg), ("surface", \.surface), ("raised", \.raised),
    ]

    static let listMetrics: [(name: String, value: CGFloat)] = [
        ("row", ListMetric.row), ("gutter", ListMetric.gutter),
    ]

    static let space: [(name: String, value: CGFloat)] = [
        ("s0", Space.s0), ("s1", Space.s1), ("s2", Space.s2), ("s3", Space.s3), ("s4", Space.s4),
        ("s5", Space.s5), ("s6", Space.s6), ("s7", Space.s7), ("s8", Space.s8), ("s9", Space.s9),
    ]

    static let controls: [(name: String, value: CGFloat)] = [
        ("xs", Control.xs), ("sm", Control.sm), ("md", Control.md), ("lg", Control.lg),
    ]

    static let lines: [(name: String, value: CGFloat)] = [
        ("hairline", Line.hairline), ("ring", Line.ring),
    ]

    static let elevations: [(name: String, value: Elevation, role: String)] = [
        ("card", .card, "shadow2"), ("dialog", .dialog, "shadow3"),
    ]

    static let motions: [(name: String, value: Double)] = [
        ("fast", Motion.fast), ("medium", Motion.medium),
    ]

    static let scrollbar: [(name: String, value: CGFloat)] = [
        ("scrollbarWidth", Metric.scrollbarWidth), ("scrollbarThumbInset", Metric.scrollbarThumbInset),
        ("scrollbarMinThumb", Metric.scrollbarMinThumb),
    ]

    static var icons: [String] { Icon.words }

    static let iconWeights: [(name: String, weight: Font.Weight)] = [
        ("thin", .thin), ("light", .light), ("regular", .regular),
        ("medium", .medium), ("semibold", .semibold), ("bold", .bold),
    ]

    /// A word no manifest names, to show the missing mark.
    static let missingWord = "no-such-icon"
}
