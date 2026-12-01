import SwiftUI

// The design tokens: the four Catppuccin flavors' palettes
// (https://catppuccin.com), the semantic roles the components read, and
// the accent tints, mixed in oklab.

/// An sRGB colour with the oklab arithmetic the tints rely on.
struct RGB: Equatable, Sendable {
    var r: Double, g: Double, b: Double, a: Double = 1

    init(r: Double, g: Double, b: Double, a: Double = 1) { self.r = r; self.g = g; self.b = b; self.a = a }

    init(_ hex: UInt32) {
        r = Double((hex >> 16) & 0xff) / 255
        g = Double((hex >> 8) & 0xff) / 255
        b = Double(hex & 0xff) / 255
    }

    var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: a) }
    var nsColor: NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: a) }
    /// "#rrggbb", as a config file spells it (the alpha left out).
    var hex: String {
        let byte = { (c: Double) in Int((min(1, max(0, c)) * 255).rounded()) }
        return String(format: "#%02x%02x%02x", byte(r), byte(g), byte(b))
    }

    /// self mixed with `other` in oklab: p is self's share, 0...1.
    func mix(_ p: Double, _ other: RGB) -> RGB {
        let x = oklab, y = other.oklab
        let q = 1 - p
        return RGB(oklab: (x.0 * p + y.0 * q, x.1 * p + y.1 * q, x.2 * p + y.2 * q))
    }

    /// self mixed with transparent in oklab: the same hue at p opacity.
    func alpha(_ p: Double) -> RGB { RGB(r: r, g: g, b: b, a: p) }

    /// self at p opacity over `other`, an opaque colour.
    func over(_ other: RGB, _ p: Double) -> RGB {
        RGB(r: r * p + other.r * (1 - p), g: g * p + other.g * (1 - p), b: b * p + other.b * (1 - p))
    }

    /// WCAG 2.x relative luminance: the linear sRGB channels, weighted.
    /// The alpha is ignored: it is a property of an opaque colour.
    var luminance: Double { 0.2126 * Self.lin(r) + 0.7152 * Self.lin(g) + 0.0722 * Self.lin(b) }

    /// The WCAG 2.x contrast ratio of self and `other`, both taken as
    /// opaque: (lighter + 0.05) / (darker + 0.05), from 1 to 21.
    func contrast(_ other: RGB) -> Double {
        let x = luminance, y = other.luminance
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    /// How much of self `legible(on:atLeast:toward:)` keeps: 1 when self
    /// already reaches `bar` on every ground; else the largest share of
    /// self, mixed in oklab with `toward`, whose lowest contrast over the
    /// grounds still reaches it, found by bisection; nil when even `toward`
    /// falls short, so no share can pass.
    func legibleShare(on grounds: [RGB], atLeast bar: Double, toward: RGB) -> Double? {
        func lowest(_ c: RGB) -> Double { grounds.map { c.contrast($0) }.min() ?? .infinity }
        if lowest(self) >= bar { return 1 }
        guard lowest(toward) >= bar else { return nil }
        // lo always passes and hi never does: the answer is lo.
        var lo = 0.0, hi = 1.0
        for _ in 0..<24 {
            let mid = (lo + hi) / 2
            if lowest(mix(mid, toward)) >= bar { lo = mid } else { hi = mid }
        }
        return lo
    }

    /// The legibility rule: self, moved toward `toward` by the least that
    /// brings its contrast to at least `bar` on every one of `grounds`.
    /// Self unchanged when it already passes; `toward` itself when even
    /// that falls short (`legibleShare` is nil then).
    func legible(on grounds: [RGB], atLeast bar: Double, toward: RGB) -> RGB {
        guard let share = legibleShare(on: grounds, atLeast: bar, toward: toward) else { return toward }
        if share == 1 { return self }
        return share == 0 ? toward : mix(share, toward)
    }

    private static func lin(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
    private static func gam(_ c: Double) -> Double {
        let v = c <= 0.0031308 ? 12.92 * c : 1.055 * pow(c, 1 / 2.4) - 0.055
        return min(1, max(0, v))
    }

    var oklab: (Double, Double, Double) {
        let lr = Self.lin(r), lg = Self.lin(g), lb = Self.lin(b)
        let l = cbrt(0.4122214708 * lr + 0.5363325363 * lg + 0.0514459929 * lb)
        let m = cbrt(0.2119034982 * lr + 0.6806995451 * lg + 0.1073969566 * lb)
        let s = cbrt(0.0883024619 * lr + 0.2817188376 * lg + 0.6299787005 * lb)
        return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
                1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
                0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)
    }

    init(oklab v: (Double, Double, Double)) {
        let l_ = v.0 + 0.3963377774 * v.1 + 0.2158037573 * v.2
        let m_ = v.0 - 0.1055613458 * v.1 - 0.0638541728 * v.2
        let s_ = v.0 - 0.0894841775 * v.1 - 1.2914855480 * v.2
        let l = l_ * l_ * l_, m = m_ * m_ * m_, s = s_ * s_ * s_
        r = Self.gam(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s)
        g = Self.gam(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s)
        b = Self.gam(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)
    }
}

