import Foundation

/// What to ask `new` for. Every part is optional: left out, the service
/// picks (a generated name, its default cpu, memory and disk). Arguments
/// lose their quoting on the way through ssh, so nothing here is quoted:
/// each value is checked against a strict rule and refused otherwise.
/// No free text is sent.
nonisolated struct NewMachine: Sendable, Equatable {
    var name: String?
    var cpus: Int?
    /// In GB, sent as `<n>GB`.
    var memoryGB: Int?
    /// In GB, sent as `<n>GB`.
    var diskGB: Int?
    var tags: [String] = []

    /// The longest name or tag accepted.
    static let longestName = 63
    /// Sanity bounds, not the service's limits: it has its own.
    static let cpuRange = 1...256
    static let memoryRange = 1...4096
    static let diskRange = 1...65536

    /// Why `name` cannot be a machine's name, or nil when it can:
    /// lowercase letters, digits and dashes, starting with a letter, not
    /// ending with a dash, at most `longestName` long.
    static func nameProblem(_ name: String) -> String? {
        wordProblem(name, what: "A machine's name")
    }

    /// Why `tag` cannot be a tag, or nil when it can: the same rule as a
    /// name, so it holds no comma.
    static func tagProblem(_ tag: String) -> String? {
        wordProblem(tag, what: "A tag")
    }

    /// The arguments after `new`: `--json`, then each part given, as
    /// `--flag=value`. Throws `ExeDevError.invalid` for the first value
    /// that breaks its rule.
    func arguments() throws -> [String] {
        var out = ["--json"]
        if let name {
            if let problem = Self.nameProblem(name) { throw ExeDevError.invalid(field: "name", reason: problem) }
            out.append("--name=\(name)")
        }
        if let cpus {
            guard Self.cpuRange.contains(cpus) else { throw Self.outOfRange("cpu", "CPUs", Self.cpuRange) }
            out.append("--cpu=\(cpus)")
        }
        if let memoryGB {
            guard Self.memoryRange.contains(memoryGB) else { throw Self.outOfRange("memory", "Memory in GB", Self.memoryRange) }
            out.append("--memory=\(memoryGB)GB")
        }
        if let diskGB {
            guard Self.diskRange.contains(diskGB) else { throw Self.outOfRange("disk", "Disk in GB", Self.diskRange) }
            out.append("--disk=\(diskGB)GB")
        }
        for tag in tags {
            if let problem = Self.tagProblem(tag) { throw ExeDevError.invalid(field: "tag", reason: problem) }
            out.append("--tag=\(tag)")
        }
        return out
    }

    private static func wordProblem(_ word: String, what: String) -> String? {
        if word.isEmpty { return "\(what) cannot be empty." }
        if word.count > longestName { return "\(what) can be at most \(longestName) characters long." }
        guard let first = word.first, first.isASCII, first.isLowercase, first.isLetter else {
            return "\(what) must start with a lowercase letter."
        }
        let allowed = word.allSatisfy { $0.isASCII && ($0.isNumber || $0 == "-" || ($0.isLetter && $0.isLowercase)) }
        if !allowed { return "\(what) can hold only lowercase letters, digits and dashes." }
        if word.hasSuffix("-") { return "\(what) cannot end with a dash." }
        return nil
    }

    private static func outOfRange(_ field: String, _ what: String, _ range: ClosedRange<Int>) -> ExeDevError {
        .invalid(field: field, reason: "\(what) must be from \(range.lowerBound) to \(range.upperBound).")
    }
}

/// A machine's `ssh_dest`, checked before it becomes an argument: a host
/// name, or a user and a host name (`user@host`). Never one that starts
/// with a dash or holds a space, and never exe.dev itself, whose key only
/// `HostPin` may write.
nonisolated enum Destination {
    static func problem(_ dest: String) -> String? {
        let parts = dest.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count <= 2, !dest.isEmpty, dest.count <= 255 else { return "The machine's address is not one devbox can use." }
        let host = parts.last!, user = parts.count == 2 ? parts[0] : nil
        if let user {
            let ok = !user.isEmpty && !user.hasPrefix("-")
                && user.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "._-".contains($0)) }
            if !ok { return "The machine's user name is not one devbox can use." }
        }
        let hostOK = !host.isEmpty && !host.hasPrefix("-") && !host.hasPrefix(".")
            && host.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || ".-".contains($0)) }
        if !hostOK { return "The machine's host name is not one devbox can use." }
        let bare = host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        if bare == HostPin.host { return "The machine's address is exe.dev itself, not a machine." }
        return nil
    }
}
