import Foundation
import Testing
@testable import Devbox

// The colour arithmetic the theme is made with: the oklab mix, WCAG
// contrast, and the legibility rule. Expected values come from outside the
// code under test: exact endpoints, WCAG's own extremes, and midpoints
// worked out apart from this code, from the published sRGB transfer and
// Bjorn Ottosson's oklab matrices.

private let red = RGB(0xff0000), blue = RGB(0x0000ff)
private let white = RGB(0xffffff), black = RGB(0x000000)
private let mauve = RGB(0xca9ee6), crust = RGB(0x232634)

private func close(_ a: RGB, _ b: (Double, Double, Double), within e: Double = 1e-4) -> Bool {
    abs(a.r - b.0) < e && abs(a.g - b.1) < e && abs(a.b - b.2) < e
}

private func describe(_ c: RGB) -> String { String(format: "(%.6f, %.6f, %.6f)", c.r, c.g, c.b) }

@Test func mixAtItsEndsReturnsEachColour() {
    // A share of 1 keeps all of self, 0 all of the other; the oklab round
    // trip may move a channel by a hair, never more.
    #expect(close(mauve.mix(1, crust), (mauve.r, mauve.g, mauve.b)), "mix(1) gave \(describe(mauve.mix(1, crust)))")
    #expect(close(mauve.mix(0, crust), (crust.r, crust.g, crust.b)), "mix(0) gave \(describe(mauve.mix(0, crust)))")
}

@Test func mixIsSymmetric() {
    // p of x with y is 1 - p of y with x.
    for p in [0.1, 0.3, 0.5, 0.82] {
        let a = mauve.mix(p, crust), b = crust.mix(1 - p, mauve)
        #expect(close(a, (b.r, b.g, b.b)), "at \(p): \(describe(a)) against \(describe(b))")
    }
}

@Test func mixMidpointsMatchIndependentArithmetic() {
    // Worked out apart from this code (see the note at the top), not
    // today's output written down.
    let rb = red.mix(0.5, blue)
    #expect(close(rb, (0.550441, 0.325621, 0.636501)), "red and blue at 0.5 gave \(describe(rb))")
    let wb = white.mix(0.25, black)
    #expect(close(wb, (0.131499, 0.131499, 0.131499)), "white and black at 0.25 gave \(describe(wb))")
    let mc = mauve.mix(0.3, crust)
    #expect(close(mc, (0.315605, 0.279066, 0.394150)), "mauve and crust at 0.3 gave \(describe(mc))")
}

@Test func contrastMatchesWCAG() {
    #expect(abs(black.contrast(white) - 21) < 1e-9, "black on white: \(black.contrast(white))")
    #expect(abs(white.contrast(black) - 21) < 1e-9, "white on black: \(white.contrast(black))")
    #expect(abs(mauve.contrast(mauve) - 1) < 1e-12, "a colour on itself: \(mauve.contrast(mauve))")
    // #777777 on white is WCAG's well-known 4.48; both from the script.
    #expect(abs(RGB(0x777777).contrast(white) - 4.478089) < 1e-5, "\(RGB(0x777777).contrast(white))")
    #expect(abs(mauve.contrast(crust) - 6.825939) < 1e-5, "\(mauve.contrast(crust))")
}

@Test func legibleReachesTheBarByTheLeastMove() {
    // A colour that already passes comes back unchanged.
    #expect(mauve.legible(on: [crust], atLeast: 4.5, toward: white) == mauve)
    // One that does not: the result passes, and it is the largest share of
    // the colour the rule's bisection (24 halvings) finds; one step more of
    // the colour, 2^-24, falls under the bar.
    let ink = RGB(0x51576d), grounds = [crust, RGB(0x292c3c)], toward = RGB(0xc6d0f5)
    let low = grounds.map { ink.contrast($0) }.min()!
    #expect(low < 4.5, "the case must start under the bar: \(low)")
    let moved = ink.legible(on: grounds, atLeast: 4.5, toward: toward)
    let reached = grounds.map { moved.contrast($0) }.min()!
    #expect(reached >= 4.5, "the moved colour reaches only \(reached)")
    let share = try! #require(ink.legibleShare(on: grounds, atLeast: 4.5, toward: toward))
    let oneStepLess = ink.mix(share + 1.0 / Double(1 << 24), toward)
    let under = grounds.map { oneStepLess.contrast($0) }.min()!
    #expect(under < 4.5, "a step less of a move still passes (\(under)): the move was not the least")
    // Nothing reaches the bar: the rule gives `toward` itself.
    #expect(ink.legible(on: [ink], atLeast: 21, toward: toward) == toward)
}