/// One Catppuccin flavor's raw ramp: its 26 colors, by their palette names
/// (as Catppuccin publishes them), the accents first, then the neutrals
/// from the text down to the darkest ground (the lightest in Latte).
struct Palette: Equatable, Sendable {
    let rosewater: RGB, flamingo: RGB, pink: RGB, mauve: RGB
    let red: RGB, maroon: RGB, peach: RGB, yellow: RGB
    let green: RGB, teal: RGB, sky: RGB, sapphire: RGB
    let blue: RGB, lavender: RGB, text: RGB, subtext1: RGB
    let subtext0: RGB, overlay2: RGB, overlay1: RGB, overlay0: RGB
    let surface2: RGB, surface1: RGB, surface0: RGB, base: RGB
    let mantle: RGB, crust: RGB

    static let latte = Palette(
        rosewater: RGB(0xdc8a78), flamingo: RGB(0xdd7878), pink: RGB(0xea76cb), mauve: RGB(0x8839ef),
        red: RGB(0xd20f39), maroon: RGB(0xe64553), peach: RGB(0xfe640b), yellow: RGB(0xdf8e1d),
        green: RGB(0x40a02b), teal: RGB(0x179299), sky: RGB(0x04a5e5), sapphire: RGB(0x209fb5),
        blue: RGB(0x1e66f5), lavender: RGB(0x7287fd), text: RGB(0x4c4f69), subtext1: RGB(0x5c5f77),
        subtext0: RGB(0x6c6f85), overlay2: RGB(0x7c7f93), overlay1: RGB(0x8c8fa1), overlay0: RGB(0x9ca0b0),
        surface2: RGB(0xacb0be), surface1: RGB(0xbcc0cc), surface0: RGB(0xccd0da), base: RGB(0xeff1f5),
        mantle: RGB(0xe6e9ef), crust: RGB(0xdce0e8))
    static let frappe = Palette(
        rosewater: RGB(0xf2d5cf), flamingo: RGB(0xeebebe), pink: RGB(0xf4b8e4), mauve: RGB(0xca9ee6),
        red: RGB(0xe78284), maroon: RGB(0xea999c), peach: RGB(0xef9f76), yellow: RGB(0xe5c890),
        green: RGB(0xa6d189), teal: RGB(0x81c8be), sky: RGB(0x99d1db), sapphire: RGB(0x85c1dc),
        blue: RGB(0x8caaee), lavender: RGB(0xbabbf1), text: RGB(0xc6d0f5), subtext1: RGB(0xb5bfe2),
        subtext0: RGB(0xa5adce), overlay2: RGB(0x949cbb), overlay1: RGB(0x838ba7), overlay0: RGB(0x737994),
        surface2: RGB(0x626880), surface1: RGB(0x51576d), surface0: RGB(0x414559), base: RGB(0x303446),
        mantle: RGB(0x292c3c), crust: RGB(0x232634))
    static let macchiato = Palette(
        rosewater: RGB(0xf4dbd6), flamingo: RGB(0xf0c6c6), pink: RGB(0xf5bde6), mauve: RGB(0xc6a0f6),
        red: RGB(0xed8796), maroon: RGB(0xee99a0), peach: RGB(0xf5a97f), yellow: RGB(0xeed49f),
        green: RGB(0xa6da95), teal: RGB(0x8bd5ca), sky: RGB(0x91d7e3), sapphire: RGB(0x7dc4e4),
        blue: RGB(0x8aadf4), lavender: RGB(0xb7bdf8), text: RGB(0xcad3f5), subtext1: RGB(0xb8c0e0),
        subtext0: RGB(0xa5adcb), overlay2: RGB(0x939ab7), overlay1: RGB(0x8087a2), overlay0: RGB(0x6e738d),
        surface2: RGB(0x5b6078), surface1: RGB(0x494d64), surface0: RGB(0x363a4f), base: RGB(0x24273a),
        mantle: RGB(0x1e2030), crust: RGB(0x181926))
    static let mocha = Palette(
        rosewater: RGB(0xf5e0dc), flamingo: RGB(0xf2cdcd), pink: RGB(0xf5c2e7), mauve: RGB(0xcba6f7),
        red: RGB(0xf38ba8), maroon: RGB(0xeba0ac), peach: RGB(0xfab387), yellow: RGB(0xf9e2af),
        green: RGB(0xa6e3a1), teal: RGB(0x94e2d5), sky: RGB(0x89dceb), sapphire: RGB(0x74c7ec),
        blue: RGB(0x89b4fa), lavender: RGB(0xb4befe), text: RGB(0xcdd6f4), subtext1: RGB(0xbac2de),
        subtext0: RGB(0xa6adc8), overlay2: RGB(0x9399b2), overlay1: RGB(0x7f849c), overlay0: RGB(0x6c7086),
        surface2: RGB(0x585b70), surface1: RGB(0x45475a), surface0: RGB(0x313244), base: RGB(0x1e1e2e),
        mantle: RGB(0x181825), crust: RGB(0x11111b))
}

