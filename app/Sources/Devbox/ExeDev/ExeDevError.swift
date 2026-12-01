import Foundation

/// Why a talk with exe.dev, or with a machine, did not succeed. Each has
/// words fit to show a person; what the service or ssh said is kept.
nonisolated enum ExeDevError: Error, Equatable, Sendable, LocalizedError {
    /// exe.dev's host key is not yet in the app's known hosts (`HostPin`).
    case hostNotPinned
    /// `HostPin` was given a host key whose fingerprint is not the
    /// published one. Nothing was written.
    case hostKeyNotPublished(found: String)
    /// ssh could not verify the host's key: it changed, or none is known.
    case hostKeyVerificationFailed(detail: String)
    /// The service does not know the key yet. Its text is kept.
    case notRegistered(message: String)
    /// ssh's "Permission denied": the key was refused.
    case keyRefused(detail: String)
    /// The host could not be reached (name, network, connect timeout).
    case unreachable(detail: String)
    /// The command ran past its time and was ended.
    case timedOut(command: String)
    /// The service's own `error` text.
    case service(message: String)
    /// The account has no plan, so it cannot create machines. The
    /// service's text is kept, and its billing link when it gave one.
    case noPlan(message: String, billingLink: String?)
    /// A reply that is not what was expected, kept for a report.
    case unexpectedOutput(command: String, status: Int32, output: String)
    /// The connection signed in, but not with the app's key.
    case signedInWithAnotherKey(current: String?, appKey: String)
    /// The app's private key file is not where its `AppKey` says.
    case appKeyMissing(path: String)
    /// A value refused before anything was sent.
    case invalid(field: String, reason: String)
    /// `new` succeeded, but no machine of that name (or no new machine)
    /// was found in the listing after it.
    case machineNotFound(name: String?)
    /// `new` succeeded without a name, and more than one machine is new
    /// since the listing before it.
    case machineNotIdentified(candidates: [String])
    /// `new` succeeded, but the listing after it failed: a machine was
    /// made, and the listing's own failure is kept.
    indirect case createdButNotListed(name: String?, listing: ExeDevError)
    /// A tool could not be started.
    case couldNotRun(tool: String, reason: String)

    var errorDescription: String? {
        switch self {
        case .hostNotPinned:
            "devbox has not checked exe.dev's host key yet. Check it before connecting."
        case .hostKeyNotPublished(let found):
            "exe.dev answered with a host key whose fingerprint (\(found)) is not the one exe.dev publishes. devbox did not trust it. Something may be between this Mac and exe.dev."
        case .hostKeyVerificationFailed:
            "ssh could not verify the host's key. It is not the key trusted before, or no key is trusted yet."
        case .notRegistered(let message):
            "exe.dev does not know this key yet. It says: \(message)"
        case .keyRefused:
            "exe.dev refused the key."
        case .unreachable(let detail):
            detail.isEmpty ? "Could not reach the host." : "Could not reach the host: \(detail)"
        case .timedOut(let command):
            command == "new"
                ? "Creating the machine took too long and devbox stopped waiting. A machine may still have been made: look at the list before trying again."
                : "\(command) took too long and was stopped."
        case .service(let message):
            "exe.dev said: \(message)"
        case .noPlan(_, let link):
            "The exe.dev account has no plan yet, so it cannot create machines." + (link.map { " Choose a plan at \($0)" } ?? "")
        case .unexpectedOutput(let command, let status, _):
            "exe.dev's reply to \(command) was not what devbox expected (exit status \(status))."
        case .signedInWithAnotherKey:
            "exe.dev signed this connection in with a key that is not devbox's own."
        case .appKeyMissing(let path):
            "devbox's key is not at \(path)."
        case .invalid(_, let reason):
            reason
        case .machineNotFound(let name):
            name.map { "The machine \($0) was made, but it is not in the list of machines." }
                ?? "A machine was made, but no new machine is in the list of machines."
        case .machineNotIdentified(let names):
            "A machine was made, but devbox cannot tell which one: \(names.joined(separator: ", ")) are all new."
        case .createdButNotListed(let name, let listing):
            (name.map { "The machine \($0) was made" } ?? "A machine was made")
                + ", but the list of machines could not be read after it. Look at the list before trying again. "
                + (listing.errorDescription ?? "")
        case .couldNotRun(let tool, let reason):
            "\(tool) could not run: \(reason)"
        }
    }

    /// The failure a command's result shows, or nil when it shows none.
    /// Read in this order: the registration text; ssh's own failures
    /// (exit 255); an `error` reply, on either stream; any other non-zero
    /// exit. Success output that is not JSON is not a failure here.
    static func failure(in result: ToolResult, command: String) -> ExeDevError? {
        let out = result.stdoutText, err = result.stderrText
        for text in [out, err] where text.contains(registrationText) {
            return .notRegistered(message: text.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if let failure = sshFailure(result) { return failure }
        if let message = serviceError(out) ?? serviceError(err) {
            if message.contains(noPlanText) { return .noPlan(message: message, billingLink: firstLink(message)) }
            return .service(message: message)
        }
        if result.status != 0 {
            return .unexpectedOutput(command: command, status: result.status, output: out + err)
        }
        return nil
    }

    /// ssh's own failures: exit 255 with its words on stderr.
    static func sshFailure(_ result: ToolResult) -> ExeDevError? {
        guard result.status == 255 else { return nil }
        let err = result.stderrText.trimmingCharacters(in: .whitespacesAndNewlines)
        if err.contains("Host key verification failed") { return .hostKeyVerificationFailed(detail: err) }
        if err.contains("Permission denied") { return .keyRefused(detail: err) }
        return .unreachable(detail: err)
    }

    static func from(_ error: ToolError, command: String) -> ExeDevError {
        switch error {
        case .timedOut: .timedOut(command: command)
        case .couldNotStart(let tool, let reason): .couldNotRun(tool: tool, reason: reason)
        }
    }

    /// What the service prints for a key it has never seen.
    static let registrationText = "Please complete registration"
    /// The start of the service's error when the account has no plan.
    static let noPlanText = "Choose a plan to start creating VMs"

    private static func serviceError(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("{"),
              let reply = try? JSONDecoder().decode(ServiceErrorReply.self, from: Data(trimmed.utf8))
        else { return nil }
        return reply.error
    }

    private static func firstLink(_ text: String) -> String? {
        text.split(whereSeparator: \.isWhitespace)
            .first { $0.hasPrefix("https://") || $0.hasPrefix("http://") }
            .map { String($0).trimmingCharacters(in: CharacterSet(charactersIn: ".,;)>\"'")) }
    }
}
