import Foundation

/// exe.dev's host key, trusted only when it is the one exe.dev publishes.
/// `pin()` fetches the RSA host key with ssh-keyscan, fingerprints it with
/// ssh-keygen, and only on a match writes it to the app's known hosts. Every
/// later connection to exe.dev checks strictly against that file, RSA only.
nonisolated struct HostPin: Sendable {
    static let host = "exe.dev"
    /// The SHA256 fingerprint of exe.dev's RSA host key, as exe.dev
    /// publishes it.
    static let publishedFingerprint = "SHA256:JJOP/lwiBGOMilfONPWZCXUrfK154cnJFXcqlsi6lPo"
    /// The only host key algorithms the app's connections to exe.dev
    /// accept: the RSA key above.
    static let hostKeyAlgorithms = "rsa-sha2-512,rsa-sha2-256"

    var places: Places
    var runner = ToolRunner()
    /// The fingerprint a fetched key must have. Tests give their own.
    var expectedFingerprint = HostPin.publishedFingerprint
    var timeout: Duration = .seconds(20)

    /// Whether the app's known hosts holds an RSA key for exe.dev.
    var isPinned: Bool {
        guard let text = try? String(contentsOf: places.knownHosts, encoding: .utf8) else { return false }
        return text.split(whereSeparator: \.isNewline).contains { line in
            let fields = line.split(separator: " ")
            return fields.count >= 3 && Self.namesHost(fields[0]) && fields[1] == "ssh-rsa"
        }
    }

    /// Fetches, checks and writes exe.dev's host key; returns its
    /// fingerprint. A key whose fingerprint is not the expected one throws
    /// `hostKeyNotPublished` and writes nothing. No reply throws
    /// `unreachable`. Any earlier exe.dev line in the file is replaced;
    /// the machines' lines are kept.
    func pin() async throws -> String {
        let scan = try await run(places.sshKeyscan, ["-T", "10", "-t", "rsa", Self.host], stdin: nil, label: "ssh-keyscan")
        var bodies: [String] = []
        for line in scan.stdoutText.split(whereSeparator: \.isNewline) where !line.hasPrefix("#") {
            let fields = line.split(separator: " ")
            guard fields.count >= 3, fields[0] == Self.host, fields[1] == "ssh-rsa", Self.isBase64(fields[2])
            else { continue }
            if !bodies.contains(String(fields[2])) { bodies.append(String(fields[2])) }
        }
        guard bodies.count == 1 else {
            if bodies.isEmpty && scan.stdoutText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                throw ExeDevError.unreachable(detail: scan.stderrText.trimmingCharacters(in: .whitespacesAndNewlines))
            }
            throw ExeDevError.unexpectedOutput(command: "ssh-keyscan", status: scan.status,
                                               output: scan.stdoutText + scan.stderrText)
        }
        // The line fingerprinted is the line written, byte for byte.
        let line = "\(Self.host) ssh-rsa \(bodies[0])"
        let listed = try await run(places.sshKeygen, ["-l", "-E", "sha256", "-f", "-"],
                                   stdin: Data((line + "\n").utf8), label: "ssh-keygen")
        guard listed.status == 0, let found = AppKeys.fingerprint(in: listed.stdoutText) else {
            throw ExeDevError.unexpectedOutput(command: "ssh-keygen", status: listed.status,
                                               output: listed.stdoutText + listed.stderrText)
        }
        guard found == expectedFingerprint else { throw ExeDevError.hostKeyNotPublished(found: found) }

        let existing = (try? String(contentsOf: places.knownHosts, encoding: .utf8)) ?? ""
        let kept = existing.split(whereSeparator: \.isNewline).filter { old in
            !(old.split(separator: " ").first.map(Self.namesHost) ?? false)
        }
        let text = (kept.map(String.init) + [line]).joined(separator: "\n") + "\n"
        try OwnerOnlyFiles.write(Data(text.utf8), to: places.knownHosts)
        return found
    }

    private func run(_ tool: URL, _ arguments: [String], stdin: Data?, label: String) async throws -> ToolResult {
        do {
            return try await runner.run(tool, arguments, stdin: stdin, timeout: timeout)
        } catch let error as ToolError {
            throw ExeDevError.from(error, command: label)
        }
    }

    /// Whether a known-hosts line's first field (names, comma-separated)
    /// names exe.dev.
    private static func namesHost(_ field: Substring) -> Bool {
        field.split(separator: ",").contains { $0.lowercased() == host }
    }

    private static func isBase64(_ s: Substring) -> Bool {
        !s.isEmpty && s.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "+" || $0 == "/" || $0 == "=") }
    }
}