/// The four Catppuccin flavors: Latte, the only light one, then Frappe
/// (the default), Macchiato and Mocha, darkest last.
enum Flavor: String, CaseIterable, Identifiable, Sendable {
    case latte, frappe, macchiato, mocha
    var id: String { rawValue }

    var isLight: Bool { self == .latte }

    /// The flavor's name as Catppuccin spells it.
    var title: String {
        switch self {
        case .latte: "Latte"
        case .frappe: "Frappé"
        case .macchiato: "Macchiato"
        case .mocha: "Mocha"
        }
    }

    var palette: Palette {
        switch self {
        case .latte: .latte
        case .frappe: .frappe
        case .macchiato: .macchiato
        case .mocha: .mocha
        }
    }

    /// The native controls' look (segmented pickers, menus, scrollers,
    /// alerts): light for Latte, dark for the others.
    var appearanceName: NSAppearance.Name { isLight ? .aqua : .darkAqua }
}

/// The accent: any of Catppuccin's 14, each in the shown flavor's own
/// version of its hue. The raw values are the palette's names.
enum Accent: String, CaseIterable, Identifiable, Sendable {
    case rosewater, flamingo, pink, mauve, red, maroon, peach, yellow, green, teal, sky, sapphire, blue, lavender
    var id: String { rawValue }

    var title: String { rawValue.capitalized }

    func rgb(in flavor: Flavor) -> RGB {
        let p = flavor.palette
        return switch self {
        case .rosewater: p.rosewater
        case .flamingo: p.flamingo
        case .pink: p.pink
        case .mauve: p.mauve
        case .red: p.red
        case .maroon: p.maroon
        case .peach: p.peach
        case .yellow: p.yellow
        case .green: p.green
        case .teal: p.teal
        case .sky: p.sky
        case .sapphire: p.sapphire
        case .blue: p.blue
        case .lavender: p.lavender
        }
    }
}

/// The semantic roles components read. Built from a flavor and an accent,
/// so either re-tints everything: the roles are the same for every flavor,
/// from that flavor's ramp, and only how far a tint travels and the shade
/// of the shadows and scrims differ between light and dark grounds.
/// Each role is kept as its numbers (`roles`), so it can be measured, and
/// read by views as a SwiftUI colour of the same name.
struct Theme: Equatable, Sendable {
    let flavorChoice: Flavor
    let accentChoice: Accent

