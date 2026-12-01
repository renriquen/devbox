import Foundation
import Testing
@testable import Devbox

// The legibility contract, measured: for every flavor and every accent,
// each role in Theme.contract reaches its bar on each of its grounds.
// Theme.contract itself is iterated, so a role or ground added there is
// measured here with no change to this file.

@Test func everyRoleMeetsItsBarOnEveryGround() {
    var pairs = 0
    var failures: [String] = []
    for flavor in Flavor.allCases {
        for accent in Accent.allCases {
            let roles = Theme(flavor: flavor, accent: accent).roles
            for rule in Theme.contract {
                guard let bar = rule.bar.ratio else { continue }
                for ground in rule.grounds {
                    pairs += 1
                    let ratio = roles[keyPath: rule.path].contrast(roles[keyPath: ground.path])
                    if ratio < bar {
                        failures.append("\(flavor.rawValue), \(accent.rawValue): \(rule.role) on \(ground.name) is "
                            + "\(String(format: "%.3f", ratio)) to 1, under its bar of \(bar)")
                    }
                }
            }
        }
    }
    #expect(failures.isEmpty, "\(failures.count) pairs under their bar:\n\(failures.joined(separator: "\n"))")
    // The number of pairs the contract holds today. A change here means a
    // role or ground was added to or left the contract: update the count
    // in the same change, so a pair never leaves unnoticed.
    #expect(pairs == 4_704, "measured \(pairs) pairs, expected 4704")
}
