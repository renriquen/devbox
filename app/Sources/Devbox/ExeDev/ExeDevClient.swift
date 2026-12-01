import Foundation

/// Talks to exe.dev through `ssh exe.dev <command>`, signed in with the
/// app's own key. Nothing of the person's own ssh setup takes part: no
/// config (`-F none`), no agent, only the app's key, and only the app's
/// known hosts (`Places.knownHosts`), checked strictly against the key
/// `HostPin` wrote. The one exception is `addKeyToAccount`, which is meant
/// to use the person's setup. Commands run off the main actor; each throws
/// `ExeDevError`, or `CancellationError` when its task is cancelled.
nonisolated struct ExeDevClient: Sendable {
    var places: Places
    var key: AppKey
    var runner = ToolRunner()
    /// The environment ssh runs in. The app's own connections drop
    /// SSH_AUTH_SOCK from it as well as turning the agent off.
    var environment: [String: String] = ProcessInfo.processInfo.environment
    var commandTimeout: Duration = .seconds(60)
    /// `new` may take minutes.
    var createTimeout: Duration = .seconds(600)
    var connectTimeoutSeconds = 15

    /// How a connection checks the host's key.
    enum HostKeys {
        /// exe.dev: strictly against the pinned RSA key.
        case pinned
        /// A machine: its key trusted on first use, then held to it.
        case firstUse
    }

    /// The account this connection signed in to, and its keys. Throws
    /// `signedInWithAnotherKey` when the key the service marks `current`
    /// is not the app's key (fingerprints compared), so a success always
    /// means the app's key is on the account.
    func whoami() async throws -> Account {
        let result = try await exeDev(["whoami", "--json"], timeout: commandTimeout)
        let account: Account = try decode(result, command: "whoami")
        let current = account.currentKey?.fingerprint
        guard current == key.fingerprint else {
            throw ExeDevError.signedInWithAnotherKey(current: current, appKey: key.fingerprint)
        }
        return account
    }

    /// The account's machines.
    func machines() async throws -> [Machine] {
        let result = try await exeDev(["ls", "--json"], timeout: commandTimeout)
        let list: MachineList = try decode(result, command: "ls")
        return list.vms ?? []
    }

    /// Creates a machine and returns it as the listing shows it. The
    /// request is checked before anything is sent. `new` runs with
    /// `--json`; its success reply is not read beyond an `error` field.
    /// The machine is then found in `ls --json` by its name, or, with no
    /// name given, as the one machine that is new compared with a listing
    /// taken just before. If none is new, this throws `machineNotFound`;
    /// if several are (another one made elsewhere at the same time), it
    /// throws `machineNotIdentified` with their names, and the person
    /// picks from the list. If `new` succeeded but the listing after it
    /// failed, this throws `createdButNotListed`: a machine was made. `new`
    /// is never retried: on a timeout or a cancel a machine may still have
    /// been made.
    func createMachine(_ request: NewMachine) async throws -> Machine {
        let arguments = try request.arguments()
        let before = request.name == nil ? try await machines() : []
        _ = try await exeDev(["new"] + arguments, timeout: createTimeout)
        let after: [Machine]
        do {
            after = try await machines()
        } catch let error as ExeDevError {
            throw ExeDevError.createdButNotListed(name: request.name, listing: error)
        }
        if let name = request.name {
            guard let machine = after.first(where: { $0.name == name }) else { throw ExeDevError.machineNotFound(name: name) }
            return machine
        }
        let known = Set(before.map(\.name))
        let fresh = after.filter { !known.contains($0.name) }
        switch fresh.count {
        case 1: return fresh[0]
        case 0: throw ExeDevError.machineNotFound(name: nil)
        default: throw ExeDevError.machineNotIdentified(candidates: fresh.map(\.name))
        }
    }

    /// Runs `true` on a machine through its `ssh_dest`, with the app's key
    /// and the same isolation. The machine's host key is trusted on first
    /// use into the app's known hosts (`accept-new`) and held to after.
    /// Returns when the machine was reached; throws why not.
    func reach(_ sshDest: String) async throws {
        if let problem = Destination.problem(sshDest) { throw ExeDevError.invalid(field: "ssh_dest", reason: problem) }
        let arguments = try isolatedOptions(.firstUse) + ["--", sshDest, "true"]
        let result = try await ssh(arguments, stdin: nil, environment: isolatedEnvironment,
                                   timeout: commandTimeout, command: "true")
        if result.status == 0 { return }
        throw ExeDevError.sshFailure(result)
            ?? .unexpectedOutput(command: "true", status: result.status, output: result.stdoutText + result.stderrText)
    }

    /// "Add it for me": adds the app's public key to the person's exe.dev
    /// account by running `ssh exe.dev ssh-key add --json` with the key on
    /// stdin. Unlike every other command here it runs with the person's
    /// own ssh setup (their config, agent and known hosts), only
    /// `BatchMode=yes` added, since it signs in as them. Call it only on
    /// the person's press. Usage is per the service's own help; the
    /// key's comment (`devbox`) becomes its name on the account. Exit 0
    /// with no `error` field counts as success; the shape of its reply
    /// (on success, or for a key already there) is checked only in a real
    /// run, so confirm with `whoami` after.
    func addKeyToAccount() async throws {
        let result = try await ssh(["-o", "BatchMode=yes", HostPin.host, "ssh-key", "add", "--json"],
                                   stdin: Data((key.publicKeyLine + "\n").utf8), environment: environment,
                                   timeout: commandTimeout, command: "ssh-key add")
        if let failure = ExeDevError.failure(in: result, command: "ssh-key add") { throw failure }
    }

    /// The options that keep the person's ssh setup out: no config, only
    /// the app's key, no agent, no prompts, only the app's known hosts.
    /// Paths go in double quotes, which ssh reads as one value with spaces
    /// (Application Support has one); a path holding a quote or a `%`
    /// (which ssh expands) is refused.
    func isolatedOptions(_ hostKeys: HostKeys) throws -> [String] {
        let keyPath = key.privateKey.path, knownHosts = places.knownHosts.path
        for path in [keyPath, knownHosts] where path.contains("\"") || path.contains("%") {
            throw ExeDevError.couldNotRun(tool: "ssh", reason: "the path \(path) holds a quote or a percent sign")
        }
        guard FileManager.default.fileExists(atPath: keyPath) else { throw ExeDevError.appKeyMissing(path: keyPath) }
        var options = [
            "-F", "none", "-T", "-i", keyPath,
            "-o", "IdentitiesOnly=yes",
            "-o", "IdentityAgent=none",
            "-o", "BatchMode=yes",
            "-o", "PreferredAuthentications=publickey",
            "-o", "UserKnownHostsFile=\"\(knownHosts)\"",
            "-o", "GlobalKnownHostsFile=/dev/null",
            "-o", "UpdateHostKeys=no",
            "-o", "CheckHostIP=no",
            "-o", "ConnectTimeout=\(connectTimeoutSeconds)",
        ]
        switch hostKeys {
        case .pinned:
            options += ["-o", "StrictHostKeyChecking=yes", "-o", "HostKeyAlgorithms=\(HostPin.hostKeyAlgorithms)"]
        case .firstUse:
            options += ["-o", "StrictHostKeyChecking=accept-new"]
        }
        return options
    }

    /// The environment for the app's own connections: no agent socket.
    var isolatedEnvironment: [String: String] {
        environment.filter { $0.key != "SSH_AUTH_SOCK" }
    }

    /// Runs an exe.dev command with the app's key, after checking that
    /// exe.dev's key is pinned, and throws the failure its result shows.
    private func exeDev(_ command: [String], timeout: Duration) async throws -> ToolResult {
        guard HostPin(places: places, runner: runner).isPinned else { throw ExeDevError.hostNotPinned }
        let name = command.first ?? ""
        let result = try await ssh(try isolatedOptions(.pinned) + [HostPin.host] + command, stdin: nil,
                                   environment: isolatedEnvironment, timeout: timeout, command: name)
        if let failure = ExeDevError.failure(in: result, command: name) { throw failure }
        return result
    }

    private func ssh(_ arguments: [String], stdin: Data?, environment: [String: String],
                     timeout: Duration, command: String) async throws -> ToolResult {
        do {
            return try await runner.run(places.ssh, arguments, stdin: stdin, environment: environment, timeout: timeout)
        } catch let error as ToolError {
            throw ExeDevError.from(error, command: command)
        }
    }

    private func decode<T: Decodable>(_ result: ToolResult, command: String) throws -> T {
        do {
            return try JSONDecoder().decode(T.self, from: result.stdout)
        } catch {
            throw ExeDevError.unexpectedOutput(command: command, status: result.status,
                                               output: result.stdoutText + result.stderrText)
        }
    }
}