    /// Every role's colour, translucent ones with their alpha. What each is
    /// for and what it may sit on, one line a role; `Theme.contract` holds
    /// the same as data and the initialiser enforces it. Plain grounds are
    /// bg, surface, raised and sunken. Words need 4.5 to 1 on each of their
    /// grounds, a line, an icon or a mark 3 to 1 (WCAG 2.2, 1.4.3 and
    /// 1.4.11); "no bar" is not measured.
    ///
    ///     bg                the window's own ground
    ///     surface           a bar's, a card's or a dialog's ground, on bg
    ///     raised            what stands above its ground: a popover, a
    ///                       floating notice, a button's plate, a choice tile
    ///     sunken            what is set into its ground: a field, a log box,
    ///                       code, a keycap, a flavor chip, a segmented
    ///                       control's track; equals bg, so a field is told
    ///                       from its ground by fieldLine, not by its fill
    ///     overlay           a neutral tag's ground
    ///     track             a Meter's ground, the bg moved away from the
    ///                       text on a dark flavor, so the used part stands
    ///                       out of it; on a light flavor the bg itself, the
    ///                       track's length shown by the Meter's outline
    ///     border            a card's edge, a divider; no bar
    ///     borderStrong      a dialog's edge, a stronger divider; no bar
    ///     borderFaint       the quietest divider; no bar
    ///     text              body text: plain grounds, overlay, hover, press,
    ///                       every fill
    ///     textSoft          body text a step quieter (rows, labels): plain
    ///                       grounds, overlay, hover (and so hoverSoft)
    ///     textMuted         secondary text (descriptions, column heads, a
    ///                       neutral tag, a selected row's second line):
    ///                       plain grounds, overlay, accentFill
    ///     textFaint         meta text (micro labels, notes, placeholders):
    ///                       plain grounds only
    ///     textDim           decoration only (an idle icon, a disabled mark);
    ///                       never words, so no bar
    ///     hover             the ground under the pointer
    ///     hoverSoft         a lighter hover, translucent
    ///     press             the ground while pressed, kept light enough for
    ///                       the body text on it
    ///     accent            the palette's accent, for dots and fills; no bar
    ///     accentFill        the tint under a selected row and an accent tag
    ///     accentFillStrong  a stronger accent tint; body text only, never
    ///                       accent words: on a light flavor they would have
    ///                       to give up their colour to be read on it
    ///     accentLine        an accented control's outline: bg, surface, raised
    ///     accentText        accent words: plain grounds, accentFill
    ///     accentQuiet       accent icons, a Meter's used part: bg, surface,
    ///                       raised, accentFill, track
    ///     danger            danger as a mark or line: bg, surface, raised,
    ///                       sunken (an invalid field's edge)
    ///     warning           warning as a mark or line (a Meter's used part
    ///                       past its warning point): bg, surface, raised,
    ///                       track
    ///     success           success as a mark or line: bg, surface, raised
    ///     info              info as a mark or line: bg, surface, raised
    ///     dangerFill        the tint under a hovered danger button and a
    ///                       danger tag
    ///     warningFill       the tint under a warning tag
    ///     successFill       the tint under a success tag
    ///     infoFill          the tint under an info tag
    ///     warningLine       a warning's outline; no bar
    ///     dangerText        danger as words: plain grounds, dangerFill
    ///     warningText       warning as words: plain grounds, warningFill
    ///     successText       success as words: plain grounds, successFill
    ///     infoText          info as words: plain grounds, infoFill
    ///     fieldLine         an input's outline at rest, a scroll thumb in
    ///                       use: plain grounds
    ///     focusLine         a focused input's outline and the caret, the
    ///                       accent made to pass: plain grounds
    ///     outline           a hairline around a colour or a picture, the
    ///                       text at a low opacity so it adapts; no bar
    ///     scrim             what dims the window under a dialog
    ///     shadow2           a card's shadow (Elevation.card)
    ///     shadow3           a dialog's shadow (Elevation.dialog)
    ///     glow              the accent's faint light
    ///
    /// Status is never told by hue alone: a status colour always goes with
    /// a word or an icon that says it, since four accents share the status
    /// hues.
    struct Roles: Equatable, Sendable {
        // Grounds.
        var bg: RGB, surface: RGB, raised: RGB, sunken: RGB, overlay: RGB, track: RGB
        // Lines.
        var border: RGB, borderStrong: RGB, borderFaint: RGB
        // Text, strongest first.
        var text: RGB, textSoft: RGB, textMuted: RGB, textFaint: RGB, textDim: RGB
        // Neutral interaction.
        var hover: RGB, hoverSoft: RGB, press: RGB
        // Accent and its tints.
        var accent: RGB, accentFill: RGB, accentFillStrong: RGB, accentLine: RGB, accentText: RGB, accentQuiet: RGB
        // Status: marks, fills, a line, words.
        var danger: RGB, warning: RGB, success: RGB, info: RGB
        var dangerFill: RGB, warningFill: RGB, successFill: RGB, infoFill: RGB, warningLine: RGB
        var dangerText: RGB, warningText: RGB, successText: RGB, infoText: RGB
        // A field's lines, and an adaptive edge.
        var fieldLine: RGB, focusLine: RGB, outline: RGB
        var scrim: RGB
        /// A card's lift.
        var shadow2: RGB
        /// A dialog's lift.
        var shadow3: RGB
        var glow: RGB
    }

    let roles: Roles

    // Grounds.
    var bg: Color { roles.bg.color }
    var surface: Color { roles.surface.color }
    var raised: Color { roles.raised.color }
    var sunken: Color { roles.sunken.color }
    var overlay: Color { roles.overlay.color }
    var track: Color { roles.track.color }
    // Lines.
    var border: Color { roles.border.color }
    var borderStrong: Color { roles.borderStrong.color }
    var borderFaint: Color { roles.borderFaint.color }
    // Text, strongest first.
    var text: Color { roles.text.color }
    var textSoft: Color { roles.textSoft.color }
    var textMuted: Color { roles.textMuted.color }
    var textFaint: Color { roles.textFaint.color }
    var textDim: Color { roles.textDim.color }
    // Neutral interaction.
    var hover: Color { roles.hover.color }
    var hoverSoft: Color { roles.hoverSoft.color }
    var press: Color { roles.press.color }
    // Accent and its tints.
    var accent: Color { roles.accent.color }
    var accentFill: Color { roles.accentFill.color }
    var accentFillStrong: Color { roles.accentFillStrong.color }
    var accentLine: Color { roles.accentLine.color }
    var accentText: Color { roles.accentText.color }
    var accentQuiet: Color { roles.accentQuiet.color }
    // Status.
    var danger: Color { roles.danger.color }
    var warning: Color { roles.warning.color }
    var success: Color { roles.success.color }
    var info: Color { roles.info.color }
    var dangerFill: Color { roles.dangerFill.color }
    var warningFill: Color { roles.warningFill.color }
    var successFill: Color { roles.successFill.color }
    var infoFill: Color { roles.infoFill.color }
    var warningLine: Color { roles.warningLine.color }
    var dangerText: Color { roles.dangerText.color }
    var warningText: Color { roles.warningText.color }
    var successText: Color { roles.successText.color }
    var infoText: Color { roles.infoText.color }
    // A field's lines, and an adaptive edge.
    var fieldLine: Color { roles.fieldLine.color }
    var focusLine: Color { roles.focusLine.color }
    var outline: Color { roles.outline.color }
    var scrim: Color { roles.scrim.color }
    /// A card's lift.
    var shadow2: Color { roles.shadow2.color }
    /// A dialog's lift.
    var shadow3: Color { roles.shadow3.color }
    var glow: Color { roles.glow.color }

    var palette: Palette { flavorChoice.palette }

    init(flavor f: Flavor = .frappe, accent choice: Accent = .mauve) {
        let p = f.palette
        let a = choice.rgb(in: f)
        let ground = p.crust
        // How far a tint travels toward the ground: dark grounds swallow
        // colour, so they mix harder than Latte's.
        let tintSoft = f.isLight ? 0.10 : 0.16
        let tintFirm = f.isLight ? 0.20 : 0.30
        let tintLine = f.isLight ? 0.42 : 0.52
        // The shadows' and scrims' shade: Latte's text on a light ground,
        // a near black on a dark one.
        let shade = f.isLight ? RGB(r: 76 / 255, g: 79 / 255, b: 105 / 255) : RGB(r: 20 / 255, g: 22 / 255, b: 31 / 255)
        let shadow = f.isLight ? shade : RGB(r: 10 / 255, g: 11 / 255, b: 17 / 255)
        flavorChoice = f
        accentChoice = choice
        // Every role from its starting colour; then the contract moves
        // each role it gives a bar to just far enough toward the text to
        // reach it, after the fills it is measured on are made.
        var r = Roles(
            bg: p.crust,
            surface: p.mantle,
            raised: p.base,
            sunken: p.crust,
            overlay: p.surface0,
            // The ground the marks stand out of most: Latte's marks are
            // dark, so its bg; a dark flavor's are light, so its bg a step
            // darker.
            track: f.isLight ? p.crust : p.crust.mix(0.7, RGB(0x000000)),
            border: p.surface0,
            borderStrong: p.surface1,
            borderFaint: p.surface0.mix(0.55, ground),
            text: p.text,
            textSoft: p.subtext1,
            textMuted: p.overlay2,
            textFaint: p.overlay1,
            textDim: p.overlay0,
            hover: p.surface0,
            hoverSoft: p.surface0.alpha(0.55),
            // The body text sits on it (a pressed button's or row's words):
            // moved toward the hover ground by the least that keeps the text
            // readable. Only Latte's moves.
            press: p.surface1.legible(on: [p.text], atLeast: Bar.text.ratio ?? 0, toward: p.surface0),
            accent: a,
            accentFill: a.mix(tintSoft, ground),
            accentFillStrong: a.mix(tintFirm, ground),
            accentLine: a.mix(tintLine, ground),
            accentText: a.mix(0.82, p.text),
            accentQuiet: a.mix(0.62, p.text),
            danger: p.red,
            warning: p.yellow,
            success: p.green,
            info: p.blue,
            dangerFill: p.red.mix(tintSoft, ground),
            warningFill: p.yellow.mix(tintSoft, ground),
            successFill: p.green.mix(tintSoft, ground),
            infoFill: p.blue.mix(tintSoft, ground),
            warningLine: p.yellow.mix(tintLine, ground),
            dangerText: p.red.mix(0.82, p.text),
            warningText: p.yellow.mix(0.82, p.text),
            successText: p.green.mix(0.82, p.text),
            infoText: p.blue.mix(0.82, p.text),
            fieldLine: p.surface1,
            focusLine: a,
            outline: p.text.alpha(0.14),
            scrim: shade.alpha(f.isLight ? 0.28 : 0.62),
            shadow2: (f.isLight ? shade : RGB(r: 12 / 255, g: 13 / 255, b: 20 / 255)).alpha(f.isLight ? 0.14 : 0.5),
            shadow3: shadow.alpha(f.isLight ? 0.18 : 0.6),
            glow: a.alpha(0.08))
        for rule in Self.contract {
            guard let bar = rule.bar.ratio else { continue }
            let grounds = rule.grounds.map { r[keyPath: $0.path] }
            r[keyPath: rule.path] = r[keyPath: rule.path].legible(on: grounds, atLeast: bar, toward: p.text)
        }
        roles = r
    }
}

// MARK: the legibility contract

extension Theme {
    /// The contrast a role must reach on its grounds: WCAG 2.2's bars.
    enum Bar {
        /// Words: 4.5 to 1 (success criterion 1.4.3).
        case text
        /// A control's edge, a focus line, an icon or a status mark: 3 to
        /// 1 (success criterion 1.4.11).
        case mark
        /// Not measured: decoration, or a tint that what sits on it is
        /// measured against.
        case none

        var ratio: Double? {
            switch self {
            case .text: 4.5
            case .mark: 3
            case .none: nil
            }
        }
    }

    /// A ground a role is measured on, by its role name.
    struct Ground {
        let name: String
        let path: KeyPath<Roles, RGB>
        init(_ name: String, _ path: KeyPath<Roles, RGB>) { self.name = name; self.path = path }
    }

    /// One line of the contract: a role, what it is for, the grounds it
    /// may be drawn on, and the bar it must reach on every one of them.
    struct Legibility {
        let role: String
        let path: WritableKeyPath<Roles, RGB>
        let purpose: String
        let grounds: [Ground]
        let bar: Bar
    }

    private static let plain = [Ground("bg", \.bg), Ground("surface", \.surface), Ground("raised", \.raised), Ground("sunken", \.sunken)]
    private static let lifted = [Ground("bg", \.bg), Ground("surface", \.surface), Ground("raised", \.raised)]

    /// The legibility contract, as data: the initialiser moves each role
    /// with a bar onto it, by one rule (`RGB.legible(on:atLeast:toward:)`,
    /// toward the flavor's text), and the gallery measures it. No ground
    /// here is a role the contract moves, so the order does not matter.
    static let contract: [Legibility] = [
        Legibility(role: "text", path: \.text, purpose: "body text",
                   grounds: plain + [Ground("overlay", \.overlay), Ground("hover", \.hover), Ground("press", \.press),
                                     Ground("accentFill", \.accentFill), Ground("accentFillStrong", \.accentFillStrong),
                                     Ground("dangerFill", \.dangerFill), Ground("warningFill", \.warningFill),
                                     Ground("successFill", \.successFill), Ground("infoFill", \.infoFill)],
                   bar: .text),
        // hover also bounds hoverSoft (a flavor chip under the pointer): the
        // same colour, translucent, so lighter on a light flavor and darker
        // on a dark one than hover itself, and never nearer the words.
        Legibility(role: "textSoft", path: \.textSoft, purpose: "body text a step quieter: rows, labels",
                   grounds: plain + [Ground("overlay", \.overlay), Ground("hover", \.hover)], bar: .text),
        Legibility(role: "textMuted", path: \.textMuted,
                   purpose: "secondary text: descriptions, column heads, a neutral tag, a selected row's second line",
                   grounds: plain + [Ground("overlay", \.overlay), Ground("accentFill", \.accentFill)], bar: .text),
        Legibility(role: "textFaint", path: \.textFaint, purpose: "meta text: micro labels, notes, placeholders",
                   grounds: plain, bar: .text),
        Legibility(role: "textDim", path: \.textDim, purpose: "decoration only: an idle icon, a disabled mark; never words",
                   grounds: [], bar: .none),
        Legibility(role: "accentText", path: \.accentText,
                   purpose: "accent words: a primary button's label, a selected row, an accent tag",
                   grounds: plain + [Ground("accentFill", \.accentFill)], bar: .text),
        Legibility(role: "accentQuiet", path: \.accentQuiet, purpose: "accent icons, a Meter's used part",
                   grounds: lifted + [Ground("accentFill", \.accentFill), Ground("track", \.track)], bar: .mark),
        Legibility(role: "accentLine", path: \.accentLine, purpose: "an accented control's outline",
                   grounds: lifted, bar: .mark),
        Legibility(role: "dangerText", path: \.dangerText, purpose: "status as words: danger",
                   grounds: plain + [Ground("dangerFill", \.dangerFill)], bar: .text),
        Legibility(role: "warningText", path: \.warningText, purpose: "status as words: warning",
                   grounds: plain + [Ground("warningFill", \.warningFill)], bar: .text),
        Legibility(role: "successText", path: \.successText, purpose: "status as words: success",
                   grounds: plain + [Ground("successFill", \.successFill)], bar: .text),
        Legibility(role: "infoText", path: \.infoText, purpose: "status as words: info",
                   grounds: plain + [Ground("infoFill", \.infoFill)], bar: .text),
        Legibility(role: "danger", path: \.danger, purpose: "status as a mark or line: a dot, an icon, an invalid field's edge",
                   grounds: lifted + [Ground("sunken", \.sunken)], bar: .mark),
        Legibility(role: "warning", path: \.warning, purpose: "status as a mark or line, a Meter's used part past its warning point",
                   grounds: lifted + [Ground("track", \.track)], bar: .mark),
        Legibility(role: "success", path: \.success, purpose: "status as a mark or line",
                   grounds: lifted, bar: .mark),
        Legibility(role: "info", path: \.info, purpose: "status as a mark or line",
                   grounds: lifted, bar: .mark),
        Legibility(role: "fieldLine", path: \.fieldLine, purpose: "an input's outline at rest, a scroll thumb in use",
                   grounds: plain, bar: .mark),
        Legibility(role: "focusLine", path: \.focusLine, purpose: "a focused input's outline and the caret",
                   grounds: plain, bar: .mark),
        Legibility(role: "outline", path: \.outline, purpose: "a hairline around a colour or picture, adapting to it",
                   grounds: [], bar: .none),
        Legibility(role: "successFill", path: \.successFill, purpose: "the tint under a success tag",
                   grounds: [], bar: .none),
        Legibility(role: "infoFill", path: \.infoFill, purpose: "the tint under an info tag",
                   grounds: [], bar: .none),
    ]
}

extension EnvironmentValues {
    @Entry var theme = Theme()
}

// MARK: metrics

/// Metrics, in points.
enum Metric {
    /// A chrome bar's height.
    static let chromeH: CGFloat = 32
    /// The status bar's height, the hairline at its top included.
    static let statusH: CGFloat = 24
    static let radiusXS: CGFloat = 2
    static let radiusSM: CGFloat = 3
    static let radiusMD: CGFloat = 4
    static let radiusLG: CGFloat = 6
    static let radiusXL: CGFloat = 10

    static let iconXS: CGFloat = 11
    static let iconSM: CGFloat = 13
    static let iconMD: CGFloat = 14
    static let iconLG: CGFloat = 18
    static let iconXL: CGFloat = 28

    /// A Tag's and a Kbd's height, and a line that holds one (a tab's, a
    /// tile's title line), so a line with one is as tall as one without.
    static let tagH: CGFloat = 18

    /// A Meter's track.
    static let meterH: CGFloat = 6
    /// A PopoverCard's width, unless it asks for another.
    static let popoverW: CGFloat = 320
    /// A FloatingNotice's widest: a line of words still easy to read.
    static let noticeW: CGFloat = 480

    /// A scroll area's gutter, kept at its trailing edge for the bar.
    static let scrollbarWidth: CGFloat = 10
    /// The thumb's inset on all sides of the gutter: 4 points wide, clear of both ends.
    static let scrollbarThumbInset: CGFloat = 3
    /// The thumb's shortest length.
    static let scrollbarMinThumb: CGFloat = 20
}

/// The spacing scale, in points: every padding, gap and spacer is one of
/// these steps, so two views that sit side by side keep the same rhythm.
enum Space {
    static let s0: CGFloat = 2
    static let s1: CGFloat = 4
    static let s2: CGFloat = 6
    static let s3: CGFloat = 8
    static let s4: CGFloat = 10
    static let s5: CGFloat = 12
    static let s6: CGFloat = 16
    static let s7: CGFloat = 20
    static let s8: CGFloat = 26
    static let s9: CGFloat = 34
}

/// The control heights, in points: every control atom (a button, a field,
/// a picker row) is one of these tall, so controls placed in one row line
/// up. Medium is the default; small only for a dense place: inside a list
/// or table row, a toolbar, a header strip. NumberStepper, Segmented and
/// SelectMenu come in the small height only, for now: a medium one is
/// added when a form of medium fields first needs it.
enum Control {
    static let xs: CGFloat = 22
    static let sm: CGFloat = 26
    static let md: CGFloat = 30
    static let lg: CGFloat = 36
}

/// Stroke widths, in points.
enum Line {
    /// A border or a rule.
    static let hairline: CGFloat = 1
    /// A ring that marks the selected or focused one of a set.
    static let ring: CGFloat = 2
}

/// Opacities a view applies to itself as a whole.
enum Opacity {
    /// A control that cannot be used now.
    static let disabled = 0.45
}

/// How far a card or dialog lifts off what is under it: the shadow's
/// blur, its drop, and the theme role that colours it. A view takes one
/// with `.elevation(_:)`, never a shadow of its own.
enum Elevation {
    /// A card over the window's content.
    case card
    /// A dialog over the scrim.
    case dialog

    var radius: CGFloat {
        switch self {
        case .card: 12
        case .dialog: 30
        }
    }

    var y: CGFloat {
        switch self {
        case .card: 8
        case .dialog: 24
        }
    }

    var role: KeyPath<Theme, Color> {
        switch self {
        case .card: \.shadow2
        case .dialog: \.shadow3
        }
    }
}

private struct ElevationShadow: ViewModifier {
    @Environment(\.theme) private var t
    var elevation: Elevation

    func body(content: Content) -> some View {
        content.shadow(color: t[keyPath: elevation.role], radius: elevation.radius, y: elevation.y)
    }
}

extension View {
    /// This view lifted to `elevation`, its shadow in the theme's role.
    func elevation(_ elevation: Elevation) -> some View {
        modifier(ElevationShadow(elevation: elevation))
    }
}

/// Durations, in seconds, for what moves: short, eased out, never a
/// bounce. CopyableValue's Copied state comes and goes at `fast`.
enum Motion {
    /// A small change in place: a hover, a press, a check.
    static let fast = 0.09
    /// Something that appears, goes or moves: a popover, a row, a panel.
    static let medium = 0.15
    /// A Spinner's one turn: the one motion that runs on, at an even pace
    /// rather than eased.
    static let turn = 0.9

    /// The animation for `duration`, eased out; none when the viewer has
    /// asked for less motion (`ReducedMotion`'s value, passed in as
    /// `reduced`), so the change happens at once.
    static func animation(_ duration: Double, reduced: Bool) -> Animation? {
        reduced ? nil : .easeOut(duration: duration)
    }
}

extension EnvironmentValues {
    /// Less motion asked for by the app rather than the viewer: everything
    /// that moves holds still, as under Reduce Motion (a still picture of a
    /// screen, a host that wants no movement). Read through `ReducedMotion`.
    @Entry var lessMotion = false
}

/// Whether to hold motion still: the viewer's Reduce Motion
/// (`accessibilityReduceMotion`) or the app's `lessMotion`. Every view of
/// the design system that moves reads this, never either value alone.
@propertyWrapper struct ReducedMotion: DynamicProperty {
    @Environment(\.accessibilityReduceMotion) private var viewer
    @Environment(\.lessMotion) private var app

    var wrappedValue: Bool { viewer || app }
}

/// The type scale, in SF Pro and SF Mono.
enum TypeSize {
    static let xs: CGFloat = 9.88
    static let sm: CGFloat = 11.11
    static let md: CGFloat = 12.5
    static let lg: CGFloat = 14.06
    static let xl: CGFloat = 15.82
    static let xxl: CGFloat = 22.53
}

extension Font {
    static func ui(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight) }
    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight, design: .monospaced) }
}

extension View {
    /// A line box of 1.55 x `size` by default, the body text's line
    /// height; SF's own leading is shorter.
    func line(_ size: CGFloat, _ leading: CGFloat = 1.55) -> some View {
        frame(minHeight: (size * leading).rounded())
    }
}
